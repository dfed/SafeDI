// Distributed under the MIT License
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

/// What the bodies of one module's library types do (`BodySteps`), as that module's `.safedi` file keeps it for the modules above: names,
/// and numbers that stand for everything else. It says nothing of the libraries beneath but which of their types it calls.
///
/// `generate` for an app follows each value through these where a value of the app could reach a type wrongly (`LoopValueWalk`).
public struct StoredBodySteps: Equatable, Sendable {
	/// - Parameters:
	///   - names: See the property.
	///   - numbers: See the property.
	public init(names: [String], numbers: [Int]) {
		self.names = names
		self.numbers = numbers
	}

	/// The steps of a module whose library types lead to no place that another module can fill, leave none empty, and call no library type
	/// with steps of its own. Each of them hands on what its caller hands it, so whoever follows a value has nothing to read there.
	public static let none = StoredBodySteps(names: [], numbers: [])

	/// Every label, type and level that `numbers` refers to, by its position.
	public let names: [String]
	/// The bodies, each field after the other, as `BodySteps.numbers(of:)` lists them. Another order, or another meaning of a number, raises
	/// the format version of the file (`BinaryFile.formatVersion`).
	public let numbers: [Int]
}

/// Why `StoredBodySteps` hold no steps: another SafeDITool than the one that reads them wrote them wrongly.
struct MalformedBodySteps: Error {}

extension StoredBodySteps {
	/// What the bodies of the library types of `module` do, of which nothing is listed where no body leads to a place.
	///
	/// A type that fills every place of the library it calls has none itself, but a loop between the two can still hand a fill a wrong value,
	/// and only an app that calls it is checked for that. So the steps are listed there too.
	/// - Parameter libraryTypesWithSteps: The library types of other modules whose own modules list steps, or don't say.
	init(of module: TypeBodies, in declarations: TypeFactsModuleDeclarations, calling libraryTypesWithSteps: Set<String>) {
		self = if !libraryTypesWithSteps.isEmpty || module.bodies.contains(where: { !$0.levelUses.isEmpty || $0.items.contains(where: \.isLeftEmpty) }) || module.libraries.values.contains(where: { !$0.enumsByKey.isEmpty }) {
			StoredBodySteps(BodySteps(of: module, in: declarations), calling: libraryTypesWithSteps)
		} else {
			.none
		}
	}

	/// The steps of the bodies that the library types of `steps` reach.
	init(_ steps: BodySteps, calling libraryTypesWithSteps: Set<String>) {
		var bodiesReached = [Int]()
		var positionByBody = [Int: Int]()
		func reach(_ body: Int) {
			if body >= 0, positionByBody[body] == nil {
				positionByBody[body] = bodiesReached.count
				bodiesReached.append(body)
			}
		}
		let roots = steps.roots.sorted { steps.names[$0.key] < steps.names[$1.key] }
		roots.map(\.value).forEach(reach)
		var next = 0
		while next < bodiesReached.count {
			let body = steps.bodies[bodiesReached[next]]
			for case let .built(built, _) in body.items.map(\.kind) {
				reach(built)
			}
			body.calls.map(\.body).forEach(reach)
			reach(body.placeBuilder)
			next += 1
		}
		let hasSteps = bodiesReached.lazy.map { steps.bodies[$0] }.contains { body in
			body.leadsToPlace || body.leavesPlaceEmpty || body.kind == .libraryCall && libraryTypesWithSteps.contains(steps.names[body.type])
		}
		guard hasSteps else {
			self = .none
			return
		}
		var numbers = NumbersWriter(names: steps.names, positionByBody: positionByBody)
		numbers.write(steps.entersLoopAtTwoTypes)
		numbers.write(roots) { $0.write(name: $1.key); $0.write(body: $1.value) }
		// Shorter names first, so that the levels of numbered libraries stand in the order of their numbers, which takes the fewest bytes.
		let levels = steps.levelsHeldByCase.sorted { first, second in
			let (firstName, secondName) = (steps.names[first.key], steps.names[second.key])
			return (firstName.utf8.count, firstName) < (secondName.utf8.count, secondName)
		}
		numbers.write(levels) { numbers, level in
			numbers.write(name: level.key)
			numbers.write(level.value) { $0.write(names: $1) }
		}
		numbers.write(bodiesReached) { $0.write(steps.bodies[$1]) }
		self.init(names: numbers.names, numbers: numbers.numbers)
	}

