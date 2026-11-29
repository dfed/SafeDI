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

/// The answers a mock root's whole world gives that are bottom-up facts of a subtree, folded once per declaration of the
/// mock worlds' shared graph (`MockWorldsSharedGraph`), so that a world joins its top graph with its frontiers' columns
/// (`MockWorldColumnsJoin`) rather than building its world whole.
///
/// The shared graph is acyclic: nothing a shareable declaration reaches lies on a cycle of the union of worlds
/// (`MockWorldsTable`). So each walk the world built whole makes with a visited set, from the root in generation or
/// declaration order, lists a frontier's subtree where it first reaches the frontier, as one walk from the frontier
/// alone lists it, less what the walk had already listed: every declaration it had visited before was finished, its
/// subtree listed. A frontier's column is that list, deduplicated as the walk deduplicates, and the join splices it.
///
/// Per declaration, in the shared graph's node order: the uncovered dependencies in first-meet order for each
/// inside-`@Sendable` entry state, each with whether a builder function on a path from the declaration to a creator
/// declares its label (`hiddenBelow`) and whether a type inside a `@Sendable` builder function instantiates it
/// (`inSendable`); the properties bound to `nil` outside every `@Sendable` function; the creators in declaration order,
/// each (property, type) once; the labels the subtree's types declare and the labels its properties are built as,
/// interned; the fulfillers its declarations need imported, interned; whether it holds an erased instantiator whose first
/// generic argument is not the forwarded properties of the type it builds (`isErasedInstantiatorForwardingOtherProperties`); whether a
/// declaration it builds has a twin anywhere in the union of the worlds (`MockTreeNamesFromWorld.Refusal.twin`); and,
/// beside them, what the capture check reads of each declaration and each variant of one (`capture`). A twin
/// is a fact of the declarations a world holds together, which no subtree decides, so the column is conservative: it
/// refuses wherever a declaration shares its cycle identity with one of any world, a superset of the world's own twins.
///
/// Built once per module with the shared graph, before any mock root decides whether it keeps its tree
/// (`MockWorldsGraph`), on one task; immutable and `Sendable`. It holds its columns and tables for as long as its owner
/// keeps them: one module's mock generation.
struct MockWorldsColumns: Sendable {
	/// An uncovered dependency a subtree lists, by its position in `dependencies`.
	struct UncoveredEntry: Sendable {
		let dependency: Int32
		/// Whether a type on a path from the declaration to a creator of the dependency, the declaration included and the
		/// creator not, declares its label.
		let hiddenBelow: Bool
		/// Whether a type inside a `@Sendable` builder function instantiates it, from the entry state.
		let inSendable: Bool
	}

	/// A type that creates an uncovered dependency, by their positions in `properties` and `types`.
	struct CreatorEntry: Sendable, Hashable {
		let property: Int32
		let type: Int32
	}

	/// One shared declaration's columns, as a join reads them.
	struct Node {
		let uncoveredOutside: ArraySlice<UncoveredEntry>
		let uncoveredInside: ArraySlice<UncoveredEntry>
		let unavailable: ArraySlice<Int32>
		let creators: ArraySlice<CreatorEntry>
		/// The interned set of labels the subtree's types declare, which `namesDeclaredInBuilderFunctions` asks in turn.
		let declaredLabels: Int32
		/// The interned set of labels the subtree's declarations are built as, whose builder functions it declares.
		let builtLabels: Int32
		/// The interned set of fulfillers the subtree's declarations need imported.
		let fulfillers: Int32
		/// Whether the subtree holds an erased instantiator whose first generic argument is not the forwarded properties of
		/// the type it builds, the declaration included.
		let holdsErased: Bool
		/// Whether a declaration the subtree builds beneath this one has a twin in the union of the worlds.
		let holdsTwinBeneath: Bool

		func uncovered(inside: Bool) -> ArraySlice<UncoveredEntry> {
			inside ? uncoveredInside : uncoveredOutside
		}
	}

