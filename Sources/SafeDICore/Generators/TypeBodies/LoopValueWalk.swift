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

import Foundation

/// Whether every type of an app gets the values that the nearest types above it make, in each round of each loop.
///
/// Follows every value from the app's root through the bodies of its modules (`BodySteps`), as the code would run, and beside it what
/// the types on the way declare. A round that meets a state met before ends there, so the walk ends though the app's loops don't.
///
/// It only ever says yes. What it can't follow, code that Swift rejects, a value that isn't the nearest one, and one that is the nearest in the declared order of the
/// properties alone all end it with `Unproven`, and the error that asked stays (`DependencyTreeGenerator.rootsWhoseValuesAreRight(among:in:of:foreignSeamRoots:)`).
struct LoopValueWalk {
	/// Why the walk says nothing: a value is wrong, or the walk can't tell.
	struct Unproven: Error { let line: Int; init(line: Int = #line) {
		self.line = line
	} }

	/// How many steps the walks of one run take at most, about a twentieth of a second. A loop of `n` libraries that hand one another a place
	/// takes about `n` times as many as one library, and the largest of the apps this was measured on takes a tenth of the limit.
	static let stepLimit = 200_000

	/// How many reads the walk follows inside one another at most: a thread that generates code has a stack of half a megabyte on Apple
	/// platforms, and each read takes about 6 KB of it in a debug build. The deepest of the apps this was measured on takes 11.
	static let depthLimit = 50

	/// A value as the walk sees it: which one it is, never what it is.
	indirect private enum Value {
		case none
		/// A value of its own, with the family of properties that can name it (`familyByKey`).
		case cell(Int, family: Int)
		case level(Level)

		var isNone: Bool {
			if case .none = self {
				true
			} else {
				false
			}
		}

		func isSame(as other: Value) -> Bool {
			switch (self, other) {
			case (.none, .none): true
			case let (.cell(one, _), .cell(other, _)): one == other
			case (.none, _), (.cell, _), (.level, _): false
			}
		}
	}

	private enum Level {
		/// What a function of the code returned: the body of the context, whose items the level's members are.
		case formed(Context)
		/// A level of the key that holds this one and nothing else.
		case around(key: String, Value)
		/// One of the levels that the code makes from another (`BodySteps.LevelUse.made`).
		case made(BodyIndex, use: Int, part: Int, from: Value)
		/// A function of a library's forwarded values, which returns what the use finds.
		case function(Context, use: Int, from: Value)
	}

	private struct BodyIndex: Hashable {
		let record: Int
		let body: Int
	}

	/// A body that is running: the values its rows and labels have, and what it bound so far.
	private final class Context {
		init(_ index: BodyIndex, rows: [Value]) {
			self.index = index
			self.rows = rows
		}

		let index: BodyIndex
		let rows: [Value]
		var forwarded = [Value]()
		var frame: Frame?
		/// The body that made the level that this one is, with its call, where the level has a place builder.
		var owner: (context: Context, call: Int)?
		/// The item or member that is read or opened.
		var item = -1
		var fields = [Value]()
		/// What the closures of a level's owner are handed, by the call that takes the closure.
		var handed = [Int: [Value]]()

		func copy() -> Context {
			let copy = Context(index, rows: rows)
			copy.forwarded = forwarded
			copy.frame = frame
			copy.owner = owner
			copy.item = item
			copy.fields = fields
			copy.handed = handed
			return copy
		}
	}

	/// What a type has bound, which all that it builds shares.
	private final class Frame {
		init(count: Int) {
			items = [Value?](repeating: nil, count: count)
		}

		var items: [Value?]
		/// The items whose value is being worked out.
		var itemsBeingRead = Set<Int>()
		/// What opens an item that fills a place: a member of a level that a caller made.
		var fills = [Int: Context]()
	}

	private enum Found {
		case value(Value)
		/// What a caller fills a place with, still to be opened.
		case fill(Context)

		func asValue() throws -> Value {
			guard case let .value(value) = self else { throw Unproven() }
			return value
		}
	}

	/// The nearest declaration of a property.
	private struct Nearest {
		let value: Value
		/// Whether it is bound before what is opened only in the declared order of the properties.
		let isByOrder: Bool
		/// The wrapper that it is declared with (`BodySteps.Dependency.wrapper`).
		let wrapper: Int
		/// Whether that wrapper can be `nil`, so that nobody gets its instance.
		let isOptionalWrapper: Bool

		init(value: Value, declaredAs dependency: BodySteps.Dependency) {
			self.init(value: value, isByOrder: false, wrapper: dependency.wrapper, isOptionalWrapper: dependency.wrapper != 0 && dependency.isOptional)
		}

		init(value: Value, isByOrder: Bool, wrapper: Int, isOptionalWrapper: Bool) {
			self.value = value
			self.isByOrder = isByOrder
			self.wrapper = wrapper
			self.isOptionalWrapper = isOptionalWrapper
		}

		/// Whether `dependency` gets `nil` from this declaration, whose wrapper isn't the one that it asks for.
		func isOfOtherForm(than dependency: BodySteps.Dependency) -> Bool {
			dependency.wrapper == 0 ? isOptionalWrapper : wrapper != dependency.wrapper
		}
	}

	/// The app's own bodies first, then those of each library module.
	private let records: [BodySteps]
	/// The types that the app can build, so that a property of one never stays `nil`.
	private let typesBuilt: Set<String>
	private let rootByType: [String: BodyIndex]
	private let levelsHeldByCase: [String: [[String]]]
	/// The properties that a rename joins are one family: a value of one of them can stand where another is asked for.
	private let familyByKey: [Int]
	/// The number of each dependency's key and of the key above it, by record and body.
	private let keysByBody: [[[Keys]]]

