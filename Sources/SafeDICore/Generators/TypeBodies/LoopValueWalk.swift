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

/// Which types of an app get another value than the nearest type above them makes, in any round of any loop.
///
/// Follows every value from the app's roots through the bodies of its modules (`BodySteps`), as the code would run, and beside it what
/// the types on the way declare. A round that meets a state met before ends there, so the walk ends though the app's loops don't.
///
/// Where it can't follow the code, it says so (`Outcome.rootsNotFollowed`) and calls nothing wrong there.
struct LoopValueWalk {
	/// A value that reaches a type otherwise than the types above it say.
	struct WrongValue: Hashable {
		enum Kind: Int {
			/// The type gets the value of a type further out, or of an older round, and not the nearest one.
			case another
			/// The type gets `nil` though a type above it makes the value.
			case missing
			/// The type gets a value that no type above it makes for it.
			case undeclared
			/// The type's own place stays empty though the app has a type that fills it.
			case emptyPlace
		}

		let kind: Kind
		/// The type that gets the value, and the label of its property.
		let type: String
		let label: String
		/// Whether the type is another one than the type of its name that the app can build, which a module above its own declares.
		let isOfOtherTypeOfItsName: Bool
		/// The type of the value, or the one that the property names to fulfill it.
		let valueType: String
		/// The nearest type above that makes the value, where one does.
		let declaringType: String?
	}

	/// What the walk found.
	struct Outcome {
		/// One for each property of a type, sorted by the type and the label.
		let wrongValues: [WrongValue]
		/// The roots, by their positions in the list that was followed, whose values the walk didn't follow to the end. `wrongValues` lists what it found before.
		let rootsNotFollowed: [Int: ReasonNotFollowed]
		/// Whether every type gets the nearest value, in every order of the properties, by code that Swift accepts.
		let provesEveryValueRight: Bool
		/// Whether a place of some type stays empty, which is right only where no type of the app fills it.
		let leavesPlaceEmpty: Bool

		fileprivate init(wrongValues: [WrongValue], rootsNotFollowed: [Int: ReasonNotFollowed], provesEveryValueRight: Bool, leavesPlaceEmpty: Bool) {
			// Of two findings about one property, the kind that `WrongValue.Kind` lists first says more.
			var sorted = [WrongValue]()
			for wrongValue in wrongValues.sorted(by: { ($0.type, $0.label, $0.kind.rawValue) < ($1.type, $1.label, $1.kind.rawValue) }) where sorted.last.map({ ($0.type, $0.label) == (wrongValue.type, wrongValue.label) }) != true {
				sorted.append(wrongValue)
			}
			self.wrongValues = sorted
			self.rootsNotFollowed = rootsNotFollowed
			self.provesEveryValueRight = provesEveryValueRight
			self.leavesPlaceEmpty = leavesPlaceEmpty
		}

		/// What was found from each of several roots, followed one at a time.
		fileprivate init(of outcomes: [Outcome]) {
			self.init(
				wrongValues: outcomes.flatMap(\.wrongValues),
				rootsNotFollowed: Dictionary(outcomes.enumerated().flatMap { position, outcome in outcome.rootsNotFollowed.values.map { (position, $0) } }) { first, _ in first },
				provesEveryValueRight: outcomes.allSatisfy(\.provesEveryValueRight),
				leavesPlaceEmpty: outcomes.contains(where: \.leavesPlaceEmpty),
			)
		}
	}

	/// Why the walk doesn't follow the values of a root to the end.
	enum ReasonNotFollowed {
		/// It takes more steps than `stepLimitPerRoot`, or reads deeper than `depthLimit`.
		case reachesLimit
		/// The generated code does something that the walk doesn't know.
		case meetsUnknownCode
		/// A place for the named type stays empty, and several modules that the app's run doesn't list each declare something for it, so
		/// which of them a single module would use can't be told.
		case leavesPlaceOfSeveralDeclarationsEmpty(type: String)
	}

	/// Where the walk can't follow a value further.
	private struct Untold: Error {
		var reason = ReasonNotFollowed.meetsUnknownCode
	}

	/// How many steps the walk takes at most for each root. A loop of `n` libraries that hand one another a place takes about `n` times as
	/// many as one library, and the apps this was measured on take 4,000 at most.
	static let stepLimitPerRoot = 1_000_000

	/// How many reads the walk follows inside one another at most. The reads are asynchronous, so they stand in memory and not on the stack
	/// of the thread, which holds half a megabyte on Apple platforms. An app with `n` libraries that open one another through their places
	/// takes about `5 * n`.
	static let depthLimit = 2_000

	/// A value as the walk sees it: which one it is, never what it is.
	private enum Value {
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

		func isSame(as nearest: Nearest?) -> Bool {
			switch self {
			case .none: nearest == nil || nearest?.cell == Nearest.none
			case let .cell(cell, _): cell == nearest?.cell
			case .level: false
			}
		}
	}

	indirect private enum Level {
		/// What a function of the code returned: the body of the context, whose items the level's members are.
		case formed(Context)
		/// A level of the key that holds this one and nothing else.
		case around(key: Int, Value)
		/// One of the levels that the code makes from another (`BodySteps.LevelUse.made`).
		case made(BodyIndex, use: Int, part: Int, from: Value)
		/// A function of a library's forwarded values, which returns what the use finds. Where a library fills a place of that library too, a
		/// first call hands the values of the one that fills it (`given`), and returns the function of the other's values.
		case function(Context, use: Int, from: Value, given: [Value]?)
		/// What the callers of a library type that is followed by itself fill its places with, and each member of that.
		case ofCallers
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
			isBeingRead = [Bool](repeating: false, count: count)
		}

