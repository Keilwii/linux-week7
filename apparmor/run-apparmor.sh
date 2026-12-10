#!/usr/bin/env bash
# Week 7 task A on server A: the course AppArmor exercise (sections 1-9) in one run.
# Every command and its real output is saved to ~kalle/w7/apparmor/<step>.txt,
# the files are turned into the images on /viikko7/apparmor/.
#   sudo bash ~/linux-week7/apparmor/run-apparmor.sh
set -uo pipefail
[[ $EUID -eq 0 ]] || { echo "run with sudo"; exit 1; }

REPO="$(cd "$(dirname "$0")/.." && pwd)"
OUT=/home/kalle/w7/apparmor
install -d -o kalle -g kalle /home/kalle/w7 "$OUT"
CUR=/dev/null

step() { CUR="$OUT/$1.txt"; : > "$CUR"; echo "== $1"; }
# show the command like in a terminal, then run it exactly as shown
run() { printf 'kalle@dev-kalle:~$ %s\n' "$1" >> "$CUR"; bash -c "$1" >> "$CUR" 2>&1; }
note() { printf '%s\n' "$1" >> "$CUR"; }

step 01-install
run "sudo apt-get install -y -q nodejs apparmor apparmor-utils netcat-openbsd >/dev/null && echo installed"
run "node --version"
run "command -v node"
run "apparmor_parser --version | head -1"
run "sudo aa-status | head -3"
run "cat /sys/module/apparmor/parameters/enabled"

step 02-users
run "id tcplogger 2>/dev/null || sudo useradd --system --user-group --no-create-home --shell /usr/sbin/nologin tcplogger"
run "sudo install -d -o root -g root -m 755 /opt/tcp-logger"
run "sudo install -d -o root -g root -m 755 /var/lib/tcp-logger"
# start from an empty log if the exercise is run again
if lsattr /var/lib/tcp-logger/received.log 2>/dev/null | cut -c1-16 | grep -q a; then chattr -a /var/lib/tcp-logger/received.log; fi
run "sudo truncate -s 0 /var/lib/tcp-logger/received.log 2>/dev/null; sudo touch /var/lib/tcp-logger/received.log"
run "sudo chown tcplogger:tcplogger /var/lib/tcp-logger/received.log"
run "sudo chmod 640 /var/lib/tcp-logger/received.log"
run "ls -ld /opt/tcp-logger /var/lib/tcp-logger; ls -l /var/lib/tcp-logger/received.log"

step 03-app
install -m 644 -o root -g root "$REPO/apparmor/server.js" /opt/tcp-logger/server.js
run "sudo chown root:root /opt/tcp-logger/server.js"
run "sudo chmod 644 /opt/tcp-logger/server.js"
run "node --check /opt/tcp-logger/server.js && echo syntax ok"
run "ls -l /opt/tcp-logger/server.js"

echo "== 04 without a profile"
# on a re-run: load the current profile first so the old service can stop quickly
[[ -f /etc/apparmor.d/tcp-logger ]] && install -m 644 "$REPO/apparmor/tcp-logger" /etc/apparmor.d/tcp-logger && apparmor_parser -r /etc/apparmor.d/tcp-logger
systemctl stop tcp-logger.service 2>/dev/null || true
step 04a-terminal1
note "kalle@dev-kalle:~$ sudo -u tcplogger /usr/bin/node /opt/tcp-logger/server.js"
sudo -u tcplogger /usr/bin/node /opt/tcp-logger/server.js >> "$CUR" 2>&1 &
sleep 2
step 04b-terminal2
run "printf 'Hello world\n' | nc -N 127.0.0.1 31234"
run "printf 'First line\nSecond line\nThird line\n' | nc -N 127.0.0.1 31234"
sleep 1
run "sudo cat /var/lib/tcp-logger/received.log"
pkill -INT -f '^/usr/bin/node /opt/tcp-logger/server.js' ; sleep 1
printf '^C\n' >> "$OUT/04a-terminal1.txt"

step 05-attribute-and-profile
run "findmnt -T /var/lib/tcp-logger/received.log"
run "sudo chattr +a /var/lib/tcp-logger/received.log"
run "sudo lsattr /var/lib/tcp-logger/received.log"
install -m 644 -o root -g root "$REPO/apparmor/tcp-logger" /etc/apparmor.d/tcp-logger
run "grep -n 'received.log' /etc/apparmor.d/tcp-logger"

echo "== 06 with the profile"
step 06a-load
run "sudo apparmor_parser -r /etc/apparmor.d/tcp-logger"
run "sudo aa-status | grep tcp-logger"
run "sudo grep tcp-logger /sys/kernel/security/apparmor/profiles"
step 06b-terminal1
note "kalle@dev-kalle:~$ sudo -u tcplogger aa-exec -p tcp-logger -- /usr/bin/node /opt/tcp-logger/server.js"
sudo -u tcplogger aa-exec -p tcp-logger -- /usr/bin/node /opt/tcp-logger/server.js >> "$CUR" 2>&1 &
sleep 2
step 06c-terminal2
run "ps -eo pid,user,label,args | grep '[s]erver.js'"
run "sudo ss -ltnp 'sport = :31234'"
run "printf 'AppArmor protected message\n' | nc -N 127.0.0.1 31234"
sleep 1
run "sudo tail /var/lib/tcp-logger/received.log"
pkill -INT -f 'node /opt/tcp-logger/server.js' ; sleep 1
printf '^C\n' >> "$OUT/06b-terminal1.txt"

