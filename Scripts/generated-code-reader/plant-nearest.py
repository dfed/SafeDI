"""python3 -I plant-nearest.py MADE.jsonl OUT.jsonl : takes `nearestOfType: true` out of one call of a mock's code.
MADE holds apps with their code (`KEEP`). The code without the mistake stands beside it as `plain`, for MOCKS=overrides.
A mistake that nothing shows can be harmless: where no place of that type lies above, where the slot was entered before, or where that place is left out."""
import json
import random
import re
import sys

random.seed(5)
count = 0
with open(sys.argv[2], 'w') as out:
    for line in open(sys.argv[1]):
        if 'nearestOfType: true' not in line:
            continue
        app = json.loads(line)
        spots = [(name, found.start(), found.end()) for name, code in app['made'].items() for found in re.finditer(r', nearestOfType: true(?=\))', code)]
        if not spots:
            continue
        name, start, end = random.choice(spots)
        code = app['made'][name]
        number = code.count('\n', 0, start)
        app['others'] = {'plain': app['made']}
        app['planted'] = f"{name}:{number + 1}: {code.splitlines()[number].strip()}"
        app['made'] = dict(app['made'], **{name: code[:start] + code[end:]})
        out.write(json.dumps(app) + '\n')
        count += 1
print(count)
