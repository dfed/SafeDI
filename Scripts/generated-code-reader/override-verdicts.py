"""One verdict per text from the reader's answers. python3 -I verdict.py DIR OUT
Reads in, ov.out, m.{1,passed,required}, mm.{…}.{412,246}."""
import json,os,re,sys,collections
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from override_differences import st,N
D,OUT=sys.argv[1],sys.argv[2]; V4,V2='bc7985a62','785b6ef88'
WR=re.compile(r'(?:any |some )?([\w.]+)')
def types(text):
    """label -> type an object of it is made as, per type"""
    T=collections.defaultdict(dict); ful={}; cur=None
    pend=""
    text=re.sub(r'//[^\n]*','',text)
    for m in re.finditer(r'@Instantiable\s*(\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\))?|(?:class|struct|actor|enum|extension)\s+(\w+)|@(?:Instantiated|Received|Forwarded)\s*(\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\))?[^\n]*?\blet\s+(\w+)\s*:\s*([^\n]+)',text):
        if m[2]:
            cur=m[2]; ful.setdefault(cur,cur)
            if pend: 
                for p in re.findall(r'(?:any )?(\w+)\)?\.self',pend): ful.setdefault(p,cur)
            pend=''
        elif m[4]:
            by=re.search(r'fulfilledByType:\s*"([\w.]+)',m[3] or ''); t=m[5]
            t=re.sub(r'\b(?:Sendable)?(?:Instantiator|LazilyInstantiated)<(.*)>',r'\1',t)
            t=re.sub(r'\b(?:Sendable)?ErasedInstantiator<(?:\([^()]*\)|[\w.]+),\s*(.*)>',r'\1',t)
            x=re.findall(r'\w+',t.replace('any ','').replace('(',' ')); T[cur][m[4]]=by[1].split('.')[-1] if by else x[0] if x else ''
        else: pend=m[1] or ''
    return T,ful
def steps(way): return [q for q in re.split(r'[/.]',way) if q]
def onpath(tf,mock,way,place,entry):
    """Whether the entry's own path, from the mock's type on, ends at this place: walked from the start or after the loop came back to that type."""
    T,F=tf; own=mock.split('.')[-2]; w=way[len('/'+mock):] if way.startswith('/'+mock) else way
    s=steps(w)
    if place!='()': s=[q for q in s if q!='()']+[place.split('.')[-1]]
    e=[q for q in entry.split('.')]
    if place=='()' and s[-1:]!=['()']: s.append('()')
    s=[q.rstrip('^') for q in s]
    if len(e)>len(s) or s[len(s)-len(e):]!=e: return False
    t=own
    for q in s[:len(s)-len(e)]:
        t=T.get(t,{}).get(q); t=F.get(t,t)
        if t is None: return False
    return t==own
def load(f):
    R=collections.defaultdict(dict)
    for l in open(f):
        r=json.loads(l); a,_,b=r['id'].partition('#'); R[a][b]=r
    return R
