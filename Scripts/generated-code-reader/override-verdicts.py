"""One verdict per text from the reader's answers. python3 -I verdict.py DIR OUT
Reads in, ov.out, m.{1,passed,required}, mm.{…}.{412,246}, and for production code p and pp.{412,246}."""
import json,os,re,sys,collections
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from override_differences import st,N
from override_places import expected,declarer,itself,typeat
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
    diff={}; worse={}; at4=set(); rel={}; new=collections.defaultdict(set)
    own={x['mock']:x['differences'][1] for x in O if x['verdict']=='READ' and len(x['differences'])>1}
    for x in O:
        if x['mock'].endswith('__safeDI_mockBuilder'): continue
        if x['verdict']=='DIFFERS':
            for w,p,a,b,t in x['differences']:
                k=(x['mock'],x['set'],w,p,t); worse[k]=worse.get(k) or x['against']=='412' and b.endswith(('older','other')); rel[k]=(REL.findall(a) or [''])[0]; diff.setdefault(k,{})['ours']=PLAIN(a); diff[k][x['against']]=PLAIN(b)
                if x['against']=='412': at4.add((x['mock'],x['set'],p))
                if x['against']=='412' and p.startswith('opening ') and a=='yes': new[x['mock'],x['set']].add(w+'/'+p[8:])
        if x['verdict']=='REACHES-NOBODY':
            others={'412','246'}-un[x['mock']]-absent; also=set(x['against'].split('+'))
            if not others: I.append((5,'REACHES NOBODY, NOTHING TO COMPARE WITH',x['mock'],x['set'],'',''))
            elif not others-also or '412' in also: I.append((2,'REACHES NOBODY, AS ON 412' if '412' in also else 'REACHES NOBODY, AS ON 2.4.6',x['mock'],x['set'],'','' if '412' in also else '412 has no such mock'))
            else: I.append((9,'LOST',x['mock'],x['set'],'the value reaches no type at all',''))
    if absent=={'412','246'} and any(own.values()): I.append((5,'NO OTHER VERSION TO COMPARE SETTINGS WITH',next(m for m in own if own[m]),'','',''))
    base={(k[0],k[2],k[3]) for k in diff if k[1]=='nothing'}
    # places where one side makes another type than the declarations say: nothing beneath them can be compared
    odd=collections.defaultdict(set)
    for (m,s,w,p,t),v in diff.items():
        if '.' not in p or p.startswith('opening ') or p.endswith('.()'): continue
        n=[k for k in ('ours','412','246') if v.get(k) not in(None,'not there')]
        if len(n)==len([k for k in('ours','412','246') if k in v]): continue
        x=typeat(tf,m,w)
        if x is None or x not in tf[0] or p.split('.')[-2]==x or p.split('.')[-2] not in tf[0]: continue
        for k in n: odd[k].add((m,s,w.rstrip('/')))
    def off(k,m,s,w):
        w=w.removesuffix('()').rstrip('/'); return any(a==m and b==s and (w==c or w.startswith((c+'/',c+'.'))) for a,b,c in odd[k])
    for m,s,w in sorted(odd['ours']): I.append((8,'ANOTHER TYPE',m,s,w,f'{typeat(tf,m,w)} belongs there'))
    own0={(k[0],k[1],k[2]) for k in diff if k[3]=='()'}
    for k,v in diff.items():
        m,s,w,p,t=k; o,f,g=v['ours'],v.get('412',v['ours']),v.get('246',v['ours'])
        no4='412' in un[m] or '412' in absent; no2='246' in un[m] or '246' in absent
        if p.startswith('opening '): continue
        if odd:
            if off('ours',m,s,w): continue
            o4,o2=off('412',m,s,w),off('246',m,s,w)
            if o4: I.append((1,'BETTER',m,s,f'{p} at {w}','412 makes another type there')); no4=True
            if o2: no2=True
            if (o4 or o2) and no4 and no2: continue
        ref=f
        if f=='not there' or no4: ref=g if not no2 else None
        how=rel[k]
        def handed(o,nil=False):
            """What a value that the other version doesn't have is: judged against the nearest one like any other."""
            if t=='received only if available' or t.startswith('instantiated only') or how: pass
            else: return 1  # made here, as declared
            if s=='everything' or o.startswith('SET'):
                mine=[q for q in own.get(m,[]) if onpath(tf,m,w,p,q)] if s=='everything' else [s] if onpath(tf,m,w,p,s) else []
                if mine and not (nil and '.' not in mine[0] and how in('nearest','from the mock') and declarer(tf,r['text'],m,w,p.split('.')[-1]) is None): return 1 if o.startswith('SET') and e(o) in mine else 8
            if how=='nearest':
                # what 412 (or 2.4.6) leaves nil and only the mock's own parameter holds: no type above the reader has it
                if nil and o.split(' ')[0] not in('object','lazy','builder','closure') and declarer(tf,r['text'],m,w,o.split(' ')[0] if not o.startswith('SET') else p.split('.')[-1]) is None: return 7
                return 1
            if how in('older','other'): return 5 if o.split(' ')[0] in('builder','lazy','closure') else 8  # a builder may be another object that makes the same
            if how=='from the mock' and o.startswith('SET') and '.' not in e(o): return 7 if nil else 1
            if how=='from the mock' and o.split(' ')[0]==p.split('.')[-1]: return 7 if nil else 1  # the mock's own parameter of that name
            return 1 if not how and o in('object','builder','lazy') and t.startswith('instantiated') else 5
        KIND={8:'WRONG VALUE',7:'A VALUE WHERE NIL BELONGS',5:'NOT-READ'}
        if ref is None or ref=='not there':
            a0,a1=st(o); e=lambda q:q[4:].split(' ')[0].removesuffix('()') if not q.endswith('.()') and not ' ()' in q else q[4:].split(' ')[0]
            if a1 in('nil','not there') or p=='()' or p.endswith('.()'): continue
            if s!='nothing' and (m,w,p) in base and not a1.startswith('SET'): continue
            h=handed(a1)
            if how=='from the mock' and not a1.startswith('SET'): continue  # nothing above declares it, and the reading by one module has judged it
            if h!=1: I.append((h,KIND[h],m,s,f'{p} at {w}',f'{a1} {how}; 412: not there'))
            continue
        a_=st(o)[1]; n4=not no4 and st(f)[1]=='nil'; n2=not no2 and st(g)[1]=='nil'; lab=p.split('.')[-1]
        if (n4 or n2) and t.startswith('instantiated only') and a_.startswith('SET ') and '.' not in a_[4:].split('(')[0] and how in('nearest','from the mock','other','older') and w.rstrip('/')!='/'+m:
            # the type makes it itself and nothing can, so it's nil: the mock's setting belongs to the outermost place of that label and type
            up=itself(tf,r['text'],m,w,lab); as4=not no4 and st(f)[1]==a_
            if up=='own': I.append((5,'NOT-READ',m,s,f'{p} at {w}',f'{a_} {how}; {"412" if n4 else "2.4.6"}: nil, and whether another one of the mock\'s own type may have its setting can\'t be told')); continue
            if n4 or up: I.append((3 if as4 else 7,'WRONG, THE SAME ON 412' if as4 else 'A VALUE WHERE NIL BELONGS',m,s,f'{p} at {w}',f'{a_} {how}; {"412" if n4 else "2.4.6"}: nil')); continue
        if ref==o: continue
        both=(f==g) or no2 or no4 or f=='not there'
        (a0,a1),(b0,b1)=st(o),st(ref); place=f'{p} at {w}'
        aS=a1.startswith('SET'); bS=b1.startswith('SET')
        e=lambda q:q[4:].split(' ')[0].removesuffix('()') if not q.endswith('.()') and not ' ()' in q else q[4:].split(' ')[0]
        nt='' if both else 'as on 2.4.6'
        if not aS and not bS:
            if a1==b1:
                if b0 and not a0 and (m,s,w.rstrip('/')+'/()') not in own0 and expected(tf,r['text'],m,w,'()',own.get(m,[]) if s=='everything' else [s]): I.append((9,'LOST',m,s,place,f'made without {b0}; 412: made by it'))
                continue # else told at the type's own ()
            ra=a1.split(' ')[-1]; rb=b1.split(' ')[-1]
            if s!='nothing' and (m,w,p) in base: continue
            bad={'other','older','nil','shared'}
            if ra in bad and rb not in bad: I.append((8,'WRONG VALUE',m,s,place,f'{a1}; 412: {b1}'+(' ; '+nt if nt else '')))
            elif rb=='nil' and handed(a1,True)!=1: h=handed(a1,True); I.append((h,KIND[h],m,s,place,f'{a1}; 412: {b1}, and what is right can\'t be told' if h==5 else f'{a1}; 412: {b1}'))
            elif rb in bad and ra not in bad: I.append((1,'BETTER',m,s,place,f'{a1}; 412: {b1}'))
            elif ra=='nearest' and rb=='nearest': I.append((0,'ANOTHER NAME',m,s,place,f'{a1}; 412: {b1}'))
            elif ra=='mock' and rb=='mock': I.append((5,'NOT-READ',m,s,place,f'{a1}; 412: {b1}, and which is right can\'t be told'))
            else: I.append((4,'DIFFERS',m,s,place,f'{a1}; 412: {b1}'))
        elif bS and not aS:
            due=expected(tf,r['text'],m,w,p,own.get(m,[]) if s=='everything' else [s]); hat=lambda q: q is not None and q.startswith('SET')
            four=not no4 and st(f)[1].startswith('SET'); two=not no2 and st(g)[1].startswith('SET'); above=re.search(r'\^/?(\(\))?$',w)
            d=declarer(tf,r['text'],m,w,p.split('.')[-1])
            if t=='received' and a1.endswith('nearest') and '.' not in e(b1) and d=='Forwarded': I.append((1,'BETTER',m,s,place,f'{a1}, forwarded by a type in between; 412: {b1}'))
            elif p=='()' and e(b1).endswith('.()') and None not in(typeat(tf,m,'/'+m+'.'+e(b1)[:-3]),typeat(tf,m,w)) and typeat(tf,m,'/'+m+'.'+e(b1)[:-3])!=typeat(tf,m,w): I.append((1,'BETTER',m,s,place,f'{a1}; 412: {b1}, a setting for another type'))
            elif t.startswith('received') and a1.endswith(' nearest') and (four and worse.get(k)): I.append((1,'BETTER',m,s,place,f'{a1}; 412: {b1}, an older one'))
            elif onpath(tf,m,w,p,e(b1)) or due and not above: I.append((9,'LOST',m,s,place,f'{a1}; 412: {b1}'))
            elif four and (two or no2): I.append((9 if due=='' and p=='()' else 5,'LOST' if due=='' and p=='()' else 'NOT-READ',m,s,place,f'{a1}; 412: {b1}, and the setting belongs elsewhere by its way'))
            elif four and g!=o and g!='not there': I.append((5,'NOT-READ',m,s,place,f'{a1}; 412: {b1}; 2.4.6: {g}'))
            elif due or due is None: I.append((5,'NOT-READ',m,s,place,f'{a1}; {"412" if four else "2.4.6"}: {b1}, and where the setting belongs can\'t be told'))
            else: I.append((1,'LATER ROUND',m,s,place,f'{a1}; {"412" if four else "2.4.6"}: {b1}'))
        elif aS and not bS:
            if b1=='nil':
                h=handed(a1,True); I.append((h,KIND.get(h,'GAIN'),m,s,place,f'{a1} {how}; 412: nil'))
            elif onpath(tf,m,w,p,e(a1)) or '^' in w and expected(tf,r['text'],m,w,p,own.get(m,[]) if s=='everything' else [s])==e(a1): I.append((1,'BETTER',m,s,place,f'{a1}; 412: {b1}'))
            elif not both: I.append((1,'AS 2.4.6',m,s,place,f'{a1}; 412: {b1}'))
            elif no4 and not any(onpath(tf,m,w,p,q) for q in own.get(m,[])): I.append((5,'NOT-READ',m,s,place,f'{a1}; 2.4.6: {b1}, 412 has no such mock, and the place has no setting of its own'))
            else: I.append((9,'REACHES TOO FAR',m,s,place,f'{a1}; 412: {b1}'))
        elif a1!=b1:
            A,B=onpath(tf,m,w,p,e(a1)),onpath(tf,m,w,p,e(b1))
            if A and not B: I.append((1,'BETTER',m,s,place,f'{a1}; 412: {b1}'))
            elif re.sub(r'=[^,()]*','',a1)==re.sub(r'=[^,()]*','',b1): I.append((5,'NOT-READ',m,s,place,f'{a1}; 412: {b1}, the same setting, handed what may be another object'))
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
    I+=production(r['id'],M)
    top=max((i[0] for i in I),default=0)
    v='WRONG' if top>=6 else 'NOT-READ' if top==5 else 'DIFFERS' if top==4 else 'WRONG-AS-ON-412' if top in(2,3) else 'RIGHT'
    return v,sorted(I,key=lambda i:(-i[0],i[1:4]))
