#!/usr/bin/env python3
"""Write site/apparmor/index.html and site/nftables/index.html: text + the rendered terminal images."""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def page(title, intro, sections):
    body = []
    for heading, items in sections:
        body.append(f'    <section>\n        <h2>{heading}</h2>')
        for kind, val in items:
            if kind == 'p':
                body.append(f'        <p>{val}</p>')
            else:
                body.append(f'        <a href="{val}.svg"><img src="{val}.svg" alt="{val}" loading="lazy"></a>')
        body.append('    </section>')
    return f'''<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>{title}</title>
    <link rel="stylesheet" href="../style.css">
</head>
<body>
    <header>
        <h1>{title}</h1>
        {intro}
    </header>
{chr(10).join(body)}
</body>
</html>
'''


NOTE = ('<p class="small">The images are terminal views of the <strong>real output</strong> of each command, '
        'captured to text files by the exercise scripts and drawn as images (the raw text files are in the repo '
        'under <code>out/</code>). <a href="../">Back to week 7</a></p>')

apparmor = page('Task A: AppArmor', '<p>The course AppArmor exercise on server A (dev-kalle, Ubuntu 26.04, Node.js 22.22.1, '
                'AppArmor 5.0.2), run with <a href="https://github.com/Keilwii/linux-week7/blob/main/apparmor/run-apparmor.sh">'
                '<code>apparmor/run-apparmor.sh</code></a>.</p>\n        ' + NOTE, [
    ('1-3. Install, user, directories and the application', [
        ('p', 'Node.js, AppArmor tools and netcat installed, system user <code>tcplogger</code> without a shell or home, '
              '<code>/opt/tcp-logger</code> owned by root, the log file owned by tcplogger with mode 640, and '
              '<a href="https://github.com/Keilwii/linux-week7/blob/main/apparmor/server.js"><code>server.js</code></a> '
              'from the guide.'),
        ('i', '01-install'), ('i', '02-users'), ('i', '03-app')]),
    ('4. Running the server without AppArmor', [
        ('p', 'Terminal 1 runs the server as tcplogger, terminal 2 sends lines with <code>nc</code> and reads the log.'),
        ('i', '04a-terminal1'), ('i', '04b-terminal2')]),
    ('5. Append-only attribute and the profile', [
        ('p', 'The log is on ext4, so <code>chattr +a</code> works. The '
              '<a href="https://github.com/Keilwii/linux-week7/blob/main/apparmor/tcp-logger">profile</a> is the one '
              'from the guide plus one addition: Node.js sends SIGINT/SIGTERM to itself when it exits, and under '
              '<code>aa-exec</code> and systemd the process label is the stack <code>tcp-logger//&amp;unconfined</code>, '
              'so <code>signal (send) peer=tcp-logger//&amp;unconfined</code> was needed. Without it '
              '<code>systemctl restart</code> hung for 90 s until systemd sent SIGKILL (found on my first run, the '
              'denial was in the kernel log).'),
        ('i', '05-attribute-and-profile')]),
    ('6. Running the server with the profile', [
        ('p', 'Profile loaded in enforce mode, server started with <code>aa-exec -p tcp-logger</code>. '
              '<code>ps</code> shows the node process confined by <code>tcp-logger</code>, and writing through the '
              'TCP port still works.'),
        ('i', '06a-load'), ('i', '06b-terminal1'), ('i', '06c-terminal2')]),
    ('7. Tests A-F', [
        ('p', '<strong>A</strong> appending works. <strong>B</strong> reading the log is denied by AppArmor '
              '(EACCES, the profile only has <code>w</code>). <strong>C</strong> opening without O_APPEND gives '
              'EPERM: that comes from the <code>chattr +a</code> attribute, shown by running the same test '
              'without the profile. <strong>D</strong> creating a file in /tmp, <strong>E</strong> reading '
              '/etc/passwd and <strong>F</strong> running <code>/usr/bin/id</code> are all denied. The last '
              'image runs B, E and F without the profile, where normal permissions allow them, so the blocks '
              'really come from AppArmor.'),
        ('i', '07a-append'), ('i', '07b-read'), ('i', '07c-no-append-flag'), ('i', '07d-tmp'),
        ('i', '07e-passwd'), ('i', '07f-exec'), ('i', '07g-compare-without-profile')]),
    ('8. Denials in the kernel log', [
        ('p', 'The <code>apparmor="DENIED"</code> lines match the tests: <code>mknod</code> of /tmp/tcp-logger-test.txt, '
              'open of /etc/passwd and the log for reading, and <code>exec</code> of <code>id</code> (on Ubuntu 26.04 '
              '<code>/usr/bin/id</code> points to the Rust coreutils binary). Node.js also tries to read '
              '<code>/proc/version_signature</code> and the resolver config, which the minimal profile denies '
              'without breaking anything.'),
        ('i', '08-log')]),
    ('9. systemd service with the profile', [
        ('p', '<a href="https://github.com/Keilwii/linux-week7/blob/main/apparmor/tcp-logger.service">'
              '<code>tcp-logger.service</code></a> uses <code>AppArmorProfile=tcp-logger</code>, '
              '<code>NoNewPrivileges</code> and an empty capability set. The service is enabled, the main PID is '
              'confined, messages reach the append-only log and a restart is instant.'),
        ('i', '09a-service'), ('i', '09b-start'), ('i', '09c-check'), ('i', '09d-restart')]),
])

