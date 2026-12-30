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

/// A name the code of a root invents, beside the labels the app's types give their values.

import Foundation

/// What the bodies of one module do with the values that they are handed, without how it is spelled.
struct BodySteps: Codable, Sendable {
	enum Answer: Codable, Sendable {
		case item(Int)
		case made(Int)
		case forwarded(Int)
		case field(Int)
		case row(Int)
		case handed(Int, Int)
		case level(Int)
		case nothing
		case notBoundYet
	}

	enum Kind: Codable, Equatable, Sendable {
		case type
		case libraryCall
		case level
		case placeBuilder
	}

	struct Dependency: Codable, Sendable {
		enum Source: Codable, Equatable, Sendable { case instantiated, received, forwarded }
		let label: String
		let key: String
		/// The key of what is received, which a rename’s own key differs from.
		let from: String
		let type: String
		let source: Source
		let isBuilder: Bool
	}

	struct Item: Codable, Sendable {
		enum Kind: Codable, Sendable { case built(body: Int, call: Int), alias(read: Int), unavailable, place(use: Int), other }
		let kind: Kind
		let dependency: Int
		/// The items that are bound before this one in every property order.
		let first: [Int]
	}

	struct Read: Codable, Sendable { let answer: Answer, dependency: Int }
	struct Call: Codable, Sendable { let spot: Int, body: Int, answers: [Answer] }
	struct Step: Codable, Sendable { let position: Int }
	enum Member: Codable, Sendable { case read([Int]), made(part: Int, outer: [String]) }
	struct Use: Codable, Sendable {
		let answer: Answer
		let way: [Int]
		let member: Int?
		let levelsHeldByMember: Int
		let made: [[Member]]?
		let madeAround: [String]?
		let heldInMade: Int
		let madeAroundMember: [String]?
		let fields: [Int]
		let fillersMember: Int?
		let fillersMemberTakesValues: Bool
		let isFunction: Bool
	}

	struct Body: Codable, Sendable {
		let kind: Kind
		let type: String
		let dependencies: [Dependency]
		let forwardedLabels: [String]
		let forwardedDependencies: [Int]
		let items: [Item]
		let reads: [Read]
		let calls: [Call]
		let uses: [Use]
		let rows: Int
		let placeBuilder: Int
		let arguments: [Argument]
		let builders: [Builder]
		let positionByBuilder: [String: Int]
	}

	struct Argument: Codable, Sendable { let label: String, read: Int? }
	struct Builder: Codable, Sendable { let key: String, spot: Int }

	var bodies = [Body]()
	/// The body of each root, by its type.
	var roots = [String: Int]()
	/// The levels that each case of a level holds, by the level.
	var enums = [String: [[String]]]()
}

extension BodySteps {
	static func key(_ property: Property) -> (key: String, isBuilder: Bool) {
		let isBuilder = property.propertyType.isAnyInstantiator
		return ("\(property.label)|\(isBuilder ? "b" : "")\(core(property.typeDescription))", isBuilder)
	}

	static func core(_ type: TypeDescription) -> String {
		type.unwrapped.asInstantiatedType.unwrapped.asInstantiatedType.withoutAny.asSource
	}