	/// The steps, read once a run follows a value into the module.
	func steps() throws(MalformedBodySteps) -> BodySteps {
		var numbers = NumbersReader(numbers: numbers[...], nameCount: names.count)
		let entersLoopAtTwoTypes = try numbers.bool()
		let roots = try numbers.list { numbers throws(MalformedBodySteps) in try (numbers.name(), numbers.number()) }
		let levelsHeldByCase = try numbers.list { numbers throws(MalformedBodySteps) in
			try (numbers.name(), numbers.list { numbers throws(MalformedBodySteps) in try numbers.nameList() })
		}
		let bodies = try numbers.list { numbers throws(MalformedBodySteps) in try numbers.body() }
		guard numbers.isAtEnd, roots.allSatisfy({ bodies.indices.contains($0.1) }), bodies.allSatisfy({ $0.isWhole(among: bodies) }) else { throw MalformedBodySteps() }
		return BodySteps(
			bodies: bodies,
			roots: Dictionary(roots) { first, _ in first },
			levelsHeldByCase: Dictionary(levelsHeldByCase) { first, _ in first },
			names: names,
			entersLoopAtTwoTypes: entersLoopAtTwoTypes,
		)
	}
}

extension TypeBody.Item {
	/// Whether the body binds the item to `nil`, because its module knows no type that fulfills it.
	fileprivate var isLeftEmpty: Bool {
		if case .unavailable = kind {
			true
		} else {
			false
		}
	}
}

extension BodySteps.Body {
	/// Whether the body reads, makes or hands on a level: the way to a place that another module fills.
	fileprivate var leadsToPlace: Bool {
		!uses.isEmpty || !builders.isEmpty || !positionByBuilder.isEmpty
	}

	/// Whether the body leaves a value out that its module knows no type for, and offers no place to fill either.
	fileprivate var leavesPlaceEmpty: Bool {
		items.contains { item in
			if case .unavailable = item.kind {
				true
			} else {
				false
			}
		}
	}

	/// Whether every number of the body names something that is there.
	fileprivate func isWhole(among bodies: [BodySteps.Body]) -> Bool {
		func isAnswered(_ answer: BodySteps.Answer) -> Bool {
			switch answer {
			case let .item(item): items.indices.contains(item)
			case let .forwarded(position): forwardedLabels.indices.contains(position)
			case let .row(row): (0..<rowCount).contains(row)
			case let .handed(call, _): calls.indices.contains(call)
			case let .level(use): uses.indices.contains(use)
			case .field, .nothing: true
			}
		}
		func isWhole(_ use: BodySteps.LevelUse) -> Bool {
			let parts = use.made ?? [[]]
			return isAnswered(use.answer) && use.fields.allSatisfy(reads.indices.contains) && !parts.isEmpty && parts.joined().allSatisfy { member in
				if case let .made(part, _) = member {
					parts.indices.contains(part)
				} else {
					true
				}
			}
		}
		return items.allSatisfy { item in
			let isMade = switch item.kind {
			case let .built(body, call): bodies.indices.contains(body) && calls.indices.contains(call)
			case let .alias(read): reads.indices.contains(read)
			case let .place(use): uses.indices.contains(use)
			case .unavailable, .ofMock: true
			}
			return isMade && (item.waitsFor + item.leftNil).allSatisfy(items.indices.contains)
		}
			&& reads.allSatisfy { isAnswered($0.answer) && dependencies.indices.contains($0.dependency) }
			&& calls.allSatisfy { bodies.indices.contains($0.body) && $0.answers.count == bodies[$0.body].rowCount && $0.answers.allSatisfy(isAnswered) }
			&& uses.allSatisfy(isWhole)
			&& placeBuilder < bodies.count
			&& arguments.allSatisfy { $0.read.map(reads.indices.contains) ?? true }
			&& builders.allSatisfy { items.indices.contains($0.item) }
			&& positionByBuilder.allSatisfy { forwardedLabels.indices.contains($0.position) }
			&& uses.compactMap(\.levelOfSibling).allSatisfy { items.indices.contains($0.reader) && items.indices.contains($0.sibling) }
	}
}