nft = page('Task B: nftables', '<p>The course nftables exercise. Protected server: <strong>A</strong> '
           '(dev-kalle, 46.62.229.94, Ubuntu 26.04). Tester: <strong>B</strong> (kallebot, 95.216.189.103, Rocky '
           'Linux 10). A-side script: <a href="https://github.com/Keilwii/linux-week7/blob/main/nftables/run-nftables.sh">'
           '<code>nftables/run-nftables.sh</code></a>, B-side tests: '
           '<a href="https://github.com/Keilwii/linux-week7/blob/main/tools/b-driver.sh"><code>tools/b-driver.sh</code></a>.</p>\n'
           '        <p>Server A also runs Docker (week 6 SearXNG), fail2ban and MariaDB replication to B (week 4), and the '
           'guide warns about Docker. So after the one full <code>nft flush ruleset</code> asked for in section 1, '
           'my configs replace only their own <code>table inet firewall</code> (<code>table … / delete table …</code> '
           'at the top) instead of flushing everything. Docker and fail2ban keep their own tables, the forward chain '
           'lets the SearXNG container out, and 3306 is allowed from B only, replacing the old ufw rule.</p>\n        ' + NOTE, [
    ('1. Old rules and clean start', [
        ('p', 'Before: ufw with its iptables-nft tables, Docker and fail2ban. The old rules are saved, ufw is '
              'disabled, reset and its service disabled, then the whole ruleset is flushed. Docker and fail2ban '
              'are restarted so they recreate their own tables.'),
        ('i', '01-before-and-cleanup')]),
    ('2. Test services, no firewall', [
        ('p', 'nginx on 80/443 and a Python test server on 8080. Port 127.0.0.1:8080 is already used by the '
              'SearXNG container, so the test server listens on the public address. From B, everything answers '
              'and 9090 is <em>closed</em> (RST).'),
        ('i', '02-services'), ('i', 'b01')]),
    ('3. First ruleset: policy drop, SSH, ICMP', [
        ('p', '<a href="https://github.com/Keilwii/linux-week7/blob/main/nftables/base.conf"><code>base.conf</code></a>. '
              'Now from B only SSH is open; 80, 443, 8080 and 9090 are <em>filtered</em> (no answer) and ping still works.'),
        ('i', '03-ruleset'), ('i', 'b02')]),
    ('4. insert vs add, deleting by handle', [
        ('p', '<code>insert</code> puts the HTTP rule at the start of the chain and the page loads on B. Deleting '
              'it by handle blocks it again. <code>add</code> appends the same rule <em>after</em> the final '
              '<code>counter drop</code>, so it is never reached and B still times out: the order of rules matters.'),
        ('i', '04a-insert-http'), ('i', 'b03'), ('i', '04b-delete-http'), ('i', 'b04'), ('i', '04c-rule-order'), ('i', 'b05')]),
    ('5. Source address rules', [
        ('p', 'Port 8080 allowed for B\'s address: works. For a wrong address (192.0.2.123, a documentation address): '
              'B times out. For B\'s /24 network: works again.'),
        ('i', '05a-allow-b'), ('i', 'b06'), ('i', '05b-wrong-ip'), ('i', 'b07'), ('i', '05c-subnet'), ('i', 'b08')]),
    ('6. drop vs reject', [
        ('p', 'With <code>drop</code>, tcpdump on A shows B\'s SYN repeated with no answer and curl waits the full 5 s. '
              'With <code>reject with tcp reset</code>, A answers the SYN immediately with RST and curl fails in 1 ms '
              '("Could not connect"). Drop hides the host better, reject is friendlier to legitimate clients.'),
        ('i', '06a-drop'), ('i', '06a-tcpdump'), ('i', 'b09'), ('i', '06b-reject'), ('i', '06b-tcpdump'), ('i', 'b10')]),
    ('7. Connection tracking', [
        ('p', 'The conntrack table, and the events of one SSH connection from B (NEW, SYN_RECV, ASSURED … CLOSE). '
              'Then A opens a connection to a test server on B port 8000. With the '
              '<code>ct state established,related</code> rule the reply gets in. After deleting that rule the '
              'outgoing request still leaves, but the reply is dropped and curl times out. Restoring the rule fixes it.'),
        ('i', '07a-conntrack'), ('i', '07a-conntrack-events'), ('i', 'b11'), ('i', 'b12'),
        ('i', '07b-ct-before'), ('i', '07c-ct-deleted'), ('i', '07d-ct-restored')]),
    ('8. Counters and logging', [
        ('p', '<a href="https://github.com/Keilwii/linux-week7/blob/main/nftables/log.conf"><code>log.conf</code></a> '
              'adds <code>limit rate 5/second burst 10 packets log prefix "NFT-DROP: "</code> before the final drop. '
              'Counters before and after B\'s ping, nc and nmap scans, and the NFT-DROP lines in the kernel log. '
              'Besides B\'s scan, the log immediately shows random internet scanners hitting closed ports.'),
        ('i', '08a-counters-before'), ('i', 'b14'), ('i', '08b-counters-after'), ('i', '08c-nft-drop-log')]),
    ('9-10. Final firewall and persistence', [
        ('p', '<a href="https://github.com/Keilwii/linux-week7/blob/main/nftables/final.conf"><code>final.conf</code></a> '
              'as <code>/etc/nftables.conf</code>: SSH, HTTP and HTTPS from everywhere (IPv4 and IPv6), 8080 and '
              'MariaDB 3306 only from B, ICMP/ICMPv6, DHCP replies, everything else logged and dropped. '
              '<code>nftables.service</code> is enabled so the rules load at boot. Ubuntu\'s unit runs '
              '<code>nft flush ruleset</code> on stop, which would also delete Docker\'s and fail2ban\'s tables, so a '
              '<a href="https://github.com/Keilwii/linux-week7/blob/main/nftables/nftables-override.conf">drop-in</a> '
              'makes stop remove only <code>table inet firewall</code>. After <code>systemctl restart nftables</code> '
              'all seven tables are still there.'),
        ('i', '09-10-final'), ('i', '10-final-ruleset'),
        ('p', 'Final test from B: 22, 80, 443 and 8080 open, 9090 filtered, UDP 5000 dropped (and logged above), '
              'ping works. From any other address 8080 and 3306 time out.'),
        ('i', 'b15'), ('i', '10b-final-counters'),
        ('p', '<strong>Reboot test.</strong> After <code>sudo reboot</code> the firewall was loaded by '
              '<code>nftables.service</code> at boot, ufw stays off, and Docker, fail2ban, nginx, the AppArmor logger '
              'and the replication from B came back. From B: 22, 80, 443 and 3306 open, 8080 <em>closed</em> (allowed '
              'for B, but the temporary test server is gone), 9090 filtered. From anywhere else 8080 and 3306 time out.'),
        ('i', '11-after-reboot'), ('i', 'b16')]),
])

(ROOT / 'site/apparmor/index.html').write_text(apparmor)
(ROOT / 'site/nftables/index.html').write_text(nft)
print('ok')