	/// A declaration's cycle identity, as `TypeFactsGraph` computes it, by the run's IDs, so that two graphs compare it.
	private struct CycleIdentity: Hashable, Sendable {
		let property: Int32
		let concreteType: Int32
	}

	/// - Parameters:
	///   - shared: The mock worlds' shared graph, whose worlds' top graphs the twin column reads too.
	///   - declaredTypeNames: The names of the types the module sees, through which an erased instantiator's first generic
	///     argument is compared with the forwarded properties of the type it builds.
	init(shared: MockWorldsSharedGraph, declaredTypeNames: DeclaredTypeNames) {
		self.declaredTypeNames = declaredTypeNames
		capture = MockWorldsCaptureColumn(shared: shared.graph)
		let graph = shared.graph
		let nodeCount = graph.declarationCount
		// The cycle identities two declarations of the union of worlds share.
		var firstKeyByIdentity = [CycleIdentity: TypeFactsDeclaration.Key]()
		var twinIdentities = Set<CycleIdentity>()
		for nodes in [graph.graph.nodes] + shared.worlds.map(\.topGraph.graph.nodes) {
			for node in nodes {
				guard let identity = Self.cycleIdentity(of: node) else { continue }
				if let key = firstKeyByIdentity[identity] {
					if key != node.key {
						twinIdentities.insert(identity)
					}
				} else {
					firstKeyByIdentity[identity] = node.key
				}
			}
		}
		self.twinIdentities = twinIdentities

		var dependencies = TypeFactsInterner<Dependency>()
		var properties = TypeFactsInterner<Property>()
		var types = TypeFactsInterner<TypeDescription>()
		var labelSets = TypeFactsInterner<Set<String>>()
		var fulfillerSets = TypeFactsInterner<Set<FulfillerImports.Fulfiller>>()
		var dependencyProperties = [Int32]()

		// Rows indexed by node, filled children first: the components are numbered so that every component a node reaches
		// comes before it, and on this acyclic graph each node is a component of its own.
		var uncoveredRows = [[[UncoveredEntry]]](repeating: [[], []], count: nodeCount)
		var unavailableRows = [[Int32]](repeating: [], count: nodeCount)
		var creatorRows = [[CreatorEntry]](repeating: [], count: nodeCount)
		var declaredLabelRows = [Int32](repeating: -1, count: nodeCount)
		var builtLabelRows = [Int32](repeating: -1, count: nodeCount)
		var fulfillerRows = [Int32](repeating: -1, count: nodeCount)
		var holdsErasedRows = [Bool](repeating: false, count: nodeCount)
		var holdsTwinBeneathRows = [Bool](repeating: false, count: nodeCount)
		let order = (0..<nodeCount).sorted { graph.graph.componentByNode[$0] < graph.graph.componentByNode[$1] }
		for node in order {
			let declaration = DeclarationID(node)
			let dependenciesOfType = graph.scope(of: declaration).instantiable.dependencies
			let children = MockTreeNamesFromWorld.children(of: declaration, in: graph, declaredBy: dependenciesOfType)
			let ownUncovered = dependenciesOfType.filter { $0.source.isInstantiated && !children.labels.contains($0.property.label) }
			let ownUncoveredLabels = Set(ownUncovered.map(\.property.label))
			// The labels the type declares that hide a parameter beneath it: its own uncovered ones hide none.
			let declaredAbove = Set(dependenciesOfType.map(\.property.label)).subtracting(ownUncoveredLabels)
			var written = 1

			// The uncovered dependencies, for each entry state: the type's own, then each built child's in generation order,
			// in the state the child's builder function is entered in.
			for isInside in [false, true] {
				var entries = [UncoveredEntry]()
				var positionByProperty = [Int32: Int]()
				func merge(dependency: Int32, hiddenBelow: Bool, inSendable: Bool) {
					let property = dependencyProperties[Int(dependency)]
					if let position = positionByProperty[property] {
						let entry = entries[position]
						entries[position] = UncoveredEntry(dependency: entry.dependency, hiddenBelow: entry.hiddenBelow || hiddenBelow, inSendable: entry.inSendable || inSendable)
					} else {
						positionByProperty[property] = entries.count
						entries.append(UncoveredEntry(dependency: dependency, hiddenBelow: hiddenBelow, inSendable: inSendable))
					}
				}
				for dependency in ownUncovered {
					let id = dependencies.id(of: dependency)
					if Int(id) == dependencyProperties.count {
						dependencyProperties.append(properties.id(of: dependency.property))
					}
					merge(dependency: id, hiddenBelow: false, inSendable: isInside)
				}
				for child in children.built {
					let childIsInside = isInside || child.property.propertyType.isSendable
					for entry in uncoveredRows[Int(child.declaration)][childIsInside ? 1 : 0] {
						let label = properties.values[Int(dependencyProperties[Int(entry.dependency)])].label
						merge(dependency: entry.dependency, hiddenBelow: entry.hiddenBelow || declaredAbove.contains(label), inSendable: entry.inSendable)
					}
				}
				written += entries.count
				uncoveredRows[node][isInside ? 1 : 0] = entries
			}

			// Bound to `nil` outside every `@Sendable` function: the type's own, then each child's built outside one.
			var unavailable = [Int32]()
			var isUnavailable = Set<Int32>()
			for property in children.unavailable {
				let id = properties.id(of: property)
				if isUnavailable.insert(id).inserted {
					unavailable.append(id)
				}
			}
			for child in children.built where !child.property.propertyType.isSendable {
				for id in unavailableRows[Int(child.declaration)] where isUnavailable.insert(id).inserted {
					unavailable.append(id)
				}
			}
			written += unavailable.count
			unavailableRows[node] = unavailable

			// The creators, the type first, then each built child's in declaration order.
			var creators = [CreatorEntry]()
			var isCreator = Set<CreatorEntry>()
			let type = types.id(of: graph.scope(of: declaration).instantiable.concreteInstantiable)
			for dependency in ownUncovered {
				let entry = CreatorEntry(property: properties.id(of: dependency.property), type: type)
				if isCreator.insert(entry).inserted {
					creators.append(entry)
				}
			}
			for child in MockTreeNamesFromWorld.inDeclarationOrder(children.built) {
				for entry in creatorRows[Int(child)] where isCreator.insert(entry).inserted {
					creators.append(entry)
				}
			}
			written += creators.count
			creatorRows[node] = creators

			// The labels declared and built as, over the declarations a walk of built children visits.
			var declaredLabels = Set(dependenciesOfType.map(\.property.label))
			var builtLabels = Set<String>()
			if let property = graph.property(of: declaration) {
				builtLabels.insert(property.label)
			}
			var holdsTwinBeneath = false
			for child in children.built {
				declaredLabels.formUnion(labelSets.values[Int(declaredLabelRows[Int(child.declaration)])])
				builtLabels.formUnion(labelSets.values[Int(builtLabelRows[Int(child.declaration)])])
				holdsTwinBeneath = holdsTwinBeneath || holdsTwinBeneathRows[Int(child.declaration)] || (Self.cycleIdentity(of: graph.graph.nodes[Int(child.declaration)]).map(twinIdentities.contains) ?? false)
			}
			declaredLabelRows[node] = labelSets.id(of: declaredLabels)
			builtLabelRows[node] = labelSets.id(of: builtLabels)
			holdsTwinBeneathRows[node] = holdsTwinBeneath

			// The fulfillers and erased instantiators, over every declaration the subtree reaches.
			var fulfillers = Self.ownFulfillers(of: graph.graph.nodes[node])
			var holdsErased = Self.isErasedInstantiatorForwardingOtherProperties(declaration, in: graph, declaredTypeNames: declaredTypeNames)
			for child in graph.edges(from: declaration) {
				fulfillers.formUnion(fulfillerSets.values[Int(fulfillerRows[Int(child)])])
				holdsErased = holdsErased || holdsErasedRows[Int(child)]
			}
			fulfillerRows[node] = fulfillerSets.id(of: fulfillers)
			holdsErasedRows[node] = holdsErased
			GenerationWork.record(written, by: .foldingMockWorldColumns)
		}

		self.dependencies = dependencies.values
		self.dependencyProperties = dependencyProperties
		self.properties = properties.values
		self.types = types.values
		labelSetValues = labelSets.values
		fulfillerSetValues = fulfillerSets.values
		var columnNodes = [Node]()
		var outside = [UncoveredEntry]()
		var inside = [UncoveredEntry]()
		var unavailableEntries = [Int32]()
		var creatorEntries = [CreatorEntry]()
		for node in 0..<nodeCount {
			let outsideStart = outside.count
			let insideStart = inside.count
			let unavailableStart = unavailableEntries.count
			let creatorStart = creatorEntries.count
			outside += uncoveredRows[node][0]
			inside += uncoveredRows[node][1]
			unavailableEntries += unavailableRows[node]
			creatorEntries += creatorRows[node]
			columnNodes.append(Node(
				uncoveredOutside: outside[outsideStart...],
				uncoveredInside: inside[insideStart...],
				unavailable: unavailableEntries[unavailableStart...],
				creators: creatorEntries[creatorStart...],
				declaredLabels: declaredLabelRows[node],
				builtLabels: builtLabelRows[node],
				fulfillers: fulfillerRows[node],
				holdsErased: holdsErasedRows[node],
				holdsTwinBeneath: holdsTwinBeneathRows[node],
			))
		}
		nodes = columnNodes
	}