	struct Keys {
		let key: Int
		let keyAbove: Int?
	}

	/// Whether Swift would reject the app's code for a value that it leaves out, on a way that no value takes too.
	private let leavesOutRequiredValue: Bool
	/// Whether the code of a library would hand on other values if its properties had another order (`BodySteps.entersLoopAtTwoTypes`).
	private let dependsOnPropertyOrder: Bool
	/// The keys that some type receives. No other property is anyone's nearest value.
	private let keysReceived: Set<Int>

	private(set) var stepCount = 0
	/// TRIAL
	var trial = false
	let verbose = ProcessInfo.processInfo.environment["SAFEDI_TRIAL_V"] != nil
	var wrong = [String: Int]()
	var unknown = [String: Int]()
	private var readsLevelOfLaterSibling = false

	var trialFlags: String {
		(leavesOutRequiredValue ? "L" : "") + (dependsOnPropertyOrder ? "D" : "") + (readsLevelOfLaterSibling ? "O" : "")
	}

	/// TRIAL: whether a value can go wrong at all. "K" where a type reads a property that a library module other than its own declares, "P" where
	/// the app leaves a place empty though it builds the type.
	static func anythingToFollow(in records: [BodySteps], typesBuilt: Set<String>) -> String {
		var modulesByKeyDeclared = [String: Set<Int>]()
		for (index, record) in records.enumerated().dropFirst() {
			for body in record.bodies {
				for dependency in body.dependencies where dependency.keyAbove == nil {
					modulesByKeyDeclared[dependency.key, default: []].insert(index)
				}
			}
		}
		let isKeyRead = records.enumerated().contains { index, record in
			record.bodies.contains { body in
				body.kind == .type && body.dependencies.contains { dependency in
					dependency.keyAbove.flatMap { modulesByKeyDeclared[$0] }.map { $0 != [index] } ?? false
				}
			}
		}
		let isPlaceEmpty = records.contains { record in
			record.bodies.contains { body in
				body.items.contains { item in
					if case .unavailable = item.kind, let dependency = body.dependency(at: item.dependency) {
						typesBuilt.contains(dependency.type)
					} else {
						false
					}
				} || body.calls.contains { $0.answers.contains {
					if case .nothing = $0 {
						true
					} else {
						false
					}
				} }
			}
		}
		return (isKeyRead ? "K" : "") + (isPlaceEmpty ? "P" : "")
	}

	/// Whether a type reads a value that two types make, or that a type makes which leads back to itself.
	static func isAnyValueMadeOnTwoWays(in records: [BodySteps], fulfillingTypes: [String: String], typesBuilt: Set<String>) -> Bool {
		var typesByKeyMade = [String: Set<String>]()
		var typesBuiltByType = fulfillingTypes.mapValues { [$0] }
		var typesSeen = Set<String>()
		var keysRead = Set<String>()
		var keysReadOptionally = Set<String>()
		for (index, record) in records.enumerated() {
			for body in record.bodies where body.kind == .type && typesSeen.insert(body.type).inserted {
				for dependency in body.dependencies {
					// A place that a library leaves empty where the app has no such type.
					if index > 0, dependency.isOptional, dependency.source == .instantiated, typesBuilt.contains(dependency.type) {
						return true
					}
					if let keyAbove = dependency.keyAbove {
						keysRead.insert(keyAbove)
						if dependency.isOptional {
							keysReadOptionally.insert(keyAbove)
						}
					}
					if dependency.source != .received {
						typesByKeyMade[dependency.key, default: []].insert(body.type)
					}
					if dependency.source == .instantiated {
						typesBuiltByType[body.type, default: []].append(dependency.type)
					}
				}
			}
		}
		for (key, types) in typesByKeyMade where keysRead.contains(key) {
			if types.count > 1 || keysReadOptionally.contains(key) {
				return true
			}
		}
		// A type is on a loop where taking away, again and again, the types that nothing builds or that build nothing leaves it.
		var waitsFor = [String: Int]()
		var builders = [String: [String]]()
		for (type, built) in typesBuiltByType {
			let others = Set(built)
			waitsFor[type, default: 0] += others.count
			for other in others {
				waitsFor[other, default: 0] += 0
				builders[other, default: []].append(type)
			}
		}
		var free = waitsFor.filter { $0.value == 0 }.map(\.key)
		while let type = free.popLast() {
			waitsFor[type] = nil
			for builder in builders[type] ?? [] {
				waitsFor[builder, default: 0] -= 1
				if waitsFor[builder] == 0 {
					free.append(builder)
				}
			}
		}
		return !waitsFor.isEmpty
	}

	mutating func trialFollow(root: Int) {
		trial = true
		func note(_: any Error, _ line: String) -> String {
			"\(line)"
		}
		let index = BodyIndex(record: 0, body: root)
		do {
			try open(Context(index, rows: [Value](repeating: .none, count: body(at: index).rowCount)), forwarded: nil, declaredAbove: [:])
		} catch { unknown["root@\((error as? Unproven)?.line ?? 0)", default: 0] += 1 }
		while let (context, declaredAbove) = queue.popLast() {
			readDepth = 0
			if stepCount > Self.stepLimit {
				unknown["steps", default: 0] += 1; queue = []; return
			}
			do {
				guard case let .built(called, call) = body(of: context).items[context.item].kind else { throw Unproven() }
				let index = BodyIndex(record: context.index.record, body: called)
				let rows = try answers(ofCall: call, in: context)
				if try isNew(index, rows: rows, declaredAbove: declaredAbove) {
					try open(Context(index, rows: rows), forwarded: nil, declaredAbove: declaredAbove)
				}
			} catch { unknown["\(body(of: context).type)@\((error as? Unproven)?.line ?? 0)", default: 0] += 1 }
		}
	}