/// Lists the fields of bodies as numbers, and each name they hold once. `NumbersReader` reads them in the same order.
private struct NumbersWriter {
	init(names: [String], positionByBody: [Int: Int]) {
		allNames = names
		self.positionByBody = positionByBody
	}

	private(set) var names = [String]()
	private(set) var numbers = [Int]()
	private let allNames: [String]
	private let positionByBody: [Int: Int]
	private var positionByName = [Int: Int]()

	mutating func write(_ number: Int) {
		numbers.append(number)
	}

	mutating func write(_ flag: Bool) {
		numbers.append(flag ? 1 : 0)
	}

	/// A number that may be missing, one higher than it is, or 0.
	mutating func write(optional number: Int?) {
		numbers.append(number.map { $0 + 1 } ?? 0)
	}

	mutating func write<Element>(_ list: some Collection<Element>, _ write: (inout NumbersWriter, Element) -> Void) {
		numbers.append(list.count)
		for element in list {
			write(&self, element)
		}
	}

	mutating func write(optionalList list: [[BodySteps.MadeMember]]?) {
		write(list != nil)
		if let list {
			write(list) { numbers, members in
				numbers.write(members) { numbers, member in
					switch member {
					case let .read(way):
						numbers.write(0)
						numbers.write(list: way)
					case let .made(part, outer):
						numbers.write(part + 1)
						numbers.write(names: outer)
					}
				}
			}
		}
	}

	mutating func write(list: [Int]) {
		numbers.append(list.count)
		numbers += list
	}

	mutating func write(name: Int) {
		if let position = positionByName[name] {
			numbers.append(position)
		} else {
			positionByName[name] = names.count
			numbers.append(names.count)
			names.append(allNames[name])
		}
	}

	mutating func write(names list: [Int]) {
		write(list) { $0.write(name: $1) }
	}

	mutating func write(optionalNames list: [Int]?) {
		write(list != nil)
		if let list {
			write(names: list)
		}
	}

	mutating func write(body: Int) {
		write(positionByBody[body] ?? -1)
	}

	mutating func write(_ key: BodySteps.Dependency.Key) {
		write(name: key.label)
		write(name: key.type)
		write(key.isBuilder)
	}

	mutating func write(_ answer: BodySteps.Answer) {
		switch answer {
		case .nothing: write(0)
		case let .item(item): numbers += [1, item]
		case let .forwarded(position): numbers += [2, position]
		case let .field(field): numbers += [3, field]
		case let .row(row): numbers += [4, row]
		case let .handed(call, row): numbers += [5, call, row]
		case let .level(use): numbers += [6, use]
		}
	}

	mutating func write(_ dependency: BodySteps.Dependency) {
		write(dependency.key)
		write(2 * dependency.wrapper + (dependency.isOptional ? 1 : 0))
		switch dependency.source {
		case .received: write(0)
		case .forwarded: write(1)
		case let .renamed(from):
			write(2)
			write(from)
		case let .instantiated(by):
			write(by == nil ? 3 : 4)
			if let by {
				write(name: by)
			}
		}
	}

	mutating func write(_ item: BodySteps.Item) {
		switch item.kind {
		case .unavailable: write(0)
		case .ofMock: write(1)
		case let .built(body, call):
			write(2)
			write(body: body)
			write(call)
		case let .alias(read): numbers += [3, read]
		case let .place(use): numbers += [4, use]
		}
		numbers += [item.dependency, item.start]
		write(list: item.waitsFor)
		write(list: item.leftNil)
	}