	/// Each shared declaration's columns, by its position in the shared graph.
	let nodes: [Node]
	/// The dependencies the entries name, and each one's position in `properties`.
	let dependencies: [Dependency]
	let dependencyProperties: [Int32]
	let properties: [Property]
	let types: [TypeDescription]
	/// The interned label and fulfiller sets, by ID.
	let labelSetValues: [Set<String>]
	let fulfillerSetValues: [Set<FulfillerImports.Fulfiller>]

	/// Whether `declaration` shares its cycle identity with another declaration of the union of the worlds.
	func isTwin(_ declaration: TypeFactsDeclaration) -> Bool {
		Self.cycleIdentity(of: declaration).map(twinIdentities.contains) ?? false
	}

	/// The property an entry's dependency is.
	func property(of entry: UncoveredEntry) -> Property {
		properties[Int(dependencyProperties[Int(entry.dependency)])]
	}

	private let twinIdentities: Set<CycleIdentity>

	/// A declaration's cycle identity, `nil` for a leaf, whose identity is its own.
	private static func cycleIdentity(of declaration: TypeFactsDeclaration) -> CycleIdentity? {
		guard declaration.key.leaf == .none else { return nil }
		let property = declaration.propertyID.map { declaration.scope.interner.asValidatedForDependencyCycles($0).raw } ?? -1
		return CycleIdentity(property: property, concreteType: declaration.scope.concreteTypeID.raw)
	}