echo "== 07 tests"
rm -f /tmp/tcp-logger-test.txt
step 07a-append
run "sudo -u tcplogger aa-exec -p tcp-logger -- /usr/bin/node -e '
    const fs = require(\"node:fs\");
    const fd = fs.openSync(
        \"/var/lib/tcp-logger/received.log\",
        fs.constants.O_WRONLY | fs.constants.O_APPEND
    );
    fs.writeSync(fd, \"Append test\n\");
    fs.closeSync(fd);
'"
run "sudo tail /var/lib/tcp-logger/received.log"
step 07b-read
run "sudo -u tcplogger aa-exec -p tcp-logger -- /usr/bin/node -e '
    console.log(require(\"node:fs\").readFileSync(
        \"/var/lib/tcp-logger/received.log\", \"utf8\"
    ));
' 2>&1 | grep -vE '^ +at |^Node.js v|^\$'"
step 07c-no-append-flag
run "sudo -u tcplogger aa-exec -p tcp-logger -- /usr/bin/node -e '
    const fs = require(\"node:fs\");
    fs.closeSync(fs.openSync(
        \"/var/lib/tcp-logger/received.log\", fs.constants.O_WRONLY
    ));
' 2>&1 | grep -vE '^ +at |^Node.js v|^\$'"
note ""
note "# same test without the AppArmor profile, the chattr +a attribute alone blocks it:"
run "sudo -u tcplogger /usr/bin/node -e '
    const fs = require(\"node:fs\");
    fs.closeSync(fs.openSync(
        \"/var/lib/tcp-logger/received.log\", fs.constants.O_WRONLY
    ));
' 2>&1 | grep -vE '^ +at |^Node.js v|^\$'"
step 07d-tmp
run "ls -l /tmp/tcp-logger-test.txt"
run "sudo -u tcplogger aa-exec -p tcp-logger -- /usr/bin/node -e '
    require(\"node:fs\").writeFileSync(
        \"/tmp/tcp-logger-test.txt\", \"Testing\n\", {flag: \"wx\"}
    );
' 2>&1 | grep -vE '^ +at |^Node.js v|^\$'"
run "ls -l /tmp/tcp-logger-test.txt"
step 07e-passwd
run "sudo -u tcplogger aa-exec -p tcp-logger -- /usr/bin/node -e '
    console.log(require(\"node:fs\").readFileSync(\"/etc/passwd\", \"utf8\"));
' 2>&1 | grep -vE '^ +at |^Node.js v|^\$'"
step 07f-exec
run "sudo -u tcplogger aa-exec -p tcp-logger -- /usr/bin/node -e '
    require(\"node:child_process\").execFileSync(
        \"/usr/bin/id\", {stdio: \"inherit\"}
    );
' 2>&1 | grep -vE '^ +at |^Node.js v|^\$'"
step 07g-compare-without-profile
note "# the same read, /tmp and exec tests WITHOUT the profile (only normal permissions + chattr +a)"
run "sudo -u tcplogger /usr/bin/node -e 'console.log(require(\"node:fs\").readFileSync(\"/var/lib/tcp-logger/received.log\",\"utf8\").split(\"\n\")[0])'"
run "sudo -u tcplogger /usr/bin/node -e 'console.log(require(\"node:fs\").readFileSync(\"/etc/passwd\",\"utf8\").split(\"\n\")[0])'"
run "sudo -u tcplogger /usr/bin/node -e 'require(\"node:child_process\").execFileSync(\"/usr/bin/id\",{stdio:\"inherit\"})'"
rm -f /tmp/tcp-logger-test.txt

step 08-log
run "sudo journalctl -k -b --since '-10min' | grep 'apparmor=\"DENIED\"' | grep 'profile=\"tcp-logger\"' | sed -E 's/^.*audit: //' | tail -8"

echo "== 09 systemd"
step 09a-service
install -m 644 "$REPO/apparmor/tcp-logger.service" /etc/systemd/system/tcp-logger.service
run "cat /etc/systemd/system/tcp-logger.service"
step 09b-start
run "sudo systemctl daemon-reload"
run "sudo systemctl enable --now tcp-logger.service"
sleep 2
run "systemctl status tcp-logger.service --no-pager"
run "sudo journalctl -u tcp-logger.service -b --no-pager | tail -5"
step 09c-check
run "PID=\$(systemctl show -p MainPID --value tcp-logger.service); echo PID=\$PID; sudo cat /proc/\$PID/attr/current; echo"
run "sudo ss -ltnp 'sport = :31234'"
run "printf 'systemd test\n' | nc -N 127.0.0.1 31234"
sleep 1
run "sudo tail /var/lib/tcp-logger/received.log"
run "sudo lsattr /var/lib/tcp-logger/received.log"
step 09d-restart
run "sudo systemctl restart tcp-logger.service"
sleep 2
run "systemctl is-active tcp-logger.service"
run "PID=\$(systemctl show -p MainPID --value tcp-logger.service); sudo cat /proc/\$PID/attr/current; echo"
run "printf 'after restart\n' | nc -N 127.0.0.1 31234; sleep 1; sudo tail -2 /var/lib/tcp-logger/received.log"

chown -R kalle:kalle /home/kalle/w7
echo "done, outputs in $OUT"
ls "$OUT"
