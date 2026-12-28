"""Where a setting of a mock belongs, by the declarations of the app and the way a mock enters its types."""
import re
def declarations(text):
    """type -> label -> (how it's declared, its type as written)"""
    D={}
    for m in re.finditer(r'\b(?:class|struct|actor|enum|extension)\s+(\w+)\b[^\n]*\{(.*?)\n\}',re.sub(r'//[^\n]*','',text),re.S):
        d=D.setdefault(m[1],{})
        for q in re.finditer(r'@(Instantiated|Received|Forwarded)\s*(\((?:[^()]|\([^()]*\))*\))?[^\n]*?\blet\s+(\w+)\s*:\s*([^\n]+)',m[2]):
            d[q[3]]=(q[1]+('?' if 'onlyIfAvailable: true' in (q[2] or '') else ''),re.sub(r'\bany |[?() ]','',q[4]))
    return D
_D={}
def kinds(text):
    h=hash(text)
    if h not in _D:
        if len(_D)>50: _D.clear()
        _D[h]=declarations(text)
    return _D[h]
def steps(mock,way):
    w=way[len('/'+mock):] if way.startswith('/'+mock) else way
    return [q for q in re.split(r'[/.]',w) if q and q!='()']
def types_on(tf,mock,way):
    """the types on a way, the mock's own first, or None where the declarations don't tell"""
    T,F=tf; t=mock.split('.')[-2]; up=[t]
    for q in steps(mock,way):
        u=T.get(t,{}).get(q) if not q.endswith('^') else next((T[x][q[:-1]] for x in reversed(up) if q[:-1] in T.get(x,{})),None)
        u=F.get(u,u)
        if not u: return None
        up.append(u); t=u
    return up
def typeat(tf,mock,way):
    """the type that stands at the end of a way"""
    up=types_on(tf,mock,way); return up[-1] if up else None
def itself(tf,text,mock,way,label):
    """whether a type above the reader at this way makes the same label and type itself; 'own' where the mock's own type does"""
    up=types_on(tf,mock,way)
    if up is None: return False
    D=kinds(text); me=D.get(up[-1],{}).get(label)
    if me and len(up)>1 and me==D.get(up[0],{}).get(label): return 'own'
    return me is not None and me in [D.get(u,{}).get(label) for u in up[:-1]]
def declarer(tf,text,mock,way,label):
    """how the nearest type above the reader at this way declares the label, None where none does, '?' where the way can't be followed"""
    up=types_on(tf,mock,way)
    if up is None: return '?'
    for x in reversed(up[:-1]):
        if label in tf[0].get(x,{}):
            b=re.search(r'\b(?:class|struct|actor|enum|extension)\s+'+re.escape(x)+r'\b(.*?)\n\}',text,re.S)
            m=re.search(r'@(Instantiated|Received|Forwarded)\s*(?:\((?:[^()]|\([^()]*\))*\))?[^\n]*?\blet\s+'+re.escape(label)+r'\s*:',b[1] if b else '')
            return m[1] if m else 'Other'
    return None
def expected(tf,text,mock,way,place,entries):
    """Which setting a place is due, '' for none, None where the declarations don't tell. The same property entered again keeps the configuration it had, a property that the settings name gets theirs, and anything else starts afresh."""
    T,F=tf; D=kinds(text); own=mock.split('.')[-2]; have=set(entries); pre=set()
    for e in have:
        q=e.split('.')
        for i in range(1,len(q)): pre.add('.'.join(q[:i]))
    t=own; node=''; slots=[]; up=[(own,'')]
    for q in steps(mock,way):
        label=q.rstrip('^')
        if q.endswith('^'):
            # read from above: the property of the nearest type that makes it, else a parameter of the mock itself
            x=next(((x,n) for x,n in reversed(up) if D.get(x,{}).get(label,('Received',))[0][:8]!='Received'),None) or (own,'')
            u=T.get(x[0],{}).get(label) or next((T[y][label] for y,_ in reversed(up) if label in T.get(y,{})),None); u=F.get(u,u)
        else: x=(t,node); u=T.get(t,{}).get(label); u=F.get(u,u)
        if u is None: return None
        k=(x[0],label); f=next((n for slot,n in reversed(slots) if slot==k),0)
        c=None if x[1] is None else (x[1]+'.' if x[1] else '')+label
        node=f if f!=0 else c if c in pre or c in have or c is not None and c+'.()' in have else None
        slots.append((k,node)); up.append((u,node)); t=u
    if node is None: return ''
    p=place.split('.')[-1]; base=node+'.' if node else ''
    for e in ((base+'()',) if place=='()' else (base+p,base+p+'.()')):
        if e in have: return e
    return node if place=='()' and node in have else ''
