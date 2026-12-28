"""join-versions.py OUT OURS 412 246: puts the code that two older versions write for the same texts beside ours, under `others`."""
import json,sys
out,a,b,c=sys.argv[1:5]
def rd(f):
    d={}
    for l in open(f):
        r=json.loads(l); d[(r['id'],r.get('order'))]=r
    return d
A,B,C=map(rd,(a,b,c))
with open(out,'w') as o:
    for k,r in A.items():
        r['others']={n:x[k]['made'] for n,x in (('412',B),('246',C)) if k in x and x[k].get('made')}
        o.write(json.dumps(r)+'\n')
