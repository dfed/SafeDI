bash /root/reach-fc-build.sh
echo "== corpus sweep $(date -u +%H:%MZ)"
xargs -P 4 -I{} bash /root/reach-fc-one.sh {} < /root/reach-work-list.txt > /root/logs/reach-fc-corpus.tsv
echo "== unit sweep $(date -u +%H:%MZ)"
xargs -P 4 -I{} bash /root/reach-fc-unit-one.sh {} < /root/reach-unit-list.txt > /root/logs/reach-fc-unit.tsv
echo "== done $(date -u +%H:%MZ)"
for f in corpus unit; do echo "-- $f"; cut -f2 /root/logs/reach-fc-$f.tsv | sort | uniq -c; for m in PROBEFC809 PROBEFC858; do echo "$m graphs: $(grep -c $m /root/logs/reach-fc-$f.tsv)"; done; done
grep -h -P '\treach\t' /root/logs/reach-fc-corpus.tsv /root/logs/reach-fc-unit.tsv | head -30
