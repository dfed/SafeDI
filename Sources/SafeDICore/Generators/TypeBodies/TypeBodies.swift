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

/// The bodies of a module's types, each made once for the module and read by every root that reaches its type (`TypeBody`):
/// what each binds, what it reads from above, and what answers each read, settled for all of them together.
///
/// Made in the driver's serial phase from the module's declarations (`TypeFactsModuleDeclarations`), and dropped once the
/// roots' code is laid out from it.
struct TypeBodies: Sendable {
	/// - Parameter boundByRoots: What each root of the declarations binds before its items, in their order; empty where none
	///   binds anything.
	/// - Parameter closuresOfTakenValues: The closure each mock holds of a value it takes as a `@Sendable` autoclosure, by
	///   the value's property.
	/// - Parameter buildersOfFillPlaces: What the function of a type inside a fill builds a place with, by the place's
	///   property.
	/// - Throws: What an initializer's arguments throw, and an error for a library's place that is left unfilled though the
	///   module may hold a type for it (`PlaceWithoutFillError`).
	init(of declarations: TypeFactsModuleDeclarations, boundByRoots: [TypeBody.RootBindings], closuresOfTakenValues: [Property: ClosuresOfTakenValue] = [:], buildersOfFillPlaces: [Property: BuildersOfFillPlace] = [:], declaredTypeNames: DeclaredTypeNames, instantiables: [TypeDescription: Instantiable]) throws {
		try self.init(of: declarations, boundByRoots: boundByRoots, closuresOfTakenValues: closuresOfTakenValues, buildersOfFillPlaces: buildersOfFillPlaces, declaredTypeNames: declaredTypeNames, instantiables: instantiables, givenLevelsLacking: [])
		// A type of a loop hands on the levels it is handed itself, and only some ways into the loop hand it each of them. The
		// bodies are then made once more, with the types of the loop making the levels they are handed none of, or reading the
		// `Sendable` one where a place that fills another library's hands no plain one.
		let levelsLacking = levelsLackingAtRoots
		if !levelsLacking.isEmpty {
			try self.init(of: declarations, boundByRoots: boundByRoots, closuresOfTakenValues: closuresOfTakenValues, buildersOfFillPlaces: buildersOfFillPlaces, declaredTypeNames: declaredTypeNames, instantiables: instantiables, givenLevelsLacking: levelsLacking)
			handNothingForOptionalLevels()
		}
		finish(forMockGeneration: declarations.forMockGeneration)
	}

	/// The bodies with their reads settled, where each type of a loop makes a level it is handed none of if `levelsLacking`, which
	/// the bodies read before in vain, name one of its library's.
	private init(of declarations: TypeFactsModuleDeclarations, boundByRoots: [TypeBody.RootBindings], closuresOfTakenValues: [Property: ClosuresOfTakenValue], buildersOfFillPlaces: [Property: BuildersOfFillPlace], declaredTypeNames: DeclaredTypeNames, instantiables: [TypeDescription: Instantiable], givenLevelsLacking levelsLacking: Set<TypeBody.Level>) throws {
		self.instantiables = instantiables
		labelsReadAsLazyWrappers = Self.labelsReadAsLazyWrappers(in: declarations)
		librariesMakingLevels = Set(levelsLacking.lazy.filter { $0.keys.count == 1 }.map(\.keys[0].seamType))
		levelsNoPlaceHands = Set(levelsLacking.lazy.filter { $0.keys.count > 1 }.map { $0.keys[$0.keys.count - 1] })
		for library in boundByRoots.compactMap(\.library) {
			libraries[library.type] = library
		}
		if !libraries.isEmpty {
			let waysToPlaces = WaysToPlaces(in: declarations)
			for root in declarations.roots {
				libraries[declarations.graph.nodes[root].scope.instantiable.concreteInstantiable]?.propertiesStartingLast = waysToPlaces.propertiesStartingLast(beneath: root)
			}
			self.waysToPlaces = waysToPlaces
		}
		positionsAsFirstReached = positionsAsFirstReached(in: declarations)
		var pending = [(body: Int, declaration: Int)]()
		for (position, root) in declarations.roots.enumerated() {
			let boundByRoot = boundByRoots.indices.contains(position) ? boundByRoots[position] : TypeBody.RootBindings()
			roots.append(index(of: root, in: declarations, isSendable: false, isRoot: true, boundByRoot: boundByRoot, library: library(boundByRoot.library?.type, handing: root), pending: &pending))
		}
		// The first root's bodies come first.
		pending.reverse()
		while let next = pending.popLast() {
			try bind(next.body, as: next.declaration, in: declarations, closuresOfTakenValues: closuresOfTakenValues, buildersOfFillPlaces: buildersOfFillPlaces, declaredTypeNames: declaredTypeNames, pending: &pending)
		}
		readLevelsThroughWidestCalls(in: declarations)
		settleReads(handsOverridesInLoops: declarations.forMockGeneration)
	}

	/// Hands a level whose places all hold `nil` where nothing hands a library's own root the level of places built only if
	/// available, as the library's initializer, which its caller's code relies on, asks for none.
	/// Only a call hands such a level on: what the root reads of a level itself is a member of one its initializer takes.
	private mutating func handNothingForOptionalLevels() {
		for root in roots where bodies[root].library != nil {
			let levels = bodies[root].rows.map { row in values[Int(row.value)].level.flatMap { $0.isOfLibraryPlacesBuiltOnlyIfAvailable ? $0 : nil } }
			guard levels.contains(where: { $0 != nil }) else { continue }
			for call in bodies[root].calls.indices {
				for (position, answer) in bodies[root].calls[call].answers.enumerated() {
					if case let .row(row) = answer, let level = levels[Int(row)] {
						bodies[root].calls[call].answers[position] = .level(Int32(bodies[root].levelUses.count))
						bodies[root].calls[call].forms[position] = [.exists, .isNotSendableWrapper]
						bodies[root].levelUses.append(TypeBody.LevelUse(level: bodies[root].rows[Int(row)].value, levelMadeAround: level, spot: bodies[root].calls[call].spot))
					}
				}
			}
		}
	}

	/// The levels that a library's own root reads from above, where nothing hands it any.
	private var levelsLackingAtRoots: Set<TypeBody.Level> {
		Set(roots.flatMap { root in
			bodies[root].rows.compactMap { values[Int($0.value)].level }
		})
	}

	/// The hole types of the levels that the tree of the library's own root at the position `position` reads where nothing
	/// hands it any, for places that something has to build.
	func levelsLacking(atRoot position: Int) -> Set<SeamSignature.HoleType> {
		Set(bodies[roots[position]].rows.compactMap { row in
			values[Int(row.value)].level.flatMap { $0.isOfLibraryPlacesBuiltOnlyIfAvailable ? nil : $0.keys[$0.keys.count - 1].holeType }
		})
	}

	/// Finds what the bodies' reads, once settled, decide for the functions written of them.
	private mutating func finish(forMockGeneration: Bool) {
		if forMockGeneration {
			leaveOutClosuresInPlaceOfCallsMissingValues()
			readParametersOfItemsBoundLater()
			hideValuesOfOtherForms()
		} else {
			handNothingToNextRoundBeneathActors()
		}
		listUsesOfHandedValues()
		orderRowsOfPlaceBuilders()
		orderRows()
		for index in bodies.indices {
			listUsesOfRows(ofBody: index)
		}
		spellRowsAsDeclared()
		markLoopMembersMadeInSendableFunctions()
		markCaptures()
		markRowsSentToActors(forMockGeneration: forMockGeneration)
		if !forMockGeneration {
			// Each mock writes the functions of the levels it hands on itself, beside those it calls them from.
			findFunctionsDeclaredOncePerModule()
		}
	}

	/// The closures of a value that mocks take and types evaluate: what a `@Sendable` function reads, and what any other does.
	struct ClosuresOfTakenValue {
		let sendable: Property
		let plain: Property
	}

	/// The builder of a place inside a fill: what a `@Sendable` function reads, and what any other does.
	struct BuildersOfFillPlace {
		let sendable: Property
		let plain: Property
	}

	/// Each declaration the module sees, by each type it fulfills.
	let instantiables: [TypeDescription: Instantiable]
	/// The body of each root of the declarations, in their order.
	private(set) var roots = [Int]()
	private(set) var bodies = [TypeBody]()
	/// Each value some body reads, by its index.
	private(set) var values = [TypeBody.ReadValue]()
	/// Each way some read spells the property of a value, its type unwrapped: `any Service` and `Service` are one value.
	private(set) var spellings = [Property]()

	/// What makes two bodies one: facts of what the body is made of, never the way to it. `library` is the library whose own
	/// tree the body is built in, where it leads to an open place of it: the levels it is handed are that library's types.
	private enum Key: Hashable {
		/// The body of a type, or of a library's call, by its record. A root another root builds has a body of its own as the
		/// root it is, which constructs nothing.
		case type(ObjectIdentifier, isSendable: Bool, isRoot: Bool, form: MockForm, library: TypeDescription?)
		/// A level of a library, by the facts of the levels that lead back to it (`LibraryLevelGroup`), for every call that
		/// gives it the same ones.
		case level(LibraryLevel, group: Int, isSendable: Bool, library: TypeDescription?)
	}

	/// How a mock builds a type, beside its record.
	private struct MockForm: Hashable {
		init(_ construction: TypeBody.MockConstruction, isBuiltInFill: Bool) {
			usesHandWrittenMock = construction.usesHandWrittenMock
			builtAs = construction.builtAs
			isErasedToBuiltAs = construction.isErasedToBuiltAs
			self.isBuiltInFill = isBuiltInFill
		}

		/// A mock builds a type with its hand-written mock method where the method's type fits the property.
		let usesHandWrittenMock: Bool
		/// A mock's function of a type without a configuration returns the type its property asks for.
		let builtAs: TypeDescription?
		let isErasedToBuiltAs: Bool
		/// Whether a mock builds the type in a fill of a call, where nothing overrides it.
		let isBuiltInFill: Bool
	}

	/// What a library call's levels read of the call, made once for each call the module's types make. It is held until the
	/// module's bodies are made (`placesByCall`), and grows with the levels, places and fills the call reaches: a call copies no
	/// other call's.
	private struct CallPlaces {
		/// The call's builders, in the order the library's tree first holds a place of each one's hole type
		/// (`buildersInPlaceOrder(of:)`).
		let builders: [SeamSignature.Builder]
		/// Each enum the call's builders reach, by its key.
		let enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]
		/// The place the call fills at each site, and what fills it. A case finds its fill by its site, never by how its enum
		/// is spelled: a library's file can name one level a carrier where it lists the place, and not where it lists the enum.
		let fillsBySite: [SeamSignature.Hole.Site: (declaration: Int, hole: SeamSignature.Hole)]
		/// The hole types whose places the call's module fills.
		let filledHoleTypes: Set<SeamSignature.HoleType>
		/// The hole types some fill of which leads to an open place of the library whose own tree makes the call.
		let holeTypesLeadingToOpenPlaces: Set<SeamSignature.HoleType>
		/// The type each hole type's places build as the call's builder of that hole type spells it, which a level's carrier
		/// is generic over (`SeamSignature.Builder.parameterType`'s innermost generic argument).
		let builtTypeByHoleType: [SeamSignature.HoleType: TypeDescription]
		/// The order in which each level with several cases of filled calls calls what its cases hold, by their positions among
		/// the enum's (`TypeBodies.casesInPlaceOrder(of:)`); a level it doesn’t list calls them in the enum's order.
		let casesInPlaceOrder: [SeamSignature.ScopeEnum.Key: [Int]]
		/// Each level's place among those of the call, as a walk from the library's builders through each level's cases, both
		/// in place order, first meets it.
		let positionByLevel: [SeamSignature.ScopeEnum.Key: Int32]
		/// The levels whose places a `@Sendable` function fills, of the level's enum or of one its cases lead to.
		let levelsFilledInSendableFunctions: Set<SeamSignature.ScopeEnum.Key>
		let reach: LibraryCallReach
		/// The group each level the call's functions form is in (`groups`), by its index: for each library in whose own tree the
		/// call leads to an open place, and for every other tree under `nil`.
		var groupByLevel = [TypeDescription?: [LibraryLevel: Int]]()

		/// What fills the place `enumCase` is, where it is one: a call holds one place of a case
		/// (`SeamSignature.placesHandedToCallers(onePlacePerCase:)`), or the first of two its library spells differently.
		func fill(of enumCase: SeamSignature.ScopeEnum.Case) -> (declaration: Int, hole: SeamSignature.Hole)? {
			enumCase.placeSites.lazy.compactMap { fillsBySite[$0] }.first
		}