	/// What a declaration needs imported for its own type (`TypeFactsImports`); a leaf and the root build none.
	static func ownFulfillers(of declaration: TypeFactsDeclaration) -> Set<FulfillerImports.Fulfiller> {
		guard declaration.key.leaf == .none, let property = declaration.property else { return [] }
		let instantiatedType = property.typeDescription.asInstantiatedType
		return FulfillerImports.Fulfiller.fulfillers(
			building: declaration.scope.instantiable,
			forPropertyOfType: instantiatedType,
			callingHandWrittenMock: declaration.scope.instantiable.mockReturnTypeIsCompatible(withPropertyType: instantiatedType),
		)
	}

	/// The names of the types the module sees, through which `holdsErased` compares an erased instantiator's first generic
	/// argument with the forwarded properties of the type it builds.
	let declaredTypeNames: DeclaredTypeNames
	/// What the capture check of a mock world reads at each frontier, per shared declaration and per variant of one
	/// (`MockWorldsCaptureColumn`).
	let capture: MockWorldsCaptureColumn

	/// Whether `declaration` of `world` is an erased instantiator whose first generic argument is not the forwarded
	/// properties of the type it builds, an error the tree's build reports, so that a root whose world holds one keeps its
	/// tree to report it. The world's places are the tree's, each checked as the tree checks a child it builds, through no
	/// other module's names (`ScopeGenerator.validateForwardedProperties(ofChildBuilding:as:)`); a hole's fill, which the tree
	/// checks through its hole's modules, is no place of a mock root's world.
	static func isErasedInstantiatorForwardingOtherProperties(_ declaration: DeclarationID, in world: TypeFactsGraph, declaredTypeNames: DeclaredTypeNames) -> Bool {
		switch world.kind(of: declaration) {
		case .erasedInstantiator, .sendableErasedInstantiator:
			!(world.property(of: declaration)?.firstGenericMatchesForwardedProperties(of: world.scope(of: declaration).instantiable, declaringModuleNames: [], declaredTypeNames: declaredTypeNames) ?? true)
		case .constant, .alias, .hole, .instantiator, .sendableInstantiator, .lazy, .sendableLazy:
			false
		}
	}

