import json,glob,sys,collections,re
N=lambda s: re.sub(r'(?<!in )(SET [\w.]+(?:\.\(\))?|SET \(\)) (nearest|older|other|from the mock)',r'\1',s)
def st(a):
    q=re.match(r'(\[in SET [^\]]+\] )(.*)',a); return (q[1][8:-2],q[2]) if q else ('',a)
def rows(r):
    """place rows that differ from 412: (mock,set,way,place,trait,ours,412,246)"""
    O=r.get('overrides') or []; D={}; nm=collections.defaultdict(set)
    for x in O:
        if x['verdict']=='NO-MOCK' or 'NOT-READ' in x['verdict'] or x['verdict'].startswith('ONLY'): nm[x['mock']].add(x['against'])
    for x in O:
        if x['verdict']=='DIFFERS':
            for w,p,a,b,t in x['differences']:
                D.setdefault((x['mock'],x['set'],w,p,t),{})['ours']=N(a); D[(x['mock'],x['set'],w,p,t)][x['against']]=N(b)
    base={(k[0],k[2],k[3]):v for k,v in D.items() if k[1]=='nothing'}
    for k,v in D.items():
        o=v['ours']; f=v.get('412',o); s=v.get('246',o)
        if k[1]!='nothing' and (k[0],k[2],k[3]) in base and 'SET' not in o+f: continue
        if f==o: continue
        yield k,o,f,s,nm[k[0]]
def kind(k,o,f,s):
    a,b,c=st(o),st(f),st(s)
    who='=246' if o==s else '246=412' if f==s else 'all differ'
    if a[1]==b[1]: x='only made-by differs '+('ours set' if a[0] else '')+(' 412 set' if b[0] else '')
    elif a[1].startswith('SET') and not b[1].startswith('SET'): x='ours SET, 412 '+('nil' if b[1]=='nil' else 'not there' if b[1]=='not there' else 'other')
    elif b[1].startswith('SET') and not a[1].startswith('SET'): x='412 SET, ours '+('nil' if a[1]=='nil' else 'not there' if a[1]=='not there' else 'other')
    elif a[1].startswith('SET'): x='both SET, differently'
    else: x='no SET: '+re.sub(r'\w+_\w+','_',a[1])[:30]+' / '+re.sub(r'\w+_\w+','_',b[1])[:30]
    return ('nothing' if k[1]=='nothing' else 'set',x,k[4],who)
if __name__=='__main__':
    C=collections.Counter(); ex={}
    for f in sorted(q for g in sys.argv[1:] for q in glob.glob(g)):
        for l in open(f):
            r=json.loads(l); ks=set()
            for k,o,ff,s,nm in rows(r):
                q=kind(k,o,ff,s)
                if q not in ks: ks.add(q); C[q]+=1; ex.setdefault(q,[]).append((f[-10:-4],r['id'][:8],k,o,ff,s))
    for q,n in C.most_common(): print(n,q,'\n      ',*ex[q][:2],sep='  ')