	mutating func write(_ use: BodySteps.LevelUse) {
		write(use.answer)
		write(list: use.way)
		write(optional: use.member)
		write(optionalList: use.made)
		write(optionalNames: use.madeAround)
		write(use.levelsHeldInMade)
		write(optionalNames: use.madeAroundMember)
		write(use.levelsHeldByMember)
		write(list: use.fields)
		write(optional: use.memberOfFillersLevel)
		write(use.isFunction)
		write(use.valuesOfFunction)
		write(use.callsWithForwarded)
		write(optional: use.levelOfSibling?.reader)
		write(optional: use.levelOfSibling?.sibling)
	}

	mutating func write(_ body: BodySteps.Body) {
		write(BodySteps.Kind.allCases.firstIndex(of: body.kind) ?? 0)
		write(name: body.type)
		write(body.dependencies) { $0.write($1) }
		write(names: body.forwardedLabels)
		write(list: body.forwardedDependencies)
		write(body.items) { $0.write($1) }
		write(body.reads) { $0.write($1.answer); $0.write($1.dependency) }
		write(body.calls) { numbers, call in
			numbers.write(call.item)
			numbers.write(body: call.body)
			numbers.write(call.answers) { $0.write($1) }
			numbers.write(call.leavesOutRequiredValue)
		}
		write(body.uses) { $0.write($1) }
		write(body.rowCount)
		write(body: body.placeBuilder)
		write(body.arguments) { $0.write(name: $1.label); $0.write(optional: $1.read) }
		write(body.builders) { $0.write(name: $1.key); $0.write($1.item) }
		write(body.positionByBuilder) { $0.write(name: $1.key); $0.write($1.position) }
	}
}

/// Reads what `NumbersWriter` listed.
private struct NumbersReader {
	var numbers: ArraySlice<Int>
	let nameCount: Int

	var isAtEnd: Bool {
		numbers.isEmpty
	}

	mutating func number() throws(MalformedBodySteps) -> Int {
		guard let number = numbers.popFirst() else { throw MalformedBodySteps() }
		return number
	}

	mutating func bool() throws(MalformedBodySteps) -> Bool {
		try number() != 0
	}

	mutating func optional() throws(MalformedBodySteps) -> Int? {
		let number = try number()
		return number > 0 ? number - 1 : nil
	}

	mutating func list<Element>(_ read: (inout NumbersReader) throws(MalformedBodySteps) -> Element) throws(MalformedBodySteps) -> [Element] {
		let count = try number()
		// Every element takes a number at least, so a wrong count reserves no memory that the file doesn't fill.
		guard (0...numbers.count).contains(count) else { throw MalformedBodySteps() }
		var list = [Element]()
		list.reserveCapacity(count)
		for _ in 0..<count {
			try list.append(read(&self))
		}
		return list
	}

	mutating func numberList() throws(MalformedBodySteps) -> [Int] {
		try list { numbers throws(MalformedBodySteps) in try numbers.number() }
	}

	mutating func name() throws(MalformedBodySteps) -> Int {
		let name = try number()
		guard (0..<nameCount).contains(name) else { throw MalformedBodySteps() }
		return name
	}

	mutating func nameList() throws(MalformedBodySteps) -> [Int] {
		try list { numbers throws(MalformedBodySteps) in try numbers.name() }
	}

	mutating func optionalNameList() throws(MalformedBodySteps) -> [Int]? {
		try bool() ? nameList() : nil
	}

	mutating func key() throws(MalformedBodySteps) -> BodySteps.Dependency.Key {
		try BodySteps.Dependency.Key(label: name(), type: name(), isBuilder: bool())
	}

	mutating func answer() throws(MalformedBodySteps) -> BodySteps.Answer {
		switch try number() {
		case 0: .nothing
		case 1: try .item(number())
		case 2: try .forwarded(number())
		case 3: try .field(number())
		case 4: try .row(number())
		case 5: try .handed(call: number(), row: number())
		case 6: try .level(use: number())
		default: throw MalformedBodySteps()
		}
	}