	init(of module: TypeBodies, in declarations: TypeFactsModuleDeclarations) {
		func answer(_ answer: TypeBody.Answer) -> Answer {
			switch answer {
			case let .item(item): .item(Int(item))
			case let .made(item): .made(Int(item))
			case let .forwarded(position): .forwarded(Int(position))
			case let .field(_, field): .field(Int(field))
			case let .row(row): .row(Int(row))
			case let .handed(call, row): .handed(Int(call), Int(row))
			case let .level(use): .level(Int(use))
			case .nothing: .nothing
			case .notBoundYet: .notBoundYet
			}
		}
		func add(_ scopeEnum: SeamSignature.ScopeEnum) {
			enums[scopeEnum.key.spelling] = scopeEnum.cases.map { $0.levelsHeld.map(\.spelling) }
		}
		for library in module.libraries.values {
			for scopeEnum in library.enumsByKey.values {
				add(scopeEnum)
			}
		}
		var seen = Set<String>()
		for body in module.bodies {
			if let builders = body.scope.calledBuilders, seen.insert(body.scope.instantiable.concreteInstantiable.asSource).inserted {
				for scopeEnum in builders.enumsByKey.values {
					add(scopeEnum)
				}
			}
			for use in body.levelUses {
				for step in use.way + [use.member, use.memberOfFillersLevel].compactMap(\.self) {
					add(step.scopeEnum)
				}
				for part in use.made?.parts ?? [] {
					add(part.scopeEnum)
				}
			}
			let kind: Kind = switch body.kind {
			case .type: .type
			case .libraryCall: .libraryCall
			case .level: .level
			case .placeBuilder: .placeBuilder
			}
			var first = [[Int]](repeating: [], count: body.items.count)
			if case .type = body.kind, body.declaration >= 0 {
				let starts = body.library.flatMap { module.libraries[$0] }?.propertiesStartingLast[body.scope.instantiable.concreteInstantiable] ?? [:]
				let propertiesFirst = declarations.propertiesBoundFirst(of: Int(body.declaration), startingAfterSiblings: starts)
				for (index, item) in body.items.enumerated() {
					let before = propertiesFirst[item.property] ?? []
					first[index] = body.items.indices.filter { before.contains(body.items[$0].property) }
				}
			}
			bodies.append(Body(
				kind: kind,
				type: body.scope.instantiable.concreteInstantiable.asSource,
				dependencies: body.scope.instantiable.dependencies.map { dependency in
					let (own, isBuilder) = Self.key(dependency.property)
					let (from, source): (String, Dependency.Source) = switch dependency.source {
					case .instantiated: (own, .instantiated)
					case .received: (own, .received)
					case let .aliased(fulfilling, _, _): (Self.key(fulfilling).key, .received)
					case .forwarded: (own, .forwarded)
					}
					return Dependency(label: dependency.property.label, key: own, from: from, type: Self.core(dependency.property.typeDescription), source: source, isBuilder: isBuilder)
				},
				forwardedLabels: body.forwarded.map(\.label),
				forwardedDependencies: body.forwardedDependencies.map(Int.init),
				items: body.items.enumerated().map { index, item in
					let kind: Item.Kind = switch item.kind {
					case let .built(body, call, _): .built(body: Int(body), call: Int(call))
					case let .alias(_, read, _, _): .alias(read: Int(read))
					case .unavailable: .unavailable
					case let .place(use): .place(use: Int(use))
					case .evaluated, .keptByLoop: .other
					}
					return Item(kind: kind, dependency: Int(item.dependency), first: first[index])
				},
				reads: body.reads.map { Read(answer: answer($0.answer), dependency: Int($0.dependency)) },
				calls: body.calls.map { Call(spot: Int($0.spot), body: Int($0.body), answers: $0.answers.map(answer)) },
				uses: body.levelUses.map { use in
					Use(
						answer: answer(use.answer),
						way: use.way.map(\.position),
						member: use.member?.position,
						levelsHeldByMember: (use.member ?? use.memberOfFillersLevel).map { $0.scopeEnum.cases[$0.position].levelsHeld.count } ?? 0,
						made: use.made?.parts.map { part in
							part.members.map { member in
								switch member {
								case let .read(way): .read(way.map(\.position))
								case let .made(part, outer): .made(part: part, outer: outer.map(\.spelling))
								}
							}
						},
						madeAround: use.levelMadeAround?.keys.map(\.spelling),
						heldInMade: use.levelsHeldInMade,
						madeAroundMember: use.levelMadeAroundMember?.keys.map(\.spelling),
						fields: use.fields.map(Int.init),
						fillersMember: use.memberOfFillersLevel?.position,
						fillersMemberTakesValues: use.memberOfFillersLevel.map { !($0.scopeEnum.cases[$0.position].values?.fields.isEmpty ?? true) } ?? false,
						isFunction: use.valuesOfFunction > 0 || use.callsWithForwarded || use.structOfForwarded != nil,
					)
				},
				rows: body.rows.count,
				placeBuilder: Int(body.placeBuilder),
				arguments: body.arguments.map { argument in
					switch argument {
					case let .read(label, read), let .levelWithoutScope(label, read): Argument(label: label, read: Int(read))
					case let .bound(label, _): Argument(label: label, read: nil)
					}
				},
				builders: body.builderArguments.map { Builder(key: $0.enumKey.spelling, spot: Int($0.spot)) },
				positionByBuilder: Dictionary(uniqueKeysWithValues: body.positionByBuilder.map { ($0.spelling, Int($1)) }),
			))
		}
		for root in module.roots where bodies[root].isRootOfLibrary(in: module.bodies[root]) {
			roots[bodies[root].type] = root
		}
	}
}

extension BodySteps.Body {
	fileprivate func isRootOfLibrary(in body: TypeBody) -> Bool {
		body.isRoot
	}
}

/// Follows every value of an app through the bodies of its modules, round after round, until each state was met before.
struct LoopValueWalk {
	struct Stop: Error { let reason: String, isWrong: Bool }

	indirect enum Value {
		case none
		/// One value of its own, and the family of properties that can name it.
		case cell(Int, family: Int)
		case level(Level)

		var isNone: Bool {
			if case .none = self {
				true
			} else {
				false
			}
		}
	}

