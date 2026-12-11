# Linux course week 7: AppArmor, nftables, CISA and CVEs

Live: http://46.62.229.94/viikko7/ (server A, dev-kalle, Ubuntu 26.04). Tester: server B, kallebot, Rocky Linux 10.

| Task | Page | Files |
|---|---|---|
| A AppArmor | /viikko7/apparmor/ | `apparmor/server.js`, `apparmor/tcp-logger` (profile), `apparmor/tcp-logger.service`, `apparmor/run-apparmor.sh` |
| B nftables | /viikko7/nftables/ | `nftables/{base,log,final}.conf`, `nftables/nftables-override.conf`, `nftables/run-nftables.sh`, `tools/b-driver.sh` |
| C CISA KEV | /viikko7/cisa/tehtava-c.html | `site/cisa/tehtava-c.html` |
| D Node.js + nginx CVEs | /viikko7/cisa/tehtava-d.html | `site/cisa/tehtava-d.html` |

How it ran: `sudo bash apparmor/run-apparmor.sh && sudo bash nftables/run-nftables.sh` on server A,
while `tools/b-driver.sh out/b` on a laptop ran server B's tests over SSH when A asked for them
(handshake files `~/w7/sync/want-N` / `done-N`). Every command and its real output is in `out/`;
`tools/build-images.sh` draws them as terminal SVGs and `tools/build-pages.py` writes the pages.

Notes:
- The firewall replaces only `table inet firewall`, never `flush ruleset` after the first cleanup, because
  Docker (week 6 SearXNG) and fail2ban keep their own tables. MariaDB 3306 is allowed from server B only (week 4 replication).
- Ubuntu's `nftables.service` flushes the whole ruleset on stop; the drop-in makes it delete only our table.
- The AppArmor profile allows `signal (send) peer=tcp-logger//&unconfined`: Node.js re-raises its exit signal and the
  process label under aa-exec/systemd is that stack, otherwise `systemctl restart` waits 90 s for SIGKILL.