	private var lastIdentifier = 0
	private var readDepth = 0
	private var queue = [(context: Context, declaredAbove: [Int: Nearest])]()
	private var statesSeen = Set<[Int]>()
	private var numberByStructure = [[Int]: Int]()
	private var numberByName = [String: Int]()
	private var cellByBuilder = [[Int]: Int]()
	private var itemsBoundFirstByBody = [BodyIndex: [Set<Int>]]()

	init(records: [BodySteps], typesBuilt: Set<String>) {
		self.records = records
		leavesOutRequiredValue = records.first?.bodies.contains { $0.calls.contains(where: \.leavesOutRequiredValue) } == true
		dependsOnPropertyOrder = records.dropFirst().contains(where: \.entersLoopAtTwoTypes)
		self.typesBuilt = typesBuilt
		var rootByType = [String: BodyIndex]()
		var levelsHeldByCase = [String: [[String]]]()
		for (index, record) in records.enumerated() {
			levelsHeldByCase.merge(record.levelsHeldByCase) { first, _ in first }
			// The app's own roots are never called.
			for (type, body) in record.roots {
				rootByType[type] = BodyIndex(record: index, body: body)
			}
		}
		self.rootByType = rootByType
		self.levelsHeldByCase = levelsHeldByCase
		var numberByKey = [String: Int]()
		var firstKeyByKey = [Int]()
		var keysReceived = Set<Int>()
		func number(of key: String) -> Int {
			if let number = numberByKey[key] {
				return number
			} else {
				let number = firstKeyByKey.count
				numberByKey[key] = number
				firstKeyByKey.append(number)
				return number
			}
		}
		func firstKey(of key: Int) -> Int {
			var key = key
			while firstKeyByKey[key] != key {
				key = firstKeyByKey[key]
			}
			return key
		}
		keysByBody = records.map { record in
			record.bodies.map { body in
				body.dependencies.map { dependency in
					let key = number(of: dependency.key)
					switch dependency.source {
					case .received:
						keysReceived.insert(key)
						return Keys(key: key, keyAbove: key)
					case let .renamed(from):
						let keyAbove = number(of: from)
						keysReceived.insert(keyAbove)
						let (one, other) = (firstKey(of: key), firstKey(of: keyAbove))
						firstKeyByKey[max(one, other)] = min(one, other)
						return Keys(key: key, keyAbove: keyAbove)
					case .instantiated, .forwarded:
						return Keys(key: key, keyAbove: nil)
					}
				}
			}
		}
		self.keysReceived = keysReceived
		familyByKey = firstKeyByKey.indices.map(firstKey)
	}

	private func body(at index: BodyIndex) -> BodySteps.Body {
		records[index.record].bodies[index.body]
	}

	private func body(of context: Context) -> BodySteps.Body {
		body(at: context.index)
	}

	private mutating func countSteps(_ count: Int = 1) throws {
		stepCount += count
		guard stepCount <= Self.stepLimit else { throw Unproven() }
	}

	/// Counts a read inside the one that is followed. Its caller leaves it with `readDepth -= 1`.
	private mutating func enterRead() throws {
		readDepth += 1
		try countSteps()
		guard readDepth <= Self.depthLimit else { throw Unproven() }
	}

	private func key(ofDependency dependency: Int, in index: BodyIndex) -> Int? {
		let keys = keysByBody[index.record][index.body]
		return keys.indices.contains(dependency) ? keys[dependency].key : nil
	}

	private mutating func newCell(ofProperty key: Int?) -> Value {
		lastIdentifier += 1
		return .cell(lastIdentifier, family: key.map { familyByKey[$0] } ?? -1)
	}

	// MARK: Following the app

	/// Follows every value of the app from the root whose body has the index `root`.
	/// - Throws: `Unproven` unless each is the nearest one.
	mutating func follow(root: Int) throws {
		guard !leavesOutRequiredValue, !dependsOnPropertyOrder else { throw Unproven() }
		let index = BodyIndex(record: 0, body: root)
		try open(Context(index, rows: [Value](repeating: .none, count: body(at: index).rowCount)), forwarded: nil, declaredAbove: [:])
		while let (context, declaredAbove) = queue.popLast() {
			guard case let .built(called, call) = body(of: context).items[context.item].kind else { throw Unproven() }
			let index = BodyIndex(record: context.index.record, body: called)
			let rows = try answers(ofCall: call, in: context)
			if try isNew(index, rows: rows, declaredAbove: declaredAbove) {
				try open(Context(index, rows: rows), forwarded: nil, declaredAbove: declaredAbove)
			}
		}
	}