	enum Level {
		case formed(Context)
		case around(String, Value)
		case made(record: Int, body: Int, use: Int, part: Int, from: Value)
	}

	final class Context {
		let record: Int, body: Int
		var rows: [Value], forwarded: [Value] = []
		var frame: Frame?
		var owner: (context: Context, call: Int)?
		var spot = -1
		var fields = [Value]()
		var handed = [Int: [Value]]()
		init(record: Int, body: Int, rows: [Value]) {
			self.record = record; self.body = body; self.rows = rows
		}

		func copy() -> Context {
			let copy = Context(record: record, body: body, rows: rows)
			copy.forwarded = forwarded; copy.frame = frame; copy.owner = owner; copy.spot = spot; copy.fields = fields; copy.handed = handed
			return copy
		}
	}

	final class Frame {
		let id: Int
		var items: [Value?]
		var fills = [Int: Context]()
		init(id: Int, count: Int) {
			self.id = id; items = Array(repeating: nil, count: count)
		}
	}

	private enum Found { case value(Value), fill(Context) }

	let records: [BodySteps]
	let typesBuilt: Set<String>
	let limit: Int
	private(set) var steps = 0
	private(set) var states = 0
	private var identifiers = 0
	private var rootByType = [String: (record: Int, body: Int)]()
	/// The nearest declaration of a property, and whether only the order of properties tells that it is bound before what is opened.
	struct Nearest { let value: Value, isByOrder: Bool }

	private var queue = [(context: Context, given: [String: Nearest], way: String)]()
	/// Where a value was read that the other property order may hide.
	private(set) var readByOrder: String?
	private var seen = Set<[Int]>()
	private var numberByStructure = [[Int]: Int]()
	private var cellByBuilder = [[Int]: Int]()
	private var numberByName = [String: Int]()
	private let familyByKey: [String: Int]
	/// The keys that some type receives: what else is declared on the way can't be anyone’s nearest value.
	private let received: Set<String>

	init(records: [BodySteps], typesBuilt: Set<String>, limit: Int) {
		self.records = records
		self.typesBuilt = typesBuilt
		self.limit = limit
		for (index, record) in records.enumerated().dropFirst() {
			for (type, body) in record.roots {
				rootByType[type] = (index, body)
			}
		}
		received = Set(records.lazy.flatMap(\.bodies).flatMap(\.dependencies).filter { $0.source == .received }.map(\.from))
		// The properties that a rename joins are one family: a value of one of them can stand where another is asked for.
		var parents = [String: String]()
		func top(_ key: String) -> String {
			var key = key
			while let parent = parents[key], parent != key {
				key = parent
			}
			return key
		}
		for body in records.lazy.flatMap(\.bodies) {
			for dependency in body.dependencies {
				let (one, other) = (top(dependency.key), top(dependency.from))
				parents[one] = min(one, other)
				parents[other] = min(one, other)
			}
		}
		var numberByTop = [String: Int]()
		familyByKey = Dictionary(uniqueKeysWithValues: parents.keys.sorted().map { key in
			let top = top(key)
			let number = numberByTop[top, default: numberByTop.count]
			numberByTop[top] = number
			return (key, number)
		})
	}

	private func body(_ context: Context) -> BodySteps.Body {
		records[context.record].bodies[context.body]
	}

	private mutating func identifier() -> Int {
		identifiers += 1
		return identifiers
	}

	private mutating func step() throws {
		steps += 1
		if steps > limit {
			throw Stop(reason: "limit", isWrong: false)
		}
	}

	/// Whether every value that the root of the index `root` among the first record’s bodies leads to is the nearest one.
	mutating func follow(root: Int) throws {
		try open(Context(record: 0, body: root, rows: [Value](repeating: .none, count: records[0].bodies[root].rows)), forwarded: nil, given: [:], way: records[0].bodies[root].type)
		while let next = queue.popLast() {
			let item = body(next.context).items[next.context.spot]
			guard case let .built(called, call) = item.kind else { throw Stop(reason: "opens no body", isWrong: false) }
			let rows = try answers(call, in: next.context)
			guard isNew(record: next.context.record, body: called, rows: rows, given: next.given) else { continue }
			states += 1
			try open(Context(record: next.context.record, body: called, rows: rows), forwarded: nil, given: next.given, way: next.way)
		}
	}

	private mutating func answers(_ call: Int, in context: Context) throws -> [Value] {
		try body(context).calls[call].answers.map { try value($0, in: context) }
	}