REL=re.compile(r'(?:nearest|older|other|from the mock)$')
PLAIN=lambda q: re.sub(r'\b(?:closure|builder|lazy) (?=SET )','',N(q))
def verdict(r,M):
    absent=set() if r.get('others') is None else {'412','246'}-set(r['others'])  # versions that write no code for this app
    I=[]  # (rank, kind, mock, setting, place, note)
    tf=types(r['text']); O=r.get('overrides') or []
    un=collections.defaultdict(set); R4={}
    for x in O:
        if x['mock'].endswith('__safeDI_mockBuilder'): continue
        v=x['verdict']
        if v=='NO-MOCK' or 'NOT-READ' in v:
            un[x['mock']].add(x['against'])
            if v.startswith('NOT-READ'): I.append((5,'NOT-READ',x['mock'],x['set'],'',v))
    diff={}; at4=set(); rel={}; new=collections.defaultdict(set)
    own={x['mock']:x['differences'][1] for x in O if x['verdict']=='READ' and len(x['differences'])>1}
    for x in O:
        if x['mock'].endswith('__safeDI_mockBuilder'): continue
        if x['verdict']=='DIFFERS':
            for w,p,a,b,t in x['differences']:
                k=(x['mock'],x['set'],w,p,t); rel[k]=(REL.findall(a) or [''])[0]; diff.setdefault(k,{})['ours']=PLAIN(a); diff[k][x['against']]=PLAIN(b)
                if x['against']=='412': at4.add((x['mock'],x['set'],p))
                if x['against']=='412' and p.startswith('opening ') and a=='yes': new[x['mock'],x['set']].add(w+'/'+p[8:])
        if x['verdict']=='REACHES-NOBODY':
            others={'412','246'}-un[x['mock']]-absent; also=set(x['against'].split('+'))
            if not others: I.append((5,'REACHES NOBODY, NOTHING TO COMPARE WITH',x['mock'],x['set'],'',''))
            elif not others-also or '412' in also: I.append((2,'REACHES NOBODY, AS ON 412' if '412' in also else 'REACHES NOBODY, AS ON 2.4.6',x['mock'],x['set'],'','' if '412' in also else '412 has no such mock'))
            else: I.append((9,'LOST',x['mock'],x['set'],'the value reaches no type at all',''))
    base={(k[0],k[2],k[3]) for k in diff if k[1]=='nothing'}
    for k,v in diff.items():
        m,s,w,p,t=k; o,f,g=v['ours'],v.get('412',v['ours']),v.get('246',v['ours'])
        no4='412' in un[m] or '412' in absent; no2='246' in un[m] or '246' in absent
        if p.startswith('opening '): continue
        ref=f
        if f=='not there' or no4: ref=g if not no2 else None
        how=rel[k]
        def handed(o):
            """What a value that the other version doesn't have is: judged against the nearest one like any other."""
            if t=='received only if available' or t.startswith('instantiated only') or how: pass
            else: return 1  # made here, as declared
            if s=='everything' or o.startswith('SET'):
                mine=[q for q in own.get(m,[]) if onpath(tf,m,w,p,q)] if s=='everything' else [s] if onpath(tf,m,w,p,s) else []
                if mine: return 1 if o.startswith('SET') and e(o) in mine else 8
            if how=='nearest': return 1
            if how in('older','other'): return 5 if o.split(' ')[0] in('builder','lazy','closure') else 8  # a builder may be another object that makes the same
            if how=='from the mock' and o.startswith('SET') and '.' not in e(o): return 1
            if how=='from the mock' and o.split(' ')[0]==p.split('.')[-1]: return 1  # the mock's own parameter of that name
            return 1 if not how and o in('object','builder','lazy') and t.startswith('instantiated') else 5
        KIND={8:'WRONG VALUE',5:'NOT-READ'}
        if ref is None or ref=='not there':
            a0,a1=st(o); e=lambda q:q[4:].split(' ')[0].removesuffix('()') if not q.endswith('.()') and not ' ()' in q else q[4:].split(' ')[0]
            if a1 in('nil','not there') or p=='()' or p.endswith('.()'): continue
            if s!='nothing' and (m,w,p) in base and not a1.startswith('SET'): continue
            h=handed(a1)
            if how=='from the mock' and not a1.startswith('SET'): continue  # nothing above declares it, and the reading by one module has judged it
            if h!=1: I.append((h,KIND[h],m,s,f'{p} at {w}',f'{a1} {how}; 412: not there'))
            continue
        if ref==o: continue
        both=(f==g) or no2 or no4 or f=='not there'
        (a0,a1),(b0,b1)=st(o),st(ref); place=f'{p} at {w}'
        aS=a1.startswith('SET'); bS=b1.startswith('SET')
        e=lambda q:q[4:].split(' ')[0].removesuffix('()') if not q.endswith('.()') and not ' ()' in q else q[4:].split(' ')[0]
        nt='' if both else 'as on 2.4.6'
        if not aS and not bS:
            if a1==b1:
                if a0 and not b0 and a0==s or (b0 and not a0): continue # told at the type's own ()
                continue
            ra=a1.split(' ')[-1]; rb=b1.split(' ')[-1]
            if s!='nothing' and (m,w,p) in base: continue
            bad={'other','older','nil'}
            if ra in bad and rb not in bad: I.append((8,'WRONG VALUE',m,s,place,f'{a1}; 412: {b1}'+(' ; '+nt if nt else '')))
            elif rb=='nil' and handed(a1)!=1: h=handed(a1); I.append((h,KIND[h],m,s,place,f'{a1}; 412: {b1}, and what is right can\'t be told' if h==5 else f'{a1}; 412: {b1}'))
            elif rb in bad and ra not in bad: I.append((1,'BETTER',m,s,place,f'{a1}; 412: {b1}'))
            elif ra=='nearest' and rb=='nearest': I.append((0,'ANOTHER NAME',m,s,place,f'{a1}; 412: {b1}'))
            elif ra=='mock' and rb=='mock': I.append((5,'NOT-READ',m,s,place,f'{a1}; 412: {b1}, and which is right can\'t be told'))
            else: I.append((4,'DIFFERS',m,s,place,f'{a1}; 412: {b1}'))
        elif bS and not aS:
            if onpath(tf,m,w,p,e(b1)) or (both and not no4): I.append((9,'LOST',m,s,place,f'{a1}; 412: {b1}'))
            else: I.append((1,'LATER ROUND',m,s,place,f'{a1}; 412: {b1} {nt}'))
        elif aS and not bS:
            if b1=='nil':
                h=handed(a1); I.append((h,KIND.get(h,'GAIN'),m,s,place,f'{a1} {how}; 412: nil'))
            elif onpath(tf,m,w,p,e(a1)): I.append((1,'BETTER',m,s,place,f'{a1}; 412: {b1}'))
            elif not both: I.append((1,'AS 2.4.6',m,s,place,f'{a1}; 412: {b1}'))
            elif no4 and not any(onpath(tf,m,w,p,q) for q in own.get(m,[])): I.append((5,'NOT-READ',m,s,place,f'{a1}; 2.4.6: {b1}, 412 has no such mock, and the place has no setting of its own'))
            else: I.append((9,'REACHES TOO FAR',m,s,place,f'{a1}; 412: {b1}'))
        elif a1!=b1:
            A,B=onpath(tf,m,w,p,e(a1)),onpath(tf,m,w,p,e(b1))
            if A and not B: I.append((1,'BETTER',m,s,place,f'{a1}; 412: {b1}'))
            elif B: I.append((9,'ANOTHER OVERRIDE',m,s,place,f'{a1}; 412: {b1}'))
            elif not both: I.append((1,'AS 2.4.6',m,s,place,f'{a1}; 412: {b1}'))
            else: I.append((9,'ANOTHER OVERRIDE',m,s,place,f'{a1}; 412: {b1}'))
    for x in O:
        if x['verdict']=='WRONG' and not x['mock'].endswith('mockBuilder'):
            for q in (y for d in x['differences'] for y in d):
                at=q.split(' at ')[1].split(' ')[0] if ' at ' in q else ''; isNew=any(at==z or at.startswith((z+'/',z+'.')) for z in new[x['mock'],x['set']])
                p=q.split(' at ')[0].split(' ')[1].rstrip(',')
                if (x['mock'],x['set'],p) in at4 or isNew or '412' in un[x['mock']]|absent: I.append((6 if (x['mock'],x['set'],p) in at4 or isNew else 3,'WRONG BY ONE MODULE',x['mock'],x['set'],q,''))
                else: I.append((3,'WRONG, THE SAME ON 412',x['mock'],x['set'],q,''))
    key=lambda r:{(q.split(' ')[0],q.split(' ')[1].rstrip(',')) for q in (r.get('all') or [])}
    for mode in('1','passed','required'):
        A,B,C=(M[mode+w].get(r['id'],{}) for w in('','4','2'))
        for n,x in A.items():
            if x['verdict']!='WRONG': continue
            b,c=B.get(n),C.get(n)
            for kind,p in sorted(key(x)):
                q=next(z for z in x['all'] if z.startswith(kind+' '+p))
                if b and b['verdict']=='WRONG' and (kind,p) in key(b): I.append((3,'WRONG, THE SAME ON 412',n,'passed',q,''))
                elif b and b['verdict'] in('RIGHT','WRONG'): I.append((8,'WRONG VALUE',n,'passed' if mode!='1' else 'nothing',q,'412 right'+('; as on 2.4.6' if c and (kind,p) in key(c) else '')))
                else: I.append((3 if c and (kind,p) in key(c) else 6,'WRONG BY ONE MODULE',n,'passed',q,'412 has no such mock'+('; as on 2.4.6' if c and (kind,p) in key(c) else '')))
    top=max((i[0] for i in I),default=0)
    v='WRONG' if top>=6 else 'NOT-READ' if top==5 else 'DIFFERS' if top==4 else 'WRONG-AS-ON-412' if top in(2,3) else 'RIGHT'
    return v,sorted(I,key=lambda i:(-i[0],i[1:4]))