	/// Whether `world`, a mock root's world built whole, holds an erased instantiator whose first generic argument is not the
	/// forwarded properties of the type it builds (`isErasedInstantiatorForwardingOtherProperties(_:in:declaredTypeNames:)`):
	/// each declaration scanned counts (`GenerationWork.Step.scanningMockWorldForErased`).
	static func holdsErasedInstantiatorForwardingOtherProperties(inWorld world: TypeFactsGraph, declaredTypeNames: DeclaredTypeNames) -> Bool {
		var declarationsScanned = 0
		let holdsOne = (0..<Int32(world.declarationCount)).contains { declaration in
			declarationsScanned += 1
			return isErasedInstantiatorForwardingOtherProperties(declaration, in: world, declaredTypeNames: declaredTypeNames)
		}
		GenerationWork.record(declarationsScanned, by: .scanningMockWorldForErased)
		return holdsOne
	}
}

/// One mock world's answers, joined from its top graph (`MockWorldsSharedGraph.World.topGraph`) and its frontiers'
/// columns (`MockWorldsColumns`): its tree's names (`MockTreeNamesFromWorld`), its root's inputs, whether it holds an
/// erased instantiator, and the fulfillers its tree's declarations need imported. It holds the world's top graph and the columns, shared with the other
/// worlds' joins, for as long as its owner keeps it.
struct MockWorldColumnsJoin: Sendable {
	init(world: MockWorldsSharedGraph.World, columns: MockWorldsColumns) {
		topGraph = world.topGraph
		self.columns = columns
		var sharedNodeByTopNode = [Int32](repeating: -1, count: world.topGraph.declarationCount)
		for (topNode, sharedNode) in world.frontierNodes {
			sharedNodeByTopNode[Int(topNode)] = sharedNode
		}
		self.sharedNodeByTopNode = sharedNodeByTopNode
		frontierNodes = world.frontierNodes
	}

	let topGraph: TypeFactsGraph
	let columns: MockWorldsColumns

	/// The columns of `declaration` of the top graph, where it is a frontier.
	func column(of declaration: DeclarationID) -> MockWorldsColumns.Node? {
		let sharedNode = sharedNodeByTopNode[Int(declaration)]
		return sharedNode >= 0 ? columns.nodes[Int(sharedNode)] : nil
	}