	private mutating func open(_ context: Context, forwarded: [Value]?, given: [String: Nearest], way: String) throws {
		try step()
		let body = body(context)
		context.forwarded = forwarded ?? body.forwardedLabels.indices.map { position in
			let family = body.forwardedDependencies.indices.contains(position) ? familyByKey[body.dependencies[body.forwardedDependencies[position]].key] : nil
			return .cell(identifier(), family: family ?? -1)
		}
		switch body.kind {
		case .type: break
		case .libraryCall:
			let frame = Frame(id: identifier(), count: body.items.count)
			context.frame = frame
			for item in body.items.indices {
				_ = try? value(ofItem: item, in: context)
			}
			guard let root = rootByType[body.type] else { throw Stop(reason: "no record of \(body.type)", isWrong: false) }
			let called = records[root.record].bodies[root.body]
			var valueByLabel = [String: Value]()
			for argument in body.arguments {
				let label = called.forwardedLabels.contains(argument.label) || !argument.label.hasPrefix("__safeDI_") ? argument.label : String(argument.label.dropFirst("__safeDI_".count))
				guard valueByLabel[label] == nil else { throw Stop(reason: "two arguments \(label) of \(body.type)", isWrong: false) }
				if let read = argument.read {
					valueByLabel[label] = try value(body.reads[read].answer, in: context)
				} else if let position = body.forwardedLabels.firstIndex(of: argument.label) {
					valueByLabel[label] = context.forwarded[position]
				} else {
					throw Stop(reason: "bound argument of a call", isWrong: false)
				}
			}
			var handed = called.forwardedLabels.map { valueByLabel[$0] ?? .none }
			let known = Set(called.forwardedLabels)
			for label in valueByLabel.keys where !known.contains(label) {
				throw Stop(reason: "unknown argument \(label) of \(body.type)", isWrong: false)
			}
			for builder in body.builders {
				guard let position = called.positionByBuilder[builder.key] else { throw Stop(reason: "unknown builder of \(body.type)", isWrong: false) }
				let held = context.copy()
				held.spot = builder.spot
				let found: Found = switch body.items[builder.spot].kind {
				case let .place(use): try read(use, in: held)
				case .built, .alias, .unavailable, .other: try member(at: builder.spot, of: held)
				}
				switch found {
				case let .value(value): handed[position] = value
				case .fill: throw Stop(reason: "a fill for a builder", isWrong: false)
				}
			}
			let next = Context(record: root.record, body: root.body, rows: [Value](repeating: .none, count: called.rows))
			try open(next, forwarded: handed, given: given, way: way)
			return
		case .level, .placeBuilder: throw Stop(reason: "opens a level", isWrong: false)
		}
		let frame = Frame(id: identifier(), count: body.items.count)
		context.frame = frame
		var itemByDependency = [Int: Int](), readByDependency = [Int: Int]()
		for (index, item) in body.items.enumerated() {
			itemByDependency[item.dependency] = index
		}
		for argument in body.arguments {
			if let read = argument.read {
				readByDependency[body.reads[read].dependency] = read
			}
		}
		var values = [Value]()
		for (index, dependency) in body.dependencies.enumerated() {
			try step()
			if let item = itemByDependency[index] {
				try values.append(value(ofItem: item, in: context))
			} else if let position = body.forwardedDependencies.firstIndex(of: index) {
				values.append(context.forwarded[position])
			} else if let read = readByDependency[index] {
				try values.append(value(body.reads[read].answer, in: context))
			} else if let position = body.forwardedLabels.firstIndex(of: dependency.label) {
				values.append(context.forwarded[position])
			} else {
				throw Stop(reason: "no value for \(body.type).\(dependency.label)", isWrong: false)
			}
		}
		var declared = given
		for (index, dependency) in body.dependencies.enumerated() where dependency.source != .received && received.contains(dependency.key) {
			declared[dependency.key] = Nearest(value: values[index], isByOrder: false)
		}
		for (index, dependency) in body.dependencies.enumerated() {
			switch dependency.source {
			case .received:
				let isBesideDeclaration = dependency.from != dependency.key && body.dependencies.contains { $0.source != .received && $0.key == dependency.from }
				let nearest = (isBesideDeclaration ? declared : given)[dependency.from]
				let expected = nearest?.value ?? .none
				if nearest?.isByOrder == true, readByOrder == nil {
					readByOrder = "\(way): \(body.type).\(dependency.label)"
				}
				if !Self.isSame(values[index], expected) {
					throw Stop(reason: "\(way): \(body.type).\(dependency.label) is \(Self.text(values[index])), nearest \(Self.text(expected))", isWrong: true)
				}
				if dependency.from != dependency.key {
					declared[dependency.key] = Nearest(value: values[index], isByOrder: false)
				}
			case .instantiated:
				if values[index].isNone, typesBuilt.contains(dependency.type) {
					throw Stop(reason: "\(way): \(body.type).\(dependency.label) is empty", isWrong: true)
				}
			case .forwarded: break
			}
		}
		for (index, dependency) in body.dependencies.enumerated() where dependency.source == .instantiated {
			guard !values[index].isNone, let item = itemByDependency[index] else { continue }
			var beneath = declared
			for (sibling, other) in itemByDependency where other != item && !body.items[item].first.contains(other) {
				let key = body.dependencies[sibling].key
				// Where the value further out is the same one, it makes no difference which of the two is handed on.
				if let nearest = beneath[key], !Self.isSame(nearest.value, given[key]?.value ?? .none) {
					beneath[key] = Nearest(value: nearest.value, isByOrder: true)
				}
			}
			if !dependency.isBuilder {
				beneath[dependency.key] = given[dependency.key]
				for renamed in body.dependencies where renamed.source == .received && renamed.from == dependency.key && renamed.key != renamed.from {
					beneath[renamed.key] = given[renamed.key]
				}
			}
			queue.append((opened(item, in: context), beneath, "\(way).\(dependency.label)"))
		}
	}

