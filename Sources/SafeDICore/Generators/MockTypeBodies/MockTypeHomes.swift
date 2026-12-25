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

/// The types whose function a module's mocks share: declared once, in an extension of the type (`MockHomes`), and called by
/// each mock and by each other such function in place of a local function.
///
/// A function is shared where the mocks shared it before their bodies were made for the module: `MockWorldsTable` and the
/// conditions of `MockBuilderHome.LocalReason`, asked of the module's bodies. A type's own function takes its isolation
/// from the type, so sharing one more could stop code from compiling that compiles today.
///
/// Made once per module. The work grows with the module's bodies and their calls.
struct MockTypeHomes: Sendable {
	init(of module: TypeBodies, roots: [(mockedType: TypeDescription, scope: ConstructionScope)], places: MockTypePlaces, inlinePlaces: MockInlinePlaces, sendableConfigurationTypeNames: Set<String>, isDeclaredInModule: (Instantiable) -> Bool) {
		// A single mock shares nothing.
		guard roots.count >= 2 else { return }
		let table = MockWorldsTable(worlds: roots.map { (mockedType: $0.mockedType, root: $0.scope) })
		let shared = Self.recordsBuiltByOtherTypes(in: table)
		guard !shared.isEmpty else { return }
		GenerationWork.record(module.bodies.reduce(module.bodies.count) { $0 + $1.calls.count }, by: .findingHomesOfMockTypes)
		let callers = Self.callers(in: module)
		let staysLocal = Self.bodiesEachMockWrites(in: module, inlinePlaces: inlinePlaces, callers: callers)
		let reachesLoop = Self.reaching(module.bodies.indices.filter { places.takesPlaces[$0] || module.bodies[$0].isInLoopOfCalls }, callers: callers)
		let mockedTypes = Set(roots.map(\.mockedType))
		let homes = module.bodies.indices.filter { index in
			let body = module.bodies[index]
			return !staysLocal[index] && !reachesLoop[index] && !body.isRoot && !body.isSendable && body.mockConstruction.hasConfiguration
				&& shared.contains(ObjectIdentifier(body.scope.identity))
				&& Self.mayDeclareHome(body.scope.instantiable, mockedTypes: mockedTypes, isDeclaredInModule: isDeclaredInModule)
		}
		guard !homes.isEmpty else { return }
		rootsBuiltBeneathThemselves = Self.rootsBuiltBeneathThemselves(in: module)
		childrenByRoot = module.roots.reduce(into: [:]) { $0[$1] = Set(module.bodies[$1].calls.map { Int($0.body) }) }
		let reads = RootReads(everyRootOf: module, countedAs: .settlingReadsOfMock)
		for (index, function) in reads.functions.enumerated() {
			rowsByBody[function.body] = module.bodies[function.body].rows.indices.map { reads.rows[reads.index(ofRow: Int32($0), in: index)] }
		}
		rowsByBody = homes.reduce(into: [:]) { $0[$1] = rowsByBody[$1] }
		let homesOfActors = homes.filter {
			let body = module.bodies[$0]
			return body.usesHandWrittenMock && body.scope.instantiable.declarationType == .actorType
				&& body.forwarded.isEmpty && body.mockConstruction.fieldArguments.isEmpty
				&& !sendableConfigurationTypeNames.contains(body.scope.instantiable.concreteInstantiable.asSource)
		}
		guard !homesOfActors.isEmpty else { return }
		let readsSendableField = Self.bodiesReadingSendableField(in: module, callers: callers, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
		let actors = Set(homesOfActors.lazy.filter { !readsSendableField[$0] }.map { module.bodies[$0].scope.instantiable.concreteInstantiable })
		actorsCalledInHomes = Self.typesBuiltAsOnePropertyBeneathChildren(among: actors.subtracting(Self.typesBuiltInSendableFunctions(in: module)), in: table)
	}

	/// By the index of each body with a home: the forms its function takes its rows in.
	private var rowsByBody = [Int: [RootReads.Row]]()
	/// The actors whose home calls their hand-written mock and could be all that `mock()` calls: the module’s mocks build
	/// each as one property beneath what they build themselves. At most one element per home.
	private(set) var actorsCalledInHomes = Set<TypeDescription>()
	/// The roots whose mock builds the mocked type again beneath it, which writes every function itself.
	private var rootsBuiltBeneathThemselves = Set<Int>()
	/// By root: the bodies its own body calls. Its mock writes the function of such a type without a mock of its own, also
	/// where it calls it again beneath, as mocks did before: a function in the extension of a type on no actor can't build
	/// a type on the main actor, while one within the mock can. A type with a mock builds its subtree in its own isolation
	/// anyway. One element per child of a root.
	private var childrenByRoot = [Int: Set<Int>]()

	/// The function that the code of `root`, which spells `attributes`, calls for the body of the index `index`; `nil`
	/// where it writes its own.
	func home(ofBody index: Int, in module: TypeBodies, calledFrom root: Int, attributes: String) -> RootReads.SharedFunction? {
		let instantiable = module.bodies[index].scope.instantiable
		guard let rows = rowsByBody[index], !rootsBuiltBeneathThemselves.contains(root), instantiable.generateMock != .none || childrenByRoot[root]?.contains(index) != true, MockHomes.may(callFromAttributes: attributes, homeAttributes: instantiable.mockAttributes) else { return nil }
		return RootReads.SharedFunction(name: "\(instantiable.concreteInstantiable.asSource).\(ReservedName.mockBuilderFunctionName)", rows: rows)
	}

	/// The records of the types that a type which is no mock root builds, unerased, where `MockWorldsTable` lets the mocks
	/// share the declaration.
	private static func recordsBuiltByOtherTypes(in table: MockWorldsTable) -> Set<ObjectIdentifier> {
		GenerationWork.record(table.declarationCount, by: .findingHomesOfMockTypes)
		let rootDeclarations = Set((0..<table.worldCount).map(table.rootDeclaration(ofWorld:)))
		var records = Set<ObjectIdentifier>()
		var recordsEachMockWrites = Set<ObjectIdentifier>()
		for parent in 0..<Int32(table.declarationCount) {
			for child in table.edges(of: parent) {
				let declaration = table.declaration(ofID: child)
				let record = ObjectIdentifier(declaration.scope.identity)
				if !table.shareableByDeclaration[Int(child)] || declaration.key.leaf != .none || declaration.key.erasedToConcreteExistential {
					recordsEachMockWrites.insert(record)
				} else if !rootDeclarations.contains(parent) {
					records.insert(record)
				}
			}
		}
		records.subtract(recordsEachMockWrites)
		return records
	}

	/// The types built beneath a `Sendable` builder or for an actor’s initializer. One visit per body and call.
	private static func typesBuiltInSendableFunctions(in module: TypeBodies) -> Set<TypeDescription> {
		GenerationWork.record(module.bodies.reduce(module.bodies.count) { $0 + $1.calls.count }, by: .findingHomesOfMockTypes)
		var isBuiltInSendableFunction = [Bool](repeating: false, count: module.bodies.count)
		var pending = module.bodies.indices.filter { module.bodies[$0].isSendable }
			+ module.bodies.lazy.filter(\.sendsArgumentsToActor).flatMap { $0.calls.map { Int($0.body) } }
		while let body = pending.popLast() {
			guard !isBuiltInSendableFunction[body] else { continue }
			isBuiltInSendableFunction[body] = true
			pending += module.bodies[body].calls.map { Int($0.body) }
		}
		return Set(module.bodies.indices.lazy.filter { isBuiltInSendableFunction[$0] }.map { module.bodies[$0].scope.instantiable.concreteInstantiable })
	}

	/// The types among `types` that the mocks build as one property beneath their roots’ own children, whatever each root
	/// and its children build of it themselves.
	///
	/// Beneath its own children a root builds a type that the mocks share where one of them, or a type that no two mocks
	/// share, builds it and the root doesn’t. Those are `MockWorldsTable.frontierDeclarations(ofWorld:)` of every root,
	/// found without a walk per root.
	///
	/// Asked only of a module that has such types. The work grows with the declarations and the edges between them, per
	/// root with the edges among its own children, and with what `childrenBuiltWithoutRoot` visits.
	private static func typesBuiltAsOnePropertyBeneathChildren(among types: Set<TypeDescription>, in table: MockWorldsTable) -> Set<TypeDescription> {
		guard !types.isEmpty else { return [] }
		var visitCount = table.declarationCount
		var childrenByRoot = [Int32: Set<Int32>]()
		var rootsByChild = [Int32: [Int32]]()
		for root in (0..<table.worldCount).map(table.rootDeclaration(ofWorld:)) {
			childrenByRoot[root] = Set(table.edges(of: root))
			for child in table.edges(of: root) {
				rootsByChild[child, default: []].append(root)
			}
		}
		var unsharedParentsByChild = [Int32: [Int32]]()
		var pending = [Int32]()
		for parent in 0..<Int32(table.declarationCount) where childrenByRoot[parent] == nil {
			let roots = rootsByChild[parent, default: []]
			for child in table.edges(of: parent) where table.shareableByDeclaration[Int(child)] {
				if table.shareableByDeclaration[Int(parent)] {
					// What a shared parent beneath a root’s children builds is found from the parent.
					let rootWithoutChild = roots.firstIndex { childrenByRoot[$0]?.contains(child) != true }
					visitCount += rootWithoutChild ?? roots.count
					if rootWithoutChild != nil {
						pending.append(child)
					}
				} else {
					unsharedParentsByChild[child, default: []].append(parent)
				}
			}
		}
		pending += childrenBuiltWithoutRoot(unsharedParentsByChild, childrenByRoot: childrenByRoot, rootsByChild: rootsByChild, in: table, visitCount: &visitCount)
		var isBuiltBeneathChildren = [Bool](repeating: false, count: table.declarationCount)
		var countByType = [TypeDescription: Int]()
		while let declaration = pending.popLast() {
			guard !isBuiltBeneathChildren[Int(declaration)] else { continue }
			isBuiltBeneathChildren[Int(declaration)] = true
			pending += table.edges(of: declaration)
			let type = table.declaration(ofID: declaration).scope.instantiable.concreteInstantiable
			if types.contains(type) {
				countByType[type, default: 0] += 1
			}
		}
		GenerationWork.record(visitCount, by: .findingHomesOfMockTypes)
		return Set(countByType.lazy.filter { $0.value == 1 }.map(\.key))
	}

	/// The types among the keys of `parentsByChild`, each with the unshared types that build it, that a root which doesn’t
	/// build the type itself leads to through one of them.
	///
	/// The walk goes up from the parents of a type and ends at the first such root. Types that the same roots build
	/// themselves share what it visited, so the work grows with the declarations and the edges between them for each group
	/// of such types that no other root leads to.
	private static func childrenBuiltWithoutRoot(_ parentsByChild: [Int32: [Int32]], childrenByRoot: [Int32: Set<Int32>], rootsByChild: [Int32: [Int32]], in table: MockWorldsTable, visitCount: inout Int) -> [Int32] {
		guard !parentsByChild.isEmpty else { return [] }
		var parents = [[Int32]](repeating: [], count: table.declarationCount)
		for parent in 0..<Int32(table.declarationCount) {
			for child in table.edges(of: parent) {
				visitCount += 1
				parents[Int(child)].append(parent)
			}
		}
		// By the roots that build a type themselves: the declarations that no other root leads to.
		var reachedByNoOtherRoot = [[Int32]: Set<Int32>]()
		return parentsByChild.keys.sorted().filter { child in
			let builders = rootsByChild[child, default: []]
			var known = reachedByNoOtherRoot.removeValue(forKey: builders) ?? []
			var visited = Set<Int32>()
			var pending = parentsByChild[child, default: []]
			var isReachedByOtherRoot = false
			while !isReachedByOtherRoot, let next = pending.popLast() {
				guard !known.contains(next), visited.insert(next).inserted else { continue }
				visitCount += 1
				isReachedByOtherRoot = childrenByRoot[next].map { !$0.contains(child) } ?? false
				pending += parents[Int(next)]
			}
			if !isReachedByOtherRoot {
				known.formUnion(visited)
			}
			reachedByNoOtherRoot[builders] = known
			return isReachedByOtherRoot
		}
	}

	/// By body: whether each mock writes its function, since it, or a body it calls, renames a property, builds one that
	/// nothing fulfills, takes two values of one label from above, or hands another module's public mock a builder, or builds
	/// a place, which `mock()` may take a builder for.
	private static func bodiesEachMockWrites(in module: TypeBodies, inlinePlaces: MockInlinePlaces, callers: [[Int]]) -> [Bool] {
		reaching(module.bodies.indices.filter { index in
			let body = module.bodies[index]
			let builtLabels = Set(body.calls.map { body.items[Int($0.spot)].property.label })
			let labelsFromAbove = Set(body.rows.map { module.values[Int($0.value)].property.label })
			let handsBuilder = body.scope.publicMockCall != nil && !body.builderArguments.isEmpty
			return handsBuilder || labelsFromAbove.count < body.rows.count || body.scope.instantiable.dependencies.contains { dependency in
				switch dependency.source {
				case .aliased:
					true
				case .instantiated:
					!builtLabels.contains(dependency.property.label)
				case .received, .forwarded:
					false
				}
			}
		} + inlinePlaces.bodies, callers: callers)
	}

	/// A type that a root builds again beneath it has a function that calls lead back to: a loop of calls.
	private static func rootsBuiltBeneathThemselves(in module: TypeBodies) -> Set<Int> {
		let recordsInLoops = Set(module.bodies.filter(\.isInLoopOfCalls).map { ObjectIdentifier($0.scope.identity) })
		return Set(module.roots.filter { recordsInLoops.contains(ObjectIdentifier(module.bodies[$0].scope.identity)) })
	}

	/// By body: the bodies that call it.
	static func callers(in module: TypeBodies) -> [[Int]] {
		var callers = [[Int]](repeating: [], count: module.bodies.count)
		for (caller, body) in module.bodies.enumerated() {
			for call in body.calls {
				callers[Int(call.body)].append(caller)
			}
		}
		return callers
	}

	/// By body: whether it is one of `bodies` or calls one, itself or through the bodies it calls.
	static func reaching(_ bodies: [Int], callers: [[Int]]) -> [Bool] {
		var isReaching = [Bool](repeating: false, count: callers.count)
		var pending = bodies
		while let body = pending.popLast() {
			guard !isReaching[body] else { continue }
			isReaching[body] = true
			pending += callers[body]
		}
		return isReaching
	}

	/// By body: whether it, or a body it calls, reads an argument’s default from a configuration whose members are `Sendable`.
	static func bodiesReadingSendableField(in module: TypeBodies, callers: [[Int]], sendableConfigurationTypeNames: Set<String>) -> [Bool] {
		reaching(module.bodies.indices.filter { index in
			let body = module.bodies[index]
			return !body.isRoot && !body.mockConstruction.fieldArguments.isEmpty && sendableConfigurationTypeNames.contains(body.scope.instantiable.concreteInstantiable.asSource)
		}, callers: callers)
	}

	private static func mayDeclareHome(_ instantiable: Instantiable, mockedTypes: Set<TypeDescription>, isDeclaredInModule: (Instantiable) -> Bool) -> Bool {
		guard MockHome.typeRefusal(of: instantiable) == nil else { return false }
		return switch instantiable.generateMock {
		case .internal, .public:
			mockedTypes.contains(instantiable.concreteInstantiable)
		case .none:
			instantiable.mockInitializer == nil && !instantiable.declarationType.isExtension && isDeclaredInModule(instantiable)
		}
	}
}

extension MockTypeBodies {
	/// The reads of the body of the index `body` as a mock's root or as a home, where code that spells `attributes` holds it.
	func reads(ofRoot body: Int, attributes: String) -> RootReads {
		// A public mock's configurations are its own, so its functions are none that an internal mock's could be.
		let sharesFunctions = !module.bodies[body].isPublicMockRoot
		let shared = { !sharesFunctions ? nil : homes.home(ofBody: $0, in: module, calledFrom: body, attributes: attributes) }
		let handsUnprovidedValues = unprovidedValues.areHanded(bySendableFunctionsOf: body, in: module) { shared($0) != nil }
		return RootReads(root: body, in: module, handsUnprovidedValues: handsUnprovidedValues, unprovidedValuesHanded: unprovidedValues.handed(besideForwardedValuesOf: module.bodies[body]), countedAs: .settlingReadsOfMock, shared: shared)
	}

