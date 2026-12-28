"""Plants a value that gets lost from the second round of a mock's loop on and says whether the reader notices.

Usage: plant-loops.py READER TOOL
"""

import json, os, subprocess, sys, tempfile

READER, TOOL = sys.argv[1:3]
OPENS_ITSELF = '''// module: App package: shop
import SafeDI
public final class Token: Sendable { public init() {} }
@Instantiable(generateMock: .public)
public final class Row: Instantiable {
    public init(token: Token) { self.token = token }
    @Received public let token: Token
}
@Instantiable(generateMock: .public)
public final class Screen: Instantiable {
    public init(token: Token, row: Row, screenBuilder: Instantiator<Screen>) { self.token = token; self.row = row; self.screenBuilder = screenBuilder }
    @Received public let token: Token
    @Instantiated public let row: Row
    @Instantiated public let screenBuilder: Instantiator<Screen>
}
'''
TWO_TYPES = '''// module: App package: shop
import SafeDI
public final class Token: Sendable { public init() {} }
@Instantiable(generateMock: .public)
public final class Row: Instantiable {
    public init(token: Token) { self.token = token }
    @Received public let token: Token
}
@Instantiable(generateMock: .public)
public final class Detail: Instantiable {
    public init(token: Token, row: Row, screenBuilder: Instantiator<Screen>) { self.token = token; self.row = row; self.screenBuilder = screenBuilder }
    @Received public let token: Token
    @Instantiated public let row: Row
    @Instantiated public let screenBuilder: Instantiator<Screen>
}
@Instantiable(generateMock: .public)
public final class Screen: Instantiable {
    public init(token: Token, row: Row, detailBuilder: Instantiator<Detail>) { self.token = token; self.row = row; self.detailBuilder = detailBuilder }
    @Received public let token: Token
    @Instantiated public let row: Row
    @Instantiated public let detailBuilder: Instantiator<Detail>
}
'''
folder = tempfile.mkdtemp()


def path(name):
    return os.path.join(folder, name)


def read(tool, rows, **settings):
    with open(path('in'), 'w') as file:
        file.writelines(json.dumps(row) + '\n' for row in rows)
    subprocess.run([READER, tool, path('in'), path('out'), '2'], env={**os.environ, **settings}, check=True, capture_output=True)
    with open(path('out')) as file:
        return [json.loads(line) for line in file]


def split(code):
    """The text before, of and after the screen's own mock."""
    start = code.index('extension Screen {\n    /// Overrides')
    end = code.index('#endif', start)
    return code[:start], code[start:end], code[end:]


def handing_on(body, function):
    """The mock's body with the passed token handed on from round to round."""
    body = body.replace(f'func __safeDI_{function}(__safeDI_entered', f'func __safeDI_{function}(token: Token, __safeDI_entered')
    for indentation in ('                ', '            '):
        body = body.replace(f'{indentation}__safeDI_{function}(__safeDI_entered', f'{indentation}__safeDI_{function}(token: token, __safeDI_entered')
    return body


def losing(body, function):
    """The mock's body with a new token in place of the passed one where the function opens the next round."""
    call = f'                __safeDI_{function}(token: token'
    assert body.count(call) == 1, function
    return body.replace(call, call.replace('token: token', 'token: Token()'))


read(TOOL, [{'id': f'{number:064}', 'order': 'x', 'text': text} for number, text in enumerate((OPENS_ITSELF, TWO_TYPES))], MOCKS='1', KEEP=path('made'))
with open(path('made')) as file:
    itself, two = sorted((json.loads(line) for line in file), key=lambda row: row['id'])
rows, names = [], []


def plant(name, base, parts, body):
    names.append(name)
    rows.append({**base, 'id': f'{len(rows):064}', 'made': {**base['made'], 'App': parts[0] + body + parts[2]}})


parts = split(itself['made']['App'])
body = handing_on(parts[1], 'screenBuilder')
plant('handed on', itself, parts, body)
plant('lost from the second round on', itself, parts, losing(body, 'screenBuilder'))
parts = split(two['made']['App'])
body = handing_on(handing_on(parts[1], 'screenBuilder'), 'detailBuilder')
plant('two types, handed on', two, parts, body)
plant('two types, lost from the second Screen on', two, parts, losing(body, 'screenBuilder'))
plant('two types, lost from the second Detail on', two, parts, losing(body, 'detailBuilder'))
verdicts = {int(row['id'][:64]): row['verdict'] for row in read('-', rows, MOCKS='required') if row['id'].endswith('#App.Screen.mock(token)')}
missed = [name for number, name in enumerate(names) if (verdicts.get(number) == 'RIGHT') != ('handed on' in name)]
for number, name in enumerate(names):
    print(verdicts.get(number, 'no row'), name, sep='\t')
sys.exit(1 if missed else 0)