	/// What opens the item `item` of the type that `context` is of.
	private func opened(_ item: Int, in context: Context) -> Context {
		if let fill = context.frame?.fills[item] {
			return fill
		}
		let opened = context.copy()
		opened.spot = item
		return opened
	}

	/// The value that the item `item` of the type of `context` makes. Two builders of one body that are handed the same values
	/// build the same, so they count as one.
	private mutating func cell(ofItem item: Int, in context: Context) throws -> Value {
		let body = body(context)
		guard body.dependencies.indices.contains(body.items[item].dependency) else { return .cell(identifier(), family: -1) }
		let dependency = body.dependencies[body.items[item].dependency]
		let family = familyByKey[dependency.key] ?? -1
		guard dependency.isBuilder else { return .cell(identifier(), family: family) }
		let opened = opened(item, in: context)
		guard case let .built(built, call) = self.body(opened).items[opened.spot].kind else { throw Stop(reason: "a builder that builds nothing", isWrong: false) }
		let builtBody = records[opened.record].bodies[built]
		var values = try answers(call, in: opened)
		var handed = [family, opened.record, built]
		if builtBody.items.isEmpty, builtBody.kind == .type {
			// Two modules each have a body of their own for a type that makes nothing: what it reads is all that tells them apart.
			var valueByDependency = [Value](repeating: .none, count: builtBody.dependencies.count)
			for read in builtBody.reads where valueByDependency.indices.contains(read.dependency) {
				guard case let .row(row) = read.answer else { continue }
				valueByDependency[read.dependency] = values[row]
			}
			if builtBody.reads.allSatisfy({
				read in if case .row = read.answer {
					true
				} else {
					false
				}
			}) {
				values = valueByDependency
				handed = [family, -1, number(of: builtBody.type)]
			}
		}
		for value in values {
			switch value {
			case .none: handed.append(-1)
			case let .cell(cell, _): handed.append(cell)
			case .level: return .cell(identifier(), family: family)
			}
		}
		let cell = cellByBuilder[handed] ?? identifier()
		cellByBuilder[handed] = cell
		return .cell(cell, family: family)
	}

	private static func isSame(_ one: Value, _ other: Value) -> Bool {
		switch (one, other) {
		case (.none, .none): true
		case let (.cell(one, _), .cell(other, _)): one == other
		case (.none, _), (.cell, _), (.level, _): false
		}
	}

	private static func text(_ value: Value) -> String {
		switch value {
		case .none: "nil"
		case let .cell(cell, _): "\(cell)"
		case .level: "a level"
		}
	}

	private mutating func value(ofItem item: Int, in context: Context) throws -> Value {
		guard let frame = context.frame else { throw Stop(reason: "an item outside a type", isWrong: false) }
		if let value = frame.items[item] {
			return value
		}
		try step()
		let body = body(context)
		let value: Value
		switch body.items[item].kind {
		case .built: value = try cell(ofItem: item, in: context)
		case let .alias(read): value = try self.value(body.reads[read].answer, in: context)
		case .unavailable: value = .none
		case let .place(use):
			switch try read(use, in: context) {
			case .value(.none): value = .none
			case let .fill(fill):
				frame.fills[item] = fill
				value = try cell(ofItem: item, in: context)
			case .value: throw Stop(reason: "a level in a place", isWrong: false)
			}
		case .other: throw Stop(reason: "an item of a mock", isWrong: false)
		}
		frame.items[item] = value
		return value
	}