	/// Runs a body: checks each value that the type has against the nearest one declared, and leaves what it builds in `queue`.
	private mutating func open(_ context: Context, forwarded: [Value]?, declaredAbove: [Int: Nearest]) throws {
		try countSteps()
		let body = body(of: context)
		context.forwarded = forwarded ?? body.forwardedLabels.indices.map { position in
			// What a caller forwards is new at each call.
			newCell(ofProperty: body.forwardedDependencies.indices.contains(position) ? key(ofDependency: body.forwardedDependencies[position], in: context.index) : nil)
		}
		let frame = Frame(count: body.items.count)
		context.frame = frame
		// The level of a sibling is only read where the sibling happens to be bound first.
		for case let (reader, sibling)? in body.uses.map(\.levelOfSibling) where try !itemsBoundFirst(in: context.index)[reader].contains(sibling) {
			if trial {
				readsLevelOfLaterSibling = true; continue
			}
			throw Unproven()
		}
		if body.kind == .libraryCall {
			try openLibraryType(calledIn: context, declaredAbove: declaredAbove)
		} else {
			let values = try valuesOfDependencies(in: context)
			let declared = try declarationsBeneath(context, values: values, declaredAbove: declaredAbove)
			for (item, dependency) in body.items.map(\.dependency).enumerated() where body.dependency(at: dependency)?.source == .instantiated && !values[dependency].isNone {
				// A type without properties has no value to compare, and nothing beneath it.
				if case let .built(called, _) = body.items[item].kind, case let made = self.body(at: BodyIndex(record: context.index.record, body: called)), made.kind == .type, made.dependencies.isEmpty {
					continue
				}
				try queue.append((opened(item, in: context), declarations(whereItemIsOpened: item, in: context.index, declared: declared, declaredAbove: declaredAbove)))
			}
		}
	}

	/// The value of each dependency of the type that `context` is of.
	private mutating func valuesOfDependencies(in context: Context) throws -> [Value] {
		let body = body(of: context)
		var itemByDependency = [Int: Int]()
		for (index, item) in body.items.enumerated() {
			itemByDependency[item.dependency] = index
		}
		var readByDependency = [Int: Int]()
		for read in body.arguments.compactMap(\.read) {
			readByDependency[body.reads[read].dependency] = read
		}
		// A library type is forwarded what it receives too, by its label.
		var positionByLabel = Dictionary(body.forwardedLabels.enumerated().map { ($1, $0) }) { first, _ in first }
		for (position, dependency) in body.forwardedDependencies.enumerated() {
			if let label = body.dependency(at: dependency)?.label {
				positionByLabel[label] = position
			}
		}
		var values = [Value]()
		for (index, dependency) in body.dependencies.enumerated() {
			try countSteps()
			if let item = itemByDependency[index] {
				try values.append(value(ofItem: item, in: context))
			} else if let read = readByDependency[index] {
				try values.append(value(body.reads[read].answer, in: context))
			} else {
				guard let position = positionByLabel[dependency.label] else { throw Unproven() }
				values.append(context.forwarded[position])
			}
		}
		return values
	}

	/// What the types that a type builds find declared above them, before what the order of its properties hides.
	/// - Throws: `Unproven` where the type receives another value than the nearest one, or lacks one that the app can build.
	private mutating func declarationsBeneath(_ context: Context, values: [Value], declaredAbove: [Int: Nearest]) throws -> [Int: Nearest] {
		let dependencies = body(of: context).dependencies
		let keys = keysByBody[context.index.record][context.index.body]
		var declared = declaredAbove
		for ((value, dependency), keys) in zip(zip(values, dependencies), keys) where keys.keyAbove == nil && keysReceived.contains(keys.key) {
			declared[keys.key] = Nearest(value: value, declaredAs: dependency)
		}
		for ((value, dependency), number) in zip(zip(values, dependencies), keys) {
			switch dependency.source {
			case .received, .renamed:
				guard let keyAbove = number.keyAbove else { continue }
				// A rename of a property that the type itself declares reads that one.
				let isOfOwnProperty = keyAbove != number.key && keys.contains { $0.keyAbove == nil && $0.key == keyAbove }
				let nearest = (isOfOwnProperty ? declared : declaredAbove)[keyAbove]
				let isOfOtherWrapper = value.isNone && nearest?.isOfOtherForm(than: dependency) == true
				if trial, !isOfOtherWrapper, !value.isSame(as: nearest?.value ?? .none) {
					let kind = if case .level = value {
						"LEVEL"
					} else if nearest?.isByOrder == true {
						"ORDER"
					} else if value.isNone {
						"NIL"
					} else if nearest?.value.isNone != false {
						"EXTRA"
					} else {
						"OTHER"
					}
					wrong["\(kind)\(dependency.isBuilder ? "-builder" : "") \(body(of: context).type).\(dependency.label)", default: 0] += 1
				} else if !trial, !isOfOtherWrapper {
					guard nearest?.isByOrder != true, value.isSame(as: nearest?.value ?? .none) else { throw Unproven() }
				}
				if keyAbove != number.key {
					declared[number.key] = Nearest(value: value, declaredAs: dependency)
				}
			case .instantiated:
				guard !value.isNone || !typesBuilt.contains(dependency.type) else {
					if trial {
						wrong["PLACE \(body(of: context).type).\(dependency.label)", default: 0] += 1; continue
					}
					throw Unproven()
				}
			case .forwarded:
				break
			}
		}
		return declared
	}