	/// Whether `declaration` of the top graph has a twin in the union of the worlds.
	func isTwin(_ declaration: DeclarationID) -> Bool {
		columns.isTwin(topGraph.graph.nodes[Int(declaration)])
	}

	/// The names of `instantiable`'s mock's tree, as the world built whole answers them, but where a declaration has a twin
	/// in another world.
	func treeNames(of instantiable: Instantiable) -> MockTreeNamesFromWorld.Answer {
		var declarationVisits = 0
		return MockTreeNamesFromWorld.treeNames(of: instantiable, world: topGraph, declarationVisits: &declarationVisits, frontiers: self)
	}

	/// The root's inputs: its top graph's row 0 already joins its frontiers' rows.
	func rootInputs(spelledAs bound: Set<Property>) -> (inputs: MockRootParameterInputs, childrenInBuildOrder: [Property])? {
		MockTreeNamesFromWorld.rootInputs(ofWorld: topGraph, spelledAs: bound)
	}

	/// Whether the world holds an erased instantiator whose first generic argument is not the forwarded properties of the
	/// type it builds: a top declaration's own, or a frontier's column, which stands for the frontier and its subtree. Each
	/// top declaration scanned counts (`GenerationWork.Step.scanningMockWorldForErased`), never the subtree a frontier holds.
	var holdsErasedInstantiatorForwardingOtherProperties: Bool {
		var declarationsScanned = 0
		let holdsOne = (0..<Int32(topGraph.declarationCount)).contains { declaration in
			declarationsScanned += 1
			return if let column = column(of: declaration) {
				column.holdsErased
			} else {
				MockWorldsColumns.isErasedInstantiatorForwardingOtherProperties(declaration, in: topGraph, declaredTypeNames: columns.declaredTypeNames)
			}
		}
		GenerationWork.record(declarationsScanned, by: .scanningMockWorldForErased)
		return holdsOne
	}

	/// The fulfillers the world's declarations need imported (`TypeFactsImports`): the top declarations' own, then each
	/// distinct frontier set. It visits each declaration of the top graph once, however large the subtrees its frontiers
	/// share.
	var fulfillers: Set<FulfillerImports.Fulfiller> {
		GenerationWork.record(topGraph.declarationCount, by: .collectingTypesOfATree)
		var fulfillers = Set<FulfillerImports.Fulfiller>()
		for (node, declaration) in topGraph.graph.nodes.enumerated() where sharedNodeByTopNode[node] < 0 {
			fulfillers.formUnion(MockWorldsColumns.ownFulfillers(of: declaration))
		}
		for set in distinctSetIDs(\.fulfillers) {
			fulfillers.formUnion(columns.fulfillerSetValues[Int(set)])
		}
		return fulfillers
	}

	/// Each frontier's set ID of `set`, once, sorted by ID.
	private func distinctSetIDs(_ set: KeyPath<MockWorldsColumns.Node, Int32>) -> [Int32] {
		Set(frontierNodes.map { columns.nodes[Int($0.sharedNode)][keyPath: set] }).sorted()
	}

	private let sharedNodeByTopNode: [Int32]
	private let frontierNodes: [(topNode: Int32, sharedNode: Int32)]
}

/// The comparison of every mock world's joined answers (`MockWorldColumnsJoin`) with the answers of the world built
/// whole, handed to `comparesWorldBuiltWhole`, which only a test sets. It runs
/// where the mock worlds' pre-pass does (`MockWorldsSharing`).
public enum MockWorldColumnsObservation {
	@TaskLocal public static var comparesWorldBuiltWhole: TaskLocalFunction<@Sendable (MockWorldColumnsReport) -> Void>?

	/// What a mock root's promotion decides that its tree's names read (`MockTreeNamesFromWorld`), by mocked type.
	struct ComparedRoot: Sendable {
		let instantiable: Instantiable
		let received: Set<Property>
	}

