"""plant.py MADE.jsonl... : one planted mistake per app in its generated code -> plants.jsonl"""
import json,re,sys,random,collections
random.seed(7); out=open('/root/k/plants.jsonl','w'); c=collections.Counter()
call=re.compile(r'^(\s*(?:return |let \w+(?:: [^=]+)? = )?)([A-Z]\w*|self\.init)\((\w+: .*)\)( //.*)?$')
def split(a):
    r=[];d=0;s=''
    for ch in a:
        if ch in '([{<': d+=1
        if ch in ')]}>': d-=1
        if ch==',' and d==0: r.append(s.strip()); s=''
        else: s+=ch
    r.append(s.strip()); return r
for path in sys.argv[1:]:
    for l in open(path):
        r=json.loads(l); t=r['text']; empty=set()
        for m in re.finditer(r'(?:class|struct|actor) (\w+)[^{]*\{(.*?)\n\}',t,re.S):
            if re.search(r'init\(\)',m[2]): empty.add(m[1])
        want=random.choice(['nil','second','older','twice']); opts=[]
        for mod,code in r['made'].items():
            L=code.split('\n'); 
            for i,x in enumerate(L):
                m=call.match(x)
                if want in('nil','second','older') and m and '__safeDI_' not in x:
                    args=split(m[3])
                    for j,a in enumerate(args):
                        if ': ' not in a: continue
                        lab,val=a.split(': ',1)
                        if not re.fullmatch(r'\w+(\.instance)?',val) or val=='nil': continue
                        kind=re.search(r'@(Received|Instantiated)\b[^\n]*(?:let|var) '+lab+r': ([^\n{]+)',t)
                        if not kind: continue
                        ty=kind[2].strip()
                        if want=='nil' and ty.endswith('?'): new='nil'
                        elif want=='second' and kind[1]=='Received' and ty.rstrip('?') in empty: new=ty.rstrip('?')+'()'
                        elif want=='older':
                            v=val.split('.')[0]; cand=[v+'_above',v[:-6]] if not v.endswith('_above') else [v[:-6]]
                            back='\n'.join(L[max(0,i-25):i]); f=back.rfind('func '); scope=back[f:] if f>=0 else back
                            cand=[q for q in cand if q and re.search(r'\b'+q+r'\b',scope)]
                            if not cand: continue
                            new=cand[0]
                        else: continue
                        b=args[:]; b[j]=lab+': '+new; opts.append((mod,i,m[1]+m[2]+'('+', '.join(b)+')'))
                if want=='twice':
                    # a value handed to a function is made anew instead of shared
                    for q in re.finditer(r'(__safeDI_\w+\((?:[^()]*, )?)(\w+): (\w+)(?=[,)])',x):
                        if 'func ' in x: continue
                        k=re.search(r'(?:let|var) '+q[2]+r': (\w+)\??\n',t)
                        if k and k[1] in empty and q[3][0].islower(): opts.append((mod,i,x[:q.end(2)]+': '+k[1]+'()'+x[q.end(3):]))
        if not opts: c[want,'none']+=1; continue
        mod,i,new=random.choice(opts); L=r['made'][mod].split('\n'); old=L[i]; L[i]=new; r['made'][mod]='\n'.join(L)
        c[want,'planted']+=1; out.write(json.dumps(dict(id=r['id']+' ## '+want+' ## '+old.strip()[:150]+' ==> '+new.strip()[:150],order=r['order'],text=t,made=r['made']))+'\n')
print(c)