	/// What the type that the item `item` builds finds declared above it. A sibling that another order of the properties binds later counts
	/// only by order, unless the value further out is the same one: then it makes no difference which of the two is handed on.
	private mutating func declarations(whereItemIsOpened item: Int, in index: BodyIndex, declared: [Int: Nearest], declaredAbove: [Int: Nearest]) throws -> [Int: Nearest] {
		let body = body(at: index)
		let boundFirst = try itemsBoundFirst(in: index)[item]
		var beneath = declared
		for (sibling, dependency) in body.items.map(\.dependency).enumerated() where sibling != item && !boundFirst.contains(sibling) {
			if let key = key(ofDependency: dependency, in: index), let nearest = beneath[key], !nearest.value.isSame(as: declaredAbove[key]?.value ?? .none) {
				// Of two that need each other, SafeDI builds one first and gives it nothing of the other, as in a single module.
				beneath[key] = body.items[item].leftNil.contains(sibling) ? Nearest(value: .none, isByOrder: false, wrapper: nearest.wrapper, isOptionalWrapper: nearest.isOptionalWrapper) : Nearest(value: nearest.value, isByOrder: true, wrapper: nearest.wrapper, isOptionalWrapper: nearest.isOptionalWrapper)
			}
		}
		let dependency = body.dependencies[body.items[item].dependency]
		if !dependency.isBuilder {
			// A value isn't bound yet where it is built, and neither is what renames it.
			let keys = keysByBody[index.record][index.body]
			let own = keys[body.items[item].dependency].key
			for renamed in keys where renamed.keyAbove == own && renamed.key != own {
				beneath[renamed.key] = declaredAbove[renamed.key]
			}
			// Whatever is above, no type within a value's own tree gets a value of the same key: a single module gives it none.
			beneath[own] = nil
		}
		return beneath
	}

	/// For each item of a body, those bound before it in every order of the type's properties: what it waits for, and what starts earlier.
	private mutating func itemsBoundFirst(in index: BodyIndex) throws -> [Set<Int>] {
		if let itemsBoundFirst = itemsBoundFirstByBody[index] {
			return itemsBoundFirst
		}
		let items = body(at: index).items
		var starts = [Int]()
		var waitsFor = [Set<Int>]()
		for item in items.indices {
			var reached: Set = [item]
			var toVisit = [item]
			while let next = toVisit.popLast() {
				try countSteps()
				toVisit += items[next].waitsFor.filter { reached.insert($0).inserted }
			}
			starts.append(reached.map { items[$0].start }.max() ?? 0)
			waitsFor.append(reached)
		}
		try countSteps(items.count)
		let itemsBoundFirst = items.indices.map { item in
			waitsFor[item].subtracting([item]).union(items.indices.filter { starts[$0] < starts[item] })
		}
		itemsBoundFirstByBody[index] = itemsBoundFirst
		return itemsBoundFirst
	}

	/// Goes on in the module that declares the library type which the call that `context` is of builds.
	private mutating func openLibraryType(calledIn context: Context, declaredAbove: [Int: Nearest]) throws {
		let body = body(of: context)
		guard let root = rootByType[body.type] else { throw Unproven() }
		let called = self.body(at: root)
		var valueByLabel = [String: Value]()
		for argument in body.arguments {
			// The label of an argument that the library's generated initializer takes for a value of its own has a prefix.
			let prefix = ReservedName.builderFunctionNamePrefix
			let isPrefixed = !called.forwardedLabels.contains(argument.label) && argument.label.hasPrefix(prefix)
			let label = isPrefixed ? String(argument.label.dropFirst(prefix.count)) : argument.label
			let value: Value
			if let read = argument.read {
				value = try self.value(body.reads[read].answer, in: context)
			} else {
				guard let position = body.forwardedLabels.firstIndex(of: argument.label) ?? body.forwardedLabels.firstIndex(of: label) else { throw Unproven() }
				value = context.forwarded[position]
			}
			guard called.forwardedLabels.contains(label), valueByLabel.updateValue(value, forKey: label) == nil else { throw Unproven() }
		}
		var forwarded = called.forwardedLabels.map { valueByLabel[$0] ?? .none }
		for builder in body.builders {
			guard let position = called.positionByBuilder[builder.key] else { throw Unproven() }
			let opened = opened(builder.item, in: context)
			forwarded[position] = try member(at: builder.item, of: opened).asValue()
		}
		try open(Context(root, rows: [Value](repeating: .none, count: called.rowCount)), forwarded: forwarded, declaredAbove: declaredAbove)
	}

	// MARK: Reading values

	private mutating func answers(ofCall call: Int, in context: Context) throws -> [Value] {
		try body(of: context).calls[call].answers.map { try value($0, in: context) }
	}

	private mutating func value(_ answer: BodySteps.Answer, in context: Context) throws -> Value {
		try countSteps()
		switch answer {
		case let .item(item): return try value(ofItem: item, in: context)
		case let .forwarded(position): return context.forwarded[position]
		case let .field(field):
			guard context.fields.indices.contains(field) else { throw Unproven() }
			return context.fields[field]
		case let .row(row): return context.rows[row]
		case let .handed(call, row):
			guard let handed = context.handed[call] else { throw Unproven() }
			return handed[row]
		case let .level(use): return try found(byUse: use, in: context).asValue()
		case .nothing: return .none
		}
	}

