import sys,os,shutil,importlib.util
spec=importlib.util.spec_from_file_location('mps',os.path.expanduser('~/mock-proof-shipped.py')); mps=importlib.util.module_from_spec(spec); spec.loader.exec_module(mps)
keep,out=sys.argv[1],sys.argv[2]
shutil.rmtree(out,ignore_errors=True); os.makedirs(out)
count=0
for d in sorted(os.listdir(keep)):
    k=os.path.join(keep,d)
    mods=[m[:-len('.out.swift')] for m in os.listdir(k+'/on') if m.endswith('.out.swift')]
    deps={}
    for m in mods:
        p=f'{k}/on/{m}-deps.csv'
        deps[m]=[os.path.basename(x)[:-len('.safedi')] for x in open(p).read().strip().split(',')] if os.path.exists(p) else []
    on_outputs={m:open(f'{k}/on/{m}.out.swift').read() for m in mods}
    off_outputs={m:open(f'{k}/off/{m}.out.swift').read() for m in mods}
    on_blocks={m:mps.blocks(t) for m,t in on_outputs.items()}; off_blocks={m:mps.blocks(t) for m,t in off_outputs.items()}
    def homes_of(module_blocks, module):
        order=[module]+[n for n in deps.get(module,[]) if n in module_blocks]+[n for n in module_blocks if n!=module and n not in deps.get(module,[])]
        homes={}
        for name in order:
            for type_name,type_blocks in module_blocks[name][0].items():
                for block in type_blocks:
                    if 'func ' in block and 'func mock(' not in block:
                        homes.setdefault((type_name,tuple(sorted(mps.FUNCTION.findall(block)))),block)
        return list(dict.fromkeys(homes.values()))
    for module in sorted(on_outputs):
        on_ext,off_ext=on_blocks[module][0],off_blocks[module][0]; decls=on_blocks[module][1]
        mocked=[n for ext in (on_ext,off_ext) for n,tb in ext.items() if any('func mock(' in b for b in tb)]
        for name in dict.fromkeys(mocked):
            records='\n\n'.join(on_ext.get(name,[])); walk='\n\n'.join(off_ext.get(name,[]))
            if records==walk: continue
            pair=os.path.join(out,f'{d}-{module}-{name}'); os.makedirs(pair)
            for fn,t in [('records.swift',records),('walk.swift',walk),('module-declarations.swift','\n\n'.join(decls))]:
                open(os.path.join(pair,fn),'w').write(t+'\n')
            for prefix,sh,own in [('home',homes_of(on_blocks,module),on_ext),('walk-home',homes_of(off_blocks,module),off_ext)]:
                for n,h in enumerate(h for h in sh if h not in own.get(name,[])):
                    open(os.path.join(pair,f'{prefix}{n}.swift'),'w').write(h+'\n')
            production=[b for b in on_ext.get(name,[]) if 'func mock(' not in b and mps.PRODUCTION_ROOT_INITIALIZER.search(b)]
            if production: open(os.path.join(pair,'production.swift'),'w').write('\n\n'.join(production)+'\n')
            count+=1
print('pairs',count)
