import re,sys,collections
def split(s):
    o=[];d=0;c='';prev=''
    for ch in s:
        if ch in '([<{': d+=1
        elif ch in ')]}' or (ch=='>' and prev!='-'): d-=1
        if ch==',' and d==0: o.append(c.strip()); c=''
        else: c+=ch
        prev=ch
    if c.strip(): o.append(c.strip())
    return o
def sigs(p):
    for l in open(p):
        s=l.strip(); m=re.search(r'\bfunc (__safeDI_[\w]*)(<.*?>)?\(',s)
        if not m or l.startswith('    func') and 'ntering' in l: continue
        i=m.end(); d=1; j=i
        while j<len(s) and d: d+= (s[j]=='(')-(s[j]==')'); j+=1
        yield len(s),s[:m.start()],m[1],split(s[i:j-1]),s[j:]
def run(files):
    C=collections.Counter();N=collections.Counter()
    for p in files:
        try: L=list(sigs(p))
        except FileNotFoundError: continue
        for n,pre,name,ps,ret in L:
            C['total']+=n;N['total']+=1;C['name+attr']+=len(pre)+5+len(name)+2;C['return']+=len(ret)
            for q in ps:
                k='entered' if q.startswith('__safeDI_entered') else 'overrides' if q.startswith('safeDIOverrides') else 'closure override' if q.startswith('safeDIBuilder') else 'value'
                C[k]+=len(q)+2;N[k]+=1
    return C,N
if __name__=='__main__':
    for f in sys.argv[1:]:
        C,N=run([f]); print(f.split('/')[-1],{k:(v,N[k]) for k,v in C.items()})