		var items: [Value?]
		/// Whether the value of each item is being worked out.
		var isBeingRead: [Bool]
		/// What opens an item that fills a place: a member of a level that a caller made.
		var fills = [Int: Context]()
		/// The items that fill a place with what the callers of the library type that is followed hand it.
		var itemsOfCallers = Set<Int>()
	}

	private enum Found {
		case value(Value)
		/// What a caller fills a place with, still to be opened.
		case fill(Context)

		func asValue() throws -> Value {
			guard case let .value(value) = self else { throw Untold() }
			return value
		}
	}

	/// The nearest declaration of a property.
	private struct Nearest {
		/// Which value it is, `none` or `level`.
		let cell: Int
		let family: Int
		/// Whether one module could bind it before what is opened where this code binds it after, or the other way round.
		let isByOrder: Bool
		/// Whether what is opened may get `nil` as well, as in a single module.
		let canBeMissing: Bool
		/// The wrapper that it is declared with (`BodySteps.Dependency.wrapper`).
		let wrapper: Int
		/// Whether that wrapper can be `nil`, so that nobody gets its instance.
		let isOptionalWrapper: Bool
		/// The body of the type that declares it.
		let declaringBody: BodyIndex

		static let none = -1
		/// A level is nobody's value, so it's never the same as another.
		static let level = -2

		init(value: Value, declaredAs dependency: BodySteps.Dependency, by declaringBody: BodyIndex) {
			self.init(value: value, wrapper: dependency.wrapper, isOptional: dependency.isOptional, by: declaringBody)
		}

		init(value: Value, wrapper: Int, isOptional: Bool, by declaringBody: BodyIndex) {
			self.declaringBody = declaringBody
			switch value {
			case .none: (cell, family) = (Self.none, -1)
			case let .cell(cell, family): (self.cell, self.family) = (cell, family)
			case .level: (cell, family) = (Self.level, -1)
			}
			isByOrder = false
			canBeMissing = false
			self.wrapper = wrapper
			isOptionalWrapper = wrapper != 0 && isOptional
		}

		/// That the module of the library type `libraryType` builds a type of its own for a place, by the number `key` of that type.
		init(ofTypeBuiltByModuleOf libraryType: BodyIndex, key: Int) {
			// No value has this number, which tells the modules apart, so that a place is followed beneath each of them.
			cell = Self.level - 1 - libraryType.record
			family = key
			isByOrder = false
			canBeMissing = false
			wrapper = 0
			isOptionalWrapper = false
			declaringBody = libraryType
		}

		private init(cell: Int, family: Int, isByOrder: Bool, canBeMissing: Bool, like other: Nearest) {
			self.cell = cell
			self.family = family
			self.isByOrder = isByOrder
			self.canBeMissing = canBeMissing
			wrapper = other.wrapper
			isOptionalWrapper = other.isOptionalWrapper
			declaringBody = other.declaringBody
		}

		/// This declaration, where one module could bind it earlier or later.
		var byOrder: Nearest {
			Nearest(cell: cell, family: family, isByOrder: true, canBeMissing: canBeMissing, like: self)
		}

		/// This declaration, where what is opened gets nothing of it.
		var leftNil: Nearest {
			Nearest(cell: Self.none, family: -1, isByOrder: isByOrder, canBeMissing: true, like: self)
		}

		/// This declaration, where what is opened gets it or nothing.
		var orMissing: Nearest {
			Nearest(cell: cell, family: family, isByOrder: isByOrder, canBeMissing: true, like: self)
		}

		/// Whether `dependency` gets `nil` from this declaration, whose wrapper isn't the one that it asks for.
		func isOfOtherForm(than dependency: BodySteps.Dependency) -> Bool {
			dependency.wrapper == 0 ? isOptionalWrapper : wrapper != dependency.wrapper
		}
	}

	/// The nearest declaration of each property that some type receives, in the order of the properties' numbers. A copy takes no more
	/// than its memory, where one of a dictionary keeps count of each value.
	private struct Declared {
		private(set) var entries = [(key: Int, nearest: Nearest)]()

		private func position(of key: Int) -> Int {
			var (low, high) = (0, entries.count)
			while low < high {
				let middle = (low + high) / 2
				if entries[middle].key < key {
					low = middle + 1
				} else {
					high = middle
				}
			}
			return low
		}

		subscript(key: Int) -> Nearest? {
			get {
				let position = position(of: key)
				return position < entries.count && entries[position].key == key ? entries[position].nearest : nil
			}
			set {
				let position = position(of: key)
				let isDeclared = position < entries.count && entries[position].key == key
				if let newValue {
					if isDeclared {
						entries[position].nearest = newValue
					} else {
						entries.insert((key, newValue), at: position)
					}
				} else if isDeclared {
					entries.remove(at: position)
				}
			}
		}
	}

	/// Lists of numbers, each with a number of its own.
	private struct NumberedLists {
		private var elements = [Int]()
		private var ends = [0]
		private var slots = [Int](repeating: -1, count: 64)

		private(set) var count = 0

		mutating func number(of list: [Int]) -> (number: Int, isNew: Bool) {
			if count * 2 >= slots.count {
				grow()
			}
			var slot = Self.hash(of: list[...]) & (slots.count - 1)
			while slots[slot] >= 0 {
				let number = slots[slot]
				if elements[ends[number]..<ends[number + 1]].elementsEqual(list) {
					return (number, false)
				}
				slot = (slot + 1) & (slots.count - 1)
			}
			slots[slot] = count
			elements += list
			ends.append(elements.count)
			count += 1
			return (count - 1, true)
		}

		private mutating func grow() {
			slots = [Int](repeating: -1, count: slots.count * 2)
			for number in 0..<count {
				var slot = Self.hash(of: elements[ends[number]..<ends[number + 1]]) & (slots.count - 1)
				while slots[slot] >= 0 {
					slot = (slot + 1) & (slots.count - 1)
				}
				slots[slot] = number
			}
		}

		private static func hash(of list: ArraySlice<Int>) -> Int {
			var hash: UInt = 0
			for element in list {
				hash = (hash ^ UInt(bitPattern: element)) &* 0x9E3779B97F4A7C15
				hash ^= hash >> 32
			}
			return Int(bitPattern: hash >> 1)
		}
	}

	/// Where a type finds the value of a dependency.
	private enum Source {
		case item(Int)
		case read(Int)
		case forwarded(Int)
	}

	/// What a call of a library type hands its initializer: the values and the levels, each with the position that the type is forwarded it at.
	private struct LibraryCall {
		let root: BodyIndex
		let values: [(position: Int, source: Source)]
		let builders: [(position: Int, item: Int)]
	}

	/// The body that a builder opens, and each value that it hands it.
	private struct BuilderHanded {
		let built: BodyIndex
		let cells: [(cell: Int, family: Int)]
	}

	/// What the order of a type's properties hides from what one of its items builds.
	private struct Hidden {
		/// The siblings that aren't bound first in every order, by their numbers, whether what the item builds gets `nil` for them, and whether
		/// one module could do it the other way round.
		let siblings: [(key: Int, isLeftNil: Bool, isByOrder: Bool)]
		/// The item's own number and those of what renames it, where the item is a value.
		let own: Int?
		let renamed: [Int]
	}

	/// Where a library type that a body calls is declared. Two modules that see nothing of one another can each have a library type of one
	/// name, so only the caller's module says which one a name means.
	enum CalledLibrary {
		/// In the module of this record, which may be the caller's own.
		case record(Int)
		/// In a module whose steps say that its library types lead to no place (`StoredBodySteps.none`): such a type hands on what its caller
		/// hands it.
		case moduleWithoutPlaces
	}

	/// The app's own bodies first, then those of each library module.
	private let records: [BodySteps]
	/// By record, where each library type that its bodies call is declared, by the type's name there.
	private let libraryByCalledType: [[String: CalledLibrary]]
	/// The names of library types that more than one of the libraries declare.
	private let libraryTypesOfSeveralModules: Set<String>
	/// By record, the body of each library type that its module declares, by the type's name.
	private let rootByType: [[String: Int]]
	/// The types that the app can build, so that a property of one never stays `nil`.
	private lazy var typesBuilt = typesBuiltByApp()
	private let typesBuiltByApp: () -> Set<String>
	/// The types that several declarations of modules which the app's run doesn't list fulfill.
	private let typesOfSeveralDeclarations: Set<String>
	/// By record, the names that mean another type there than among the types that the app can build.
	private let namesOfOtherTypes: [Set<String>]
	/// By record, the types for which its module has a declaration that the app tells apart from another module's by the module's name.
	private let typesToldApart: [Set<String>]
	/// The number of each of those types, which stands among the keys, so that a state says beneath which modules' types it is met.
	private let keyByTypeToldApart: [String: Int]
	/// The number of each name of a module, by record: the same name has one number in all, and another one where it means another type.
	private let numberByName: [[Int]]
	private let levelsHeldByCase: [Int: [[Int]]]
	/// The properties that a rename joins are one family: a value of one of them can stand where another is asked for.
	private let familyByKey: [Int]
	/// The number of each dependency's key and of the key above it, by record and body.
	private let keysByBody: [[[Keys]]]

	struct Keys {
		let key: Int
		let keyAbove: Int?
	}

	/// A value that the callers of a library type hand it, by its position among the labels that the type's body is forwarded.
	private struct ValueOfCallers {
		let position: Int
		let key: Int
		let wrapper: Int
		let isOptional: Bool
	}

	/// By the library type's body among the app's own, what its callers hand it that some type receives.
	private let valuesOfCallersByBody: [Int: [ValueOfCallers]]

	/// Whether Swift would reject the app's code for a value that it leaves out, on a way that no value takes too.
	private let leavesOutRequiredValue: Bool
	/// Whether the code of a library would hand on other values if its properties had another order (`BodySteps.entersLoopAtTwoTypes`).
	private let dependsOnPropertyOrder: Bool
	/// The keys that some type receives. No other property is anyone's nearest value.
	private let keysReceived: Set<Int>

	private(set) var stepCount = 0
	private var stepLimit = 0
	private var wrongValues = [PropertyOfType: WrongValue]()
	/// Whether an error stands that only a proof takes away (`Outcome.provesEveryValueRight`). Otherwise nobody asks which values depend on the
	/// order of the properties, and the walk spends no steps on them.
	private let notesOrder: Bool
	/// Whether the code reads a level of a sibling that another order of the properties binds later.
	private var readsLevelOfLaterSibling = false
	/// Whether a type would like a value that a module above it binds before or after it only by the order of the properties, or only since
	/// that module can't see that the type would like it. One module could build the other of the two first.
	private var readsValueOfLaterSibling = false

	/// Which items of a body are bound before one of them.
	private struct ItemOrder {
		/// What the item waits for, by itself or through another item.
		let waitsFor: Set<Int>
		/// What is bound first in every order of the type's properties: what the item waits for, and what starts earlier.
		let boundFirst: Set<Int>
	}

	private struct PropertyOfType: Hashable {
		let type: String
		let label: String
	}

	private var lastIdentifier = 0
	private var readDepth = 0
	private var queue = [(context: Context, declaredAbove: Declared)]()
	private var structures = NumberedLists()
	private var states = NumberedLists()
	/// Each way to a value that a builder is handed: where the builder stands, and which of its values it is.
	private var ways = NumberedLists()
	private var state = State()
	private var numbering = CellNumbering()
	private var builders = NumberedLists()
	private var cellByBuilder = [Int]()
	/// What each builder is handed, by its cell.
	private var handedByBuilder = [Int: BuilderHanded]()
	private var orderByBody = [BodyIndex: [ItemOrder]]()
	private var sourcesByBody = [BodyIndex: [Source?]]()
	private var libraryCallByBody = [BodyIndex: LibraryCall?]()
	/// By the body of a level, the library type that the code hands it to first (`isMade(_:for:)`).
	private var libraryTypeByLevel = [BodyIndex: BodyIndex]()
	/// Whether the code hands a level to two library types of one name, which Swift rejects.
	private var handsLevelOfOtherLibraryType = false
	/// Whether the app's code calls a library type whose name another library type has too.
	private var namesLibraryTypeOfSeveralModules = false
	private var hiddenByBody = [BodyIndex: [Hidden]]()
	private var leavesPlaceEmpty = false
	/// Of the places that stay empty though several declarations fulfill their type, the first type by name.
	private var placeOfSeveralDeclarations: String?

	init(records: [BodySteps], namesOfOtherTypes: [Set<String>], typesToldApart: [Set<String>], libraryByCalledType: [[String: CalledLibrary]], notesOrder: Bool, valuesOfCallers: [Int: [Property]], typesBuilt: @escaping () -> Set<String>, typesOfSeveralDeclarations: Set<String>) {
		self.records = records
		self.namesOfOtherTypes = namesOfOtherTypes
		self.typesToldApart = typesToldApart
		self.libraryByCalledType = libraryByCalledType
		rootByType = records.map { record in
			Dictionary(record.roots.lazy.map { (record.names[$0.key], $0.value) }) { first, _ in first }
		}
		var libraryTypes = Set<String>()
		libraryTypesOfSeveralModules = Set(rootByType.dropFirst().lazy.flatMap(\.keys).filter { !libraryTypes.insert($0).inserted })
		self.notesOrder = notesOrder
		leavesOutRequiredValue = records.first?.bodies.contains { $0.calls.contains(where: \.leavesOutRequiredValue) } == true
		dependsOnPropertyOrder = records.dropFirst().contains(where: \.entersLoopAtTwoTypes)
		typesBuiltByApp = typesBuilt
		self.typesOfSeveralDeclarations = typesOfSeveralDeclarations
		// SafeDI hands a library what the app declares by the name alone, so a library's protocol and the app's type of its name are one here.
		var positionByName = [String: Int]()
		let numberByName = records.map { record in
			record.names.map { name in
				let position = positionByName[name] ?? positionByName.count
				positionByName[name] = position
				return position
			}
		}
		self.numberByName = numberByName
		var levelsHeldByCase = [Int: [[Int]]]()
		for (index, record) in records.enumerated() {
			for (key, cases) in record.levelsHeldByCase where levelsHeldByCase[numberByName[index][key]] == nil {
				levelsHeldByCase[numberByName[index][key]] = cases.map { $0.map { numberByName[index][$0] } }
			}
		}
		self.levelsHeldByCase = levelsHeldByCase
		var numberByKey = [BodySteps.Dependency.Key: Int]()
		var firstKeyByKey = [Int]()
		var keysReceived = Set<Int>()
		func number(of key: BodySteps.Dependency.Key, in record: Int) -> Int {
			let key = BodySteps.Dependency.Key(label: numberByName[record][key.label], type: numberByName[record][key.type], isBuilder: key.isBuilder)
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
		keysByBody = records.enumerated().map { index, record in
			record.bodies.map { body in
				body.dependencies.map { dependency in
					let key = number(of: dependency.key, in: index)
					switch dependency.source {
					case .received:
						keysReceived.insert(key)
						return Keys(key: key, keyAbove: key)
					case let .renamed(from):
						let keyAbove = number(of: from, in: index)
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
		valuesOfCallersByBody = valuesOfCallers.mapValues { values in
			values.enumerated().compactMap { position, value in
				guard let label = positionByName[value.label],
				      let type = positionByName[BodySteps.Dependency.typeBuilt(of: value.typeDescription).asSource],
				      let key = numberByKey[BodySteps.Dependency.Key(label: label, type: type, isBuilder: value.propertyType.isAnyInstantiator)],
				      keysReceived.contains(key) else { return nil }
				return ValueOfCallers(position: position, key: key, wrapper: BodySteps.Dependency.wrapper(of: value), isOptional: BodySteps.Dependency.isOptional(value))
			}
		}
		let namesToldApart = typesToldApart.reduce(into: Set()) { $0.formUnion($1) }.sorted()
		keyByTypeToldApart = Dictionary(zip(namesToldApart, firstKeyByKey.count...)) { first, _ in first }
		firstKeyByKey += firstKeyByKey.count..<(firstKeyByKey.count + namesToldApart.count)
		familyByKey = firstKeyByKey.indices.map(firstKey)
	}

	private func body(at index: BodyIndex) -> BodySteps.Body {
		records[index.record].bodies[index.body]
	}

	private func name(_ name: Int, in index: BodyIndex) -> String {
		records[index.record].names[name]
	}

	private func body(of context: Context) -> BodySteps.Body {
		body(at: context.index)
	}

	private mutating func countSteps(_ count: Int = 1) throws {
		stepCount += count
		guard stepCount <= stepLimit else { throw Untold(reason: .reachesLimit) }
	}

	/// Counts a read inside the one that is followed. Its caller leaves it with `readDepth -= 1`.
	private mutating func enterRead() throws {
		readDepth += 1
		try countSteps()
		guard readDepth <= Self.depthLimit else { throw Untold(reason: .reachesLimit) }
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

	/// Follows every value of the app from the roots whose bodies have the indices `roots`, and counts the steps in `stepCount`.
	///
	/// The roots share the states met, so what several of them lead to is followed once. Where that doesn't reach the end, each is followed
	/// by itself, so that how far a root is followed never depends on another one.
	nonisolated(nonsending) func follow(roots: [Int], stepCount: inout Int) async -> Outcome {
		var walk = self
		let outcome = await walk.followTogether(roots)
		stepCount += walk.stepCount
		guard !outcome.rootsNotFollowed.isEmpty, roots.count > 1 else { return outcome }
		var outcomes = [Outcome]()
		for root in roots {
			var walk = self
			await outcomes.append(walk.followTogether([root]))
			stepCount += walk.stepCount
		}
		return Outcome(of: outcomes)
	}

	nonisolated(nonsending) private mutating func followTogether(_ roots: [Int]) async -> Outcome {
		stepLimit = Self.stepLimitPerRoot * roots.count
		var reasonNotFollowed: ReasonNotFollowed?
		for root in roots {
			let index = BodyIndex(record: 0, body: root)
			do {
				let (forwarded, declaredAbove) = handedByCallers(to: index)
				try await open(Context(index, rows: [Value](repeating: .none, count: body(at: index).rowCount)), forwarded: forwarded, declaredAbove: declaredAbove)
			} catch {
				reasonNotFollowed = reasonNotFollowed ?? (error as? Untold)?.reason ?? .meetsUnknownCode
			}
		}
		while stepCount <= stepLimit, let (context, declaredAbove) = queue.popLast() {
			readDepth = 0
			do {
				guard case let .built(called, call) = body(of: context).items[context.item].kind else { throw Untold() }
				let index = BodyIndex(record: context.index.record, body: called)
				let rows = try await answers(ofCall: call, in: context)
				var declaredAbove = declaredAbove
				// The app's own code can't build another module's internal type.
				for key in index.record == 0 ? Array(keyByTypeToldApart.values) : [] {
					declaredAbove[key] = nil
				}
				if try await isNew(index, rows: rows, declaredAbove: declaredAbove) {
					try await open(Context(index, rows: rows), forwarded: nil, declaredAbove: declaredAbove)
				}
			} catch {
				reasonNotFollowed = reasonNotFollowed ?? (error as? Untold)?.reason ?? .meetsUnknownCode
			}
		}
		if handsLevelOfOtherLibraryType {
			reasonNotFollowed = reasonNotFollowed ?? .meetsUnknownCode
		}
		reasonNotFollowed = reasonNotFollowed ?? placeOfSeveralDeclarations.map { .leavesPlaceOfSeveralDeclarationsEmpty(type: $0) }
		let followsEveryValue = reasonNotFollowed == nil
		// What the code names says nothing of a value, so it takes no proof away.
		if namesLibraryTypeOfSeveralModules {
			reasonNotFollowed = reasonNotFollowed ?? .meetsUnknownCode
		}
		return Outcome(
			wrongValues: Array(wrongValues.values),
			rootsNotFollowed: reasonNotFollowed.map { reason in Dictionary(roots.indices.map { ($0, reason) }) { first, _ in first } } ?? [:],
			provesEveryValueRight: followsEveryValue && wrongValues.isEmpty && !leavesOutRequiredValue && !dependsOnPropertyOrder && !readsLevelOfLaterSibling && !readsValueOfLaterSibling,
			leavesPlaceEmpty: leavesPlaceEmpty,
		)
	}

	/// What the callers of the library type whose body is at `index` hand it: for each label a value of its own, which is the nearest one for all
	/// that the type builds until a type beneath makes another. What they fill its places with has a value of its own too. `nil` and nothing for a
	/// root.
	private mutating func handedByCallers(to index: BodyIndex) -> (forwarded: [Value]?, declaredAbove: Declared) {
		var declaredAbove = Declared()
		guard let valuesOfCallers = valuesOfCallersByBody[index.body] else { return (nil, declaredAbove) }
		var forwarded = body(at: index).forwardedLabels.map { _ in newCell(ofProperty: nil) }
		for (_, position) in body(at: index).positionByBuilder {
			forwarded[position] = .level(.ofCallers)
		}
		for value in valuesOfCallers {
			let cell = newCell(ofProperty: value.key)
			forwarded[value.position] = cell
			declaredAbove[value.key] = Nearest(value: cell, wrapper: value.wrapper, isOptional: value.isOptional, by: index)
		}
		return (forwarded, declaredAbove)
	}

	/// Notes that the type of `context` gets a wrong value for its dependency `dependency`: once for each property, of the kind that
	/// `WrongValue.Kind` lists first. Of two values of one kind it notes the one whose type's name comes first, since which one the walk meets
	/// first depends on the order of the properties.
	private mutating func note(_ kind: WrongValue.Kind, of dependency: BodySteps.Dependency, in context: Context, builtBy fulfillingType: Int? = nil, declaredBy nearest: Nearest? = nil) {
		let wrongValue = WrongValue(
			kind: kind,
			type: name(body(of: context).type, in: context.index),
			label: name(dependency.key.label, in: context.index),
			isOfOtherTypeOfItsName: namesOfOtherTypes[context.index.record].contains(name(body(of: context).type, in: context.index)),
			valueType: name(fulfillingType ?? dependency.key.type, in: context.index),
			declaringType: nearest.map { name(body(at: $0.declaringBody).type, in: $0.declaringBody) },
		)
		func rank(_ value: WrongValue) -> (Int, String, String) {
			(value.kind.rawValue, value.valueType, value.declaringType ?? "")
		}
		let property = PropertyOfType(type: wrongValue.type, label: wrongValue.label)
		if wrongValues[property].map({ rank(wrongValue) < rank($0) }) != false {
			wrongValues[property] = wrongValue
		}
	}

	/// Runs a body: checks each value that the type has against the nearest one declared, and leaves what it builds in `queue`.
	nonisolated(nonsending) private mutating func open(_ context: Context, forwarded: [Value]?, declaredAbove: Declared) async throws {
		try countSteps()
		let body = body(of: context)
		context.forwarded = forwarded ?? body.forwardedLabels.indices.map { position in
			// What a caller forwards is new at each call.
			newCell(ofProperty: body.forwardedDependencies.indices.contains(position) ? key(ofDependency: body.forwardedDependencies[position], in: context.index) : nil)
		}
		let frame = Frame(count: body.items.count)
		context.frame = frame
		// The level of a sibling is only read where the sibling happens to be bound first.
		for case let (reader, sibling)? in body.uses.map(\.levelOfSibling) where try !order(ofItemsIn: context.index)[reader].boundFirst.contains(sibling) {
			readsLevelOfLaterSibling = true
		}
		let leadsToPlaces = if case .moduleWithoutPlaces = libraryByCalledType[context.index.record][name(body.type, in: context.index)] {
			false
		} else {
			true
		}
		if body.kind == .libraryCall, leadsToPlaces {
			try await openLibraryType(calledIn: context, declaredAbove: declaredAbove)
		} else {
			let values = try await valuesOfDependencies(in: context)
			let declared = declarationsBeneath(context, values: values, declaredAbove: declaredAbove)
			for (item, dependency) in body.items.map(\.dependency).enumerated() where body.dependency(at: dependency)?.isMadeByItsType == true && !values[dependency].isNone {
				// What a caller of the library type fills a place with is followed in the caller’s module, which hands it the nearest values.
				guard !frame.itemsOfCallers.contains(item) else { continue }
				// A type without properties has no value to compare, and nothing beneath it.
				if case let .built(called, _) = body.items[item].kind, case let made = self.body(at: BodyIndex(record: context.index.record, body: called)), made.kind == .type, made.dependencies.isEmpty {
					continue
				}
				try queue.append((opened(item, in: context), declarations(whereItemIsOpened: item, in: context.index, declared: declared, declaredAbove: declaredAbove)))
			}
		}
	}

	/// The value of each dependency of the type that `context` is of.
	nonisolated(nonsending) private mutating func valuesOfDependencies(in context: Context) async throws -> [Value] {
		let reads = body(of: context).reads
		var values = [Value]()
		for (dependency, source) in sources(in: context.index).enumerated() {
			try countSteps()
			switch source {
			case let .item(item)?:
				if let known = context.frame?.items[item] {
					values.append(known)
				} else {
					try await values.append(value(ofItem: item, in: context))
				}
			case let .read(read)?:
				if let known = try valueAtHand(reads[read].answer, in: context) {
					values.append(known)
				} else {
					try await values.append(value(reads[read].answer, in: context))
				}
			case let .forwarded(position)?: values.append(context.forwarded[position])
			case nil:
				// The initializer that a library type offers to other packages leaves out an optional value whose type they can't name.
				let body = body(of: context)
				guard body.kind == .libraryCall, body.dependencies[dependency].isOptional else { throw Untold() }
				values.append(.none)
			}
		}
		return values
	}

	private mutating func sources(in index: BodyIndex) -> [Source?] {
		if let sources = sourcesByBody[index] {
			return sources
		}
		let body = body(at: index)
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
			if let label = body.dependency(at: dependency)?.key.label {
				positionByLabel[label] = position
			}
		}
		let sources = body.dependencies.enumerated().map { index, dependency -> Source? in
			if let item = itemByDependency[index] {
				.item(item)
			} else if let read = readByDependency[index] {
				.read(read)
			} else {
				positionByLabel[dependency.key.label].map(Source.forwarded)
			}
		}
		sourcesByBody[index] = sources
		return sources
	}

	/// What the types that a type builds find declared above them, before what the order of its properties hides.
	/// Notes each value of the type that isn't the nearest one, and each that it lacks though the app can build it.
	private mutating func declarationsBeneath(_ context: Context, values: [Value], declaredAbove: Declared) -> Declared {
		let dependencies = body(of: context).dependencies
		let keys = keysByBody[context.index.record][context.index.body]
		var declared = declaredAbove
		for ((value, dependency), keys) in zip(zip(values, dependencies), keys) where keys.keyAbove == nil && keysReceived.contains(keys.key) {
			declared[keys.key] = Nearest(value: value, declaredAs: dependency, by: context.index)
		}
		for ((value, dependency), number) in zip(zip(values, dependencies), keys) {
			switch dependency.source {
			case .received, .renamed:
				guard let keyAbove = number.keyAbove else { continue }
				// A rename of a property that the type itself declares reads that one.
				let isOfOwnProperty = keyAbove != number.key && keys.contains { $0.keyAbove == nil && $0.key == keyAbove }
				let nearest = (isOfOwnProperty ? declared : declaredAbove)[keyAbove]
				if nearest?.isByOrder == true {
					readsValueOfLaterSibling = true
				}
				// Where another form of the value is above, a type that takes it only if available gets `nil`, as in a single module.
				if !value.isSame(as: nearest), !value.isNone || nearest?.isOfOtherForm(than: dependency) == false && nearest?.canBeMissing == false {
					if let nearest, nearest.cell != Nearest.none {
						note(value.isNone ? .missing : .another, of: dependency, in: context, declaredBy: nearest)
					} else {
						note(.undeclared, of: dependency, in: context)
					}
				}
				if keyAbove != number.key {
					declared[number.key] = Nearest(value: value, declaredAs: dependency, by: context.index)
				}
			case let .instantiated(by):
				let type = name(by ?? dependency.key.type, in: context.index)
				leavesPlaceEmpty = leavesPlaceEmpty || value.isNone
				if value.isNone, !namesOfOtherTypes[context.index.record].contains(type) {
					if let key = keyByTypeToldApart[type] {
						// A type of a module's own fills only the places beneath that module's library types.
						if let nearest = declaredAbove[key] {
							note(.emptyPlace, of: dependency, in: context, builtBy: by, declaredBy: nearest)
						}
					} else if typesBuilt.contains(type) {
						note(.emptyPlace, of: dependency, in: context, builtBy: by)
					} else if typesOfSeveralDeclarations.contains(type) {
						placeOfSeveralDeclarations = placeOfSeveralDeclarations.map { min($0, type) } ?? type
					}
				}
			case .forwarded:
				break
			}
		}
		return declared
	}

	/// What the type that the item `item` builds finds declared above it. A sibling that another order of the properties binds later counts
	/// only by order, unless the value further out is the same one: then it makes no difference which of the two is handed on.
	private mutating func declarations(whereItemIsOpened item: Int, in index: BodyIndex, declared: Declared, declaredAbove: Declared) throws -> Declared {
		let hidden = try hidden(in: index)[item]
		var beneath = declared
		for (key, isLeftNil, isByOrder) in hidden.siblings {
			if let nearest = beneath[key], nearest.cell == Nearest.level || nearest.cell != declaredAbove[key]?.cell ?? Nearest.none {
				// Of two that need each other, SafeDI builds one first and gives it nothing of the other, and nothing of what is made from it,
				// as in a single module.
				let sibling = isByOrder ? nearest.byOrder : nearest
				beneath[key] = isLeftNil ? sibling.leftNil : sibling
			}
		}
		if let own = hidden.own {
			// The type declares the renamed value itself, so a single module can leave out the one from further out here.
			for renamed in hidden.renamed {
				beneath[renamed] = declaredAbove[renamed]?.orMissing
			}
			// Whatever is above, no type within a value's own tree gets a value of the same key: a single module gives it none.
			beneath[own] = nil
		}
		return beneath
	}

	private mutating func hidden(in index: BodyIndex) throws -> [Hidden] {
		if let hidden = hiddenByBody[index] {
			return hidden
		}
		let body = body(at: index)
		let order = try order(ofItemsIn: index)
		let keys = keysByBody[index.record][index.body]
		// Which of several that would like each other gets `nil` follows the order of the properties in one module too.
		let followsOrderInOneModule = body.items.contains { !$0.leftNil.isEmpty }
		let hidden = body.items.indices.map { item in
			let isValue = body.dependency(at: body.items[item].dependency)?.isBuilder == false
			let own = isValue ? keys[body.items[item].dependency].key : nil
			// These get `nil` in the code of one module too, also where the item starts after them.
			let leftNil = Set(body.items[item].leftNil)
			return Hidden(
				siblings: body.items.indices.compactMap { sibling in
					let isLeftNil = leftNil.contains(sibling)
					guard sibling != item, isLeftNil || !order[item].boundFirst.contains(sibling), let key = key(ofDependency: body.items[sibling].dependency, in: index), keysReceived.contains(key) else { return nil }
					// What waits for the item can't be bound yet where the item is built. Whether it only would like the item, so that one
					// module could build it first, isn't known here.
					let isMissing = isLeftNil || order[sibling].waitsFor.contains(item)
					let isByOrder = notesOrder && !isLeftNil
					return isMissing || isByOrder && !followsOrderInOneModule ? (key, isMissing, isByOrder) : nil
				},
				own: own,
				// A value isn't bound yet where it is built, and neither is what renames it.
				renamed: own.map { own in keys.compactMap { $0.keyAbove == own && $0.key != own ? $0.key : nil } } ?? [],
			)
		}
		hiddenByBody[index] = hidden
		return hidden
	}

	private mutating func order(ofItemsIn index: BodyIndex) throws -> [ItemOrder] {
		if let order = orderByBody[index] {
			return order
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
			waitsFor.append(reached.subtracting([item]))
		}
		try countSteps(items.count)
		let order = items.indices.map { item in
			ItemOrder(waitsFor: waitsFor[item], boundFirst: waitsFor[item].union(items.indices.filter { starts[$0] < starts[item] }))
		}
		orderByBody[index] = order
		return order
	}

	/// Goes on in the module that declares the library type which the call that `context` is of builds.
	nonisolated(nonsending) private mutating func openLibraryType(calledIn context: Context, declaredAbove: Declared) async throws {
		guard let call = libraryCall(at: context.index) else { throw Untold() }
		// The app’s code imports every module, so Swift can’t tell which of two types a name means there, unless the app declares one itself.
		if context.index.record == 0, call.root.record != 0, libraryTypesOfSeveralModules.contains(name(body(at: call.root).type, in: call.root)) {
			namesLibraryTypeOfSeveralModules = true
		}
		let reads = body(of: context).reads
		let called = body(at: call.root)
		var forwarded = [Value](repeating: .none, count: called.forwardedLabels.count)
		for (position, source) in call.values {
			forwarded[position] = switch source {
			case let .item(item): try await value(ofItem: item, in: context)
			case let .read(read): try await value(reads[read].answer, in: context)
			case let .forwarded(position): context.forwarded[position]
			}
		}
		for (position, item) in call.builders {
			let level = try await member(at: item, of: opened(item, in: context)).asValue()
			forwarded[position] = isMade(level, for: call.root) ? level : .none
		}
		var declaredAbove = declaredAbove
		for type in typesToldApart[call.root.record] {
			if let key = keyByTypeToldApart[type] {
				declaredAbove[key] = Nearest(ofTypeBuiltByModuleOf: call.root, key: key)
			}
		}
		try await open(Context(call.root, rows: [Value](repeating: .none, count: called.rowCount)), forwarded: forwarded, declaredAbove: declaredAbove)
	}

	/// Whether the code makes `level` for the library type at `libraryType`, and not for one of its name in another module.
	///
	/// Code names a level by the type's name alone, so it may hand one function's level to both types. Swift accepts it for one of them only, and
	/// nothing that the level holds reaches the other.
	private mutating func isMade(_ level: Value, for libraryType: BodyIndex) -> Bool {
		guard case let .level(.formed(context)) = level else { return true }
		guard let other = libraryTypeByLevel[context.index] else {
			libraryTypeByLevel[context.index] = libraryType
			return true
		}
		guard other.record != libraryType.record, name(body(at: other).type, in: other) == name(body(at: libraryType).type, in: libraryType) else { return true }
		handsLevelOfOtherLibraryType = true
		return false
	}

	private mutating func libraryCall(at index: BodyIndex) -> LibraryCall? {
		if let call = libraryCallByBody[index] {
			return call
		}
		let call = madeLibraryCall(at: index)
		libraryCallByBody[index] = .some(call)
		return call
	}

	private func madeLibraryCall(at index: BodyIndex) -> LibraryCall? {
		let body = body(at: index)
		let type = name(body.type, in: index)
		guard case let .record(record) = libraryByCalledType[index.record][type], let calledBody = rootByType[record][type] else { return nil }
		let root = BodyIndex(record: record, body: calledBody)
		let called = self.body(at: root)
		// The label of an argument that the library's generated initializer takes for a value of its own has a prefix.
		var positionByLabel = [String: Int]()
		let labels = called.forwardedLabels.map { name($0, in: root) }
		for (position, label) in labels.enumerated() {
			positionByLabel[ReservedName.seamGeneratedOnlyArgumentLabel(of: label)] = position
		}
		for (position, label) in labels.enumerated() {
			positionByLabel[label] = position
		}
		let labelsOfCaller = body.forwardedLabels.map { name($0, in: index) }
		var values = [(position: Int, source: Source)]()
		for argument in body.arguments {
			let label = name(argument.label, in: index)
			guard let position = positionByLabel[label], !values.contains(where: { $0.position == position }) else { return nil }
			if let read = argument.read {
				values.append((position, .read(read)))
			} else {
				guard let positionOfCaller = labelsOfCaller.firstIndex(of: label) ?? labelsOfCaller.firstIndex(of: labels[position]) else { return nil }
				values.append((position, .forwarded(positionOfCaller)))
			}
		}
		var builders = [(position: Int, item: Int)]()
		for builder in body.builders {
			let key = numberByName[index.record][builder.key]
			guard let position = called.positionByBuilder.first(where: { numberByName[root.record][$0.key] == key })?.position else { return nil }
			builders.append((position, builder.item))
		}
		return LibraryCall(root: root, values: values, builders: builders)
	}

	// MARK: Reading values

	nonisolated(nonsending) private mutating func answers(ofCall call: Int, in context: Context) async throws -> [Value] {
		let body = body(of: context)
		var values = [Value]()
		for answer in body.calls[call].answers {
			let value = if let value = try valueAtHand(answer, in: context) {
				value
			} else {
				try await value(answer, in: context)
			}
			// The code that builds a library type has called a function that takes only what that type is forwarded. One that a caller of
			// that type has to call with values of its own goes on as it is, unless the text reads a level of it here.
			let isCalled = if body.kind == .libraryCall, case let .level(.function(owner, use, _, given)) = value {
				if case .level = answer {
					true
				} else {
					given == nil && self.body(of: owner).uses[use].isFunction
				}
			} else {
				false
			}
			if isCalled {
				try await values.append(levelReturned(by: value, calledIn: context))
			} else {
				values.append(value)
			}
		}
		return values
	}

	/// What `value` returns where it is a function of a level that the type of `context` calls with what it is forwarded, or else `value`.
	nonisolated(nonsending) private mutating func levelReturned(by value: Value, calledIn context: Context) async throws -> Value {
		guard case let .level(.function(owner, use, from, given)) = value else { return value }
		let forwarded = Array(context.forwarded.prefix(body(of: context).forwardedDependencies.count))
		let levelUse = body(of: owner).uses[use]
		return if given == nil, levelUse.isFunction, levelUse.valuesOfFunction > 0 {
			.level(.function(owner, use: use, from: from, given: forwarded))
		} else {
			try await found(byUse: use, in: owner, of: from, calledWith: (given ?? []) + forwarded).asValue()
		}
	}

	nonisolated(nonsending) private mutating func value(_ answer: BodySteps.Answer, in context: Context) async throws -> Value {
		if let value = try valueAtHand(answer, in: context) {
			return value
		} else {
			try countSteps()
			return switch answer {
			case let .item(item): try await value(ofItem: item, in: context)
			case let .level(use): try await found(byUse: use, in: context).asValue()
			case .forwarded, .field, .row, .handed, .nothing: .none
			}
		}
	}

	/// The value of `answer` where nothing has to be read for it, or else `nil`. Most answers are such, and a call that waits for nothing is cheap.
	private mutating func valueAtHand(_ answer: BodySteps.Answer, in context: Context) throws -> Value? {
		let value: Value
		switch answer {
		case let .item(item):
			guard let known = context.frame?.items[item] else { return nil }
			value = known
		case let .forwarded(position): value = context.forwarded[position]
		case let .field(field):
			guard context.fields.indices.contains(field) else { throw Untold() }
			value = context.fields[field]
		case let .row(row): value = context.rows[row]
		case let .handed(call, row):
			guard let handed = context.handed[call], handed.indices.contains(row) else { throw Untold() }
			value = handed[row]
		case .level: return nil
		case .nothing: value = .none
		}
		try countSteps()
		return value
	}

	nonisolated(nonsending) private mutating func value(ofItem index: Int, in context: Context) async throws -> Value {
		guard let frame = context.frame else { throw Untold() }
		if let value = frame.items[index] {
			return value
		}
		defer { readDepth -= 1 }
		try enterRead()
		let body = body(of: context)
		guard !frame.isBeingRead[index] else {
			// What a builder opens can be handed the builder itself, as two screens that lead to each other are. So its value is one of its own.
			guard case .built = body.items[index].kind, body.dependency(at: body.items[index].dependency)?.isBuilder == true else { throw Untold() }
			let value = newCell(ofProperty: key(ofDependency: body.items[index].dependency, in: context.index))
			frame.items[index] = value
			return value
		}
		frame.isBeingRead[index] = true
		let value: Value = switch body.items[index].kind {
		case .built: try await cell(ofItem: index, in: context)
		case let .alias(read): try await self.value(body.reads[read].answer, in: context)
		case let .place(use): try await cell(ofItem: index, filledBy: found(byUse: use, in: context), in: context)
		// The walk follows no mock, whose own items have no value here.
		case .unavailable, .ofMock: .none
		}
		guard let valueOfItsOwn = frame.items[index] else {
			frame.items[index] = value
			return value
		}
		return valueOfItsOwn
	}

	nonisolated(nonsending) private mutating func cell(ofItem item: Int, filledBy found: Found, in context: Context) async throws -> Value {
		switch found {
		case .value(.level(.ofCallers)):
			context.frame?.itemsOfCallers.insert(item)
			return newCell(ofProperty: key(ofDependency: body(of: context).items[item].dependency, in: context.index))
		case let .value(value):
			guard value.isNone else { throw Untold() }
			return .none
		case let .fill(fill):
			context.frame?.fills[item] = fill
			return try await cell(ofItem: item, in: context)
		}
	}

	/// The value that an item makes. Two builders of one body that are handed the same values build the same, so they count as one.
	nonisolated(nonsending) private mutating func cell(ofItem item: Int, in context: Context) async throws -> Value {
		let body = body(of: context)
		guard let dependency = body.dependency(at: body.items[item].dependency), dependency.isBuilder else {
			return newCell(ofProperty: key(ofDependency: body.items[item].dependency, in: context.index))
		}
		let ownKey = key(ofDependency: body.items[item].dependency, in: context.index)
		let family = ownKey.map { familyByKey[$0] } ?? -1
		let opened = opened(item, in: context)
		guard case let .built(builtBody, call) = self.body(of: opened).items[opened.item].kind else { throw Untold() }
		let built = BodyIndex(record: opened.index.record, body: builtBody)
		var values = try await answers(ofCall: call, in: opened)
		var handed = [family, built.record, built.body]
		if let valueByDependency = valuesOfTypeThatMakesNothing(built, rows: values) {
			// Each module has a body of its own for such a type, and what it is handed is all that tells two of them apart.
			values = valueByDependency
			handed = [family, -1, numberByName[built.record][self.body(at: built).type]]
		}
		var cells = [(cell: Int, family: Int)]()
		for value in values {
			switch value {
			case .none: handed.append(-1)
			case let .cell(cell, family):
				handed.append(cell)
				cells.append((cell, family))
			case .level: return newCell(ofProperty: ownKey)
			}
		}
		let builder = builders.number(of: handed)
		guard builder.isNew else { return .cell(cellByBuilder[builder.number], family: family) }
		let cell = newCell(ofProperty: ownKey)
		cellByBuilder.append(lastIdentifier)
		handedByBuilder[lastIdentifier] = BuilderHanded(built: built, cells: cells)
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
	nonisolated(nonsending) private mutating func found(byUse index: Int, in context: Context, of known: Value? = nil, calledWith valuesOfCall: [Value]? = nil) async throws -> Found {
		defer { readDepth -= 1 }
		try enterRead()
		let use = body(of: context).uses[index]
		var levelRead = if let known {
			known
		} else {
			try await value(use.answer, in: context)
		}
		if use.valuesOfFunction > 0 || use.isFunction, valuesOfCall == nil {
			return levelRead.isNone && use.madeAround == nil && use.madeAroundMember == nil ? .value(.none) : .value(.level(.function(context, use: index, from: levelRead, given: nil)))
		}
		if use.callsWithForwarded || body(of: context).kind == .libraryCall {
			levelRead = try await levelReturned(by: levelRead, calledIn: context)
		}
		var level = try await follow(use.way, from: levelRead)
		func made(_ level: Value) -> Value {
			use.made == nil || level.isNone ? level : .level(.made(context.index, use: index, part: 0, from: level))
		}
		if let keys = use.madeAround {
			level = made(level)
			level = self.level(ofKeys: level.isNone ? keys[...] : keys.dropLast(use.levelsHeldInMade), in: context.index, around: level)
		}
		var found = Found.value(level)
		if let position = use.member {
			found = try await member(position, of: level, handing: fieldsHanded(byUse: use, in: context) + (valuesOfCall ?? []))
		}
		if use.made != nil, use.madeAround == nil {
			found = try .value(made(found.asValue()))
		}
		if let position = use.memberOfFillersLevel {
			found = try await member(position, of: found.asValue(), handing: valuesOfCall ?? [])
		}
		if let keys = use.madeAroundMember {
			let value = try found.asValue()
			found = .value(self.level(ofKeys: value.isNone ? keys[...] : keys.dropLast(use.levelsHeldByMember), in: context.index, around: value))
		}
		return found
	}

	nonisolated(nonsending) private mutating func fieldsHanded(byUse use: BodySteps.LevelUse, in context: Context) async throws -> [Value] {
		let body = body(of: context)
		switch body.kind {
		case .type, .libraryCall:
			var values = [Value]()
			for read in use.fields {
				try await values.append(value(body.reads[read].answer, in: context))
			}
			return values
		// A member of a level hands on what it is handed itself.
		case .level, .placeBuilder: return context.fields
		}
	}

	/// The levels of `keys`, names of the module of `index`, each inside the one before, with `value` in the innermost.
	private func level(ofKeys keys: ArraySlice<Int>, in index: BodyIndex, around value: Value) -> Value {
		keys.reversed().reduce(value) { .level(.around(key: numberByName[index.record][$1], $0)) }
	}

	nonisolated(nonsending) private mutating func follow(_ way: [Int], from level: Value) async throws -> Value {
		var level = level
		for position in way {
			level = try await member(position, of: level, handing: []).asValue()
		}
		return level
	}

	/// What the member at `position` of `value`, a level, returns where it is handed `fields`.
	nonisolated(nonsending) private mutating func member(_ position: Int, of value: Value, handing fields: [Value]) async throws -> Found {
		try countSteps()
		guard !value.isNone else { return .value(.none) }
		guard case let .level(level) = value else { throw Untold() }
		switch level {
		case let .formed(context):
			let opened = context.copy()
			opened.item = position
			opened.fields = fields
			return try await member(at: position, of: opened)
		case let .around(key, value):
			guard let levelsHeld = levelsHeldByCase[key], levelsHeld.indices.contains(position) else { throw Untold() }
			return .value(levelsHeld[position].reversed().reduce(value) { .level(.around(key: $1, $0)) })
		case let .made(index, use, part, from):
			guard let members = body(at: index).uses[use].made?[part], members.indices.contains(position) else { throw Untold() }
			switch members[position] {
			case let .read(way): return try await .value(follow(way, from: from))
			case let .made(part, outer): return .value(self.level(ofKeys: outer[...], in: index, around: .level(.made(index, use: use, part: part, from: from))))
			}
		case .function: throw Untold()
		case .ofCallers: return .value(value)
		}
	}

	nonisolated(nonsending) private mutating func member(at position: Int, of context: Context) async throws -> Found {
		let body = body(of: context)
		// A level of places that nothing fills has no members.
		guard body.items.indices.contains(position) else { return .value(.none) }
		switch body.items[position].kind {
		case let .built(built, call):
			switch self.body(at: BodyIndex(record: context.index.record, body: built)).kind {
			case .level, .placeBuilder: return try await .value(level(returnedByCall: call, in: context))
			case .type, .libraryCall: return .fill(context)
			}
		case let .place(use): return try await found(byUse: use, in: context)
		case .alias, .unavailable, .ofMock: return .value(.none)
		}
	}

	nonisolated(nonsending) private mutating func level(returnedByCall index: Int, in context: Context) async throws -> Value {
		defer { readDepth -= 1 }
		try enterRead()
		let call = body(of: context).calls[index]
		let called = BodyIndex(record: context.index.record, body: call.body)
		let rows = try await answers(ofCall: index, in: context)
		guard body(at: called).kind == .level else {
			// The level's place builder: what made the level goes on with its next call, which reads what this one is handed.
			guard let owner = context.owner, let next = callAfter(owner.call, in: owner.context) else { throw Untold() }
			let inside = owner.context.copy()
			inside.handed[owner.call] = rows
			return try await level(returnedByCall: next, in: inside)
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

	/// What an owner of a level hands on when the level's place builder is called: what that call itself is handed isn't known before.
	indirect private enum Later {
		/// The row of this index of the closure that is this deep.
		case argument(depth: Int, row: Int)
		case known(Value)
		case read(BodyIndex, use: Int, of: Later, fields: [Value])
	}

	nonisolated(nonsending) private mutating func later(_ answer: BodySteps.Answer, in owner: Context, handing handed: [Int: [Later]]) async throws -> Later {
		defer { readDepth -= 1 }
		try enterRead()
		if case let .handed(call, row) = answer, let rows = handed[call], rows.indices.contains(row) {
			return rows[row]
		}
		guard case let .level(index) = answer else { return try await .known(value(answer, in: owner)) }
		let use = body(of: owner).uses[index]
		let read = try await later(use.answer, in: owner, handing: handed)
		guard case let .known(value) = read else {
			return try await .read(owner.index, use: index, of: read, fields: fieldsHanded(byUse: use, in: owner))
		}
		return try await .known(found(byUse: index, in: owner, of: value).asValue())
	}

	/// Whether opening a body with `rows` where `declaredAbove` is declared can show anything that no state before it showed.
	///
	/// Whether a value is the nearest one of its family depends on what the levels hold (the structure) and on which values of that family
	/// are the same, never on the values of another family. So a state is new only where the structure is, or where the values of a family
	/// stand in it as they never did. Rounds that mix older values of many families then add up and don't multiply.
	///
	/// A builder is the same as one made later if both are handed the same values, which are of other families. So each value that a builder
	/// was handed stands in the state too, among the values of its own family.
	nonisolated(nonsending) private mutating func isNew(_ index: BodyIndex, rows: [Value], declaredAbove: Declared) async throws -> Bool {
		// The lists keep their memory from one state to the next.
		var state = State()
		swap(&state, &self.state)
		defer { swap(&state, &self.state) }
		state.restart(at: index, families: familyByKey.count)
		for row in rows where try !addAtHand(row, to: &state) {
			try await add(row, to: &state)
		}
		try countSteps(state.structure.count)
		let shape = structures.number(of: state.structure)
		for (key, nearest) in declaredAbove.entries where nearest.cell >= 0 || nearest.cell < Nearest.level || nearest.isByOrder {
			state.append(-1 - 256 * key - (nearest.canBeMissing ? 128 : 0) - (nearest.isOptionalWrapper ? 64 : 0) - 2 * nearest.wrapper - (nearest.isByOrder ? 1 : 0), nearest.cell, ofFamily: nearest.family)
		}
		try addWhatBuildersAreHanded(to: &state)
		var isNew = shape.isNew
		try countSteps(state.count)
		for family in state.families {
			// Which cells are the same is all that counts, so each is numbered by where it stands first.
			state.standing.removeAll(keepingCapacity: true)
			state.standing.append(shape.number)
			state.standing.append(family)
			numbering.restart()
			for cell in state.cellsByFamily[family] {
				state.standing.append(cell < 0 ? cell : numbering.number(of: cell))
			}
			if states.number(of: state.standing).isNew {
				isNew = true
			}
		}
		return isNew
	}

	/// Adds what the builders among `state`’s values were handed, and what the builders among those were, each builder once.
	private mutating func addWhatBuildersAreHanded(to state: inout State) throws {
		var next = 0
		while next < state.cellsAdded.count {
			let (builder, slot) = state.cellsAdded[next]
			next += 1
			guard let handed = handedByBuilder[builder], state.buildersAdded.insert(builder).inserted else { continue }
			try countSteps(handed.cells.count)
			for (position, (cell, family)) in handed.cells.enumerated() {
				// The number stands for the whole way to the value, so a state grows by as much for a builder in a builder as for any other.
				let way = ways.number(of: [slot, position, handed.built.record, handed.built.body]).number
				state.append(-2_000_000_000 - way, cell, ofFamily: family)
			}
		}
	}

	/// Numbers cells by the order in which they come.
	private struct CellNumbering {
		private var numbers = [(round: Int, number: Int)]()
		private var round = 0
		private var count = 0

		mutating func restart() {
			round += 1
			count = 0
		}

		mutating func number(of cell: Int) -> Int {
			if cell >= numbers.count {
				numbers += [(round: Int, number: Int)](repeating: (0, 0), count: cell + 1 - numbers.count + numbers.count)
			}
			if numbers[cell].round != round {
				numbers[cell] = (round, count)
				count += 1
			}
			return numbers[cell].number
		}
	}

	private struct State {
		var structure = [Int]()
		/// The slots and the cells of each family that has some; the first list is for cells of no family.
		private(set) var cellsByFamily = [[Int]]()
		private(set) var families = [Int]()
		private(set) var count = 0
		/// Each value, with the slot where it stands, which is below 0.
		private(set) var cellsAdded = [(cell: Int, slot: Int)]()
		var buildersAdded = Set<Int>()
		var standing = [Int]()

		mutating func restart(at index: BodyIndex, families count: Int) {
			structure.removeAll(keepingCapacity: true)
			structure.append(index.record)
			structure.append(index.body)
			for family in families {
				cellsByFamily[family].removeAll(keepingCapacity: true)
			}
			families.removeAll(keepingCapacity: true)
			cellsAdded.removeAll(keepingCapacity: true)
			buildersAdded.removeAll(keepingCapacity: true)
			self.count = 0
			if cellsByFamily.isEmpty {
				cellsByFamily = [[Int]](repeating: [], count: count + 1)
			}
		}

		mutating func append(_ slot: Int, _ cell: Int, ofFamily family: Int) {
			if cellsByFamily[family + 1].isEmpty {
				families.append(family + 1)
			}
			cellsByFamily[family + 1].append(slot)
			cellsByFamily[family + 1].append(cell)
			count += 2
			cellsAdded.append((cell, slot))
		}

		mutating func add(cell: Int, family: Int) {
			// A slot reads alike with and without a value: which it is counts for its family alone. So values that may be missing add up too.
			append(-1_000_000_000 - structure.count, cell, ofFamily: family)
			structure.append(-1)
		}
	}

	/// Adds `value` where it holds no level, and says whether it did.
	private mutating func addAtHand(_ value: Value, to state: inout State) throws -> Bool {
		switch value {
		case .none: state.structure.append(-1)
		case let .cell(cell, family): state.add(cell: cell, family: family)
		case .level: return false
		}
		try countSteps()
		return true
	}

	nonisolated(nonsending) private mutating func add(_ value: Value, to state: inout State) async throws {
		guard try !addAtHand(value, to: &state) else { return }
		defer { readDepth -= 1 }
		try enterRead()
		switch value {
		case .none, .cell: break
		case let .level(.formed(context)):
			state.structure.append(-3)
			try await add(context, to: &state)
		case let .level(.around(key, value)):
			state.structure += [-4, key]
			try await add(value, to: &state)
		case let .level(.made(index, use, part, from)):
			state.structure += [-5, index.record, index.body, use, part]
			try await add(from, to: &state)
		case .level(.ofCallers): state.structure.append(-14)
		case let .level(.function(owner, use, from, given)):
			state.structure += [-13, owner.index.record, owner.index.body, use, given?.count ?? -1]
			for value in given ?? [] {
				try await add(value, to: &state)
			}
			try await add(from, to: &state)
			for field in try await fieldsHanded(byUse: body(of: owner).uses[use], in: owner) {
				try await add(field, to: &state)
			}
		}
	}

	nonisolated(nonsending) private mutating func add(_ context: Context, to state: inout State) async throws {
		defer { readDepth -= 1 }
		try enterRead()
		state.structure += [context.index.record, context.index.body, context.item]
		for values in [context.rows, context.fields, context.forwarded] {
			for value in values where try !addAtHand(value, to: &state) {
				try await add(value, to: &state)
			}
		}
		for (call, values) in context.handed.isEmpty ? [] : context.handed.sorted(by: { $0.key < $1.key }) {
			state.structure += [-6, call]
			for value in values {
				try await add(value, to: &state)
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
			try await addWhatIsReadLater(of: owner.context, after: owner.call, handing: [owner.call: (0..<placeBuilder.rowCount).map { .argument(depth: 0, row: $0) }], depth: 0, to: &state)
		}
	}

	nonisolated(nonsending) private mutating func add(_ later: Later, to state: inout State) async throws {
		defer { readDepth -= 1 }
		try enterRead()
		switch later {
		case let .argument(depth, row): state.structure += [-10, depth, row]
		case let .known(value): try await add(value, to: &state)
		case let .read(index, use, value, fields):
			state.structure += [-11, index.record, index.body, use]
			try await add(value, to: &state)
			for field in fields {
				try await add(field, to: &state)
			}
		}
	}

	/// Adds what the closure that the call `index` of `owner` takes reads. Where the closure calls `owner`'s own place builder, the call goes
	/// on to the owner of that: only where it ends and with which values counts, not over how many rounds it went.
	nonisolated(nonsending) private mutating func addWhatIsReadLater(of owner: Context, after index: Int, handing handed: [Int: [Later]], depth: Int, to state: inout State) async throws {
		defer { readDepth -= 1 }
		try enterRead()
		guard let next = callAfter(index, in: owner) else { throw Untold() }
		let call = body(of: owner).calls[next]
		var answers = [Later]()
		for answer in call.answers {
			try await answers.append(later(answer, in: owner, handing: handed))
		}
		let called = BodyIndex(record: owner.index.record, body: call.body)
		if body(at: called).kind == .placeBuilder {
			guard let outer = owner.owner else { throw Untold() }
			try await addWhatIsReadLater(of: outer.context, after: outer.call, handing: [outer.call: answers], depth: depth, to: &state)
		} else {
			state.structure += [-12, called.record, called.body]
			for answer in answers {
				try await add(answer, to: &state)
			}
			if body(at: called).placeBuilder >= 0 {
				var handed = handed
				let placeBuilder = body(at: BodyIndex(record: called.record, body: body(at: called).placeBuilder))
				handed[next] = (0..<placeBuilder.rowCount).map { .argument(depth: depth + 1, row: $0) }
				try await addWhatIsReadLater(of: owner, after: next, handing: handed, depth: depth + 1, to: &state)
			}
		}
	}
}
