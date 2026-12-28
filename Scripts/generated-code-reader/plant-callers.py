"""Plants for what an app’s caller hands in: an optional protocol, an array, a closure behind a typealias.

python3 plant-callers.py OUT writes OUT.apps.jsonl; run the reader over it with KEEP=OUT.made.jsonl, then
python3 plant-callers.py OUT plant writes OUT.plants.jsonl, where each row loses one value and has to come out WRONG.
"""
import json, re, sys
kinds={'any':('public protocol Badge: Sendable {}','(any Badge)?',True),'anyRequired':('public protocol Badge: Sendable {}','any Badge',False),'array':('','[String]',False),'arrayOptional':('','[String]?',True),'closure':('public typealias Action = @Sendable () -> Void','Action',False),'closureOptional':('public typealias Action = @Sendable () -> Void','Action?',True)}
with open(sys.argv[1] + '.apps.jsonl','w') as o:
    for k,(d,t,opt) in kinds.items():
        esc='@escaping ' if k=='closure' else ''
        rec='@Received(onlyIfAvailable: true)' if opt else '@Received'
        text=f'''// module: Houses package: shop
import SafeDI
{d}
@Instantiable
public final class Room: Instantiable, @unchecked Sendable {{
    public init(badge: {esc}{t}) {{ self.badge = badge }}
    {rec} public let badge: {t}
}}
@Instantiable(generateDependencyTree: true)
public final class House: Instantiable, @unchecked Sendable {{
    public init(room: Room, roomBuilder: Instantiator<Room>) {{ self.room = room; self.roomBuilder = roomBuilder }}
    @Instantiated public let room: Room
    @Instantiated public let roomBuilder: Instantiator<Room>
}}
'''
        app=text+f'''// module: App package: shop
import Houses
import SafeDI
@Instantiable(isRoot: true)
public final class Root: Instantiable, @unchecked Sendable {{
    public init(house: House, badge: {esc}{t}) {{ self.house = house; self.badge = badge }}
    @Instantiated public let house: House
    @Forwarded public let badge: {t}
}}
'''
        o.write(json.dumps(dict(id=k,order='written',text=text))+'\n')
if sys.argv[2:] == ['plant']:
    lost = {'any': 'nil', 'array': '[]', 'arrayOptional': 'nil', 'closure': '{}', 'closureOptional': 'nil'}
    with open(sys.argv[1] + '.plants.jsonl', 'w') as out:
        for row in map(json.loads, open(sys.argv[1] + '.made.jsonl')):
            code = row['made']['Houses']
            for number, place in enumerate(re.finditer(r'badge: badge\.instance', code)):
                if row['id'] in lost:
                    out.write(json.dumps(dict(row, id=f"{row['id']}/lost-{number}", made={'Houses': code[:place.start()] + 'badge: ' + lost[row['id']] + code[place.end():]})) + '\n')
