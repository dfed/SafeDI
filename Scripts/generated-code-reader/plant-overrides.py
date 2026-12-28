"""plants one fault a text into the mocks our version writes: python3 -I plant.py CONTROL OUT
nil: a line `let <label> = nil` taken out where the mock's own setting of that label is in reach, so the name falls through to it
fresh: a place beneath entered with a new configuration in place of the one the test set
slot: the same, entered under another number too, so later rounds don't find the first one"""
import json,re,sys,random,hashlib
def mocks(t):
    """(first,last) line of each mock function"""
    L=t.split('\n'); out=[]
    for n,l in enumerate(L):
        m=re.match(r'( *)(?:@\w+ |public |package |nonisolated )*static func (?:mock|__safeDI_mock)\(',l)
        if m:
            e=next((k for k in range(n+1,len(L)) if L[k]==m[1]+'}'),None)
            if e: out.append((n,e))
    return L,out
C=[json.loads(l) for l in open(sys.argv[1])]; w=open(sys.argv[2],'w'); n={}
for r in C:
    spots=[]
    for f,t in r['made'].items():
        L,M=mocks(t)
        for a,b in M:
            sig={}
            for k in range(a,b):
                m=re.search(r'func (`?\w+`?)\(.*__safeDI_entered: __safeDI_(?:Sendable)?Entered<([\w.]+)\.SafeDIMockConfiguration>',L[k])
                if m: sig[m[1]]=m[2]
                m=re.search(r'func (`?\w+`?)\(.*__safeDI_entered: __safeDI_(?:Sendable)?Entered<(__safeDI_\w+_MockConfiguration)>',L[k])
                if m: sig[m[1]]='='+m[2]
            outer={m[1] for k in range(a,b) for m in [re.match(r'        let (\w+)(?::[^=]*)? = safeDIOverrides\.\1$',L[k])] if m}
            for k in range(a,b):
                m=re.match(r' {12,}let (\w+): [^=]*= nil$',L[k])
                if m and m[1] in outer: spots.append(('nil',f,k,None))
                for m in re.finditer(r'(\w+)\((?:\w+: [\w.]+, )*__safeDI_entered: __safeDI_entered\.entering\((\d+), (\w+__overrides|__safeDI_entered\.configuration\.\w+)([,)])',L[k]):
                    if m[1] in sig:
                        new=sig[m[1]][1:]+'()' if sig[m[1]][0]=='=' else sig[m[1]]+'.SafeDIMockConfiguration()'
                        x=L[k][:m.start(3)]+new+L[k][m.end(3):]; spots.append(('fresh',f,k,x))
                        spots.append(('slot',f,k,x[:m.start(2)]+'97'+x[m.end(2):]))
    for kind in('nil','fresh','slot'):
        S=[s for s in spots if s[0]==kind]; rnd=random.Random(r['id']+kind)
        for j,(_,f,k,x) in enumerate(rnd.sample(S,min(2,len(S)))):
            q=dict(r); L=r['made'][f].split('\n'); old=L[k]
            if x is None: del L[k]
            else: L[k]=x
            q['made']=dict(r['made']); q['made'][f]='\n'.join(L); q['id']=f"{r['id']}.{kind}{j}"; q['planted']=f'{f}:{k+1}: {old.strip()}'
            w.write(json.dumps(q)+'\n'); n[kind]=n.get(kind,0)+1
print(n)
