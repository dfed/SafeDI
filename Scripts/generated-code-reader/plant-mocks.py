"""Plants 14 mistakes in the generated mock of a small app and says which ones the reader notices.

Usage: plant-mocks.py READER TOOL
"""

import json, os, subprocess, sys, tempfile

READER, TOOL = sys.argv[1:3]
APP = '''// module: App package: shop
import SafeDI
public final class Token: Sendable { public init() {} }
public final class Badge: Sendable { public init() {} }
@Instantiable(generateMock: .public)
public final class Reader: Instantiable {
    public init(first: Token, second: Token, third: Badge?, fourth: Badge?, list: [Token], tap: @escaping () -> Void) { self.first = first; self.second = second; self.third = third; self.fourth = fourth; self.list = list; self.tap = tap }
    @Received public let first: Token
    @Received public let second: Token
    @Received(onlyIfAvailable: true) public let third: Badge?
    @Received(onlyIfAvailable: true) public let fourth: Badge?
    @Received public let list: [Token]
    @Received public let tap: () -> Void
}
@Instantiable(generateMock: .public)
public final class Other: Instantiable {
    public init(list: [Token], tap: @escaping () -> Void, first: Token, third: Badge?) { self.list = list; self.tap = tap; self.first = first; self.third = third }
    @Received public let list: [Token]
    @Received public let tap: () -> Void
    @Received public let first: Token
    @Received(onlyIfAvailable: true) public let third: Badge?
}
@Instantiable(generateMock: .public)
public final class Screen: Instantiable {
    public init(reader: Reader, other: Other, count: Int = 3, names: [String] = [], onClose: @escaping () -> Void = {}) { self.reader = reader; self.other = other }
    @Instantiated public let reader: Reader
    @Instantiated public let other: Other
}
'''
folder = tempfile.mkdtemp()
path = lambda name: os.path.join(folder, name)


def read(tool, rows, **settings):
    open(path('in'), 'w').writelines(json.dumps(row) + '\n' for row in rows)
    subprocess.run([READER, tool, path('in'), path('out'), '2'], env={**os.environ, **settings}, check=True, capture_output=True)
    return [json.loads(line) for line in open(path('out'))]


read(TOOL, [{'id': '0' * 64, 'order': 'x', 'text': APP}], MOCKS='1', KEEP=path('made'))
base = json.loads(open(path('made')).readline())
g = base['made']['App']
RD='Reader(first: first, second: second, third: third, fourth: fourth, list: list, tap: tap) }\n        let other'
i=g.index(RD); OT='Other(list: list, tap: tap, first: first, third: third) }\n        return Screen'
def rep(a,b,n=None):
    x=g
    if n=='r': assert x.count(RD)==1; return x.replace(RD,RD.replace(a,b))
    if n=='o': assert x.count(OT)==1; return x.replace(OT,OT.replace(a,b))
    assert x.count(a)>=1; k=x.rindex(a); return x[:k]+b+x[k+len(a):]
V={
'none':g,
'required swapped at one of two readers':rep('first: first, second: second','first: second, second: first','r'),
'required swapped everywhere':rep('first: first, second: second','first: second, second: first','r').replace(OT,OT.replace('first: first','first: second')),
'required swapped in Reader.mock (single reader)':g.replace('return Reader(first: first, second: second','return Reader(first: second, second: first'),
'optional swapped at one of two':rep('third: third, fourth: fourth','third: fourth, fourth: third','r'),
'optional third ignored at one of two':rep('third: third','third: nil','o'),
'optional third ignored at both':rep('third: third','third: nil','o').replace(RD,RD.replace('third: third','third: nil')),
'required array ignored at one':rep('list: list','list: []','o'),
'required array ignored at both':rep('list: list','list: []','o').replace(RD,RD.replace('list: list','list: []')),
'required closure ignored at one':rep('tap: tap','tap: {}','o'),
'required closure ignored at both':rep('tap: tap','tap: {}','o').replace(RD,RD.replace('tap: tap','tap: {}')),
'own Int ignored':rep('let count = count ?? (3)','let count = 3'),
'own array ignored':rep('let names = names ?? ([])','let names: [String] = []'),
'own closure ignored':rep('let onClose = onClose ?? ({})','let onClose: () -> Void = {}'),
'own array handed only to a wrapper that nobody reads':rep('let names = names ?? ([])','_ = __safeDI_Wrapper(value: names)\n        let names: [String] = []')+'\nstruct __safeDI_Wrapper {\n    let value: [String]?\n    init(value: [String]?) { self.value = value }\n}\n',
}
rows = []
for number, (name, code) in enumerate(V.items()):
    assert name == 'none' or code != g, name
    rows.append({**base, 'id': f'{number:064}', 'made': {**base['made'], 'App': code}})
noticed = {}
for mode in ('1', 'passed', 'required'):
    for row in read('-', rows, MOCKS=mode):
        if '__safeDI_mock' not in row['id'] and row['verdict'] != 'RIGHT':
            noticed.setdefault(int(row['id'][:64]), []).append(f"{row['id'][65:]} {row['verdict']} {(row['all'] or [row['reason']])[0]}")
for number, name in enumerate(V):
    print(name, '->', noticed[number][0] if number in noticed else 'nothing noticed')
sys.exit(0 in noticed or len(noticed) != len(V) - 1)