		/// The places of `enumCase` the call fills, each once for every way it tells apart (`SeamSignature.Hole.ways`).
		func everyPlace(of enumCase: SeamSignature.ScopeEnum.Case) -> [SeamSignature.Hole] {
			enumCase.placeSites.compactMap { fillsBySite[$0]?.hole }.flatMap(\.ways)
		}
	}

	/// The places of each library call, by the call's declaration: asked by declaration alone.
	private var placesByCall = [Int: CallPlaces]()

	/// The groups of levels the module's calls reach, each once, and the calls that reach each.
	private var groups = [(facts: LibraryLevelGroup, calls: CallsOfLibraryLevelGroup)]()
	private var indexByGroup = [LibraryLevelGroup: Int]()

	/// The labels some type the module builds receives as a lazy wrapper.
	private let labelsReadAsLazyWrappers: Set<String>

	/// The position of each dependency of a library's type among the type's own, by label, of the types on the way to a place.
	private var positionsByLabelAndType = [SeamSignature.Hole.PathType: [String: Int]]()

	/// The position of each of the module's declarations as a walk from its roots first reaches it
	/// (`positionsAsFirstReached(in:)`), by the declaration.
	private var positionsAsFirstReached = [Int]()

	private var indexByKey = [Key: Int32]()
	private struct Spelling: Hashable {
		let value: Int32
		let type: String
	}

	/// The libraries that some way into a loop hands too few levels of, which the loop's types make where they need one.
	private let librariesMakingLevels: Set<TypeDescription>
	/// The levels that a fill of another library's place reads and the library's caller hands no way to there: the fill's type
	/// reads its `Sendable` level in their place.
	private let levelsNoPlaceHands: Set<SeamSignature.ScopeEnum.Key>

	/// Which declarations lead to an open place of a library's own tree; `nil` where no root is a library's.
	private var waysToPlaces: WaysToPlaces?
	/// Each library whose own tree a root builds.
	private(set) var libraries = [TypeDescription: TypeBody.Library]()
	private var indexByValue = [TypeBody.ReadValue: Int32]()
	private var indexBySpelling = [Spelling: Int32]()

	/// Where a body binds a label: its items, in build order, then what it is forwarded.
	private enum Binding {
		case item(Int32)
		case forwarded(Int32)
	}

	/// What a body being added holds until its reads are settled.
	private struct Unsettled {
		var bindingsByLabel = [String: [Binding]]()
		/// The reads of what the type instantiates and nothing in the module builds, by label. A mock takes these values.
		var readsOfTakenValues = [String: Int]()
		var rowByValue = [Int32: Int32]()
		var callers = [(body: Int, call: Int)]()
		/// Whether a call of another library's initializer is handed the level the body builds.
		var isHandedToLibraryCall = false
	}

	private mutating func index(of declaration: Int, in declarations: TypeFactsModuleDeclarations, isSendable: Bool, isRoot: Bool, isBuiltInFill: Bool = false, boundByRoot: TypeBody.RootBindings = TypeBody.RootBindings(), library: TypeDescription? = nil, pending: inout [(body: Int, declaration: Int)]) -> Int {
		let scope = declarations.graph.nodes[declaration].scope
		var mockConstruction = declarations.forMockGeneration && !isRoot ? Self.mockConstruction(of: declaration, isBuiltInFill: isBuiltInFill, in: declarations) : TypeBody.MockConstruction()
		if mockConstruction.override == .closureInPlaceOfCall, !handsEveryFillToClosureInPlaceOfCall(at: declaration, leadingToPlaceOf: library, in: declarations) {
			mockConstruction.override = .none
		}
		let key = Key.type(ObjectIdentifier(scope.identity), isSendable: isSendable, isRoot: isRoot, form: MockForm(mockConstruction, isBuiltInFill: isBuiltInFill), library: library)
		if let index = indexByKey[key] {
			return Int(index)
		} else {
			let index = bodies.count
			indexByKey[key] = Int32(index)
			// The body holds the scope, so no other record takes the address its key names.
			bodies.append(TypeBody(scope: scope, isSendable: isSendable, isRoot: isRoot, isBuiltInFill: isBuiltInFill, kind: !isRoot && scope.calledBuilders != nil ? .libraryCall : .type, mockConstruction: mockConstruction, boundByRoot: boundByRoot, leadsToPlaceOf: library))
			pending.append((index, declaration))
			return index
		}
	}

	/// The index of the body of `level`, which the call made at `declaration` reaches: that of the first call that gives the
	/// level's group the same facts. In a mock, everything beneath a call's level is built in a fill.
	private mutating func index(ofLevel level: LibraryLevel, inCall declaration: Int, in declarations: TypeFactsModuleDeclarations, isSendable: Bool, library: TypeDescription?, pending: inout [(body: Int, declaration: Int)]) -> Int {
		let group = placesByCall[declaration]?.groupByLevel[library]?[level] ?? -1
		let key = Key.level(level, group: group, isSendable: isSendable, library: library)
		if let index = indexByKey[key] {
			return Int(index)
		} else {
			let scope = declarations.graph.nodes[declaration].scope
			let index = bodies.count
			indexByKey[key] = Int32(index)
			var body = TypeBody(scope: scope, isSendable: isSendable, isRoot: false, isBuiltInFill: declarations.forMockGeneration, kind: .level(level.key), leadsToPlaceOf: library)
			body.levelsHeldAtPlaces = level.levelsHeldAtPlaces
			body.levelGroup = group
			if level.takesPlaceBuilder {
				body.placeBuilder = Int32(index + 1)
				bodies.append(body)
				// The closure is `@Sendable` where some function of the level's captures it, whoever calls the level.
				let isClosureSendable = placesByCall[declaration]?.levelsFilledInSendableFunctions.contains(level.key) == true
				bodies.append(TypeBody(scope: scope, isSendable: isClosureSendable, isRoot: false, kind: .placeBuilder))
			} else {
				bodies.append(body)
			}
			pending.append((index, declaration))
			return index
		}
	}

	/// How a mock builds `declaration`, no root. A type is configured where it builds another type or its construction takes
	/// a field of its configuration (`NodeRecords.isOverriddenByConfiguration(_:in:)`).
	/// - Parameter isBuiltInFill: Whether a fill of a call builds it, where no overrides reach: its defaults are its
	///   function's own, but for those a configuration of its type holds (`NodeRecords.mockFieldArgumentsReadAfresh`).
	private static func mockConstruction(of declaration: Int, isBuiltInFill: Bool, in declarations: TypeFactsModuleDeclarations) -> TypeBody.MockConstruction {
		let node = declarations.graph.nodes[declaration]
		let construction = TypeFactsGraph.construction(of: node, forMockGeneration: true)
		var mockConstruction = TypeBody.MockConstruction()
		mockConstruction.usesHandWrittenMock = construction == .handWrittenMock || construction == .fill && TypeFactsGraph.isBuiltByHandWrittenMock(node)
		if let call = node.scope.publicMockCall {
			guard !isBuiltInFill else { return mockConstruction }
			mockConstruction.override = call.takesOverrides ? .overridesOfCalledMock : .closureInPlaceOfCall
			if !call.takesOverrides {
				mockConstruction.returnPropertyType(of: node)
			}
		} else {
			mockConstruction.fieldArguments = NodeRecords.mockConfigurationFieldArguments(of: node.scope.instantiable, builtBy: construction)
			guard !isBuiltInFill else {
				if NodeRecords.mockFieldArgumentsReadAfresh(of: node.scope.instantiable, usesHandWrittenMock: mockConstruction.usesHandWrittenMock, among: mockConstruction.fieldArguments).isEmpty {
					mockConstruction.fieldArguments = []
				}
				return mockConstruction
			}
			let hasConfiguration = !mockConstruction.fieldArguments.isEmpty || declarations.graph.edges(from: declaration).contains { child in
				let child = declarations.graph.nodes[Int(child)]
				return child.key.leaf == .none && !child.scope.isUnavailableDependency
			}
			mockConstruction.override = hasConfiguration ? .configuration : .closure
			if !hasConfiguration {
				mockConstruction.returnPropertyType(of: node)
			}
		}
		return mockConstruction
	}

	/// Whether a closure that takes the place of the call `declaration`, of a public mock that takes no overrides, can be
	/// handed a function over each fill of the call: where each builder the call fills has one place. A mock that publishes
	/// a place of the called mock's, `library`, has no function to hand for a builder it doesn't fill.
	private mutating func handsEveryFillToClosureInPlaceOfCall(at declaration: Int, leadingToPlaceOf library: TypeDescription?, in declarations: TypeFactsModuleDeclarations) -> Bool {
		guard let calledBuilders = declarations.graph.nodes[declaration].scope.calledBuilders else { return true }
		let places = placesOfCall(of: calledBuilders, at: declaration, in: declarations)
		// A place whose type can't be built here has no function to hand either.
		let unbuildableHoleTypes = Set(declarations.children(of: declaration).filter { declarations.graph.nodes[$0.declaration].scope.isUnavailableDependency }.compactMap(\.filledHole?.holeType))
		return places.builders.allSatisfy { builder in
			guard !unbuildableHoleTypes.contains(builder.enumKey.holeType) else { return false }
			guard places.filledHoleTypes.contains(builder.enumKey.holeType) else { return library == nil }
			guard let scopeEnum = places.enumsByKey[builder.enumKey], scopeEnum.cases.count == 1 else { return false }
			return places.fill(of: scopeEnum.cases[0]) != nil
		}
	}

	/// Leaves the calls out whose fills take something of the called module's that the called mock doesn't take itself, or a
	/// level that the called module hands on: no closure in place of such a call can be handed a function over the fill
	/// (`NodeRecords.overrideFillKeys(of:…)`). What a place offers and its fill takes nothing of doesn't matter.
	///
	/// The work grows with what the fills of the calls take.
	private mutating func leaveOutClosuresInPlaceOfCallsMissingValues() {
		var steps = 0
		for index in bodies.indices where bodies[index].mockConstruction.override == .closureInPlaceOfCall {
			let body = bodies[index]
			let labelsOfBuilders = Set(body.builderArguments.map(\.label))
			let parameters = Dictionary((body.scope.instantiable.mockInitializer?.arguments ?? []).filter { !labelsOfBuilders.contains($0.innerLabel) }.map { ($0.innerLabel, $0.typeDescription) }, uniquingKeysWith: { first, _ in first })
			let handsEveryValue = body.calls.allSatisfy { made in
				let level = bodies[Int(made.body)]
				steps += level.calls.reduce(1) { $0 + $1.answers.count }
				return level.calls.flatMap(\.answers).allSatisfy { answer in
					switch answer {
					case let .field(member, field):
						let field = level.members[Int(member)].fields[Int(field)]
						return parameters[field.label] == field.typeDescription
					case .row, .nothing:
						return true
					case .item, .made, .forwarded, .handed, .level, .notBoundYet:
						return false
					}
				}
			}
			if !handsEveryValue {
				bodies[index].mockConstruction.override = .none
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// The index of `value` among the values the bodies read, which holds it from now on.
	private mutating func index(of value: TypeBody.ReadValue) -> Int32 {
		if let index = indexByValue[value] {
			return index
		} else {
			indexByValue[value] = Int32(values.count)
			values.append(value)
			return Int32(values.count - 1)
		}
	}

	/// A read of `property`, made at `spot` for the type's dependency at the position `dependency`.
	private mutating func read(_ property: Property, onlyIfAvailable: Bool, isUnprovided: Bool = false, isInSendableFunction: Bool = false, at spot: Int, for dependency: Int32) -> TypeBody.Read {
		let unwrapped = property.asUnwrappedProperty
		let valueIndex = index(of: TypeBody.ReadValue(property: unwrapped, acceptsOptional: onlyIfAvailable || property.typeDescription.isOptional, isUnprovidedInSendableFunction: isUnprovided && isInSendableFunction))
		return TypeBody.Read(spot: Int32(spot), value: valueIndex, spelling: index(ofSpelling: unwrapped, of: valueIndex), isRequired: !onlyIfAvailable, isUnprovided: isUnprovided, dependency: dependency)
	}

	/// The index of `property`, its type unwrapped, among the spellings of the value of the index `value`.
	private mutating func index(ofSpelling property: Property, of value: Int32) -> Int32 {
		let spelling = Spelling(value: value, type: property.typeDescription.asSource)
		let index = indexBySpelling[spelling] ?? Int32(spellings.count)
		if Int(index) == spellings.count {
			indexBySpelling[spelling] = index
			spellings.append(property)
		}
		return index
	}

	/// The library whose levels the body of `declaration` is handed where a body that is handed those of `library` builds it:
	/// none where it leads to no open place.
	private func library(_ library: TypeDescription?, handing declaration: Int) -> TypeDescription? {
		library.flatMap { waysToPlaces?.leadsToPlace[declaration] == true ? $0 : nil }
	}

	/// The index among the values of the level `keys` ends in, of the library `library`.
	private mutating func index(ofLevel level: TypeBody.Level, of library: TypeDescription) -> Int32 {
		index(of: TypeBody.ReadValue(level: level, type: libraries[library]?.type(of: level) ?? level.keys[0].seamType))
	}

	/// How a level among the values is spelled.
	private mutating func spelling(ofLevel value: Int32) -> Int32 {
		let spelling = Spelling(value: value, type: "")
		if let index = indexBySpelling[spelling] {
			return index
		} else {
			indexBySpelling[spelling] = Int32(spellings.count)
			spellings.append(values[Int(value)].property)
			return Int32(spellings.count - 1)
		}
	}

	/// A use, at the item `spot` of the type `body` builds, of the member of its library's enums for the property `label` that
	/// returns `returned`, or is the place where that is `nil`; `nil` where the type has no such member. The type's plain enum
	/// comes first, unless what the member returns goes on into a `@Sendable` function of the type's or no place hands the level.
	private mutating func levelUse(ofMemberFor label: String, returning returned: TypeBody.Level?, isInSendableFunction: Bool, holeType: SeamSignature.HoleType, at spot: Int32, for dependency: Int32, in body: inout TypeBody) -> TypeBody.LevelUse? {
		guard let type = body.library, let library = libraries[type] else { return nil }
		let describedType = library.describedType(ofBodyBuilding: body.scope.instantiable.concreteInstantiable, isRoot: body.isRoot)
		let readsSendableFirst = isInSendableFunction || levelsNoPlaceHands.contains(SeamSignature.ScopeEnum.Key(seamType: type, holeType: holeType, isSendable: false, describedType: describedType))
		for isSendable in [readsSendableFirst, !readsSendableFirst] {
			let key = SeamSignature.ScopeEnum.Key(seamType: type, holeType: holeType, isSendable: isSendable, describedType: describedType)
			guard let member = library.member(returning: returned, for: label, of: key) else { continue }
			var use = TypeBody.LevelUse(level: index(ofLevel: TypeBody.Level(keys: [key]), of: type), member: member, spot: spot)
			// A member of the `Sendable` family takes what the library it leads to is forwarded, which the call of that library hands
			// it (`TypeBody.Level.forwarded`).
			for field in isSendable ? [] : member.scopeEnum.cases[member.position].values?.fields ?? [] {
				use.fields.append(Int32(body.reads.count))
				body.reads.append(read(field.memoType.map { Property(label: field.property.label, typeDescription: $0) } ?? field.property, onlyIfAvailable: field.property.typeDescription.isOptional, at: Int(spot), for: dependency))
			}
			return use
		}
		return nil
	}

	// MARK: What a body binds, reads and calls

	/// The children of `declaration` in the tree of `library`, in the order it builds them. What a property hands the places
	/// it leads to is bound before it: where a way back into a loop makes a property seem to lead to a place, and another
	/// property hands it on, it starts with its siblings.
	private static func children(of declaration: Int, inTreeOf library: TypeBody.Library, isRoot: Bool, in declarations: TypeFactsModuleDeclarations) -> [TypeFactsModuleDeclarations.Child] {
		let type = declarations.graph.nodes[declaration].scope.instantiable.concreteInstantiable
		let labelsHandedByLabel = library.labelsHandedByLabel[library.describedType(ofBodyBuilding: type, isRoot: isRoot)] ?? [:]
		var startingLast = library.propertiesStartingLast[type] ?? []
		while true {
			let children = declarations.children(of: declaration, startingAfterSiblings: startingLast)
			var labelsHandedBefore = Set<String>()
			var handedTooEarly = Set<Property>()
			for child in children {
				guard let property = declarations.graph.nodes[child.declaration].property, child.filledHole == nil else { continue }
				if labelsHandedBefore.contains(property.label), startingLast.contains(property) {
					handedTooEarly.insert(property)
				}
				labelsHandedBefore.formUnion(labelsHandedByLabel[property.label] ?? [])
			}
			guard !handedTooEarly.isEmpty else { return children }
			startingLast.subtract(handedTooEarly)
		}
	}

	private mutating func bind(_ index: Int, as declaration: Int, in declarations: TypeFactsModuleDeclarations, closuresOfTakenValues: [Property: ClosuresOfTakenValue], buildersOfFillPlaces: [Property: BuildersOfFillPlace], declaredTypeNames: DeclaredTypeNames, pending: inout [(body: Int, declaration: Int)]) throws {
		switch bodies[index].kind {
		case .type, .placeBuilder:
			// What a level's function takes for what its places hold (`placeBuilder`) builds nothing itself, so none is bound.
			break
		case .libraryCall:
			return try bindLibraryCall(index, as: declaration, in: declarations, pending: &pending)
		case let .level(level):
			return bindLevel(index, LibraryLevel(key: level, takesPlaceBuilder: bodies[index].placeBuilder >= 0, levelsHeldAtPlaces: bodies[index].levelsHeldAtPlaces), ofCall: declaration, in: declarations, pending: &pending)
		}
		var body = bodies[index]
		let instantiable = body.scope.instantiable
		var references = [Property: String]()
		for case let .aliased(property, _, _, _, reference) in body.scope.propertiesToGenerate {
			references[property] = reference
		}
		var dependencyByLabel = [String: Int32]()
		for (position, dependency) in instantiable.dependencies.enumerated() {
			dependencyByLabel[dependency.property.label] = Int32(position)
		}
		// A mock root may bind the label of its own dependency a second time, as another type, for the types beneath it.
		let children = if let library = body.library.flatMap({ libraries[$0] }) {
			Self.children(of: declaration, inTreeOf: library, isRoot: body.isRoot, in: declarations)
		} else {
			Self.children(of: declaration, boundBy: body, in: declarations)
		}
		let propertiesOfChildren = declarations.forMockGeneration && body.isRoot
			? Set(children.compactMap { declarations.graph.nodes[$0.declaration].property })
			: []
		var bound = Set<Property>()
		var firstMemberByLoop = [Int32: Int32]()
		if !closuresOfTakenValues.isEmpty || !buildersOfFillPlaces.isEmpty, !body.isRoot {
			let built = Set(children.compactMap { declarations.graph.nodes[$0.declaration].property })
			for (position, dependency) in instantiable.dependencies.enumerated() where dependency.isInstantiated && !built.contains(dependency.property) {
				let builder = body.isBuiltInFill ? buildersOfFillPlaces[dependency.property].map { body.isSendable ? $0.sendable : $0.plain } : nil
				guard let closure = builder ?? closuresOfTakenValues[dependency.property].map({ body.isSendable ? $0.sendable : $0.plain }) else { continue }
				bound.insert(dependency.property)
				let spot = body.items.count
				body.items.append(TypeBody.Item(property: dependency.property, kind: .evaluated(of: closure, read: Int32(body.reads.count), isBuilder: builder != nil), dependency: Int32(position), loop: -1))
				body.reads.append(read(closure, onlyIfAvailable: false, at: spot, for: Int32(position)))
			}
		}
		for child in children where child.filledHole == nil {
			let node = declarations.graph.nodes[child.declaration]
			if node.key.leaf == .none {
				body.fulfillers.formUnion(TypeFactsImports.fulfillers(of: node, buildingMock: declarations.forMockGeneration))
			}
			guard let property = node.property, bound.insert(property).inserted else { continue }
			// A mock root builds what types beneath it receive too, which is no dependency of its own type.
			let bindsForOthers = declarations.forMockGeneration && body.isRoot
			var labeled = dependencyByLabel[property.label]
			if bindsForOthers, let position = labeled, instantiable.dependencies[Int(position)].property != property, propertiesOfChildren.contains(instantiable.dependencies[Int(position)].property) {
				labeled = nil
			}
			guard let dependency = labeled ?? (bindsForOthers ? Int32(instantiable.dependencies.count) : nil) else { continue }
			let spot = Int32(body.items.count)
			var loop = child.loop
			if loop >= 0 {
				loop = firstMemberByLoop[loop] ?? spot
				firstMemberByLoop[child.loop] = loop
			}
			switch node.key.leaf {
			case .hole:
				// Beneath a root of an app, a hole is a property instantiated only if available that no type fulfills, which
				// the root's tree binds to `nil` (`DependencyTreeGenerator.unavailableDependency(_:)`). In a library's own tree
				// it is an open place, held by a level of the library.
				let holeType = SeamSignature.HoleType(instantiatedType: instantiable.dependencies[Int(dependency)].asInstantiatedType.spelledCanonically, builtType: property.typeDescription.builtTypeOfWrapper.spelledCanonically)
				// A mock binds a place inside a fill to `nil` where no way into the fill hands its level.
				let isLeftOut = declarations.forMockGeneration && body.isBuiltInFill && instantiable.dependencies[Int(dependency)].isInstantiatedOnlyIfAvailable && body.library.flatMap { libraries[$0] }?.handsLevelInFill(to: instantiable.concreteInstantiable, of: holeType) == false
				if !isLeftOut, let use = levelUse(ofMemberFor: property.label, returning: nil, isInSendableFunction: property.propertyType.isSendable, holeType: holeType, at: spot, for: dependency, in: &body) {
					body.items.append(TypeBody.Item(property: property, kind: .place(use: Int32(body.levelUses.count)), dependency: dependency, loop: loop))
					body.levelUses.append(use)
				} else {
					body.items.append(TypeBody.Item(property: property, kind: .unavailable, dependency: dependency, loop: -1))
				}
			case .alias:
				guard let fulfilling = node.alias?.fulfillingProperty, let reference = references[property] else { continue }
				body.items.append(TypeBody.Item(property: property, kind: .alias(of: fulfilling, read: Int32(body.reads.count), isErased: node.key.erasedToConcreteExistential, reference: reference), dependency: dependency, loop: loop))
				body.reads.append(read(fulfilling, onlyIfAvailable: node.isOnlyIfAvailableAlias, at: Int(spot), for: dependency))
			case .none where node.scope.isUnavailableDependency && declarations.forMockGeneration && body.isRoot:
				// The root itself binds it, from its overrides.
				continue
			case .none where node.scope.isUnavailableDependency && declarations.forMockGeneration:
				// The root's overrides may hold what nothing builds.
				body.declaresUnprovidedValue = true
				body.items.append(TypeBody.Item(property: property, kind: .alias(of: property, read: Int32(body.reads.count), isErased: false, reference: nil), dependency: dependency, loop: -1))
				body.reads.append(read(property, onlyIfAvailable: true, isUnprovided: true, isInSendableFunction: body.isSendable, at: Int(spot), for: dependency))
			case .none where node.scope.isUnavailableDependency:
				body.items.append(TypeBody.Item(property: property, kind: .unavailable, dependency: dependency, loop: -1))
			case .none:
				let called = self.index(of: child.declaration, in: declarations, isSendable: body.isSendable || property.propertyType.isSendable, isRoot: false, isBuiltInFill: body.isBuiltInFill, library: self.library(body.library, handing: child.declaration), pending: &pending)
				var item = TypeBody.Item(property: property, kind: .built(body: Int32(called), call: Int32(body.calls.count), isErased: node.key.erasedToConcreteExistential && bodies[called].mockConstruction.builtAs == nil), dependency: dependency, loop: loop)
				// A place is handed what the mock builds for the types beneath it as the value it always is.
				item.isNeverNil = bindsForOthers && body.library != nil && labeled == nil
				body.items.append(item)
				body.calls.append(TypeBody.Call(spot: spot, body: Int32(called), isInLoopWithSendableWay: waysToPlaces?.isInLoopWithSendableWay(from: declaration, to: child.declaration) == true))
				body.erasedInstantiatorMismatch = body.erasedInstantiatorMismatch ?? ErasedInstantiatorForwardedPropertiesMismatchError(
					property: property,
					declarationLocation: instantiable.dependencies.first(where: { $0.property == property })?.declarationLocation,
					parent: instantiable.concreteInstantiable,
					builtInstantiable: node.scope.instantiable,
					declaringModuleNames: [],
					declaredTypeNames: declaredTypeNames,
				)
			}
		}
		if declarations.forMockGeneration, body.library != nil {
			let positions = body.placesOfChildren.isEmpty
				? Dictionary(declarations.children(of: declaration).enumerated().compactMap { position, child in declarations.graph.nodes[child.declaration].property.map { ($0, position) } }, uniquingKeysWith: { first, _ in first })
				: body.placesOfChildren.mapValues { Int($0.inlinePosition) }
			body.reorderedCalls = body.calls.indices.sorted { [body] in
				positions[body.items[Int(body.calls[$0].spot)].property, default: 0] < positions[body.items[Int(body.calls[$1].spot)].property, default: 0]
			}
		}
		var lastMemberByLoop = [Int32: Int]()
		for (spot, item) in body.items.enumerated() where item.loop >= 0 {
			if let last = lastMemberByLoop.updateValue(spot, forKey: item.loop) {
				body.items[last].nextInLoop = Int32(spot)
			}
		}
		if !body.isRoot {
			try readInitializerArguments(of: &body, binding: bound, forMockGeneration: declarations.forMockGeneration)
		}
		GenerationWork.record(1 + body.items.count + body.reads.count, by: .bindingTypeBodies)
		bodies[index] = body
	}

	/// The children of `declaration` in the order `body` builds them: the declarations' own, or, for a mock root, that of its
	/// world.
	private static func children(of declaration: Int, boundBy body: TypeBody, in declarations: TypeFactsModuleDeclarations) -> [TypeFactsModuleDeclarations.Child] {
		let children = declarations.children(of: declaration)
		guard !body.placesOfChildren.isEmpty else { return children }
		return children.map { child in
			(child: child, place: declarations.graph.nodes[child.declaration].property.flatMap { body.placesOfChildren[$0] } ?? TypeBody.ChildPlace(position: children.count, loop: -1, inlinePosition: Int32(children.count)))
		}
		.enumerated()
		.sorted { ($0.element.place.position, $0.offset) < ($1.element.place.position, $1.offset) }
		.map { TypeFactsModuleDeclarations.Child(declaration: $0.element.child.declaration, loop: $0.element.place.loop, filledHole: $0.element.child.filledHole) }
	}

	/// Reads what the initializer of `body`'s type is handed from above, and spells the rest of its arguments.
	private mutating func readInitializerArguments(of body: inout TypeBody, binding bound: Set<Property> = [], forMockGeneration: Bool = false) throws {
		let instantiable = body.scope.instantiable
		guard let initializer = body.constructionFunction else { return }
		var dependencyByLabel = [String: Int32]()
		for (position, dependency) in instantiable.dependencies.enumerated() {
			dependencyByLabel[dependency.property.label] = Int32(position)
		}
		let arguments: [(argument: CallArgument, dependency: Dependency?)] = if forMockGeneration {
			initializer.createMockArguments(given: instantiable.dependencies)
		} else {
			try initializer.createInitializerArguments(given: instantiable.dependencies).map { (argument: $0.argument, dependency: $0.dependency) }
		}
		for (argument, dependency) in arguments {
			guard let dependency else {
				body.arguments.append(.bound(label: argument.label.spelledAsArgumentLabel, value: argument.source.spelled))
				continue
			}
			// What a mock's types instantiate and nothing in the module can build, the mock takes.
			let onlyIfAvailable: Bool? = switch dependency.source {
			case let .received(onlyIfAvailable):
				onlyIfAvailable
			case .instantiated:
				forMockGeneration && !bound.contains(dependency.property) ? false : nil
			case .aliased, .forwarded:
				nil
			}
			guard let onlyIfAvailable, let position = dependencyByLabel[dependency.property.label] else {
				body.arguments.append(.bound(label: argument.label.spelledAsArgumentLabel, value: argument.source.spelled))
				continue
			}
			body.arguments.append(.read(label: argument.label.spelledAsArgumentLabel, read: Int32(body.reads.count)))
			body.reads.append(read(dependency.property, onlyIfAvailable: onlyIfAvailable, at: body.items.count, for: position))
		}
	}

	/// Binds a call of another module's library type, or of its public mock: one item for each builder the call passes, in
	/// place order, which calls the function of the builder's level, then the parameters of the tier the call reaches, read
	/// from above.
	private mutating func bindLibraryCall(_ index: Int, as declaration: Int, in declarations: TypeFactsModuleDeclarations, pending: inout [(body: Int, declaration: Int)]) throws {
		var body = bodies[index]
		// Only a scope that makes a call is a call's body (`index(of:in:isSendable:isRoot:isBuiltInFill:boundByRoot:library:pending:)`).
		guard let calledBuilders = body.scope.calledBuilders else { return }
		var places = placesOfCall(of: calledBuilders, at: declaration, in: declarations)
		let labelsPassedOn = Set(body.scope.publicMockCall.map(\.passedUpBuilders)?.map(\.label) ?? calledBuilders.builders.filter { !places.filledHoleTypes.contains($0.enumKey.holeType) }.map(\.label))
		// A builder of places this module fills with nothing, which an internal mock takes, is read from above.
		let labelsPassedUp = body.library == nil && body.scope.publicMockCall != nil ? labelsPassedOn.intersection(body.scope.instantiable.dependencies.map(\.property.label)) : []
		if places.groupByLevel[body.library] == nil {
			// The library's own caller is handed the levels of what this module fills with nothing, and `mock()` those it takes.
			let builders = places.builders.filter { !labelsPassedUp.contains($0.label) && (body.library == nil || !labelsPassedOn.contains($0.label)) }
			places.groupByLevel[body.library] = try groupLevels(of: builders, passedBy: calledBuilders, at: declaration, in: declarations, library: body.library, places: places)
			placesByCall[declaration] = places
		}
		var spotByLabel = [String: Int32]()
		for builder in places.builders where !labelsPassedUp.contains(builder.label) {
			spotByLabel[builder.label] = Int32(body.items.count)
			if let library = body.library, labelsPassedOn.contains(builder.label) {
				// What this module fills with nothing, the library's own caller is handed the level of.
				let spot = Int32(body.items.count)
				body.items.append(TypeBody.Item(property: Self.memberProperty(label: builder.label, forming: builder.enumKey), kind: .place(use: Int32(body.levelUses.count)), dependency: spot, loop: -1))
				let forwarded = builder.enumKey.isSendable ? body.forwarded.map { $0.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: body.scope.typesDeclaredEscaping) } : []
				body.levelUses.append(TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [builder.enumKey], forwarded: forwarded), of: library), callsWithForwarded: !forwarded.isEmpty, spot: spot))
				continue
			}
			let level = self.index(ofLevel: LibraryLevel(key: builder.enumKey, takesPlaceBuilder: false), inCall: declaration, in: declarations, isSendable: body.isSendable || builder.enumKey.isSendable, library: body.library, pending: &pending)
			let spot = Int32(body.items.count)
			body.items.append(TypeBody.Item(property: Self.memberProperty(label: builder.label, forming: builder.enumKey), kind: .built(body: Int32(level), call: Int32(body.calls.count), isErased: false), dependency: spot, loop: -1))
			body.calls.append(TypeBody.Call(spot: spot, body: Int32(level)))
		}
		if let calledMock = body.scope.publicMockCall == nil ? nil : body.scope.instantiable.mockInitializer {
			readArguments(of: calledMock, enumKeyByLabel: Dictionary(calledBuilders.builders.map { ($0.label, $0.enumKey) }, uniquingKeysWith: { first, _ in first }), spotByLabel: spotByLabel, labelsPassedUp: labelsPassedUp, in: &body)
		} else {
			try readInitializerArguments(of: &body)
			// Each builder is an item, in place order, which is not the initializer's.
			for builder in calledBuilders.builders {
				guard let spot = spotByLabel[builder.label] else { continue }
				body.builderArguments.append(TypeBody.BuilderArgument(position: body.arguments.count + body.builderArguments.count, label: builder.generatedOnlyArgumentLabel, enumKey: builder.enumKey, spot: spot))
			}
		}
		let labelsTakenInSendableClosures = Set((body.scope.seamCall?.parameters ?? []).filter { $0.deferral == .deferred(isSendable: true) }.map(\.property.label))
		for read in body.reads.indices where labelsTakenInSendableClosures.contains(values[Int(body.reads[read].value)].property.label) {
			body.reads[read].isInSendableClosure = true
		}
		if body.constructsActor {
			let labelsTakenInPlainClosures = Set((body.scope.seamCall?.parameters ?? []).filter { $0.deferral == .deferred(isSendable: false) }.map(\.property.label))
			for read in body.reads.indices where labelsTakenInPlainClosures.contains(values[Int(body.reads[read].value)].property.label) {
				body.reads[read].isInClosureSentToActor = true
			}
		}
		GenerationWork.record(1 + body.items.count + 2 * body.reads.count, by: .bindingTypeBodies)
		bodies[index] = body
	}

	/// Reads what the called tier of another module's public mock takes (`DependencyTreeGenerator.publicMockLeafInstantiable`):
	/// each value by its parameter's name, and each builder where the tier takes it.
	private mutating func readArguments(of calledMock: Initializer, enumKeyByLabel: [String: SeamSignature.ScopeEnum.Key], spotByLabel: [String: Int32], labelsPassedUp: Set<String>, in body: inout TypeBody) {
		let dependencies = body.scope.instantiable.dependencies
		let positionByLabel = Dictionary(dependencies.enumerated().map { ($1.property.label, $0) }, uniquingKeysWith: { first, _ in first })
		for argument in calledMock.arguments {
			if let spot = spotByLabel[argument.innerLabel], let enumKey = enumKeyByLabel[argument.innerLabel] {
				body.builderArguments.append(TypeBody.BuilderArgument(position: body.arguments.count + body.builderArguments.count, label: argument.label.spelledAsArgumentLabel, enumKey: enumKey, spot: spot))
			} else if let position = positionByLabel[argument.innerLabel] {
				let onlyIfAvailable = switch dependencies[position].source {
				case let .received(onlyIfAvailable): onlyIfAvailable
				case .instantiated, .aliased, .forwarded: false
				}
				if dependencies[position].source == .forwarded {
					body.arguments.append(.bound(label: argument.label.spelledAsArgumentLabel, value: argument.innerLabel.spelledAsIdentifier))
				} else {
					let label = argument.label.spelledAsArgumentLabel
					let read = Int32(body.reads.count)
					body.arguments.append(labelsPassedUp.contains(argument.innerLabel) ? .levelWithoutScope(label: label, read: read) : .read(label: label, read: read))
					body.reads.append(self.read(dependencies[position].property, onlyIfAvailable: onlyIfAvailable, at: body.items.count, for: Int32(position)))
				}
			}
		}
	}

	/// Binds a level of a library a call reaches: for each case of its enum, in order, the fill of the case's place, the
	/// level the case holds, or nothing, beside what the library hands at the case. The functions are called in place order
	/// (`casesInPlaceOrder(of:)`). What it reads of the call beside the
	/// level's facts (`LibraryLevelFacts`) is the declaration of each fill and the place it fills, which the facts name.
	private mutating func bindLevel(_ index: Int, _ level: LibraryLevel, ofCall declaration: Int, in declarations: TypeFactsModuleDeclarations, pending: inout [(body: Int, declaration: Int)]) {
		var body = bodies[index]
		guard let places = placesByCall[declaration], let scopeEnum = places.enumsByKey[level.key], groups.indices.contains(body.levelGroup), let facts = groups[body.levelGroup].facts.factsByLevel[level] else { return }
		var steps = 1 + level.levelsHeldAtPlaces.count
		var items = [TypeBody.Item?](repeating: nil, count: scopeEnum.cases.count)
		var members = [TypeBody.Member?](repeating: nil, count: scopeEnum.cases.count)
		for (rank, position) in (places.casesInPlaceOrder[level.key] ?? Array(scopeEnum.cases.indices)).enumerated() {
			let (enumCase, caseFacts) = (scopeEnum.cases[position], facts.cases[position])
			let spot = Int32(position)
			var place: SeamSignature.Hole?
			// What the member calls, each in the closure the one before it takes (`TypeBody.Call`).
			var called = [Int]()
			if caseFacts.fill != nil, let fill = places.fill(of: enumCase) {
				place = fill.hole
				// The level builds the fill's type, so the file imports what names it.
				body.fulfillers.formUnion(TypeFactsImports.fulfillers(of: declarations.graph.nodes[fill.declaration], buildingMock: declarations.forMockGeneration))
				called = [self.index(of: fill.declaration, in: declarations, isSendable: body.isSendable || fill.hole.property.propertyType.isSendable, isRoot: false, isBuiltInFill: declarations.forMockGeneration, library: library(body.library, handing: fill.declaration), pending: &pending)]
			}
			var isInSendableFunction = body.isSendable
			for held in Self.levelsHeld(by: enumCase, of: level, places: places, isInLibrarysOwnTree: body.library != nil) {
				called.append(self.index(ofLevel: held, inCall: declaration, in: declarations, isSendable: isInSendableFunction || held.key.isSendable, library: body.library, pending: &pending))
				isInSendableFunction = isInSendableFunction || places.levelsFilledInSendableFunctions.contains(held.key)
			}
			if level.takesPlaceBuilder {
				// What the places hold is the caller's.
				called.append(Int(body.placeBuilder))
			}
			steps += 1 + called.count + caseFacts.fields.count + caseFacts.labelsPassingWrappers.count + caseFacts.loopParameters.count
			members[position] = TypeBody.Member(
				fields: caseFacts.fields.map { field in
					field.memoType.map { Property(label: field.property.label, typeDescription: $0) } ?? field.property
				},
				handedWrappers: caseFacts.fields.map(\.handedWrapper),
				labelsPassingWrappers: caseFacts.labelsPassingWrappers,
				loopParameters: caseFacts.loopParameters,
				place: place,
			)
			let property = place?.property ?? Self.memberProperty(label: enumCase.name, forming: level.key)
			if let first = called.first {
				let firstCall = Int32(body.calls.count)
				// A fill of an erased place is wrapped in the place's type.
				items[position] = TypeBody.Item(property: property, kind: .built(body: Int32(first), call: firstCall, isErased: place?.erasedToConcreteExistential ?? false), dependency: Int32(rank), loop: -1)
				for (depth, index) in called.enumerated() {
					let placeBuilder = Int(bodies[index].placeBuilder)
					body.calls.append(TypeBody.Call(
						spot: spot,
						body: Int32(index),
						within: (0..<Int32(depth)).map { firstCall + $0 },
						handsSendableClosure: depth < called.count - 1 && placeBuilder >= 0 && bodies[placeBuilder].isSendable,
					))
				}
			} else {
				items[position] = TypeBody.Item(property: property, kind: .unavailable, dependency: Int32(rank), loop: -1)
			}
		}
		body.items = items.compactMap(\.self)
		body.members = members.compactMap(\.self)
		GenerationWork.record(steps, by: .bindingTypeBodies)
		bodies[index] = body
	}

	// MARK: Which calls share a level's function

	/// The group of each level the functions of `builders` form, which the call made at `declaration` passes: by the facts of
	/// the levels that lead back to one another, and of the groups they hold (`LibraryLevelGroup`). The work grows with the
	/// levels, the cases and the values the called type's file lists.
	private mutating func groupLevels(of builders: [SeamSignature.Builder], passedBy calledBuilders: CalledBuilders, at declaration: Int, in declarations: TypeFactsModuleDeclarations, library: TypeDescription?, places: CallPlaces) throws -> [LibraryLevel: Int] {
		var levels = builders.map { LibraryLevel(key: $0.enumKey, takesPlaceBuilder: false) }.uniqued()
		var indexByLevel = [LibraryLevel: Int]()
		for (index, level) in levels.enumerated() {
			indexByLevel[level] = index
		}
		var arrows = [Set<Int>]()
		var labelsHandedInLibrarysWrappers = Set<String>()
		let calledType = places.reach.calledType
		// A public mock builds `nil` at a place that its caller has nothing for.
		let isCallOfLibrary = declarations.graph.nodes[declaration].scope.seamCall != nil
		var steps = 0
		while arrows.count < levels.count {
			let level = levels[arrows.count]
			var held = Set<Int>()
			for enumCase in places.enumsByKey[level.key]?.cases ?? [] {
				// The first is enough, whichever a walk of the calls meets first: a place left unfilled because the module doesn't
				// list another keeps `nil`, so only a fault of SafeDI's leads here, which the message asks to be told of.
				if isCallOfLibrary, !level.takesPlaceBuilder, level.levelsHeldAtPlaces.isEmpty, isLeftUnfilled(enumCase, by: calledBuilders, places: places) {
					throw PlaceWithoutFillError(label: enumCase.name, library: declarations.graph.nodes[declaration].scope.instantiable)
				}
				for heldLevel in Self.levelsHeld(by: enumCase, of: level, places: places, isInLibrarysOwnTree: library != nil) {
					let index = indexByLevel[heldLevel] ?? levels.count
					if index == levels.count {
						indexByLevel[heldLevel] = index
						levels.append(heldLevel)
					}
					held.insert(index)
				}
				let fields = enumCase.values?.fields ?? []
				steps += 1 + fields.count
				labelsHandedInLibrarysWrappers.formUnion(fields.filter { Self.handedWrapper(of: $0, inCallOf: calledType) == .ofLibrarysValue }.map(\.property.label))
			}
			arrows.append(held)
		}
		let components = ScopeGenerator.stronglyConnectedComponents(of: arrows)
		var levelsByComponent = [[LibraryLevel]](repeating: [], count: components.count)
		for (index, component) in components.enumerated() {
			levelsByComponent[component].append(levels[index])
		}
		var groupByLevel = [LibraryLevel: Int]()
		// A component comes after each one it leads to.
		for levels in levelsByComponent where !levels.isEmpty {
			var factsByLevel = [LibraryLevel: LibraryLevelFacts]()
			for level in levels {
				factsByLevel[level] = facts(of: level, in: calledBuilders, library: library, places: places, labelsHandedInLibrarysWrappers: labelsHandedInLibrarysWrappers, groupByLevel: groupByLevel, declarations: declarations, steps: &steps)
			}
			let group = LibraryLevelGroup(factsByLevel: factsByLevel)
			let index = indexByGroup[group] ?? groups.count
			if index == groups.count {
				indexByGroup[group] = index
				groups.append((group, CallsOfLibraryLevelGroup(widest: places.reach, narrowest: places.reach)))
			} else {
				if places.reach.isWider(than: groups[index].calls.widest) {
					groups[index].calls.widest = places.reach
				}
				if places.reach.isNarrower(than: groups[index].calls.narrowest) {
					groups[index].calls.narrowest = places.reach
				}
			}
			for level in levels {
				groupByLevel[level] = index
			}
		}
		GenerationWork.record(steps, by: .comparingLibraryLevels)
		return groupByLevel
	}

	/// Whether `enumCase` is a place that nothing fills though the module holds a type for it: the member would hand the
	/// library `nil`, which is right only at a place the call holds and that no declaration the module reaches fulfills. Where
	/// a type on the way to an only-if-available place is in a module this one doesn't list, SafeDI can't follow the way, so the
	/// place stays empty and the app builds. A required place there is reported with the module to list
	/// (`validateRootsFillEveryHole`).
	private func isLeftUnfilled(_ enumCase: SeamSignature.ScopeEnum.Case, by calledBuilders: CalledBuilders, places: CallPlaces) -> Bool {
		guard !enumCase.placeSites.isEmpty, places.fill(of: enumCase) == nil else { return false }
		let holes = enumCase.placeSites.compactMap { calledBuilders.holeBySite[$0] }
		return holes.isEmpty || holes.contains { hole in
			DependencyTreeGenerator.fulfillingInstantiable(of: hole, in: instantiables) != nil && hole.typesToOwner.allSatisfy { declaration(of: $0) != nil }
		}
	}

	/// The declaration of `type`, which a library's file names, or `nil` where the module that declares it isn't listed. A type
	/// the library keeps to itself may have the name of one the module sees, and is then known by its module's name and its own.
	private func declaration(of type: SeamSignature.Hole.PathType) -> Instantiable? {
		let named = instantiables[type.type]
		guard let moduleName = type.moduleName, named?.moduleName != moduleName else { return named }
		return type.type.qualified(byModuleNamed: moduleName).flatMap { instantiables[$0] }
	}

	/// The facts of `level` as a call that passes `calledBuilders` reaches it. A level it holds that has no group yet leads back to it.
	private func facts(of level: LibraryLevel, in calledBuilders: CalledBuilders, library: TypeDescription?, places: CallPlaces, labelsHandedInLibrarysWrappers: Set<String>, groupByLevel: [LibraryLevel: Int], declarations: TypeFactsModuleDeclarations, steps: inout Int) -> LibraryLevelFacts? {
		guard let scopeEnum = places.enumsByKey[level.key] else { return nil }
		let calledType = places.reach.calledType
		let innermostHoleType = (level.levelsHeldAtPlaces.last ?? level.key).holeType
		return LibraryLevelFacts(
			enumType: scopeEnum.type,
			builtType: level.takesPlaceBuilder ? nil : places.builtTypeByHoleType[innermostHoleType] ?? innermostHoleType.builtType,
			isPlaceBuilderSendable: level.takesPlaceBuilder && places.levelsFilledInSendableFunctions.contains(level.key),
			cases: scopeEnum.cases.map { enumCase in
				let fields = enumCase.values?.fields ?? []
				var fill: LibraryLevelFacts.Fill?
				if !level.takesPlaceBuilder, level.levelsHeldAtPlaces.isEmpty, let filling = places.fill(of: enumCase) {
					fill = LibraryLevelFacts.Fill(
						record: ObjectIdentifier(declarations.graph.nodes[filling.declaration].scope.identity),
						property: filling.hole.property,
						isErased: filling.hole.erasedToConcreteExistential,
						ownerType: filling.hole.ownerType,
						isBuiltBySendableBuilder: filling.hole.enumPlace?.isBuiltBySendableBuilder == true,
						usesHandWrittenMock: declarations.forMockGeneration && Self.mockConstruction(of: filling.declaration, isBuiltInFill: true, in: declarations).usesHandWrittenMock,
						isHandedItsOwnLabel: filling.hole.fields.contains { $0.property.label == filling.hole.property.label },
						library: self.library(library, handing: filling.declaration),
					)
				}
				// Each place of the case is read once, whatever the number of its fields. What only the way to a place adds, and no
				// read of the module's asks for, is no fact of the level.
				var labelsPassingWrappers = Set<String>()
				var labelsTakingWrappers = Set<String>()
				var loopParameters = [TypeBody.LoopParameter]()
				let everyPlace = labelsHandedInLibrarysWrappers.isEmpty && labelsReadAsLazyWrappers.isEmpty ? [] : places.everyPlace(of: enumCase)
				for place in everyPlace {
					steps += place.fields.count
					for field in place.fields {
						if labelsHandedInLibrarysWrappers.contains(field.property.label) {
							if Self.passesWrappers(field, ofPlaceIn: level.key, inCallOf: calledType) {
								labelsPassingWrappers.insert(field.property.label)
							} else {
								labelsTakingWrappers.insert(field.property.label)
							}
						}
						if let takingType = field.parameterTakingType, labelsReadAsLazyWrappers.contains(field.property.label) {
							steps += place.typesToOwner.count
							let parameter = TypeBody.LoopParameter(property: field.property, takingType: declaration(of: takingType, onTheWayTo: place)?.concreteInstantiable ?? takingType)
							if !loopParameters.contains(parameter) {
								loopParameters.append(parameter)
							}
						}
					}
				}
				return LibraryLevelFacts.Case(
					name: enumCase.name,
					memberValuesTypeName: scopeEnum.takesValuesPositionally ? nil : enumCase.memberValuesTypeName,
					isLetChildOfCarrier: enumCase.isLetChildOfCarrier(inSendableEnum: level.key.isSendable),
					isHeldInInstantiator: enumCase.isHeldInInstantiator,
					carrierUse: calledBuilders.carrierUse(ofEnum: scopeEnum, fields: fields),
					fields: fields.map { field in
						LibraryLevelFacts.Field(property: field.property, memoType: field.memoType, handedWrapper: Self.handedWrapper(of: field, inCallOf: calledType))
					},
					labelsPassingWrappers: labelsPassingWrappers.subtracting(labelsTakingWrappers),
					loopParameters: loopParameters,
					fill: fill,
					held: Self.levelsHeld(by: enumCase, of: level, places: places, isInLibrarysOwnTree: library != nil).map { held in
						groupByLevel[held].map { .inOtherGroup($0, held) } ?? .inGroup(held)
					},
				)
			},
		)
	}

	/// Whose value the lazy wrapper is made around that a library hands as `field`, or `nil` where it hands the value itself.
	private static func handedWrapper(of field: SeamSignature.Hole.Field, inCallOf calledType: TypeDescription) -> TypeBody.HandedWrapper? {
		field.memoType == nil ? nil : field.seamParameterOrigin.map { $0.seamType == calledType ? .ofCallersValue : .ofLibrarysValue }
	}

	/// The labels some type of `declarations` receives as a lazy wrapper: a look at each dependency of each declaration, once
	/// for the module.
	private static func labelsReadAsLazyWrappers(in declarations: TypeFactsModuleDeclarations) -> Set<String> {
		var labels = Set<String>()
		for node in declarations.graph.nodes {
			for dependency in node.scope.instantiable.dependencies {
				switch dependency.source {
				case .received where dependency.property.propertyType.isLazilyInstantiated:
					labels.insert(dependency.property.label)
				case let .aliased(fulfillingProperty, _, _) where fulfillingProperty.propertyType.isLazilyInstantiated:
					labels.insert(fulfillingProperty.label)
				case .received, .aliased, .instantiated, .forwarded:
					break
				}
			}
		}
		return labels
	}

	/// Has each level read what its facts leave out through the call that reaches the most levels, whichever call its body was
	/// bound from: the order of the levels around it, the names spelled `@escaping`, how its result is spelled, and where what
	/// it hands is declared. What names its function is read through the call that reaches the fewest. One step for each value
	/// handed at each case of a level, and for each value in reach of each of the case's places.
	private mutating func readLevelsThroughWidestCalls(in declarations: TypeFactsModuleDeclarations) {
		var firstPositionByCall = [Int: Int32]()
		var positions = Int32(0)
		for reach in placesByCall.values.map(\.reach).sorted(by: { $0.isWider(than: $1) }) {
			firstPositionByCall[reach.declaration] = positions
			positions += Int32(reach.levelCount)
		}
		var steps = 0
		for index in bodies.indices {
			guard case let .level(key) = bodies[index].kind, groups.indices.contains(bodies[index].levelGroup) else { continue }
			let calls = groups[bodies[index].levelGroup].calls
			guard let places = placesByCall[calls.widest.declaration], let scopeEnum = places.enumsByKey[key] else { continue }
			bodies[index].scope = declarations.graph.nodes[calls.widest.declaration].scope
			if bodies[index].placeBuilder >= 0 {
				bodies[Int(bodies[index].placeBuilder)].scope = bodies[index].scope
			}
			bodies[index].namingType = calls.narrowest.calledType
			// Two calls can spell one type with and without `any`, which the facts read as equal. So the function's name and its
			// result follow these calls' spellings, not that of the call the body was bound from, which the roots' names decide.
			bodies[index].kind = .level(placesByCall[calls.narrowest.declaration]?.enumsByKey[key]?.key ?? key)
			let levelsHeldAtPlaces = bodies[index].levelsHeldAtPlaces
			let innermostHoleType = (levelsHeldAtPlaces.last.flatMap { places.enumsByKey[$0]?.key } ?? scopeEnum.key).holeType
			let builtType = bodies[index].placeBuilder >= 0
				? .simple(name: ReservedName.levelBuiltTypeName, generics: [])
				: places.builtTypeByHoleType[innermostHoleType] ?? innermostHoleType.builtType
			bodies[index].carrierType = ReservedName.levelType(ofEnum: scopeEnum.type, built: levelsHeldAtPlaces.reversed().reduce(builtType) { built, key in
				places.enumsByKey[key].map { ReservedName.levelType(ofEnum: $0.type, built: built) } ?? built
			})
			bodies[index].levelPosition = (firstPositionByCall[calls.widest.declaration] ?? 0) + (places.positionByLevel[key] ?? -1)
			for (member, enumCase) in scopeEnum.cases.enumerated() where member < bodies[index].members.count {
				bodies[index].members[member].declarationsOfFields = Self.declarations(of: enumCase.values?.fields ?? [], above: places.everyPlace(of: enumCase), steps: &steps)
			}
		}
		GenerationWork.record(steps, by: .bindingTypeBodies)
	}

	/// Where each of `handed` is declared (`TypeBody.Member.declarationsOfFields`).
	private static func declarations(of handed: [SeamSignature.Hole.Field], above places: [SeamSignature.Hole], steps: inout Int) -> [[TypeBody.FieldDeclaration]] {
		var declarationsByLabel = [String: [TypeBody.FieldDeclaration]]()
		var seen = Set<TypeBody.FieldDeclaration>()
		steps += handed.count
		for place in places {
			steps += place.fields.count
			for field in place.fields {
				let declaration = TypeBody.FieldDeclaration(declaringType: field.declaringType, declarationLocation: field.declarationLocation)
				if seen.insert(declaration).inserted {
					declarationsByLabel[field.property.label, default: []].append(declaration)
				}
			}
		}
		return handed.map { field in
			let first = TypeBody.FieldDeclaration(declaringType: field.declaringType, declarationLocation: field.declarationLocation)
			return [first] + (declarationsByLabel[field.property.label] ?? []).filter { $0 != first }
		}
	}

	/// The places of the library call `declaration`, found the first time they are asked for.
	private mutating func placesOfCall(of calledBuilders: CalledBuilders, at declaration: Int, in declarations: TypeFactsModuleDeclarations) -> CallPlaces {
		if let places = placesByCall[declaration] {
			return places
		} else {
			let places = places(of: calledBuilders, at: declaration, in: declarations)
			placesByCall[declaration] = places
			return places
		}
	}

	/// What the levels of a call that passes `calledBuilders`, made at `declaration`, read of it: its enums, and the fill of
	/// each case it fills.
	private mutating func places(of calledBuilders: CalledBuilders, at declaration: Int, in declarations: TypeFactsModuleDeclarations) -> CallPlaces {
		var fillsBySite = [SeamSignature.Hole.Site: (declaration: Int, hole: SeamSignature.Hole)]()
		for child in declarations.children(of: declaration) {
			// What the module fills with nothing, the call holds, or hands on to the library's own caller.
			if let hole = child.filledHole, !declarations.graph.nodes[child.declaration].scope.isUnavailableDependency {
				fillsBySite[hole.site] = (child.declaration, hole)
			}
		}
		var builtTypeByHoleType = [SeamSignature.HoleType: TypeDescription]()
		for builder in calledBuilders.builders where builtTypeByHoleType[builder.enumKey.holeType] == nil {
			builtTypeByHoleType[builder.enumKey.holeType] = builder.parameterType.genericArgumentsOfThisAndEnclosingTypes.last ?? builder.enumKey.holeType.builtType
		}
		var positionByLevel = [SeamSignature.ScopeEnum.Key: Int32]()
		let builders = buildersInPlaceOrder(of: calledBuilders)
		let casesInPlaceOrder = casesInPlaceOrder(of: calledBuilders)
		var toVisit = Array(builders.map(\.enumKey).reversed())
		while let level = toVisit.popLast() {
			if positionByLevel[level] == nil {
				positionByLevel[level] = Int32(positionByLevel.count)
				let cases = calledBuilders.enumsByKey[level]?.cases ?? []
				toVisit += (casesInPlaceOrder[level] ?? Array(cases.indices)).flatMap { cases[$0].levelsHeld }.reversed()
			}
		}
		return CallPlaces(
			builders: builders,
			enumsByKey: calledBuilders.enumsByKey,
			fillsBySite: fillsBySite,
			filledHoleTypes: Set(fillsBySite.values.map(\.hole.holeType)),
			holeTypesLeadingToOpenPlaces: Set(fillsBySite.values.filter { waysToPlaces?.leadsToPlace[$0.declaration] == true }.map(\.hole.holeType)),
			builtTypeByHoleType: builtTypeByHoleType,
			casesInPlaceOrder: casesInPlaceOrder,
			positionByLevel: positionByLevel,
			levelsFilledInSendableFunctions: Self.levelsFilledInSendableFunctions(among: calledBuilders.scopeEnums),
			reach: LibraryCallReach(levelCount: positionByLevel.count, calledType: declarations.graph.nodes[declaration].scope.instantiable.concreteInstantiable, declaration: declaration, position: positionsAsFirstReached[declaration]),
		)
	}

	/// The builders of a call, each hole type's where the library's tree first holds a place of it: by the path to that
	/// place, whose steps part at two properties of one type, in the order the type declares them. The signature lists the
	/// builders by label, which spells the hole type, so what follows the order of a call's items (which function takes the
	/// plain name, the order of the functions and of what each takes) would change with how the library's types are named.
	/// Builders of one hole type keep the signature's order: their labels differ by a suffix that names no type. One step for
	/// each hole type and each property on the way to its first place.
	private mutating func buildersInPlaceOrder(of calledBuilders: CalledBuilders) -> [SeamSignature.Builder] {
		guard calledBuilders.builders.count > 1 else { return calledBuilders.builders }
		var firstPathByHoleType = [SeamSignature.HoleType: [Int]]()
		var steps = 0
		for hole in calledBuilders.holes where firstPathByHoleType[hole.holeType] == nil {
			let path = pathAsDeclared(to: hole)
			steps += path.count
			firstPathByHoleType[hole.holeType] = path
		}
		GenerationWork.record(steps, by: .bindingTypeBodies)
		return calledBuilders.builders.enumerated()
			.map { position, builder in (path: firstPathByHoleType[builder.enumKey.holeType] ?? [], position: position, builder: builder) }
			.sorted { first, second in
				first.path == second.path ? first.position < second.position : first.path.lexicographicallyPrecedes(second.path)
			}
			.map(\.builder)
	}

	/// The order of the cases of each enum with several cases of filled calls (`SeamSignature.ScopeEnum.Case.Kind.fill`). An
	/// enum lists its cases as the type it describes declares their properties, but those of one property, one for each
	/// builder of the call that is filled, by the builder's label, which spells the hole type. What follows the order a level
	/// calls its functions in (which place names a function that several reach, and which of two functions takes the plain
	/// name) would change with how the library's types are named. So each run of such cases is ordered by the path to the
	/// first place each leads to, as the builders are (`buildersInPlaceOrder(of:)`). The library's file lists each place on
	/// one route, which can lead through another call that fills the same builder with the same type, or reach that type with
	/// no call between: the case has that route's path. The work grows with the routes the file lists, and only where some
	/// enum has such cases.
	private mutating func casesInPlaceOrder(of calledBuilders: CalledBuilders) -> [SeamSignature.ScopeEnum.Key: [Int]] {
		var fillCases = [SeamSignature.ScopeEnum.Key: [Int]]()
		for scopeEnum in calledBuilders.scopeEnums {
			let positions = scopeEnum.cases.indices.filter { scopeEnum.cases[$0].isFillOfCall }
			if positions.count > 1 {
				fillCases[scopeEnum.key] = positions
			}
		}
		guard !fillCases.isEmpty else { return [:] }
		var steps = 0
		var positionByName = [SeamSignature.ScopeEnum.Key: [String: Int]]()
		// The first path through each level, and through a fill of each builder that leads to each level.
		var firstPathByLevel = [SeamSignature.ScopeEnum.Key: [Int]]()
		var firstPathByLevelByFilledBuilder = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key: [Int]]]()
		func first(_ path: [Int], _ known: [Int]?) -> [Int] {
			known.map { path.lexicographicallyPrecedes($0) ? path : $0 } ?? path
		}
		for hole in calledBuilders.holes {
			let path = pathAsDeclared(to: hole)
			steps += path.count
			var key: SeamSignature.ScopeEnum.Key? = SeamSignature.ScopeEnum.rootKey(of: hole)
			for step in hole.enumPlace?.route ?? [] {
				steps += 1
				guard let level = key, let cases = calledBuilders.enumsByKey[level]?.cases else { break }
				if positionByName[level] == nil {
					steps += cases.count
					positionByName[level] = Dictionary(cases.enumerated().map { ($1.name, $0) }, uniquingKeysWith: { first, _ in first })
				}
				guard let position = positionByName[level]?[step.caseName] else { break }
				key = SeamSignature.ScopeEnum.heldKey(of: cases[position])
				if let key {
					firstPathByLevel[key] = first(path, firstPathByLevel[key])
				}
				if case let .fill(filledBuilder, _, filledLevel, _, _) = cases[position].kind {
					firstPathByLevelByFilledBuilder[filledBuilder, default: [:]][filledLevel] = first(path, firstPathByLevelByFilledBuilder[filledBuilder]?[filledLevel])
				}
			}
		}
		GenerationWork.record(steps, by: .bindingTypeBodies)
		return fillCases.reduce(into: [:]) { order, entry in
			let cases = calledBuilders.enumsByKey[entry.key]?.cases ?? []
			var paths = [Int: [Int]]()
			for position in entry.value {
				if case let .fill(filledBuilder, _, filledLevel, _, _) = cases[position].kind {
					paths[position] = firstPathByLevelByFilledBuilder[filledBuilder]?[filledLevel] ?? firstPathByLevel[filledLevel]
				}
			}
			let sorted = entry.value.sorted { first, second in
				let (firstPath, secondPath) = (paths[first] ?? [], paths[second] ?? [])
				return firstPath == secondPath ? first < second : firstPath.lexicographicallyPrecedes(secondPath)
			}
			var positions = Array(cases.indices)
			for (position, sorted) in zip(entry.value, sorted) {
				positions[position] = sorted
			}
			order[entry.key] = positions
		}
	}

	/// The position of each of the module's declarations as a walk from its roots first reaches it, the roots in the order
	/// their files declare them, each declaration's children in the order it builds them, and the fills of a library's call by
	/// the nearest place each fills, equally near ones in the order the library's types declare them. The declarations
	/// themselves are numbered from the roots in the order of their names, and a signature lists its places by label. One
	/// step for each declaration, each edge and each property on the way to the nearest places, so the places a library passes
	/// up through many others cost one step each. A look at each place a called library's file lists is counted with the
	/// comparing of the levels it lists.
	private mutating func positionsAsFirstReached(in declarations: TypeFactsModuleDeclarations) -> [Int] {
		var positions = [Int](repeating: declarations.graph.nodes.count, count: declarations.graph.nodes.count)
		var reachedCount = 0
		var steps = 0
		var placesListed = 0
		var pending = declarations.roots.enumerated().sorted { first, second in
			let (location, otherLocation) = (declarations.graph.nodes[first.element].scope.instantiable.declarationLocation, declarations.graph.nodes[second.element].scope.instantiable.declarationLocation)
			return location == otherLocation ? first.offset < second.offset : Dependency.DeclarationLocation.precedesInSourceOrder(location, otherLocation)
		}.reversed().map(\.element)
		while let declaration = pending.popLast() {
			steps += 1
			guard positions[declaration] == declarations.graph.nodes.count else { continue }
			positions[declaration] = reachedCount
			reachedCount += 1
			let children = declarations.children(of: declaration)
			let places = children.enumerated().compactMap { offset, child in
				child.filledHole.map { (hole: $0, distance: $0.passedUpRoute.count + $0.declaredSitePath.count, offset: offset, declaration: child.declaration) }
			}
			let nearestDistances = places.reduce(into: [Int: Int]()) { $0[$1.declaration] = min($0[$1.declaration, default: $1.distance], $1.distance) }
			let fills = places.filter { nearestDistances[$0.declaration] == $0.distance }
				.map { (path: pathAsDeclared(to: $0.hole), offset: $0.offset, declaration: $0.declaration) }
				.sorted { first, second in
					if first.path.count != second.path.count {
						first.path.count < second.path.count
					} else if first.path != second.path {
						first.path.lexicographicallyPrecedes(second.path)
					} else {
						first.offset < second.offset
					}
				}
			steps += fills.reduce(children.count - places.count) { $0 + $1.path.count }
			placesListed += places.count
			pending += (children.filter { $0.filledHole == nil }.map(\.declaration) + fills.map(\.declaration)).reversed()
		}
		GenerationWork.record(steps, by: .bindingTypeBodies)
		GenerationWork.record(placesListed, by: .comparingLibraryLevels)
		return positions
	}

	/// Where each type on the way to `hole` declares the next among its dependencies, from the library's type to the place.
	private mutating func pathAsDeclared(to hole: SeamSignature.Hole) -> [Int] {
		// Two libraries may each keep a type of one name on the way, so the types are matched in their order.
		var typesAhead = hole.typesToOwner[...]
		return (hole.passedUpRoute + hole.declaredSitePath).map { declared -> Int in
			guard let declaringType = declared.declaringType else { return 0 }
			guard let index = typesAhead.firstIndex(where: { $0.type == declaringType }) else {
				return positionAsDeclared(declared.property, by: SeamSignature.Hole.PathType(type: declaringType, moduleName: nil))
			}
			typesAhead = typesAhead[index...]
			return positionAsDeclared(declared.property, by: typesAhead[index])
		}
	}

	/// Where `type` declares `property` among its dependencies: a location says so only in the type's own module.
	private mutating func positionAsDeclared(_ property: Property, by type: SeamSignature.Hole.PathType) -> Int {
		if let positions = positionsByLabelAndType[type] {
			return positions[property.label] ?? positions.count
		} else {
			let positions = Dictionary((declaration(of: type)?.dependencies ?? []).enumerated().map { ($1.property.label, $0) }, uniquingKeysWith: { first, _ in first })
			positionsByLabelAndType[type] = positions
			return positions[property.label] ?? positions.count
		}
	}

	/// The declaration of `type`, which a library's file names on the way to `hole`. The called type itself isn't on the way,
	/// and has one name in every module.
	private func declaration(of type: TypeDescription, onTheWayTo hole: SeamSignature.Hole) -> Instantiable? {
		declaration(of: hole.typesToOwner.first { $0.type == type } ?? SeamSignature.Hole.PathType(type: type, moduleName: nil))
	}

	/// The levels `enumCase` of `level` leads to, the outermost first, each as its function is called: the places of a level of
	/// a library the called library calls hold the level after it, or what the caller of `level` builds.
	///
	/// In a library's own tree (`isInLibrarysOwnTree`), where some fill beneath leads to an open place, the first level's
	/// function builds the levels after it itself (`LibraryLevel.levelsHeldAtPlaces`), unless one of them holds itself.
	private static func levelsHeld(by enumCase: SeamSignature.ScopeEnum.Case, of level: LibraryLevel, places: CallPlaces, isInLibrarysOwnTree: Bool) -> [LibraryLevel] {
		let held = enumCase.levelsHeld
		guard let first = held.first else {
			// The places of the level hold the first of the levels it is formed with.
			return level.levelsHeldAtPlaces.first.map { [LibraryLevel(key: $0, takesPlaceBuilder: false, levelsHeldAtPlaces: Array(level.levelsHeldAtPlaces.dropFirst()))] } ?? []
		}
		let levelsHeldAtPlaces = held.dropFirst() + level.levelsHeldAtPlaces
		if isInLibrarysOwnTree, !level.takesPlaceBuilder, let innermost = levelsHeldAtPlaces.last, Set([first] + levelsHeldAtPlaces).count == 1 + levelsHeldAtPlaces.count, places.holeTypesLeadingToOpenPlaces.contains(innermost.holeType) {
			return [LibraryLevel(key: first, takesPlaceBuilder: false, levelsHeldAtPlaces: Array(levelsHeldAtPlaces))]
		} else {
			return held.enumerated().map { LibraryLevel(key: $1, takesPlaceBuilder: level.takesPlaceBuilder || $0 < held.count - 1) }
		}
	}

	/// The levels among `scopeEnums` that are `Sendable`, and each whose cases hold one of those, directly or through others.
	private static func levelsFilledInSendableFunctions(among scopeEnums: [SeamSignature.ScopeEnum]) -> Set<SeamSignature.ScopeEnum.Key> {
		var holdersByLevel = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key]]()
		for scopeEnum in scopeEnums {
			for enumCase in scopeEnum.cases {
				for level in enumCase.levelsHeld {
					holdersByLevel[level, default: []].append(scopeEnum.key)
				}
			}
		}
		var toVisit = scopeEnums.map(\.key).filter(\.isSendable)
		var levels = Set<SeamSignature.ScopeEnum.Key>()
		while let level = toVisit.popLast() {
			if levels.insert(level).inserted {
				toVisit += holdersByLevel[level] ?? []
			}
		}
		return levels
	}

	/// The item a level's function, or a call's, binds for a member or a builder of `level`'s: a builder of what the member
	/// builds, `@Sendable` where the level is, which no read of a type's finds (`settleReads()`).
	private static func memberProperty(label: String, forming level: SeamSignature.ScopeEnum.Key) -> Property {
		let built = level.holeType.builtType
		return Property(label: label, typeDescription: .simple(name: level.isSendable ? "SendableInstantiator" : "Instantiator", generics: [built]))
	}

	// MARK: What a body reads from above

	/// Answers each read and each row, and finds each body's rows: what it reads itself or
	/// hands a body it calls, and binds nowhere. A row is added once, turns required and gains each kind of reader once, and
	/// takes a more explicit spelling as often as its value has one, and each time asks every call of its body once.
	///
	/// - Parameter handsOverridesInLoops: Whether a type that needs a label from above in one form still hands what a mock's
	///   override gives in another to the type it calls to go on around a loop, so that the override reaches its reader in
	///   every round.
	private mutating func settleReads(handsOverridesInLoops: Bool) {
		var unsettled = [Unsettled](repeating: Unsettled(), count: bodies.count)
		var changedRows = [(body: Int, row: Int32)]()
		// Rows of lazy wrappers, handed on once every row of a value is known (`besideInstance(_:ofBody:)`).
		var changedWrapperRows = [(body: Int, row: Int32)]()
		for index in bodies.indices {
			// A level's or a call's items are what its function hands a builder, which no read finds: a level's member hands
			// its fields instead (`lookUp(_:at:inLevel:)`).
			for (item, bound) in bodies[index].items.enumerated() where Self.bindsItems(bodies[index].kind) {
				unsettled[index].bindingsByLabel[bound.property.label, default: []].append(.item(Int32(item)))
			}
			for (position, property) in bodies[index].forwarded.enumerated() {
				unsettled[index].bindingsByLabel[property.label, default: []].append(.forwarded(Int32(position)))
			}
			bodies[index].ownNames = Set((bodies[index].items.map(\.property) + bodies[index].forwarded).map(bodies[index].name(of:)))
			let dependencies = bodies[index].scope.instantiable.dependencies
			for (position, read) in bodies[index].reads.enumerated() where !bodies[index].isRoot && bodies[index].library == nil && read.isRequired && dependencies[Int(read.dependency)].isInstantiated {
				unsettled[index].readsOfTakenValues[dependencies[Int(read.dependency)].property.label] = position
			}
			for (call, called) in bodies[index].calls.enumerated() {
				let isConstant = bodies[index].items[Int(called.spot)].property.propertyType.isConstant
				bodies[index].calls[call].isInPlace = isConstant && bodies[Int(called.body)].constructsConstantsInPlace
				unsettled[Int(called.body)].callers.append((index, call))
				if case .libraryCall = bodies[index].kind {
					unsettled[Int(called.body)].isHandedToLibraryCall = true
				}
			}
		}
		var lookUps = 0
		func noteChange(ofRow row: Int32, in index: Int) {
			if values[Int(bodies[index].rows[Int(row)].value)].property.propertyType.isLazilyInstantiated {
				changedWrapperRows.append((index, row))
			} else {
				changedRows.append((index, row))
			}
		}
		func addRow(of value: Int32, isRequired: Bool, readers: TypeBody.Readers, spelledAs spelling: Int32, in index: Int) -> Int32 {
			guard let row = unsettled[index].rowByValue[value] else {
				let row = Int32(bodies[index].rows.count)
				unsettled[index].rowByValue[value] = row
				bodies[index].rows.append(TypeBody.Row(value: value, spelling: spelling, isRequired: isRequired, readers: readers))
				noteChange(ofRow: row, in: index)
				return row
			}
			var changes = false
			if isRequired, !bodies[index].rows[Int(row)].isRequired {
				bodies[index].rows[Int(row)].isRequired = true
				changes = true
			}
			if !bodies[index].rows[Int(row)].readers.isSuperset(of: readers) {
				bodies[index].rows[Int(row)].readers.formUnion(readers)
				changes = true
			}
			let held = bodies[index].rows[Int(row)].spelling
			if held != spelling, spellings[Int(spelling)].typeDescription.isMoreExplicitSpelling(than: spellings[Int(held)].typeDescription) {
				bodies[index].rows[Int(row)].spelling = spelling
				changes = true
			}
			if changes {
				noteChange(ofRow: row, in: index)
			}
			return row
		}
		/// Whether the type itself instantiates `value`, which nothing in the module provides, though it binds it later.
		func declaresUnprovided(_ value: TypeBody.ReadValue, in index: Int) -> Bool {
			bodies[index].declaresUnprovidedValue && unsettled[index].bindingsByLabel[value.property.label, default: []].contains { binding in
				if case let .item(item) = binding, case .alias(_, _, _, reference: nil) = bodies[index].items[Int(item)].kind {
					Self.form(of: value, givenBy: bodies[index].items[Int(item)].property) != nil
				} else {
					false
				}
			}
		}
		func answer(_ value: Int32, at spot: Int32, isRequired: Bool, readers: TypeBody.Readers, spelledAs spelling: Int32, in index: Int, fromHeldLevel: Bool = false) -> (TypeBody.Answer, ReadForm) {
			lookUps += 1
			if let level = values[Int(value)].level {
				if let builder = bodies[index].positionByBuilder[level.keys[0]], level.keys.count == 1, !level.isReturnedByClosure {
					return (.forwarded(builder), [.exists, .isNotSendableWrapper])
				} else {
					return (.row(addRow(of: value, isRequired: isRequired, readers: readers, spelledAs: spelling, in: index)), [])
				}
			}
			let (answer, form) = switch bodies[index].kind {
			case .type, .libraryCall, .placeBuilder:
				// What a level's function takes for what its places hold (`placeBuilder`) makes no call and no read.
				lookUp(values[Int(value)], at: spot, isRequired: isRequired, in: bodies[index], bindings: unsettled[index].bindingsByLabel)
			case .level:
				if !fromHeldLevel, Self.readsPlaceBeingBuilt(values[Int(value)], isRequired: isRequired, at: spot, inLevel: bodies[index]) {
					(TypeBody.Answer.nothing, ReadForm())
				} else {
					Self.lookUp(values[Int(value)], at: spot, inLevel: bodies[index])
				}
			}
			if let answer {
				return (answer, form)
			} else if let taken = unsettled[index].readsOfTakenValues[values[Int(value)].property.label].map({ bodies[index].reads[$0] }), taken.value != value, let form = Self.form(of: values[Int(value)], givenBy: values[Int(taken.value)].property) {
				// The type declares the value, which hides every declaration further out, though a mock makes it above.
				return (.row(addRow(of: taken.value, isRequired: true, readers: [.receiving, .receivingOutsideFills], spelledAs: taken.spelling, in: index)), form)
			} else {
				let readers = declaresUnprovided(values[Int(value)], in: index) ? readers.subtracting([.receiving, .receivingOutsideFills]) : readers
				return (.row(addRow(of: value, isRequired: isRequired, readers: readers, spelledAs: spelling, in: index)), [])
			}
		}
		// The levels whose functions take a closure for what their places hold: the members that hand each label, and the levels
		// whose members call each.
		var handingMembersByLabel = [String: [(level: Int, member: Int)]]()
		var callersOfLevel = [Int: [Int]]()
		for index in bodies.indices where bodies[index].placeBuilder >= 0 {
			for (member, handed) in bodies[index].members.enumerated() {
				for field in handed.fields {
					handingMembersByLabel[field.label, default: []].append((index, member))
				}
			}
			for call in bodies[index].calls where bodies[Int(call.body)].placeBuilder >= 0 {
				callersOfLevel[Int(call.body), default: []].append(index)
			}
		}
		var providersByValue = [Int32: Set<Int>]()
		/// The levels that hand their closure `value` on some way to their places: a member of the level's holds it, or a level
		/// one of its members calls hands it.
		func providers(of value: Int32) -> Set<Int> {
			if let providers = providersByValue[value] {
				return providers
			} else {
				let read = values[Int(value)]
				var toVisit = [Int]()
				for (level, member) in handingMembersByLabel[read.property.label] ?? [] {
					lookUps += 1
					if Self.lookUp(read, at: Int32(member), inLevel: bodies[level]).0 != nil {
						toVisit.append(level)
					}
				}
				var providers = Set<Int>()
				while let level = toVisit.popLast() {
					lookUps += 1
					if providers.insert(level).inserted {
						toVisit += callersOfLevel[level] ?? []
					}
				}
				providersByValue[value] = providers
				return providers
			}
		}
		/// The value `value`, which a fill's body hands a level, as the levels look it up: a lazy wrapper whose instance the
		/// body reads from above too is read beside it.
		func besideInstance(_ value: Int32, ofBody body: Int) -> Int32 {
			let wrapper = values[Int(value)]
			guard let instanceType = wrapper.property.typeDescription.lazilyInstantiatedInstanceType else { return value }
			let instance = Property(label: wrapper.property.label, typeDescription: instanceType).asUnwrappedProperty
			let readsInstance = [false, true].contains { acceptsOptional in
				indexByValue[TypeBody.ReadValue(property: instance, acceptsOptional: acceptsOptional)].map { unsettled[body].rowByValue[$0] != nil } ?? false
			}
			return readsInstance ? index(of: TypeBody.ReadValue(property: wrapper.property, acceptsOptional: wrapper.acceptsOptional, isUnprovidedInSendableFunction: wrapper.isUnprovidedInSendableFunction, isGivenOnlyByOverride: wrapper.isGivenOnlyByOverride, isBesideInstance: true)) : value
		}
		/// The value `value` where it leaves the levels of a library's call: what the caller declares gives it as any read's.
		func besideNoInstance(_ value: Int32) -> Int32 {
			let read = values[Int(value)]
			return read.isBesideInstance || read.passesWrappers ? index(of: TypeBody.ReadValue(property: read.property, acceptsOptional: read.acceptsOptional, isUnprovidedInSendableFunction: read.isUnprovidedInSendableFunction, isGivenOnlyByOverride: read.isGivenOnlyByOverride)) : value
		}
		/// The value `value` where a fill's body hands it a level at a place whose field of its label passes wrappers.
		func pastWrappers(_ value: Int32) -> Int32 {
			let read = values[Int(value)]
			return index(of: TypeBody.ReadValue(property: read.property, acceptsOptional: read.acceptsOptional, isUnprovidedInSendableFunction: read.isUnprovidedInSendableFunction, isGivenOnlyByOverride: read.isGivenOnlyByOverride, passesWrappers: true))
		}
		func set(_ answer: TypeBody.Answer, _ form: ReadForm, atRow row: Int32, ofCall call: Int, of index: Int) {
			while bodies[index].calls[call].answers.count <= Int(row) {
				bodies[index].calls[call].answers.append(.nothing)
				bodies[index].calls[call].forms.append([])
			}
			bodies[index].calls[call].answers[Int(row)] = answer
			bodies[index].calls[call].forms[Int(row)] = form
		}
		/// Answers the read `read` of the body `index`.
		func answer(read: Int, in index: Int) {
			let made = bodies[index].reads[read]
			let (answer, form) = answer(made.value, at: made.spot, isRequired: made.isRequired, readers: made.isUnprovided ? .declaring : [.receiving, .receivingOutsideFills], spelledAs: made.spelling, in: index)
			bodies[index].reads[read].answer = answer
			bodies[index].reads[read].form = form
		}
		/// Answers the use `use` of a level by the body `index`.
		func answer(levelUse use: Int, in index: Int) {
			let level = bodies[index].levelUses[use].level
			bodies[index].levelUses[use].answer = answer(level, at: bodies[index].levelUses[use].spot, isRequired: true, readers: [.receiving, .receivingOutsideFills], spelledAs: spelling(ofLevel: level), in: index).0
		}
		var waysByLevel = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key: [TypeBody.LevelStep]]]()
		/// Hands the row `row` of the body `body`, the level `level`, at the call `call` of the body `index`.
		///
		/// A type hands what the member of its own level for the call returns. A loop's closing call has no such member: the
		/// type hands on the level it is handed itself, the one the loop is entered with. A library's call hands on what its
		/// caller hands it, and a level of it holds, at a member, what the row is handed there.
		func answerLevel(_ level: TypeBody.Level, atRow row: Int32, ofBody body: Int, atCall call: Int, of index: Int) {
			let made = bodies[index].calls[call]
			let item = bodies[index].items[Int(made.spot)]
			var use: TypeBody.LevelUse?
			switch bodies[index].kind {
			case .type:
				var caller = bodies[index]
				let isInSendableFunction = item.property.propertyType.isSendable || made.isInLoopWithSendableWay
				// The place's hole type is the innermost level's.
				use = levelUse(ofMemberFor: item.property.label, returning: TypeBody.Level(keys: level.keys), isInSendableFunction: isInSendableFunction, holeType: level.keys[level.keys.count - 1].holeType, at: made.spot, for: item.dependency, in: &caller)
				if level.isReturnedByClosure, use?.member?.scopeEnum.key.isSendable == false {
					// A `@Sendable` closure can't capture the type's plain level, so the type hands on the closure it is handed.
					use = nil
				} else if use != nil {
					use?.isMadeInClosure = level.isReturnedByClosure
					let firstRead = bodies[index].reads.count
					bodies[index].reads = caller.reads
					for read in firstRead..<caller.reads.count {
						answer(read: read, in: index)
					}
				} else if let library = bodies[index].library, let way = libraries[library]?.way(to: level, onlyThroughSendable: !bodies[index].isRoot || level.isReturnedByClosure), let last = way.last,
				          bodies[index].isRoot || item.property.propertyType.isSendable && !level.keys[0].isSendable
				{
					// Beneath a loop's first type, a way around the loop needs a level that only members further around it return.
					// A `@Sendable` function can't capture the plain level that a loop's closing call hands on, so it captures what
					// the library is handed itself, whose members of the `Sendable` family return the level.
					use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [way[0].scopeEnum.key]), of: library), member: last, way: way.dropLast(), spot: made.spot)
					use?.isMadeInClosure = level.isReturnedByClosure
				} else if level.keys.count == 1, librariesMakingLevels.contains(level.keys[0].seamType), let library = bodies[index].library {
					let describedType = bodies[index].isRoot ? nil : bodies[index].scope.instantiable.concreteInstantiable
					// A `@Sendable` function, as a closure that returns a level is, captures the type's level only in its `Sendable` family.
					for isSendable in item.property.propertyType.isSendable || level.isReturnedByClosure ? [true] : [false, true] where use == nil {
						let ownKey = SeamSignature.ScopeEnum.Key(seamType: library, holeType: level.keys[0].holeType, isSendable: isSendable, describedType: describedType)
						let ways = waysByLevel[ownKey] ?? libraries[library]?.ways(from: ownKey) ?? [:]
						waysByLevel[ownKey] = ways
						if let way = ways[level.keys[0]] {
							use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: library), member: way.last, way: way.dropLast(), spot: made.spot)
						} else {
							use = libraries[library]?.level(level.keys[0], madeFrom: ownKey, leadingOn: ways).map { madeLevel in
								TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: library), made: madeLevel, spot: made.spot)
							}
						}
					}
					use?.isMadeInClosure = level.isReturnedByClosure
				} else if bodies[index].isRoot, let library = bodies[index].library, let ownLevel = libraries[library]?.ownLevel(heldAtPlacesOf: level), ownLevel.keys[0].isSendable || !item.property.propertyType.isSendable {
					use = TypeBody.LevelUse(level: self.index(ofLevel: ownLevel, of: library), levelMadeAround: level, spot: made.spot)
				}
			case .libraryCall, .placeBuilder:
				break
			case let .level(key):
				guard let library = bodies[index].library, let scopeEnum = bodies[index].scope.calledBuilders?.enumsByKey[key] else { break }
				// What fills the place may be a library that is filled itself: the place then holds that library's own level.
				let memberOfFillersLevel: TypeBody.LevelStep? = if case .libraryCall = bodies[body].kind, let place = bodies[index].members[Int(made.spot)].place {
					libraries[library]?.member(ofLevelOf: bodies[body].scope.instantiable.concreteInstantiable, returning: TypeBody.Level(keys: level.keys), for: place.property.label)
				} else {
					nil
				}
				let isReturnedByClosure = level.isReturnedByClosure
				var level = level
				if let memberOfFillersLevel {
					level = TypeBody.Level(keys: [memberOfFillersLevel.scopeEnum.key], forwarded: level.forwarded)
					use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: level.keys), of: library), spot: made.spot)
				}
				defer {
					use?.memberOfFillersLevel = memberOfFillersLevel
					use?.isMadeInClosure = memberOfFillersLevel != nil && isReturnedByClosure
				}
				guard !isReturnedByClosure else {
					if memberOfFillersLevel != nil, !level.keys[0].isSendable {
						use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: level.keys, isReturnedByClosure: true), of: library), spot: made.spot, callsClosure: true)
					}
					break
				}
				libraries[library]?.read(bodies[index].scope.calledBuilders?.scopeEnums ?? [], ofCalledLibrary: key.seamType)
				let position = Int(made.spot)
				let kept: [SeamSignature.ScopeEnum.Key]? = if level.keys[level.keys.count - 1].isSendable {
					// Beneath a `@Sendable` function no place reads what the levels around it hand, so the case holds the level alone.
					[]
				} else if bodies[body].formsLevel {
					made.within.isEmpty && bodies[body].placeBuilder < 0 ? bodies[index].levelsHeldAtPlaces + level.keys.dropFirst(1 + bodies[body].levelsHeldAtPlaces.count) : nil
				} else {
					bodies[index].members[position].place?.property.propertyType.isSendable == true ? [] : level.keys
				}
				guard var held = kept else { break }
				// A level of the `Sendable` family holds a plain one only where the library hands on such a level, and none holds
				// itself: a fill that calls its library again would ask for one level more in each round. Elsewhere the function
				// reads what it needs of a plain level from a closure.
				let levelsHeldInSendable = unsettled[index].isHandedToLibraryCall ? libraries[library]?.levelsReturned : libraries[library]?.levelsHolding
				if held.contains(key) || key.isSendable && !held.isEmpty && levelsHeldInSendable?.contains([key] + held) != true {
					held = []
				}
				if !held.isEmpty {
					use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [key] + held), of: library), member: (scopeEnum, position), spot: made.spot)
				} else if !level.keys[level.keys.count - 1].isSendable {
					use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: level.keys, isReturnedByClosure: true), of: library), spot: made.spot, callsClosure: true)
				}
			}
			if var use {
				use.isFunctionOfForwarded = !level.forwarded.isEmpty
				bodies[index].levelUses.append(use)
				answer(levelUse: bodies[index].levelUses.count - 1, in: index)
				set(.level(Int32(bodies[index].levelUses.count - 1)), [.exists, .isNotSendableWrapper], atRow: row, ofCall: call, of: index)
			} else {
				let value = bodies[body].rows[Int(row)].value
				let (answer, form) = answer(value, at: made.spot, isRequired: true, readers: [.receiving, .receivingOutsideFills], spelledAs: spelling(ofLevel: value), in: index)
				set(answer, form, atRow: row, ofCall: call, of: index)
			}
		}
		func hand(row: Int32, ofBody body: Int, atCall call: Int, of index: Int) {
			let called = bodies[body].rows[Int(row)]
			let isHeldLevel = bodies[body].formsLevel
			if let level = values[Int(called.value)].level {
				answerLevel(level, atRow: row, ofBody: body, atCall: call, of: index)
				return
			}
			let value = if !bodies[index].formsLevel {
				besideNoInstance(called.value)
			} else if isHeldLevel {
				called.value
			} else if Self.readPassesWrappers(of: values[Int(called.value)].property.label, at: bodies[index].calls[call].spot, inLevel: bodies[index]) {
				pastWrappers(called.value)
			} else {
				besideInstance(called.value, ofBody: body)
			}
			// A level builds what fills its places, and so does everything that fills them read.
			let readers = bodies[index].formsLevel && !isHeldLevel ? called.readers.subtracting(.receivingOutsideFills) : called.readers
			// The nearest level around the call that hands the value on some of its ways to its places: on its other ways the
			// level's function reads the value from above itself.
			let handing = bodies[index].calls[call].within.last { providers(of: value).contains(Int(bodies[index].calls[Int($0)].body)) }
			let (answer, form) = if let handing {
				(TypeBody.Answer.handed(call: handing, row: addRow(of: value, isRequired: called.isRequired, readers: readers, spelledAs: called.spelling, in: Int(bodies[Int(bodies[index].calls[Int(handing)].body)].placeBuilder))), ReadForm())
			} else {
				answer(value, at: bodies[index].calls[call].spot, isRequired: called.isRequired, readers: readers, spelledAs: called.spelling, in: index, fromHeldLevel: isHeldLevel)
			}
			set(answer, form, atRow: row, ofCall: call, of: index)
		}
		for index in bodies.indices {
			for read in bodies[index].reads.indices {
				answer(read: read, in: index)
			}
			for use in bodies[index].levelUses.indices {
				answer(levelUse: use, in: index)
			}
		}
		func handChangedRows() {
			while let (body, row) = changedRows.popLast() ?? changedWrapperRows.popLast() {
				for (caller, call) in unsettled[body].callers {
					hand(row: row, ofBody: body, atCall: call, of: caller)
				}
			}
		}
		handChangedRows()
		if handsOverridesInLoops {
			// Every row knows its readers now. What this adds is read only if available, so no type needs anything more.
			let loops = ScopeGenerator.stronglyConnectedComponents(of: bodies.map { body in
				GenerationWork.record(1 + body.calls.count, by: .answeringReadsFromAbove)
				return Set(body.calls.map { Int($0.body) })
			})
			for index in bodies.indices where !bodies[index].isRoot {
				for (call, row, above) in rowsHiddenByType(ofBody: index, handedInLoopsAmong: loops) {
					var value = values[Int(bodies[index].rows[Int(above)].value)]
					value.isGivenOnlyByOverride = true
					bodies[index].calls[call].answers[row] = .row(addRow(of: self.index(of: value), isRequired: false, readers: [.receiving, .receivingOutsideFills], spelledAs: bodies[index].rows[Int(above)].spelling, in: index))
				}
			}
			handChangedRows()
		}
		GenerationWork.record(lookUps, by: .answeringReadsFromAbove)
	}

	/// Hands what a mock root builds before an item it also takes a parameter for that parameter, where a type beneath reads
	/// the item's value only if available: the caller passes in what production builds above the mocked type, which such a
	/// type reads. So does what the mocked type instantiates. A type the root builds for one above it, which itself reads the
	/// value, still gets `nil`: production builds the two side by side, and binds the item later.
	///
	/// The work grows with what each such root's own calls hand, and with the reads of the types it calls.
	private mutating func readParametersOfItemsBoundLater() {
		var steps = 0
		for root in roots where !bodies[root].parametersOfItems.isEmpty {
			let parameters = bodies[root].forwarded.enumerated().filter { bodies[root].parametersOfItems.contains($0.element) }
			let positionsByLabel = [String: [Int]](grouping: parameters.map(\.offset)) { bodies[root].forwarded[$0].label }
			let dependencies = bodies[root].scope.instantiable.dependencies
			for (position, call) in bodies[root].calls.enumerated() {
				let called = bodies[Int(call.body)]
				let ownParameter = ScopeGenerator.publicMockParameterProperty(of: bodies[root].items[Int(call.spot)].property)
				let dependency = Int(bodies[root].items[Int(call.spot)].dependency)
				let isInstantiatedByType = dependencies.indices.contains(dependency) && dependencies[dependency].isInstantiated
				var isReadByType = [Bool](repeating: false, count: called.rows.count)
				if !isInstantiatedByType {
					for case let .row(row) in called.reads.map(\.answer) {
						isReadByType[Int(row)] = true
					}
				}
				steps += called.reads.count + call.answers.count
				for (row, answer) in call.answers.enumerated() where answer == .nothing && !isReadByType[row] {
					let value = values[Int(called.rows[row].value)]
					for parameter in positionsByLabel[value.property.label, default: []] {
						// An item is built only where its own parameter is `nil`.
						guard bodies[root].forwarded[parameter] != ownParameter,
						      let form = Self.form(of: value, givenBy: bodies[root].forwarded[parameter])
						else { continue }
						bodies[root].calls[position].answers[row] = .forwarded(Int32(parameter))
						bodies[root].calls[position].forms[row] = form
						break
					}
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// Hands a type `nil` for what it, or a type beneath it, reads only if available, where the app that builds it could not
	/// give the value: the nearest declaration above gives a label in one form only, while a mock root holds every form its
	/// types ask for. A type that needs the label from above in another form decides that form for all it builds, whatever
	/// the mock's caller passes, but for two values. One is what the type declares itself under the label, as a rename that
	/// keeps its label does: that declaration is the nearest to what the type builds. The other is an override that the type
	/// hands on around a loop (`TypeBody.ReadValue.isGivenOnlyByOverride`), which reaches its reader in every round. Where only a type beneath the reader needs the other form,
	/// the reader still gets an override that the mock offers for reads that are made only if available, unless the reader is
	/// built in a `@Sendable` function that cannot capture it. A type that
	/// instantiates the value itself, where nothing in the module provides it, reads no declaration above, so none decides
	/// its form.
	///
	/// Nothing around a call of another module's public mock hides a value from what fills the mock's places.
	///
	/// The work grows with the dependencies and rows of the bodies and what each call hands.
	private mutating func hideValuesOfOtherForms() {
		var steps = 0
		/// The rows of each body that a caller may leave without a value, each with whether what the body needs hides it.
		let optionalRowsByBody = bodies.map { body in
			let needed = [String: [TypeBody.ReadValue]](grouping: body.rows.filter(\.isRequired).map { values[Int($0.value)] }, by: \.property.label)
			steps += body.rows.count
			return body.rows.indices.filter { !body.rows[$0].isRequired && !body.rows[$0].readers.contains(.declaring) }.map { row in
				(row: row, isHidden: Self.isHidden(values[Int(body.rows[row].value)], by: needed))
			}
		}
		for index in bodies.indices {
			let body = bodies[index]
			let dependencies = body.scope.instantiable.dependencies
			let neededByType = neededFromAbove(by: body)
			steps += dependencies.count
			for (call, called) in body.calls.enumerated() {
				// What a mock root builds for types beneath its own stands above its type, and is no dependency it instantiates.
				let position = Int(body.items[Int(called.spot)].dependency)
				let isInstantiatedByType = dependencies.indices.contains(position) && dependencies[position].isInstantiated
				for (row, isHiddenByCalledBody) in optionalRowsByBody[Int(called.body)] {
					let read = values[Int(bodies[Int(called.body)].rows[row].value)]
					let isCaptured = isCapturedNonSendableWrapper(read, readBy: bodies[Int(called.body)])
					let isWithoutValue = if !isCaptured, !bodies[Int(called.body)].rows[row].readers.contains(.receivingOutsideFills) {
						false
					} else if isInstantiatedByType, !isDeclaredByType(called.answers[row], in: body), !isGivenOnlyByOverride(called.answers[row], in: body), Self.isHidden(read, by: neededByType) {
						true
					} else if isHiddenByCalledBody {
						switch called.answers[row] {
						case .item, .made:
							body.isRoot
						case let .forwarded(position):
							body.isRoot && (isCaptured || !body.overridesOfOnlyIfAvailable.contains(body.forwarded[Int(position)]))
						case let .row(above):
							// What another type beneath the caller needs is no override.
							isCaptured || body.rows[Int(above)].isRequired
						case .field, .handed, .level, .nothing, .notBoundYet:
							false
						}
					} else {
						false
					}
					if isWithoutValue {
						bodies[index].calls[call].answers[row] = .nothing
						bodies[index].calls[call].forms[row] = []
					}
				}
				steps += optionalRowsByBody[Int(called.body)].count
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// Whether a type that needs `needed` from above, by label, has no value to give a read of `value` that is further out.
	private static func isHidden(_ value: TypeBody.ReadValue, by needed: [String: [TypeBody.ReadValue]]) -> Bool {
		needed[value.property.label, default: []].contains { form(of: value, givenBy: $0.property) == nil && form(of: $0, givenBy: value.property) == nil }
	}

	/// What the type of `body` itself needs from above, by label.
	private func neededFromAbove(by body: TypeBody) -> [String: [TypeBody.ReadValue]] {
		[String: [TypeBody.ReadValue]](grouping: body.scope.instantiable.dependencies.compactMap { dependency in
			switch dependency.source {
			case .received(onlyIfAvailable: false):
				dependency.property
			case let .aliased(fulfillingProperty, _, onlyIfAvailable: false):
				fulfillingProperty
			case .received(onlyIfAvailable: true), .aliased(_, _, onlyIfAvailable: true), .instantiated, .forwarded:
				nil
			}
		}.map { TypeBody.ReadValue(property: $0.asUnwrappedProperty, acceptsOptional: $0.typeDescription.isOptional) }, by: \.property.label)
	}

	/// The rows that the body of index `index` hands on around a loop, for reads made only if available, where its type needs
	/// their label from above in another form: the call, the row of the body it calls, and the body's own. `loops` numbers the
	/// loop of calls each body is in. A `@Sendable` function cannot capture a wrapper that isn’t `Sendable`, so what a type
	/// built in one reads stays `nil` there, as in 2.4.6, and the mock compiles.
	///
	/// The work grows with the type's dependencies and what the body's calls hand.
	private func rowsHiddenByType(ofBody index: Int, handedInLoopsAmong loops: [Int]) -> [(call: Int, row: Int, above: Int32)] {
		let body = bodies[index]
		let dependencies = body.scope.instantiable.dependencies
		let neededByType = neededFromAbove(by: body)
		GenerationWork.record(dependencies.count, by: .answeringReadsFromAbove)
		guard !neededByType.isEmpty else { return [] }
		return body.calls.enumerated().flatMap { call, called in
			let position = Int(body.items[Int(called.spot)].dependency)
			guard loops[index] == loops[Int(called.body)], dependencies.indices.contains(position), dependencies[position].isInstantiated else { return [(call: Int, row: Int, above: Int32)]() }
			GenerationWork.record(called.answers.count, by: .answeringReadsFromAbove)
			return called.answers.enumerated().compactMap { row, answer in
				let held = bodies[Int(called.body)].rows[row]
				guard case let .row(above) = answer, !isCapturedNonSendableWrapper(values[Int(held.value)], readBy: bodies[Int(called.body)]), !held.isRequired, !held.readers.contains(.declaring), held.readers.contains(.receivingOutsideFills), Self.isHidden(values[Int(held.value)], by: neededByType) else { return nil }
				return (call, row, above)
			}
		}
	}

	/// Whether `body`, where it reads `value` from above, would be a `@Sendable` function that captures a wrapper that isn’t
	/// `Sendable`.
	private func isCapturedNonSendableWrapper(_ value: TypeBody.ReadValue, readBy body: TypeBody) -> Bool {
		body.isSendable && value.property.propertyType.isNonSendableWrapper
	}

	/// Whether `answer` is a row of `body` that only an override of a mock gives.
	private func isGivenOnlyByOverride(_ answer: TypeBody.Answer, in body: TypeBody) -> Bool {
		if case let .row(above) = answer {
			values[Int(body.rows[Int(above)].value)].isGivenOnlyByOverride
		} else {
			false
		}
	}

	/// Whether `answer` is a value that the type of `body` declares itself. A mock root also binds what types beneath its own
	/// ask for.
	private func isDeclaredByType(_ answer: TypeBody.Answer, in body: TypeBody) -> Bool {
		switch answer {
		case let .item(index), let .made(index):
			// What a mock root builds for types beneath its own may share a label with a dependency of its type.
			let item = body.items[Int(index)]
			let declared = body.scope.instantiable.dependencies
			return declared.indices.contains(Int(item.dependency)) && declared[Int(item.dependency)].property.asUnwrappedProperty == item.property.asUnwrappedProperty
		case let .forwarded(position):
			return !body.isRoot || body.valuesDeclaredByType.contains(body.forwarded[Int(position)])
		case .row, .field, .handed, .level, .nothing, .notBoundYet:
			return false
		}
	}

	/// What `value`, read at `spot` of `body`, finds there: `nil` where the body binds nothing that gives the value.
	private func lookUp(_ value: TypeBody.ReadValue, at spot: Int32, isRequired: Bool, in body: TypeBody, bindings: [String: [Binding]]) -> (TypeBody.Answer?, ReadForm) {
		// Only the root decides whether it is `nil`, so no plain function between answers it.
		guard !value.isUnprovidedInSendableFunction || body.isSendable || body.isRoot else { return (nil, []) }
		guard !value.isGivenOnlyByOverride else { return lookUpOverride(value, in: body, bindings: bindings) }
		for binding in nearestFirst(bindings[value.property.label] ?? [], giving: value, at: spot, in: body) {
			switch binding {
			case let .item(index):
				let item = body.items[Int(index)]
				// A rename that keeps its label reads the declaration above it, never itself.
				if index == spot, case .alias = item.kind {
					continue
				}
				// What nothing in the module builds, a mock's root holds for each type that instantiates it only if available,
				// so a type that binds it later hides nothing from what it builds before.
				if index > spot, case .alias(_, _, _, reference: nil) = item.kind {
					continue
				}
				guard let form = Self.form(of: value, givenBy: item.boundProperty) else { continue }
				if spot < body.items.count, item.loop >= 0, body.items[Int(spot)].loop == item.loop {
					return (.made(index), form)
				} else if index < spot {
					return (.item(index), form)
				} else {
					// The nearest declaration hides every one further out, also while it is still to be bound.
					return (isRequired ? .notBoundYet : .nothing, [])
				}
			case let .forwarded(position):
				let property = body.forwarded[Int(position)]
				guard let form = (body.labelsOfMemos.contains(property.label) ? Self.form(of: value, givenByInstanceOf: property) : nil) ?? Self.form(of: value, givenBy: property) else { continue }
				return (.forwarded(position), form)
			}
		}
		return (nil, [])
	}

	/// What `value`, which only an override of a mock gives, finds in `body`: the override a mock root offers. A type
	/// between the root and the one that hands the value on declares no value of the label that gives it: that one needs the
	/// label from above in another form, which such a declaration would hide, and SafeDI reports that before it writes code.
	private func lookUpOverride(_ value: TypeBody.ReadValue, in body: TypeBody, bindings: [String: [Binding]]) -> (TypeBody.Answer?, ReadForm) {
		guard body.isRoot else { return (nil, []) }
		for case let .forwarded(position) in bindings[value.property.label] ?? [] {
			let property = body.forwarded[Int(position)]
			guard body.overridesOfOnlyIfAvailable.contains(property), let form = Self.form(of: value, givenBy: property) else { continue }
			return (.forwarded(position), form)
		}
		return (.nothing, [])
	}

	/// The bindings of one label in the order a read of `value` tries them. An app's type binds a label once. A mock root may
	/// bind it in several forms, for the types beneath it that ask for each. What the root hands on comes first from a value
	/// that `mock()` takes for the types beneath in front of a forwarded one. Then comes what the root's type declares itself,
	/// as in an app. Then a read made only if available takes the override the mock offers for it, and not what the mock takes
	/// for a type that instantiates the value itself. Then a read by value takes the binding of the value itself, and only
	/// without one the instance of a lazy wrapper, a `Sendable` one first where a `@Sendable` function reads it. Every such
	/// wrapper stands before the read.
	private func nearestFirst(_ bindings: [Binding], giving value: TypeBody.ReadValue, at spot: Int32, in body: TypeBody) -> [Binding] {
		guard body.isRoot, bindings.count > 1 else { return bindings }
		// A read by the root's own construction stands after its last item.
		let (isReadInSendableFunction, isHandedOn) = if body.items.indices.contains(Int(spot)), case let .built(built, _, _) = body.items[Int(spot)].kind {
			(bodies[Int(built)].isSendable, true)
		} else {
			(false, false)
		}
		func rank(_ binding: Binding) -> Int {
			let property: Property
			let isDeclaredByType: Bool
			var isOverride = false
			switch binding {
			case let .item(item):
				property = body.items[Int(item)].boundProperty
				isDeclaredByType = self.isDeclaredByType(.item(item), in: body)
			case let .forwarded(position):
				property = body.forwarded[Int(position)]
				isDeclaredByType = self.isDeclaredByType(.forwarded(position), in: body)
				isOverride = body.overridesOfOnlyIfAvailable.contains(property)
			}
			guard let form = Self.form(of: value, givenBy: property) else { return 6 }
			guard !isHandedOn || !body.valuesHandedOnFirst.contains(property) else { return 0 }
			guard !isDeclaredByType else { return 1 }
			guard form.contains(.isLazy) else { return isOverride ? 2 : 3 }
			return property.propertyType.isSendable == isReadInSendableFunction ? 4 : 5
		}
		return (0...6).flatMap { sought in bindings.filter { rank($0) == sought } }
	}

	/// Whether a read of a body of `kind` finds the body's items.
	private static func bindsItems(_ kind: TypeBody.Kind) -> Bool {
		switch kind {
		case .type: true
		case .libraryCall, .level, .placeBuilder: false
		}
	}

	/// What `value`, read at the member `spot` of a level's body, finds there: the last of the member's fields that gives it,
	/// as the nearest declaration of a label hides those before it, or `nil`, where the read goes on to the level's caller.
	private static func lookUp(_ value: TypeBody.ReadValue, at spot: Int32, inLevel body: TypeBody) -> (TypeBody.Answer?, ReadForm) {
		guard body.members.indices.contains(Int(spot)) else { return (nil, []) }
		let member = body.members[Int(spot)]
		for field in member.fields.indices.reversed() where member.fields[field].label == value.property.label {
			let form = switch member.handedWrappers[field] {
			case .ofCallersValue:
				// The read finds the declaration the call took the value from.
				nil as ReadForm?
			case .ofLibrarysValue where value.passesWrappers:
				nil as ReadForm?
			case .ofLibrarysValue:
				Self.form(of: value, givenByInstanceOf: member.fields[field]) ?? (value.isBesideInstance ? Self.form(of: value, givenBy: member.fields[field]) : nil)
			case nil:
				Self.form(of: value, givenBy: member.fields[field])
			}
			if let form {
				return (.field(member: spot, field: Int32(field)), form)
			}
		}
		return (nil, [])
	}

	/// Whether a fill that reads the label of `field`, which a place in `level` holds, reads the declaration itself, not the
	/// wrapper another library makes around its value further out: where the place is the called library's own and holds
	/// what that library's caller hands it, and where a library declares the value as a `LazilyInstantiated`, so that a
	/// `@Sendable` function which would capture that declaration is refused.
	private static func passesWrappers(_ field: SeamSignature.Hole.Field, ofPlaceIn level: SeamSignature.ScopeEnum.Key, inCallOf calledType: TypeDescription) -> Bool {
		if let origin = field.seamParameterOrigin {
			level.seamType == calledType && origin.seamType == calledType
		} else {
			field.property.propertyType.isLazilyInstantiated && field.property.propertyType.isNonSendableWrapper
		}
	}

	/// Whether a fill's read of `label` passes the wrappers of the levels around `spot`, a member of a level's body
	/// (`TypeBody.ReadValue.passesWrappers`).
	private static func readPassesWrappers(of label: String, at spot: Int32, inLevel body: TypeBody) -> Bool {
		body.members.indices.contains(Int(spot)) && body.members[Int(spot)].labelsPassingWrappers.contains(label)
	}

	/// Whether `value`, read at the member `spot` of a level's body, is a read only if available of the place the member fills,
	/// which finds nothing. The place's type declares the place nearer to the fill than any other declaration of its label,
	/// and builds it for as long as anything beneath the fill reads it, also what a builder there opens later. So it is asked
	/// whether it gives the value as every other declaration is (`form(of:givenBy:)`), whatever its type declares first. A
	/// place that is a builder is there for what it builds.
	private static func readsPlaceBeingBuilt(_ value: TypeBody.ReadValue, isRequired: Bool, at spot: Int32, inLevel body: TypeBody) -> Bool {
		guard !isRequired, body.members.indices.contains(Int(spot)), let place = body.members[Int(spot)].place,
		      place.property.label == value.property.label, !ScopeGenerator.isBuilder(place.property), !place.fields.contains(where: { $0.property.label == value.property.label })
		else { return false }
		return form(of: value, givenBy: place.property) != nil
	}

	/// The form `declared` gives `value` in, or `nil` where it does not give it.
	static func form(of value: TypeBody.ReadValue, givenBy declared: Property) -> ReadForm? {
		let type = declared.typeDescription
		if type == value.property.typeDescription {
			return declared.propertyType.isSendable ? [.exists] : [.exists, .isNotSendableWrapper]
		} else if value.acceptsOptional, type.isOptional, declared.asUnwrappedProperty.typeDescription == value.property.typeDescription {
			return [.exists, .mayBeNil, .isNotSendableWrapper]
		} else {
			// A wrapper that may be `nil`, or whose instance may be, is received only as the wrapper.
			guard type.lazilyInstantiatedInstanceType == value.property.typeDescription else { return nil }
			return declared.propertyType.isSendable ? [.exists, .isLazy] : [.exists, .isLazy, .isDeclaredLazy, .isNotSendableWrapper]
		}
	}

	/// The form the instance of `wrapper`, a lazy wrapper a library makes around a value it is handed, gives `value` in, or
	/// `nil` where it does not give it. No type declares the wrapper, so a read of the wrapper itself finds one declared
	/// further out, and no declaration can be made `Sendable` to fix a capture of it.
	private static func form(of value: TypeBody.ReadValue, givenByInstanceOf wrapper: Property) -> ReadForm? {
		guard let instanceType = wrapper.typeDescription.lazilyInstantiatedInstanceType,
		      let form = form(of: value, givenBy: Property(label: wrapper.label, typeDescription: instanceType))
		else { return nil }
		return form.subtracting(.isNotSendableWrapper).union(wrapper.propertyType.isSendable ? [.isLazy] : [.isLazy, .isNotSendableWrapper])
	}

	/// Lists, for each row of the body, the calls that hand it on, in build order, and the reads it answers.
	private mutating func listUsesOfRows(ofBody index: Int) {
		let body = bodies[index]
		var usesByRow = [[TypeBody.RowUse]](repeating: [], count: body.rows.count)
		for (call, called) in body.calls.enumerated() {
			for row in bodies[Int(called.body)].rowsInParameterOrder {
				if case let .row(above) = called.answers[Int(row)] {
					usesByRow[Int(above)].append(TypeBody.RowUse(call: Int32(call), row: row))
				}
			}
		}
		var uses = [TypeBody.RowUse]()
		var starts = [Int32(0)]
		for rowUses in usesByRow {
			uses += rowUses
			starts.append(Int32(uses.count))
		}
		bodies[index].rowUses = uses
		bodies[index].rowUseStarts = starts
		var readsByRow = [[Int32]](repeating: [], count: body.rows.count)
		for (read, made) in body.reads.enumerated() {
			if case let .row(row) = made.answer {
				readsByRow[Int(row)].append(Int32(read))
			}
		}
		bodies[index].rowReads = readsByRow.flatMap(\.self)
		bodies[index].rowReadStarts = readsByRow.reduce(into: [Int32(0)]) { starts, reads in
			starts.append(starts[starts.count - 1] + Int32(reads.count))
		}
	}

	/// Spells each row as explicitly as the declarations that answer it, in every call of its body and of the bodies that
	/// hand it the value: a rename that erases its value reads the value as `ofType:` names it, and `Service.self` has no
	/// `any` where the declaration, `any Service`, has one. The most explicit spelling is one of those the types write, so no
	/// order of the bodies decides it.
	///
	/// The work grows with what the calls hand, and with the uses of a row for each more explicit spelling the row takes.
	private mutating func spellRowsAsDeclared() {
		var respelled = [(body: Int, row: Int32)]()
		func spell(_ row: Int32, ofBody body: Int, as declared: Property) {
			let held = bodies[body].rows[Int(row)]
			let heldType = spellings[Int(held.spelling)].typeDescription
			let property = values[Int(held.value)].property
			// Nearly every declaration spells the type as its readers do, which costs less to see than an order of the two.
			guard let type = Self.type(property.typeDescription, asSpelledBy: declared), type.asSource != heldType.asSource, type.isMoreExplicitSpelling(than: heldType) else { return }
			bodies[body].rows[Int(row)].spelling = index(ofSpelling: Property(label: property.label, typeDescription: type), of: held.value)
			respelled.append((body, row))
		}
		for index in bodies.indices {
			for call in bodies[index].calls {
				for (row, answer) in call.answers.enumerated() {
					guard let declared = declaration(answering: answer, in: bodies[index]) else { continue }
					spell(Int32(row), ofBody: Int(call.body), as: declared)
				}
			}
		}
		var steps = 0
		while let (body, row) = respelled.popLast() {
			let spelled = spellings[Int(bodies[body].rows[Int(row)].spelling)]
			let handedTo = bodies[body].uses(ofRow: Int(row)).map { (body: Int(bodies[body].calls[Int($0.call)].body), row: $0.row) }
				+ (bodies[body].handedUses.isEmpty ? [] : bodies[body].handedUses[Int(row)].map { (body: Int(bodies[Int($0.body)].calls[Int($0.call)].body), row: $0.row) })
			steps += handedTo.count
			for (called, calledRow) in handedTo {
				spell(calledRow, ofBody: called, as: spelled)
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// The property `body` binds, is forwarded or is handed that `answer` finds, or `nil` where `body` binds none.
	private func declaration(answering answer: TypeBody.Answer, in body: TypeBody) -> Property? {
		switch answer {
		case let .item(item), let .made(item): body.items[Int(item)].property
		case let .forwarded(position): body.forwarded[Int(position)]
		case let .field(member, field): body.members[Int(member)].fields[Int(field)]
		case .row, .handed, .level, .nothing, .notBoundYet: nil
		}
	}

	/// `type`, which a read of `body` names, as what `answer` finds spells it, where that is more explicit: `Service?` where
	/// `ofType:` names `Service?.self`, and `(any Service)?` where the value it finds is an `any Service`.
	func type(_ type: TypeDescription, asSpelledByWhatAnswers answer: TypeBody.Answer, in body: TypeBody) -> TypeDescription {
		let found = if case let .row(row) = answer {
			spellings[Int(body.rows[Int(row)].spelling)]
		} else {
			declaration(answering: answer, in: body)
		}
		guard let found, let spelled = Self.type(type.unwrapped, asSpelledBy: found), spelled.isMoreExplicitSpelling(than: type.unwrapped) else { return type }
		return type.isOptional ? .optional(spelled) : spelled
	}

	/// `type`, which is not optional, as `declared`, which gives a value of it, spells it: its own type or its instance's,
	/// unwrapped.
	private static func type(_ type: TypeDescription, asSpelledBy declared: Property) -> TypeDescription? {
		[declared.typeDescription.unwrapped, declared.typeDescription.lazilyInstantiatedInstanceType?.unwrapped]
			.compactMap(\.self)
			.first { $0 == type }
	}

	/// Lists, for each closure a level's function takes, the calls that read what it is handed.
	private mutating func listUsesOfHandedValues() {
		for index in bodies.indices where bodies[index].placeBuilder >= 0 {
			let placeBuilder = Int(bodies[index].placeBuilder)
			bodies[placeBuilder].handedUses = [[TypeBody.HandedUse]](repeating: [], count: bodies[placeBuilder].rows.count)
		}
		for index in bodies.indices {
			for (position, call) in bodies[index].calls.enumerated() where !call.within.isEmpty {
				for (calledRow, answer) in call.answers.enumerated() {
					if case let .handed(handing, row) = answer {
						let placeBuilder = Int(bodies[Int(bodies[index].calls[Int(handing)].body)].placeBuilder)
						bodies[placeBuilder].handedUses[Int(row)].append(TypeBody.HandedUse(body: Int32(index), call: Int32(position), row: Int32(calledRow)))
					}
				}
			}
		}
	}

	/// Orders what each level's function hands its closure as the library declares it: by the first of the library's levels,
	/// as a walk from its builders in their order meets them (`CallPlaces.positionByLevel`), then of the level's cases, then
	/// of the case's values, that binds what is handed. An instance comes before its wrapper, and a value some read requires
	/// before one read only if available. No label decides it, and neither does what calls the level.
	private mutating func orderRowsOfPlaceBuilders() {
		var bindings = [(level: Int32, member: Int32, field: Int32, form: Int, body: Int, row: Int32)]()
		var usesOfRows = [Int: [[(body: Int, row: Int32)]]]()
		for index in bodies.indices where bodies[index].placeBuilder >= 0 {
			var uses = [[(body: Int, row: Int32)]](repeating: [], count: bodies[index].rows.count)
			// A level hands a value to its closure itself, or to a level that reads it from above and hands it to its own.
			for call in bodies[index].calls where handsPlaces(call.body) {
				for (row, answer) in call.answers.enumerated() {
					if case let .field(member, field) = answer {
						let value = values[Int(bodies[Int(call.body)].rows[row].value)]
						let form = (value.property.propertyType.isLazilyInstantiated ? 4 : 0) + (value.acceptsOptional ? 2 : 0) + (value.isBesideInstance ? 1 : 0) + (value.passesWrappers ? 8 : 0)
						bindings.append((bodies[index].levelPosition, member, field, form, Int(call.body), Int32(row)))
					} else if case let .row(above) = answer {
						uses[Int(above)].append((Int(call.body), Int32(row)))
					}
				}
			}
			usesOfRows[index] = uses
		}
		bindings.sort { ($0.level, $0.member, $0.field, $0.form) < ($1.level, $1.member, $1.field, $1.form) }
		var ordered = Set<[Int]>()
		var steps = 0
		for binding in bindings {
			// The closures of the levels around the one that binds the value are handed it by theirs.
			var toOrder = [(body: binding.body, row: binding.row)]
			while let (body, row) = toOrder.popLast() {
				steps += 1
				guard ordered.insert([body, Int(row)]).inserted else { continue }
				if let uses = usesOfRows[body] {
					// The level's own rows are ordered with every other function's (`orderRows()`).
					toOrder += uses[Int(row)]
				} else {
					bodies[body].rowsInParameterOrder.append(row)
					for use in bodies[body].handedUses[Int(row)] {
						let called = bodies[Int(use.body)].calls[Int(use.call)].body
						if handsPlaces(called) {
							toOrder.append((Int(called), use.row))
						}
					}
				}
			}
		}
		GenerationWork.record(steps, by: .orderingRowsOfTypeBodies)
	}

	/// Whether the body `index` is the closure a level's function takes for what its places hold, or a level that takes one.
	private func handsPlaces(_ index: Int32) -> Bool {
		switch bodies[Int(index)].kind {
		case .placeBuilder: true
		case .type, .libraryCall, .level: bodies[Int(index)].placeBuilder >= 0
		}
	}

	/// Whether the type of `body` builds itself again, directly or through others. A loop with a `Sendable` builder calls back
	/// only `@Sendable` functions, so the type’s `@Sendable` body is in it and its plain one is not.
	func isInLoop(typeOf body: TypeBody) -> Bool {
		let sendableKey: Key = switch body.kind {
		case .type, .libraryCall, .placeBuilder:
			.type(ObjectIdentifier(body.scope.identity), isSendable: true, isRoot: false, form: MockForm(body.mockConstruction, isBuiltInFill: body.isBuiltInFill), library: body.library)
		case let .level(key):
			.level(LibraryLevel(key: key, takesPlaceBuilder: body.placeBuilder >= 0, levelsHeldAtPlaces: body.levelsHeldAtPlaces), group: body.levelGroup, isSendable: true, library: body.library)
		}
		return body.isInLoopOfCalls || indexByKey[sendableKey].map { bodies[Int($0)].isInLoopOfCalls } ?? false
	}

	/// Orders the rows of each body as its function takes them, by one rule for every function: what the type itself
	/// receives, in the order it declares it, then what each type it builds takes, in that type's order, then what only a
	/// call that stays in the body's own loop of calls reads (`orderRows(ofLoop:)`). Only declarations decide it: the order
	/// a type declares its properties in. No label does, and neither does where a type stands in the source, the root that
	/// reaches the types first, or the place it enters a loop at.
	///
	/// The work grows with the reads and calls of the bodies and what each call hands, and sorts them.
	private mutating func orderRows() {
		let loops = ScopeGenerator.stronglyConnectedComponents(of: bodies.map { Set($0.calls.map { Int($0.body) }) })
		var membersByLoop = [[Int]](repeating: [], count: loops.count)
		for (index, loop) in loops.enumerated() {
			membersByLoop[loop].append(index)
			bodies[index].loopOfCalls = Int32(membersByLoop[loop][0])
		}
		// A loop's number is lower than that of every other that calls into it.
		var steps = 0
		for members in membersByLoop where !members.isEmpty {
			let isLoop = members.count > 1 || bodies[members[0]].calls.contains { Int($0.body) == members[0] }
			for index in members {
				bodies[index].isInLoopOfCalls = isLoop
			}
			steps += orderRows(ofLoop: members)
		}
		GenerationWork.record(steps, by: .orderingRowsOfTypeBodies)
	}

	/// Orders the rows of bodies that call one another, or of the one body that is in no loop, and returns the work done.
	///
	/// A member takes what the members it calls read after what it reads outside the loop itself, by how many calls away the
	/// nearest reader is: first what a member it calls directly reads outside the loop, then what is one call further, and so
	/// on. Of rows equally far, the one an earlier declared call hands on comes first, and what one call hands on keeps the
	/// order the called function takes it in. No type has two bodies in a loop: what a `@Sendable` body calls is `@Sendable`
	/// too, so no call leads back to the plain one.
	///
	/// Each step goes one call up from the rows the last one ordered, so each row a call of the loop hands on is met once.
	private mutating func orderRows(ofLoop members: [Int]) -> Int {
		var steps = 0
		// What a level's function hands its closure is ordered already (`orderRowsOfPlaceBuilders()`).
		let isOrderedAlready = members.contains { member in
			if case .placeBuilder = bodies[member].kind {
				true
			} else {
				false
			}
		}
		guard !isOrderedAlready else { return steps }
		var memberByBody = [Int: Int]()
		for (member, index) in members.enumerated() {
			memberByBody[index] = member
			bodies[index].rowsInParameterOrder = rowsReadOutsideItsLoop(by: index, steps: &steps)
		}
		guard members.contains(where: { bodies[$0].rowsInParameterOrder.count < bodies[$0].rows.count }) else { return steps }
		// The calls of the loop that call each member: the calling member, the call, and its place as its type declares it.
		var callersByMember = [[(member: Int, call: Int, place: Int)]](repeating: [], count: members.count)
		for (member, index) in members.enumerated() {
			for (place, call) in callsAsDeclared(of: index).enumerated() {
				if let called = memberByBody[Int(bodies[index].calls[call].body)] {
					callersByMember[called].append((member, call, place))
				}
			}
		}
		// How many rows of each member are ordered, and which of its rows are.
		var orderedCounts = [Int](repeating: 0, count: members.count)
		var isOrdered = members.map { index in
			var isOrdered = [Bool](repeating: false, count: bodies[index].rows.count)
			for row in bodies[index].rowsInParameterOrder {
				isOrdered[Int(row)] = true
			}
			return isOrdered
		}
		var changed = Array(members.indices)
		while !changed.isEmpty {
			var handedOn = [Int: [(row: Int32, place: Int, position: Int)]]()
			for called in changed {
				let rows = bodies[members[called]].rowsInParameterOrder
				for caller in callersByMember[called] {
					let answers = bodies[members[caller.member]].calls[caller.call].answers
					for position in orderedCounts[called]..<rows.count {
						steps += 1
						if case let .row(row) = bodies[members[caller.member]].handedOn(answers[Int(rows[position])]), !isOrdered[caller.member][Int(row)] {
							handedOn[caller.member, default: []].append((row, caller.place, position))
						}
					}
				}
				orderedCounts[called] = rows.count
			}
			changed = handedOn.keys.sorted()
			for member in changed {
				for handed in handedOn[member, default: []].sorted(by: { ($0.place, $0.position) < ($1.place, $1.position) }) where !isOrdered[member][Int(handed.row)] {
					isOrdered[member][Int(handed.row)] = true
					bodies[members[member]].rowsInParameterOrder.append(handed.row)
				}
			}
		}
		return steps
	}

	/// The calls of the body `index`, in the order its type declares what they build, those of one member outermost first.
	private func callsAsDeclared(of index: Int) -> [Int] {
		// The closure captures two arrays, not the body, which it would copy.
		let (items, calls) = (bodies[index].items, bodies[index].calls)
		return calls.indices.sorted { (items[Int(calls[$0].spot)].dependency, $0) < (items[Int(calls[$1].spot)].dependency, $1) }
	}

	/// The rows the body `index` reads itself, in the order its type declares the reads, then those its calls out of its
	/// loop take, in the order its type declares what they build and each in the order of the type it builds.
	private func rowsReadOutsideItsLoop(by index: Int, steps: inout Int) -> [Int32] {
		let body = bodies[index]
		var isListed = [Bool](repeating: false, count: body.rows.count)
		var rows = [Int32]()
		func list(_ answer: TypeBody.Answer) {
			steps += 1
			if case let .row(row) = body.handedOn(answer), !isListed[Int(row)] {
				isListed[Int(row)] = true
				rows.append(row)
			}
		}
		for read in body.reads.sorted(by: { $0.dependency < $1.dependency }) {
			list(read.answer)
		}
		for item in body.items {
			if case let .place(use) = item.kind {
				list(.level(use))
			}
		}
		for call in callsAsDeclared(of: index) {
			let called = bodies[Int(body.calls[call].body)]
			steps += 1
			guard called.loopOfCalls != body.loopOfCalls else { continue }
			for row in called.rowsInParameterOrder {
				list(body.calls[call].answers[Int(row)])
			}
		}
		return rows
	}

	// MARK: What `@Sendable` functions capture

	/// Finds the members of each loop of builders that a `@Sendable` function makes: each `Sendable` builder, and each mate
	/// one of them makes again.
	private mutating func markLoopMembersMadeInSendableFunctions() {
		for index in bodies.indices {
			let body = bodies[index]
			var toVisit = body.items.indices.filter { body.items[$0].loop >= 0 && body.items[$0].property.propertyType.isSendable }
			if !toVisit.isEmpty {
				var matesByItem = [[Int]](repeating: [], count: body.items.count)
				for read in body.reads where read.spot < body.items.count {
					if case let .made(mate) = read.answer {
						matesByItem[Int(read.spot)].append(Int(mate))
					}
				}
				for call in body.calls {
					for case let .made(mate) in call.answers {
						matesByItem[Int(call.spot)].append(Int(mate))
					}
				}
				bodies[index].isMadeInSendableFunction = [Bool](repeating: false, count: body.items.count)
				while let member = toVisit.popLast() {
					guard !bodies[index].isMadeInSendableFunction[member] else { continue }
					bodies[index].isMadeInSendableFunction[member] = true
					toVisit += matesByItem[member]
				}
			}
			for (call, called) in body.calls.enumerated() {
				bodies[index].calls[call].isInSendableFunction = switch body.kind {
				case .type:
					body.items[Int(called.spot)].property.propertyType.isSendable || bodies[index].isMadeInSendableFunction(Int(called.spot))
				case .libraryCall, .placeBuilder:
					// The call hands each builder its level's function, formed where the call is. A `placeBuilder` makes no call.
					false
				case let .level(key):
					// The function a member forms is `@Sendable` where the library builds the level in a `@Sendable` function, or
					// the member's place is a `Sendable` builder. A function around the library's call takes nothing from the level.
					key.isSendable || body.members[Int(called.spot)].place?.property.propertyType.isSendable == true
				}
			}
		}
	}

	/// Marks each row a `@Sendable` function captures the value of: one a call inside such a function hands on, and one
	/// whose value a body beneath captures. The same for the closures that an `actor`’s initializer takes.
	private mutating func markCaptures() {
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		var toVisit = [(body: Int, row: Int, isByActor: Bool)]()
		func mark(_ answer: TypeBody.Answer, in index: Int, isByActor: Bool = false) {
			if case let .level(use) = answer {
				let use = bodies[index].levelUses[Int(use)]
				mark(use.answer, in: index, isByActor: isByActor)
				for field in use.fields {
					mark(bodies[index].reads[Int(field)].answer, in: index, isByActor: isByActor)
				}
			} else if let captured = row(answering: answer, in: index) {
				let row = bodies[captured.body].rows[captured.row]
				guard isByActor ? !row.isCapturedByActor : !row.isCaptured else { return }
				if isByActor {
					bodies[captured.body].rows[captured.row].isCapturedByActor = true
				} else {
					bodies[captured.body].rows[captured.row].isCaptured = true
				}
				toVisit.append((captured.body, captured.row, isByActor))
			}
		}
		for index in bodies.indices {
			for (call, called) in bodies[index].calls.enumerated() {
				callers[Int(called.body)].append((index, call))
				for answer in called.answers where bodies[index].captures(answer, for: called) {
					mark(answer, in: index)
				}
			}
			for read in bodies[index].reads where read.isInSendableClosure || bodies[index].isMadeInSendableFunction(Int(read.spot)) {
				mark(read.answer, in: index)
			}
			for read in bodies[index].reads where read.isInClosureSentToActor {
				mark(read.answer, in: index, isByActor: true)
			}
			for item in bodies[index].items where item.property.propertyType.isSendable {
				if case let .place(use) = item.kind {
					mark(.level(use), in: index)
				}
			}
		}
		while let (body, row, isByActor) = toVisit.popLast() {
			for (caller, call) in callers[body] {
				mark(bodies[caller].calls[call].answers[row], in: caller, isByActor: isByActor)
			}
		}
	}

	/// The body and its row that `answer`, in the body of index `index`, takes its value from, or `nil` where it takes it from
	/// no row.
	private func row(answering answer: TypeBody.Answer, in index: Int) -> RowOfBody? {
		switch answer {
		case let .row(row):
			RowOfBody(body: index, row: Int(row))
		case let .handed(call, row):
			RowOfBody(body: Int(bodies[Int(bodies[index].calls[Int(call)].body)].placeBuilder), row: Int(row))
		case .item, .made, .forwarded, .field, .level, .nothing, .notBoundYet:
			nil
		}
	}

	/// Hands `nil` where a library type is built again beneath an `actor` of its own tree, for what the library’s caller hands
	/// it only if available and a type on the way declares in another form under the same label.
	///
	/// What the caller hands is a parameter of the library’s initializer, which is not `sending`. Swift 6.2 refuses to hand
	/// an actor’s initializer anything that captures one (“sending 'c' risks causing data races”), so the value of the first
	/// round can’t reach the next. 2.4.6 finds the nearer declaration there, which has the wrong form, and hands `nil`.
	/// Where no type declares the label, 2.4.6 hands the value too, and the compiler refuses it.
	///
	/// It visits each answer of the module’s calls once, and each row at most once for each fact found of it, and nothing in a
	/// module that builds no actor.
	private mutating func handNothingToNextRoundBeneathActors() {
		guard bodies.contains(where: \.constructsActor) else { return }
		var steps = 0
		// The rows that take their value from each row, by body and row.
		var takers = bodies.map { [[(body: Int, call: Int, row: Int)]](repeating: [], count: $0.rows.count) }
		for index in bodies.indices {
			for (call, called) in bodies[index].calls.enumerated() {
				steps += 1 + called.answers.count
				for (row, answer) in called.answers.enumerated() {
					if case let .row(above) = answer {
						takers[index][Int(above)].append((Int(called.body), call, row))
					}
				}
			}
		}
		// What is known of each row that takes its value from the caller of a library’s initializer.
		var ways = bodies.map { [WaysFromInitializer](repeating: WaysFromInitializer(), count: $0.rows.count) }
		var toVisit = [(body: Int, row: Int)]()
		for root in roots {
			for called in bodies[root].calls {
				for (row, answer) in called.answers.enumerated() {
					if case .forwarded = answer {
						ways[Int(called.body)][row] = WaysFromInitializer(isReachedPastNoDeclaration: true)
						toVisit.append((Int(called.body), row))
					}
				}
			}
		}
		while let (index, row) = toVisit.popLast() {
			let body = bodies[index]
			let label = values[Int(body.rows[row].value)].property.label
			var handed = ways[index][row]
			handed.isBeneathActor = handed.isBeneathActor || body.constructsActor
			handed.isReachedPastNoDeclaration = handed.isReachedPastNoDeclaration && !body.items.contains { $0.property.label == label } && !body.forwarded.contains { $0.label == label }
			steps += 1 + takers[index][row].count + body.items.count + body.forwarded.count
			for taker in takers[index][row] {
				let known = ways[taker.body][taker.row]
				let joined = known.joined(with: handed)
				if joined != known {
					ways[taker.body][taker.row] = joined
					toVisit.append((taker.body, taker.row))
				}
			}
		}
		let typesOfRoots = Set(roots.map { bodies[$0].scope.instantiable.concreteInstantiable })
		for index in bodies.indices {
			for row in takers[index].indices {
				for taker in takers[index][row] where !bodies[taker.body].rows[taker.row].isRequired {
					let way = ways[taker.body][taker.row]
					if case .libraryCall = bodies[taker.body].kind, way.isBeneathActor, !way.isReachedPastNoDeclaration, typesOfRoots.contains(bodies[taker.body].scope.instantiable.concreteInstantiable) {
						bodies[index].calls[taker.call].answers[taker.row] = .nothing
						bodies[index].calls[taker.call].forms[taker.row] = []
					}
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// How the caller of a library’s initializer reaches a row: what is so on some way to it.
	private struct WaysFromInitializer: Equatable {
		var isBeneathActor = false
		/// Whether no type on some way to the row declares the row’s label itself.
		var isReachedPastNoDeclaration = false

		func joined(with other: WaysFromInitializer) -> WaysFromInitializer {
			WaysFromInitializer(isBeneathActor: isBeneathActor || other.isBeneathActor, isReachedPastNoDeclaration: isReachedPastNoDeclaration || other.isReachedPastNoDeclaration)
		}
	}

	/// Marks each row whose value goes to the initializer of an `actor` (`TypeBody.Row.isSentToActor`): each row of a body that
	/// constructs one, and each row above that hands its value to such a row.
	///
	/// The initializer takes the value itself, or inside what the body builds of it, such as an instance, a builder or what
	/// fills a library's open place. Swift takes the value away with it, unless what holds the value is `Sendable`. Where each
	/// holder’s declaration says so, the row is marked for that too (`TypeBody.Row.isSentOnlyInsideSendable`). Of any other
	/// holder SafeDI can’t know it. So a row that is only taken inside another value stays unmarked where a body on the way uses
	/// the value a second time, and so does each row beneath it that takes the value on.
	///
	/// It visits each call of the module once, and each row at most three times for each call of its body, and nothing in a
	/// module that builds no actor. The rows that hold a level have a rule of their own (`markLevelsSentToActors(_:ofActors:calledBy:)`).
	///
	/// A function of a mock may be handed a builder that holds an override the test passed. Nobody can give that away, so a
	/// mock’s function takes every builder plain: with `sending`, Swift 6.2 reports “sending value of non-Sendable type
	/// 'Instantiator<Service>' risks causing data races” at the call, also where the plain parameter compiles.
	private mutating func markRowsSentToActors(forMockGeneration: Bool) {
		let actors = bodies.indices.filter { bodies[$0].constructsActor }
		guard !actors.isEmpty else { return }
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		for index in bodies.indices {
			for (call, called) in bodies[index].calls.enumerated() {
				callers[Int(called.body)].append((index, call))
			}
		}
		var steps = 0
		var rowsTakenByActor = [Int: Set<Int>]()
		for index in actors {
			rowsTakenByActor[index] = rowsTaken(byInitializerOfActor: index, countingStepsIn: &steps)
		}
		if !forMockGeneration {
			markValuesSentToActors(rowsTakenByActor, ofActors: actors, calledBy: callers, countingStepsIn: &steps)
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		markLevelsSentToActors(rowsTakenByActor, ofActors: actors, calledBy: callers)
	}

	/// Marks each row whose value, and not a level, goes to the initializer of one of `actors`.
	/// - Parameter rowsTaken: The rows whose values each actor’s initializer takes (`rowsTaken(byInitializerOfActor:countingStepsIn:)`).
	private mutating func markValuesSentToActors(_ rowsTaken: [Int: Set<Int>], ofActors actors: [Int], calledBy callers: [[(body: Int, call: Int)]], countingStepsIn steps: inout Int) {
		var takenItself = Set<RowOfBody>()
		var toVisit = [RowOfBody]()
		for index in actors {
			for row in bodies[index].rows.indices where !holdsLevel(row, ofBody: index) && bodies[index].reads(ofRow: row).contains(where: { Int(bodies[index].reads[Int($0)].spot) == bodies[index].items.count }) {
				toVisit.append(RowOfBody(body: index, row: row))
			}
		}
		takenItself.formUnion(toVisit)
		while let taken = toVisit.popLast() {
			steps += 1 + callers[taken.body].count
			for (caller, call) in callers[taken.body] {
				guard let handed = row(answering: bodies[caller].calls[call].answers[taken.row], in: caller), takenItself.insert(handed).inserted else { continue }
				toVisit.append(handed)
			}
		}

		var takenInside = Set<RowOfBody>()
		var takenInsideSendable = Set<RowOfBody>()
		for index in actors {
			for row in bodies[index].rows.indices.filter({ !holdsLevel($0, ofBody: index) }).map({ RowOfBody(body: index, row: $0) }) where !takenItself.contains(row) {
				toVisit.append(row)
				if rowsTaken[index]?.contains(row.row) != true {
					takenInsideSendable.insert(row)
				}
			}
		}
		takenInside.formUnion(toVisit)
		var usedTwice = [RowOfBody]()
		while let taken = toVisit.popLast() {
			steps += 1 + callers[taken.body].count
			for (caller, call) in callers[taken.body] {
				guard let handed = row(answering: bodies[caller].calls[call].answers[taken.row], in: caller) else { continue }
				if bodies[handed.body].reads(ofRow: handed.row).count + usesByCalls(of: handed) > 1 {
					usedTwice.append(taken)
				} else if !takenItself.contains(handed), takenInside.insert(handed).inserted {
					toVisit.append(handed)
					if takenInsideSendable.contains(taken) {
						takenInsideSendable.insert(handed)
					}
				}
			}
		}
		while let taken = usedTwice.popLast() {
			guard takenInside.remove(taken) != nil else { continue }
			steps += 1 + usesByCalls(of: taken)
			usedTwice += rowsTaking(taken)
		}

		for taken in takenItself.union(takenInside) {
			bodies[taken.body].rows[taken.row].isSentToActor = true
			bodies[taken.body].rows[taken.row].isSentOnlyInsideSendable = takenInsideSendable.contains(taken)
		}
	}

	/// Marks each row whose level goes to the initializer of an `actor`, because what the initializer takes holds on to the
	/// level, and then the reads that such rows take (`TypeBody.LevelUse.isSentToActor`). A level read from a member is made for
	/// the read, so unlike another value it may go to an actor however often its row is read.
	///
	/// It visits each call of the module once, and each row at most once for each call of its body.
	/// - Parameter rowsTaken: The rows whose values each actor’s initializer takes (`rowsTaken(byInitializerOfActor:countingStepsIn:)`).
	///   A level that only instances of `Sendable` types hold on to stays where it is.
	private mutating func markLevelsSentToActors(_ rowsTaken: [Int: Set<Int>], ofActors actors: [Int], calledBy callers: [[(body: Int, call: Int)]]) {
		var toVisit = [RowOfBody]()
		/// Marks the row that `answer` takes a level from, where what the answer is handed to holds on to that level.
		/// - Parameter closuresReadMembers: Whether the closure of a builder or a lazy wrapper calls the level's member itself.
		func mark(_ answer: TypeBody.Answer, for spot: Int32, closuresReadMembers: Bool, in index: Int) {
			if case let .level(use) = answer {
				let use = bodies[index].levelUses[Int(use)]
				let isConstant = bodies[index].items[Int(spot)].property.propertyType.isConstant
				guard !use.callsClosure, use.isOfLevelItself || !isConstant && closuresReadMembers else { return }
			}
			guard let sent = row(answering: bodies[index].handedOn(answer), in: index), values[Int(bodies[sent.body].rows[sent.row].value)].holdsPlainLevel, !bodies[sent.body].rows[sent.row].isSentToActor else { return }
			bodies[sent.body].rows[sent.row].isSentToActor = true
			toVisit.append(sent)
		}
		var steps = 0
		for index in actors {
			for call in bodies[index].calls {
				steps += 1 + call.answers.count
				for answer in call.answers {
					// A level that only instances of `Sendable` types hold on to stays where it is.
					if case let .row(row) = bodies[index].handedOn(answer), rowsTaken[index]?.contains(Int(row)) != true {
						continue
					}
					mark(answer, for: call.spot, closuresReadMembers: false, in: index)
				}
			}
			steps += bodies[index].items.count
			for item in bodies[index].items {
				if case let .place(use) = item.kind {
					// The member of a place held in a builder returns the builder.
					mark(.level(use), for: bodies[index].levelUses[Int(use)].spot, closuresReadMembers: !item.property.propertyType.isAnyInstantiator, in: index)
				}
			}
		}
		if !toVisit.isEmpty {
			while let taken = toVisit.popLast() {
				steps += 1 + callers[taken.body].count
				for (caller, call) in callers[taken.body] {
					let made = bodies[caller].calls[call]
					mark(made.answers[taken.row], for: made.spot, closuresReadMembers: bodies[caller].constructsActor, in: caller)
				}
			}
			for index in bodies.indices {
				for call in bodies[index].calls {
					steps += 1 + call.answers.count
					for (row, answer) in call.answers.enumerated() {
						if case let .level(use) = answer, bodies[Int(call.body)].rows[row].isSentToActor {
							bodies[index].levelUses[Int(use)].isSentToActor = true
						}
					}
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	private func holdsLevel(_ row: Int, ofBody body: Int) -> Bool {
		values[Int(bodies[body].rows[row].value)].level != nil
	}

	/// The rows of the body of index `index`, which constructs an `actor`, whose values its initializer takes, themselves or
	/// inside other values.
	///
	/// Swift takes all of a group of values that may refer to one another. What one call is handed is such a group, and what it
	/// builds joins the group unless its type is `Sendable`, which SafeDI knows of a type that declares it
	/// (`Instantiable.isDeclaredSendable`) or is on the main actor (`Instantiable.attributesNameMainActor`). A `Sendable` value
	/// is in no group.
	///
	/// It visits each answer of the body’s calls and each of its reads once, which `steps` counts.
	private func rowsTaken(byInitializerOfActor index: Int, countingStepsIn steps: inout Int) -> Set<Int> {
		let body = bodies[index]
		// The items built by a type that is `Sendable` by what its declaration says, whatever type the item is declared as.
		var builtBySendableType = Set<Int32>()
		// Those of a type that declares itself `Sendable`, and that are declared as that type, not as a protocol it fulfills or
		// a type that erases it.
		var declaredSendable = Set<Int32>()
		for call in body.calls {
			let called = bodies[Int(call.body)]
			let property = body.items[Int(call.spot)].property
			let instantiable = called.scope.instantiable
			guard !called.formsLevel, property.propertyType.isConstant, instantiable.isDeclaredSendable || instantiable.attributesNameMainActor else { continue }
			builtBySendableType.insert(call.spot)
			if instantiable.isDeclaredSendable, property.typeDescription.unwrapped == instantiable.concreteInstantiable {
				declaredSendable.insert(call.spot)
			}
		}
		// The body’s items, and then its rows.
		var groups = DisjointGroups(elementCount: body.items.count + body.rows.count)
		func element(readBy answer: TypeBody.Answer) -> Int? {
			switch answer {
			case let .item(item), let .made(item):
				declaredSendable.contains(item) || body.items[Int(item)].property.propertyType.isSendable ? nil : Int(item)
			case let .row(row):
				values[Int(body.rows[Int(row)].value)].property.propertyType.isSendable ? nil : body.items.count + Int(row)
			case let .level(use):
				if case let .row(row) = body.levelUses[Int(use)].answer, body.levelUses[Int(use)].isOfLevelItself, !body.levelUses[Int(use)].callsClosure, values[Int(body.rows[Int(row)].value)].holdsPlainLevel {
					body.items.count + Int(row)
				} else {
					nil
				}
			case .forwarded, .field, .handed, .nothing, .notBoundYet:
				nil
			}
		}
		/// Whether `element` is an instance from above. An actor takes none unless its type is `Sendable`, so it joins no others.
		func isInstanceFromAbove(_ element: Int) -> Bool {
			element >= body.items.count && !holdsLevel(element - body.items.count, ofBody: index) && values[Int(body.rows[element - body.items.count].value)].property.propertyType.isConstant
		}
		for call in body.calls {
			steps += 1 + call.answers.count
			let handed = call.answers.compactMap(element(readBy:))
			if builtBySendableType.contains(call.spot) {
				groups.join(handed.filter { !isInstanceFromAbove($0) })
			} else {
				groups.join([Int(call.spot)] + handed)
			}
		}
		// The initializer takes each item, and what it reads itself.
		var takenValues = body.items.indices.compactMap { element(readBy: .item(Int32($0))) }
		for read in body.reads {
			steps += 1
			guard let element = element(readBy: read.answer) else { continue }
			if Int(read.spot) == body.items.count {
				takenValues.append(element)
			} else {
				groups.join([Int(read.spot), element])
			}
		}
		let takenGroups = Set(takenValues.map { groups.group(of: $0) })
		return Set(body.rows.indices.filter { takenGroups.contains(groups.group(of: body.items.count + $0)) })
	}

	/// How many calls hand on the value of `taken`.
	private func usesByCalls(of taken: RowOfBody) -> Int {
		let body = bodies[taken.body]
		return body.uses(ofRow: taken.row).count + (body.handedUses.isEmpty ? 0 : body.handedUses[taken.row].count)
	}

	/// The rows of other bodies that take their value from `taken`, one for each call that hands it on.
	private func rowsTaking(_ taken: RowOfBody) -> [RowOfBody] {
		let body = bodies[taken.body]
		return body.uses(ofRow: taken.row).map { RowOfBody(body: Int(body.calls[Int($0.call)].body), row: Int($0.row)) }
			+ (body.handedUses.isEmpty ? [] : body.handedUses[taken.row]).map { RowOfBody(body: Int(bodies[Int($0.body)].calls[Int($0.call)].body), row: Int($0.row)) }
	}

	/// Elements, by index, in groups that each start with one element and join.
	private struct DisjointGroups {
		private var parents: [Int]

		init(elementCount: Int) {
			parents = Array(0..<elementCount)
		}

		/// The element that stands for the group `element` is in. It shortens the way there by half each time, so that joining and
		/// asking stay logarithmic at most.
		mutating func group(of element: Int) -> Int {
			var element = element
			while parents[element] != element {
				parents[element] = parents[parents[element]]
				element = parents[element]
			}
			return element
		}

		mutating func join(_ elements: [Int]) {
			guard let first = elements.first else { return }
			for element in elements.dropFirst() {
				parents[group(of: element)] = group(of: first)
			}
		}
	}

	/// A row of a body, by the indexes of both.
	private struct RowOfBody: Hashable {
		let body: Int
		let row: Int
	}

	/// Finds the levels whose functions read nothing from the code around them (`TypeBody.isDeclaredOncePerModule`): those
	/// that read nothing themselves and call none that does.
	private mutating func findFunctionsDeclaredOncePerModule() {
		var callersByLevel = [Int: [Int]]()
		var reading = [Int]()
		for index in bodies.indices where bodies[index].placeBuilder >= 0 {
			bodies[index].isDeclaredOncePerModule = true
			if !bodies[index].rows.isEmpty {
				reading.append(index)
			}
			for call in bodies[index].calls where call.body != bodies[index].placeBuilder {
				callersByLevel[Int(call.body), default: []].append(index)
			}
		}
		while let index = reading.popLast() {
			if bodies[index].isDeclaredOncePerModule {
				bodies[index].isDeclaredOncePerModule = false
				reading += callersByLevel[index] ?? []
			}
		}
	}
}

extension TypeBody {
	/// `answer`, or, for a use of a level, what answers the level that is used.
	func handedOn(_ answer: Answer) -> Answer {
		if case let .level(use) = answer {
			levelUses[Int(use)].answer
		} else {
			answer
		}
	}

	func isMadeInSendableFunction(_ item: Int) -> Bool {
		isMadeInSendableFunction.indices.contains(item) && isMadeInSendableFunction[item]
	}
}