	private mutating func value(_ answer: BodySteps.Answer, in context: Context) throws -> Value {
		try step()
		switch answer {
		case let .item(item), let .made(item): return try value(ofItem: item, in: context)
		case let .forwarded(position): return context.forwarded[position]
		case let .field(field):
			guard context.fields.indices.contains(field) else { throw Stop(reason: "no field", isWrong: false) }
			return context.fields[field]
		case let .row(row): return context.rows[row]
		case let .handed(call, row):
			guard let handed = context.handed[call] else { throw Stop(reason: "nothing handed", isWrong: false) }
			return handed[row]
		case let .level(use):
			switch try read(use, in: context) {
			case let .value(value): return value
			case .fill: throw Stop(reason: "a fill as a level", isWrong: false)
			}
		case .nothing: return .none
		case .notBoundYet: throw Stop(reason: "not bound yet", isWrong: false)
		}
	}

	/// What the use of the index `use` of a level reads.
	private mutating func read(_ index: Int, in context: Context, of known: Value? = nil) throws -> Found {
		try step()
		let body = body(context)
		let use = body.uses[index]
		guard !use.isFunction, !use.fillersMemberTakesValues else { throw Stop(reason: "a function of a level", isWrong: false) }
		let found = try known ?? value(use.answer, in: context)
		var read: Found
		func made(of value: Value) -> Value {
			use.made == nil || value.isNone ? value : .level(.made(record: context.record, body: context.body, use: index, part: 0, from: value))
		}
		let level: Value
		if let keys = use.madeAround {
			let held = try found.isNone ? .none : made(of: follow(use.way, from: found))
			level = Self.around(held.isNone ? keys : keys.dropLast(use.heldInMade), held)
		} else {
			level = try follow(use.way, from: found)
		}
		if let position = use.member {
			let fields: [Value] = try body.kind == .type || body.kind == .libraryCall ? use.fields.map { try value(body.reads[$0].answer, in: context) } : context.fields
			read = try member(position, of: level, handing: fields)
		} else {
			read = .value(level)
		}
		if use.made != nil, use.madeAround == nil {
			guard case let .value(value) = read else { throw Stop(reason: "a level made of a fill", isWrong: false) }
			read = .value(made(of: value))
		}
		if let position = use.fillersMember {
			guard case let .value(value) = read else { throw Stop(reason: "a member of a fill", isWrong: false) }
			read = try member(position, of: value, handing: [])
		}
		if let keys = use.madeAroundMember {
			guard case let .value(value) = read else { throw Stop(reason: "a level around a fill", isWrong: false) }
			read = .value(Self.around(value.isNone ? keys : keys.dropLast(use.levelsHeldByMember), value))
		}
		return read
	}

	private static func around(_ keys: [String], _ value: Value) -> Value {
		keys.reversed().reduce(value) { .level(.around($1, $0)) }
	}

	private mutating func follow(_ way: [Int], from level: Value) throws -> Value {
		var level = level
		for position in way {
			guard case let .value(next) = try member(position, of: level, handing: []) else { throw Stop(reason: "a way through a fill", isWrong: false) }
			level = next
		}
		return level
	}

	/// What the member at `position` of `level` returns where it is handed `fields`.
	private mutating func member(_ position: Int, of level: Value, handing fields: [Value]) throws -> Found {
		try step()
		switch level {
		case .none: return .value(.none)
		case .cell: throw Stop(reason: "a member of no level", isWrong: false)
		case let .level(.formed(context)):
			let opened = context.copy()
			opened.spot = position
			opened.fields = fields
			return try member(at: position, of: opened)
		case let .level(.around(key, value)):
			guard let held = records.lazy.compactMap({ $0.enums[key] }).first, held.indices.contains(position) else { throw Stop(reason: "an unknown level", isWrong: false) }
			return .value(Self.around(held[position], value))
		case let .level(.made(record, body, use, part, from)):
			guard let parts = records[record].bodies[body].uses[use].made else { throw Stop(reason: "no parts", isWrong: false) }
			switch parts[part][position] {
			case let .read(way): return try .value(follow(way, from: from))
			case let .made(part, outer): return .value(Self.around(outer, .level(.made(record: record, body: body, use: use, part: part, from: from))))
			}
		}
	}

	private mutating func member(at position: Int, of context: Context) throws -> Found {
		let body = body(context)
		guard body.items.indices.contains(position) else { return .value(.none) }
		switch body.items[position].kind {
		case let .built(built, call):
			return switch records[context.record].bodies[built].kind {
			case .level, .placeBuilder: try .value(levelCalled(by: call, in: context))
			case .type, .libraryCall: .fill(context)
			}
		case .unavailable: return .value(.none)
		case let .place(use): return try read(use, in: context)
		case .alias, .other: throw Stop(reason: "a level's member of another kind", isWrong: false)
		}
	}