	/// The report over the worlds of `graph`, each compared where `comparedRoots` holds its root's promotion, joined from
	/// the columns the module folded once (`MockWorldsGraph`). The worlds built whole are built here, and their work is no
	/// step of the run's (`GenerationWork`).
	static func report(of graph: MockWorldsGraph, comparedRoots: [TypeDescription: ComparedRoot]) -> MockWorldColumnsReport {
		let columns = graph.columns
		var differences = [String]()
		var unionTwinRefusals = [String]()
		var worldsCompared = 0
		var foldedWorlds = [(root: ConstructionScope, mockedTypeIsActor: Bool, frontier: Set<TypeFactsDeclaration.Key>)]()
		var wholeSendableConfigurations = Set<String>()
		for (world, sharedWorld) in zip(graph.worlds, graph.shared.worlds) {
			guard let root = comparedRoots[world.mockedType] else { continue }
			worldsCompared += 1
			let name = world.mockedType.asSource
			let join = MockWorldColumnsJoin(world: sharedWorld, columns: columns)
			GenerationWork.$observer.withValue(nil) {
				let whole = TypeFactsGraph(root: world.root, forMockGeneration: true)
				var declarationVisits = 0
				let wholeAnswer = MockTreeNamesFromWorld.treeNames(of: root.instantiable, world: whole, declarationVisits: &declarationVisits)
				let joinedAnswer = join.treeNames(of: root.instantiable)
				// The union of the worlds' twins refuses where the world's own may not (`MockWorldsColumns`): no difference.
				let refusesForUnionTwinAlone = refusal(of: joinedAnswer) == .twin && refusal(of: wholeAnswer) != .twin
				unionTwinRefusals += refusesForUnionTwinAlone && refusal(of: wholeAnswer) == nil ? [name] : []
				differences += difference(of: name, "names", joined: lines(of: joinedAnswer), builtWhole: lines(of: wholeAnswer), unless: refusesForUnionTwinAlone)
				let joinedInputs = lines(of: join.rootInputs(spelledAs: root.received))
				let wholeInputs = lines(of: MockTreeNamesFromWorld.rootInputs(ofWorld: whole, spelledAs: root.received))
				differences += difference(of: name, "inputs", joined: joinedInputs, builtWhole: wholeInputs)
				let wholeHoldsErased = MockWorldsColumns.holdsErasedInstantiatorForwardingOtherProperties(inWorld: whole, declaredTypeNames: columns.declaredTypeNames)
				differences += difference(of: name, "erased instantiator forwarding other properties", joined: ["\(join.holdsErasedInstantiatorForwardingOtherProperties)"], builtWhole: ["\(wholeHoldsErased)"])
				differences += difference(of: name, "root level nodes", joined: MockLowering.rootLevelNodes(ofWorld: join.topGraph).map { "\($0)" }, builtWhole: MockLowering.rootLevelNodes(ofWorld: whole).map { "\($0)" })
				differences += difference(
					of: name,
					"loop members bound nowhere",
					joined: UnbuiltMockRoot.loopMembersBoundNowhere(of: root.instantiable, inRootLevelOf: join.topGraph).map(\.asSource).sorted(),
					builtWhole: UnbuiltMockRoot.loopMembersBoundNowhere(of: root.instantiable, inRootLevelOf: whole).map(\.asSource).sorted(),
				)
				let wholeFulfillers = TypeFactsImports(root: world.root, buildingMock: true).fulfillers
				differences += difference(of: name, "fulfillers", joined: join.fulfillers.map { "\($0)" }.sorted(), builtWhole: wholeFulfillers.map { "\($0)" }.sorted())
				// The capture check over the top graph and the shared variants the world reaches, where the world takes its
				// facts from the shared graph, against the check over the world built whole.
				let captureCheckMockRoot = DependencyTreeGenerator.captureCheckMockRoot(boundProperties: root.received, instancesReadThroughWrapperParameters: [])
				if let joinedCapture = graph.sendableCaptureFound(inWorldOf: world.mockedType, mockRoot: captureCheckMockRoot) {
					let wholeCapture = DeclarationsAnsweringReads(world: whole, mockRoot: captureCheckMockRoot).sendableFunctionCapturesWrapper
					differences += difference(of: name, "sendable capture", joined: ["\(joinedCapture)"], builtWhole: ["\(wholeCapture)"])
				}
				foldedWorlds.append((
					root: world.root,
					mockedTypeIsActor: root.instantiable.declarationType == .actorType,
					frontier: Set(sharedWorld.frontierNodes.map { sharedWorld.topGraph.graph.nodes[Int($0.topNode)].key }),
				))
				wholeSendableConfigurations.formUnion(TypeFactsSendableConfigurations(root: world.root, mockedTypeIsActor: root.instantiable.declarationType == .actorType).typeNames)
			}
		}
		// The module's `Sendable` configurations, each world folded to its frontier and each shared declaration once per
		// context, against the union of every compared world folded whole.
		let joinedSendableConfigurations = GenerationWork.$observer.withValue(nil) {
			TypeFactsSendableConfigurations(worlds: foldedWorlds).typeNames
		}
		differences += difference(of: "the module", "sendable configurations", joined: joinedSendableConfigurations.sorted(), builtWhole: wholeSendableConfigurations.sorted())
		return MockWorldColumnsReport(worldsCompared: worldsCompared, differences: differences.sorted(), unionTwinRefusals: unionTwinRefusals.sorted())
	}
}

