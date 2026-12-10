#!/usr/bin/env bash
# Week 7 task B on server A: the course nftables exercise, sections 1-10.
# Server B (95.216.189.103) is the tester. Its commands are run by tools/b-driver.sh,
# which waits for ~kalle/w7/sync/want-N and answers with done-N.
# Every A-side command and its real output goes to ~kalle/w7/nftables/<step>.txt.
#   sudo bash ~/linux-week7/nftables/run-nftables.sh
set -uo pipefail
[[ $EUID -eq 0 ]] || { echo "run with sudo"; exit 1; }

REPO="$(cd "$(dirname "$0")/.." && pwd)"
OUT=/home/kalle/w7/nftables
SYNC=/home/kalle/w7/sync
SERVER=46.62.229.94
TESTER=95.216.189.103
install -d -o kalle -g kalle /home/kalle/w7 "$OUT" "$SYNC"
rm -f "$SYNC"/*
CUR=/dev/null

step() { CUR="$OUT/$1.txt"; : > "$CUR"; echo "== $1"; }
run() { printf 'kalle@dev-kalle:~$ %s\n' "$1" >> "$CUR"; bash -c "$1" >> "$CUR" 2>&1; }
# hand over to server B and wait until its test has run
wait_b() {
    echo "   waiting for server B test $1"
    touch "$SYNC/want-$1"; chown kalle:kalle "$SYNC/want-$1"
    for _ in $(seq 1 300); do [[ -e $SYNC/done-$1 ]] && return 0; sleep 1; done
    echo "   no answer from B for test $1, continuing"
}
restore() { nft -f /etc/nftables.conf; }
handle_of() { nft -a list chain inet firewall input | grep -F "$1" | head -1 | awk '{print $NF}'; }

echo "== packages"
DEBIAN_FRONTEND=noninteractive apt-get install -y -q nftables tcpdump conntrack socat curl >/dev/null

step 01-before-and-cleanup
run "sudo nft list ruleset | grep -E '^table'"
run "sudo iptables -S | head -5"
run "iptables --version"
run "sudo nft list ruleset > ~kalle/w7/nftables-before.conf; sudo iptables-save > ~kalle/w7/iptables-before.conf; sudo ip6tables-save > ~kalle/w7/ip6tables-before.conf; ls -l ~kalle/w7/*before.conf"
run "sudo ufw status verbose"
run "sudo ufw disable"
run "sudo ufw --force reset | tail -2"
run "sudo systemctl disable --now ufw 2>&1 | tail -1"
run "systemctl is-active netfilter-persistent; systemctl is-enabled nftables"
run "command -v iptables-legacy || echo 'no iptables-legacy, nothing to reset'"
run "sudo nft flush ruleset"
run "sudo nft list ruleset"
# Docker and fail2ban add their own tables again (the SearXNG container needs Docker's NAT)
run "sudo systemctl restart docker fail2ban && sudo nft list ruleset | grep -E '^table'"

step 02-services
install -d -o kalle -g kalle /tmp/firewall-test
printf 'Firewall test server\n' > /tmp/firewall-test/index.html
pkill -f 'http.server 8080' 2>/dev/null
# 127.0.0.1:8080 is already used by the SearXNG docker-proxy, so the test server binds to the public IP
sudo -u kalle nohup python3 -m http.server 8080 --bind $SERVER --directory /tmp/firewall-test >/dev/null 2>&1 &
sleep 1
run "python3 -m http.server 8080 --bind $SERVER --directory /tmp/firewall-test &   # started in another terminal"
run "systemctl is-active nginx"
run "sudo ss -tulnp | grep -E ':(22|80|443|8080|9090) ' | awk '{print \$1, \$5, \$7}'"
wait_b 1

step 03-ruleset
[[ -f /root/nftables.conf.orig ]] || cp -p /etc/nftables.conf /root/nftables.conf.orig
install -m 755 "$REPO/nftables/base.conf" /etc/nftables.conf
run "sudo nft -c -f /etc/nftables.conf && echo syntax ok"
run "sudo nft -f /etc/nftables.conf"
run "sudo nft -a list table inet firewall"
wait_b 2
run "sudo ss -ltn | grep -E ':(80|8080) '"

step 04a-insert-http
run "sudo nft insert rule inet firewall input tcp dport 80 counter accept"
wait_b 3
run "sudo nft -a list chain inet firewall input"
step 04b-delete-http
H=$(handle_of 'tcp dport 80 counter')
run "sudo nft delete rule inet firewall input handle $H"
run "sudo nft -a list chain inet firewall input | grep 'dport 80' || echo 'no port 80 rule'"
wait_b 4
step 04c-rule-order
run "sudo nft add rule inet firewall input tcp dport 80 counter accept"
run "sudo nft -a list chain inet firewall input"
wait_b 5
run "sudo nft -f /etc/nftables.conf"

step 05a-allow-b
run "sudo nft insert rule inet firewall input ip saddr $TESTER tcp dport 8080 counter accept"
wait_b 6
run "sudo nft list chain inet firewall input | grep 8080"
step 05b-wrong-ip
run "sudo nft -f /etc/nftables.conf"
run "sudo nft insert rule inet firewall input ip saddr 192.0.2.123 tcp dport 8080 counter accept"
wait_b 7
step 05c-subnet
run "sudo nft -f /etc/nftables.conf"
run "sudo nft insert rule inet firewall input ip saddr 95.216.189.0/24 tcp dport 8080 counter accept"
wait_b 8
run "sudo nft -f /etc/nftables.conf"

step 06a-drop
run "sudo nft insert rule inet firewall input tcp dport 8080 counter drop"
TCPD="$OUT/06a-tcpdump.txt"
printf 'kalle@dev-kalle:~$ sudo tcpdump -ni eth0 "host %s and tcp port 8080"\n' "$TESTER" > "$TCPD"
timeout 15 tcpdump -ni eth0 -l "host $TESTER and tcp port 8080" >> "$TCPD" 2>&1 &
sleep 2
wait_b 9
sleep 1; pkill -INT -f "tcpdump -ni eth0 -l host $TESTER" ; sleep 1
step 06b-reject
run "sudo nft -f /etc/nftables.conf"
run "sudo nft insert rule inet firewall input tcp dport 8080 counter reject with tcp reset"
TCPD="$OUT/06b-tcpdump.txt"
printf 'kalle@dev-kalle:~$ sudo tcpdump -ni eth0 "host %s and tcp port 8080"\n' "$TESTER" > "$TCPD"
timeout 15 tcpdump -ni eth0 -l "host $TESTER and tcp port 8080" >> "$TCPD" 2>&1 &
sleep 2
wait_b 10
sleep 1; pkill -INT -f "tcpdump -ni eth0 -l host $TESTER" ; sleep 1
run "sudo nft list chain inet firewall input | grep reset"
run "sudo nft -f /etc/nftables.conf"

step 07a-conntrack
run "sudo conntrack -L -p tcp 2>&1 | head -12"
CT="$OUT/07a-conntrack-events.txt"
printf 'kalle@dev-kalle:~$ sudo conntrack -E -p tcp --dport 22 --src %s\n' "$TESTER" > "$CT"
timeout 12 conntrack -E -p tcp --dport 22 --src "$TESTER" >> "$CT" 2>&1 &
sleep 2
wait_b 11
sleep 6

wait_b 12   # B starts its temporary web server on port 8000
step 07b-ct-before
run "TESTER=$TESTER; curl --max-time 5 http://\$TESTER:8000/"
run "sudo nft -a list chain inet firewall input"
step 07c-ct-deleted
H=$(handle_of 'ct state established,related')
run "sudo nft delete rule inet firewall input handle $H"
run "sudo nft -a list chain inet firewall input | grep -c 'established,related' || true"
run "TESTER=$TESTER; curl --max-time 5 http://\$TESTER:8000/"
step 07d-ct-restored
run "sudo nft -f /etc/nftables.conf"
run "sudo nft -a list chain inet firewall input | grep 'established,related'"
run "TESTER=$TESTER; curl --max-time 5 http://\$TESTER:8000/"
wait_b 13   # B stops the web server

step 08a-counters-before
install -m 755 "$REPO/nftables/log.conf" /etc/nftables.conf
run "sudo nft -c -f /etc/nftables.conf && echo syntax ok"
run "sudo nft -f /etc/nftables.conf"
run "sudo nft list chain inet firewall input"
LOGF="$OUT/08c-nft-drop-log.txt"
printf "kalle@dev-kalle:~\$ sudo journalctl -kf | grep --line-buffered 'NFT-DROP:'\n" > "$LOGF"
timeout 90 journalctl -kf -n 0 | grep --line-buffered 'NFT-DROP:' | sed -u -E 's/ MAC=[^ ]*//' >> "$LOGF" &
sleep 2
wait_b 14
sleep 3
step 08b-counters-after
run "sudo nft list chain inet firewall input"

step 09-10-final
install -m 755 "$REPO/nftables/final.conf" /etc/nftables.conf
run "cat /etc/nftables.conf"
run "sudo nft -c -f /etc/nftables.conf && echo syntax ok"
install -D -m 644 "$REPO/nftables/nftables-override.conf" /etc/systemd/system/nftables.service.d/override.conf
run "cat /etc/systemd/system/nftables.service.d/override.conf"
run "sudo systemctl daemon-reload"
run "sudo systemctl enable --now nftables"
run "sudo systemctl reload nftables"
run "systemctl status nftables --no-pager | head -8"
run "systemctl cat nftables | grep -E '^(Exec|Before|Wants)'"
run "sudo systemctl restart nftables && sudo nft list tables"
step 10-final-ruleset
run "sudo nft list table inet firewall"
wait_b 15
step 10b-final-counters
run "sudo nft list chain inet firewall input | grep -E 'dport|saddr|drop'"
run "curl -s -o /dev/null -w 'local check /viikko2/: %{http_code}\n' http://127.0.0.1/viikko2/"
run "sudo nft list tables"

pkill -f 'http.server 8080' 2>/dev/null
chown -R kalle:kalle /home/kalle/w7
echo "done, outputs in $OUT"