	private mutating func levelCalled(by index: Int, in context: Context) throws -> Value {
		try step()
		let call = body(context).calls[index]
		let called = records[context.record].bodies[call.body]
		let rows = try answers(index, in: context)
		switch called.kind {
		case .placeBuilder:
			guard let owner = context.owner else { throw Stop(reason: "no closure", isWrong: false) }
			let inside = owner.context.copy()
			inside.handed[owner.call] = rows
			let calls = body(inside).calls
			guard calls.indices.contains(owner.call + 1), calls[owner.call + 1].spot == calls[owner.call].spot else { throw Stop(reason: "no later call", isWrong: false) }
			return try levelCalled(by: owner.call + 1, in: inside)
		case .level:
			let level = Context(record: context.record, body: call.body, rows: rows)
			if called.placeBuilder >= 0 {
				level.owner = (context, index)
			}
			return .level(.formed(level))
		case .type, .libraryCall: throw Stop(reason: "a level that is a type", isWrong: false)
		}
	}

	private mutating func number(of name: String) -> Int {
		if let number = numberByName[name] {
			return number
		}
		numberByName[name] = numberByName.count
		return numberByName.count - 1
	}

	/// What an owner of a level hands on when the level’s place builder is called: what the call itself is handed isn’t known yet.
	indirect private enum Later {
		case argument(depth: Int, row: Int)
		case known(Value)
		case read(record: Int, body: Int, use: Int, of: Later, fields: [Value])
	}

	private mutating func later(_ answer: BodySteps.Answer, in owner: Context, handing handed: [Int: [Later]]) throws -> Later {
		switch answer {
		case let .handed(call, row):
			if let rows = handed[call] {
				return rows[row]
			}
			return try .known(value(answer, in: owner))
		case let .level(use):
			let body = body(owner)
			let read = try later(body.uses[use].answer, in: owner, handing: handed)
			if case let .known(value) = read {
				guard case let .value(value) = try self.read(use, in: owner, of: value) else { throw Stop(reason: "a fill as a level", isWrong: false) }
				return .known(value)
			}
			let fields: [Value] = try body.kind == .type || body.kind == .libraryCall ? body.uses[use].fields.map { try value(body.reads[$0].answer, in: owner) } : owner.fields
			return .read(record: owner.record, body: owner.body, use: use, of: read, fields: fields)
		case .item, .made, .forwarded, .field, .row, .nothing, .notBoundYet:
			return try .known(value(answer, in: owner))
		}
	}

	/// Whether the body called with `rows` where `given` is declared can show anything that no state before it showed.
	///
	/// Whether a value is the nearest one of its family depends on what the levels hold (the structure) and on which of that family’s
	/// values are the same, never on the values of another family. So a state is new only where the structure is, or where a family’s
	/// values stand in it as they never did before. Rounds that mix older values of many families add up and don’t multiply.
	private mutating func isNew(record: Int, body: Int, rows: [Value], given: [String: Nearest]) -> Bool {
		var structure = [record, body], cells = [Int: [Int]]()
		func add(_ value: Value) {
			switch value {
			case .none: structure.append(-1)
			case let .cell(cell, family):
				structure += [-2, family]
				cells[family, default: []].append(cell)
			case let .level(level):
				switch level {
				case let .formed(context): structure.append(-4); add(context)
				case let .around(key, value): structure += [-5, number(of: key)]; add(value)
				case let .made(record, body, use, part, from): structure += [-6, record, body, use, part]; add(from)
				}
			}
		}
		func add(_ context: Context) {
			structure += [context.record, context.body, context.spot]
			context.rows.forEach(add); context.fields.forEach(add); context.forwarded.forEach(add)
			for call in context.handed.keys.sorted() {
				structure += [-7, call]; context.handed[call]?.forEach(add)
			}
			if let frame = context.frame {
				structure.append(-9)
				for item in frame.items {
					switch item {
					case nil: structure.append(-15)
					case Value.none?: structure.append(-16)
					case let .cell(cell, family)?:
						structure += [-17, family]
						cells[family, default: []].append(cell)
					case .level?: structure.append(-18)
					}
				}
			}
			if let owner = context.owner {
				structure.append(-8)
				let rows = records[context.record].bodies[self.body(context).placeBuilder].rows
				addWhatIsReadLater(of: owner.context, after: owner.call, handing: [owner.call: (0..<rows).map { .argument(depth: 0, row: $0) }], depth: 0)
			}
		}
		func add(_ later: Later) {
			switch later {
			case let .argument(depth, row): structure += [-11, depth, row]
			case let .known(value): add(value)
			case let .read(record, body, use, value, fields):
				structure += [-12, record, body, use]
				add(value)
				fields.forEach(add)
			}
		}
		/// A level’s place builder calls what its owner calls next, handing it `handed`. Where that is the owner’s own place builder, the
		/// call goes on to the owner’s owner, and only where it ends and with which values counts, not over how many rounds it went.
		func addWhatIsReadLater(of owner: Context, after index: Int, handing handed: [Int: [Later]], depth: Int) {
			let calls = self.body(owner).calls
			guard calls.indices.contains(index + 1), calls[index + 1].spot == calls[index].spot else { structure.append(-10); return }
			steps += 1
			let call = calls[index + 1]
			guard let answers = try? call.answers.map({ try later($0, in: owner, handing: handed) }) else {
				structure.append(-13)
				add(owner)
				return
			}
			let called = records[owner.record].bodies[call.body]
			if called.kind == .placeBuilder {
				guard let outer = owner.owner else { structure.append(-10); return }
				addWhatIsReadLater(of: outer.context, after: outer.call, handing: [outer.call: answers], depth: depth)
			} else {
				structure += [-14, owner.record, call.body]
				answers.forEach(add)
				if called.placeBuilder >= 0 {
					var handed = handed
					handed[index + 1] = (0..<records[owner.record].bodies[called.placeBuilder].rows).map { .argument(depth: depth + 1, row: $0) }
					addWhatIsReadLater(of: owner, after: index + 1, handing: handed, depth: depth + 1)
				}
			}
		}
		rows.forEach(add)
		steps += structure.count
		let shape = numberByStructure[structure] ?? numberByStructure.count
		numberByStructure[structure] = shape
		for (key, nearest) in given.sorted(by: { $0.key < $1.key }) {
			guard case let .cell(cell, family) = nearest.value else { continue }
			cells[family, default: []] += [-1 - 2 * number(of: key) - (nearest.isByOrder ? 1 : 0), cell]
		}
		var isNew = seen.insert([shape]).inserted
		for (family, cells) in cells {
			steps += cells.count
			var numbers = [Int: Int]()
			let print = [shape, family] + cells.map { cell in
				guard cell >= 0 else { return cell }
				let number = numbers[cell, default: numbers.count]
				numbers[cell] = number
				return number
			}
			if seen.insert(print).inserted {
				isNew = true
			}
		}
		return isNew
	}
}