extension MockWorldColumnsObservation {
	private static func refusal(of answer: MockTreeNamesFromWorld.Answer) -> MockTreeNamesFromWorld.Refusal? {
		switch answer {
		case .names: nil
		case let .refused(refusal): refusal
		}
	}

	/// An answer as lines of text, a field each, or its refusal.
	private static func lines(of answer: MockTreeNamesFromWorld.Answer) -> [String] {
		switch answer {
		case let .names(names):
			MockTreeNamesObservation.fields(of: names, besideThoseOf: names).map { "\($0.field): \($0.tree)" }
		case let .refused(refusal):
			["refused \(refusal.rawValue)"]
		}
	}

	/// A root's inputs as lines of text, a field each, or `unspelled` where a received property has no spelling.
	private static func lines(of inputs: (inputs: MockRootParameterInputs, childrenInBuildOrder: [Property])?) -> [String] {
		inputs.map { inputs in
			MockTreeNamesObservation.fields(of: inputs.inputs, besideThoseOf: inputs.inputs, childrenInBuildOrder: (inputs.childrenInBuildOrder, inputs.childrenInBuildOrder)).map { "\($0.field): \($0.tree)" }
		} ?? ["unspelled"]
	}

	/// The one difference of `kind` for the root `name`, where the lines differ and nothing excuses it; otherwise none.
	/// The text is spelled only for a difference, which a passing run never has.
	private static func difference(of name: String, _ kind: String, joined: [String], builtWhole: [String], unless isExcused: Bool = false) -> [String] {
		isExcused || joined == builtWhole ? [] : ["\(name): \(kind) joined \(joined.filter { !builtWhole.contains($0) }) built whole \(builtWhole.filter { !joined.contains($0) })"]
	}
}

/// One module's comparison (`MockWorldColumnsObservation`).
public struct MockWorldColumnsReport: Sendable {
	/// How many worlds were compared.
	public let worldsCompared: Int
	/// Every way a joined answer differs from the world built whole's, sorted.
	public let differences: [String]
	/// The mocked types whose roots the union of the worlds' twins refuses where their worlds built whole answer, sorted:
	/// the conservative twin column's cost, which is no difference.
	public let unionTwinRefusals: [String]
}