def production(name,M):
    """What the reading of the app's production code says. An app without a root or a library screen has nothing to read there."""
    A,B,C=(M['p'+w].get(name,{}).get('') for w in('','4','2')); at='production code'
    if A is None: return [(5,'PRODUCTION NOT READ',at,'','','no row for it')]
    if A['verdict'] in('RIGHT','NO-ROOT'): return []
    if A['verdict'] in('NOT-READ','NOT-COMPARED','CUT'): return [(5,'NOT-READ',at,'','',A['verdict']+' '+(A.get('reason') or ', '.join(A.get('uncompared') or [])))]
    if A['verdict']=='CRASH': return [(3 if B and B['verdict']=='CRASH' else 9,'CRASH',at,'','',A.get('reason') or '')]
    key=lambda q:(q.split(' ')[0],q.split(' ')[1].rstrip(',')); known=lambda r:{key(q) for q in (r or {}).get('all') or []}; I=[]
    for q in sorted(A['all']):
        if key(q)[0]=='WINDOW':
            if B and B['verdict'] in('RIGHT','WRONG') and key(q) not in known(B): I.append((8,'EMPTY PLACE',at,'',q,'412 fills it'))
            else: I.append((2,'EMPTY PLACE, NO LOSS SHOWN',at,'',q,'the same on 412' if key(q) in known(B) else '412 not read'))
        elif key(q) in known(B): I.append((3,'WRONG, THE SAME ON 412',at,'',q,''))
        else: I.append((8,'WRONG VALUE',at,'',q,'412 right' if B and B['verdict']=='RIGHT' else ''))
    return I or [(8,'WRONG VALUE',at,'',', '.join((A.get('first') or {}).values()),'')]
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
    for w,f in(('','p'),('4',f'pp.{V4}'),('2',f'pp.{V2}')): M['p'+w]=load(f'{D}/{f}')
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
