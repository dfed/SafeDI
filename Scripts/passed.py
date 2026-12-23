# usage: passed.py FILE_OR_GLOB... : bytes of the parameters of generated mock functions by kind, and how many values a function only hands on
import sys,re,glob,collections
sys.path.insert(0,__file__.rsplit('/',1)[0])
from params import split
def run(files):
    C=collections.Counter();N=collections.Counter()
    for p in files:
        L=open(p).read().split('\n')
        for i,l in enumerate(L):
            s=l.strip(); m=re.search(r'\bfunc (__safeDI_\w*)(<.*?>)?\(',s)
            if not m or s.startswith('func entering'): continue
            ind=len(l)-len(l.lstrip()); j=i+1; B=[]
            while j<len(L) and not (L[j].strip()=='}' and len(L[j])-len(L[j].lstrip())==ind): B.append(L[j]); j+=1
            body='\n'.join(B); a=m.end(); d=1; k=a
            while k<len(s) and d: d+=(s[k]=='(')-(s[k]==')'); k+=1
            C['declarations']+=len(s);N['declarations']+=1;C['names and attributes']+=a;C['return types']+=len(s)-k
            for q in split(s[a:k-1]):
                if q.startswith('__safeDI_entered'): kind='places of a loop'
                elif q.startswith('safeDIOverrides'): kind='a configuration, whole'
                elif q.startswith('safeDIBuilder'): kind='one override closure, type in full'
                else:
                    n=q.split(':')[0].split()[-1].strip('`'); w=re.escape(n)
                    uses=len(re.findall(r'(?<![\w.])`?'+w+r'`?(?![\w:`])',body)); on=len(re.findall(r'__safeDI_\w+\((?:[^\n]*?[(, ])?`?'+w+r'`?: `?'+w+r'`?(?=[,)])',body))
                    kind='value only handed on' if uses and on>=uses else 'value read'
                C[kind]+=len(q)+2;N[kind]+=1
    return C,N
if __name__=='__main__':
    C,N=run([f for a in sys.argv[1:] for f in glob.glob(a,recursive=True)])
    for k,v in C.most_common(): print(f'{k:36} {v:10} bytes {N[k]:7}')