def on412(r,M):
    """What the comparison with 412 rests on, also where the verdict is RIGHT."""
    if '412' not in (r.get('others') or {}): return 'writes no code for it'
    O=[x for x in r.get('overrides') or [] if x['against']=='412']
    if any('NOT-READ' in x['verdict'] for x in O): return 'not read'
    n=sorted({x['mock'] for x in O if x['verdict']=='NO-MOCK'})
    kinds=[k for k,m in(('its values differ',[x for x in O if x['verdict']=='DIFFERS']),('its settings differ',[x for x in O if x['verdict'].startswith('ONLY')])) if m]
    if any(x['verdict']=='WRONG' for m in('1','passed','required') for x in M[m+'4'].get(r['id'],{}).values()): kinds.append('wrong without overrides')
    if n: kinds.append('no '+', '.join(n[:3]))
    return ', '.join(kinds) or 'the same'
if __name__=='__main__':
    M={m+w:load(f'{D}/{f}') for m in('1','passed','required') for w,f in(('',f'm.{m}'),('4',f'mm.{m}.{V4}'),('2',f'mm.{m}.{V2}'))}
    T={}
    for l in open(D+'/in'):
        r=json.loads(l); T[r['id']]=(r['text'],sorted(r.get('others') or {}))
    C=collections.Counter(); o=open(OUT,'w'); o.write('id\tverdict\ton 412\tkind\tmock\tset\tplace\tours; the other\n')
    for r in sorted((json.loads(l) for l in open(D+'/ov.out')),key=lambda r:r['id']):
        r['text'],r['others']=T[r['id']]; v,I=verdict(r,M); C[v]+=1
        ks=[]; 
        for i in I:
            if i[1] not in [k[1] for k in ks]: ks.append(i)
        i=ks[0] if ks else (0,'','','','','')
        more='; also: '+', '.join(k[1] for k in ks[1:]) if ks[1:] else ''
        o.write('\t'.join([r['id'],v,on412(r,M),*[str(q) for q in i[1:]]])+more+'\n')
    print(C)