extension DependencyTreeGenerator {
	/// Trial: whether every value of each of the app’s roots `roots` is right.
	func trialWalk(_ bodies: TypeBodies, in declarations: TypeFactsModuleDeclarations, roots: [Int], foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) async throws -> [Bool] {
		guard !roots.isEmpty else { return [] }
		let clock = ContinuousClock()
		let start = clock.now
		var records = [BodySteps(of: bodies, in: declarations)]
		// The modules of the library types that this one sees, each read from its file or worked out from its sources.
		var libraries = [String: [(type: TypeDescription, seam: SeamResolution.ForeignSeam)]]()
		for (type, seam) in seams.foreignSeams {
			if let name = seam.declaringModule.moduleName {
				libraries[name, default: []].append((type, seam))
			}
		}
		for (_, seamsOfModule) in libraries.sorted(by: { $0.key < $1.key }) {
			guard let seam = seamsOfModule.first?.seam else { continue }
			if let stored = seam.storedSignatures {
				for steps in try stored.read().compactMap(\.bodySteps) {
					try records.append(BodySteps(steps))
				}
			} else {
				try await records.append(bodiesOfLibraries(ofModule: seam.declaringModule, declaring: Set(seamsOfModule.map(\.type)), seeing: seam.visibleDeclarations(), calling: foreignSeamRoots).steps)
			}
		}
		let read = clock.now
		let typesBuilt = Set(typeDescriptionToFulfillingInstantiableMap.keys.map(BodySteps.core))
		return roots.map { root in
			var walk = LoopValueWalk(records: records, typesBuilt: typesBuilt, limit: 1_000_000)
			var text = "right"
			var isRight = true
			do { try walk.follow(root: bodies.roots[root]) } catch let stop as LoopValueWalk.Stop { isRight = false; text = (stop.isWrong ? "WRONG " : "STOP ") + stop.reason } catch { isRight = false }
			if isRight, let reader = walk.readByOrder {
				isRight = false; text = "ORDER \(reader)"
			}
			if let folder = ProcessInfo.processInfo.environment["TRIALDIR"] {
				let line = "\(seams.currentModule.moduleName ?? "app") root \(root) states \(walk.states) steps \(walk.steps) records \(start.duration(to: read)) walk \(read.duration(to: clock.now)) \(text)\n"
				let log = "\(folder)/log"
				try? ((FileManager.default.contents(atPath: log) ?? Data()) + Data(line.utf8)).write(to: URL(fileURLWithPath: log))
			}
			return isRight
		}
	}
}
