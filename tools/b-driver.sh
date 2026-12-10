#!/usr/bin/env bash
# Plays server B (the tester, 95.216.189.103, user kalle, no sudo) for run-nftables.sh.
# Runs on the admin's own computer: waits for want-N on server A, runs test N on B,
# saves the real output to OUTDIR/bNN.txt and answers done-N.
set -uo pipefail
A=kalle@46.62.229.94
B=kalle@95.216.189.103
SERVER=46.62.229.94
OUTDIR="${1:?output dir}"
mkdir -p "$OUTDIR"

onb() {  # show the command like in B's terminal, run it on B
    printf 'kalle@kallebot:~$ %s\n' "$1" >> "$CUR"
    ssh -o BatchMode=yes "$B" "SERVER=$SERVER; $1" >> "$CUR" 2>&1
}

cmds() {
    case $1 in
    1) onb 'SERVER=46.62.229.94'
       onb 'ping -c 4 "$SERVER"'
       onb 'curl --max-time 5 "http://$SERVER/" | head -4'
       onb 'curl --max-time 5 "http://$SERVER:8080/"'
       onb 'nc -vz -w 3 "$SERVER" 22'
       onb 'nmap -Pn -p 22,80,443,8080,9090 "$SERVER"' ;;
    2) onb 'ping -c 4 "$SERVER"'
       onb 'nmap -Pn -p 22,80,443,8080,9090 "$SERVER"' ;;
    3|4|5) onb 'curl --max-time 5 "http://$SERVER/" | head -4' ;;
    6|7|8) onb 'curl --max-time 5 "http://$SERVER:8080/"' ;;
    9|10) onb 'time curl --connect-timeout 5 --max-time 6 "http://$SERVER:8080/"' ;;
    11) onb 'nc -vz -w 3 "$SERVER" 22' ;;
    12) onb 'mkdir -p /tmp/firewall-client-test && printf "Connection tracking test\n" > /tmp/firewall-client-test/index.html'
        onb 'nohup python3 -m http.server 8000 --bind 0.0.0.0 --directory /tmp/firewall-client-test >/tmp/w7-http8000.log 2>&1 & sleep 1; ss -ltn | grep 8000' ;;
    13) onb 'pkill -f "http.server 8000"; echo stopped' ;;
    14) onb 'ping -c 4 "$SERVER"'
        onb 'nc -vz -w 3 "$SERVER" 22'
        onb 'nmap -Pn -p 22,80,8080,9090 "$SERVER"'
        onb 'nmap -Pn -p 1-1000 --max-retries 1 --host-timeout 60s "$SERVER"' ;;
    15) onb 'nmap -Pn -p 22,80,443,8080,9090 "$SERVER"'
        onb 'curl --max-time 5 "http://$SERVER/" | head -4'
        onb 'curl --max-time 5 "http://$SERVER:8080/"'
        onb 'printf "Final UDP test\n" | socat -T 3 -t 3 - UDP4:"$SERVER":5000; echo "socat exit $?"'
        onb 'ping -c 4 "$SERVER"' ;;
    esac
}

for n in $(seq 1 15); do
    until ssh -o BatchMode=yes "$A" "test -e ~/w7/sync/want-$n"; do sleep 2; done
    CUR=$(printf '%s/b%02d.txt' "$OUTDIR" "$n"); : > "$CUR"
    echo "B test $n"
    cmds "$n"
    ssh -o BatchMode=yes "$A" "touch ~/w7/sync/done-$n"
done
echo "all B tests done"
