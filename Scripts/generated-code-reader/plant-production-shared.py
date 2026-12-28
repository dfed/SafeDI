"""python3 -I plant-production-shared.py MADE.jsonl OUT.jsonl [SEED [PER_TEXT]] : one built value where every type should get its own, in production code.
Each mistake takes a built value `let x = T(…)`, `T(…)` as an argument, or what a closure of a builder, lazy value or carrier gives, and makes it once, further out:
up1, up2, up3: before the function around it, the one around that, and so on
closure: before the closure that made it at each call
store: once for the whole program, in a static property
file: once for the whole program, in a constant outside every type
beside: a property gets the value of another property of the same type"""
import collections
import json
import random
import re
import sys

source, target = sys.argv[1:3]
random.seed(int(sys.argv[3]) if len(sys.argv) > 3 else 9)
per_text = int(sys.argv[4]) if len(sys.argv) > 4 else 2
counts = collections.Counter()
let = re.compile(r'^(\s*)let (\w+)(?:: ([^=]+?))? = (.*?)\s*(//.*)?$')
word = re.compile(r'(?<![.\w])([a-z_$]\w*|\$\d)(?!\w*:)')


def depth(line):
    return len(re.match(r'\s*', line)[0].expandtabs(4))


def closed(text):
    return all(text.count(a) == text.count(b) for a, b in ('()', '{}', '[]', '<>')) and text.count('"') % 2 == 0


def around(lines, index, start):
    """The functions around a line, from the inside out."""
    found, limit = [], depth(lines[index])
    for number in range(index - 1, start - 1, -1):
        line = lines[number]
        if line.strip() and depth(line) < limit:
            limit = depth(line)
            if re.search(r'\bfunc \w+|\binit\(', line):
                found.append(number)
            elif re.search(r'\b(extension|class|struct|enum|actor) ', line):
                break
    return found


def names(lines, first, last):
    """What a function or closure declares between its first line and a place in it."""
    text = '\n'.join(lines[first + 1:last])
    head = lines[first][lines[first].find('('):]
    return set(re.findall(r'\b(?:let|var|func) (\w+)', text)) | set(re.findall(r'(\w+)\s*:', head)) | {part for group in re.findall(r'\{ ([\w, ]+) in\b', text + head) for part in re.findall(r'\w+', group)}


def used(expression):
    return {name for name in word.findall(re.sub(r'"[^"]*"', '', expression))}


output = open(target, 'w')
for row in map(json.loads, open(source)):
    types = set(re.findall(r'@Instantiable[^\n]*(?:\n\s*@[^\n]*)*\n\s*(?:(?:public|package|open|internal|final|indirect|nonisolated|@\w+(?:\([^)]*\))?) )*(?:class|struct|actor|enum) (\w+)', row['text']))
    types |= set(re.findall(r'\bextension (\w+)[^{\n]*\bInstantiable\b', row['text']))
    structs = set(re.findall(r'\b(?:struct|enum) (\w+)', row['text']))
    spots = []
    for module, code in row['made'].items():
        lines, isOff, start = code.split('\n'), False, 0
        for index, line in enumerate(lines):
            if line.startswith('#if DEBUG'):
                isOff = True
            elif line.startswith(('#endif', '#else')):
                isOff = False
            if isOff or '///' in line or 'mock' in line.lower():
                continue
            found = []
            declared = let.match(line)
            if declared and closed(declared[4]) and '(' in declared[4] and not re.match(r'\{|if |__safeDI_make', declared[4]):
                found.append((declared[4], (declared[3] or '').strip(), 'let ' + declared[2]))
            for built in re.finditer(r'(?<![.\w])(\w+)(?:\.instantiate)?\((?:[^(){}]|\([^(){}]*\))*\)', line):
                if built[1] in types and not (declared and built[0] == declared[4]):
                    found.append((built[0], '', 'argument'))
            for closure in re.finditer(r'\{ (?:([\w, ]+) in )?([^{}]*\([^{}]*\)) \}', line):
                if not closure[1] and closed(closure[2]) and not closure[2].startswith(('let ', 'if ', 'return ')):
                    found.append((closure[2], '', 'closure'))
            if closure := (index and re.search(r'\{(?: ([\w, ]+) in)?$', lines[index - 1]) and index + 1 < len(lines) and re.match(r'\s*\}', lines[index + 1])) and re.match(r'\s*([\w.]+\(.*\))$', line):
                if closed(closure[1]) and not re.search(r'\bfunc \w|\binit\(', lines[index - 1]):
                    found.append((closure[1], '', 'closure'))
            for expression, type, what in found:
                if re.match(r'(?:Sendable)?(?:Erased)?(?:Instantiator|LazilyInstantiated)\b', expression):
                    what = 'wrapper ' + what
                made = re.match(r'\w*', expression)[0]
                if not made:
                    continue
                value = ' struct' if (type.replace('any ', '').strip('?') or made) in structs else ''
                use, functions = used(expression), around(lines, index, start)
                if what == 'closure' and not (use & names(lines, index - 1, index)):
                    spots.append(('closure' + value, module, index, index if '{' in line and expression != line.strip() else index - 1, expression, type, what))
                for level, function in enumerate(functions[:3], 1):
                    if use & names(lines, function, index) or 'init(' in lines[function]:
                        break
                    spots.append((f'up{level}{value}', module, index, function, expression, type, what))
                if not use and functions:
                    spots.append(('store' + value, module, index, -1, expression, type, what))
                    spots.append(('file' + value, module, index, -1, expression, type, what))
                if declared and what.endswith('let ' + declared[2]):
                    for other in range(max(0, index - 40), index):
                        second = let.match(lines[other])
                        if second and second[2] != declared[2] and second[4] == declared[4] and second[3] == declared[3] and around(lines, other, 0)[:1] == functions[:1] and depth(lines[other]) == depth(line):
                            spots.append(('beside' + value, module, index, other, expression, type, what))
    if not spots:
        counts['none'] += 1
        continue
    kinds = sorted({spot[0] + '|' + spot[6].split(' ')[0] for spot in spots})
    for kind in random.sample(kinds, min(per_text, len(kinds))):
        how, module, index, place, expression, type, what = random.choice([spot for spot in spots if spot[0] + '|' + spot[6].split(' ')[0] == kind])
        lines = row['made'][module].split('\n')
        before, annotation = lines[index], f': {type}' if type else ''
        if how.startswith('beside'):
            lines[index] = before.replace('= ' + expression, '= ' + let.match(lines[place])[2], 1)
        elif how.startswith('store'):
            lines[index] = before.replace(expression, 'PlantedStore.planted', 1)
            lines += ['private enum PlantedStore {', f'    nonisolated(unsafe) static let planted{annotation} = {expression}', '}']
        elif how.startswith('file'):
            lines[index] = before.replace(expression, 'planted', 1)
            lines += [f'nonisolated(unsafe) private let planted{annotation} = {expression}']
        else:
            lines[index] = before.replace(expression, 'planted', 1)
            lines.insert(place, re.match(r'\s*', lines[place])[0] + f'let planted{annotation} = {expression}')
        kind += ' by hand' if '.instantiate(' in expression else ''
        counts[kind] += 1
        print(json.dumps({'id': f"{row['id']} ## {kind} ## {module}: {before.strip()[:140]}", 'order': row.get('order'), 'text': row['text'], 'made': {**row['made'], module: '\n'.join(lines)}, 'line': [module, index]}), file=output)
print(dict(sorted(counts.items())))
