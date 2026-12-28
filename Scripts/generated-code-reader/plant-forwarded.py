import json,re
r=json.loads(open('./made.jsonl').readline()); c=r['made']['App']; out=[r]
# each value, in each form that hands it on, taken from the page before: the code of the inner builder passes the outer page's own one
for v in('name','order','done','opener'):
    a=f'{v}: $0.{v}'; i=c.index(a); out.append((f'page {v}',c[:i]+f'{v}: {v}'+c[i+len(a):]))
# and older ones: the first page's values kept in a list outside, handed on where a reader is built
for v,t in(('name','String'),('order','Order'),('done','@Sendable () -> Void'),('opener','SendableInstantiator<Stamp>')):
    for form,call in(('plain','Reader(name: name, order: order, done: done, opener: opener)\n            let lazyReader'),('lazy','__safeDI_lazyReader(name: name, order: order, done: done, opener: opener)\n'),('erased','AnyLeaflet(__safeDI_leafletBuilder(name: name, order: order, done: done))'),('sendable','__safeDI_readerBuilder(name: name, order: order, done: done, opener: opener)\n')):
        if form=='erased' and v=='opener': continue
        assert c.count(call)==1,form
        d=c.replace(call,call.replace(f'{v}: {v}',f'{v}: older_{v}'))
        # the function takes the value of the page above as a further parameter
        d=d.replace('opener: SendableInstantiator<Stamp>) -> Page {',f'opener: SendableInstantiator<Stamp>, older_{v}: {("@escaping " if v=="done" else "")+t}) -> Page {{')
        d=d.replace('done: $0.done, opener: $0.opener)\n            }\n            return',f'done: $0.done, opener: $0.opener, older_{v}: {v})\n            }}\n            return')
        d=d.replace('done: $0.done, opener: $0.opener)\n        }\n        self',f'done: $0.done, opener: $0.opener, older_{v}: $0.{v})\n        }}\n        self')
        assert d.count('older_')==4,(v,form,d.count('older_')); out.append((f'{form} {v}',d))
with open('./plants.jsonl','w') as o:
    o.write(json.dumps(dict(r,id='as generated'))+'\n')
    for n,d in out[1:]: o.write(json.dumps(dict(r,id=n,made={'App':d}))+'\n')
