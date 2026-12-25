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
	/// - Throws: What an initializer's arguments throw, and an error for a library's place that is left unfilled though the
	///   module may hold a type for it (`PlaceWithoutFillError`).
	init(of declarations: TypeFactsModuleDeclarations, boundByRoots: [TypeBody.RootBindings], closuresOfTakenValues: [Property: Property] = [:], declaredTypeNames: DeclaredTypeNames, instantiables: [TypeDescription: Instantiable]) throws {
		self.instantiables = instantiables
		labelsReadAsLazyWrappers = Self.labelsReadAsLazyWrappers(in: declarations)
		positionsAsFirstReached = positionsAsFirstReached(in: declarations)
		var pending = [(body: Int, declaration: Int)]()
		for (position, root) in declarations.roots.enumerated() {
			let boundByRoot = boundByRoots.indices.contains(position) ? boundByRoots[position] : TypeBody.RootBindings()
			roots.append(index(of: root, in: declarations, isSendable: false, isRoot: true, boundByRoot: boundByRoot, pending: &pending))
		}
		// The first root's bodies come first.
		pending.reverse()
		while let next = pending.popLast() {
			try bind(next.body, as: next.declaration, in: declarations, closuresOfTakenValues: closuresOfTakenValues, declaredTypeNames: declaredTypeNames, pending: &pending)
		}
		readLevelsThroughWidestCalls(in: declarations)
		settleReads(handsOverridesInLoops: declarations.forMockGeneration)
		if declarations.forMockGeneration {
			readParametersOfItemsBoundLater()
			let withoutValue = answersWithoutValue()
			let rowsNotHandedOn = withoutValue.answers.compactMap { answer -> RowOfBody? in
				guard case let .row(above) = bodies[answer.body].calls[answer.call].answers[answer.row] else { return nil }
				return RowOfBody(body: answer.body, row: Int(above))
			}
			let secondRows = splitRows(withoutValue.rowsReadBeneath, exceptFor: withoutValue.rowsHidden)
			for (body, call, row, isForAllBeneath) in withoutValue.answers {
				let called = RowOfBody(body: Int(bodies[body].calls[call].body), row: row)
				for row in [row] + (isForAllBeneath ? secondRows[called].map { [Int($0)] } ?? [] : []) {
					bodies[body].calls[call].answers[row] = .nothing
					bodies[body].calls[call].forms[row] = []
				}
			}
			leaveOutUnusedRows(rowsNotHandedOn)
			leaveOutOverridesOfUnprovidedValues()
			joinRowsAnsweredAlike()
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
		findFunctionsDeclaredOncePerModule()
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

	/// What a mock's construction of a type adds to what makes two bodies one; the same for every body of the app's own code.
	private struct ConstructionKey: Hashable {
		init(of construction: TypeBody.MockConstruction) {
			usesHandWrittenMock = construction.usesHandWrittenMock
			builtAs = construction.builtAs
			isErasedToBuiltAs = construction.isErasedToBuiltAs
		}

		/// A mock builds a type with its hand-written mock method where the method's type fits the property.
		let usesHandWrittenMock: Bool
		/// A mock's function of a type without a configuration returns the type its property asks for.
		let builtAs: TypeDescription?
		let isErasedToBuiltAs: Bool
	}

	/// What makes two bodies one: facts of what the body is made of, never the way to it.
	private enum Key: Hashable {
		/// The body of a type, or of a library's call, by its record. A root another root builds has a body of its own as the
		/// root it is, which constructs nothing.
		case type(ObjectIdentifier, isSendable: Bool, isRoot: Bool, construction: ConstructionKey)
		/// A level of a library, by the facts of the levels that lead back to it (`LibraryLevelGroup`), for every call that
		/// gives it the same ones.
		case level(LibraryLevel, group: Int, isSendable: Bool)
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
		/// The places of each case beside the one the call holds, by the case as a place spells it
		/// (`SeamSignature.Hole.fillCaseKey`), one for each path of the library's tree to it, in the library's order
		/// (`SeamCall.EveryPlace`): empty where the call holds every place.
		let everyPlaceByCase: [String: [SeamSignature.Hole]]
		/// The type each hole type's places build as the call's builder of that hole type spells it, which a level's carrier
		/// is generic over (`SeamSignature.Builder.parameterType`'s innermost generic argument).
		let builtTypeByHoleType: [SeamSignature.HoleType: TypeDescription]
		/// Each level's place among those of the call, as a walk from the library's builders, in place order, through each
		/// level's cases, in theirs, first meets it.
		let positionByLevel: [SeamSignature.ScopeEnum.Key: Int32]
		/// The levels whose places a `@Sendable` function fills, of the level's enum or of one its cases lead to.
		let levelsFilledInSendableFunctions: Set<SeamSignature.ScopeEnum.Key>
		let reach: LibraryCallReach
		/// The group each level the call's functions form is in (`groups`), by its index.
		var groupByLevel = [LibraryLevel: Int]()

		/// What fills the place `enumCase` is, where it is one: a call holds one place of a case
		/// (`SeamSignature.placesHandedToCallers(onePlacePerCase:)`), or the first of two its library spells differently.
		func fill(of enumCase: SeamSignature.ScopeEnum.Case) -> (declaration: Int, hole: SeamSignature.Hole)? {
			enumCase.placeSites.lazy.compactMap { fillsBySite[$0] }.first
		}

		/// Every place of `enumCase` the call fills.
		func everyPlace(of enumCase: SeamSignature.ScopeEnum.Case) -> [SeamSignature.Hole] {
			enumCase.placeSites.compactMap { fillsBySite[$0]?.hole }.flatMap { everyPlaceByCase[$0.fillCaseKey] ?? [$0] }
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

	private struct MockConstructionKey: Hashable {
		/// The type's record, which the module's declarations hold while the bodies are made.
		let record: ObjectIdentifier
		let construction: TypeFactsConstruction
	}

	/// How a mock builds each type, but for the type a property asks for: made at the first call of a type and asked by key
	/// alone, so a type's arguments and children are read once, however many properties build it.
	private var mockConstructions = [MockConstructionKey: TypeBody.MockConstruction]()

	private var indexByKey = [Key: Int32]()
	private struct Spelling: Hashable {
		let value: Int32
		let type: String
	}

	private var indexByValue = [TypeBody.ReadValue: Int32]()
	private var indexBySpelling = [Spelling: Int32]()

	/// Where a body binds a label: its items, in build order, then what it is forwarded.
	enum Binding {
		case item(Int32)
		case forwarded(Int32)
	}

	/// What a body being added holds until its reads are settled.
	private struct Unsettled {
		var bindingsByLabel = [String: [Binding]]()
		/// The bindings of each label the body binds more than once, by each property that a read of them may ask for. A mock
		/// root binds a label once for each type its types ask for, so a read that tried them all would grow with those types.
		/// At most three elements for each binding.
		var bindingsByProperty = [Property: [Binding]]()
		/// The reads of what the type instantiates and nothing in the module builds, by label. A mock takes these values.
		var readsOfTakenValues = [String: Int]()
		var rowByValue = [Int32: Int32]()
		var callers = [(body: Int, call: Int)]()
	}

	private mutating func index(of declaration: Int, in declarations: TypeFactsModuleDeclarations, isSendable: Bool, isRoot: Bool, boundByRoot: TypeBody.RootBindings = TypeBody.RootBindings(), pending: inout [(body: Int, declaration: Int)]) -> Int {
		let scope = declarations.graph.nodes[declaration].scope
		let mockConstruction = declarations.forMockGeneration && !isRoot ? mockConstruction(of: declaration, in: declarations) : TypeBody.MockConstruction()
		let key = Key.type(ObjectIdentifier(scope.identity), isSendable: isSendable, isRoot: isRoot, construction: ConstructionKey(of: mockConstruction))
		if let index = indexByKey[key] {
			return Int(index)
		} else {
			let index = bodies.count
			indexByKey[key] = Int32(index)
			// The body holds the scope, so no other record takes the address its key names.
			bodies.append(TypeBody(scope: scope, isSendable: isSendable, isRoot: isRoot, kind: !isRoot && scope.seamCall != nil ? .libraryCall : .type, mockConstruction: mockConstruction, boundByRoot: boundByRoot))
			pending.append((index, declaration))
			return index
		}
	}

	/// The index of the body of `level`, which the call made at `declaration` reaches: that of the first call that gives the
	/// level's group the same facts.
	private mutating func index(ofLevel level: LibraryLevel, inCall declaration: Int, in declarations: TypeFactsModuleDeclarations, isSendable: Bool, pending: inout [(body: Int, declaration: Int)]) -> Int {
		let group = placesByCall[declaration]?.groupByLevel[level] ?? -1
		let key = Key.level(level, group: group, isSendable: isSendable)
		if let index = indexByKey[key] {
			return Int(index)
		} else {
			let scope = declarations.graph.nodes[declaration].scope
			let index = bodies.count
			indexByKey[key] = Int32(index)
			var body = TypeBody(scope: scope, isSendable: isSendable, isRoot: false, kind: .level(level.key))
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
	private mutating func mockConstruction(of declaration: Int, in declarations: TypeFactsModuleDeclarations) -> TypeBody.MockConstruction {
		let node = declarations.graph.nodes[declaration]
		let construction = TypeFactsGraph.construction(of: node, forMockGeneration: true)
		let key = MockConstructionKey(record: ObjectIdentifier(node.scope.identity), construction: construction)
		var mockConstruction = TypeBody.MockConstruction()
		if let found = mockConstructions[key] {
			mockConstruction = found
		} else {
			mockConstruction.usesHandWrittenMock = construction == .handWrittenMock
			mockConstruction.fieldArguments = NodeRecords.mockConfigurationFieldArguments(of: node.scope.instantiable, builtBy: construction)
			mockConstruction.hasConfiguration = !mockConstruction.fieldArguments.isEmpty || declarations.graph.edges(from: declaration).contains { child in
				let child = declarations.graph.nodes[Int(child)]
				return child.key.leaf == .none && !child.scope.isUnavailableDependency
			}
			mockConstructions[key] = mockConstruction
		}
		if !mockConstruction.hasConfiguration, let type = node.property?.typeDescription.asInstantiatedTypeSpelledAsDeclared, type != node.scope.instantiable.concreteInstantiable {
			mockConstruction.builtAs = type
			mockConstruction.isErasedToBuiltAs = node.key.erasedToConcreteExistential
		}
		return mockConstruction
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
		let valueIndex = index(of: TypeBody.ReadValue(property: unwrapped, acceptsOptional: onlyIfAvailable || property.typeDescription.isOptional, isUnprovidedInSendableFunction: isUnprovided && isInSendableFunction, isGivenOnlyByOverride: isUnprovided))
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

	// MARK: What a body binds, reads and calls

	private mutating func bind(_ index: Int, as declaration: Int, in declarations: TypeFactsModuleDeclarations, closuresOfTakenValues: [Property: Property], declaredTypeNames: DeclaredTypeNames, pending: inout [(body: Int, declaration: Int)]) throws {
		switch bodies[index].kind {
		case .type, .placeBuilder:
			// What a level's function takes for what its places hold (`placeBuilder`) builds nothing itself, so none is bound.
			break
		case .libraryCall:
			return try bindLibraryCall(index, as: declaration, in: declarations, pending: &pending)
		case let .level(level):
			return bindLevel(index, LibraryLevel(key: level, takesPlaceBuilder: bodies[index].placeBuilder >= 0), ofCall: declaration, in: declarations, pending: &pending)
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
		let children = Self.children(of: declaration, boundBy: body, in: declarations)
		let bindsForTypesBeneath = declarations.forMockGeneration && body.isRoot
		let propertiesOfChildren = bindsForTypesBeneath
			? Set(children.compactMap { declarations.graph.nodes[$0.declaration].property })
			: []
		var bound = Set<Property>()
		var firstMemberByLoop = [Int32: Int32]()
		if !closuresOfTakenValues.isEmpty, !body.isRoot {
			let built = Set(children.compactMap { declarations.graph.nodes[$0.declaration].property })
			for (position, dependency) in instantiable.dependencies.enumerated() where dependency.isInstantiated && !built.contains(dependency.property) {
				guard let closure = closuresOfTakenValues[dependency.property] else { continue }
				bound.insert(dependency.property)
				let spot = body.items.count
				body.items.append(TypeBody.Item(property: dependency.property, kind: .evaluated(of: closure, read: Int32(body.reads.count)), dependency: Int32(position), loop: -1))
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
			var labeled = dependencyByLabel[property.label]
			if bindsForTypesBeneath, let position = labeled, instantiable.dependencies[Int(position)].property != property, propertiesOfChildren.contains(instantiable.dependencies[Int(position)].property) {
				labeled = nil
			}
			guard let dependency = labeled ?? (bindsForTypesBeneath ? Int32(instantiable.dependencies.count) : nil) else { continue }
			let spot = Int32(body.items.count)
			var loop = child.loop
			if loop >= 0 {
				loop = firstMemberByLoop[loop] ?? spot
				firstMemberByLoop[child.loop] = loop
			}
			switch node.key.leaf {
			case .hole:
				// Only a library type's own tree holds an open place, and no module with a library type is built here: a hole
				// of a module that calls a library is a property instantiated only if available that no type fulfills, which
				// a root's tree binds to `nil` (`DependencyTreeGenerator.unavailableDependency(_:)`).
				body.items.append(TypeBody.Item(property: property, kind: .unavailable, dependency: dependency, loop: -1))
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
				let called = self.index(of: child.declaration, in: declarations, isSendable: body.isSendable || property.propertyType.isSendable, isRoot: false, pending: &pending)
				body.items.append(TypeBody.Item(property: property, kind: .built(body: Int32(called), call: Int32(body.calls.count), isErased: node.key.erasedToConcreteExistential && bodies[called].mockConstruction.builtAs == nil), dependency: dependency, loop: loop))
				body.calls.append(TypeBody.Call(spot: spot, body: Int32(called)))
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
		if bindsForTypesBeneath {
			for (spot, item) in body.items.enumerated() {
				let dependency = Int(item.dependency)
				if !instantiable.dependencies.indices.contains(dependency) || !instantiable.dependencies[dependency].declares(item.property) {
					body.items[spot].origin = .madeForTypesBeneath
				}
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
			(child: child, place: declarations.graph.nodes[child.declaration].property.flatMap { body.placesOfChildren[$0] } ?? TypeBody.ChildPlace(position: children.count, loop: -1))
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

	/// Binds a call of another module's library type: one item for each builder of the library, in place order, which calls
	/// the function of the builder's level, then the parameters of the tier the call reaches, read from above.
	private mutating func bindLibraryCall(_ index: Int, as declaration: Int, in declarations: TypeFactsModuleDeclarations, pending: inout [(body: Int, declaration: Int)]) throws {
		var body = bodies[index]
		// Only a scope with a library call is a call's body (`index(of:in:isSendable:isRoot:level:pending:)`).
		guard let call = body.scope.seamCall else { return }
		var places = places(of: call, at: declaration, in: declarations)
		places.groupByLevel = try groupLevels(of: call, at: declaration, in: declarations, places: places)
		placesByCall[declaration] = places
		for builder in places.builders {
			let level = self.index(ofLevel: LibraryLevel(key: builder.enumKey, takesPlaceBuilder: false), inCall: declaration, in: declarations, isSendable: body.isSendable || builder.enumKey.isSendable, pending: &pending)
			let spot = Int32(body.items.count)
			body.items.append(TypeBody.Item(property: Self.memberProperty(label: builder.label, forming: builder.enumKey), kind: .built(body: Int32(level), call: Int32(body.calls.count), isErased: false), dependency: spot, loop: -1))
			body.calls.append(TypeBody.Call(spot: spot, body: Int32(level)))
		}
		try readInitializerArguments(of: &body)
		let labelsTakenInSendableClosures = Set(call.parameters.filter { $0.deferral == .deferred(isSendable: true) }.map(\.property.label))
		for read in body.reads.indices where labelsTakenInSendableClosures.contains(values[Int(body.reads[read].value)].property.label) {
			body.reads[read].isInSendableClosure = true
		}
		GenerationWork.record(1 + body.items.count + 2 * body.reads.count, by: .bindingTypeBodies)
		bodies[index] = body
	}

	/// Binds a level of a library a call reaches: for each case of its enum, in order, the fill of the case's place, the
	/// level the case holds, or nothing, beside what the library hands at the case. What it reads of the call beside the
	/// level's facts (`LibraryLevelFacts`) is the declaration of each fill and the place it fills, which the facts name.
	private mutating func bindLevel(_ index: Int, _ level: LibraryLevel, ofCall declaration: Int, in declarations: TypeFactsModuleDeclarations, pending: inout [(body: Int, declaration: Int)]) {
		var body = bodies[index]
		guard let places = placesByCall[declaration], let scopeEnum = places.enumsByKey[level.key], groups.indices.contains(body.levelGroup), let facts = groups[body.levelGroup].facts.factsByLevel[level] else { return }
		var steps = 1
		for (enumCase, caseFacts) in zip(scopeEnum.cases, facts.cases) {
			let spot = Int32(body.items.count)
			var place: SeamSignature.Hole?
			// What the member calls, each in the closure the one before it takes (`TypeBody.Call`).
			var called = [Int]()
			if caseFacts.fill != nil, let fill = places.fill(of: enumCase) {
				place = fill.hole
				// The level builds the fill's type, so the file imports what names it.
				body.fulfillers.formUnion(TypeFactsImports.fulfillers(of: declarations.graph.nodes[fill.declaration], buildingMock: false))
				called = [self.index(of: fill.declaration, in: declarations, isSendable: body.isSendable || fill.hole.property.propertyType.isSendable, isRoot: false, pending: &pending)]
			}
			var isInSendableFunction = body.isSendable
			for held in Self.levelsHeld(by: enumCase, of: level) {
				called.append(self.index(ofLevel: held, inCall: declaration, in: declarations, isSendable: isInSendableFunction || held.key.isSendable, pending: &pending))
				isInSendableFunction = isInSendableFunction || places.levelsFilledInSendableFunctions.contains(held.key)
			}
			if level.takesPlaceBuilder {
				// What the places hold is the caller's.
				called.append(Int(body.placeBuilder))
			}
			steps += 1 + called.count + caseFacts.fields.count + caseFacts.labelsPassingWrappers.count + caseFacts.loopParameters.count
			body.members.append(TypeBody.Member(
				fields: caseFacts.fields.map { field in
					field.memoType.map { Property(label: field.property.label, typeDescription: $0) } ?? field.property
				},
				handedWrappers: caseFacts.fields.map(\.handedWrapper),
				labelsPassingWrappers: caseFacts.labelsPassingWrappers,
				loopParameters: caseFacts.loopParameters,
				place: place,
			))
			let property = place?.property ?? Self.memberProperty(label: enumCase.name, forming: level.key)
			if let first = called.first {
				let firstCall = Int32(body.calls.count)
				// A fill of an erased place is wrapped in the place's type.
				body.items.append(TypeBody.Item(property: property, kind: .built(body: Int32(first), call: firstCall, isErased: place?.erasedToConcreteExistential ?? false), dependency: spot, loop: -1))
				for (position, index) in called.enumerated() {
					let placeBuilder = Int(bodies[index].placeBuilder)
					body.calls.append(TypeBody.Call(
						spot: spot,
						body: Int32(index),
						within: (0..<Int32(position)).map { firstCall + $0 },
						handsSendableClosure: position < called.count - 1 && placeBuilder >= 0 && bodies[placeBuilder].isSendable,
					))
				}
			} else {
				body.items.append(TypeBody.Item(property: property, kind: .unavailable, dependency: spot, loop: -1))
			}
		}
		GenerationWork.record(steps, by: .bindingTypeBodies)
		bodies[index] = body
	}

	// MARK: Which calls share a level's function

	/// The group of each level the functions of `call`, made at `declaration`, form: by the facts of the levels that lead
	/// back to one another, and of the groups they hold (`LibraryLevelGroup`). The work grows with the levels, the cases and the
	/// values the called library's file lists.
	private mutating func groupLevels(of call: SeamCall, at declaration: Int, in declarations: TypeFactsModuleDeclarations, places: CallPlaces) throws -> [LibraryLevel: Int] {
		var levels = places.builders.map { LibraryLevel(key: $0.enumKey, takesPlaceBuilder: false) }.uniqued()
		var indexByLevel = [LibraryLevel: Int]()
		for (index, level) in levels.enumerated() {
			indexByLevel[level] = index
		}
		var arrows = [Set<Int>]()
		var labelsHandedInLibrarysWrappers = Set<String>()
		let calledType = places.reach.calledType
		var steps = 0
		while arrows.count < levels.count {
			let level = levels[arrows.count]
			var held = Set<Int>()
			for enumCase in places.enumsByKey[level.key]?.cases ?? [] {
				// The first is enough, whichever a walk of the calls meets first: a place left unfilled because the module doesn't
				// list another keeps `nil`, so only a fault of SafeDI's leads here, which the message asks to be told of.
				guard level.takesPlaceBuilder || !isLeftUnfilled(enumCase, by: call, places: places) else {
					throw PlaceWithoutFillError(label: enumCase.name, library: declarations.graph.nodes[declaration].scope.instantiable)
				}
				for heldLevel in Self.levelsHeld(by: enumCase, of: level) {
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
				factsByLevel[level] = facts(of: level, in: call, places: places, labelsHandedInLibrarysWrappers: labelsHandedInLibrarysWrappers, groupByLevel: groupByLevel, declarations: declarations, steps: &steps)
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
	private func isLeftUnfilled(_ enumCase: SeamSignature.ScopeEnum.Case, by call: SeamCall, places: CallPlaces) -> Bool {
		guard !enumCase.placeSites.isEmpty, places.fill(of: enumCase) == nil else { return false }
		let holes = enumCase.placeSites.compactMap { call.calledBuilders.holeBySite[$0] }
		return holes.isEmpty || holes.contains { hole in
			DependencyTreeGenerator.fulfillingInstantiable(of: hole, in: instantiables) != nil && hole.typesToOwner.allSatisfy { instantiables.declaration(of: $0) != nil }
		}
	}

	/// The facts of `level` as `call` reaches it. A level it holds that has no group yet leads back to it.
	private func facts(of level: LibraryLevel, in call: SeamCall, places: CallPlaces, labelsHandedInLibrarysWrappers: Set<String>, groupByLevel: [LibraryLevel: Int], declarations: TypeFactsModuleDeclarations, steps: inout Int) -> LibraryLevelFacts? {
		guard let scopeEnum = places.enumsByKey[level.key] else { return nil }
		let calledType = places.reach.calledType
		return LibraryLevelFacts(
			enumType: scopeEnum.type,
			builtType: level.takesPlaceBuilder ? nil : places.builtTypeByHoleType[level.key.holeType] ?? level.key.holeType.builtType,
			isPlaceBuilderSendable: level.takesPlaceBuilder && places.levelsFilledInSendableFunctions.contains(level.key),
			cases: scopeEnum.cases.map { enumCase in
				let fields = enumCase.values?.fields ?? []
				var fill: LibraryLevelFacts.Fill?
				if !level.takesPlaceBuilder, let filling = places.fill(of: enumCase) {
					fill = LibraryLevelFacts.Fill(
						record: ObjectIdentifier(declarations.graph.nodes[filling.declaration].scope.identity),
						property: filling.hole.property,
						isErased: filling.hole.erasedToConcreteExistential,
						ownerType: filling.hole.ownerType,
						isBuiltBySendableBuilder: filling.hole.enumPlace?.isBuiltBySendableBuilder == true,
						isHandedItsOwnLabel: filling.hole.fields.contains { $0.property.label == filling.hole.property.label },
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
							for takingType in typesNamed(takingType, onTheWayTo: place, inCallOf: calledType) {
								let parameter = TypeBody.LoopParameter(property: field.property, takingType: takingType)
								if !loopParameters.contains(parameter) {
									loopParameters.append(parameter)
								}
							}
						}
					}
				}
				return LibraryLevelFacts.Case(
					name: enumCase.name,
					memberValuesTypeName: scopeEnum.takesValuesPositionally ? nil : enumCase.memberValuesTypeName,
					isLetChildOfCarrier: enumCase.isLetChildOfCarrier(inSendableEnum: level.key.isSendable),
					isHeldInInstantiator: enumCase.isHeldInInstantiator,
					carrierUse: call.calledBuilders.carrierUse(ofEnum: scopeEnum, count: fields.count),
					fields: fields.map { field in
						LibraryLevelFacts.Field(property: field.property, memoType: field.memoType, handedWrapper: Self.handedWrapper(of: field, inCallOf: calledType))
					},
					labelsPassingWrappers: labelsPassingWrappers.subtracting(labelsTakingWrappers),
					loopParameters: loopParameters,
					fill: fill,
					held: Self.levelsHeld(by: enumCase, of: level).map { held in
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
			let builtType = bodies[index].placeBuilder >= 0
				? .simple(name: ReservedName.levelBuiltTypeName, generics: [])
				: places.builtTypeByHoleType[scopeEnum.key.holeType] ?? scopeEnum.key.holeType.builtType
			bodies[index].carrierType = ReservedName.levelType(ofEnum: scopeEnum.type, built: builtType)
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

	/// What the levels of `call`, made at `declaration`, read of it: its enums, and the fill of each case it fills.
	private mutating func places(of call: SeamCall, at declaration: Int, in declarations: TypeFactsModuleDeclarations) -> CallPlaces {
		var fillsBySite = [SeamSignature.Hole.Site: (declaration: Int, hole: SeamSignature.Hole)]()
		for child in declarations.children(of: declaration) {
			if let hole = child.filledHole {
				fillsBySite[hole.site] = (child.declaration, hole)
			}
		}
		var everyPlaceByCase = [String: [SeamSignature.Hole]]()
		for hole in call.calledBuilders.everyPlace?.holes ?? [] {
			everyPlaceByCase[hole.fillCaseKey, default: []].append(hole)
		}
		var builtTypeByHoleType = [SeamSignature.HoleType: TypeDescription]()
		for builder in call.calledBuilders.builders where builtTypeByHoleType[builder.enumKey.holeType] == nil {
			builtTypeByHoleType[builder.enumKey.holeType] = builder.parameterType.genericArgumentsOfThisAndEnclosingTypes.last ?? builder.enumKey.holeType.builtType
		}
		var positionByLevel = [SeamSignature.ScopeEnum.Key: Int32]()
		let builders = buildersInPlaceOrder(of: call.calledBuilders)
		var toVisit = Array(builders.map(\.enumKey).reversed())
		while let level = toVisit.popLast() {
			if positionByLevel[level] == nil {
				positionByLevel[level] = Int32(positionByLevel.count)
				toVisit += (call.calledBuilders.enumsByKey[level]?.cases ?? []).flatMap(Self.levelsHeld(by:)).reversed()
			}
		}
		return CallPlaces(
			builders: builders,
			enumsByKey: call.calledBuilders.enumsByKey,
			fillsBySite: fillsBySite,
			everyPlaceByCase: everyPlaceByCase,
			builtTypeByHoleType: builtTypeByHoleType,
			positionByLevel: positionByLevel,
			levelsFilledInSendableFunctions: Self.levelsFilledInSendableFunctions(among: call.calledBuilders.scopeEnums),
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
		// Two libraries may each keep a type of one name on the way, and one deeper down a type of the called type's name, so
		// the types are matched in their order, the called type, which declares the first step and has one name in every
		// module, before them.
		var typesAhead = hole.typesToOwner[...]
		return (hole.passedUpRoute + hole.declaredSitePath).enumerated().map { offset, declared -> Int in
			guard let declaringType = declared.declaringType else { return 0 }
			guard offset > 0, let index = typesAhead.firstIndex(where: { $0.type == declaringType }) else {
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
			let positions = Dictionary((instantiables.declaration(of: type)?.dependencies ?? []).enumerated().map { ($1.property.label, $0) }, uniquingKeysWith: { first, _ in first })
			positionsByLabelAndType[type] = positions
			return positions[property.label] ?? positions.count
		}
	}

	/// The types that `type`, which a library's file names without its module as one whose function encloses `hole`, may be: the
	/// called type and each type on the way of that name. Two libraries may each keep one, and the file doesn't say which it
	/// means, so a label it takes counts as one that each takes: a type in no loop takes none.
	private func typesNamed(_ type: TypeDescription, onTheWayTo hole: SeamSignature.Hole, inCallOf calledType: TypeDescription) -> [TypeDescription] {
		(calledType == type ? [calledType] : []) + hole.typesToOwner.filter { $0.type == type }.compactMap { instantiables.declaration(of: $0)?.concreteInstantiable }
	}

	/// The levels `enumCase` leads to, the outermost first: none for a place.
	private static func levelsHeld(by enumCase: SeamSignature.ScopeEnum.Case) -> [SeamSignature.ScopeEnum.Key] {
		switch enumCase.kind {
		case .place:
			[]
		case let .nested(heldKey, _, _),
		     let .inner(heldKey, _, _):
			[heldKey]
		case let .fill(innerKey, innerEnumType, heldKey, _, _):
			// Where a `@Sendable` function inside the fill leads to the place, the case holds the fill's level alone.
			innerEnumType == nil ? [heldKey] : [innerKey, heldKey]
		}
	}

	/// The levels `enumCase` of `level` leads to, the outermost first, each as its function is called: the places of a level of
	/// a library the called library calls hold the level after it, or what the caller of `level` builds.
	private static func levelsHeld(by enumCase: SeamSignature.ScopeEnum.Case, of level: LibraryLevel) -> [LibraryLevel] {
		let held = levelsHeld(by: enumCase)
		return held.enumerated().map { LibraryLevel(key: $1, takesPlaceBuilder: level.takesPlaceBuilder || $0 < held.count - 1) }
	}

	/// The levels among `scopeEnums` that are `Sendable`, and each whose cases hold one of those, directly or through others.
	private static func levelsFilledInSendableFunctions(among scopeEnums: [SeamSignature.ScopeEnum]) -> Set<SeamSignature.ScopeEnum.Key> {
		var holdersByLevel = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key]]()
		for scopeEnum in scopeEnums {
			for enumCase in scopeEnum.cases {
				for level in levelsHeld(by: enumCase) {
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

	/// Whether `read` is of a value that the body's type instantiates and nothing in the module builds, so `mock()` takes it.
	private func instantiatesUnbuilt(_ read: TypeBody.Read, in body: TypeBody) -> Bool {
		!body.isRoot && read.isRequired && body.scope.instantiable.dependencies[Int(read.dependency)].isInstantiated
	}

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
		if handsOverridesInLoops {
			takeValuesBesideLazyWrappers()
			readRenamesBesideReceives()
		}
		for index in bodies.indices {
			// A level's or a call's items are what its function hands a builder, which no read finds: a level's member hands
			// its fields instead (`lookUp(_:at:inLevel:)`).
			for (item, bound) in bodies[index].items.enumerated() where Self.bindsItems(bodies[index].kind) {
				unsettled[index].bindingsByLabel[bound.property.label, default: []].append(.item(Int32(item)))
			}
			for (position, property) in bodies[index].forwarded.enumerated() {
				unsettled[index].bindingsByLabel[property.label, default: []].append(.forwarded(Int32(position)))
			}
			for bindings in unsettled[index].bindingsByLabel.values where bindings.count > 1 {
				for binding in bindings {
					for property in properties(givenBy: binding, in: bodies[index]) {
						unsettled[index].bindingsByProperty[property, default: []].append(binding)
					}
				}
			}
			bodies[index].ownNames = Set(bodies[index].items.map(\.property).map(bodies[index].name(of:)) + bodies[index].forwarded.indices.map(bodies[index].name(ofForwarded:)))
			let dependencies = bodies[index].scope.instantiable.dependencies
			for (position, read) in bodies[index].reads.enumerated() where instantiatesUnbuilt(read, in: bodies[index]) {
				unsettled[index].readsOfTakenValues[dependencies[Int(read.dependency)].property.label] = position
			}
			for (call, called) in bodies[index].calls.enumerated() {
				let isConstant = bodies[index].items[Int(called.spot)].property.propertyType.isConstant
				bodies[index].calls[call].isInPlace = isConstant && bodies[Int(called.body)].constructsConstantsInPlace
				unsettled[Int(called.body)].callers.append((index, call))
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
		/// Whether the type of the body at `index` instantiates `value` only if available, where nothing in the module builds it.
		func isReadPastUnprovided(_ value: Int32, at spot: Int32, in index: Int, bindings: [Binding]) -> Bool {
			bindings.contains { binding in
				switch binding {
				case let .item(item):
					item != spot && Self.isUnprovided(bodies[index].items[Int(item)]) && Self.form(of: values[Int(value)], givenBy: bodies[index].items[Int(item)].property) != nil
				case .forwarded:
					false
				}
			}
		}
		func answer(_ value: Int32, at spot: Int32, isRequired: Bool, readers: TypeBody.Readers, spelledAs spelling: Int32, in index: Int, fromHeldLevel: Bool = false) -> (TypeBody.Answer, ReadForm) {
			lookUps += 1
			let property = values[Int(value)].property
			var bindings = unsettled[index].bindingsByLabel[property.label] ?? []
			if bindings.count > 1 {
				bindings = unsettled[index].bindingsByProperty[property] ?? []
				lookUps += bindings.count
			}
			let (answer, form) = switch bodies[index].kind {
			case .type, .libraryCall, .placeBuilder:
				// What a level's function takes for what its places hold (`placeBuilder`) makes no call and no read.
				lookUp(values[Int(value)], at: spot, isRequired: isRequired, in: bodies[index], bindings: bindings)
			case .level:
				if !fromHeldLevel, Self.readsPlaceBeingBuilt(values[Int(value)], isRequired: isRequired, at: spot, inLevel: bodies[index]) {
					(TypeBody.Answer.nothing, ReadForm())
				} else {
					Self.lookUp(values[Int(value)], at: spot, inLevel: bodies[index])
				}
			}
			if let answer {
				return (answer, form)
			} else if !isRequired, !values[Int(value)].isGivenOnlyByOverride, !values[Int(value)].passesUnprovided, isReadPastUnprovided(value, at: spot, in: index, bindings: bindings) {
				var past = values[Int(value)]
				past.passesUnprovided = true
				past.isUnprovidedInSendableFunction = bodies[index].isSendable
				return (.row(addRow(of: self.index(of: past), isRequired: false, readers: readers, spelledAs: spelling, in: index)), [])
			} else if !values[Int(value)].isGivenOnlyByOverride, !values[Int(value)].passesUnprovided, let taken = unsettled[index].readsOfTakenValues[values[Int(value)].property.label].map({ bodies[index].reads[$0] }), taken.value != value, let form = Self.form(of: values[Int(value)], givenBy: values[Int(taken.value)].property) {
				// The type declares the value, which hides every declaration further out, though a mock makes it above.
				return (.row(addRow(of: taken.value, isRequired: true, readers: .declaring, spelledAs: taken.spelling, in: index)), form)
			} else {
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
			guard readsInstance else { return value }
			var read = wrapper
			read.isBesideInstance = true
			return index(of: read)
		}
		/// The value `value` where it leaves the levels of a library's call: what the caller declares gives it as any read's.
		func besideNoInstance(_ value: Int32) -> Int32 {
			var read = values[Int(value)]
			guard read.isBesideInstance || read.passesWrappers else { return value }
			read.isBesideInstance = false
			read.passesWrappers = false
			return index(of: read)
		}
		/// The value `value` where a fill's body hands it a level at a place whose field of its label passes wrappers.
		func pastWrappers(_ value: Int32) -> Int32 {
			var read = values[Int(value)]
			read.isBesideInstance = false
			read.passesWrappers = true
			return index(of: read)
		}
		func hand(row: Int32, ofBody body: Int, atCall call: Int, of index: Int) {
			let called = bodies[body].rows[Int(row)]
			let isHeldLevel = bodies[body].formsLevel
			let value = if !bodies[index].formsLevel {
				besideNoInstance(called.value)
			} else if isHeldLevel {
				called.value
			} else if Self.readPassesWrappers(of: values[Int(called.value)].property.label, at: bodies[index].calls[call].spot, inLevel: bodies[index]) {
				pastWrappers(called.value)
			} else {
				besideInstance(called.value, ofBody: body)
			}
			// The nearest level around the call that hands the value on some of its ways to its places: on its other ways the
			// level's function reads the value from above itself.
			let handing = bodies[index].calls[call].within.last { providers(of: value).contains(Int(bodies[index].calls[Int($0)].body)) }
			let (answer, form) = if let handing {
				(TypeBody.Answer.handed(call: handing, row: addRow(of: value, isRequired: called.isRequired, readers: called.readers, spelledAs: called.spelling, in: Int(bodies[Int(bodies[index].calls[Int(handing)].body)].placeBuilder))), ReadForm())
			} else {
				answer(value, at: bodies[index].calls[call].spot, isRequired: called.isRequired, readers: called.readers, spelledAs: called.spelling, in: index, fromHeldLevel: isHeldLevel)
			}
			while bodies[index].calls[call].answers.count <= Int(row) {
				bodies[index].calls[call].answers.append(.nothing)
				bodies[index].calls[call].forms.append([])
			}
			bodies[index].calls[call].answers[Int(row)] = answer
			bodies[index].calls[call].forms[Int(row)] = form
		}
		for index in bodies.indices {
			for read in bodies[index].reads.indices {
				let made = bodies[index].reads[read]
				let (answer, form) = answer(made.value, at: made.spot, isRequired: made.isRequired, readers: made.isUnprovided || instantiatesUnbuilt(made, in: bodies[index]) ? .declaring : .receiving, spelledAs: made.spelling, in: index)
				bodies[index].reads[read].answer = answer
				bodies[index].reads[read].form = form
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
			let loops = loopsOfTypes()
			let hasPublicMock = roots.contains { bodies[$0].isPublicMock }
			var rowsCapturedByBuilders = rowsCapturedByBuilders()
			func noteSecondRows(_ secondRows: [RowOfBody: Int32]) {
				for (row, secondRow) in secondRows where rowsCapturedByBuilders.contains(row) {
					rowsCapturedByBuilders.insert(RowOfBody(body: row.body, row: Int(secondRow)))
				}
			}
			noteSecondRows(splitRowsLeftToOverrides())
			if hasPublicMock {
				noteSecondRows(splitRowsPassedOnInLoops(loops))
			}
			let optionalRowsByBody = bodies.map(optionalRows(of:))
			let entries = entries(intoLoops: loops)
			let (rowsHandedThroughEntries, rowsRead, rowsPassedOnInLoops) = rowsHandedThroughEntries(entries, intoLoops: loops, optionalRowsByBody: optionalRowsByBody)
			var rowsNotHandedOn = [RowOfBody]()
			for index in bodies.indices where !bodies[index].isRoot {
				for (call, row, above, isHanded, isHiddenFromReader) in rowsLeftToOverrides(ofBody: index, handedInLoopsAmong: loops, through: entries, rowsHandedThroughEntries: rowsHandedThroughEntries, rowsRead: rowsRead, rowsPassedOnInLoops: rowsPassedOnInLoops, rowsCapturedByBuilders: rowsCapturedByBuilders, optionalRowsByBody: optionalRowsByBody) {
					guard isHanded else {
						bodies[index].calls[call].answers[row] = .nothing
						bodies[index].calls[call].forms[row] = []
						rowsNotHandedOn.append(RowOfBody(body: index, row: Int(above)))
						continue
					}
					var value = values[Int(bodies[index].rows[Int(above)].value)]
					value.isGivenOnlyByOverride = true
					value.isHandedOnInLoop = true
					value.isHiddenFromReader = hasPublicMock && isHiddenFromReader
					bodies[index].calls[call].answers[row] = .row(addRow(of: self.index(of: value), isRequired: false, readers: .receiving, spelledAs: bodies[index].rows[Int(above)].spelling, in: index))
				}
			}
			for (root, overrides) in overridesReadUnderRename() {
				bodies[root].overridesReadUnderRename = overrides
			}
			handChangedRows()
			leaveOutUnusedRows(rowsNotHandedOn)
		}
		GenerationWork.record(lookUps, by: .answeringReadsFromAbove)
	}

	/// Marks each value that a type instantiates and nothing in the module builds, where some type declares a lazy wrapper of
	/// the label that would give it as an instance (`TypeBody.ReadValue.isTakenForItself`). The work grows with what the
	/// bodies declare and read.
	private mutating func takeValuesBesideLazyWrappers() {
		let instances = Set(bodies.lazy.flatMap { body in
			(body.items.map(\.property) + body.forwarded).compactMap { property in
				property.typeDescription.lazilyInstantiatedInstanceType.map { Property(label: property.label, typeDescription: $0).asUnwrappedProperty }
			}
		})
		GenerationWork.record(bodies.reduce(0) { $0 + $1.items.count + $1.forwarded.count + $1.reads.count }, by: .answeringReadsFromAbove)
		guard !instances.isEmpty else { return }
		for index in bodies.indices {
			for read in bodies[index].reads.indices where instantiatesUnbuilt(bodies[index].reads[read], in: bodies[index]) {
				var value = values[Int(bodies[index].reads[read].value)]
				guard instances.contains(value.property) else { continue }
				value.isTakenForItself = true
				bodies[index].reads[read].value = self.index(of: value)
			}
		}
	}

	/// Marks each value that a type renames only if available and also receives under its own label, where a type reads that
	/// label in another form (`TypeBody.ReadValue.isRenamedBesideReceive`), so that a mock may answer the two apart. The work
	/// grows with the bodies' reads and the values.
	private mutating func readRenamesBesideReceives() {
		var types = [String: Set<Property>]()
		for value in values {
			types[value.property.label, default: []].insert(value.property)
		}
		GenerationWork.record(values.count + bodies.reduce(0) { $0 + $1.reads.count }, by: .answeringReadsFromAbove)
		for index in bodies.indices {
			let dependencies = bodies[index].scope.instantiable.dependencies
			var received = Set<Int32>()
			var renamed = [Int]()
			for (position, read) in bodies[index].reads.enumerated() where !read.isRequired && !read.isUnprovided && types[values[Int(read.value)].property.label, default: []].count > 1 {
				switch dependencies[Int(read.dependency)].source {
				case .received: received.insert(read.value)
				case .aliased: renamed.append(position)
				case .instantiated, .forwarded: continue
				}
			}
			for position in renamed where received.contains(bodies[index].reads[position].value) {
				var value = values[Int(bodies[index].reads[position].value)]
				value.isRenamedBesideReceive = true
				bodies[index].reads[position].value = self.index(of: value)
			}
		}
	}

	/// The number of the loop of types each body is in. A type's plain body and its `@Sendable` one are in one loop: a loop
	/// that a `Sendable` builder closes leads from the plain body to the `@Sendable` one. The work grows with the calls.
	private func loopsOfTypes() -> [Int] {
		var bodyByType = [ObjectIdentifier: Int]()
		let bodyOfType = bodies.indices.map { index in
			if bodies[index].isRoot {
				return index
			} else {
				let type = ObjectIdentifier(bodies[index].scope.identity)
				let body = bodyByType[type] ?? index
				bodyByType[type] = body
				return body
			}
		}
		var called = [Set<Int>](repeating: [], count: bodies.count)
		for index in bodies.indices {
			GenerationWork.record(1 + bodies[index].calls.count, by: .answeringReadsFromAbove)
			called[bodyOfType[index]].formUnion(bodies[index].calls.lazy.map { bodyOfType[Int($0.body)] })
		}
		let loops = ScopeGenerator.stronglyConnectedComponents(of: called)
		return bodyOfType.map { loops[$0] }
	}

	/// Answers with nothing each of `rows`, and each row of a caller that hands only those on, where no read and no call uses
	/// the row any more: a function would take the value, and a `@Sendable` one capture it, for nobody.
	///
	/// The work grows with the bodies' reads and what their calls hand, in a module that has such a row.
	private mutating func leaveOutUnusedRows(_ rows: [RowOfBody]) {
		guard !rows.isEmpty else { return }
		var steps = 0
		var useCounts = [RowOfBody: Int]()
		var uses = [RowOfBody: [(body: Int, call: Int)]]()
		for index in bodies.indices {
			steps += bodies[index].reads.count
			for case let .row(row) in bodies[index].reads.lazy.map(\.answer) {
				useCounts[RowOfBody(body: index, row: Int(row)), default: 0] += 1
			}
			for (call, called) in bodies[index].calls.enumerated() {
				steps += called.answers.count
				for (row, answer) in called.answers.enumerated() {
					uses[RowOfBody(body: Int(called.body), row: row), default: []].append((index, call))
					if case let .row(above) = answer {
						useCounts[RowOfBody(body: index, row: Int(above)), default: 0] += 1
					}
				}
			}
		}
		var pending = rows
		var isLeftOut = Set<RowOfBody>()
		while let row = pending.popLast() {
			steps += 1
			guard useCounts[row, default: 0] == 0, isLeftOut.insert(row).inserted else { continue }
			for (index, call) in uses[row, default: []] {
				if case let .row(above) = bodies[index].calls[call].answers[row.row] {
					useCounts[RowOfBody(body: index, row: Int(above)), default: 0] -= 1
					pending.append(RowOfBody(body: index, row: Int(above)))
				}
				bodies[index].calls[call].answers[row.row] = .nothing
				bodies[index].calls[call].forms[row.row] = []
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// Answers with `nil`, in each mock's root, what a type instantiates only if available and nothing in the module builds,
	/// and what is read past such a type, where a type that doesn’t stand beneath one receives the override of that value. In an
	/// app such a type declares the label itself, so nothing further out reaches it. The override stands in for the type’s own
	/// value only where no other type receives it, or where the mocked type instantiates the value only if available too, both as
	/// in 2.4.6. A type that needs the label in another form, itself or beneath it, doesn’t count as one that receives it.
	///
	/// The work grows with the bodies’ rows and reads, what their calls hand and the roots’ types’ dependencies.
	private mutating func leaveOutOverridesOfUnprovidedValues() {
		guard roots.contains(where: { bodies[$0].offersOverridesOfOnlyIfAvailable }) else { return }
		let rowsRead = rowsLeadingToReader()
		for index in bodies.indices {
			for row in bodies[index].rows.indices {
				bodies[index].rows[row].isHiddenFromReaders = !rowsRead.contains(RowOfBody(body: index, row: row))
			}
		}
		for root in roots where bodies[root].offersOverridesOfOnlyIfAvailable {
			let body = bodies[root]
			let received = overridesReceived(fromRoot: body)
			guard !received.isEmpty else { continue }
			for (call, called) in body.calls.enumerated() {
				for (row, answer) in called.answers.enumerated() where body.origin(of: answer) == .overrideOfOnlyIfAvailable {
					let held = bodies[Int(called.body)].rows[row]
					let value = values[Int(held.value)]
					guard isUnprovided(held), received.contains(value.property.instanceOrValue) else { continue }
					bodies[root].calls[call].answers[row] = .nothing
					bodies[root].calls[call].forms[row] = []
				}
			}
		}
	}

	/// The values that a type receives only if available and an override of the mock whose root is `root` gives, but for the
	/// reads of `isUnprovided(_:)`, the rows hidden from their readers (`TypeBody.Row.isHiddenFromReaders`) and what the mocked
	/// type instantiates itself. The work grows with the root's reads, what its own calls hand and the mocked type's
	/// dependencies.
	func overridesReceived(fromRoot root: TypeBody) -> Set<Property> {
		GenerationWork.record(root.scope.instantiable.dependencies.count + root.reads.count + root.calls.reduce(0) { $0 + $1.answers.count }, by: .answeringReadsFromAbove)
		let readByRoot = root.reads.lazy.filter { !$0.isUnprovided && root.origin(of: $0.answer)?.isOverride == true }.map { values[Int($0.value)].property.instanceOrValue }
		let readBeneath = root.calls.lazy.flatMap { call in
			zip(bodies[Int(call.body)].rows, call.answers).lazy.filter { row, answer in
				!isUnprovided(row) && !row.isHiddenFromReaders && root.origin(of: answer)?.isOverride == true
			}.map { row, _ in values[Int(row.value)].property.instanceOrValue }
		}
		return root.overridesReceivedByRoot.union(readByRoot).union(readBeneath)
			.subtracting(root.scope.instantiable.dependencies.lazy.filter(\.isInstantiatedOnlyIfAvailable).map(\.property.instanceOrValue))
	}

	/// Whether each type that reads `row` instantiates its value only if available, where nothing in the module builds it, or
	/// stands beneath a type that does.
	private func isUnprovided(_ row: TypeBody.Row) -> Bool {
		values[Int(row.value)].passesUnprovided || !row.readers.contains(.receiving)
	}

	/// Joins the row of what is read past a type that instantiates a value only if available, where nothing builds it
	/// (`TypeBody.ReadValue.passesUnprovided`), with the row of what such a type itself gets, or else the row of the value
	/// itself, where every call of the body answers the two alike, so that a function takes the value once. A `@Sendable`
	/// function keeps both, since a mock decides for each whether the function may capture it.
	///
	/// Two rows are alike until a call answers them differently, which each pair of rows above learns once from each it is
	/// handed to. The work grows with the bodies' rows and reads and what their calls hand, in a module that has such a row.
	private mutating func joinRowsAnsweredAlike() {
		var steps = 0
		var ownRows = [RowOfBody: Int]()
		for (index, body) in bodies.enumerated() where !body.isRoot {
			let rowsPast = body.rows.indices.filter { values[Int(body.rows[$0].value)].passesUnprovided && !values[Int(body.rows[$0].value)].isUnprovidedInSendableFunction }
			guard !rowsPast.isEmpty else { continue }
			steps += body.rows.count
			let rowByValue = Dictionary(body.rows.indices.filter { !body.rows[$0].isReadOnlyBeneath }.map { (values[Int(body.rows[$0].value)], $0) }, uniquingKeysWith: { first, _ in first })
			for row in rowsPast {
				var own = values[Int(body.rows[row].value)]
				own.passesUnprovided = false
				let value = own
				own.isGivenOnlyByOverride = true
				ownRows[RowOfBody(body: index, row: row)] = rowByValue[own] ?? rowByValue[value]
			}
		}
		guard !ownRows.isEmpty else { return }
		var rowsBeneath = [RowOfBody: [RowOfBody]]()
		var rowsApart = [RowOfBody]()
		for (index, body) in bodies.enumerated() {
			for called in body.calls {
				steps += called.answers.count
				for row in called.answers.indices {
					let past = RowOfBody(body: Int(called.body), row: row)
					guard let own = ownRows[past], called.answers[row] != called.answers[own] || called.forms[row] != called.forms[own] else { continue }
					if case let .row(above) = called.answers[row], case let .row(ownAbove) = called.answers[own], ownRows[RowOfBody(body: index, row: Int(above))] == Int(ownAbove) {
						rowsBeneath[RowOfBody(body: index, row: Int(above)), default: []].append(past)
					} else {
						rowsApart.append(past)
					}
				}
			}
		}
		while let row = rowsApart.popLast() {
			steps += 1
			if ownRows.removeValue(forKey: row) != nil {
				rowsApart += rowsBeneath[row] ?? []
			}
		}
		func joined(_ answer: TypeBody.Answer, in index: Int) -> TypeBody.Answer {
			if case let .row(row) = answer, let own = ownRows[RowOfBody(body: index, row: Int(row))] {
				.row(Int32(own))
			} else {
				answer
			}
		}
		for index in bodies.indices {
			steps += bodies[index].reads.count
			for read in bodies[index].reads.indices {
				bodies[index].reads[read].answer = joined(bodies[index].reads[read].answer, in: index)
			}
			for call in bodies[index].calls.indices {
				for row in bodies[index].calls[call].answers.indices {
					bodies[index].calls[call].answers[row] = joined(bodies[index].calls[call].answers[row], in: index)
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		leaveOutUnusedRows(Array(ownRows.keys))
	}

	/// Splits each row that a body other than a mock's root hands a type only from an override, because what the type's body
	/// needs hides the label, though not from every type beneath. The work grows as `optionalRows(of:)`'s and what the
	/// bodies' calls hand.
	/// - Returns: The second row of each row split.
	private mutating func splitRowsLeftToOverrides() -> [RowOfBody: Int32] {
		let optionalRowsByBody = bodies.map(optionalRows(of:))
		var rowsLeftOut = [RowOfBody]()
		for body in bodies where !body.isRoot {
			for called in body.calls {
				GenerationWork.record(1 + optionalRowsByBody[Int(called.body)].count, by: .answeringReadsFromAbove)
				for optionalRow in optionalRowsByBody[Int(called.body)] where isLeftToOverride(called, row: optionalRow.row, isHiddenByCalledBody: optionalRow.isHidden, by: body) {
					rowsLeftOut.append(RowOfBody(body: Int(called.body), row: optionalRow.row))
				}
			}
		}
		guard !rowsLeftOut.isEmpty else { return [:] }
		let rowsHidden = rowsHidden(optionalRowsByBody: optionalRowsByBody)
		return splitRows(rowsReadBeneath(rowsLeftOut, rowsHidden: rowsHidden), exceptFor: rowsHidden)
	}

	/// Splits each row of a type in a loop of `loops` that both a reader outside the loop, or the type itself, reads and the
	/// type passes on in the loop, where a type of the loop needs the label in another form: a public mock may hand the one a
	/// value and the other `nil` (`rowsLeftToOverrides(ofBody:…)`). The work grows with the bodies' reads, what their calls hand
	/// and the types' dependencies.
	/// - Returns: The second row of each row split, which the loop passes on.
	private mutating func splitRowsPassedOnInLoops(_ loops: [Int]) -> [RowOfBody: Int32] {
		var labelsHiddenByLoop = [Int: Set<String>]()
		for index in bodies.indices where !bodies[index].isRoot {
			let callsInLoop = bodies[index].calls.filter { loops[Int($0.body)] == loops[index] }
			guard !callsInLoop.isEmpty else { continue }
			labelsHiddenByLoop[loops[index], default: []].formUnion(labelsHidden(by: bodies[index], from: callsInLoop))
		}
		var rowsByBody = [Int: [Int]]()
		var rowsReadBeside = Set<RowOfBody>()
		var steps = 0
		for index in bodies.indices where !bodies[index].isRoot {
			guard let labels = labelsHiddenByLoop[loops[index]], !labels.isEmpty else { continue }
			let body = bodies[index]
			var readRows = Set<Int>()
			var passedRows = Set<Int>()
			var calledRows = [(row: Int, called: RowOfBody)]()
			steps += body.reads.count
			for case let .row(row) in body.reads.lazy.map(\.answer) {
				readRows.insert(Int(row))
			}
			for call in body.calls {
				steps += call.answers.count
				for case let (calledRow, .row(row)) in call.answers.enumerated() {
					if loops[Int(call.body)] == loops[index] {
						passedRows.insert(Int(row))
					} else {
						readRows.insert(Int(row))
						calledRows.append((Int(row), RowOfBody(body: Int(call.body), row: calledRow)))
					}
				}
			}
			let rows = readRows.intersection(passedRows).filter { !body.rows[$0].isRequired && labels.contains(values[Int(body.rows[$0].value)].property.label) }
			guard !rows.isEmpty else { continue }
			rowsByBody[index] = rows.sorted()
			rowsReadBeside.formUnion(calledRows.lazy.filter { rows.contains($0.row) }.map(\.called))
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return splitRows(rowsByBody, exceptFor: rowsReadBeside)
	}

	/// Splits each of `rowsByBody`, which a caller answers with `nil` though not every type beneath the body gets `nil`, in
	/// two: the row itself, which the body’s type reads and hands to each of `rowsHidden`, which get the `nil` too, and a
	/// second one of the same value, which every other type beneath reads. Each caller answers both alike.
	///
	/// The work grows with the bodies' rows and what their calls hand, in a module that has such a row.
	/// - Returns: The second row of each row split.
	private mutating func splitRows(_ rowsByBody: [Int: [Int]], exceptFor rowsHidden: Set<RowOfBody>) -> [RowOfBody: Int32] {
		guard !rowsByBody.isEmpty else { return [:] }
		var secondRows = [RowOfBody: Int32]()
		for (body, rows) in rowsByBody {
			for row in rows {
				secondRows[RowOfBody(body: body, row: row)] = Int32(bodies[body].rows.count)
				bodies[body].rows.append(bodies[body].rows[row])
				bodies[body].rows[bodies[body].rows.count - 1].isReadOnlyBeneath = true
			}
		}
		var steps = 0
		for index in bodies.indices {
			for call in bodies[index].calls.indices {
				let called = Int(bodies[index].calls[call].body)
				let handed = bodies[index].calls[call]
				steps += handed.answers.count
				/// What the second row of the caller’s gives where it has one.
				func fromSecondRow(_ answer: TypeBody.Answer) -> TypeBody.Answer {
					if case let .row(above) = answer, let second = secondRows[RowOfBody(body: index, row: Int(above))] {
						.row(second)
					} else {
						answer
					}
				}
				for (row, answer) in handed.answers.enumerated() {
					bodies[index].calls[call].answers[row] = rowsHidden.contains(RowOfBody(body: called, row: row)) ? answer : fromSecondRow(answer)
				}
				for row in rowsByBody[called] ?? [] {
					bodies[index].calls[call].answers.append(fromSecondRow(handed.answers[row]))
					bodies[index].calls[call].forms.append(handed.forms[row])
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return secondRows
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
			// By a property a row may ask for: the parameters that give it, in the order the mock takes them.
			var positionsByProperty = [Property: [Int]]()
			for (position, parameter) in bodies[root].forwarded.enumerated() where bodies[root].parametersOfItems.contains(parameter) {
				for property in properties(givenBy: .forwarded(Int32(position)), in: bodies[root]) {
					positionsByProperty[property, default: []].append(position)
				}
			}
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
					// A row that only an override gives has its answer: `nil` where the test sets none.
					guard !value.isGivenOnlyByOverride else { continue }
					for parameter in positionsByProperty[value.property, default: []] {
						steps += 1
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

	/// The properties a read may ask for that `binding` of `body` gives, as `form(of:givenBy:)` finds them: its own, the one it
	/// wraps in an optional, and the instance of a lazy wrapper.
	private func properties(givenBy binding: Binding, in body: TypeBody) -> Set<Property> {
		let property = switch binding {
		case let .item(item): body.items[Int(item)].property
		case let .forwarded(position): body.forwarded[Int(position)]
		}
		return Set([property, property.asUnwrappedProperty] + (property.typeDescription.lazilyInstantiatedInstanceType.map { [Property(label: property.label, typeDescription: $0)] } ?? []))
	}

	/// What `value`, read at `spot` of `body`, finds there: `nil` where the body binds nothing that gives the value.
	/// - Parameter bindings: The bindings of the value's label that may give it, in the order `body` declares them.
	private func lookUp(_ value: TypeBody.ReadValue, at spot: Int32, isRequired: Bool, in body: TypeBody, bindings: [Binding]) -> (TypeBody.Answer?, ReadForm) {
		// Only the root decides whether it is `nil`, so no plain function between answers it.
		guard !value.isUnprovidedInSendableFunction || body.isSendable || body.isRoot else { return (nil, []) }
		for binding in valuesInOrder(bindings, for: value, at: spot, in: body) {
			switch binding {
			case let .item(index):
				let item = body.items[Int(index)]
				// A rename that keeps its label reads the declaration above it, never itself.
				if index == spot, case .alias = item.kind {
					continue
				}
				if index != spot, !isRequired, Self.isUnprovided(item) {
					continue
				}
				guard let form = Self.form(of: value, givenBy: item.property) else { continue }
				if spot < body.items.count, item.loop >= 0, body.items[Int(spot)].loop == item.loop {
					return (.made(index), form)
				} else if index < spot {
					return (.item(index), form)
				} else {
					// The nearest declaration hides every one further out, also while it is still to be bound.
					return (isRequired ? .notBoundYet : .nothing, [])
				}
			case let .forwarded(position):
				guard let form = Self.form(of: value, givenBy: body.forwarded[Int(position)]) else { continue }
				return (.forwarded(position), form)
			}
		}
		// A mock root offers every override there is.
		return ((value.isGivenOnlyByOverride || value.passesUnprovided) && body.isRoot ? .nothing : nil, [])
	}

	/// Whether `item` is what a type instantiates only if available and nothing in the module builds. The type reads it from
	/// a mock's overrides and declares no value by it, so it hides nothing from what a type beneath reads only if available. A
	/// type beneath that requires the optional value gets the type's own, also `nil`, as in an app.
	private static func isUnprovided(_ item: TypeBody.Item) -> Bool {
		if case .alias(_, _, _, reference: nil) = item.kind {
			true
		} else {
			false
		}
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
			guard !value.isTakenForItself, type.lazilyInstantiatedInstanceType == value.property.typeDescription else { return nil }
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
		case .row, .handed, .nothing, .notBoundYet: nil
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
			.type(ObjectIdentifier(body.scope.identity), isSendable: true, isRoot: false, construction: ConstructionKey(of: body.mockConstruction))
		case let .level(key):
			.level(LibraryLevel(key: key, takesPlaceBuilder: body.placeBuilder >= 0), group: body.levelGroup, isSendable: true)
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
						if case let .row(row) = answers[Int(rows[position])], !isOrdered[caller.member][Int(row)] {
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
		let body = bodies[index]
		return body.calls.indices.sorted { (body.items[Int(body.calls[$0].spot)].dependency, $0) < (body.items[Int(body.calls[$1].spot)].dependency, $1) }
	}

	/// The rows the body `index` reads itself, in the order its type declares the reads, then those its calls out of its
	/// loop take, in the order its type declares what they build and each in the order of the type it builds.
	private func rowsReadOutsideItsLoop(by index: Int, steps: inout Int) -> [Int32] {
		let body = bodies[index]
		var isListed = [Bool](repeating: false, count: body.rows.count)
		var rows = [Int32]()
		func list(_ answer: TypeBody.Answer) {
			steps += 1
			if case let .row(row) = answer, !isListed[Int(row)] {
				isListed[Int(row)] = true
				rows.append(row)
			}
		}
		for read in body.reads.sorted(by: { $0.dependency < $1.dependency }) {
			list(read.answer)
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
	/// whose value a body beneath captures.
	private mutating func markCaptures() {
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		var toVisit = [(body: Int, row: Int)]()
		func mark(_ answer: TypeBody.Answer, in index: Int) {
			let (reader, row): (Int, Int32)
			switch answer {
			case let .row(own):
				(reader, row) = (index, own)
			case let .handed(handing, handed):
				(reader, row) = (Int(bodies[Int(bodies[index].calls[Int(handing)].body)].placeBuilder), handed)
			case .item, .made, .forwarded, .field, .nothing, .notBoundYet:
				return
			}
			guard !bodies[reader].rows[Int(row)].isCaptured else { return }
			bodies[reader].rows[Int(row)].isCaptured = true
			toVisit.append((reader, Int(row)))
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
		}
		while let (body, row) = toVisit.popLast() {
			for (caller, call) in callers[body] {
				mark(bodies[caller].calls[call].answers[row], in: caller)
			}
		}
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
	func isMadeInSendableFunction(_ item: Int) -> Bool {
		isMadeInSendableFunction.indices.contains(item) && isMadeInSendableFunction[item]
	}
}
