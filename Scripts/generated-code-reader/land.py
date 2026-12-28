"""land.py NEW OLD[,OLD...] FOLDER APPS.jsonl...: reads every app on NEW, reads again on each OLD what isn't right on NEW, and lists what NEW gets wrong at other places than an OLD.
NEW and OLD are SafeDITool files in the folder TOOLS names, and the program is built beside this file. For another NEW, take another FOLDER."""
import json,os,subprocess,sys,collections
new,old,folder,*lists=sys.argv[1:]
os.makedirs(folder,exist_ok=True); os.makedirs('/dev/shm/rg',exist_ok=True)
E=dict(os.environ,TMPDIR='/dev/shm/rg',STATES='5000')
def read(tool,apps,out,keep=None):
    e=dict(E,**({'KEEP':keep} if keep else {}))
    subprocess.run([os.path.join(os.path.dirname(os.path.abspath(__file__)),'.build/release/read-generated-code'),os.path.join(os.environ['TOOLS'],tool),apps,out,'4'],env=e,check=True)
def rows(p): return {(r['id'],r['order']):r for r in map(json.loads,open(p))}
total=collections.Counter(); worse=[]
for l in lists:
    n=os.path.basename(l).split('.')[0]; a=f'{folder}/{n}.new.out'
    if not os.path.exists(a+'.done'):
        read(new,l,a,f'{folder}/{n}.new.made.jsonl'); open(a+'.done','w').close()
    R=rows(a); bad={k for k,r in R.items() if r['verdict'] not in('RIGHT','NO-ROOT')}
    s=f'{folder}/{n}.bad.jsonl'
    with open(s,'w') as f:
        for x in open(l):
            r=json.loads(x)
            if (r['id'],r['order']) in bad: f.write(x)
    for name in old.split(','):
        b=f'{folder}/{n}.{name}.out'; read(name,s,b); O=rows(b)
        for k,r in R.items():
            o=O.get(k)
            total[(name,r['verdict'],o['verdict'] if o else 'not run')]+=1
            if o and (r['verdict']!=o['verdict'] or set(r['all'])-set(o['all'])): worse.append((n,*k,r['verdict'],name,o['verdict'],(sorted(set(r['all'])-set(o['all'])) or [r['reason']])[0][:300]))
with open(folder+'/differences.tsv','w') as f:
    for w in worse: f.write('\t'.join(x.replace('\n',' ').replace('\t',' ') for x in w)+'\n')
for k,v in total.most_common(): print(v,'new',k[1],'|',k[0],k[2])
print(len(worse),'to look at in',folder+'/differences.tsv')
