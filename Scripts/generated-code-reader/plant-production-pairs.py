"""python3 -I plant-production-pairs.py MADE.jsonl OUT.jsonl [SEED [PER_TEXT]] : two places of production code that should each build their own value get one.
pair: both use a value made before the outermost function that holds only one of them; the kind names how each place makes it (let, argument, closure, function)
lazy: the same, but both read one lazy wrapper's value
given: a place takes a value of the same type that is in sight, handed down from above, for its own"""
import collections
import json
import random
import re
import sys

source, target = sys.argv[1:3]
random.seed(int(sys.argv[3]) if len(sys.argv) > 3 else 9)
per_text = int(sys.argv[4]) if len(sys.argv) > 4 else 3
counts, output = collections.Counter(), open(target, 'w')
declared_type = re.compile(r'@Instantiable[^\n]*(?:\n\s*@[^\n]*)*\n\s*(?:(?:public|package|open|internal|final|indirect|nonisolated|@\w+(?:\([^)]*\))?) )*(?:class|struct|actor|enum) (\w+)')


def depth(line):
    return len(re.match(r'\s*', line)[0].expandtabs(4))


def around(lines, index):
    """The functions around a line, from the inside out, up to the initializer."""
    found, limit = [], depth(lines[index]) + (1 if re.search(r'\bfunc \w', lines[index]) else 0)
    for number in range(index - 1, -1, -1):
        line = lines[number]
        if line.strip() and depth(line) < limit:
            limit = depth(line)
            if re.search(r'\bfunc \w+|\binit\(', line):
                found.append(number)
            elif re.search(r'\b(extension|class|struct|enum|actor) ', line):
                break
    return found


def form(line, expression):
    before = line[:line.index(expression)]
    if re.match(r'\s*let \w+(?:: [^=]+)? = $', before):
        return 'let'
    if re.search(r'\{(?: [\w, ]+ in)? $', before):
        return 'closure'
    if re.match(r'\s*(return )?$', before):
        return 'function'
    return 'argument'


for row in map(json.loads, open(source)):
    types = set(declared_type.findall(row['text'])) | set(re.findall(r'\bextension (\w+)[^{\n]*\bInstantiable\b', row['text']))
    pairs, given = [], []
    for module, code in row['made'].items():
        lines, isOff, places = code.split('\n'), False, collections.defaultdict(list)
        for index, line in enumerate(lines):
            if re.match(r'\s*#if (DEBUG|!?swift|!?compiler)', line):
                isOff = 'DEBUG' in line or '<' in line or '!' in line
            elif re.match(r'\s*#else', line):
                isOff = True
            elif re.match(r'\s*#endif', line):
                isOff = False
            if isOff or '///' in line or 'mock' in line.lower():
                continue
            for built in re.finditer(r'(?<![.\w])(\w+(?:\.instantiate)?)\(\)', line):
                if built[1].split('.')[0] in types or built[1].startswith('__safeDI_') and 'func ' not in line and re.search(r'func ' + built[1] + r'\(\) -> (?:any )?(?:' + '|'.join(types) + r')\b(?!\.)', code):
                    places[built[1]].append(index)
        for made, indices in places.items():
            for a in indices:
                functions = around(lines, a)
                for function in functions[:3]:
                    for name in re.findall(r'(\w+): (?:any )?' + made + r'\b\??(?=[,)])', lines[function]):
                        given.append((module, a, name, made))
                if functions and '{ values in' in lines[a]:
                    for name in re.findall(r'let (\w+): ' + made + r'\b\??', code):
                        given.append((module, a, 'values.' + name, made))
                for b in indices:
                    if b <= a:
                        continue
                    first, second = around(lines, a), around(lines, b)
                    common = next((function for function in first if function in second), None)
                    if common is None or 'init(' not in lines[common] and 'func ' not in lines[common]:
                        continue
                    pairs.append((module, a, b, common, made, first[:1] == second[:1]))
    chosen = collections.defaultdict(list)
    for module, a, b, common, made, isBeside in pairs:
        lines = row['made'][module].split('\n')
        kind = ('by hand ' if '.' in made else 'by function ' if '__' in made else '') + '+'.join(sorted((form(lines[a], made + '()'), form(lines[b], made + '()')))) + (' in one function' if isBeside else '')
        chosen['pair ' + kind].append((module, a, b, common, made))
        chosen['lazy ' + kind].append((module, a, b, common, made))
    for module, a, name, made in given:
        chosen['given ' + form(row['made'][module].split('\n')[a], made + '()')].append((module, a, name, made))
    if not chosen:
        counts['none'] += 1
        continue
    for kind in random.sample(sorted(chosen), min(per_text, len(chosen))):
        spot = random.choice(chosen[kind])
        lines = row['made'][spot[0]].split('\n')
        before = lines[spot[1]].strip()
        if kind.startswith('given'):
            lines[spot[1]] = lines[spot[1]].replace(spot[3] + '()', spot[2], 1)
        else:
            module, a, b, common, made = spot
            isLazy = kind.startswith('lazy')
            for index in (a, b):
                lines[index] = lines[index].replace(made + '()', 'planted.instance' if isLazy else 'planted', 1)
            space = re.match(r'\s*', lines[common])[0] + '    '
            lines.insert(common + 1, space + (f'let planted = LazilyInstantiated {{ {made}() }}' if isLazy else f'let planted = {made}()'))
        counts[kind] += 1
        print(json.dumps({'id': f"{row['id']} ## {kind} ## {spot[0]}: {before[:140]} | {spot[1]} {spot[2]}", 'order': row.get('order'), 'text': row['text'], 'made': {**row['made'], spot[0]: '\n'.join(lines)}}), file=output)
print(dict(sorted(counts.items())))
