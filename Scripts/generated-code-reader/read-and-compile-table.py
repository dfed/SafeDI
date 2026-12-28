"""read-and-compile-table.py again|table TEXTS : the two steps of read-and-compile.sh that join results. `again` lists the texts to look at on 412, `table` writes one row per text."""
import collections
import hashlib
import json
import os
import sys

step, texts = sys.argv[1:3]


def read(path):
    if not os.path.exists(path):
        return {}
    with open(path) as file:
        return {row['id']: row for row in map(json.loads, file)}


def compiled(path):
    if not os.path.exists(path):
        return {}
    with open(path) as file:
        return {cells[0]: cells[1:] for cells in (line.rstrip('\n').split('\t') for line in list(file)[1:])}


def compiles(cells):
    return 'not compiled' if cells is None else cells[0]


def status(verdict, mode, older_mode):
    """Whether the row may count as read. What only Swift 5 accepts never does by itself: its race has to be shown, or its values compared in Swift 5."""
    if mode == 'Swift 5 only':
        return 'ours: Swift 5 only' + (', 412 in Swift 6' if older_mode == 'Swift 6' else '')
    if mode != 'Swift 6':
        return 'ours: ' + mode + (f', 412 in {older_mode}' if older_mode.startswith('Swift') else '')
    return {'RIGHT': 'read', 'NO-ROOT': 'no root to read from'}.get(verdict, 'not right')


ours, accepted = read('ours.out'), compiled('ours.compiled.tsv')
with open(texts) as file:
    rows = [json.loads(line) for line in file]
if len({row['id'] for row in rows}) != len(rows):
    sys.exit('Two texts share one id.')
if step == 'again':
    with open('again.in', 'w') as file:
        for row in rows:
            verdict = ours.get(row['id'], {}).get('verdict')
            if verdict not in ('RIGHT', 'NO-ROOT') or accepted.get(row['id'], ['', ''])[1] != 'Swift 6':
                print(json.dumps(row), file=file)
else:
    older, older_accepted, count = read('412.out'), compiled('412.compiled.tsv'), collections.Counter()
    kinds = collections.Counter()
    with open('table.tsv', 'w') as file:
        print('id', 'sha256 of the text', 'ours read', 'first finding', 'ours compiles in', '412 read', '412 first finding', '412 compiles in', 'status', 'ours with its mocks', '412 with its mocks', 'our error without names', 'the line it stands in', 'our error', sep='\t', file=file)
        for row in rows:
            one, other = ours.get(row['id'], {}), older.get(row['id'], {})
            finding = lambda result: (next(iter((result.get('first') or {}).items()), None) or ('', result.get('reason') or ''))
            cells = [one.get('verdict', 'NO ROW'), ' '.join(finding(one)), compiles(accepted.get(row['id'])), other.get('verdict', ''), ' '.join(finding(other)), compiles(older_accepted.get(row['id'])) if other else '']
            _, with_mocks, kind, place, errors = accepted.get(row['id']) or [''] * 5
            cells.append(status(cells[0], cells[2], cells[5]))
            count[cells[0], cells[2], cells[3], cells[5]] += 1
            if cells[2] == 'Swift 5 only':
                kinds[cells[6], kind] += 1
            elif with_mocks != 'Swift 6':
                kinds['only our mocks: ' + with_mocks if cells[2] == 'Swift 6' else cells[6], kind] += 1
            cells += [with_mocks, (older_accepted.get(row['id']) or ['', ''])[1]]
            print(row['id'], hashlib.sha256(row['text'].encode()).hexdigest(), *[' '.join(cell.split())[:400] for cell in cells], kind, place[:400], errors[:400], sep='\t', file=file)
    for cells, number in [*count.most_common(), *kinds.most_common()]:
        print(number, *[cell or '-' for cell in cells], sep='\t')
