#!/usr/bin/env python3
"""configuration-surface-check.py RELEASE_OUTPUT HEAD_OUTPUT [RELEASE_OUTPUT_OTHER_ORDER]

Compares the mock configurations two generated outputs declare, as adopters' tests spell them, and nothing else: every
`SafeDIOverrides`, `SafeDIMockConfiguration` and public module-level `…_MockConfiguration` struct, by the type that
declares it, with its access, each initializer's parameters (label, type and default, in order) and each field a caller
reads (access, name and type, however it is stored). A mock's configuration keeps the release's fields, types, defaults
and initializers exactly, so a field the head drops, renames or retypes is a defect even where nothing reads it (lead,
12-01 10:44Z); no approved difference ever covers one.

RELEASE_OUTPUT is the release's generated code for a graph (2.4.5's), HEAD_OUTPUT the commit under test's for the same
graph. Where the release itself declares a field under one order of the graph and not under the other
(RELEASE_OUTPUT_OTHER_ORDER: the graph renamed or with its declarations in another order), that field follows names or
order in the release too (the shipped lazy cycle back-edge class, seed 114), so it and its initializer parameter are
not compared; everything else of that configuration still is. Prints one line per configuration that differs and
exits 1, or prints `same` and exits 0. A file that does not exist is read as declaring nothing. `--self-test` checks the
comparison on written configurations."""
import os, re, sys

STRUCT = re.compile(r'^(\s*)((?:(?:public|package|internal|fileprivate|private|nonisolated) )*)struct (SafeDIOverrides|SafeDIMockConfiguration|__safeDI_\w+_MockConfiguration|\w+_MockConfiguration)\b')
EXTENSION = re.compile(r'^(?:public |package )?extension ([\w.]+)')
FIELD = re.compile(r'^(?:nonisolated )?(?:(public|package|internal|fileprivate|private) )?(?:nonisolated )?(?:let|var) (`?\w+`?): (.+?)(?: \{.*| =.*)?$')
INIT = re.compile(r'^(?:nonisolated )?(?:(public|package|internal|fileprivate|private) )?(?:nonisolated )?init\(')

def split_top(text):
    parts, depth, current = [], 0, ''
    for i, c in enumerate(text):
        if c == ',' and depth == 0:
            parts.append(current.strip()); current = ''; continue
        if c in '([<{': depth += 1
        elif c in ')]}' or (c == '>' and not current.endswith('-')): depth -= 1
        current += c
    if current.strip(): parts.append(current.strip())
    return parts

def surfaces(text):
    """{(extended type, struct name): (struct access, [initializers], [fields])}"""
    lines = text.split('\n')
    result = {}
    extension = None
    i = 0
    while i < len(lines):
        line = lines[i]
        e = EXTENSION.match(line)
        if e: extension = e.group(1)
        m = STRUCT.match(line)
        if not m:
            i += 1; continue
        indent = len(m.group(1))
        end = next(k for k in range(i + 1, len(lines)) if lines[k] == ' ' * indent + '}')
        member = ' ' * (indent + 4)
        inits, fields = [], []
        k = i + 1
        while k < end:
            body = lines[k]
            if not body.startswith(member) or body.startswith(member + ' '):
                k += 1; continue
            declaration = body[len(member):]
            if INIT.match(declaration):
                # the parameters, to the `)` that closes the init's list, however many lines they span
                text_of_init = declaration
                while text_of_init.count('(') > text_of_init.count(')'):
                    k += 1; text_of_init += ' ' + lines[k].strip()
                access = INIT.match(declaration).group(1) or ''
                parameters = text_of_init[text_of_init.index('(') + 1:]
                depth = 1
                for j, c in enumerate(parameters):
                    depth += (c == '(') - (c == ')')
                    if depth == 0: parameters = parameters[:j]; break
                inits.append((access, tuple(re.sub(r'\s+', ' ', p) for p in split_top(parameters))))
            else:
                f = FIELD.match(declaration)
                if f and (f.group(1) or '') not in ('private', 'fileprivate') and not f.group(2).startswith('__safeDI_'):
                    fields.append((f.group(1) or '', f.group(2).strip('`'), f.group(3).strip()))
            k += 1
        name = m.group(3)
        key = (extension if indent else '', name)
        access = ' '.join(word for word in m.group(2).split() if word != 'nonisolated')
        result[key] = (access, sorted(inits), sorted(fields))
        i = end + 1
    return result

def read(path):
    return surfaces(open(path).read()) if path and os.path.exists(path) else {}

