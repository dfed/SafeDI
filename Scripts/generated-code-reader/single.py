"""single.py IN.jsonl(OR made) READ.out TOOL FINAL.tsv: a second look at every finding, with the same app as one module."""
import json,re,sys,subprocess,os,collections
A,R,T,F=sys.argv[1:5]
rows={(r['id'],r['order']):r for r in map(json.loads,open(R))}
W={'WRONG','WINDOW'}
def one(t):
    parts=re.split(r"(?m)^(?=// module: )",t)[1:]
    if len(parts)<2: return None
    names=re.findall(r"(?m)^(?:@\w+ |public |open |final |package |nonisolated |indirect )*(?:class|struct|actor|enum|protocol|typealias) (\w+)",t)
    if len(set(names))<len(names): return None
    plain=lambda p: re.sub(r"(?m)^\s*(?:@\w+ |public |internal )*import \w+[ \t]*\n","",p.split("\n",1)[1])
    body=[plain(p) for p in parts]
    if 'isRoot: true' not in t: body[-1]=body[-1].replace('generateDependencyTree: true','isRoot: true')
    w=parts[-1].split("\n",1)[0]+"\n"+"".join(body)
    w=re.sub(r"generateDependencyTree: true(?:, )?","",w); w=re.sub(r"(?:, )?\bgenerateMock: (?:true|\.\w+)","",w)
    for m in re.findall(r"// module: (\w+)",t): w=re.sub(r"(?<![\w.])%s\.(?=[A-Z])"%m,"",w)
    return re.sub(r"(@Instantiable)\(\)",r"\1",w).replace("@Instantiable(, ","@Instantiable(").replace(", )",")")
n=0; tmp=F+'.one.jsonl'
with open(tmp,'w') as f:
    for l in open(A):
        r=json.loads(l); x=rows.get((r['id'],r['order']))
        if x and x['verdict'] in W:
            w=one(r['text'])
            if w: f.write(json.dumps(dict(id=r['id'],order=r['order'],text=w))+'\n'); n+=1
if n: subprocess.run([os.path.expanduser('~/reader/.build/release/read-generated-code'),T,tmp,F+'.one.out','4'],env=dict(os.environ,LD_LIBRARY_PATH='/opt/swift/usr/lib/swift/linux'),stdout=subprocess.DEVNULL)
two={(r['id'],r['order']):r for r in map(json.loads,open(F+'.one.out'))} if n else {}
c=collections.Counter()
B=['OLDER','NIL','EXTRA','SHARED','SAME-TWICE','WINDOW']
with open(F,'w') as f:
    for k,x in rows.items():
        v=x['verdict']; note=''
        if v in W:
            o=two.get(k)
            what=lambda y:{b+' '+y['first'][b].split(' at ')[0] for b in B if b in y['first']}
            if o is None: note='no one-module form'
            elif o['verdict'] not in W|{'RIGHT','CUT'}: note='one module: '+o['verdict']+' '+o['reason'][:80]
            elif what(x)-what(o): note='confirmed'
            else: v='AS-ONE-MODULE'; note=str(sorted(what(o)))
        c[(v,note if v!='AS-ONE-MODULE' else '')]+=1
        f.write('\t'.join([k[0],k[1],v,note,str(x['first'])])+'\n')
for k,v in c.most_common(): print(v,*k)
