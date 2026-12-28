"""python3 -I plant-shared.py MADE.jsonl OUT.jsonl : one built value where there should be two, in the mocks. The code without the mistake stands beside it as `plain`.
outside: a value made before the function that every opening calls, and used in it
beside: a property gets the value of the property beside it that is built the same
functions: two functions that each make their own use one made before both"""
import json,re,sys,random,collections
random.seed(8); C=collections.Counter(); out=open(sys.argv[2],'w')
let=re.compile(r'^(\s*)let (\w+)(?:: ([^=]+?))? = (.*?)\s*(//.*)?$')
def depth(x): return len(re.match(r'\s*',x)[0].expandtabs(4))
for l in open(sys.argv[1]):
    r=json.loads(l); plain=dict(r['made']); own=set(re.findall(r'@Instantiated[^\n]*?\b(?:let|var) (\w+)',r['text'])); structs=set(re.findall(r'struct (\w+)',r['text'])); spots=[]
    for name,code in r['made'].items():
        L=code.split('\n')
        for a,x in enumerate(L):
            m=re.match(r'( *)(?:@\w+ |public |package |nonisolated )*static func (?:mock|__safeDI_mock)\(',x)
            if not m: continue
            e=next((k for k in range(a+1,len(L)) if L[k]==m[1]+'}'),None)
            if not e: continue
            V=[]
            for i in range(a,e):
                q=let.match(L[i])
                if not q or q[2] not in own or 'nstantiator<' in q[4] or 'nstantiated<' in q[4] or q[4].endswith('{') or '(' not in q[4] or q[4].count('(')!=q[4].count(')') or q[4].count('{')!=q[4].count('}'): continue
                j=i-1
                while j>a and (not L[j].strip() or depth(L[j])>=depth(L[i])): j-=1
                if 'func ' in L[j] and j>a: V.append((i,j,q))
            for i,j,q in V:
                rhs=re.sub(r'if (?:!__safeDI_entered\.isLeftOut, )?let safeDIBuilder = \S+ \{ [^{}]* \} else \{ ([^{}]*) \}',r'\1',q[4])
                inner=set(re.findall(r'\blet (\w+)','\n'.join(L[j+1:i])))|set(re.findall(r'(\w+)\s*:',L[j][L[j].find('('):]))|{'__safeDI_entered','safeDIOverrides','safeDIBuilder'}
                type=q[3] or rhs.split('(')[0]
                if type.strip('? ') in structs: continue
                if not set(re.findall(r'\w+',rhs))&inner: spots.append(('outside',name,i,j,rhs))
                for i2,j2,q2 in V:
                    if i2>=i: continue
                    r2=re.sub(r'if (?:!__safeDI_entered\.isLeftOut, )?let safeDIBuilder = \S+ \{ [^{}]* \} else \{ ([^{}]*) \}',r'\1',q2[4])
                    if r2!=rhs or (q2[3] or '')!=(q[3] or ''): continue
                    if j2==j and q2[2]!=q[2]: spots.append(('beside',name,i,i2,rhs))
                    elif j2!=j and depth(L[j])==depth(L[j2]) and not set(re.findall(r'\w+',rhs))&inner: spots.append(('functions',name,i,(i2,j2),rhs))
    kinds=sorted({s[0] for s in spots})
    if not kinds: C['none']+=1; continue
    kind=random.choice(kinds); _,name,i,o,rhs=random.choice([s for s in spots if s[0]==kind]); L=r['made'][name].split('\n'); q=let.match(L[i]); t=f': {q[3]}' if q[3] else ''
    if kind=='beside': L[i]=f'{q[1]}let {q[2]}{t} = {let.match(L[o])[2]}'
    elif kind=='outside': p=re.match(r'\s*',L[o])[0]; L[i]=f'{q[1]}let {q[2]}{t} = planted'; L.insert(o,f'{p}let planted{t} = {rhs}')
    else:
        i2,j2=o; q2=let.match(L[i2]); L[i]=f'{q[1]}let {q[2]}{t} = planted'; L[i2]=f'{q2[1]}let {q2[2]}{t} = planted'; L.insert(j2,re.match(r'\s*',L[j2])[0]+f'let planted{t} = {rhs}')
    C[kind]+=1; r['made']=dict(plain,**{name:'\n'.join(L)}); out.write(json.dumps(dict(id=f"{r['id']} ## {kind} ##  ## {name}: {q[0].strip()[:110]}",order=r.get('order'),text=r['text'],made=r['made'],others={'plain':plain}))+'\n')
print(dict(C))
