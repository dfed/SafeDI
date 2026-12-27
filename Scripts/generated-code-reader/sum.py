import json,sys,collections
R=[json.loads(l) for l in open(sys.argv[1])]
print(len(R),collections.Counter(r['verdict'] for r in R))
print(collections.Counter(r['verdict']+': '+r['reason'][:110] for r in R if r['reason']).most_common(25))
print('seconds read',sum(r['readSeconds'] for r in R),'generate',sum(r['generateSeconds'] for r in R),'max',max((r['readSeconds'],r['id']) for r in R),'deepest',max(r['deepest'] for r in R),'states',max(r['states'] for r in R))
c=collections.Counter()
for r in R:
    for k,v in r['counts'].items(): c[k]+=v
print(c); print('unreached',collections.Counter(bool(r['unreached']) for r in R if r['verdict'] in('RIGHT','WINDOW','WRONG')), 'uncompared',collections.Counter(bool(r['uncompared']) for r in R))
for v in ('WRONG','WINDOW','CRASH'):
    for r in [r for r in R if r['verdict']==v][:int(sys.argv[2]) if len(sys.argv)>2 else 8]: print(v,r['id'],r['order'],{k:x for k,x in r['first'].items()},r['reason'])