	private mutating func value(ofItem index: Int, in context: Context) throws -> Value {
		guard let frame = context.frame else { throw Unproven() }
		if let value = frame.items[index] {
			return value
		}
		defer { readDepth -= 1 }
		try enterRead()
		let body = body(of: context)
		guard frame.itemsBeingRead.insert(index).inserted else {
			// What a builder opens can be handed the builder itself, as two screens that lead to each other are. So its value is one of its own.
			guard case .built = body.items[index].kind, body.dependency(at: body.items[index].dependency)?.isBuilder == true else { throw Unproven() }
			let value = newCell(ofProperty: key(ofDependency: body.items[index].dependency, in: context.index))
			frame.items[index] = value
			return value
		}
		let value: Value = switch body.items[index].kind {
		case .built: try cell(ofItem: index, in: context)
		case let .alias(read): try self.value(body.reads[read].answer, in: context)
		case let .place(use): try cell(ofItem: index, filledBy: found(byUse: use, in: context), in: context)
		// A mock's own item has no value here, so whatever receives it is unproven.
		case .unavailable, .ofMock: .none
		}
		guard let valueOfItsOwn = frame.items[index] else {
			frame.items[index] = value
			return value
		}
		return valueOfItsOwn
	}

	private mutating func cell(ofItem item: Int, filledBy found: Found, in context: Context) throws -> Value {
		switch found {
		case let .value(value):
			guard value.isNone else { throw Unproven() }
			return .none
		case let .fill(fill):
			context.frame?.fills[item] = fill
			return try cell(ofItem: item, in: context)
		}
	}

	/// The value that an item makes. Two builders of one body that are handed the same values build the same, so they count as one.
	private mutating func cell(ofItem item: Int, in context: Context) throws -> Value {
		let body = body(of: context)
		guard let dependency = body.dependency(at: body.items[item].dependency), dependency.isBuilder else {
			return newCell(ofProperty: key(ofDependency: body.items[item].dependency, in: context.index))
		}
		let ownKey = key(ofDependency: body.items[item].dependency, in: context.index)
		let family = ownKey.map { familyByKey[$0] } ?? -1
		let opened = opened(item, in: context)
		guard case let .built(builtBody, call) = self.body(of: opened).items[opened.item].kind else { throw Unproven() }
		let built = BodyIndex(record: opened.index.record, body: builtBody)
		var values = try answers(ofCall: call, in: opened)
		var handed = [family, built.record, built.body]
		if let valueByDependency = valuesOfTypeThatMakesNothing(built, rows: values) {
			// Each module has a body of its own for such a type, and what it is handed is all that tells two of them apart.
			values = valueByDependency
			handed = [family, -1, number(of: self.body(at: built).type)]
		}
		for value in values {
			switch value {
			case .none: handed.append(-1)
			case let .cell(cell, _): handed.append(cell)
			case .level: return newCell(ofProperty: ownKey)
			}
		}
		if let cell = cellByBuilder[handed] {
			return .cell(cell, family: handed[0])
		}
		let cell = newCell(ofProperty: ownKey)
		cellByBuilder[handed] = lastIdentifier
		return cell
	}

	/// What each dependency of a type gets, where the type makes nothing and reads only what its caller hands it; otherwise `nil`.
	private func valuesOfTypeThatMakesNothing(_ index: BodyIndex, rows: [Value]) -> [Value]? {
		let body = body(at: index)
		guard body.kind == .type, body.items.isEmpty else { return nil }
		var values = [Value](repeating: .none, count: body.dependencies.count)
		for read in body.reads {
			guard case let .row(row) = read.answer, values.indices.contains(read.dependency) else { return nil }
			values[read.dependency] = rows[row]
		}
		return values
	}

	/// What builds the item `item` of the type of `context`: the type itself, or whoever fills the place.
	private func opened(_ item: Int, in context: Context) -> Context {
		if let fill = context.frame?.fills[item] {
			return fill
		}
		let opened = context.copy()
		opened.item = item
		return opened
	}

	// MARK: Reading levels

	/// What a body finds by its use of the index `index` of a level; `known` is what the use reads from, where that is found already.
	private mutating func found(byUse index: Int, in context: Context, of known: Value? = nil, calledWith valuesOfCall: [Value]? = nil) throws -> Found {
		defer { readDepth -= 1 }
		try enterRead()
		let use = body(of: context).uses[index]
		var levelRead = try known ?? value(use.answer, in: context)
		if use.valuesOfFunction > 0 || use.isFunction, valuesOfCall == nil {
			return levelRead.isNone && use.madeAround == nil && use.madeAroundMember == nil ? .value(.none) : .value(.level(.function(context, use: index, from: levelRead)))
		}
		if verbose {
			print("USE", context.index.record, body(of: context).kind, body(of: context).type, use, levelRead)
		}
		if use.callsWithForwarded || body(of: context).kind == .libraryCall, case let .level(.function(owner, calledUse, from)) = levelRead {
			let body = body(of: context)
			levelRead = try self.found(byUse: calledUse, in: owner, of: from, calledWith: Array(context.forwarded.prefix(body.forwardedDependencies.count))).asValue()
		}
		var level = try follow(use.way, from: levelRead)
		func made(_ level: Value) -> Value {
			use.made == nil || level.isNone ? level : .level(.made(context.index, use: index, part: 0, from: level))
		}
		if let keys = use.madeAround {
			level = made(level)
			level = Self.level(ofKeys: level.isNone ? keys : keys.dropLast(use.levelsHeldInMade), around: level)
		}
		var found = Found.value(level)
		if let position = use.member {
			found = try member(position, of: level, handing: fieldsHanded(byUse: use, in: context) + (valuesOfCall ?? []))
		}
		if use.made != nil, use.madeAround == nil {
			found = try .value(made(found.asValue()))
		}
		if let position = use.memberOfFillersLevel {
			found = try member(position, of: found.asValue(), handing: valuesOfCall ?? [])
		}
		if let keys = use.madeAroundMember {
			let value = try found.asValue()
			found = .value(Self.level(ofKeys: value.isNone ? keys : keys.dropLast(use.levelsHeldByMember), around: value))
		}
		return found
	}

