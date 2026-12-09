export PATH=/opt/swift/usr/bin:$PATH HOME=/root TMPDIR=/root/.cache/swattack/genericfill-tmp
cd /home/user/wt-fillplaces
echo "== build $(date -u +%H:%MZ)"
swift build -c release --product SafeDITool > /root/logs/reach-build.log 2>&1; echo "build exit $?"
mkdir -p /root/reach-fc-tool && cp .build/x86_64-unknown-linux-gnu/release/SafeDITool /root/reach-fc-tool/SafeDITool && strings /root/reach-fc-tool/SafeDITool | grep -c PROBEFC8
echo "== done $(date -u +%H:%MZ)"
