#!/bin/bash
# Mini job (facts-core lane): seam modules I800 Feature, SC400 Feature and SC400 Mid, generate wall time and CPU time of
# 2.4.6 (built here from its tag, and the published binary), speed plus the box (the "before"), and the trims head.
# All three built here with one compiler and one set of flags. One sitting, nothing else running. Writes only under $WORK.
# Usage: bash mini-seams-job.sh SAFEDI_CHECKOUT [RUNS]
# Prints one line per tool and module: median wall s, median CPU s (user + sys, the one-thread measure), min/max wall,
# ratios to 2.4.6 built here, and output hashes (must be one hash per module across all tools).
set -euo pipefail
repo=$(cd "${1:?checkout}" && pwd); runs=${2:-15}
before_sha=493f9a43d0b3a494177193a6a3fae82a1110bbbe   # speed + box (claude/project-thread-vuek0l-a300)
head_sha=25e6ee05b840c7b3cfac53165343d000b0d7b013                          # trims (claude/facts-seam-trims)
here=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-$HOME/Library/Caches/SafeDISeamTrims}
mkdir -p "$WORK"; cd "$WORK"
export TMPDIR=$WORK/tmp; mkdir -p "$TMPDIR"
rm -rf src; mkdir src; cp -R "$here/I800" "$here/SC400" src/
for m in I800/Feature SC400/Feature SC400/Mid; do printf %s "$PWD/src/$m/Types.swift" > "src/$m.csv"; done
[[ -x tpub246 ]] || { curl -sSfL -o tpub246 https://github.com/dfed/SafeDI/releases/download/2.4.6/SafeDITool-macos-arm64; chmod +x tpub246; }
git -C "$repo" fetch -q origin tag 2.4.6 claude/project-thread-vuek0l-a300 claude/facts-seam-trims
build() { # ref name
  [[ -x $2 ]] && return
  rm -rf wt; git -C "$repo" worktree add -f --detach "$WORK/wt" "$1"
  local traits=(--traits sourceBuild); grep -q sourceBuild wt/Package.swift || traits=()
  (cd wt && xcrun swift build -c release --product SafeDITool ${traits[@]+"${traits[@]}"} --arch arm64 -Xswiftc -Xfrontend -Xswiftc -internalize-at-link -Xlinker -dead_strip)
  cp "$(cd wt && xcrun swift build -c release --product SafeDITool ${traits[@]+"${traits[@]}"} --arch arm64 --show-bin-path)/SafeDITool" "$2"
  strip -rSTx "$2"
  git -C "$repo" worktree remove --force "$WORK/wt"
}
build 2.4.6 t246
build "$before_sha" tbefore
build "$head_sha" thead
one() { # tool shape module
  local o="$WORK/out/$1/$2"; mkdir -p "$o"; local extra=()
  if [[ $3 == Mid ]]; then echo "$o/Feature.safedi" > "$o/Mid.dep.csv"; extra=(--dependent-module-info-file-path "$o/Mid.dep.csv" --transitive-module-info-file-path "$o/Mid.dep.csv"); fi
  python3 - "$@" "$o" ${extra[@]+"${extra[@]}"} <<'PY'
import os,sys,time,resource,subprocess,hashlib
t,shape,m,o=sys.argv[1:5]; extra=sys.argv[5:]
cmd=['./'+t,'generate',f'src/{shape}/{m}.csv','--combined-output',f'{o}/{m}.swift','--module-info-output',f'{o}/{m}.safedi','--active-compilation-conditions','DEBUG','--module-name',m,'--package-name','GenerateTimeCheck']+extra
r0=resource.getrusage(resource.RUSAGE_CHILDREN); s=time.time()
subprocess.run(cmd,check=True,stdout=subprocess.DEVNULL)
w=time.time()-s; r1=resource.getrusage(resource.RUSAGE_CHILDREN)
cpu=(r1.ru_utime-r0.ru_utime)+(r1.ru_stime-r0.ru_stime)
h=hashlib.sha1(open(f'{o}/{m}.swift','rb').read()).hexdigest()[:12]
print(f"{t} {shape}-{m} {w:.4f} {cpu:.4f} {h}")
PY
}
rm -f samples.txt
for t in t246 tpub246 tbefore thead; do one $t I800 Feature >/dev/null; one $t SC400 Feature >/dev/null; done   # warm-up
for ((r = 0; r < runs; r++)); do
  for t in t246 tpub246 tbefore thead; do
    for spec in I800:Feature SC400:Feature SC400:Mid; do one $t "${spec%%:*}" "${spec##*:}" >> samples.txt; done
  done
done
python3 - samples.txt <<'PY'
import sys,statistics,collections
d=collections.defaultdict(list); hs=collections.defaultdict(set)
for l in open(sys.argv[1]):
    t,m,w,c,h=l.split(); d[(m,t)].append((float(w),float(c))); hs[m].add(h)
for m in sorted({m for m,_ in d}):
    bw=statistics.median(x for x,_ in d[(m,'t246')]); bc=statistics.median(y for _,y in d[(m,'t246')])
    for t in ['t246','tpub246','tbefore','thead']:
        v=d[(m,t)]; w=[x for x,_ in v]; c=[y for _,y in v]
        print(f"{m:14s} {t:8s} wall {statistics.median(w):.3f} s ({statistics.median(w)/bw:.2f}x)  cpu {statistics.median(c):.3f} s ({statistics.median(c)/bc:.2f}x)  wall min {min(w):.3f} max {max(w):.3f}  n={len(v)}")
    print(f"{m:14s} output hashes: {','.join(sorted(hs[m]))} ({'IDENTICAL' if len(hs[m])==1 else 'DIFFER'})")
PY