	private mutating func fieldsHanded(byUse use: BodySteps.LevelUse, in context: Context) throws -> [Value] {
		let body = body(of: context)
		switch body.kind {
		case .type, .libraryCall: return try use.fields.map { try value(body.reads[$0].answer, in: context) }
		// A member of a level hands on what it is handed itself.
		case .level, .placeBuilder: return context.fields
		}
	}

	private static func level(ofKeys keys: some BidirectionalCollection<String>, around value: Value) -> Value {
		keys.reversed().reduce(value) { .level(.around(key: $1, $0)) }
	}

	private mutating func follow(_ way: [Int], from level: Value) throws -> Value {
		try way.reduce(level) { try member($1, of: $0, handing: []).asValue() }
	}

	/// What the member at `position` of `value`, a level, returns where it is handed `fields`.
	private mutating func member(_ position: Int, of value: Value, handing fields: [Value]) throws -> Found {
		try countSteps()
		guard !value.isNone else { return .value(.none) }
		guard case let .level(level) = value else { throw Unproven() }
		switch level {
		case let .formed(context):
			let opened = context.copy()
			opened.item = position
			opened.fields = fields
			return try member(at: position, of: opened)
		case let .around(key, value):
			guard let levelsHeld = levelsHeldByCase[key], levelsHeld.indices.contains(position) else { throw Unproven() }
			return .value(Self.level(ofKeys: levelsHeld[position], around: value))
		case let .made(index, use, part, from):
			guard let members = body(at: index).uses[use].made?[part] else { throw Unproven() }
			switch members[position] {
			case let .read(way): return try .value(follow(way, from: from))
			case let .made(part, outer): return .value(Self.level(ofKeys: outer, around: .level(.made(index, use: use, part: part, from: from))))
			}
		case .function: throw Unproven()
		}
	}

	private mutating func member(at position: Int, of context: Context) throws -> Found {
		let body = body(of: context)
		// A level of places that nothing fills has no members.
		guard body.items.indices.contains(position) else { return .value(.none) }
		switch body.items[position].kind {
		case let .built(built, call):
			switch self.body(at: BodyIndex(record: context.index.record, body: built)).kind {
			case .level, .placeBuilder: return try .value(level(returnedByCall: call, in: context))
			case .type, .libraryCall: return .fill(context)
			}
		case let .place(use): return try found(byUse: use, in: context)
		case .alias, .unavailable, .ofMock: return .value(.none)
		}
	}

	private mutating func level(returnedByCall index: Int, in context: Context) throws -> Value {
		defer { readDepth -= 1 }
		try enterRead()
		let call = body(of: context).calls[index]
		let called = BodyIndex(record: context.index.record, body: call.body)
		let rows = try answers(ofCall: index, in: context)
		guard body(at: called).kind == .level else {
			// The level's place builder: what made the level goes on with its next call, which reads what this one is handed.
			guard let owner = context.owner, let next = callAfter(owner.call, in: owner.context) else { throw Unproven() }
			let inside = owner.context.copy()
			inside.handed[owner.call] = rows
			return try level(returnedByCall: next, in: inside)
		}
		let level = Context(called, rows: rows)
		if body(at: called).placeBuilder >= 0 {
			level.owner = (context, index)
		}
		return .level(.formed(level))
	}

	/// The call inside the closure that the call `index` of the body of `context` takes: the next one of the same item.
	private func callAfter(_ index: Int, in context: Context) -> Int? {
		let calls = body(of: context).calls
		return calls.indices.contains(index + 1) && calls[index + 1].item == calls[index].item ? index + 1 : nil
	}

	// MARK: States met before

	private mutating func number(of name: String) -> Int {
		let number = numberByName[name] ?? numberByName.count
		numberByName[name] = number
		return number
	}

	/// What an owner of a level hands on when the level's place builder is called: what that call itself is handed isn't known before.
	indirect private enum Later {
		/// The row of this index of the closure that is this deep.
		case argument(depth: Int, row: Int)
		case known(Value)
		case read(BodyIndex, use: Int, of: Later, fields: [Value])
	}

	private mutating func later(_ answer: BodySteps.Answer, in owner: Context, handing handed: [Int: [Later]]) throws -> Later {
		defer { readDepth -= 1 }
		try enterRead()
		if case let .handed(call, row) = answer, let rows = handed[call] {
			return rows[row]
		}
		guard case let .level(index) = answer else { return try .known(value(answer, in: owner)) }
		let use = body(of: owner).uses[index]
		let read = try later(use.answer, in: owner, handing: handed)
		guard case let .known(value) = read else {
			return try .read(owner.index, use: index, of: read, fields: fieldsHanded(byUse: use, in: owner))
		}
		return try .known(found(byUse: index, in: owner, of: value).asValue())
	}