	mutating func dependency() throws(MalformedBodySteps) -> BodySteps.Dependency {
		let key = try key()
		let form = try number()
		let source: BodySteps.Dependency.Source = switch try number() {
		case 0: .received
		case 1: .forwarded
		case 2: try .renamed(from: self.key())
		case 3: .instantiated(by: nil)
		case 4: try .instantiated(by: name())
		default: throw MalformedBodySteps()
		}
		return BodySteps.Dependency(key: key, isOptional: form & 1 == 1, wrapper: form >> 1, source: source)
	}

	mutating func item() throws(MalformedBodySteps) -> BodySteps.Item {
		let kind: BodySteps.Item.Kind = switch try number() {
		case 0: .unavailable
		case 1: .ofMock
		case 2: try .built(body: number(), call: number())
		case 3: try .alias(read: number())
		case 4: try .place(use: number())
		default: throw MalformedBodySteps()
		}
		return try BodySteps.Item(kind: kind, dependency: number(), start: number(), waitsFor: numberList(), leftNil: numberList())
	}

	mutating func madeMember() throws(MalformedBodySteps) -> BodySteps.MadeMember {
		if let part = try optional() {
			try .made(part: part, outer: nameList())
		} else {
			try .read(numberList())
		}
	}

	mutating func use() throws(MalformedBodySteps) -> BodySteps.LevelUse {
		try BodySteps.LevelUse(
			answer: answer(),
			way: numberList(),
			member: optional(),
			made: bool() ? list { numbers throws(MalformedBodySteps) in
				try numbers.list { numbers throws(MalformedBodySteps) in try numbers.madeMember() }
			} : nil,
			madeAround: optionalNameList(),
			levelsHeldInMade: number(),
			madeAroundMember: optionalNameList(),
			levelsHeldByMember: number(),
			fields: numberList(),
			memberOfFillersLevel: optional(),
			isFunction: bool(),
			valuesOfFunction: number(),
			callsWithForwarded: bool(),
			levelOfSibling: sibling(),
		)
	}

	mutating func sibling() throws(MalformedBodySteps) -> (reader: Int, sibling: Int)? {
		let (reader, sibling) = try (optional(), optional())
		return if let reader, let sibling {
			(reader, sibling)
		} else {
			nil
		}
	}

	mutating func body() throws(MalformedBodySteps) -> BodySteps.Body {
		let kind = try number()
		guard BodySteps.Kind.allCases.indices.contains(kind) else { throw MalformedBodySteps() }
		return try BodySteps.Body(
			kind: BodySteps.Kind.allCases[kind],
			type: name(),
			dependencies: list { numbers throws(MalformedBodySteps) in try numbers.dependency() },
			forwardedLabels: nameList(),
			forwardedDependencies: numberList(),
			items: list { numbers throws(MalformedBodySteps) in try numbers.item() },
			reads: list { numbers throws(MalformedBodySteps) in try BodySteps.Read(answer: numbers.answer(), dependency: numbers.number()) },
			calls: list { numbers throws(MalformedBodySteps) in
				try BodySteps.Call(
					item: numbers.number(),
					body: numbers.number(),
					answers: numbers.list { numbers throws(MalformedBodySteps) in try numbers.answer() },
					leavesOutRequiredValue: numbers.bool(),
				)
			},
			uses: list { numbers throws(MalformedBodySteps) in try numbers.use() },
			rowCount: number(),
			placeBuilder: number(),
			arguments: list { numbers throws(MalformedBodySteps) in try BodySteps.Argument(label: numbers.name(), read: numbers.optional()) },
			builders: list { numbers throws(MalformedBodySteps) in try BodySteps.Builder(key: numbers.name(), item: numbers.number()) },
			positionByBuilder: list { numbers throws(MalformedBodySteps) in try (key: numbers.name(), position: numbers.number()) },
		)
	}
}