	/// The indexes of the bodies whose homes `reads` calls.
	func calledHomes(of reads: RootReads) -> [Int32] {
		reads.functions.filter { $0.sharedName != nil }.map { Int32($0.body) }
	}

	/// What the files the functions of `reads` are written in import for them.
	func fulfillers(of reads: RootReads) -> Set<FulfillerImports.Fulfiller> {
		reads.functions.filter { $0.sharedName == nil }.reduce(into: Set()) { $0.formUnion(module.bodies[$1.body].fulfillers) }
	}

	/// The declarations of the homes `callers` reach through calls of homes, by the type whose file holds them, each with
	/// what it needs imported (`MockHomes.declarationsByHost(callers:selfHostedTypes:)`).
	/// - Throws: What writing a home’s function does (`RootCode`).
	func homeDeclarationsByHost(callers: [(host: TypeDescription, calledRows: [Int32])], selfHostedTypes: [TypeDescription]) throws -> (texts: [TypeDescription: [(type: TypeDescription, text: String, rows: [Int32])]], fulfillers: [TypeDescription: Set<FulfillerImports.Fulfiller>]) {
		var declarationByRow = [Int32: MockHomes.Declaration]()
		var typeByRow = [Int32: TypeDescription]()
		var fulfillersByRow = [Int32: Set<FulfillerImports.Fulfiller>]()
		var pending = callers.flatMap(\.calledRows)
		while let row = pending.popLast() {
			guard declarationByRow[row] == nil else { continue }
			let instantiable = module.bodies[Int(row)].scope.instantiable
			let reads = reads(ofRoot: Int(row), attributes: instantiable.mockAttributes)
			let lines = try RootCode(of: reads, in: module, writtenAs: MockTypeCodeForm(of: self, publicMock: nil))
				.sharedFunctionLines(named: ReservedName.mockBuilderFunctionName, attributes: instantiable.mockAttributes)
			let called = calledHomes(of: reads)
			declarationByRow[row] = MockHomes.Declaration(
				text: lines.map { GeneratedCodeText.indentingNonEmptyLines(of: $0, by: ScopeGenerator.standardIndent) }.joined(separator: "\n"),
				calledRows: called,
				callNames: [],
				functionNames: [:],
				heldRows: [row],
			)
			typeByRow[row] = instantiable.concreteInstantiable
			fulfillersByRow[row] = fulfillers(of: reads)
			pending += called
		}
		let texts = MockHomes.declarationsByHost(callers: callers, selfHostedTypes: selfHostedTypes, typeByRow: typeByRow, declarationByRow: declarationByRow)
		return (texts, texts.mapValues { $0.flatMap(\.rows).reduce(into: Set()) { $0.formUnion(fulfillersByRow[$1] ?? []) } })
	}
}