	/// Whether opening a body with `rows` where `declaredAbove` is declared can show anything that no state before it showed.
	///
	/// Whether a value is the nearest one of its family depends on what the levels hold (the structure) and on which values of that family
	/// are the same, never on the values of another family. So a state is new only where the structure is, or where the values of a family
	/// stand in it as they never did. Rounds that mix older values of many families then add up and don't multiply.
	private mutating func isNew(_ index: BodyIndex, rows: [Value], declaredAbove: [Int: Nearest]) throws -> Bool {
		var state = State(structure: [index.record, index.body])
		for row in rows {
			try add(row, to: &state)
		}
		try countSteps(state.structure.count)
		let shape = numberByStructure[state.structure] ?? numberByStructure.count
		numberByStructure[state.structure] = shape
		for (key, nearest) in declaredAbove.sorted(by: { $0.key < $1.key }) {
			guard case let .cell(cell, family) = nearest.value else { continue }
			state.cellsByFamily[family, default: []] += [-1 - 32 * key - (nearest.isOptionalWrapper ? 16 : 0) - 2 * nearest.wrapper - (nearest.isByOrder ? 1 : 0), cell]
		}
		var isNew = statesSeen.insert([shape]).inserted
		// Counted before the loop, whose order changes between runs.
		try countSteps(state.cellsByFamily.values.reduce(0) { $0 + $1.count })
		for (family, cells) in state.cellsByFamily {
			// Which cells are the same is all that counts, so each is numbered by where it stands first.
			var numberByCell = [Int: Int]()
			var standing = [shape, family]
			for cell in cells {
				let number = cell < 0 ? cell : numberByCell[cell, default: numberByCell.count]
				numberByCell[cell] = number
				standing.append(number)
			}
			if statesSeen.insert(standing).inserted {
				isNew = true
			}
		}
		return isNew
	}

	private struct State {
		var structure: [Int]
		var cellsByFamily = [Int: [Int]]()

		mutating func add(cell: Int, family: Int) {
			// A slot reads alike with and without a value: which it is counts for its family alone. So values that may be missing add up too.
			cellsByFamily[family, default: []] += [-1_000_000_000 - structure.count, cell]
			structure.append(-1)
		}
	}

	private mutating func add(_ value: Value, to state: inout State) throws {
		defer { readDepth -= 1 }
		try enterRead()
		switch value {
		case .none: state.structure.append(-1)
		case let .cell(cell, family): state.add(cell: cell, family: family)
		case let .level(.formed(context)):
			state.structure.append(-3)
			try add(context, to: &state)
		case let .level(.around(key, value)):
			state.structure += [-4, number(of: key)]
			try add(value, to: &state)
		case let .level(.made(index, use, part, from)):
			state.structure += [-5, index.record, index.body, use, part]
			try add(from, to: &state)
		case let .level(.function(owner, use, from)):
			state.structure += [-13, owner.index.record, owner.index.body, use]
			try add(from, to: &state)
			for field in try fieldsHanded(byUse: body(of: owner).uses[use], in: owner) {
				try add(field, to: &state)
			}
		}
	}

	private mutating func add(_ context: Context, to state: inout State) throws {
		defer { readDepth -= 1 }
		try enterRead()
		state.structure += [context.index.record, context.index.body, context.item]
		for value in context.rows + context.fields + context.forwarded {
			try add(value, to: &state)
		}
		for (call, values) in context.handed.sorted(by: { $0.key < $1.key }) {
			state.structure += [-6, call]
			for value in values {
				try add(value, to: &state)
			}
		}
		for item in context.frame?.items ?? [] {
			switch item {
			case nil: state.structure.append(-7)
			case Value.none?: state.structure.append(-1)
			case let .cell(cell, family)?: state.add(cell: cell, family: family)
			// An item that is a level is read from the rows and values above.
			case .level?: state.structure.append(-8)
			}
		}
		if let owner = context.owner {
			state.structure.append(-9)
			let placeBuilder = body(at: BodyIndex(record: context.index.record, body: body(of: context).placeBuilder))
			try addWhatIsReadLater(of: owner.context, after: owner.call, handing: [owner.call: (0..<placeBuilder.rowCount).map { .argument(depth: 0, row: $0) }], depth: 0, to: &state)
		}
	}

	private mutating func add(_ later: Later, to state: inout State) throws {
		defer { readDepth -= 1 }
		try enterRead()
		switch later {
		case let .argument(depth, row): state.structure += [-10, depth, row]
		case let .known(value): try add(value, to: &state)
		case let .read(index, use, value, fields):
			state.structure += [-11, index.record, index.body, use]
			try add(value, to: &state)
			for field in fields {
				try add(field, to: &state)
			}
		}
	}

	/// Adds what the closure that the call `index` of `owner` takes reads. Where the closure calls `owner`'s own place builder, the call goes
	/// on to the owner of that: only where it ends and with which values counts, not over how many rounds it went.
	private mutating func addWhatIsReadLater(of owner: Context, after index: Int, handing handed: [Int: [Later]], depth: Int, to state: inout State) throws {
		defer { readDepth -= 1 }
		try enterRead()
		guard let next = callAfter(index, in: owner) else { throw Unproven() }
		let call = body(of: owner).calls[next]
		let answers = try call.answers.map { try later($0, in: owner, handing: handed) }
		let called = BodyIndex(record: owner.index.record, body: call.body)
		if body(at: called).kind == .placeBuilder {
			guard let outer = owner.owner else { throw Unproven() }
			try addWhatIsReadLater(of: outer.context, after: outer.call, handing: [outer.call: answers], depth: depth, to: &state)
		} else {
			state.structure += [-12, called.record, called.body]
			for answer in answers {
				try add(answer, to: &state)
			}
			if body(at: called).placeBuilder >= 0 {
				var handed = handed
				let placeBuilder = body(at: BodyIndex(record: called.record, body: body(at: called).placeBuilder))
				handed[next] = (0..<placeBuilder.rowCount).map { .argument(depth: depth + 1, row: $0) }
				try addWhatIsReadLater(of: owner, after: next, handing: handed, depth: depth + 1, to: &state)
			}
		}
	}
}