def describe(surface):
    if surface is None: return 'not declared'
    access, inits, fields = surface
    return '%s struct; init %s; fields %s' % (access or 'internal', ' | '.join('%s(%s)' % (a or 'internal', ', '.join(p)) for a, p in inits), ', '.join('%s %s: %s' % (a or 'internal', n, t) for a, n, t in fields))

def label(parameter):
    return parameter.split(':')[0].split()[-1].strip('`')

def excusing(surface, excused):
    """The surface without the fields named in `excused`, and without their initializer parameters."""
    if surface is None or not excused: return surface
    access, inits, fields = surface
    return (access, sorted((a, tuple(p for p in ps if label(p) not in excused)) for a, ps in inits),
            sorted(f for f in fields if f[1] not in excused))

def differences(release, head, release_other=None):
    out = []
    for key in sorted(set(release) | set(head)):
        if key not in release:
            continue  # a configuration the release does not declare takes away nothing a test spells
        excused = set()
        if release_other is not None and key in release_other:
            # the release's own two orders disagree on whether a field is there (seed 114's lazy cycle back-edge):
            # that field, and its initializer parameter, follow names or order in the release too
            names, other_names = {f[1] for f in release[key][2]}, {f[1] for f in release_other[key][2]}
            excused = names ^ other_names
        r, h = excusing(release[key], excused), excusing(head.get(key), excused)
        if r == h:
            continue
        name = '%s.%s' % key if key[0] else key[1]
        detail = []
        if h is None:
            detail.append('the head does not declare it')
        else:
            if r[0] != h[0]: detail.append('access %s, head %s' % (r[0] or 'internal', h[0] or 'internal'))
            for field in sorted(set(r[2]) - set(h[2])): detail.append('field %s: %s missing or changed' % field[1:])
            for field in sorted(set(h[2]) - set(r[2])): detail.append('field %s: %s added' % field[1:])
            for init in sorted(set(r[1]) - set(h[1])): detail.append('init(%s) missing or changed' % ', '.join(init[1]))
            for init in sorted(set(h[1]) - set(r[1])): detail.append('init(%s) added' % ', '.join(init[1]))
        out.append('%s: %s' % (name, '; '.join(detail)))
    return out

def self_test():
    def configuration(fields, extra=''):
        parameters = ', '.join('%s: %s = .init()' % (n, t) for n, t in fields)
        return ('extension Widget {\n    public struct SafeDIOverrides {\n        public init(%s) {}\n%s%s    }\n}\n'
                % (parameters, ''.join('        public var %s: %s { __safeDI_storage.%s }\n' % (n, t, n) for n, t in fields), extra))
    both = [('widgetPart', 'Part.SafeDIMockConfiguration'), ('widgetStep', 'Step.SafeDIMockConfiguration')]
    part = both[:1]
    nonisolated = configuration(both).replace('    public struct', '    nonisolated public struct')
    cases = [
        ('the same surface', configuration(both), configuration(both), None, []),
        ('a dropped field', configuration(both), configuration(part), None, ['field widgetStep']),
        ('a dropped field the release keeps in both orders', configuration(both), configuration(part), configuration(both), ['field widgetStep']),
        ('a field the release has in one order only', configuration(both), configuration(part), configuration(part), []),
        ('a retyped field', configuration(both), configuration([both[0], ('widgetStep', 'Other')]), None, ['field widgetStep']),
        ('a narrower struct', configuration(both), configuration(both).replace('public struct', 'struct'), None, ['access public, head internal']),
        ('nonisolated beside public', nonisolated, nonisolated, None, []),
        ('a configuration the release lacks', '', configuration(both), None, []),
        ('a configuration the head lacks', configuration(both), '', None, ['the head does not declare it']),
        ('a private field', configuration(both), configuration(both, '        private let hidden: Int\n'), None, []),
    ]
    failed = 0
    for name, release, head, other, expected in cases:
        found = differences(surfaces(release), surfaces(head), surfaces(other) if other is not None else None)
        text = ' '.join(found)
        if bool(found) != bool(expected) or any(e not in text for e in expected):
            failed += 1; print('FAIL %s: %s' % (name, found or 'same'))
    if not surfaces(nonisolated): failed += 1; print('FAIL nonisolated struct not read')
    print('self-test: %d of %d cases failed' % (failed, len(cases)))
    return failed

if __name__ == '__main__':
    if sys.argv[1:] == ['--self-test']: sys.exit(1 if self_test() else 0)
    if len(sys.argv) not in (3, 4):
        print(__doc__.split('\n\n')[0], file=sys.stderr); sys.exit(2)
    found = differences(read(sys.argv[1]), read(sys.argv[2]), read(sys.argv[3]) if len(sys.argv) == 4 else None)
    print('\n'.join(found) if found else 'same')
    sys.exit(1 if found else 0)
