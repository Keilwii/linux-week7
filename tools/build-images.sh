#!/usr/bin/env bash
# Render the captured outputs (out/) into terminal images for the web pages (site/).
set -euo pipefail
cd "$(dirname "$0")/.."
R="python3 tools/render_svg.py"
A="kalle@dev-kalle: ~  (server A)"
B="kalle@kallebot: ~  (server B, tester)"
mkdir -p site/apparmor site/nftables
for f in out/apparmor/*.txt; do
    n=$(basename "$f" .txt); t="$A"
    case $n in *terminal1) t="$A - terminal 1";; *terminal2) t="$A - terminal 2";; esac
    $R "$f" "site/apparmor/$n.svg" "$t"
done
for f in out/nftables/*.txt; do
    n=$(basename "$f" .txt); t="$A"
    case $n in *tcpdump|*events) t="$A - terminal 2";; esac
    if [[ $n == 08c-nft-drop-log ]]; then
        total=$(($(wc -l < "$f") - 1))
        { head -31 "$f"; echo "# ... $((total - 30)) more NFT-DROP lines in 90 seconds (full log: out/nftables/08c-nft-drop-log.txt in the repo)"; } > /tmp/w7-08c.txt
        f=/tmp/w7-08c.txt
    fi
    $R "$f" "site/nftables/$n.svg" "$t"
done
for f in out/b/*.txt; do $R "$f" "site/nftables/$(basename "$f" .txt).svg" "$B"; done
ls site/apparmor site/nftables | wc -l
