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

/// What one node of a world's graph stands for: a scope's record built as one property, erased or not, or as the fill of
/// a hole, or a world's root, built as no property; or a leaf its scope declares, an alias or a hole, which builds no
/// scope. Never a path: every place of one declaration builds the same children, so a world has as many nodes as its
/// types have properties, however many paths reach them. Its position in the world's graph is its declaration ID.
struct TypeFactsDeclaration: Hashable, Sendable {
	/// Whether the declaration builds a scope, or is an alias or a hole its scope declares.
	enum Leaf: UInt8, Hashable, Sendable {
		case none
		case alias
		case hole
	}

	/// Two declarations are equal when they build the same record as the same property, by its exact ID, alike, or are
	/// the same leaf of one record.
	struct Key: Hashable, Sendable {
		/// The record's identity, the declaring record's for a leaf: the declaration keeps the record alive.
		let record: ObjectIdentifier
		/// The raw `PropertyID` of the property built, or -1 for a world's root and a leaf.
		let property: Int32
		let erasedToConcreteExistential: Bool
		/// Whether the declaration is a fill a call passes for a hole, which reads the fields of the case it fills, rather
		/// than a child the record's type instantiates.
		let isFill: Bool
		let leaf: Leaf
		/// A leaf's position among its record's properties to generate, or -1.
		let leafIndex: Int32
	}

	init(scope: ConstructionScope, property: Property?, propertyID: PropertyID?, erasedToConcreteExistential: Bool, isFill: Bool) {
		self.scope = scope
		self.property = property
		self.propertyID = propertyID
		alias = nil
		isOnlyIfAvailableAlias = false
		key = Key(record: ObjectIdentifier(scope.identity), property: propertyID?.raw ?? -1, erasedToConcreteExistential: erasedToConcreteExistential, isFill: isFill, leaf: .none, leafIndex: -1)
	}

	/// A leaf `scope` declares: an alias of `fulfillingProperty`, or a hole where that is `nil`.
	init(leafOf scope: ConstructionScope, property: Property, at index: Int, erasedToConcreteExistential: Bool, aliasOf fulfillingProperty: Property?, onlyIfAvailable: Bool) {
		self.scope = scope
		self.property = property
		propertyID = nil
		alias = fulfillingProperty.map { Alias(property: property, fulfillingProperty: $0) }
		isOnlyIfAvailableAlias = onlyIfAvailable
		key = Key(record: ObjectIdentifier(scope.identity), property: -1, erasedToConcreteExistential: erasedToConcreteExistential, isFill: false, leaf: fulfillingProperty == nil ? .hole : .alias, leafIndex: Int32(index))
	}

	let key: Key
	/// The scope built, or the scope that declares a leaf, which only the graph's build and text read.
	let scope: ConstructionScope
	/// The property built, `nil` for a world's root, which only the graph's build and text read.
	let property: Property?
	/// The run's ID of the property built, `nil` for a world's root and a leaf, whose property the world reads by value.
	let propertyID: PropertyID?
	/// For an alias, its own property and the property it is fulfilled by.
	let alias: Alias?
	/// For an alias, the property it is fulfilled by.
	var aliasFulfillingProperty: Property? {
		alias?.fulfillingProperty
	}

	let isOnlyIfAvailableAlias: Bool

	/// An alias leaf's two properties, which every alias has.
	struct Alias {
		let property: Property
		let fulfillingProperty: Property
	}

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.key == rhs.key
	}

	func hash(into hasher: inout Hasher) {
		hasher.combine(key)
	}
}

/// How a declaration's type comes to exist, beside its kind (the property's form), which varies apart from it: an
/// `Instantiator<T>` whose `T` a hand-written mock builds is kind `instantiator`, construction `handWrittenMock`. Read
/// from the record: a call of another module's seam or public mock, a fill, or the type's own initializer. In a mock
/// world it is part of the declaration, and the mock writer's column decides `handWrittenMock` and
/// `constructionFunction` per declaration; until it lands no node holds either.
enum TypeFactsConstruction: UInt8, Sendable {
	case initializer
	case handWrittenMock
	case seamCall
	case publicMockCall
	case constructionFunction
	case fill
}

/// One world's graph: a node per declaration its root reaches, each with its edges in the order its scope lists them
/// (the properties it instantiates, aliases and holes, then the fills it passes), and its facts in flat columns indexed
/// by node or by edge: its kind, its edges' facts (`TypeFactsEdge`: the order its scope builds them in, the loops of
/// builders, the function each opens, the bindings before each), its bindings in the order its scope binds them, its
/// cycle identity and twin, the union facts of its subtree, its parents and its fills; and the least sets of reads each
/// subtree takes from above it (`ReadsFromAbove`). A world is one tree to generate: a production root, a seam's own tree,
/// or a mock root.
///
/// Its facts are columns of 32-bit IDs, small enums and bit sets, one set per world: declarations by position; labels,
/// properties, types, modules, declaration locations and reads by dense IDs in the order the build first meets them.
/// `Property`, `TypeDescription` and text are read only while the graph is built and for text: each node keeps its scope
/// and property, and the graph its values' spellings, which only text and a lookup read. Built from the frozen table
/// alone, without unfolding a path. Today it is built only where a test observes it (`TypeFactsReport`), beside the tree
/// each path builds, to be compared with it; nothing generates from it yet. It holds its columns, and a record per node,
/// for as long as its owner keeps it; nothing of it is stored between runs or handed to another module's run.
struct TypeFactsGraph: Sendable {
	/// - Parameters:
	///   - forMockGeneration: Whether the world is a mock root's, whose types are built with their hand-written mocks. What
	///     the mock root pins keys no variant: a pinned receive is handed `nil` or the root's value, one optional of the
	///     receive's own form, which one parameter carries (`TypeFactsMockRootPins`).
	///   - mockRootNames: What a mock root's lowering names that the node records of its world read; empty for a
	///     production root's world, and read by no fact of the graph.
	///   - rootDeclarations: What the root is handed, which answers the reads of its labels that its tree makes from above
	///     it: a seam's parameters, each deferred one as the memo its generated initializer binds under its label
	///     (`DependencyTreeGenerator.RootScopeInfo.SeamTree.rootDeclarations`); empty for every other root.
	init(root: ConstructionScope, forMockGeneration: Bool, mockRootNames: MockRootNames = MockRootNames(), rootDeclarations: [Property] = []) {
		var recordFacts = TypeFactsRecordFacts.ByRecord()
		self.init(root: root, forMockGeneration: forMockGeneration, mockRootNames: mockRootNames, rootDeclarations: rootDeclarations, recordFacts: &recordFacts)
	}

	/// A world's graph from its root, whose records' facts are read from, and made into, `recordFacts`: a store of its own,
	/// or the mock driver's, which every mock graph of the module shares (`TypeFactsRecordFacts.ByRecord`).
	init(root: ConstructionScope, forMockGeneration: Bool, mockRootNames: MockRootNames = MockRootNames(), rootDeclarations: [Property] = [], recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		let walk = TypeFactsWalk(root: root, recordFacts: &recordFacts)
		self.init(walk: walk, forMockGeneration: forMockGeneration, mockRootNames: mockRootNames, seeds: nil, rootDeclarations: rootDeclarations, recordFacts: &recordFacts)
	}

	/// A world's graph from its root where `seeds` is `nil`; otherwise the mock worlds' shared graph over `roots`, the
	/// declarations the mock worlds' top graphs call into, whose variants start from `seeds`, those calls by value
	/// (`MockWorldsSharedGraph`). The shared graph has no root: it pins nothing (the table shares no declaration a pin can
	/// reach) and holds no place.
	///
	/// A declaration `frontierRows` gives rows of is a frontier of a mock world's top graph: a leaf of it, whose rows are
	/// those of its subtree in the shared graph, by value, which no declaration of its own hides again, since they already
	/// hid what they hide there (`init(topOf:forMockGeneration:mockRootNames:frontierRows:)`).
	///
	/// Its records' facts are read from, and made into, `recordFacts`, the mock driver's store (`TypeFactsRecordFacts.ByRecord`).
	init(roots: [TypeFactsDeclaration], forMockGeneration: Bool, mockRootNames: MockRootNames, seeds: [Seed]?, frontierRows: (TypeFactsDeclaration) -> FrontierRows? = { _ in nil }, recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		let walk = TypeFactsWalk(roots: roots, frontierRows: frontierRows, recordFacts: &recordFacts)
		self.init(walk: walk, forMockGeneration: forMockGeneration, mockRootNames: mockRootNames, seeds: seeds, recordFacts: &recordFacts)
	}

	/// - Parameters:
	///   - walk: The walk of the world's declarations, which a caller that asked its cycle shape first hands on.
	init(walk: TypeFactsWalk, forMockGeneration: Bool, mockRootNames: MockRootNames = MockRootNames(), seeds: [Seed]? = nil, rootDeclarations: [Property] = []) {
		var recordFacts = TypeFactsRecordFacts.ByRecord()
		self.init(walk: walk, forMockGeneration: forMockGeneration, mockRootNames: mockRootNames, seeds: seeds, rootDeclarations: rootDeclarations, recordFacts: &recordFacts)
	}

	/// - Parameters:
	///   - recordFacts: What each record gives its facts, made once per record however many worlds reach it, where the
	///     module's type facts hand one to every world they build (`TypeFactsModuleSet.Builder`).
	init(walk: TypeFactsWalk, forMockGeneration: Bool, mockRootNames: MockRootNames, seeds: [Seed]?, rootDeclarations: [Property] = [], recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		var discarded = SeedInputs()
		self.init(walk: walk, forMockGeneration: forMockGeneration, mockRootNames: mockRootNames, seeds: seeds, rootDeclarations: rootDeclarations, recordFacts: &recordFacts, seedInputs: &discarded)
	}

	/// - Parameters:
	///   - recordFacts: What each record gives its facts (`init(walk:forMockGeneration:mockRootNames:seeds:rootDeclarations:recordFacts:)`).
	///   - seedInputs: Set to what `SeededRounds` and a frontier's rows read of this build.
	/// The values the graph holds, built once by `init(walk:…seedInputs:)` and then held behind one reference (`Storage`),
	/// so that a copy of the graph is one word: a generic user that holds the graph by value (`NodeRecords`) keeps no
	/// 1,864 bytes of it in each frame. A setter copies them into a new `Storage`; the graph’s vars are set a few times
	/// per build, never per element.
	private struct Fields: Sendable {
		let cycleIDs: [CycleID]
		let aliasHiddenColumnCount: Int
		let readColumn: [Int32]
		let readOffsets: [Int32]
		let labelColumn: [Int32]
		let labelOffsets: [Int32]
		var answerKeys: [Int32]
		var answerProperties: [Int32]
		var answerKindPositions: [Int]
		var answerIsInReadForm: [Bool]
		let frontierBuildsMockChildWithOverride: [Bool?]
		let frontierTreeNames: [FrontierRows.TreeNames?]
		let frontierRequiredSetsBeneath: [[MockWorldsPinColumns.RequiredSet]]
		var parentsAcrossSharedGraph: [MockWorldsSharedGraph.ParentsAcrossSharedGraph?] = .init()
		var variants: TypeFactsVariants
		var oneFunctionGroups: [[Int]]
		var variantBuildsInSendableFunction: [Bool]
		var variantIsMadeSendableByClosingCall: [Bool]
		var dropsClosingOfVariantMetAgain: Bool
		var outcomes: TypeFactsOutcomes
		var answerIsBeingBuilt: [Bool]
		var answerIsMadeAgain: [Bool]
		let madeAgain: MadeAgainEdges?
		var loopMembersSharedApart: [Int32]
		var madeAgainSetByNode: [Int32]
		let rootLoopMembersReadOutsideTheirLoop: [DeclarationID]
		var answerTexts: [String]
		let graph: OrderedGraph<TypeFactsDeclaration>
		let forMockGeneration: Bool
		let hasRoot: Bool
		let holesArePlaces: Bool
		var mockRootNames: MockRootNames
		var publicMockCallParts: MockWorldsCallParts = .init()
		let reads: ReadsFromAbove
		let kinds: [TypeFactsKind]
		let constructions: [TypeFactsConstruction]
		let nodeProperties: [Int32]
		let builtTypes: [Int32]
		let edgeFacts: [TypeFactsEdge]
		let buildsInsideSendableFunction: [Bool]
		let cycleFacts: TypeFactsCycleFacts?
		let bindings: [TypeFactsWorldBinding]
		let bindingOffsets: [Int32]
		let twins: [Int32]
		let buildsInSendableFunction: [Bool]
		let receives: TypeFactsReceives
		let ownEscapingTypeColumn: [Int32]
		let ownEscapingTypeOffsets: [Int32]
		let frontierTypesBeneath: FrontierTypesBeneath
		let rootLevelReceives: TypeFactsReceives?
		let casesBeneath: BitRows
		let parentOffsets: [Int32]
		let parents: [TypeFactsParent]
		let fills: [TypeFactsFill]
		let drawnFills: TypeFactsDrawnFills
		let fillPathEntries: [TypeFactsFillPathEntry]
		let fillFields: [TypeFactsFillField]
		let refusedFillDeclarations: [DeclarationID]
		let fillSitePathLabels: [Int32]
		let passUpOffsets: [Int32]
		let passUps: [TypeFactsPassUp]
		let fillHandedMemos: [TypeFactsHandedMemo]
		var propertyFacts: TypeFactsPropertyFacts
		let readTable: [Read]
		var labelTexts: [String]
		var labelIDsByText: GenerationWork.Shared<TypeFactsInterner<String>>
		let fillKeyTexts: [String]
		var propertyTable: [Property]
		let typeTable: [TypeDescription]
		let moduleNames: [String]
		let declarationLocations: [Dependency.DeclarationLocation]
		let owedFactsByNode: [TypeFactsOwedFacts]
		let valueGlobalIDs: TypeFactsWorldGlobalIDs
		let isCleanNode: [Bool]

		init(copying storage: Storage) {
			cycleIDs = storage.cycleIDs
			aliasHiddenColumnCount = storage.aliasHiddenColumnCount
			readColumn = storage.readColumn
			readOffsets = storage.readOffsets
			labelColumn = storage.labelColumn
			labelOffsets = storage.labelOffsets
			answerKeys = storage.answerKeys
			answerProperties = storage.answerProperties
			answerKindPositions = storage.answerKindPositions
			answerIsInReadForm = storage.answerIsInReadForm
			frontierBuildsMockChildWithOverride = storage.frontierBuildsMockChildWithOverride
			frontierTreeNames = storage.frontierTreeNames
			frontierRequiredSetsBeneath = storage.frontierRequiredSetsBeneath
			parentsAcrossSharedGraph = storage.parentsAcrossSharedGraph
			variants = storage.variants
			oneFunctionGroups = storage.oneFunctionGroups
			variantBuildsInSendableFunction = storage.variantBuildsInSendableFunction
			variantIsMadeSendableByClosingCall = storage.variantIsMadeSendableByClosingCall
			dropsClosingOfVariantMetAgain = storage.dropsClosingOfVariantMetAgain
			outcomes = storage.outcomes
			answerIsBeingBuilt = storage.answerIsBeingBuilt
			answerIsMadeAgain = storage.answerIsMadeAgain
			madeAgain = storage.madeAgain
			loopMembersSharedApart = storage.loopMembersSharedApart
			madeAgainSetByNode = storage.madeAgainSetByNode
			rootLoopMembersReadOutsideTheirLoop = storage.rootLoopMembersReadOutsideTheirLoop
			answerTexts = storage.answerTexts
			graph = storage.graph
			forMockGeneration = storage.forMockGeneration
			hasRoot = storage.hasRoot
			holesArePlaces = storage.holesArePlaces
			mockRootNames = storage.mockRootNames
			publicMockCallParts = storage.publicMockCallParts
			reads = storage.reads
			kinds = storage.kinds
			constructions = storage.constructions
			nodeProperties = storage.nodeProperties
			builtTypes = storage.builtTypes
			edgeFacts = storage.edgeFacts
			buildsInsideSendableFunction = storage.buildsInsideSendableFunction
			cycleFacts = storage.cycleFacts
			bindings = storage.bindings
			bindingOffsets = storage.bindingOffsets
			twins = storage.twins
			buildsInSendableFunction = storage.buildsInSendableFunction
			receives = storage.receives
			ownEscapingTypeColumn = storage.ownEscapingTypeColumn
			ownEscapingTypeOffsets = storage.ownEscapingTypeOffsets
			frontierTypesBeneath = storage.frontierTypesBeneath
			rootLevelReceives = storage.rootLevelReceives
			casesBeneath = storage.casesBeneath
			parentOffsets = storage.parentOffsets
			parents = storage.parents
			fills = storage.fills
			drawnFills = storage.drawnFills
			fillPathEntries = storage.fillPathEntries
			fillFields = storage.fillFields
			refusedFillDeclarations = storage.refusedFillDeclarations
			fillSitePathLabels = storage.fillSitePathLabels
			passUpOffsets = storage.passUpOffsets
			passUps = storage.passUps
			fillHandedMemos = storage.fillHandedMemos
			propertyFacts = storage.propertyFacts
			readTable = storage.readTable
			labelTexts = storage.labelTexts
			labelIDsByText = storage.labelIDsByText
			fillKeyTexts = storage.fillKeyTexts
			propertyTable = storage.propertyTable
			typeTable = storage.typeTable
			moduleNames = storage.moduleNames
			declarationLocations = storage.declarationLocations
			owedFactsByNode = storage.owedFactsByNode
			valueGlobalIDs = storage.valueGlobalIDs
			isCleanNode = storage.isCleanNode
		}

		init(walk: TypeFactsWalk, forMockGeneration: Bool, mockRootNames: MockRootNames, seeds: [Seed]?, rootDeclarations: [Property], recordFacts recordFactsByRecord: inout TypeFactsRecordFacts.ByRecord, seedInputs: inout SeedInputs) {
			let graph = walk.graph
			GenerationWork.record(graph.nodes.count, by: .buildingTypeFactsGraphs)
			let edgeEntries = walk.edgeEntries
			let edgeIsFill = walk.edgeIsFill
			let fillHoles = walk.fillHoles
			let fillsOfCalls = walk.fillsOfCalls
			let sendabilityCalls = walk.sendabilityCalls
			var fillKeys = walk.fillKeys
			let nodes = graph.nodes
			// The world's IDs, read from the IDs the records hold, and by value for what a record holds no ID of
			// (`TypeFactsRecordFacts`): every record of the world is its root's table's. A graph of no roots, the mock
			// worlds' shared graph where every world is built whole, holds no
			// record, and asks an empty table nothing.
			let interner = graph.nodes.first?.scope.interner ?? ConstructionInternerSpace(declarationsOf: [Instantiable]()).snapshot()
			var ids = TypeFactsWorldIDs(interner: interner)
			// Each node's frontier rows, from the walk's one call of the frontier closure per node.
			let frontiers = walk.frontiers

			// What each record of the world gives its facts, made once per record (`TypeFactsRecordFacts`).
			func recordFacts(of scope: ConstructionScope) -> TypeFactsRecordFacts {
				recordFactsByRecord.facts(of: scope)
			}
			// Per node: the property it is built as, the type it builds, and its kind.
			let nodeProperties = nodes.map { node in ids.id(ofPropertyOf: node) ?? -1 }
			let builtTypes = nodes.map { node in
				switch node.key.leaf {
				case .none:
					ids.id(of: node.scope.concreteTypeID)
				case .alias, .hole:
					// A leaf builds its own property's instantiated type, which its scope's record holds by ID.
					ids.id(of: node.scope.instantiatedTypeID(at: Int(node.key.leafIndex)))
				}
			}
			let kinds = nodes.map(TypeFactsGraph.kind(of:))
			let constructions = nodes.map { TypeFactsGraph.construction(of: $0, forMockGeneration: forMockGeneration) }

			// The receives of each node, its declarations, and the properties they compare.
			var ownRequired = [[Int32]]()
			var ownOnlyIfAvailable = [[Int32]]()
			var ownOnlyIfAvailableUnwrapped = [[Int32]]()
			// Each node's own receives only if available with the dependency that makes each, which the mock root's pins judge.
			var ownOnlyIfAvailableReceives = [[OwnOnlyIfAvailableReceive]](repeating: [], count: nodes.count)
			var declared = [[Int32]]()
			var ownEscapingTypeColumn = [Int32]()
			var ownEscapingTypeOffsets = [Int32]()
			var frontierTypesBeneath = [[Int32]?](repeating: nil, count: nodes.count)
			ownRequired.reserveCapacity(nodes.count)
			for (index, node) in nodes.enumerated() {
				if let frontier = frontiers[index] {
					ownRequired.append(frontier.required.map { ids.id(of: $0) })
					ownOnlyIfAvailable.append(frontier.onlyIfAvailable.map { ids.id(of: $0) })
					ownOnlyIfAvailableUnwrapped.append(frontier.onlyIfAvailableUnwrappedIncludingRequired.map { ids.id(of: $0) })
					declared.append([])
					ownEscapingTypeOffsets.append(Int32(ownEscapingTypeColumn.count))
					ownEscapingTypeColumn += frontier.typesDeclaredEscaping.map { ids.id(ofType: $0) }
					frontierTypesBeneath[index] = frontier.typesBeneath.map { ids.id(ofType: $0) }
					continue
				}
				var required = [Int32]()
				var onlyIfAvailable = [Int32]()
				var onlyIfAvailableUnwrapped = [Int32]()
				var declaredByNode = [Int32]()
				var escaping = [Int32]()
				switch node.key.leaf {
				case .alias:
					if let fulfillingProperty = node.aliasFulfillingProperty {
						if node.isOnlyIfAvailableAlias {
							onlyIfAvailable.append(ids.id(of: fulfillingProperty))
							if let dependency = node.scope.instantiable.dependencies.first(where: { $0.property == node.property }) {
								ownOnlyIfAvailableReceives[index].append(OwnOnlyIfAvailableReceive(property: ids.id(of: fulfillingProperty), dependency: dependency))
							}
							onlyIfAvailableUnwrapped.append(ids.id(of: fulfillingProperty.asUnwrappedProperty))
						} else {
							required.append(ids.id(of: fulfillingProperty))
						}
					}
				case .hole:
					break
				case .none:
					let recordIDs = recordFacts(of: node.scope)
					// A world's root is handed its forwarded properties by no scope above it, so they hide nothing its tree receives
					// but the instances of the wrappers among them, which its tree reads from those wrappers.
					let isRoot = node.property == nil
					for property in isRoot ? recordIDs.declaredAtRoot : recordIDs.declaredBeneathRoot {
						declaredByNode.append(ids.id(of: property))
					}
					let aliasIsDeclared = isRoot ? recordIDs.aliasIsDeclaredAtRoot : recordIDs.aliasIsDeclaredBeneathRoot
					for (dependencyIndex, dependency) in node.scope.instantiable.dependencies.enumerated() {
						switch dependency.source {
						case .instantiated, .forwarded:
							continue
						case let .received(isOnlyIfAvailable):
							let property = dependency.property
							if isOnlyIfAvailable {
								onlyIfAvailable.append(ids.id(of: property))
								onlyIfAvailableUnwrapped.append(ids.id(of: property.asUnwrappedProperty))
								ownOnlyIfAvailableReceives[index].append(OwnOnlyIfAvailableReceive(property: ids.id(of: property), dependency: dependency))
							} else {
								required.append(ids.id(of: property))
							}
						case let .aliased(fulfillingProperty, _, isOnlyIfAvailable):
							guard !aliasIsDeclared[dependencyIndex] else { continue }
							if isOnlyIfAvailable {
								onlyIfAvailable.append(ids.id(of: fulfillingProperty))
								onlyIfAvailableUnwrapped.append(ids.id(of: fulfillingProperty.asUnwrappedProperty))
								ownOnlyIfAvailableReceives[index].append(OwnOnlyIfAvailableReceive(property: ids.id(of: fulfillingProperty), dependency: dependency))
							} else {
								required.append(ids.id(of: fulfillingProperty))
							}
						}
					}
					for type in recordIDs.ownTypesDeclaredEscaping {
						escaping.append(ids.id(ofType: type))
					}
				}
				ownRequired.append(required)
				ownOnlyIfAvailable.append(onlyIfAvailable)
				ownOnlyIfAvailableUnwrapped.append(onlyIfAvailableUnwrapped)
				declared.append(declaredByNode)
				ownEscapingTypeOffsets.append(Int32(ownEscapingTypeColumn.count))
				ownEscapingTypeColumn += escaping
			}
			ownEscapingTypeOffsets.append(Int32(ownEscapingTypeColumn.count))
			// A seam call whose tree requires a pass-through through an alias received only if available requires it too.
			var ownRequiredThroughAlias = nodes.enumerated().map { index, node -> [Int32] in
				if let frontier = frontiers[index] {
					return frontier.requiredAliasFulfilling.map { ids.id(of: $0) }
				}
				guard node.key.leaf == .none, let seamCall = node.scope.seamCall else { return [] }
				return seamCall.requiredThroughAliasProperties.sorted().map { ids.id(of: $0) }
			}
			// Every child's property, and the fulfilling property of each alias, compared by the folds.
			let childProperties = nodes.map { node -> (instance: Int32, aliasFulfilling: Int32) in
				// A leaf's property has no ID of the run's, so the world reads its instance by value.
				let instance: Int32 = if let propertyID = node.propertyID {
					interner.instanceProperty(of: propertyID).map { ids.id(of: $0) } ?? -1
				} else if let property = node.property {
					(node.key.leaf == .alias ? property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding : property.asLazilyInstantiatedInstanceProperty).map { ids.id(of: $0) } ?? -1
				} else {
					-1
				}
				let aliasFulfilling = node.isOnlyIfAvailableAlias ? node.aliasFulfillingProperty.map { ids.id(of: $0) } ?? -1 : -1
				return (instance, aliasFulfilling)
			}
			// The forms a property provides and those a receive only if available of it reads are compared only where a receive
			// only if available, an alias, a fill or a call another tree answers can read them; a production world with none of
			// these, an ordinary module's, interns no form of its properties.
			let comparesForms = forMockGeneration
				|| ownOnlyIfAvailable.contains { !$0.isEmpty }
				|| frontiers.contains { $0 != nil }
				|| nodes.contains { node in
					node.key.leaf == .alias || node.key.isFill || !node.scope.holeArguments.isEmpty || node.scope.seamCall != nil || node.scope.publicMockCall != nil
				}
			let propertyFactsOfNodes = TypeFactsGraph.propertyFacts(of: &ids, extending: .empty, comparesForms: comparesForms)

			// The masks of what each node provides: a property it declares or forwards, the optional form of one, and, for a
			// receive only if available, each form it reads.
			var propertiesByUnwrapped = [Int32: [Int32]]()
			var propertiesByFormRead = [Int32: [Int32]]()
			for property in 0..<Int32(ids.properties.values.count) {
				propertiesByUnwrapped[propertyFactsOfNodes.unwrapped[Int(property)], default: []].append(property)
				for form in propertyFactsOfNodes.formsRead(by: property) {
					propertiesByFormRead[form, default: []].append(property)
				}
			}
			let propertyCount = ids.properties.values.count
			func provided(by node: Int, _ insert: (Int32) -> Void) {
				for property in declared[node] {
					insert(property)
					propertiesByUnwrapped[property]?.forEach(insert)
				}
			}
			func providesAFormRead(by node: Int, _ insert: (Int32) -> Void) {
				for property in declared[node] {
					propertiesByFormRead[property]?.forEach(insert)
				}
			}
			func followsEdge(_ edge: Int) -> Bool {
				!edgeIsFill[edge]
			}
			let requiredRows = ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in ownRequired[node].forEach(insert) },
				hidden: BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in provided(by: node, insert) },
				followsEdge: followsEdge,
			).rows
			let onlyIfAvailableRows = ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in ownOnlyIfAvailable[node].forEach(insert) },
				hidden: BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in
					provided(by: node, insert)
					providesAFormRead(by: node, insert)
				},
				followsEdge: followsEdge,
			).rows
			let onlyIfAvailableUnwrappedIncludingRequired = ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in ownOnlyIfAvailableUnwrapped[node].forEach(insert) },
				hidden: BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in providesAFormRead(by: node, insert) },
				followsEdge: followsEdge,
			).rows
			let received = BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in
				requiredRows.columns(inRow: node).forEach(insert)
				onlyIfAvailableRows.columns(inRow: node).forEach(insert)
			}
			// What a seam's caller is asked for counts the receives inside the fills its tree's seam calls pass
			// (`ScopeGenerator.requiredReceivedProperties`), so a second fold follows every edge. A world without fills
			// shares the first.
			// Along a fill edge, what the fill binds from the site's scope struct hides the fill's reads of it from the caller:
			// the place's fields, but where some route hands the fill a memo, the memo's (`FillsOfCall.structBindings`).
			let requiredIncludingFillsRows: BitRows
			let fillRows: (bound: BitRows, hiddenFromCaller: BitRows, onlyIfAvailableIncludingFills: BitRows)?
			// The memo each fill takes of each label some route hands it one of (`TypeFactsFill.handedMemoStart`).
			var handedMemoByLabelByEdge = [Int32: [String: ScopeGenerator.FillDispatcher.HandedMemo]]()
			if fillHoles.isEmpty {
				requiredIncludingFillsRows = requiredRows
				fillRows = nil
			} else {
				var fillStructBindingsByEdge = [Int32: ScopeGenerator.FillStructBindings]()
				let propertyValues = ids.properties.values
				for fillsOfCall in fillsOfCalls {
					let (bindingsByEdge, memoByLabelByEdge) = fillsOfCall.structBindings(
						receivedByFillTarget: { edge in
							Set(received.columns(inRow: Int(graph.edgeTargets[Int(edge)])).map { propertyValues[Int($0)] })
						},
						publicMockCallFillStructBindings: recordFacts(of: fillsOfCall.scope).publicMockCallFillStructBindings,
					)
					fillStructBindingsByEdge.merge(bindingsByEdge) { bindings, _ in bindings }
					handedMemoByLabelByEdge.merge(memoByLabelByEdge) { memoByLabel, _ in memoByLabel }
				}
				// A property no node reads or declares has no ID, and hides nothing.
				func rows(_ selected: (ScopeGenerator.FillStructBindings) -> Set<Property>) -> BitRows {
					BitRows(rowCount: graph.edgeCount, columnCount: propertyCount) { edge, insert in
						for case let id? in (fillStructBindingsByEdge[Int32(edge)].map(selected) ?? []).map({ ids.existingID(of: $0) }) {
							insert(id)
							propertiesByUnwrapped[id]?.forEach(insert)
						}
					}
				}
				let hiddenFromCaller = rows(\.hiddenFromCaller)
				requiredIncludingFillsRows = ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in ownRequired[node].forEach(insert) },
					hidden: BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in provided(by: node, insert) },
					hiddenAtEdge: hiddenFromCaller,
				).rows
				let onlyIfAvailableIncludingFillsRows = ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in ownOnlyIfAvailable[node].forEach(insert) },
					hidden: BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in
						provided(by: node, insert)
						providesAFormRead(by: node, insert)
					},
					hiddenAtEdge: hiddenFromCaller,
				).rows
				fillRows = (rows(\.bound), hiddenFromCaller, onlyIfAvailableIncludingFillsRows)
			}
			let onlyIfAvailableUnwrapped = BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in
				let requiredUnwrapped = Set(requiredRows.columns(inRow: node).map { propertyFactsOfNodes.unwrapped[Int($0)] })
				for property in onlyIfAvailableUnwrappedIncludingRequired.columns(inRow: node) where !requiredUnwrapped.contains(property) {
					insert(property)
				}
			}
			// What a subtree requires through an alias received only if available that a scope in it declares: the alias's
			// fulfilling property, where a child's tree requires the alias, or requires through an alias a property of the
			// alias's label that the alias provides a form of, carried up until a scope declares its label. The second reads
			// what the children require through aliases, so the rows are found again until no alias joins them.
			// The rows' columns are only the properties a requirement through an alias can name: a seam call's own, and each
			// alias's fulfilling property, which is all the fixed point adds. A declaration hides the columns of its label, so
			// what a node hides costs the aliases of the labels it declares, never every property that shares a label.
			var aliasColumnProperties = Set(ownRequiredThroughAlias.joined())
			for childProperty in childProperties where childProperty.aliasFulfilling >= 0 {
				aliasColumnProperties.insert(childProperty.aliasFulfilling)
			}
			let propertyByAliasColumn = aliasColumnProperties.sorted()
			var aliasColumnOfProperty = [Int32](repeating: -1, count: propertyCount)
			var aliasColumnsByLabel = [Int32: [Int32]]()
			for (column, property) in propertyByAliasColumn.enumerated() {
				aliasColumnOfProperty[Int(property)] = Int32(column)
				aliasColumnsByLabel[propertyFactsOfNodes.labels[Int(property)], default: []].append(Int32(column))
			}
			var aliasHiddenColumnCount = 0
			let hiddenByDeclaredLabels = BitRows(rowCount: nodes.count, columnCount: propertyByAliasColumn.count) { node, insert in
				for property in declared[node] {
					for column in aliasColumnsByLabel[propertyFactsOfNodes.labels[Int(property)]] ?? [] {
						aliasHiddenColumnCount += 1
						insert(column)
					}
				}
			}
			self.aliasHiddenColumnCount = aliasHiddenColumnCount
			func requiredAliasFulfillingRows() -> BitRows {
				let rows = ReadsFromAbove(
					graph: graph,
					// A requirement stops at the nearest declaration of its label, the scope's own included.
					own: BitRows(rowCount: nodes.count, columnCount: propertyByAliasColumn.count) { node, insert in
						for column in ownRequiredThroughAlias[node].map({ aliasColumnOfProperty[Int($0)] }) where !hiddenByDeclaredLabels.contains(column, inRow: node) {
							insert(column)
						}
					},
					hidden: hiddenByDeclaredLabels,
					followsEdge: followsEdge,
				).rows
				// Back to property IDs, in increasing order, as every other receive row holds them.
				return BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in
					for column in rows.columns(inRow: node) {
						insert(propertyByAliasColumn[Int(column)])
					}
				}
			}
			// By edge: one alias leaf is shared by every declaration of its scope, each of which requires it on its own.
			var aliasEdgesRequired = Set<Int>()
			var requiredAliasFulfilling = requiredAliasFulfillingRows()
			var aliasJoined = true
			while aliasJoined {
				aliasJoined = false
				for (index, node) in nodes.enumerated() where node.key.leaf == .none {
					let childEdges = graph.edgeIndices(from: index).filter(followsEdge)
					let children = childEdges.map { Int(graph.edgeTargets[$0]) }
					for (aliasEdge, alias) in zip(childEdges, children) where nodes[alias].key.leaf == .alias && childProperties[alias].aliasFulfilling >= 0 && !aliasEdgesRequired.contains(aliasEdge) {
						let aliasProperty = nodeProperties[alias]
						let isRequired = children.contains { child in
							requiredRows.contains(aliasProperty, inRow: child)
								|| requiredAliasFulfilling.columns(inRow: child).contains { property in
									propertyFactsOfNodes.labels[Int(property)] == propertyFactsOfNodes.labels[Int(aliasProperty)] && propertyFactsOfNodes.provides(aliasProperty, aFormReadBy: property)
								}
						}
						if isRequired {
							aliasEdgesRequired.insert(aliasEdge)
							ownRequiredThroughAlias[index].append(childProperties[alias].aliasFulfilling)
							aliasJoined = true
						}
					}
				}
				if aliasJoined {
					requiredAliasFulfilling = requiredAliasFulfillingRows()
				}
			}
			let receives = TypeFactsReceives(received: received, required: requiredRows, requiredIncludingFills: requiredIncludingFillsRows, fillRows: fillRows, onlyIfAvailableUnwrapped: onlyIfAvailableUnwrapped, requiredAliasFulfilling: requiredAliasFulfilling)
			// A call that fills a place requires what each fill's tree requires that no field the fill binds provides: the
			// caller's declaration, which the caller builds before the call (`Scope.callerReads(of:child:labelsHandedToReenteredFunctions:log:)`).
			// Only the order of siblings reads it, as the tree orders a scope's children by what the call's generator receives.
			var fillCallerRequired = [[Int32]](repeating: [], count: nodes.count)
			for (edge, hole) in fillHoles {
				let source = TypeFactsGraph.source(ofEdge: Int(edge), in: graph)
				// A fill binds each field of its place but one bound from a parameter the seam defers, which it reads from the
				// caller's scope, as the fill channel's fields say (`fillFields`, below).
				let bindsDeferredFields = hole.innerSeamType != nil && nodes[source].scope.publicMockCall == nil
				let boundLabels = Set(hole.fields.filter { !$0.isDeferredParameter || bindsDeferredFields }.map { ids.id(ofLabel: $0.property.label) })
				for property in requiredRows.columns(inRow: Int(graph.edgeTargets[Int(edge)])) where !boundLabels.contains(propertyFactsOfNodes.labels[Int(property)]) {
					fillCallerRequired[source].append(property)
				}
			}
			let siblingOrderReceives = if fillCallerRequired.allSatisfy(\.isEmpty) {
				receives
			} else {
				TypeFactsGraph.receives(addingRequired: fillCallerRequired, to: receives, ownRequired: ownRequired, onlyIfAvailableRows: onlyIfAvailableRows, graph: graph, hidden: BitRows(rowCount: nodes.count, columnCount: propertyCount) { node, insert in provided(by: node, insert) }, followsEdge: followsEdge)
			}
			// A mock root's world, whose root is its first node, with the mock root's pins applied at the root's level: to what
			// the root's level receives, and to what orders its children, which adds what its calls' fills require.
			func applyingRootLevelPins(to receives: TypeFactsReceives) -> TypeFactsReceives? {
				guard forMockGeneration, seeds == nil else { return nil }
				return TypeFactsGraph.rootLevelReceives(
					of: graph,
					edgeIsFill: edgeIsFill,
					receives: receives,
					onlyIfAvailable: onlyIfAvailableRows,
					onlyIfAvailableUnwrappedIncludingRequired: onlyIfAvailableUnwrappedIncludingRequired,
					ownOnlyIfAvailableReceives: ownOnlyIfAvailableReceives,
					properties: ids.properties.values,
					unwrapped: propertyFactsOfNodes.unwrapped,
					requiredSetsBeneath: { frontiers[$0]?.requiredSetsBeneath ?? [] },
					hiddenExactly: { node, insert in
						provided(by: node, insert)
						providesAFormRead(by: node, insert)
					},
					hiddenUnwrapped: providesAFormRead,
				)
			}
			let rootLevelReceives = applyingRootLevelPins(to: receives)
			let rootLevelSiblingOrderReceives = fillCallerRequired.allSatisfy(\.isEmpty) ? rootLevelReceives : applyingRootLevelPins(to: siblingOrderReceives)

			// A hole is a place only in a seam's own tree or a public mock's: in any other world it is a property passed `nil`.
			// The shared graph holds no place, and may hold no node.
			let holesArePlaces = if seeds == nil, let rootInstantiable = nodes.first?.scope.instantiable {
				rootInstantiable.generatesDependencyTree || (forMockGeneration && rootInstantiable.generateMock == .public)
			} else {
				false
			}
			// Whether a hole is beneath each node along every edge, fills included: a body whose subtree reads a case, its own or
			// through a fill it hands a seam it calls, reads it from the carrier of the function that encloses it.
			let casesBeneath = holesArePlaces && !forMockGeneration ? ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: nodes.count, columnCount: 1) { node, insert in
					if nodes[node].key.leaf == .hole {
						insert(0)
					}
				},
				hidden: BitRows(rowCount: nodes.count, columnCount: 1) { _, _ in },
			).rows : BitRows(rowCount: nodes.count, columnCount: 1) { _, _ in }
			// A hole inside a fill is a place too, whose siblings in the fill's tree start before it.
			let worldHoldsHoles = holesArePlaces && nodes.contains { $0.key.leaf == .hole }
			let carrierEdges = worldHoldsHoles ? TypeFactsGraph.carrierEdges(of: graph, edgeIsFill: edgeIsFill, builtTypes: builtTypes, nodeProperties: nodeProperties) : []

			// The order each scope builds its children in, and the loops of builders among them.
			var positions = [Int32](repeating: -1, count: graph.edgeCount)
			var loops = [Int32](repeating: -1, count: graph.edgeCount)
			// What each edge's member makes again as a member of its parent's loop of builders: a set per edge, never per node, so
			// one node that two parents' loops make different members again (or that one parent builds off its loop) is made
			// again per parent, each variant from the edge that made it.
			var madeAgainByEdge = [[LoopTarget]](repeating: [], count: graph.edgeCount)
			var hasLoop = false
			var rootLoopMembersReadOutsideTheirLoop = [DeclarationID]()
			for index in nodes.indices {
				let edges = graph.edgeIndices(from: index)
				let childEdges = edges.filter(followsEdge)
				let children = childEdges.map { edge -> SiblingOrder.Child in
					let target = Int(graph.edgeTargets[edge])
					return SiblingOrder.Child(
						property: nodeProperties[target],
						instance: childProperties[target].instance,
						node: Int32(target),
						isAlias: nodes[target].key.leaf == .alias,
						isErasedAlias: nodes[target].key.leaf == .alias && nodes[target].key.erasedToConcreteExistential,
						onlyIfAvailableAliasFulfilling: childProperties[target].aliasFulfilling,
						isCarrier: carrierEdges.contains(edge),
					)
				}
				let order = SiblingOrder.order(of: children, receives: index == 0 ? rootLevelSiblingOrderReceives ?? siblingOrderReceives : siblingOrderReceives, facts: propertyFactsOfNodes)
				for (position, child) in order.orderedIndices.enumerated() {
					positions[childEdges[child]] = Int32(position)
				}
				// A loop is named by its first member's position, which a member ordered before it does not know yet.
				for (child, edge) in childEdges.enumerated() where order.loopByChild[child] >= 0 {
					loops[edge] = positions[childEdges[order.loopByChild[child]]]
				}
				if index == 0 {
					rootLoopMembersReadOutsideTheirLoop = order.readOutsideTheirLoop.map { DeclarationID(graph.edgeTargets[childEdges[$0]]) }.sorted()
				}
				// Each member a child rebinds is a call of that member's node, sorted by property as the rebindings are. A rename
				// has no body and is no node a call reaches: a rebound rename is a call of the member it renames, the sibling
				// built as its fulfilling property, under the rename's label and property (`ScopeGenerator.LoopRebinding`).
				for (child, edge) in childEdges.enumerated() {
					let member = Int(graph.edgeTargets[edge])
					var targets = [(property: Property, target: LoopTarget)]()
					if nodes[member].key.leaf == .none {
						for rebound in order.reboundByChild[child] {
							let reboundEdge = childEdges[rebound]
							let target = Int(graph.edgeTargets[reboundEdge])
							// A leaf holds no property ID (`TypeFactsDeclaration.propertyID`), so a rename is labeled by its property.
							guard let property = nodes[target].property else { continue }
							switch nodes[target].key.leaf {
							case .none:
								guard let propertyID = nodes[target].propertyID else { continue }
								let label = ids.labelID(of: propertyID)
								targets.append((property, LoopTarget(node: Int32(target), label: label, memberLabel: label, parentEdge: Int32(reboundEdge), reboundDeclaration: Int32(target))))
							case .alias,
							     .hole:
								// A hole is no builder, so only a rename's fulfilling member is found.
								if let fulfillingProperty = nodes[target].aliasFulfillingProperty, let memberEdge = childEdges.first(where: { nodes[Int(graph.edgeTargets[$0])].key.leaf == .none && nodes[Int(graph.edgeTargets[$0])].property == fulfillingProperty }) {
									targets.append((property, LoopTarget(node: graph.edgeTargets[memberEdge], label: ids.labelID(of: property), memberLabel: ids.labelID(of: fulfillingProperty), parentEdge: Int32(memberEdge), reboundDeclaration: Int32(target))))
								}
							}
						}
					}
					// In the order the member's body first receives each, as `ScopeGenerator.reboundProperties` rebinds them.
					let positions = targets.isEmpty ? [:] : TypeFactsGraph.firstReceivePositions(of: Set(targets.map(\.property.label)), beneath: member, in: graph)
					let sortedTargets = targets.sorted {
						(positions[$0.property.label] ?? Int.max, $0.property) < (positions[$1.property.label] ?? Int.max, $1.property)
					}.map(\.target)
					hasLoop = hasLoop || !sortedTargets.isEmpty
					madeAgainByEdge[edge] = sortedTargets
				}
				// A child that lists a property a sibling before it lists is never built: it follows the children built.
				var unbuiltPosition = Int32(order.orderedIndices.count)
				for edge in childEdges where positions[edge] < 0 {
					positions[edge] = unbuiltPosition
					unbuiltPosition += 1
				}
				// The fills follow the children, as the generator orders a call's fills after what it builds: a fill whose tree
				// holds a place starts after the fills that hold none (`ScopeGenerator.startsAsCarrier`).
				var fillPosition = Int32(childEdges.count)
				for startsAsCarrier in [false, true] {
					for edge in edges where !followsEdge(edge) && carrierEdges.contains(edge) == startsAsCarrier {
						positions[edge] = fillPosition
						fillPosition += 1
					}
				}
			}

			// The bindings of each node, in the order its scope binds them: the forwarded properties, the dependencies a mock is
			// passed, then each child as it is built. A seam's own parameters are read from above its root, as its caller
			// hands them, and are no binding yet.
			var bindings = [TypeFactsWorldBinding]()
			var bindingOffsets = [Int32]()
			bindingOffsets.reserveCapacity(nodes.count + 1)
			var bindingsBefore = [Int32](repeating: 0, count: graph.edgeCount)
			for (index, node) in nodes.enumerated() {
				bindingOffsets.append(Int32(bindings.count))
				guard node.key.leaf == .none else { continue }
				let instantiable = node.scope.instantiable
				let recordIDs = recordFacts(of: node.scope)
				let declaringType = builtTypes[index]
				let module = instantiable.moduleName.map { ids.moduleID(ofName: $0) } ?? -1
				// Each binding names the location of the first dependency of its label (`TypeFactsRecordFacts`), then gives its
				// property's label and the property their IDs, in that order.
				func append(_ propertyIDs: (inout TypeFactsWorldIDs) -> (label: Int32, property: Int32), location: Dependency.DeclarationLocation?, isSeamParameter: Bool = false, isForwarded: Bool = false, isReceivedOnlyIfAvailable: Bool = false, isRebound: Bool = false) {
					let location = location.map { ids.id(of: $0) } ?? -1
					let (label, property) = propertyIDs(&ids)
					bindings.append(TypeFactsWorldBinding(
						label: label,
						property: property,
						declaringType: declaringType,
						declarationLocation: location,
						parameterTakingType: -1,
						declaringModule: module,
						isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable,
						isSeamParameter: isSeamParameter,
						isCycleParameter: false,
						isReboundByBuilderFunction: isRebound,
						isForwarded: isForwarded,
					))
				}
				for (dependencyIndex, dependency) in instantiable.dependencies.enumerated() where dependency.source == .forwarded {
					append({ ($0.labelID(of: dependency.property), $0.id(of: dependency.property)) }, location: recordIDs.dependencyLocations[dependencyIndex], isForwarded: true)
				}
				for (dependency, location) in zip(node.scope.instantiatedDependenciesNotGenerated, recordIDs.notGeneratedLocations) {
					append({ ($0.labelID(of: dependency.property), $0.id(of: dependency.property)) }, location: location)
				}
				let edges = graph.edgeIndices(from: index)
				var childEdgesByPosition = [Int](repeating: 0, count: edges.count(where: followsEdge))
				for edge in edges where followsEdge(edge) {
					childEdgesByPosition[Int(positions[edge])] = edge
				}
				for edge in childEdgesByPosition {
					bindingsBefore[edge] = Int32(bindings.count) - bindingOffsets[index]
					let target = Int(graph.edgeTargets[edge])
					let child = nodes[target]
					if let propertyID = child.propertyID {
						append({ ($0.labelID(of: propertyID), $0.id(of: propertyID)) }, location: recordIDs.entryLocations[Int(edgeEntries[edge])], isReceivedOnlyIfAvailable: child.isOnlyIfAvailableAlias, isRebound: loops[edge] >= 0)
					} else if let property = child.property {
						append({ ($0.labelID(of: property), $0.id(of: property)) }, location: recordIDs.entryLocations[Int(edgeEntries[edge])], isReceivedOnlyIfAvailable: child.isOnlyIfAvailableAlias, isRebound: loops[edge] >= 0)
					}
				}
				for edge in edges where !followsEdge(edge) {
					bindingsBefore[edge] = Int32(bindings.count) - bindingOffsets[index]
				}
			}
			bindingOffsets.append(Int32(bindings.count))

			let (cycleIDs, twins) = TypeFactsGraph.cycleIdentitiesAndTwins(count: nodes.count) { nodes[$0] }

			// The edges' facts.
			var edgeFacts = [TypeFactsEdge]()
			edgeFacts.reserveCapacity(graph.edgeCount)
			var fillHoleByEdge = [Int32: SeamSignature.Hole]()
			for (edge, hole) in fillHoles {
				fillHoleByEdge[edge] = hole
			}
			for index in nodes.indices {
				for edge in graph.edgeIndices(from: index) {
					let target = graph.edgeTargets[edge]
					// A fill opens what its fulfiller's wrapper opens, or, where the place is built in another `@Sendable` function,
					// that function.
					let targetOpens = TypeFactsGraph.opens(nodes[Int(target)])
					let opens = fillHoleByEdge[Int32(edge)].map { $0.isSendable && targetOpens != .sendableInstantiatorBuilder && targetOpens != .sendableLazyWrapper ? TypeFactsFunctionOpened.otherSendableFunction : targetOpens } ?? targetOpens
					edgeFacts.append(TypeFactsEdge(
						child: target,
						buildPosition: positions[edge],
						loop: loops[edge],
						opens: opens,
						isFill: edgeIsFill[edge],
						bindingsBefore: bindingsBefore[edge],
						isCallEdge: graph.componentByNode[Int(target)] == graph.componentByNode[index] && graph.isOnCycle(index),
						isCarrier: carrierEdges.contains(edge),
					))
				}
			}

			// The nodes some route builds inside a `@Sendable` function: beneath an edge that opens one, through every edge but a
			// call of a cycle, whose callee's function is declared apart. Each node is marked once.
			var buildsInsideSendableFunction = [Bool](repeating: false, count: nodes.count)
			var insideSendableToVisit = [Int]()
			for edge in edgeFacts.indices where edgeFacts[edge].opens.isSendable && !edgeFacts[edge].isCallEdge && !buildsInsideSendableFunction[Int(edgeFacts[edge].child)] {
				buildsInsideSendableFunction[Int(edgeFacts[edge].child)] = true
				insideSendableToVisit.append(Int(edgeFacts[edge].child))
			}
			while let node = insideSendableToVisit.popLast() {
				for edge in graph.edgeIndices(from: node) where !edgeFacts[edge].isCallEdge && !buildsInsideSendableFunction[Int(edgeFacts[edge].child)] {
					buildsInsideSendableFunction[Int(edgeFacts[edge].child)] = true
					insideSendableToVisit.append(Int(edgeFacts[edge].child))
				}
			}

			// The parents of each node, in the order the walk meets each edge, each with the bindings before its edge.
			var parentCounts = [Int32](repeating: 0, count: nodes.count + 1)
			for edge in 0..<graph.edgeCount {
				parentCounts[Int(graph.edgeTargets[edge]) + 1] += 1
			}
			for index in nodes.indices {
				parentCounts[index + 1] += parentCounts[index]
			}
			let parentOffsets = parentCounts
			var parentSlots = parentCounts
			var parents = [TypeFactsParent](repeating: TypeFactsParent(parent: -1, segmentStart: 0, segmentCount: 0), count: graph.edgeCount)
			for index in nodes.indices {
				for edge in graph.edgeIndices(from: index) {
					let target = Int(graph.edgeTargets[edge])
					parents[Int(parentSlots[target])] = TypeFactsParent(parent: Int32(index), segmentStart: bindingOffsets[index], segmentCount: bindingsBefore[edge])
					parentSlots[target] += 1
				}
			}

			// The fills each call passes, with their fill paths and whether each builds in a `@Sendable` function, and whether
			// each node does.
			let sendability = TypeFactsFillSendability.buildsInSendableFunction(
				in: graph,
				edgeIsFill: edgeIsFill,
				opensSendableFunction: nodes.map { node in
					switch TypeFactsGraph.opens(node) {
					case .sendableInstantiatorBuilder, .sendableLazyWrapper:
						true
					case .none, .instantiatorBuilder, .otherSendableFunction:
						false
					}
				},
				calls: sendabilityCalls,
				keyCount: fillKeys.values.count,
			)
			var fills = [TypeFactsFill]()
			var fillPathEntries = [TypeFactsFillPathEntry]()
			var fillFields = [TypeFactsFillField]()
			var fillSitePathLabels = [Int32]()
			var fillHandedMemos = [TypeFactsHandedMemo]()
			// Each fill's case nested by type, which one fill of a call generates the code of (`TypeFactsDrawnFills`); a place with
			// no such case is a case of its own, named by its fill key, which names no case: a case's key ends in its name, a
			// fill key in the place's path.
			var fillCaseKeys = TypeFactsInterner<String>()
			var fillCaseKeyIDs = [Int32]()
			for (edge, hole) in fillHoles {
				fillCaseKeyIDs.append(fillCaseKeys.id(of: hole.enumPlace == nil ? ScopeGenerator.fillKey(of: hole) : ScopeGenerator.fillCaseKey(of: hole)))
				let source = TypeFactsGraph.source(ofEdge: Int(edge), in: graph)
				let isPublicMock = nodes[source].scope.publicMockCall != nil
				let stackStart = Int32(fillPathEntries.count)
				for (property, concreteType) in zip(hole.fillPropertyStack, hole.fillConcreteTypeStack) {
					fillPathEntries.append(TypeFactsFillPathEntry(property: ids.id(of: property), concreteType: ids.id(ofType: concreteType)))
				}
				// A fill binds each field of its place but one bound from a parameter the seam defers, which it reads from the
				// caller's scope as inline does, unless the place is passed up from a seam the seam calls, whose memo it reads
				// from the struct (`ScopeGeneratorUnderConstruction.fillUnderConstruction`).
				let bindsDeferredFields = hole.innerSeamType != nil && !isPublicMock
				let fieldStart = Int32(fillFields.count)
				for field in hole.fields where !field.isDeferredParameter || bindsDeferredFields {
					fillFields.append(TypeFactsFillField(label: ids.id(ofLabel: field.property.label), property: ids.id(of: field.property), declaringType: ids.id(ofType: field.declaringType)))
				}
				let refusal: TypeFactsFillRefusal? = if forMockGeneration {
					.mockWorld
				} else if TypeFactsGraph.closesCycleOnItsPath(fillAt: Int(edge), hole: hole, in: graph) {
					.closer
				} else if !hole.cycleReentryDeclarations.isEmpty || !hole.reenteringCallDeclarations.isEmpty || !hole.reenteringPlaceFields.isEmpty || TypeFactsGraph.callsItsSeamAgain(fillAt: Int(edge), calledType: builtTypes[source], builtTypes: builtTypes, in: graph) {
					.cycleReentry
				} else {
					nil
				}
				let sitePathStart = Int32(fillSitePathLabels.count)
				for property in hole.pathBeforePropertyInItsFill {
					fillSitePathLabels.append(ids.id(ofLabel: property.label))
				}
				// By label, so no dictionary's order reaches the column.
				let handedMemoStart = Int32(fillHandedMemos.count)
				for (label, memo) in (handedMemoByLabelByEdge[edge] ?? [:]).sorted(by: { $0.key < $1.key }) {
					fillHandedMemos.append(TypeFactsHandedMemo(label: ids.id(ofLabel: label), property: ids.id(of: memo.property), deferral: memo.deferral))
				}
				fills.append(TypeFactsFill(
					edge: edge,
					calledType: builtTypes[source],
					isPublicMock: isPublicMock,
					holeIndex: edgeEntries[Int(edge)],
					filledHoleOwnerType: ids.id(ofType: hole.ownerType),
					stackStart: stackStart,
					stackCount: Int32(fillPathEntries.count) - stackStart,
					fieldStart: fieldStart,
					fieldCount: Int32(fillFields.count) - fieldStart,
					refusal: refusal,
					sitePathStart: sitePathStart,
					sitePathCount: Int32(fillSitePathLabels.count) - sitePathStart,
					holeIsSendable: hole.isSendable,
					buildsInSendableFunction: sendability.fillBuildsInSendableFunction[Int(edge)],
					key: fillKeys.id(of: ScopeGenerator.fillKey(of: hole)),
					handedMemoStart: handedMemoStart,
					handedMemoCount: Int32(fillHandedMemos.count) - handedMemoStart,
				))
			}

			// The bindings and fills intern properties no node holds, whose facts an answer's provided forms read, and so do the
			// root's declarations. No graph is built with seeds that hold an answer: a seed's answer is interned by the round
			// that adds it (`SeededRounds.add(_:)`).
			let rootDeclarationIDs = rootDeclarations.map { (property: $0, id: ids.id(of: $0)) }
			let propertyFacts = TypeFactsGraph.propertyFacts(of: &ids, extending: propertyFactsOfNodes, comparesForms: comparesForms)

			// The reads each node makes itself, and those it hides: each read of a label it binds.
			var readInterner = TypeFactsInterner<Read>()
			// The forms each node's own receives only if available declare, by label and kind, as columns of their own.
			var formInterner = TypeFactsInterner<OnlyIfAvailableForm>()
			var ownFormsByNode = [[Int32]]()
			let ownReadsByNode = zip(nodes, frontiers).map { node, frontier in
				if let frontier {
					ownFormsByNode.append(frontier.formsRead.map { formInterner.id(of: OnlyIfAvailableForm(label: ids.id(ofLabel: $0.label), kindPosition: $0.kindPosition)) })
					return frontier.reads.map { read in readInterner.id(of: read.label.map { Read(read.channel, label: ids.id(ofLabel: $0)) } ?? Read(read.channel)) }
				}
				var ownForms = [OnlyIfAvailableForm]()
				let reads = TypeFactsGraph.ownReads(of: node, forMockGeneration: forMockGeneration, ids: &ids, recordFacts: recordFacts(of:), formsReadOnlyIfAvailable: &ownForms).map { readInterner.id(of: $0) }
				ownFormsByNode.append(ownForms.map { formInterner.id(of: $0) })
				return reads
			}
			let own = BitRows(rowCount: nodes.count, columnCount: readInterner.values.count) { index, insert in
				ownReadsByNode[index].forEach(insert)
			}
			var readsByLabel = [[Int32]](repeating: [], count: ids.labels.values.count)
			for (id, read) in readInterner.values.enumerated() where read.channel.asksAboutLabel {
				readsByLabel[Int(read.label)].append(Int32(id))
			}
			// A fill builds its place's property: its tree beneath it reads that label as still being built, and its own read is
			// the caller's (`Scope`'s fill, which builds the property past the caller's declarations).
			let hidden = BitRows(rowCount: nodes.count, columnCount: readInterner.values.count) { index, insert in
				for binding in bindings[Int(bindingOffsets[index])..<Int(bindingOffsets[index + 1])] where frontiers[index] == nil {
					readsByLabel[Int(binding.label)].forEach(insert)
				}
				if nodes[index].key.isFill, let propertyID = nodes[index].propertyID, let label = ids.existingLabelID(of: propertyID) {
					readsByLabel[Int(label)].forEach(insert)
				}
			}
			// A call's edge to a fill hides what the fill binds as fields, which the call's other fills do not.
			var fillIndexByEdge = [Int32: Int]()
			for (index, fill) in fills.enumerated() {
				fillIndexByEdge[fill.edge] = index
			}
			let hiddenAtEdge = BitRows(rowCount: graph.edgeCount, columnCount: readInterner.values.count) { edge, insert in
				guard let fill = fillIndexByEdge[Int32(edge)].map({ fills[$0] }) else { return }
				for field in fillFields[Int(fill.fieldStart)..<Int(fill.fieldStart + fill.fieldCount)] {
					readsByLabel[Int(field.label)].forEach(insert)
				}
			}
			// A member binds each label it rebinds at the top of its body, which its parent's edge answers for every read of the
			// label from beneath it (`answers`), so no node hides a rebound read: the reads closure keeps them, and the member's
			// made-again calls, every member any of its parents' loops make again in it, are edges of the closure. Another
			// member's rename binds that member under the rename's label and calls its function, so the parent's edge answers
			// the member's own label too; a member's rename of itself calls its own function, whose read of its own label is
			// answered as at its parent's edge.
			let madeAgain = hasLoop ? MadeAgainEdges(
				graph: graph,
				setsByEdge: madeAgainByEdge.map { $0.map { ($0.node, $0.label, $0.parentEdge, $0.reboundDeclaration, $0.memberLabel) } },
				readCount: readInterner.values.count,
				answeredAtParentEdge: { member, parentEdge in
					var answeredLabels = [Int32]()
					for target in madeAgainByEdge[Int(parentEdge)] {
						answeredLabels.append(target.label)
						if target.memberLabel != target.label, target.node != member {
							answeredLabels.append(target.memberLabel)
						}
					}
					if let ownLabel = nodes[Int(member)].propertyID.flatMap({ ids.existingLabelID(of: $0) }) {
						answeredLabels.append(ownLabel)
					}
					return answeredLabels.flatMap { readsByLabel[Int($0)] }
				},
			) : nil
			self.madeAgain = madeAgain
			self.rootLoopMembersReadOutsideTheirLoop = rootLoopMembersReadOutsideTheirLoop

			self.graph = graph
			self.forMockGeneration = forMockGeneration
			hasRoot = seeds == nil
			self.mockRootNames = mockRootNames
			self.holesArePlaces = holesArePlaces
			self.constructions = constructions
			self.kinds = kinds
			self.nodeProperties = nodeProperties
			self.builtTypes = builtTypes
			self.edgeFacts = edgeFacts
			self.buildsInsideSendableFunction = buildsInsideSendableFunction
			cycleFacts = TypeFactsCycleFacts(graph: graph, twins: twins)
			self.bindings = bindings
			self.bindingOffsets = bindingOffsets
			self.twins = twins
			buildsInSendableFunction = sendability.nodeBuildsInSendableFunction
			self.receives = receives
			self.ownEscapingTypeColumn = ownEscapingTypeColumn
			self.ownEscapingTypeOffsets = ownEscapingTypeOffsets
			self.frontierTypesBeneath = FrontierTypesBeneath(frontierTypesBeneath)
			self.rootLevelReceives = rootLevelReceives
			self.casesBeneath = casesBeneath
			self.parentOffsets = parentOffsets
			self.parents = parents
			self.fills = fills
			// A place is a hole a tree builds: in a mock's tree every hole, elsewhere a hole that is not `nil`, an optional one
			// that nothing fulfills (`ScopeGeneratorUnderConstruction.addHoleGenerator`). A call that passes a place up leads to
			// it too.
			drawnFills = TypeFactsDrawnFills(
				graph: graph,
				fills: fills,
				caseKeys: fillCaseKeyIDs,
				caseKeyCount: fillCaseKeys.values.count,
				keyCount: fillKeys.values.count,
				nodeLeadsToPlace: zip(nodes, frontiers).map { node, frontier in
					switch node.key.leaf {
					case .hole:
						forMockGeneration || node.property?.typeDescription.isOptional == false
					case .alias:
						false
					case .none:
						frontier == nil && node.scope.holeArguments.contains { argument in
							switch argument {
							case .passUp:
								true
							case .fill:
								false
							}
						}
					}
				},
			)
			self.fillPathEntries = fillPathEntries
			self.fillFields = fillFields
			refusedFillDeclarations = Array(Set(fills.compactMap { $0.refusal == nil ? nil : graph.edgeTargets[Int($0.edge)] })).sorted()
			self.fillSitePathLabels = fillSitePathLabels
			// The holes each call passes up, which the caller's declarations hold no type to fill, each with the case of the
			// called signature that holds it.
			var passUpOffsets: [Int32] = [0]
			var passUps = [TypeFactsPassUp]()
			for node in nodes {
				if node.key.leaf == .none, let calledBuilders = node.scope.calledBuilders {
					for case let (index, .passUp(hole)) in node.scope.holeArguments.enumerated() {
						passUps.append(TypeFactsPassUp(holeIndex: Int32(index), calledCaseIndex: Int32(calledBuilders.caseIndexBySite[hole.site] ?? -1)))
					}
				}
				passUpOffsets.append(Int32(passUps.count))
			}
			self.passUpOffsets = passUpOffsets
			self.passUps = passUps
			self.fillHandedMemos = fillHandedMemos
			self.propertyFacts = propertyFacts
			owedFactsByNode = TypeFactsGraph.owedFacts(of: graph, forMockGeneration: forMockGeneration, refusedFillDeclarations: refusedFillDeclarations)
			propertyTable = ids.properties.values
			typeTable = ids.types.values
			moduleNames = ids.modules.values
			declarationLocations = ids.locations.values
			valueGlobalIDs = TypeFactsWorldGlobalIDs(properties: ids.properties.globalIDs, types: ids.types.globalIDs, labels: ids.labels.globalIDs)
			let reads = ReadsFromAbove(graph: graph, own: own, hidden: hidden, hiddenAtEdge: hiddenAtEdge, madeAgain: madeAgain)
			self.reads = reads
			// A world folds its declarations once per world; the module folds a clean one once (`TypeFactsModuleReads`). A root,
			// whose key builds no property, binds what it declares at the root.
			isCleanNode = seeds != nil ? [Bool](repeating: false, count: nodes.count) : TypeFactsCleanDeclarations.clean(
				in: graph,
				isNodeWorldBound: { (nodes[$0].key.property < 0 && nodes[$0].key.leaf == .none) || frontiers[$0] != nil },
				isEdgeWorldBound: { edgeIsFill[$0] || !madeAgainByEdge[$0].isEmpty },
			)
			// The receives only if available each node's subtree reads from above it, by label: the property each receives, or
			// an alias only if available is fulfilled by. A node's bindings hide every receive of their labels, as they hide the
			// reads, so these are the receives a declaration answering a read of the label at an edge is read by.
			// Only a declaration of a receive's label answers a read of it, a binding or a child built at its edge, so a receive
			// of a label nothing in the world declares is asked about nowhere: folding it, it climbed to the root and every row
			// on its way held it, which grew with the world's declarations times its receives.
			var labelIsDeclared = [Bool](repeating: false, count: ids.labels.values.count)
			for binding in bindings {
				labelIsDeclared[Int(binding.label)] = true
			}
			for property in nodeProperties where property >= 0 {
				labelIsDeclared[Int(propertyFacts.labels[Int(property)])] = true
			}
			// The fold's columns are the receives it folds alone, numbered densely, each label's in one range, so a binding hides
			// its label's range a word at a time: hiding every property of the label made each binding insert every property
			// the module declares under it, and hiding each of the label's columns grew with the bindings times the types whose
			// receives share the label. A world with no such receive folds nothing.
			var receivesByFoldedLabel = [Int32: [Int32]]()
			var foldedLabels = [Int32]()
			var isFolded = Set<Int32>()
			for receives in ownOnlyIfAvailable {
				for property in receives where !isFolded.contains(property) {
					let label = propertyFacts.labels[Int(property)]
					guard labelIsDeclared[Int(label)] else { continue }
					isFolded.insert(property)
					if receivesByFoldedLabel[label] == nil {
						foldedLabels.append(label)
					}
					receivesByFoldedLabel[label, default: []].append(property)
				}
			}
			var columnByReceive = [Int32: Int32]()
			var receiveByColumn = [Int32]()
			var columnsByLabel = [Int32: Range<Int32>]()
			for label in foldedLabels {
				let start = Int32(receiveByColumn.count)
				for property in receivesByFoldedLabel[label] ?? [] {
					columnByReceive[property] = Int32(receiveByColumn.count)
					receiveByColumn.append(property)
				}
				columnsByLabel[label] = start..<Int32(receiveByColumn.count)
			}
			let ownColumns = ownOnlyIfAvailable.map { receives in
				receives.compactMap { columnByReceive[$0] }
			}
			let onlyIfAvailableReceivesByLabel: [[Int32: [Int32]]]
			if receiveByColumn.isEmpty {
				onlyIfAvailableReceivesByLabel = [[Int32: [Int32]]](repeating: [:], count: graph.nodes.count)
			} else {
				var hiddenWords = 0
				let onlyIfAvailableReceives = ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, columnCount: receiveByColumn.count) { index, insert in
						ownColumns[index].forEach(insert)
					},
					hidden: BitRows.ofRanges(rowCount: nodes.count, columnCount: receiveByColumn.count, rangesOfRow: { index, insert in
						for binding in bindings[Int(bindingOffsets[index])..<Int(bindingOffsets[index + 1])] {
							if let range = columnsByLabel[Int32(binding.label)] {
								insert(range)
								hiddenWords += BitRows.words(spannedBy: range).count
							}
						}
					}),
					// A member binds each label it rebinds at the top of its body, which hides the receives beneath it from the
					// declarations above the parent's edge whose set it makes again.
					hiddenAtEdge: madeAgain == nil ? nil : BitRows.ofRanges(rowCount: graph.edgeCount, columnCount: receiveByColumn.count, rangesOfRow: { edge, insert in
						for target in madeAgainByEdge[edge] {
							if let range = columnsByLabel[Int32(target.label)] {
								insert(range)
								hiddenWords += BitRows.words(spannedBy: range).count
							}
						}
					}),
				)
				GenerationWork.record(hiddenWords, by: .hidingOnlyIfAvailableReceives)
				onlyIfAvailableReceivesByLabel = graph.nodes.indices.map { index in
					var receivesByLabel = [Int32: [Int32]]()
					onlyIfAvailableReceives.rows.forEachColumn(inRow: index) { column, _ in
						let property = receiveByColumn[Int(column)]
						receivesByLabel[propertyFacts.labels[Int(property)], default: []].append(property)
					}
					return receivesByLabel
				}
			}
			// The forms of each label each node's subtree reads only if available from above it, the reads its variants'
			// parameters serve, folded as the reads are.
			var formsByLabel = [[Int32]](repeating: [], count: ids.labels.values.count)
			for (id, form) in formInterner.values.enumerated() {
				formsByLabel[Int(form.label)].append(Int32(id))
			}
			let formsReadFromAbove = ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: nodes.count, columnCount: formInterner.values.count) { index, insert in
					ownFormsByNode[index].forEach(insert)
				},
				hidden: BitRows(rowCount: nodes.count, columnCount: formInterner.values.count) { index, insert in
					for binding in bindings[Int(bindingOffsets[index])..<Int(bindingOffsets[index + 1])] where frontiers[index] == nil {
						formsByLabel[Int(binding.label)].forEach(insert)
					}
				},
			)
			readTable = readInterner.values
			labelTexts = ids.labels.values
			// The lookup of a label's text, which the cycle parameters' order asks: the one map of the world's values.
			var labelIDsByText = TypeFactsInterner<String>()
			for label in ids.labels.values {
				_ = labelIDsByText.id(of: label)
			}
			self.labelIDsByText = GenerationWork.Shared(labelIDsByText)
			let valuesHashed = ids.valuesHashed
			fillKeyTexts = fillKeys.values
			var readColumn = [Int32]()
			var readOffsets = [Int32]()
			var labelColumn = [Int32]()
			var labelOffsets = [Int32]()
			var labelSeen = [Int32](repeating: -1, count: ids.labels.values.count)
			for index in graph.nodes.indices {
				readOffsets.append(Int32(readColumn.count))
				labelOffsets.append(Int32(labelColumn.count))
				reads.rows.forEachColumn(inRow: index) { read, _ in
					readColumn.append(read)
					let label = readInterner.values[Int(read)].label
					if label >= 0, labelSeen[Int(label)] != Int32(index) {
						labelSeen[Int(label)] = Int32(index)
						labelColumn.append(label)
					}
				}
			}
			readOffsets.append(Int32(readColumn.count))
			labelOffsets.append(Int32(labelColumn.count))
			self.readColumn = readColumn
			self.readOffsets = readOffsets
			self.labelColumn = labelColumn
			self.labelOffsets = labelOffsets
			frontierBuildsMockChildWithOverride = frontiers.contains { $0 != nil } ? frontiers.map { $0?.buildsMockChildWithOverride } : []
			frontierTreeNames = frontiers.contains { $0 != nil } ? frontiers.map { $0?.treeNames } : []
			frontierRequiredSetsBeneath = frontiers.contains { $0 != nil } ? frontiers.map { $0?.requiredSetsBeneath ?? [] } : []
			self.cycleIDs = cycleIDs
			let seedAnswers = TypeFactsGraph.seedAnswers(
				of: graph,
				seeds: seeds,
				inputs: SeedInputs(
					ids: ids,
					propertyLabels: propertyFactsOfNodes.labels,
					bindingsBefore: bindingsBefore,
					forms: (table: formInterner.values, rows: formsReadFromAbove.rows),
					onlyIfAvailableReceivesByLabel: onlyIfAvailableReceivesByLabel,
					comparesForms: comparesForms,
					onlyIfAvailable: onlyIfAvailableRows,
					onlyIfAvailableUnwrappedIncludingRequired: onlyIfAvailableUnwrappedIncludingRequired,
				),
				reads: reads,
				readTable: readInterner.values,
				nodeProperties: nodeProperties,
				bindings: bindings,
				bindingOffsets: bindingOffsets,
				propertyFacts: propertyFacts,
				forMockGeneration: forMockGeneration,
				holesArePlaces: holesArePlaces,
				casesBeneath: casesBeneath,
				edgeFacts: edgeFacts,
				madeAgain: madeAgain,
				fills: fills,
				fillFields: fillFields,
				rootDeclarations: rootDeclarationIDs,
				twins: twins,
				cycleIDs: cycleIDs,
				readColumn: readColumn,
				readOffsets: readOffsets,
			)
			seedInputs = seedAnswers.inputs
			answerIsBeingBuilt = seedAnswers.isBeingBuilt
			answerIsMadeAgain = seedAnswers.isMadeAgain
			answerTexts = seedAnswers.texts
			answerKeys = seedAnswers.keys
			answerProperties = seedAnswers.properties
			answerKindPositions = seedAnswers.kindPositions
			answerIsInReadForm = seedAnswers.isInReadForm
			variants = seedAnswers.variants
			oneFunctionGroups = seedAnswers.joined.oneFunctionGroups
			variantBuildsInSendableFunction = seedAnswers.joined.variantBuildsInSendableFunction
			variantIsMadeSendableByClosingCall = seedAnswers.joined.variantIsMadeSendableByClosingCall
			dropsClosingOfVariantMetAgain = seedAnswers.joined.dropsClosingOfVariantMetAgain
			madeAgainSetByNode = seedAnswers.joined.madeAgainSetByNode
			loopMembersSharedApart = seedAnswers.joined.loopMembersSharedApart
			outcomes = seedAnswers.outcomes
			GenerationWork.record(valuesHashed, by: .hashingWorldValues)
		}
	}

	/// The graph’s values behind one reference; holds them as long as some copy of the graph does.
	private final class Storage: Sendable {
		let cycleIDs: [CycleID]
		let aliasHiddenColumnCount: Int
		let readColumn: [Int32]
		let readOffsets: [Int32]
		let labelColumn: [Int32]
		let labelOffsets: [Int32]
		let answerKeys: [Int32]
		let answerProperties: [Int32]
		let answerKindPositions: [Int]
		let answerIsInReadForm: [Bool]
		let frontierBuildsMockChildWithOverride: [Bool?]
		let frontierTreeNames: [FrontierRows.TreeNames?]
		let frontierRequiredSetsBeneath: [[MockWorldsPinColumns.RequiredSet]]
		let parentsAcrossSharedGraph: [MockWorldsSharedGraph.ParentsAcrossSharedGraph?]
		let variants: TypeFactsVariants
		let oneFunctionGroups: [[Int]]
		let variantBuildsInSendableFunction: [Bool]
		let variantIsMadeSendableByClosingCall: [Bool]
		let dropsClosingOfVariantMetAgain: Bool
		let outcomes: TypeFactsOutcomes
		let answerIsBeingBuilt: [Bool]
		let answerIsMadeAgain: [Bool]
		let madeAgain: MadeAgainEdges?
		let loopMembersSharedApart: [Int32]
		let madeAgainSetByNode: [Int32]
		let rootLoopMembersReadOutsideTheirLoop: [DeclarationID]
		let answerTexts: [String]
		let graph: OrderedGraph<TypeFactsDeclaration>
		let forMockGeneration: Bool
		let hasRoot: Bool
		let holesArePlaces: Bool
		let mockRootNames: MockRootNames
		let publicMockCallParts: MockWorldsCallParts
		let reads: ReadsFromAbove
		let kinds: [TypeFactsKind]
		let constructions: [TypeFactsConstruction]
		let nodeProperties: [Int32]
		let builtTypes: [Int32]
		let edgeFacts: [TypeFactsEdge]
		let buildsInsideSendableFunction: [Bool]
		let cycleFacts: TypeFactsCycleFacts?
		let bindings: [TypeFactsWorldBinding]
		let bindingOffsets: [Int32]
		let twins: [Int32]
		let buildsInSendableFunction: [Bool]
		let receives: TypeFactsReceives
		let ownEscapingTypeColumn: [Int32]
		let ownEscapingTypeOffsets: [Int32]
		let frontierTypesBeneath: FrontierTypesBeneath
		let rootLevelReceives: TypeFactsReceives?
		let casesBeneath: BitRows
		let parentOffsets: [Int32]
		let parents: [TypeFactsParent]
		let fills: [TypeFactsFill]
		let drawnFills: TypeFactsDrawnFills
		let fillPathEntries: [TypeFactsFillPathEntry]
		let fillFields: [TypeFactsFillField]
		let refusedFillDeclarations: [DeclarationID]
		let fillSitePathLabels: [Int32]
		let passUpOffsets: [Int32]
		let passUps: [TypeFactsPassUp]
		let fillHandedMemos: [TypeFactsHandedMemo]
		let propertyFacts: TypeFactsPropertyFacts
		let readTable: [Read]
		let labelTexts: [String]
		let labelIDsByText: GenerationWork.Shared<TypeFactsInterner<String>>
		let fillKeyTexts: [String]
		let propertyTable: [Property]
		let typeTable: [TypeDescription]
		let moduleNames: [String]
		let declarationLocations: [Dependency.DeclarationLocation]
		let owedFactsByNode: [TypeFactsOwedFacts]
		let valueGlobalIDs: TypeFactsWorldGlobalIDs
		let isCleanNode: [Bool]
		/// The module's columns of the world's mode, once the world's set has frozen (`TypeFactsGraph.moduleColumns`).
		let moduleColumns: TypeFactsFrozenModuleColumns?

		init(_ fields: Fields, moduleColumns: TypeFactsFrozenModuleColumns?) {
			self.moduleColumns = moduleColumns
			cycleIDs = fields.cycleIDs
			aliasHiddenColumnCount = fields.aliasHiddenColumnCount
			readColumn = fields.readColumn
			readOffsets = fields.readOffsets
			labelColumn = fields.labelColumn
			labelOffsets = fields.labelOffsets
			answerKeys = fields.answerKeys
			answerProperties = fields.answerProperties
			answerKindPositions = fields.answerKindPositions
			answerIsInReadForm = fields.answerIsInReadForm
			frontierBuildsMockChildWithOverride = fields.frontierBuildsMockChildWithOverride
			frontierTreeNames = fields.frontierTreeNames
			frontierRequiredSetsBeneath = fields.frontierRequiredSetsBeneath
			parentsAcrossSharedGraph = fields.parentsAcrossSharedGraph
			variants = fields.variants
			oneFunctionGroups = fields.oneFunctionGroups
			variantBuildsInSendableFunction = fields.variantBuildsInSendableFunction
			variantIsMadeSendableByClosingCall = fields.variantIsMadeSendableByClosingCall
			dropsClosingOfVariantMetAgain = fields.dropsClosingOfVariantMetAgain
			outcomes = fields.outcomes
			answerIsBeingBuilt = fields.answerIsBeingBuilt
			answerIsMadeAgain = fields.answerIsMadeAgain
			madeAgain = fields.madeAgain
			loopMembersSharedApart = fields.loopMembersSharedApart
			madeAgainSetByNode = fields.madeAgainSetByNode
			rootLoopMembersReadOutsideTheirLoop = fields.rootLoopMembersReadOutsideTheirLoop
			answerTexts = fields.answerTexts
			graph = fields.graph
			forMockGeneration = fields.forMockGeneration
			hasRoot = fields.hasRoot
			holesArePlaces = fields.holesArePlaces
			mockRootNames = fields.mockRootNames
			publicMockCallParts = fields.publicMockCallParts
			reads = fields.reads
			kinds = fields.kinds
			constructions = fields.constructions
			nodeProperties = fields.nodeProperties
			builtTypes = fields.builtTypes
			edgeFacts = fields.edgeFacts
			buildsInsideSendableFunction = fields.buildsInsideSendableFunction
			cycleFacts = fields.cycleFacts
			bindings = fields.bindings
			bindingOffsets = fields.bindingOffsets
			twins = fields.twins
			buildsInSendableFunction = fields.buildsInSendableFunction
			receives = fields.receives
			ownEscapingTypeColumn = fields.ownEscapingTypeColumn
			ownEscapingTypeOffsets = fields.ownEscapingTypeOffsets
			frontierTypesBeneath = fields.frontierTypesBeneath
			rootLevelReceives = fields.rootLevelReceives
			casesBeneath = fields.casesBeneath
			parentOffsets = fields.parentOffsets
			parents = fields.parents
			fills = fields.fills
			drawnFills = fields.drawnFills
			fillPathEntries = fields.fillPathEntries
			fillFields = fields.fillFields
			refusedFillDeclarations = fields.refusedFillDeclarations
			fillSitePathLabels = fields.fillSitePathLabels
			passUpOffsets = fields.passUpOffsets
			passUps = fields.passUps
			fillHandedMemos = fields.fillHandedMemos
			propertyFacts = fields.propertyFacts
			readTable = fields.readTable
			labelTexts = fields.labelTexts
			labelIDsByText = fields.labelIDsByText
			fillKeyTexts = fields.fillKeyTexts
			propertyTable = fields.propertyTable
			typeTable = fields.typeTable
			moduleNames = fields.moduleNames
			declarationLocations = fields.declarationLocations
			owedFactsByNode = fields.owedFactsByNode
			valueGlobalIDs = fields.valueGlobalIDs
			isCleanNode = fields.isCleanNode
		}
	}

	private var storage: Storage

	private mutating func changeFields(_ change: (inout Fields) -> Void) {
		var fields = Fields(copying: storage)
		change(&fields)
		storage = Storage(fields, moduleColumns: storage.moduleColumns)
	}

	init(walk: TypeFactsWalk, forMockGeneration: Bool, mockRootNames: MockRootNames, seeds: [Seed]?, rootDeclarations: [Property], recordFacts recordFactsByRecord: inout TypeFactsRecordFacts.ByRecord, seedInputs: inout SeedInputs) {
		storage = Storage(Fields(walk: walk, forMockGeneration: forMockGeneration, mockRootNames: mockRootNames, seeds: seeds, rootDeclarations: rootDeclarations, recordFacts: &recordFactsByRecord, seedInputs: &seedInputs), moduleColumns: nil)
		GenerationWork.record(columnElementCount, by: .holdingWorldFacts)
		GenerationWork.record(readColumnsElementCount, by: .holdingReadColumns)
	}

	/// The module's columns of the world's mode, where the world is one of a module's set that has frozen
	/// (`TypeFactsModuleSet.Builder.frozen()`); `nil` for a world built alone, and while the set is still being built.
	/// A node's rows are read through `readRow(ofNode:)` and `labelRow(ofNode:)`, which take a clean declaration's rows
	/// from here once worlds stop holding them.
	/// Held in the storage box, so that a copy of the graph stays one word.
	var moduleColumns: TypeFactsFrozenModuleColumns? {
		storage.moduleColumns
	}

	/// The world, reading `columns` as the module's columns of its mode: a new box over the same columns, made once per
	/// world when its set freezes.
	func attaching(_ columns: TypeFactsFrozenModuleColumns) -> TypeFactsGraph {
		var world = self
		world.storage = Storage(Fields(copying: storage), moduleColumns: columns)
		return world
	}

	/// Whether each node is a clean declaration, whose reads the module folds once for every world
	/// (`TypeFactsCleanDeclarations`): never in a graph without a root.
	var isCleanNode: [Bool] {
		storage.isCleanNode
	}

	/// Each node's cycle identity, dense in first-reach order: the property as cycle validation sees it and the
	/// concrete type built, by the run's IDs, so two nodes of one identity close cycles on each other. A leaf's is its own.
	var cycleIDs: [CycleID] {
		storage.cycleIDs
	}

	/// How many columns the declarations hide from the rows of what is required through an alias, over every node: a
	/// declaration hides the aliases of its label, so this grows with declarations and aliases, never with the properties
	/// that share a label. Only tests read it, to count how the rows' cost grows: the rows are built and dropped inside
	/// `init`, so the count a test needs exists only there, and a stored `Int` on the graph a generation already hands
	/// tests costs less than a hook threaded through `GenerationWork` for one number.
	var aliasHiddenColumnCount: Int {
		storage.aliasHiddenColumnCount
	}

	/// Each node's reads from above, in increasing read ID, one run per node at `readOffsets`: what `reads(of:)` slices.
	var readColumn: [Int32] {
		storage.readColumn
	}

	var readOffsets: [Int32] {
		storage.readOffsets
	}

	/// What `node`'s subtree reads from above, in increasing read ID: every reader of a node's reads takes them here.
	func readRow(ofNode node: Int) -> ArraySlice<Int32> {
		readColumn[Int(readOffsets[node])..<Int(readOffsets[node + 1])]
	}

	/// The labels `node`'s subtree reads from above, each once, in read order.
	func labelRow(ofNode node: Int) -> ArraySlice<Int32> {
		labelColumn[Int(labelOffsets[node])..<Int(labelOffsets[node + 1])]
	}

	/// Each node's labels read from above, each once, in read order, one run per node at `labelOffsets`.
	var labelColumn: [Int32] {
		storage.labelColumn
	}

	var labelOffsets: [Int32] {
		storage.labelOffsets
	}

	/// Each answer ID's key: the answer without what a parameter carries.
	private(set) var answerKeys: [Int32] {
		get { storage.answerKeys }
		set { changeFields { $0.answerKeys = newValue } }
	}

	/// Each answer ID's declaration, by the world's property ID: what `providesFormRead(by:_:beneath:)` compares. -1 for
	/// the key of a twin being built, which stands for every twin of its cycle identity.
	private(set) var answerProperties: [Int32] {
		get { storage.answerProperties }
		set { changeFields { $0.answerProperties = newValue } }
	}

	/// Each answer ID's declared kind, by its position among `Property.PropertyType.allCases`, which is not `Sendable`,
	/// and whether a wrapper answering a read only if available is in the form the callee's subtree reads: what a seed of
	/// the shared graph carries of a key by value (`MockWorldsSharedGraph`).
	private(set) var answerKindPositions: [Int] {
		get { storage.answerKindPositions }
		set { changeFields { $0.answerKindPositions = newValue } }
	}

	private(set) var answerIsInReadForm: [Bool] {
		get { storage.answerIsInReadForm }
		set { changeFields { $0.answerIsInReadForm = newValue } }
	}

	/// Whether each frontier of a mock world's top graph builds a child with an override of its own, as the shared graph's
	/// rows say (`FrontierRows.buildsMockChildWithOverride`), `nil` for a node of the world's own; empty for a graph with no
	/// frontier.
	var frontierBuildsMockChildWithOverride: [Bool?] {
		storage.frontierBuildsMockChildWithOverride
	}

	/// What a mock root's tree names read beneath each frontier of a mock world's top graph, as the shared graph computed it
	/// (`FrontierRows.treeNames`), `nil` for a node of the world's own; empty for a graph with no frontier.
	var frontierTreeNames: [FrontierRows.TreeNames?] {
		storage.frontierTreeNames
	}

	/// What a mock root's tree names read beneath `declaration` where it is a frontier of a mock world's top graph, a leaf
	/// there (`FrontierRows.TreeNames`); `nil` for a declaration of the world's own and in every other graph.
	func frontierTreeNames(of declaration: DeclarationID) -> FrontierRows.TreeNames? {
		frontierTreeNames.isEmpty ? nil : frontierTreeNames[Int(declaration)]
	}

	/// The required receives' sets beneath each frontier of a mock world's top graph, as the mock worlds' pin columns fold
	/// them (`FrontierRows.requiredSetsBeneath`), empty for a node of the world's own; empty for a graph with no frontier.
	private var frontierRequiredSetsBeneath: [[MockWorldsPinColumns.RequiredSet]] {
		storage.frontierRequiredSetsBeneath
	}

	/// The required receives' sets beneath the node at `node` where it is a frontier of a mock world's top graph, which a
	/// world's pins read in place of the shared subtree the frontier stands for (`TypeFactsMockRootPins`); else none.
	func frontierRequiredSetsBeneath(of node: Int) -> [MockWorldsPinColumns.RequiredSet] {
		frontierRequiredSetsBeneath.isEmpty ? [] : frontierRequiredSetsBeneath[node]
	}

	/// What a mock world's top graph answers of the parents of each of its declarations the world also reaches through a
	/// parent of the mock worlds' shared graph (`MockWorldsSharedGraph.ParentsAcrossSharedGraph`), which its own
	/// `parents(of:)` lacks: a frontier a shared declaration builds too, or a declaration the world keeps top that a shared
	/// one builds. `nil` for every other declaration; empty for any other graph. Set once, when the shared graph makes the
	/// world, from the parents it found the world reaches each shared declaration through.
	var parentsAcrossSharedGraph: [MockWorldsSharedGraph.ParentsAcrossSharedGraph?] {
		get { storage.parentsAcrossSharedGraph }
		set { changeFields { $0.parentsAcrossSharedGraph = newValue } }
	}

	/// The variants of the world's bodies, answered by what each node binds at its edges (`answers(of:reads:…)`).
	private(set) var variants: TypeFactsVariants {
		get { storage.variants }
		set { changeFields { $0.variants = newValue } }
	}

	/// The variants one function serves, twins' bodies of one key (`twinGroups(of:cycleIDs:twins:isOnCycle:readRow:)`).
	private(set) var oneFunctionGroups: [[Int]] {
		get { storage.oneFunctionGroups }
		set { changeFields { $0.oneFunctionGroups = newValue } }
	}

	/// Per variant, whether a call builds its body inside a `@Sendable` function (`sendableMarks(of:graph:edgeOpens:oneFunctionGroups:)`).
	private(set) var variantBuildsInSendableFunction: [Bool] {
		get { storage.variantBuildsInSendableFunction }
		set { changeFields { $0.variantBuildsInSendableFunction = newValue } }
	}

	/// Per variant, whether a call that closes a cycle on it makes its function `@Sendable`
	/// (`closingCallSendableMarks(of:graph:edgeOpens:cycleIDs:oneFunctionGroups:)`).
	private(set) var variantIsMadeSendableByClosingCall: [Bool] {
		get { storage.variantIsMadeSendableByClosingCall }
		set { changeFields { $0.variantIsMadeSendableByClosingCall = newValue } }
	}

	/// Whether the fold of closing calls dropped a closing of a variant met again
	/// (`closingCallSendableMarks(of:graph:edgeOpens:cycleIDs:oneFunctionGroups:)`): a path on which the variant's subtree
	/// builds again a node it closed on where first walked, whose own closings no shared variant can say. The records
	/// refuse such a world (`NodeRecordRefusal.closingOfVariantMetAgainDropped`), so no mark of it is read.
	private(set) var dropsClosingOfVariantMetAgain: Bool {
		get { storage.dropsClosingOfVariantMetAgain }
		set { changeFields { $0.dropsClosingOfVariantMetAgain = newValue } }
	}

	/// What each read of each variant comes to in its body.
	private(set) var outcomes: TypeFactsOutcomes {
		get { storage.outcomes }
		set { changeFields { $0.outcomes = newValue } }
	}

	/// Whether each answer ID's declaration is still being built where it answers.
	private(set) var answerIsBeingBuilt: [Bool] {
		get { storage.answerIsBeingBuilt }
		set { changeFields { $0.answerIsBeingBuilt = newValue } }
	}

	/// Whether each answer ID is a member of a loop of builders that the node answering makes again at its top.
	private(set) var answerIsMadeAgain: [Bool] {
		get { storage.answerIsMadeAgain }
		set { changeFields { $0.answerIsMadeAgain = newValue } }
	}

	/// The world's made-again calls, `nil` where it has no loop of builders.
	var madeAgain: MadeAgainEdges? {
		storage.madeAgain
	}

	/// The members of loops of builders whose variants make different sets again, in node order: by node they make
	/// nothing again (`madeAgain(from:)`), and a stage that writes from nodes refuses the world.
	private(set) var loopMembersSharedApart: [Int32] {
		get { storage.loopMembersSharedApart }
		set { changeFields { $0.loopMembersSharedApart = newValue } }
	}

	/// Per node, the set every variant of it makes again, 0 for none or for a member shared apart, -1 for a node with no
	/// variant; empty in a world with no loop of builders.
	private(set) var madeAgainSetByNode: [Int32] {
		get { storage.madeAgainSetByNode }
		set { changeFields { $0.madeAgainSetByNode = newValue } }
	}

	/// The root's children on a loop of builders that a sibling outside their loop, or a rename, reads
	/// (`SiblingOrder.Result.readOutsideTheirLoop`): a mock root binds a wrapper of each, and of no other member its
	/// construction does not read. Sorted.
	var rootLoopMembersReadOutsideTheirLoop: [DeclarationID] {
		storage.rootLoopMembersReadOutsideTheirLoop
	}

	/// The position at which the body of `member`'s builder function first receives each of `labels`: its own type's
	/// receives, then its tree's, depth first in edge order, each node once, as `ScopeGenerator.reboundProperties` walks
	/// the scope's generators. A rename or a hole is met among the receives of the type that declares it.
	private static func firstReceivePositions(of labels: Set<String>, beneath member: Int, in graph: OrderedGraph<TypeFactsDeclaration>) -> [String: Int] {
		var positions = [String: Int]()
		var visited = Set<Int>()
		var stack = [member]
		while positions.count < labels.count, let node = stack.popLast() {
			guard visited.insert(node).inserted else { continue }
			if graph.nodes[node].key.leaf == .none {
				for (property, _) in ScopeGenerator.receivesFromAbove(ofOwnDependencies: graph.nodes[node].scope.instantiable.dependencies)
					where labels.contains(property.label) && positions[property.label] == nil
				{
					positions[property.label] = positions.count
				}
			}
			stack.append(contentsOf: graph.edges(from: node).reversed().map(Int.init))
		}
		return positions
	}

	/// A member of a loop of builders a node makes again: its node, the label it is rebound as, the member's own label,
	/// the parent's edge that builds it, and the declaration whose property it is rebound as: the member's own node, or the
	/// rename's leaf of it, whose label and property it is rebound under, a call of the member's node.
	private struct LoopTarget {
		let node: Int32
		let label: Int32
		let memberLabel: Int32
		let parentEdge: Int32
		let reboundDeclaration: Int32
	}

	/// Each answer ID's text, which only a report reads.
	private(set) var answerTexts: [String] {
		get { storage.answerTexts }
		set { changeFields { $0.answerTexts = newValue } }
	}

	/// The key that keeps a parameter's difference out of the variant: rule 1, a read only if available, whose `nil` or
	/// value is an optional parameter, keys alike whatever it is answered; rule 2, whether a wrapper is still being built,
	/// which is passed and made again at the call, keys as the wrapper alone.
	static let optionalParameterKey: Int32 = -2

	/// Rule 1's keys where the answer is a lazy wrapper, one per kind: a receive of the value only if available that a
	/// wrapper answers reads its instance where the value is read, so the parameter is the wrapper, never the value
	/// (which, made at the call, would move when the value is built). A declaration and one being built key alike within
	/// each; `nil` keys as `optionalParameterKey`, apart from both lazy keys, until rule 3 says whether a `nil` wrapper
	/// parameter may stand for it.
	static let optionalLazilyInstantiatedParameterKey: Int32 = -3
	static let optionalSendableLazilyInstantiatedParameterKey: Int32 = -4

	/// The key rule 1 gives an answer declared with `kind`.
	/// The fills and dispatchers of a call that decide which of its fills are `@Sendable` (`TypeFactsFillSendability.Call`):
	/// each fill edge's place, and the dispatchers its record declares (`TypeFactsFillSendability.recordDispatchers(of:)`),
	/// their keys interned into the world's.
	fileprivate static func sendabilityCall(at node: Int32, fillEdges: [(edge: Int32, hole: SeamSignature.Hole)], dispatchers: [TypeFactsFillSendability.RecordDispatcher], keys: inout TypeFactsInterner<String>) -> TypeFactsFillSendability.Call {
		let fills = fillEdges.map { edge, hole in
			TypeFactsFillSendability.Fill(edge: edge, key: keys.id(of: ScopeGenerator.fillKey(of: hole)), holeIsSendable: hole.isSendable)
		}
		let interned = dispatchers.map { dispatcher in
			TypeFactsFillSendability.Dispatcher(
				key: keys.id(of: dispatcher.key),
				isSendableFamily: dispatcher.isSendableFamily,
				targets: dispatcher.targets.map { keys.id(of: $0) },
			)
		}
		return TypeFactsFillSendability.Call(node: node, fills: fills, dispatchers: interned)
	}

	static func optionalParameterKey(of kind: Property.PropertyType?) -> Int32 {
		switch kind {
		case .lazilyInstantiated:
			optionalLazilyInstantiatedParameterKey
		case .sendableLazilyInstantiated:
			optionalSendableLazilyInstantiatedParameterKey
		case nil, .constant, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator:
			optionalParameterKey
		}
	}

	/// A form a receive only if available reads its label in: the label, and the kind of the receive's unwrapped type.
	struct OnlyIfAvailableForm: Hashable, Sendable {
		init(label: Int32, kind: Property.PropertyType) {
			self.label = label
			self.kind = Self.position(of: kind)
		}

		/// A form by the kind's position, as a frontier's rows carry it (`FrontierRows.FormRead`).
		init(label: Int32, kindPosition: Int) {
			self.label = label
			kind = kindPosition
		}

		let label: Int32
		/// The kind's position among `Property.PropertyType.allCases`, which is not `Sendable`.
		let kind: Int

		static func position(of kind: Property.PropertyType) -> Int {
			Property.PropertyType.allCases.firstIndex(of: kind) ?? -1
		}
	}

	/// Whether a declaration of this kind is a twin of a cycle identity: a value or a lazy wrapper of its label.
	private static func isTwin(_ kind: Property.PropertyType) -> Bool {
		switch kind {
		case .constant, .lazilyInstantiated, .sendableLazilyInstantiated:
			true
		case .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator:
			false
		}
	}

	/// What answers each read at each edge, by value: a node answers a read of a label with the forms of the last of its
	/// bindings of that label bound before the edge (`bindingsBefore`), and the edge's child answers its own label as
	/// the property it is built as, being built. Interned at the edge, where the graph is built from the table; the
	/// worklist sees IDs only.
	///
	/// A member of a loop of builders binds each member it makes again at the top of its body, before every edge and at
	/// each made-again call, with the forms its parent declares that member with, made again: an answer that keys as the
	/// wrapper alone, as one being built does (rule 2), so a member made again keys as its parent's call of it does. A call's
	/// edge to a fill answers a read of a field the fill binds with that field, and a fill's edges answer a read of its place's
	/// label, which the fill does not declare, as that property still being built.
	/// The mock worlds' shared graph seeded over rounds: a copy of the graph built with no seed (`MockWorldsSharedGraph`),
	/// to which each round adds the calls some worlds' top graphs make into it. The columns no seed changes are built once,
	/// with no seed; a round's seeds intern the properties they name onto the copy's own IDs, after the graph's, so every
	/// ID the graph gives is the copy's too, and its answers and variants after every round's before (`AnswerTable`,
	/// `TypeFactsVariants.Worklist`), so nothing found in a round changes in a later one. A round then finds the outcomes
	/// of every variant again, which the calls of every seed so far decide (`TypeFactsOutcomes`), counted per round
	/// (`GenerationWork.Step.findingSharedGraphOutcomes`). The facts joined over the final set of seeds – which variants are
	/// called once, the twin groups, the `@Sendable` marks and the sets each node makes again – are made once, after the
	/// last round (`finishingJoinedFacts()`), and a graph a round hands out holds none of them.
	///
	/// It holds the copy, the inputs of the build with no seed, the answers, the worklist and every seed so far, for as long
	/// as its owner keeps adding rounds: the mock worlds' shared graph's build.
	struct SeededRounds: Sendable {
		init(graph: TypeFactsGraph, inputs: SeedInputs) {
			copy = graph
			self.inputs = inputs
			answers = AnswerTable(
				of: graph.graph,
				reads: graph.reads,
				readTable: graph.readTable,
				inputs: inputs,
				nodeProperties: graph.nodeProperties,
				bindings: graph.bindings,
				bindingOffsets: graph.bindingOffsets,
				propertyFacts: graph.propertyFacts,
				madeAgain: graph.madeAgain,
				fills: graph.fills,
				fillFields: graph.fillFields,
				rootDeclarations: [],
				hasRoot: false,
			)
			worklist = TypeFactsVariants.Worklist(tracksOffered: true, rootSources: [])
			edgeOpens = graph.edgeFacts.map(\.opens)
		}

		/// Adds `seeds` as a round: interns their properties and answers, walks the variants they reach that no round before
		/// reached, and folds their outcomes into the outcomes of the rounds before (`TypeFactsOutcomes.Rounds`): counted
		/// by the variants it folds, so the rounds together count what one round of every seed counts.
		mutating func add(_ seeds: [Seed]) {
			rounds += 1
			GenerationWork.record(seeds.count, by: .addingRoundToSharedGraph)
			var ids = inputs.ids
			for seed in seeds {
				for entry in seed.keys {
					if case let .answer(answer) = entry.key, let property = answer.property {
						_ = ids.id(of: property)
					}
				}
			}
			// Extends the facts by the properties the seeds added, and by any label those name; with none, it leaves them as
			// they are.
			if ids.properties.values.count > copy.propertyFacts.labels.count {
				copy.propertyFacts = TypeFactsGraph.propertyFacts(of: &ids, extending: copy.propertyFacts, comparesForms: inputs.comparesForms)
				copy.propertyTable = ids.properties.values
				copy.labelTexts = ids.labels.values
				var labelIDsByText = TypeFactsInterner<String>()
				for label in ids.labels.values {
					_ = labelIDsByText.id(of: label)
				}
				copy.labelIDsByText = GenerationWork.Shared(labelIDsByText)
			}
			inputs.ids = ids
			self.seeds += seeds
			// The copy's answer columns and variants are set again below; dropped here, the columns the round appends to are
			// held once.
			copy.variants = TypeFactsVariants(roundOf: TypeFactsVariants.Worklist(tracksOffered: true, rootSources: []))
			let family = TypeFactsGraph.familyOfCall(forMockGeneration: copy.forMockGeneration, holesArePlaces: copy.holesArePlaces, casesBeneath: copy.casesBeneath, edgeTargets: copy.graph.edgeTargets, edgeOpens: edgeOpens)
			answers.run(seeds, on: &worklist, ids: ids, family: family)
			copy.answerIsBeingBuilt = answers.isBeingBuilt
			copy.answerIsMadeAgain = answers.isMadeAgain
			copy.answerTexts = answers.texts
			copy.answerKeys = answers.keys
			copy.answerProperties = answers.answerProperties
			copy.answerKindPositions = answers.kinds.map(OnlyIfAvailableForm.position(of:))
			copy.answerIsInReadForm = answers.isInReadForm
			copy.variants = TypeFactsVariants(roundOf: worklist)
			copy.oneFunctionGroups = []
			copy.variantBuildsInSendableFunction = []
			copy.variantIsMadeSendableByClosingCall = []
			copy.dropsClosingOfVariantMetAgain = false
			// Dropped first, so the columns the fold appends to are held once.
			copy.outcomes = TypeFactsOutcomes.Rounds().outcomes
			let variants = copy.variants
			let world = copy
			let seedOutcomes = TypeFactsGraph.seedOutcomes(
				of: seeds,
				seedVariants: worklist.seedVariants.suffix(seeds.count),
				statements: &statements,
				variants: variants,
				readTable: copy.readTable,
				labels: ids.labels.values,
				readRow: { world.readRow(ofNode: $0) },
			)
			let readTable = copy.readTable
			let readColumn = copy.readColumn
			let readOffsets = copy.readOffsets
			let graph = copy.graph
			let variantsFolded = outcomeRounds.add(
				variants,
				cellRule: { variant, position in
					let node = Int(variants.node(of: variant))
					let reads = readColumn[Int(readOffsets[node])..<Int(readOffsets[node + 1])]
					return .init(channel: readTable[Int(reads[reads.startIndex + position])].channel)
				},
				edgeOffset: { graph.edgeOffset(of: $0) },
				seedOutcomes: seedOutcomes,
			)
			GenerationWork.record(variantsFolded, by: .findingSharedGraphOutcomes)
			copy.outcomes = outcomeRounds.outcomes
		}

		/// The graph after every round so far, without the facts joined over the final set of seeds: what a round's caller
		/// reads to decide the next round.
		var graph: TypeFactsGraph {
			copy
		}

		/// How many rounds were added.
		private(set) var rounds = 0

		/// The graph after the last round, with the facts joined over every round's seeds: which variants are called once,
		/// the twin groups, the `@Sendable` marks and the sets each node makes again.
		func finishingJoinedFacts() -> TypeFactsGraph {
			var finished = copy
			finished.variants = TypeFactsVariants(finishing: worklist, graph: copy.graph)
			let joined = TypeFactsGraph.joinedFacts(of: finished.variants, seeds: seeds, graph: copy.graph, edgeFacts: copy.edgeFacts, madeAgain: copy.madeAgain, cycleIDs: copy.cycleIDs, twins: copy.twins, readColumn: copy.readColumn, readOffsets: copy.readOffsets)
			finished.oneFunctionGroups = joined.oneFunctionGroups
			finished.variantBuildsInSendableFunction = joined.variantBuildsInSendableFunction
			finished.variantIsMadeSendableByClosingCall = joined.variantIsMadeSendableByClosingCall
			finished.dropsClosingOfVariantMetAgain = joined.dropsClosingOfVariantMetAgain
			finished.madeAgainSetByNode = joined.madeAgainSetByNode
			finished.loopMembersSharedApart = joined.loopMembersSharedApart
			return finished
		}

		private var copy: TypeFactsGraph
		private var inputs: SeedInputs
		private var answers: AnswerTable
		private var worklist: TypeFactsVariants.Worklist
		/// Every round's seeds, in the order of the rounds, as the worklist's seed variants are.
		private var seeds = [Seed]()
		/// The outcomes of every variant the rounds reached, folded a round at a time.
		private var outcomeRounds = TypeFactsOutcomes.Rounds()
		/// The statements the seeds so far offered, by entry, so a later round names one by the ID an earlier one gave it.
		private var statements = TypeFactsInterner<Seed.Entry>()
		/// What each edge's call opens, which the family of its callee follows.
		private let edgeOpens: [TypeFactsFunctionOpened]
	}

	/// What the seeds' answers and a frontier's rows read beside the graph's stored columns, which a build hands out and
	/// never stores: the mock worlds' shared graph keeps it from its build with no seed, for its frontiers' rows
	/// (`frontierRows(ofNode:inputs:unionFacts:)`) and its rounds of seeds (`SeededRounds`), and drops it once the rounds
	/// end; every other caller drops it at once.
	struct SeedInputs: Sendable {
		/// The world's IDs, every property a round's seeds name interned after the graph's own.
		var ids = TypeFactsWorldIDs(interner: ConstructionInternerSpace(declarationsOf: [Instantiable]()).snapshot())
		/// Each node property's label, by the world's property ID.
		var propertyLabels = [Int32]()
		var bindingsBefore = [Int32]()
		var forms: (table: [OnlyIfAvailableForm], rows: BitRows) = ([], BitRows(rowCount: 0, columnCount: 0) { _, _ in })
		var onlyIfAvailableReceivesByLabel = [[Int32: [Int32]]]()
		/// Whether the build compares the forms of its properties, which the facts a round extends follow.
		var comparesForms = false
		var onlyIfAvailable = BitRows(rowCount: 0, columnCount: 0) { _, _ in }
		var onlyIfAvailableUnwrappedIncludingRequired = BitRows(rowCount: 0, columnCount: 0) { _, _ in }
	}

	/// The facts joined over every call into a variant, which only the final set of seeds decides.
	struct JoinedFacts {
		let oneFunctionGroups: [[Int]]
		let variantBuildsInSendableFunction: [Bool]
		let variantIsMadeSendableByClosingCall: [Bool]
		let dropsClosingOfVariantMetAgain: Bool
		let madeAgainSetByNode: [Int32]
		let loopMembersSharedApart: [Int32]
	}

	/// The answers, variants and outcomes a graph's seeds, or its root where `seeds` is `nil`, start from.
	private struct SeedAnswers {
		let inputs: SeedInputs
		let variants: TypeFactsVariants
		let isBeingBuilt: [Bool]
		let isMadeAgain: [Bool]
		let texts: [String]
		let keys: [Int32]
		let properties: [Int32]
		let kindPositions: [Int]
		let isInReadForm: [Bool]
		let joined: JoinedFacts
		let outcomes: TypeFactsOutcomes
	}

	private static func seedAnswers(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		seeds: [Seed]?,
		inputs: SeedInputs,
		reads: ReadsFromAbove,
		readTable: [Read],
		nodeProperties: [Int32],
		bindings: [TypeFactsWorldBinding],
		bindingOffsets: [Int32],
		propertyFacts: TypeFactsPropertyFacts,
		forMockGeneration: Bool,
		holesArePlaces: Bool,
		casesBeneath: BitRows,
		edgeFacts: [TypeFactsEdge],
		madeAgain: MadeAgainEdges?,
		fills: [TypeFactsFill],
		fillFields: [TypeFactsFillField],
		rootDeclarations: [(property: Property, id: Int32)],
		twins: [Int32],
		cycleIDs: [CycleID],
		readColumn: [Int32],
		readOffsets: [Int32],
	) -> SeedAnswers {
		let edgeOpens = edgeFacts.map(\.opens)
		let (variants, answers) = Self.answers(
			of: graph,
			reads: reads,
			readTable: readTable,
			inputs: inputs,
			nodeProperties: nodeProperties,
			bindings: bindings,
			bindingOffsets: bindingOffsets,
			propertyFacts: propertyFacts,
			// Production bodies have one variant, `@Sendable` a mark folded over call edges (`TypeFactsOutcomes`), so the
			// root's `.plain` reaches every node. A mock's body reads its overrides from a local bound before the `@Sendable`
			// function that encloses it, and its parent's configuration where none does, so a mock keys by its family. In a
			// seam's own tree, a body holding a hole reads its cases from the `@Sendable` carrier inside a `@Sendable`
			// function and from the plain one outside, so it keys by its family too, as does a body that hands such a body to a
			// seam it calls as a fill; a body holding none stays one variant.
			family: Self.familyOfCall(
				forMockGeneration: forMockGeneration,
				holesArePlaces: holesArePlaces,
				casesBeneath: casesBeneath,
				edgeTargets: graph.edgeTargets,
				edgeOpens: edgeOpens,
			),
			madeAgain: madeAgain,
			fills: fills,
			fillFields: fillFields,
			rootDeclarations: rootDeclarations,
			seeds: seeds,
		)
		let joined = Self.joinedFacts(of: variants, seeds: seeds ?? [], graph: graph, edgeFacts: edgeFacts, madeAgain: madeAgain, cycleIDs: cycleIDs, twins: twins, readColumn: readColumn, readOffsets: readOffsets)
		let outcomes = Self.outcomes(of: variants, seeds: seeds, isBeingBuilt: answers.isBeingBuilt, graph: graph, readTable: readTable, labels: inputs.ids.labels.values, readColumn: readColumn, readOffsets: readOffsets)
		return SeedAnswers(
			inputs: inputs,
			variants: variants,
			isBeingBuilt: answers.isBeingBuilt,
			isMadeAgain: answers.isMadeAgain,
			texts: answers.texts,
			keys: answers.keys,
			properties: answers.answerProperties,
			kindPositions: answers.kinds.map(OnlyIfAvailableForm.position(of:)),
			isInReadForm: answers.isInReadForm,
			joined: joined,
			outcomes: outcomes,
		)
	}

	/// The facts joined over every call into a variant, which only the final set of seeds decides: the twin groups and,
	/// over them, the `@Sendable` marks, each seed's variant marked where its caller builds it in a `@Sendable` function,
	/// the marks of the closing calls, and the set each node makes again.
	private static func joinedFacts(of variants: TypeFactsVariants, seeds: [Seed], graph: OrderedGraph<TypeFactsDeclaration>, edgeFacts: [TypeFactsEdge], madeAgain: MadeAgainEdges?, cycleIDs: [CycleID], twins: [Int32], readColumn: [Int32], readOffsets: [Int32]) -> JoinedFacts {
		let edgeOpens = edgeFacts.map(\.opens)
		let oneFunctionGroups = twinGroups(of: variants, cycleIDs: cycleIDs, twins: twins, isOnCycle: graph.isOnCycle, readRow: { readColumn[Int(readOffsets[$0])..<Int(readOffsets[$0 + 1])] })
		var initiallyMarked = [Int]()
		for (seed, variant) in zip(seeds, variants.seedVariants) where seed.buildsInSendableFunction {
			initiallyMarked.append(Int(variant))
		}
		let variantBuildsInSendableFunction = sendableMarks(of: variants, graph: graph, edgeOpens: edgeOpens, oneFunctionGroups: oneFunctionGroups, initiallyMarked: initiallyMarked)
		let (variantIsMadeSendableByClosingCall, dropsClosingOfVariantMetAgain) = closingCallSendableMarks(of: variants, graph: graph, edgeOpens: edgeOpens, cycleIDs: cycleIDs, oneFunctionGroups: oneFunctionGroups)
		// Until node records write per variant: the one set every variant of a node makes again, and the nodes whose variants
		// make different sets again, which make nothing again by node and which a stage that writes from nodes refuses.
		var madeAgainSetByNode = [Int32](repeating: -1, count: madeAgain == nil ? 0 : graph.nodes.count)
		var membersSharedApart = [Int32]()
		for variant in 0..<variants.count where madeAgain != nil {
			let node = Int(variants.node(of: variant))
			let set = variants.madeAgainSet(of: variant)
			if madeAgainSetByNode[node] < 0 {
				madeAgainSetByNode[node] = set
			} else if madeAgainSetByNode[node] != set, !membersSharedApart.contains(Int32(node)) {
				membersSharedApart.append(Int32(node))
			}
		}
		for node in membersSharedApart {
			madeAgainSetByNode[Int(node)] = 0
		}
		return JoinedFacts(
			oneFunctionGroups: oneFunctionGroups,
			variantBuildsInSendableFunction: variantBuildsInSendableFunction,
			variantIsMadeSendableByClosingCall: variantIsMadeSendableByClosingCall,
			dropsClosingOfVariantMetAgain: dropsClosingOfVariantMetAgain,
			madeAgainSetByNode: madeAgainSetByNode,
			loopMembersSharedApart: membersSharedApart.sorted(),
		)
	}

	/// Every variant's outcomes, from the root where `seeds` is `nil`, else from what the seeds offer.
	private static func outcomes(of variants: TypeFactsVariants, seeds: [Seed]?, isBeingBuilt: [Bool], graph: OrderedGraph<TypeFactsDeclaration>, readTable: [Read], labels: [String], readColumn: [Int32], readOffsets: [Int32]) -> TypeFactsOutcomes {
		var statements = TypeFactsInterner<Seed.Entry>()
		return TypeFactsOutcomes(.init(
			variants: variants,
			cellRule: { variant, position in
				let node = Int(variants.node(of: variant))
				return .init(channel: readTable[Int(readColumn[Int(readOffsets[node]) + position])].channel)
			},
			isBeingBuilt: { isBeingBuilt[Int($0)] },
			// No call builds its callee in its caller's body until the edge facts say which edges open no function and the
			// layout gives the callee none: false costs only a parameter, where true could capture a function's local.
			buildsInCallersBody: { _, _ in false },
			edgeOffset: { graph.edgeOffset(of: $0) },
			hasRoot: seeds == nil,
			seedOutcomes: seedOutcomes(of: seeds ?? [], seedVariants: variants.seedVariants, statements: &statements, variants: variants, readTable: readTable, labels: labels, readRow: { readColumn[Int(readOffsets[$0])..<Int(readOffsets[$0 + 1])] }),
		))
	}

	private static func answers(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		reads: ReadsFromAbove,
		readTable: [Read],
		inputs: SeedInputs,
		nodeProperties: [Int32],
		bindings: [TypeFactsWorldBinding],
		bindingOffsets: [Int32],
		propertyFacts: TypeFactsPropertyFacts,
		family: (_ edge: Int, _ callerFamily: VariantFamily) -> VariantFamily,
		madeAgain: MadeAgainEdges?,
		fills: [TypeFactsFill],
		fillFields: [TypeFactsFillField],
		rootDeclarations: [(property: Property, id: Int32)],
		seeds: [Seed]?,
	) -> (variants: TypeFactsVariants, table: AnswerTable) {
		var table = AnswerTable(
			of: graph,
			reads: reads,
			readTable: readTable,
			inputs: inputs,
			nodeProperties: nodeProperties,
			bindings: bindings,
			bindingOffsets: bindingOffsets,
			propertyFacts: propertyFacts,
			madeAgain: madeAgain,
			fills: fills,
			fillFields: fillFields,
			rootDeclarations: rootDeclarations,
			hasRoot: seeds == nil,
		)
		if let seeds {
			var worklist = TypeFactsVariants.Worklist(tracksOffered: true, rootSources: [])
			table.run(seeds, on: &worklist, ids: inputs.ids, family: family)
			return (TypeFactsVariants(finishing: worklist, graph: graph), table)
		}
		let variants = TypeFactsVariants(
			graph: graph,
			reads: reads,
			rootAnswer: { table.rootAnswer(of: $0) },
			binding: { edge, readID in table.binding(at: edge, of: readID) },
			family: family,
			key: { table.key($0, $1, $2) },
			madeAgain: madeAgain,
		)
		return (variants, table)
	}

	/// The answers a graph's variants are keyed by, interned as the worklist meets them, with what interning them reads:
	/// the graph's bindings and declarations by label, the fills' fields, each made-again set's rebound labels, what the
	/// root is handed, and rule A's classes of what reaches each optional read. A graph built from its root interns them in
	/// one walk; the mock worlds' shared graph keeps them between rounds of seeds (`SeededRounds`), so an answer interned
	/// before keeps its ID, and a later round's answers follow it.
	///
	/// It holds one entry per answer and the per-node and per-edge tables below for as long as its owner keeps it: one
	/// graph's build, or the shared graph's rounds.
	struct AnswerTable: Sendable {
		init(
			of graph: OrderedGraph<TypeFactsDeclaration>,
			reads: ReadsFromAbove,
			readTable: [Read],
			inputs: SeedInputs,
			nodeProperties: [Int32],
			bindings: [TypeFactsWorldBinding],
			bindingOffsets: [Int32],
			propertyFacts: TypeFactsPropertyFacts,
			madeAgain: MadeAgainEdges?,
			fills: [TypeFactsFill],
			fillFields: [TypeFactsFillField],
			rootDeclarations: [(property: Property, id: Int32)],
			hasRoot: Bool,
		) {
			self.graph = graph
			self.reads = reads
			self.readTable = readTable
			var ids = inputs.ids
			self.nodeProperties = nodeProperties
			propertyLabels = inputs.propertyLabels
			self.bindings = bindings
			self.bindingOffsets = bindingOffsets
			bindingsBefore = inputs.bindingsBefore
			forms = inputs.forms
			onlyIfAvailableReceivesByLabel = inputs.onlyIfAvailableReceivesByLabel
			self.propertyFacts = propertyFacts
			self.madeAgain = madeAgain
			var sourceByEdge = [Int32]()
			// Each node's declarations by label, as its scope spells them, with the forms each provides: the world's property
			// IDs compare two spellings of one type alike, and a body is typed as its parent spells it.
			// Each declaration keeps the world's ID of its property, or -1 where the world gave it none, which no binding names.
			// Each distinct scope record of the world's declarations, made once: a world holds a scope at every path that
			// builds it, and its declarations read the scope and the world's IDs alone, never the node that reached it, so
			// every node of the scope reads its record's entry. One entry per distinct scope record, held while this
			// initializer runs; each node's row below shares its record's storage.
			var distinctScopeByRecord = [ObjectIdentifier: Int]()
			var distinctScopes = [ConstructionScope]()
			let distinctScopeOfNode = graph.nodes.map { node -> Int in
				let record = ObjectIdentifier(node.scope.identity)
				if let distinctScope = distinctScopeByRecord[record] {
					return distinctScope
				} else {
					distinctScopeByRecord[record] = distinctScopes.count
					distinctScopes.append(node.scope)
					return distinctScopes.count - 1
				}
			}
			let declarationsByLabelByDistinctScope = distinctScopes.map { scope in
				var declarations = [Int32: [(property: Property, worldProperty: Int32, forms: String)]]()
				for (property, forms) in scope.sortedDeclaredPropertyForms {
					guard let label = ids.existingID(ofLabel: property.label) else { continue }
					declarations[label, default: []].append((property, ids.existingID(of: property) ?? -1, forms.spelledInOrder))
				}
				return declarations
			}
			var declarationsByLabelByNode = [[Int32: [(property: Property, worldProperty: Int32, forms: String)]]]()
			for index in graph.nodes.indices {
				for _ in graph.edges(from: index) {
					sourceByEdge.append(Int32(index))
				}
				declarationsByLabelByNode.append(declarationsByLabelByDistinctScope[distinctScopeOfNode[index]])
			}
			self.sourceByEdge = sourceByEdge
			self.declarationsByLabelByNode = declarationsByLabelByNode
			var edgeTargets = [Int32]()
			for index in graph.nodes.indices {
				edgeTargets.append(contentsOf: graph.edges(from: index))
			}
			self.edgeTargets = edgeTargets
			var fieldsByEdge = [Int: [Int32: (property: Property, id: Int32)]]()
			for fill in fills {
				var fields = [Int32: (property: Property, id: Int32)]()
				for field in fillFields[Int(fill.fieldStart)..<Int(fill.fieldStart + fill.fieldCount)] where fields[field.label] == nil {
					fields[field.label] = (ids.properties.values[Int(field.property)], field.property)
				}
				fieldsByEdge[Int(fill.edge)] = fields
			}
			self.fieldsByEdge = fieldsByEdge
			// Each set's rebound labels, with the member's node and the property and forms the loop's parent declares the
			// member's own property with: a mock's root can declare one label in two forms, and the member rebinds the one it
			// is built as. Every member of a set is a child of one parent.
			// A member's own label, which another member's rename of it answers, is answered so only where the edge is not the
			// member's own: a member's rename of itself calls its own function.
			var reboundByLabelBySet = [[Int32: Rebound]]()
			if let madeAgain {
				for set in Int32(1)..<Int32(madeAgain.setCount) {
					let parentEdge = madeAgain.parentEdges(ofSet: set)[madeAgain.parentEdges(ofSet: set).startIndex]
					let parentScope = graph.nodes[Int(sourceByEdge[Int(parentEdge)])].scope
					let parentForms = parentScope.sortedDeclaredPropertyForms
					var reboundByLabel = [Int32: Rebound]()
					for (((target, label), reboundDeclaration), memberLabel) in zip(zip(zip(madeAgain.targets(ofSet: set), madeAgain.labels(ofSet: set)), madeAgain.reboundDeclarations(ofSet: set)), madeAgain.memberLabels(ofSet: set)) {
						// The property the member is rebound as: its own, or a rename's, which the parent declares too.
						let property = nodeProperties[Int(reboundDeclaration)]
						guard property >= 0 else { continue }
						if let declared = parentForms.first(where: { ids.existingID(of: $0.property) == property }) {
							let forms = declared.forms.spelledInOrder
							reboundByLabel[label] = Rebound(node: target, property: property, forms: forms, kind: declared.property.propertyType, isMembersOwnLabel: false)
						}
						// Another member's rename calls that member's function, so the member's own label is answered as made
						// again, by the property the parent builds the member as, wherever the set's node is not the member.
						let memberProperty = nodeProperties[Int(target)]
						guard memberLabel != label, reboundByLabel[memberLabel] == nil, memberProperty >= 0 else { continue }
						if let declared = parentForms.first(where: { ids.existingID(of: $0.property) == memberProperty }) {
							let forms = declared.forms.spelledInOrder
							reboundByLabel[memberLabel] = Rebound(node: target, property: memberProperty, forms: forms, kind: declared.property.propertyType, isMembersOwnLabel: true)
						}
					}
					reboundByLabelBySet.append(reboundByLabel)
				}
			}
			self.reboundByLabelBySet = reboundByLabelBySet
			// What the root is handed answers its reads of each label it is handed, as a declaration bound above the root's
			// edges: keyed as a binding of the same property is (rules 1 and 2), and never being built.
			var rootDeclarationByLabel = [Int32: (property: Property, id: Int32)]()
			for declaration in rootDeclarations {
				if let label = ids.existingID(ofLabel: declaration.property.label), rootDeclarationByLabel[label] == nil {
					rootDeclarationByLabel[label] = (declaration.property, declaration.id)
				}
			}
			self.rootDeclarationByLabel = rootDeclarationByLabel
			// Rule A's second stage: `nil` passes through an optional wrapper parameter as well as through the declared form's,
			// so where no answer in the declared form reaches a read and a wrapper of its value does, `nil` keys with the
			// wrapper (the lazy one where both kinds reach), and its call shares that wrapper's function. What reaches a read is
			// folded over the reads it passes through to, beneath the call: down from every binding, then up the edges that
			// bind nothing for it, to a fixed point over cycles. Bits: 1 the declared form, 2 a lazy wrapper, 4 a Sendable lazy
			// wrapper, 8 `nil`.
			let isOptionalRead = readTable.map { $0.channel == .optional || $0.channel == .optionalValue }
			self.isOptionalRead = isOptionalRead
			// Each node's optional reads from above get a slot; `slotByRank` holds a node's slots by the rank of each of its
			// reads from above, -1 for a read of another channel.
			var rankOffsets = [Int32](repeating: 0, count: graph.nodes.count + 1)
			var slotByRank = [Int32]()
			var slotCount: Int32 = 0
			for node in graph.nodes.indices {
				reads.rows.forEachColumn(inRow: node) { read, _ in
					if isOptionalRead[Int(read)] {
						slotByRank.append(slotCount)
						slotCount += 1
					} else {
						slotByRank.append(-1)
					}
				}
				rankOffsets[node + 1] = Int32(slotByRank.count)
			}
			self.rankOffsets = rankOffsets
			self.slotByRank = slotByRank
			self.ids = ids
			var reaching = [UInt8](repeating: 0, count: Int(slotCount))
			// What each edge's optional reads are bound to, by slot of the target, and the caller's slot each passes through.
			var edgeClasses = [(target: Int, slot: Int, bound: UInt8, passedFrom: Int?)]()
			var edgeIndex = 0
			for node in graph.nodes.indices {
				for target in graph.edges(from: node) {
					let edge = edgeIndex
					edgeIndex += 1
					for read in reads.rows.columns(inRow: Int(target)) {
						guard isOptionalRead[Int(read)], let slot = optionalSlot(of: read, in: Int(target)) else { continue }
						if let bound = binding(at: edge, of: read) {
							// A binding answered none passes `nil`, as a read nothing answers does.
							edgeClasses.append((Int(target), slot, bound.answer < 0 ? 8 : bit(of: bound.answer), nil))
						} else if let callerSlot = optionalSlot(of: read, in: node) {
							edgeClasses.append((Int(target), slot, 0, callerSlot))
						} else {
							edgeClasses.append((Int(target), slot, 8, nil))
						}
					}
				}
			}
			// The root's slots come first: what the root is handed answers its own reads, and nothing answers the rest. The
			// shared graph has no root: its seeds' reads are answered by the calls into it, and the table shares nothing whose
			// `nil` keys apart (`MockWorldsTable`).
			if hasRoot {
				for read in reads.rows.columns(inRow: 0) {
					guard let slot = optionalSlot(of: read, in: 0) else { continue }
					reaching[slot] = if let bound = rootAnswer(of: read) {
						bit(of: bound.answer)
					} else {
						8
					}
				}
			}
			var changed = true
			while changed {
				changed = false
				for edge in edgeClasses {
					let joined = reaching[edge.slot] | edge.bound | (edge.passedFrom.map { reaching[$0] } ?? 0)
					if joined != reaching[edge.slot] {
						reaching[edge.slot] = joined
						changed = true
					}
				}
			}
			var beneath = reaching
			changed = true
			while changed {
				changed = false
				for edge in edgeClasses.reversed() {
					guard let callerSlot = edge.passedFrom else { continue }
					let joined = beneath[callerSlot] | beneath[edge.slot]
					if joined != beneath[callerSlot] {
						beneath[callerSlot] = joined
						changed = true
					}
				}
			}
			self.beneath = beneath
		}

		/// Interns `seeds` as variants of `worklist` and walks on from them, to the end: a seed's keys, by value, interned as
		/// the graph's own, each read of the seed's declaration from above taking the key its call hands it, a read it hands
		/// none taking none. `ids` holds every property the seeds name (`init(walk:…)` and `SeededRounds.add(_:)` intern each),
		/// after the graph's own, so the lookup by value finds it.
		mutating func run(_ seeds: [Seed], on worklist: inout TypeFactsVariants.Worklist, ids: TypeFactsWorldIDs, family: (_ edge: Int, _ callerFamily: VariantFamily) -> VariantFamily) {
			var seedIDs = ids
			let variantSeeds = seeds.compactMap { seed in
				variantSeed(of: seed, ids: &seedIDs)
			}
			let readTable = readTable
			worklist.run(
				seeds: variantSeeds,
				graph: graph,
				reads: reads,
				binding: { edge, readID in binding(at: edge, of: readID) },
				family: family,
				key: { key($0, $1, $2) },
				madeAgain: madeAgain,
				bucket: TypeFactsVariants.hash,
				offeredClass: { readID, isBound in
					readTable[Int(readID)].channel.carriesValue ? (isBound ? .parameter : .nothing) : .unclassed
				},
			)
		}

		private mutating func variantSeed(of seed: Seed, ids seedIDs: inout TypeFactsWorldIDs) -> TypeFactsVariants.Seed? {
			guard let node = graph.index(of: seed.declaration) else { return nil }
			var offeredByRead = [Seed.Read: (key: Seed.Key, outcome: Seed.Outcome)]()
			for (entry, outcome) in zip(seed.keys, seed.outcomes) {
				offeredByRead[entry.read] = (entry.key, outcome)
			}
			var keys = [Int32]()
			var offered = [UInt8]()
			for readID in reads.rows.columns(inRow: node) {
				let read = readTable[Int(readID)]
				// A seed carries a key and an outcome for every read of its declaration from above, since its frontier's reads
				// are this graph's; a read it carried none for would take none, and no class.
				let seedRead = Seed.Read(channel: read.channel, label: read.label >= 0 ? ids.labels.values[Int(read.label)] : nil)
				offered.append((offeredByRead[seedRead]?.outcome.offeredClass ?? .unclassed).rawValue)
				switch offeredByRead[seedRead]?.key ?? .parameter(-1) {
				case let .parameter(key):
					keys.append(key)
				case let .answer(seedAnswer):
					keys.append(answer(text: seedAnswer.text, beingBuilt: seedAnswer.isBeingBuilt, madeAgain: seedAnswer.isMadeAgain, keyText: seedAnswer.text, kind: seedAnswer.kind, property: seedAnswer.property.flatMap { seedIDs.existingID(of: $0) } ?? -1, inReadForm: seedAnswer.isInReadForm))
				}
			}
			return TypeFactsVariants.Seed(node: Int32(node), family: seed.family, keys: keys, offered: offered)
		}

		// A key stands for every twin of a cycle identity being built where `standsForTwins`: it then carries no payload of
		// the answer that first met it, but the constant's kind, no property and no read form, alike for every twin.
		private mutating func answer(text: String, beingBuilt: Bool, madeAgain: Bool = false, keyText: String, kind: Property.PropertyType, property: Int32, inReadForm: Bool = false, standsForTwins: Bool = false) -> Int32 {
			let keyID: Int32
			if let existing = answerIDByText[keyText] {
				keyID = existing
			} else {
				keyID = Int32(texts.count)
				answerIDByText[keyText] = keyID
				texts.append(keyText)
				// A constant's key text is its full text, so this entry is the answer itself where the texts are equal.
				isBeingBuilt.append(text == keyText && beingBuilt)
				isMadeAgain.append(text == keyText && madeAgain)
				kinds.append(standsForTwins ? .constant : kind)
				isInReadForm.append(standsForTwins ? false : inReadForm)
				keys.append(keyID)
				answerProperties.append(standsForTwins ? -1 : property)
			}
			guard text != keyText else {
				return keyID
			}
			if let existing = answerIDByText[text] {
				return existing
			}
			let id = Int32(texts.count)
			answerIDByText[text] = id
			texts.append(text)
			isBeingBuilt.append(beingBuilt)
			isMadeAgain.append(madeAgain)
			kinds.append(kind)
			isInReadForm.append(inReadForm)
			keys.append(keyID)
			answerProperties.append(property)
			return id
		}

		/// The forms `property` provides, as an answer's text spells them.
		private func formsText(of property: Property) -> String {
			CycleParameter.forms(providedBy: property).spelledInOrder
		}

		/// The answer the target of `edge` binds at its top for a read of a label it rebinds there, or `nil` for any other
		/// read. Its text names the member's node, and it keys as the wrapper alone (rule 2), as a wrapper being built
		/// does: a body beneath the member reads a wrapper either way. What tells the member's variants apart is the set
		/// they make again (`TypeFactsVariants`), never a key, so a member under a loop and the same node built off it
		/// are two variants while the bodies beneath them are one.
		private mutating func madeAgainAnswer(at edge: Int, for read: Read) -> VariantBinding? {
			guard let madeAgain else {
				return nil
			}
			let set = madeAgain.set(ofEdge: edge)
			guard set != 0, read.channel != .mock, let declaration = reboundByLabelBySet[Int(set) - 1][read.label], !declaration.isMembersOwnLabel || declaration.node != edgeTargets[edge] else {
				return nil
			}
			let keyText = "\(read.channel.name) \(declaration.forms)"
			return VariantBinding(answer: answer(text: "\(keyText) made again as node \(declaration.node)", beingBuilt: false, madeAgain: true, keyText: keyText, kind: declaration.kind, property: declaration.property), declaration: edgeTargets[edge])
		}

		mutating func binding(at edge: Int, of readID: Int32) -> VariantBinding? {
			// Every read the graph interns asks about a label: `ownReads` makes only value, optional, alias and mock reads, and
			// no edge answers a mock read.
			let read = readTable[Int(readID)]
			guard read.channel != .mock else {
				return nil
			}
			// A member's rebinding at its top answers every read of the label from beneath it, before what its parent
			// binds, its own label's included: a loop of one makes its own wrapper again.
			if let rebinding = madeAgainAnswer(at: edge, for: read) {
				return rebinding
			}
			let node = Int(sourceByEdge[edge])
			if let field = fieldsByEdge[edge]?[read.label] {
				let text = "\(read.channel.name) fill field \(formsText(of: field.property))"
				return VariantBinding(answer: answer(text: text, beingBuilt: false, keyText: text, kind: field.property.propertyType, property: field.id), declaration: Int32(node))
			}
			let child = graph.nodes[Int(edgeTargets[edge])]
			// A child answers its own label's read as the declaration being built, by the property it is built as; any
			// other label by the last of its parent's bindings bound before the edge, so a declaration bound after the
			// call does not answer it; a fill's read of its place's own label, which it does not declare, as being built.
			// Every binding, and every child's property, is a declaration of its node's scope, which the lookup finds by its
			// spelling.
			let bound: Int32?
			let beingBuilt: Bool
			let childProperty = nodeProperties[Int(edgeTargets[edge])]
			if child.key.leaf != .alias, childProperty >= 0, propertyLabels[Int(childProperty)] == read.label {
				bound = childProperty
				beingBuilt = true
			} else {
				let start = Int(bindingOffsets[node])
				bound = bindings[start..<start + Int(bindingsBefore[edge])].last { $0.label == read.label }.map(\.property)
				beingBuilt = false
			}
			guard let property = bound, let declaration = declarationsByLabelByNode[node][read.label]?.first(where: { $0.worldProperty == property }) else {
				if graph.nodes[node].key.isFill, let place = graph.nodes[node].property, let placePropertyID = graph.nodes[node].propertyID, ids.existingLabelID(of: placePropertyID) == read.label, let placeID = ids.existingID(of: placePropertyID) {
					// A fill builds its place's property, which it does not declare: its tree reads that label as being built.
					let text = "\(read.channel.name) \(formsText(of: place)) being built"
					let keyText = if isTwin(place.propertyType) {
						"\(read.channel.name) twin \(place.label) being built"
					} else {
						// Rule 2, as for a declaration being built at its own edge.
						"\(read.channel.name) \(formsText(of: place))"
					}
					return VariantBinding(answer: answer(text: text, beingBuilt: true, keyText: keyText, kind: place.propertyType, property: placeID), declaration: Int32(node))
				} else {
					return nil
				}
			}
			let target = Int(edgeTargets[edge])
			// A read only if available is answered none, where the tree passes `nil` (`NearestDeclarations.resolvingBinding(of:)`):
			// by the declaration being built, but an instantiator, which a loop of builders makes again at the top of the
			// callee's function and so answers as the rebinding does (rule 2), and by a declaration that provides no form any
			// receive of the label beneath reads, which hides every declaration farther up. A declaration bound after the edge
			// answers nothing, and the node's bindings hide the read from above it, so it is answered none too
			// (`TypeFactsVariants`).
			if read.channel == .optional || read.channel == .optionalValue {
				guard !beingBuilt || declaration.property.propertyType.isAnyInstantiator else {
					return VariantBinding(answer: -1, declaration: Int32(node))
				}
				if let receives = onlyIfAvailableReceivesByLabel[target][read.label],
				   !receives.contains(where: { propertyFacts.provides(property, aFormReadBy: $0) })
				{
					return VariantBinding(answer: -1, declaration: Int32(node))
				}
			}
			let kind = declaration.property.propertyType
			let declarationForms = declaration.forms
			// Rule 1: a wrapper answering a read only if available passes through the optional parameter `nil` passes
			// through where every form the callee's subtree reads the label in, from above it, is the wrapper's.
			var inReadForm = false
			if kind.isLazilyInstantiated, read.channel == .optional || read.channel == .optionalValue {
				inReadForm = true
				forms.rows.forEachColumn(inRow: target) { form, _ in
					if forms.table[Int(form)].label == read.label, forms.table[Int(form)].kind != OnlyIfAvailableForm.position(of: kind) {
						inReadForm = false
					}
				}
			}
			let text = "\(read.channel.name) \(declarationForms)\(beingBuilt ? " being built" : "")\(inReadForm ? " in the form read" : "")"
			// Rule 3, case 2: a value, `LazilyInstantiated` or `SendableLazilyInstantiated` being built is one cycle
			// identity whichever twin the path entered, which 2.4.0 builds in one function. The key names that identity's
			// property as cycle validation sees it, the wrapper mapped to its constant, so twins share it and two
			// declarations of one label with other types do not. It carries no property: a key's property would be that of
			// whichever twin met it first, and a production function's parameter reads it (`TypeFactsWorld.parameterType`).
			let isTwinBeingBuilt = beingBuilt && isTwin(kind)
			let keyText: String = if isTwinBeingBuilt {
				"\(read.channel.name) twin \(declaration.property.asValidatedForDependencyCycles.asSource) being built"
			} else if kind.isConstant {
				text
			} else {
				// Rule 2: a wrapper still being built is passed and made again at the call, so it keys as the wrapper.
				"\(read.channel.name) \(declarationForms)\(inReadForm ? " in the form read" : "")"
			}
			return VariantBinding(answer: answer(text: text, beingBuilt: beingBuilt, keyText: keyText, kind: kind, property: property, inReadForm: inReadForm, standsForTwins: isTwinBeingBuilt), declaration: Int32(node))
		}

		/// What the root is handed for a read of a label it is handed, as a declaration bound above the root's edges, or
		/// `nil` for any other read.
		mutating func rootAnswer(of readID: Int32) -> VariantBinding? {
			let read = readTable[Int(readID)]
			guard read.channel != .mock, let declaration = rootDeclarationByLabel[read.label] else { return nil }
			let kind = declaration.property.propertyType
			let declarationForms = formsText(of: declaration.property)
			var inReadForm = false
			if kind.isLazilyInstantiated, read.channel == .optional || read.channel == .optionalValue {
				inReadForm = true
				forms.rows.forEachColumn(inRow: 0) { form, _ in
					if forms.table[Int(form)].label == read.label, forms.table[Int(form)].kind != OnlyIfAvailableForm.position(of: kind) {
						inReadForm = false
					}
				}
			}
			let text = "\(read.channel.name) \(declarationForms)\(inReadForm ? " in the form read" : "")"
			return VariantBinding(answer: answer(text: text, beingBuilt: false, keyText: text, kind: kind, property: declaration.id, inReadForm: inReadForm), declaration: 0)
		}

		/// The slot of `read` among `node`'s optional reads from above, nil where it reads no such read.
		private func optionalSlot(of read: Int32, in node: Int) -> Int? {
			guard isOptionalRead[Int(read)], let rank = reads.rows.rank(of: read, inRow: node) else { return nil }
			return Int(slotByRank[Int(rankOffsets[node]) + rank])
		}

		/// The class of what reaches a read where `answer` binds it.
		private func bit(of answer: Int32) -> UInt8 {
			let answer = Int(answer)
			return if isBeingBuilt[answer], isTwin(kinds[answer]) {
				8
			} else if isInReadForm[answer] {
				1
			} else {
				switch kinds[answer] {
				case .lazilyInstantiated:
					2
				case .sendableLazilyInstantiated:
					4
				case .constant, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator:
					1
				}
			}
		}

		/// The key `nil` takes at a call of `target` for `read`.
		private func nilKey(of read: Int32, at target: Int32) -> Int32 {
			guard let slot = optionalSlot(of: read, in: Int(target)) else { return optionalParameterKey }
			let classes = beneath[slot]
			return if classes & 1 != 0 || classes & 6 == 0 {
				optionalParameterKey
			} else if classes & 2 != 0 {
				optionalLazilyInstantiatedParameterKey
			} else {
				optionalSendableLazilyInstantiatedParameterKey
			}
		}

		func key(_ readID: Int32, _ answer: Int32, _ target: Int32) -> Int32 {
			switch readTable[Int(readID)].channel {
			case .optional, .optionalValue:
				// Rule 1, where a value or wrapper still being built is passed `nil`, as a read nothing answers is: whichever
				// twin the path entered, and wherever else the label is bound (rule 3, case 2).
				// An answer already in the form every receive of the label declares passes through the one optional
				// parameter `nil` passes through: only a wrapper answering a read of its value keys apart. The form is the
				// read's, never a place's, so which places a type has, and their order, decide nothing.
				if answer >= 0, !(isBeingBuilt[Int(answer)] && isTwin(kinds[Int(answer)])),
				   !isInReadForm[Int(answer)]
				{
					optionalParameterKey(of: kinds[Int(answer)])
				} else if answer >= 0, isInReadForm[Int(answer)] {
					optionalParameterKey(of: nil)
				} else {
					nilKey(of: readID, at: target)
				}
			case .alias:
				// An alias's text follows only the form of the declaration it is bound to: the value itself, or a lazy
				// wrapper's instance.
				answer < 0 ? answer : optionalParameterKey(of: kinds[Int(answer)])
			case .value, .madeAgain, .mock, .carrier, .fill, .family, .override:
				answer < 0 ? answer : keys[Int(answer)]
			}
		}

		/// A label a made-again set rebinds: the member's node, and the property, forms and kind the loop's parent declares
		/// the member's own property with.
		private struct Rebound {
			let node: Int32
			let property: Int32
			let forms: String
			let kind: Property.PropertyType
			let isMembersOwnLabel: Bool
		}

		private let graph: OrderedGraph<TypeFactsDeclaration>
		private let reads: ReadsFromAbove
		private let readTable: [Read]
		/// The graph's IDs, which every binding, child property and declaration is among; a seed's properties are looked up
		/// in the IDs its round is handed.
		private var ids: TypeFactsWorldIDs
		private let nodeProperties: [Int32]
		private let propertyLabels: [Int32]
		private let bindings: [TypeFactsWorldBinding]
		private let bindingOffsets: [Int32]
		private let bindingsBefore: [Int32]
		private let forms: (table: [OnlyIfAvailableForm], rows: BitRows)
		private let onlyIfAvailableReceivesByLabel: [[Int32: [Int32]]]
		private let propertyFacts: TypeFactsPropertyFacts
		private let madeAgain: MadeAgainEdges?
		private let sourceByEdge: [Int32]
		private let declarationsByLabelByNode: [[Int32: [(property: Property, worldProperty: Int32, forms: String)]]]
		private let edgeTargets: [Int32]
		private let fieldsByEdge: [Int: [Int32: (property: Property, id: Int32)]]
		private let reboundByLabelBySet: [[Int32: Rebound]]
		private let rootDeclarationByLabel: [Int32: (property: Property, id: Int32)]
		private let isOptionalRead: [Bool]
		/// Each node's optional reads from above, by slot: `slotByRank` holds a node's slots by the rank of each of its reads
		/// from above, from `rankOffsets`, -1 for a read of another channel.
		private let rankOffsets: [Int32]
		private let slotByRank: [Int32]
		/// What reaches each slot, beneath its call too (rule A's bits).
		private var beneath = [UInt8]()
		private var answerIDByText = [String: Int32]()
		/// Each answer's text, by ID.
		private(set) var texts = [String]()
		private(set) var isBeingBuilt = [Bool]()
		private(set) var isMadeAgain = [Bool]()
		/// Each answer's key: its own ID, or the ID of the answer whose text keys it.
		private(set) var keys = [Int32]()
		private(set) var kinds = [Property.PropertyType]()
		private(set) var answerProperties = [Int32]()
		/// Whether a wrapper answering a read only if available is in the one form the callee's subtree reads the label in.
		private(set) var isInReadForm = [Bool]()
	}

	/// The declarations in the order a walk of the root's edges, depth first, first reaches each. A node keeps its scope
	/// and property only for the graph's build and for text: the folds read its position.
	var graph: OrderedGraph<TypeFactsDeclaration> {
		storage.graph
	}

	/// Whether the world is a mock root's.
	var forMockGeneration: Bool {
		storage.forMockGeneration
	}

	/// Whether the graph has a root, declaration 0 with variant 0: every world's graph but the mock worlds' shared graph,
	/// whose variants start from seeds (`MockWorldsSharedGraph`).
	var hasRoot: Bool {
		storage.hasRoot
	}

	/// Whether the world's holes are places: a seam's own tree, or a public mock's.
	var holesArePlaces: Bool {
		storage.holesArePlaces
	}

	/// What a mock root’s lowering names that the node records of its world read (`NodeRecordSources`). Its names apart
	/// are set once the world is made, from the world’s edges from the root (`NodeRecords.mockRootLevelNames(in:besideNamesTaken:renamesAbove:)`).
	var mockRootNames: MockRootNames {
		get { storage.mockRootNames }
		set { changeFields { $0.mockRootNames = newValue } }
	}

	/// The call parts of the module's filled calls of other modules' public mocks that a mock root's world reads rather
	/// than makes (`MockWorldsGraph.callParts`): set by the root's lowering, empty in every other world.
	var publicMockCallParts: MockWorldsCallParts {
		get { storage.publicMockCallParts }
		set { changeFields { $0.publicMockCallParts = newValue } }
	}

	/// What each node's subtree reads from above it, by read ID.
	var reads: ReadsFromAbove {
		storage.reads
	}

	/// Each node's kind: the form of the property it is built as.
	var kinds: [TypeFactsKind] {
		storage.kinds
	}

	/// Whether the world is a mock root's (`forMockGeneration`).
	var isMockWorld: Bool {
		forMockGeneration
	}

	/// How each node's type comes to exist.
	var constructions: [TypeFactsConstruction] {
		storage.constructions
	}

	/// The world's ID of the property each node is built as, or -1 for the root.
	var nodeProperties: [Int32] {
		storage.nodeProperties
	}

	/// The world's ID of the type each node builds: a leaf's, the type its property instantiates.
	var builtTypes: [Int32] {
		storage.builtTypes
	}

	/// Each edge's facts, parallel to `graph.edgeTargets`.
	var edgeFacts: [TypeFactsEdge] {
		storage.edgeFacts
	}

	/// Whether some route builds each node inside a `@Sendable` function.
	private var buildsInsideSendableFunction: [Bool] {
		storage.buildsInsideSendableFunction
	}

	/// What only a world that holds a cycle has (`TypeFactsCycleFacts`): `nil` where no declaration is on a cycle and
	/// none has a twin, so no caller can ask such a world a cycle's facts.
	var cycleFacts: TypeFactsCycleFacts? {
		storage.cycleFacts
	}

	/// Every node's bindings, each node's in a run starting at its offset; the last offset is the count.
	var bindings: [TypeFactsWorldBinding] {
		storage.bindings
	}

	var bindingOffsets: [Int32] {
		storage.bindingOffsets
	}

	/// Each node's twin, the first other node of its cycle identity, or -1.
	var twins: [Int32] {
		storage.twins
	}

	/// Whether each node's builder function is `@Sendable` (`ScopeGenerator.buildsInSendableFunction`): its property is a
	/// `Sendable` wrapper's, or a cycle-closing scope beneath it refers to it from inside a `@Sendable` builder function
	/// that does not enclose it (`TypeFactsFillSendability.Columns.nodeBuildsInSendableFunction`).
	var buildsInSendableFunction: [Bool] {
		storage.buildsInSendableFunction
	}

	/// What each node's subtree receives from above it.
	var receives: TypeFactsReceives {
		storage.receives
	}

	/// The names each node's own scope declares `@escaping`, by the world's type ID, each node's in a run starting at its
	/// offset (the last offset is the count), which only `unionFacts()` folds.
	private var ownEscapingTypeColumn: [Int32] {
		storage.ownEscapingTypeColumn
	}

	private var ownEscapingTypeOffsets: [Int32] {
		storage.ownEscapingTypeOffsets
	}

	/// The union facts no generation reads, which only a report compares with the tree, folded when it asks: on a cycle
	/// each node's subtree holds every type of the cycle, so the rows are as large as the cycle's nodes squared, and a
	/// world built to generate never holds them.
	struct UnionFacts: Sendable {
		/// The types each node's subtree builds, the node's own included, by the world's type ID.
		let typesBeneath: BitRows
		/// The names each node's subtree declares `@escaping`, by the world's type ID.
		let typesDeclaredEscaping: BitRows
		/// Whether each node's subtree holds a hole: column 0.
		let holesBeneath: BitRows
	}

	/// The union facts, folded now over the edges that build children, never through a fill.
	func unionFacts() -> UnionFacts {
		Self.unionFacts(
			of: graph,
			edgeFacts: edgeFacts,
			builtTypes: builtTypes,
			typeCount: typeTable.count,
			ownEscapingTypes: (column: ownEscapingTypeColumn, offsets: ownEscapingTypeOffsets),
			frontierTypesBeneath: frontierTypesBeneath,
		)
	}

	/// The names the root's subtree declares `@escaping`, by the world's type ID, in the order the walk first meets them:
	/// the root's row of `unionFacts().typesDeclaredEscaping`, which a mock root reads, found by one walk over the edges
	/// that build children, without folding every node's row.
	func typesDeclaredEscapingBeneathRoot() -> [Int32] {
		var isReached = [Bool](repeating: false, count: graph.nodes.count)
		var isListed = [Bool](repeating: false, count: typeTable.count)
		var types = [Int32]()
		var stack = [0]
		isReached[0] = true
		while let node = stack.popLast() {
			for type in ownEscapingTypeColumn[Int(ownEscapingTypeOffsets[node])..<Int(ownEscapingTypeOffsets[node + 1])] where !isListed[Int(type)] {
				isListed[Int(type)] = true
				types.append(type)
			}
			let edgeOffset = graph.edgeOffset(of: node)
			for (edgeIndex, child) in graph.edges(from: node).enumerated() where !edgeFacts[edgeOffset + edgeIndex].isFill && !isReached[Int(child)] {
				isReached[Int(child)] = true
				stack.append(Int(child))
			}
		}
		return types
	}

	/// What `unionFacts()` folds, from the graph's parts, for a top graph's build, which reads them before the graph is
	/// whole. A frontier of a top graph (one `frontierTypesBeneath` gives rows of) builds the types its shared subtree
	/// builds, which the shared graph's rows hold.
	static func unionFacts(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		edgeFacts: [TypeFactsEdge],
		builtTypes: [Int32],
		typeCount: Int,
		ownEscapingTypes: (column: [Int32], offsets: [Int32]),
		frontierTypesBeneath: FrontierTypesBeneath,
	) -> UnionFacts {
		let nodes = graph.nodes
		func followsEdge(_ edge: Int) -> Bool {
			!edgeFacts[edge].isFill
		}
		let noneHidden = BitRows(rowCount: nodes.count, columnCount: typeCount) { _, _ in }
		let typesBeneath = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, columnCount: typeCount) { node, insert in
				if frontierTypesBeneath.isFrontier[node] {
					frontierTypesBeneath.column[Int(frontierTypesBeneath.offsets[node])..<Int(frontierTypesBeneath.offsets[node + 1])].forEach(insert)
				} else if nodes[node].key.leaf == .none {
					insert(builtTypes[node])
				}
			},
			hidden: noneHidden,
			followsEdge: followsEdge,
		).rows
		let typesDeclaredEscaping = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, columnCount: typeCount) { node, insert in
				ownEscapingTypes.column[Int(ownEscapingTypes.offsets[node])..<Int(ownEscapingTypes.offsets[node + 1])].forEach(insert)
			},
			hidden: noneHidden,
			followsEdge: followsEdge,
		).rows
		let holesBeneath = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, columnCount: 1) { node, insert in
				if nodes[node].key.leaf == .hole {
					insert(0)
				}
			},
			hidden: BitRows(rowCount: nodes.count, columnCount: 1) { _, _ in },
			followsEdge: followsEdge,
		).rows
		return UnionFacts(typesBeneath: typesBeneath, typesDeclaredEscaping: typesDeclaredEscaping, holesBeneath: holesBeneath)
	}

	/// The types each frontier of a top graph builds, from the shared graph's rows, by the world's type ID: whether each
	/// node is a frontier, and each node's types in a run starting at its offset (the last offset is the count).
	struct FrontierTypesBeneath: Sendable {
		let isFrontier: [Bool]
		let column: [Int32]
		let offsets: [Int32]

		init(_ typesByNode: [[Int32]?]) {
			var isFrontier = [Bool]()
			var column = [Int32]()
			var offsets = [Int32]()
			isFrontier.reserveCapacity(typesByNode.count)
			offsets.reserveCapacity(typesByNode.count + 1)
			for types in typesByNode {
				isFrontier.append(types != nil)
				offsets.append(Int32(column.count))
				column += types ?? []
			}
			offsets.append(Int32(column.count))
			self.isFrontier = isFrontier
			self.column = column
			self.offsets = offsets
		}

		/// The words and IDs it holds.
		var count: Int {
			isFrontier.count + column.count + offsets.count
		}
	}

	/// The types of each top graph frontier's shared subtree, which only the union facts fold.
	private var frontierTypesBeneath: FrontierTypesBeneath {
		storage.frontierTypesBeneath
	}

	/// In a mock root's world whose pins pin a receive, what the root and each of its children receive from above it with
	/// the pins applied (`rootLevelReceives(of:…)`); `nil` elsewhere.
	var rootLevelReceives: TypeFactsReceives? {
		storage.rootLevelReceives
	}

	/// What the root and each of its children receive from above it, as the root's level orders and binds them.
	var rootReceives: TypeFactsReceives {
		rootLevelReceives ?? receives
	}

	/// In a seam's own tree, whether a hole is beneath each node along every edge, fills included: column 0. Empty in any
	/// other world.
	var casesBeneath: BitRows {
		storage.casesBeneath
	}

	/// Every node's parents, each node's in a run starting at its offset; the last offset is the count.
	var parentOffsets: [Int32] {
		storage.parentOffsets
	}

	var parents: [TypeFactsParent] {
		storage.parents
	}

	/// The fills of every call, in edge order.
	var fills: [TypeFactsFill] {
		storage.fills
	}

	/// The fills whose code is generated and whose tree leads to a place, which a call inside a fill of the same call can
	/// re-enter (`TypeFactsDrawnFills`).
	var drawnFills: TypeFactsDrawnFills {
		storage.drawnFills
	}

	/// Every fill's path, each fill's in a run.
	var fillPathEntries: [TypeFactsFillPathEntry] {
		storage.fillPathEntries
	}

	/// The fields every fill binds, each fill's in a run, in their declared order.
	var fillFields: [TypeFactsFillField] {
		storage.fillFields
	}

	/// The fill declarations an edge the fill channel refuses leads to (`TypeFactsFill.refusal`), whose trees' answers stay
	/// owed, sorted.
	var refusedFillDeclarations: [DeclarationID] {
		storage.refusedFillDeclarations
	}

	/// The labels of every fill's site path before the hole's property, by label ID, each fill's in a run.
	var fillSitePathLabels: [Int32] {
		storage.fillSitePathLabels
	}

	/// Every call's passed-up holes, each node's in a run starting at its offset; the last offset is the count.
	var passUpOffsets: [Int32] {
		storage.passUpOffsets
	}

	var passUps: [TypeFactsPassUp] {
		storage.passUps
	}

	/// The memos the fills take of labels some route hands them a memo of (`TypeFactsFill.handedMemoStart`), each fill's
	/// run by label.
	var fillHandedMemos: [TypeFactsHandedMemo] {
		storage.fillHandedMemos
	}

	private(set) var propertyFacts: TypeFactsPropertyFacts {
		get { storage.propertyFacts }
		set { changeFields { $0.propertyFacts = newValue } }
	}

	/// Each read ID's read.
	var readTable: [Read] {
		storage.readTable
	}

	/// Each label ID's text, which only text reads.
	private(set) var labelTexts: [String] {
		get { storage.labelTexts }
		set { changeFields { $0.labelTexts = newValue } }
	}

	/// Each label's ID by its text, built once with the graph, so a lookup by a declaration's label costs no pass over
	/// the module's labels. It lives as long as the graph.
	private(set) var labelIDsByText: GenerationWork.Shared<TypeFactsInterner<String>> {
		get { storage.labelIDsByText }
		set { changeFields { $0.labelIDsByText = newValue } }
	}

	/// The keys of the calls' fills and dispatchers (`ScopeGenerator.fillKey(of:)`, `ScopeGenerator.FillDispatcher.key(of:returnsBuilderStruct:)`),
	/// by their IDs, which only text reads.
	var fillKeyTexts: [String] {
		storage.fillKeyTexts
	}

	/// Each property ID's property, which only text and a spelling lookup read.
	private(set) var propertyTable: [Property] {
		get { storage.propertyTable }
		set { changeFields { $0.propertyTable = newValue } }
	}

	/// Each type ID's type, which only text and a spelling lookup read.
	var typeTable: [TypeDescription] {
		storage.typeTable
	}

	/// Each module ID's name.
	var moduleNames: [String] {
		storage.moduleNames
	}

	/// Each declaration location ID's location.
	var declarationLocations: [Dependency.DeclarationLocation] {
		storage.declarationLocations
	}

	/// The facts producers still owe each node's answers (`TypeFactsOwedFacts`), found once for the whole world.
	var owedFactsByNode: [TypeFactsOwedFacts] {
		storage.owedFactsByNode
	}

	/// The generator's ID of each property, type and label the world gives an ID, or -1 for one it holds by value, from
	/// which the module's type facts give each its module-wide ID (`TypeFactsModuleIDs`).
	var valueGlobalIDs: TypeFactsWorldGlobalIDs {
		storage.valueGlobalIDs
	}

	/// The facts producers still owe each node's answers, in one walk down from the fills: a node is beneath a fill where
	/// a fill reaches it. Each node and each node a walk from a fill reaches counts as one visit of `findingOwedFacts`;
	/// asked of each declaration with a walk up its parents, a chain of n declarations walked n² parents.
	private static func owedFacts(of graph: OrderedGraph<TypeFactsDeclaration>, forMockGeneration: Bool, refusedFillDeclarations: [DeclarationID]) -> [TypeFactsOwedFacts] {
		let everyNode: TypeFactsOwedFacts = forMockGeneration ? [.mockRootRecord, .mockRootBinding] : []
		var owed = [TypeFactsOwedFacts](repeating: everyNode, count: graph.nodes.count)
		var visits = graph.nodes.count
		// A declaration is beneath a fill the channel refuses where any of its routes enters one: a walk down from every
		// such fill, past the fills it models.
		var pending = [Int]()
		for declaration in refusedFillDeclarations {
			owed[Int(declaration)].insert(.fillBeingBuilt)
			pending.append(Int(declaration))
		}
		while let current = pending.popLast() {
			visits += 1
			for target in graph.edges(from: current) where !owed[Int(target)].contains(.fillBeingBuilt) {
				owed[Int(target)].insert(.fillBeingBuilt)
				pending.append(Int(target))
			}
		}
		GenerationWork.record(visits, by: .findingOwedFacts)
		return owed
	}

	/// The facts of the node's edges, parallel to `graph.edges(from:)`.
	/// The labels the node's own type receives from above, in declaration order, as the walk that orders a function's
	/// parameters meets them: each `@Received` label, and the label each alias is fulfilled by unless its type declares
	/// that label, which the alias then reads. A leaf receives nothing.
	static func ownParameterOrderLabels(of node: TypeFactsDeclaration) -> [String] {
		guard node.key.leaf == .none else { return [] }
		var declaredLabels = Set<String>()
		for dependency in node.scope.instantiable.dependencies {
			switch dependency.source {
			case .instantiated, .forwarded:
				declaredLabels.insert(dependency.property.label)
			case .received, .aliased:
				break
			}
		}
		var labels = [String]()
		for dependency in node.scope.instantiable.dependencies {
			switch dependency.source {
			case .received:
				labels.append(dependency.property.label)
			case let .aliased(fulfillingProperty, _, _):
				// An alias of a property its own type declares reads that declaration: it receives nothing.
				if !declaredLabels.contains(fulfillingProperty.label) {
					labels.append(fulfillingProperty.label)
				}
			case .instantiated, .forwarded:
				break
			}
		}
		return labels
	}

	/// `TypeFactsCycleFacts.orderWalkTargets`, found with one pass over the nodes in post order on an explicit stack, and
	/// a second that follows each chain of passed-over nodes once.
	fileprivate static func orderWalkTargets(of graph: OrderedGraph<TypeFactsDeclaration>) -> [Int32] {
		let count = graph.nodes.count
		guard (0..<count).contains(where: graph.isOnCycle) else { return [] }
		// Whether each node reaches no node on a cycle, itself included, computed once its children are.
		var reachesNoCycle = [Bool](repeating: false, count: count)
		var state = [UInt8](repeating: 0, count: count)
		for start in 0..<count where state[start] == 0 {
			var stack = [(node: start, isFinished: false)]
			while let (node, isFinished) = stack.popLast() {
				if isFinished {
					reachesNoCycle[node] = !graph.isOnCycle(node) && graph.edges(from: node).allSatisfy { reachesNoCycle[Int($0)] }
					state[node] = 2
					continue
				}
				guard state[node] == 0 else { continue }
				state[node] = 1
				stack.append((node, true))
				for target in graph.edges(from: node) where state[Int(target)] == 0 {
					stack.append((Int(target), false))
				}
			}
		}
		var targets = [Int32](repeating: -1, count: count)
		for start in 0..<count where targets[start] < 0 {
			var chain = [Int]()
			var node = start
			while targets[node] < 0, reachesNoCycle[node], graph.edges(from: node).count == 1, ownParameterOrderLabels(of: graph.nodes[node]).isEmpty {
				chain.append(node)
				node = Int(graph.edges(from: node)[graph.edges(from: node).startIndex])
			}
			let target = targets[node] < 0 ? Int32(node) : targets[node]
			targets[node] = target
			for passed in chain {
				targets[passed] = target
			}
		}
		return targets
	}

	func edgeFacts(from index: Int) -> ArraySlice<TypeFactsEdge> {
		edgeFacts[graph.edgeIndices(from: index)]
	}

	/// Whether some route builds `declaration` inside a `@Sendable` function: its own, or one around it.
	func isBuiltInsideSendableFunction(_ declaration: DeclarationID) -> Bool {
		buildsInsideSendableFunction[Int(declaration)]
	}

	/// The node's bindings, in the order its scope binds them.
	func worldBindings(of index: Int) -> ArraySlice<TypeFactsWorldBinding> {
		bindings[Int(bindingOffsets[index])..<Int(bindingOffsets[index + 1])]
	}

	/// The holes the call at the node passes up, in the order of the called signature's holes: empty for any other node.
	func passUps(of index: Int) -> ArraySlice<TypeFactsPassUp> {
		passUps[Int(passUpOffsets[index])..<Int(passUpOffsets[index + 1])]
	}

	/// The node's parents, in the order the walk meets their edges to it.
	func parents(of index: Int) -> ArraySlice<TypeFactsParent> {
		parents[Int(parentOffsets[index])..<Int(parentOffsets[index + 1])]
	}

	/// The read as text.
	func readDescription(_ read: Int32) -> String {
		readTable[Int(read)].description(labels: labelTexts)
	}

	/// The declaration as text: the type built, and the property it is built as, `erased`, `fill`, `alias` and `hole`
	/// where they hold.
	func description(ofNode index: Int) -> String {
		let key = graph.nodes[index].key
		var description = switch key.leaf {
		case .none:
			graph.nodes[index].scope.instantiable.concreteInstantiable.asSource
		case .alias:
			"alias"
		case .hole:
			"hole"
		}
		if let property = graph.nodes[index].property {
			description.append(" as \(property.asSource)")
		}
		if key.erasedToConcreteExistential {
			description.append(" erased")
		}
		if key.isFill {
			description.append(" fill")
		}
		return description
	}

	/// The property as cycle validation sees it, with the concrete type built, as text, for reports: two nodes of one key
	/// have one `cycleIDs` entry.
	func cycleKey(ofNode index: Int) -> String {
		Self.cycleKey(of: graph.nodes[index], at: index)
	}

	/// A leaf builds no scope and so closes no cycle: its key is its own.
	private static func cycleKey(of node: TypeFactsDeclaration, at index: Int) -> String {
		guard node.key.leaf == .none else { return "leaf \(index)" }
		return "\(node.property?.asValidatedForDependencyCycles.asSource ?? "root") for \(node.scope.instantiable.concreteInstantiable.asSource)"
	}

	/// What the graph's folds hold, beside the nodes it keeps for text and the spellings it keeps for lookups: the 32-bit
	/// elements of its columns (each 64-bit word of a bit set counts two, each edge's and binding's facts eight, a byte or
	/// a flag one), which a test counts per node and per edge.
	var columnElementCount: Int {
		var count = graph.columnElementCount + kinds.count + constructions.count + nodeProperties.count + builtTypes.count
		count += 8 * edgeFacts.count + 11 * bindings.count + bindingOffsets.count
		count += cycleIDs.count + twins.count + buildsInSendableFunction.count + parentOffsets.count + 3 * parents.count
		count += 17 * fills.count + 2 * fillPathEntries.count + 3 * fillFields.count + refusedFillDeclarations.count + fillSitePathLabels.count + 3 * fillHandedMemos.count + propertyFacts.columnElementCount + readTable.count
		count += readColumn.count + readOffsets.count + labelColumn.count + labelOffsets.count + answerKeys.count + variants.columnElementCount
		count += 2 * (reads.rows.wordCount + receives.wordCount + (rootLevelReceives?.wordCount ?? 0)) + ownEscapingTypeColumn.count + ownEscapingTypeOffsets.count + frontierTypesBeneath.count
		count += madeAgain?.columnElementCount ?? 0
		return count
	}

	/// The elements of `columnElementCount` that hold what the declarations read and receive from above.
	var readColumnsElementCount: Int {
		var count = propertyFacts.columnElementCount + readTable.count + readColumn.count + readOffsets.count + labelColumn.count + labelOffsets.count
		count += 2 * (reads.rows.wordCount + receives.wordCount)
		return count
	}

	/// The graph as text, a line per node: its position, its declaration, `cycle` where it is on one, what its subtree reads
	/// from above, and the positions of its edges' targets.
	var projection: String {
		var lines = [String]()
		for index in graph.nodes.indices {
			var line = "\(index): \(description(ofNode: index))"
			if graph.isOnCycle(index) {
				line.append(" cycle")
			}
			let reads = reads.reads(of: index)
			if !reads.isEmpty {
				line.append(" reads \(reads.map(readDescription).joined(separator: ", "))")
			}
			for target in graph.edges(from: index) {
				line.append(" -> \(target)")
			}
			for target in madeAgain?.targets(of: index) ?? [] {
				line.append(" again -> \(target)")
			}
			lines.append(line)
		}
		return lines.joined(separator: "\n")
	}

	/// A node's identity as cycle validation sees it: the run's ID of its property as validated for cycles, or -1 for a
	/// root, and the run's ID of its concrete type.
	private struct CycleIdentity: Hashable, Sendable {
		let property: Int32
		let concreteType: Int32

		/// The identity of `node`, `nil` for a leaf, which builds no scope and closes no cycle.
		init?(of node: TypeFactsDeclaration) {
			guard node.key.leaf == .none else { return nil }
			property = node.propertyID.map { node.scope.interner.asValidatedForDependencyCycles($0).raw } ?? -1
			concreteType = node.scope.concreteTypeID.raw
		}

		/// The identity a cycle repeats `node` by, `nil` for a leaf: its property and concrete type by class, as
		/// `ContextStack` compares, so two spellings of one property (`any P` and `P`) close on each other.
		init?(classOf node: TypeFactsDeclaration) {
			guard node.key.leaf == .none else { return nil }
			let interner = node.scope.interner
			property = node.propertyID.map { interner.classID(of: interner.asValidatedForDependencyCycles($0)).raw } ?? -1
			concreteType = interner.classID(of: node.scope.concreteTypeID).raw
		}

		init(property: Int32, concreteType: Int32) {
			self.property = property
			self.concreteType = concreteType
		}
	}

	/// A declaration's key without its record: what two records of one declaration in two scope maps share.
	private struct BuiltDeclaration: Equatable {
		init(of key: TypeFactsDeclaration.Key) {
			property = key.property
			erasedToConcreteExistential = key.erasedToConcreteExistential
			isFill = key.isFill
			leaf = key.leaf
			leafIndex = key.leafIndex
		}

		let property: Int32
		let erasedToConcreteExistential: Bool
		let isFill: Bool
		let leaf: TypeFactsDeclaration.Leaf
		let leafIndex: Int32
	}

	/// Each of `count` nodes' cycle identity, the property as cycle validation sees it, by the run's ID, and the concrete
	/// type built, in first-reach order, and its twin, the first other node of its identity whose key differs in more than
	/// its record (`BuiltDeclaration`), or -1: a constant and a lazy wrapper of one label and type, the two kinds of lazy
	/// wrapper, or one property built erased and not, or as a fill and as a child. A leaf builds no scope
	/// and closes no cycle, nor does a node `declaration` gives none of, so its identity is its own. The one definition of
	/// twins, which a world's graph reads (`MockTreeNamesFromWorld.Refusal.twin`) and the mock worlds' table reads over the
	/// union of the worlds (`MockWorldsTable`).
	///
	/// Two nodes of one identity whose keys differ only in their records are no twins. A tree is built over one scope
	/// table, whose scopes are one record each, so the graph of one tree or one world never holds two such nodes: it holds
	/// one node, which a cycle repeating it closes on through an edge. Only the union of the worlds holds two, the records
	/// of one type in the internal mocks' scope map and in the public mocks' (`MockScopes.forMockRoot`), which no one world
	/// reaches both of, so no tree closes a cycle from one on the other (`SafeDIToolMockWorldSharingTests`'
	/// `…InTwoScopeMaps…` cells). Both maps intern into the generator's one `ConstructionInternerSpace`
	/// (`DependencyTreeGenerator.internerSpace`), which never renumbers, so a raw `PropertyID` names one property in either,
	/// as the identity above already reads it.
	static func cycleIdentitiesAndTwins(count: Int, declaration: (Int) -> TypeFactsDeclaration?) -> (cycleIDs: [CycleID], twins: [Int32]) {
		// A cycle repeats a declaration by class, as `ContextStack` compares, so two spellings of one property (`any P` and
		// `P`) close on each other. Twins stay keyed by the exact spelling: two spellings of one declaration are no twins,
		// and a mock root that holds both is still laid out from its records.
		var cycleIdentities = TypeFactsInterner<CycleIdentity>()
		var exactIdentities = TypeFactsInterner<CycleIdentity>()
		var exactIDs = [Int32]()
		exactIDs.reserveCapacity(count)
		let cycleIDs = (0..<count).map { index -> Int32 in
			guard let node = declaration(index), let exactIdentity = CycleIdentity(of: node), let identity = CycleIdentity(classOf: node) else {
				let ownIdentity = CycleIdentity(property: -2 - Int32(index), concreteType: -1)
				exactIDs.append(exactIdentities.id(of: ownIdentity))
				return cycleIdentities.id(of: ownIdentity)
			}
			exactIDs.append(exactIdentities.id(of: exactIdentity))
			return cycleIdentities.id(of: identity)
		}
		// Each identity's first node, and its first node whose key differs from that one's in more than its record.
		var firstNodeByIdentity = [Int32](repeating: -1, count: exactIdentities.values.count)
		var firstNodeOfOtherDeclarationByIdentity = [Int32](repeating: -1, count: exactIdentities.values.count)
		let builtDeclarations = (0..<count).map { declaration($0).map { BuiltDeclaration(of: $0.key) } }
		for (index, identity) in exactIDs.enumerated() {
			let first = firstNodeByIdentity[Int(identity)]
			if first < 0 {
				firstNodeByIdentity[Int(identity)] = Int32(index)
			} else if firstNodeOfOtherDeclarationByIdentity[Int(identity)] < 0, builtDeclarations[index] != builtDeclarations[Int(first)] {
				firstNodeOfOtherDeclarationByIdentity[Int(identity)] = Int32(index)
			}
		}
		let twins = exactIDs.enumerated().map { index, identity -> Int32 in
			let first = firstNodeByIdentity[Int(identity)]
			return builtDeclarations[index] == builtDeclarations[Int(first)] ? firstNodeOfOtherDeclarationByIdentity[Int(identity)] : first
		}
		return (cycleIDs, twins)
	}

	/// Whether a scope of the tree of the fill at `edge` builds a property of the path the fill is built beneath for that
	/// path's type (`Hole.fillPropertyStack`, `Hole.fillConcreteTypeStack`), by label and type, wider than cycle validation:
	/// such a scope closes a cycle on the path of the seam the fill fills.
	private static func closesCycleOnItsPath(fillAt edge: Int, hole: SeamSignature.Hole, in graph: OrderedGraph<TypeFactsDeclaration>) -> Bool {
		/// A property of the path and the type built as it, as spelled.
		struct PathEntry: Hashable {
			let label: String
			let concreteType: TypeDescription
		}
		var pathEntries = Set<PathEntry>()
		for (property, concreteType) in zip(hole.fillPropertyStack, hole.fillConcreteTypeStack) {
			pathEntries.insert(PathEntry(label: property.label, concreteType: concreteType))
		}
		guard !pathEntries.isEmpty else { return false }
		let fill = Int(graph.edgeTargets[edge])
		var visited: Set = [fill]
		var pending = [fill]
		while let node = pending.popLast() {
			let declaration = graph.nodes[node]
			if declaration.key.leaf == .none, let property = declaration.property, pathEntries.contains(PathEntry(label: property.label, concreteType: declaration.scope.instantiable.concreteInstantiable)) {
				return true
			}
			for target in graph.edges(from: node) where visited.insert(Int(target)).inserted {
				pending.append(Int(target))
			}
		}
		return false
	}

	/// Whether a scope of the tree of the fill at `edge` builds `calledType`, the seam whose place the fill fills: that call
	/// re-enters the seam inside its own fill, where the tree passes the fill on or fills the place again by the path.
	private static func callsItsSeamAgain(fillAt edge: Int, calledType: Int32, builtTypes: [Int32], in graph: OrderedGraph<TypeFactsDeclaration>) -> Bool {
		let fill = Int(graph.edgeTargets[edge])
		var visited: Set = [fill]
		var pending = [fill]
		while let node = pending.popLast() {
			guard builtTypes[node] != calledType else { return true }
			for target in graph.edges(from: node) where visited.insert(Int(target)).inserted {
				pending.append(Int(target))
			}
		}
		return false
	}

	/// `receives` where each node also requires `addingRequired`'s row of it, folded up its tree again as `ownRequired` is.
	private static func receives(addingRequired: [[Int32]], to receives: TypeFactsReceives, ownRequired: [[Int32]], onlyIfAvailableRows: BitRows, graph: OrderedGraph<TypeFactsDeclaration>, hidden: BitRows, followsEdge: (Int) -> Bool) -> TypeFactsReceives {
		let required = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: graph.nodes.count, columnCount: hidden.columnCount) { node, insert in
				ownRequired[node].forEach(insert)
				addingRequired[node].forEach(insert)
			},
			hidden: hidden,
			followsEdge: followsEdge,
		).rows
		let received = BitRows(rowCount: graph.nodes.count, columnCount: hidden.columnCount) { node, insert in
			required.columns(inRow: node).forEach(insert)
			onlyIfAvailableRows.columns(inRow: node).forEach(insert)
		}
		// What the fold including fills counts already holds what a fill's caller requires: only sibling order reads the
		// rows made again.
		return TypeFactsReceives(received: received, required: required, requiredIncludingFills: receives.requiredIncludingFills, fillRows: receives.fillRows, onlyIfAvailableUnwrapped: receives.onlyIfAvailableUnwrapped, requiredAliasFulfilling: receives.requiredAliasFulfilling)
	}

	/// The node an edge leaves.
	static func source(ofEdge edge: Int, in graph: OrderedGraph<TypeFactsDeclaration>) -> Int {
		// Edges are in node order, so the source is the first node whose edges end after the edge: a node with no edges
		// ends where it starts, at or before it.
		var low = 0
		var high = graph.nodes.count - 1
		while low < high {
			let middle = (low + high) / 2
			if graph.edgeIndices(from: middle).upperBound > edge {
				high = middle
			} else {
				low = middle + 1
			}
		}
		return low
	}

	/// The property's form: a leaf's as its leaf, the root's `constant`.
	private static func kind(of node: TypeFactsDeclaration) -> TypeFactsKind {
		switch node.key.leaf {
		case .alias:
			return .alias
		case .hole:
			return .hole
		case .none:
			break
		}
		switch node.property?.propertyType ?? .constant {
		case .constant:
			return .constant
		case .instantiator:
			return .instantiator
		case .sendableInstantiator:
			return .sendableInstantiator
		case .erasedInstantiator:
			return .erasedInstantiator
		case .sendableErasedInstantiator:
			return .sendableErasedInstantiator
		case .lazilyInstantiated:
			return .lazy
		case .sendableLazilyInstantiated:
			return .sendableLazy
		}
	}

	/// How the declaration's type comes to exist: a fill, a call of another module's seam or public mock, in a mock's world
	/// the type's hand-written mock, else its initializer. A leaf builds no type, and reads as `initializer`.
	static func construction(of node: TypeFactsDeclaration, forMockGeneration: Bool) -> TypeFactsConstruction {
		let scope = node.scope
		if node.key.isFill {
			return .fill
		} else if node.key.leaf != .none {
			return .initializer
		} else if scope.seamCall != nil {
			return .seamCall
		} else if scope.publicMockCall != nil {
			return .publicMockCall
		} else if forMockGeneration, scope.instantiable.mockInitializer != nil, let property = node.property, scope.instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType) {
			return .handWrittenMock
		} else {
			return .initializer
		}
	}

	/// The edges whose children start after their siblings that hold no place (`ScopeGenerator.startsAsCarrier(_:)`), as
	/// `SeamDeclarationGraph` finds them: an edge whose target dominates its source closes a cycle on every build and is
	/// removed; a fill is entered where its tree reaches a hole, unless a call above every route to it takes the same fill
	/// beneath one of its fills, which is entered again there, never built (`SeamPlacesDrafts.routeFold(of:)`); and a child
	/// holds a place where the edge for its property
	/// out of any declaration of its parent's type is left and reaches a hole along what is left. A fact of the parent's
	/// type, so every declaration of it starts its children in one order.
	private static func carrierEdges(of graph: OrderedGraph<TypeFactsDeclaration>, edgeIsFill: [Bool], builtTypes: [Int32], nodeProperties: [Int32]) -> Set<Int> {
		let nodes = graph.nodes
		// The fills a call above every route to each node takes beneath one of its fills (`nil` before a route arrives).
		var fillsTakenAbove = [Set<Int32>?](repeating: nil, count: nodes.count)
		fillsTakenAbove[0] = []
		var nodesToFold = [0]
		while let source = nodesToFold.popLast() {
			let above = fillsTakenAbove[source] ?? []
			var beneathFills = above
			for edge in graph.edgeIndices(from: source) where edgeIsFill[edge] {
				beneathFills.insert(graph.edgeTargets[edge])
			}
			for edge in graph.edgeIndices(from: source) where !edgeIsFill[edge] || !above.contains(graph.edgeTargets[edge]) {
				let target = Int(graph.edgeTargets[edge])
				let arriving = edgeIsFill[edge] ? beneathFills : above
				let met = fillsTakenAbove[target].map { $0.intersection(arriving) } ?? arriving
				guard met != fillsTakenAbove[target] else { continue }
				fillsTakenAbove[target] = met
				nodesToFold.append(target)
			}
		}
		var isReentered = [Bool](repeating: false, count: graph.edgeCount)
		for source in nodes.indices {
			for edge in graph.edgeIndices(from: source) where edgeIsFill[edge] {
				isReentered[edge] = fillsTakenAbove[source]?.contains(graph.edgeTargets[edge]) == true
			}
		}
		// The nodes that reach a hole along every edge but a re-entered fill: a fill whose tree reaches none is left out, as
		// the generator's graph skips a fill whose tree holds no site.
		var predecessors = [[Int]](repeating: [], count: nodes.count)
		for source in nodes.indices {
			for edge in graph.edgeIndices(from: source) where !isReentered[edge] {
				predecessors[Int(graph.edgeTargets[edge])].append(source)
			}
		}
		func reachingHoles(along predecessors: [[Int]]) -> [Bool] {
			var reaches = nodes.map { $0.key.leaf == .hole }
			var nodesToVisit = reaches.indices.filter { reaches[$0] }
			while let node = nodesToVisit.popLast() {
				for predecessor in predecessors[node] where !reaches[predecessor] {
					reaches[predecessor] = true
					nodesToVisit.append(predecessor)
				}
			}
			return reaches
		}
		let reachesHole = reachingHoles(along: predecessors)
		func isInGraph(_ edge: Int) -> Bool {
			!edgeIsFill[edge] || (reachesHole[Int(graph.edgeTargets[edge])] && !isReentered[edge])
		}
		let dominators = immediateDominators(of: graph, followsEdge: isInGraph)
		func dominates(_ dominator: Int, _ node: Int) -> Bool {
			var current = node
			while current != dominator {
				let next = dominators[current]
				guard next >= 0, next != current else { return false }
				current = next
			}
			return true
		}
		var leftPredecessors = [[Int]](repeating: [], count: nodes.count)
		var isLeft = [Bool](repeating: false, count: graph.edgeCount)
		for source in nodes.indices where dominators[source] >= 0 {
			for edge in graph.edgeIndices(from: source) where isInGraph(edge) {
				let target = Int(graph.edgeTargets[edge])
				guard !dominates(target, source) else { continue }
				isLeft[edge] = true
				leftPredecessors[target].append(source)
			}
		}
		let reachesHoleAlongLeftEdges = reachingHoles(along: leftPredecessors)
		// By the parent's type and the child's property, whether some declaration's edge holds a place.
		struct TypeProperty: Hashable {
			let type: Int32
			let property: Int32
		}
		var holdsPlace = Set<TypeProperty>()
		for source in nodes.indices {
			for edge in graph.edgeIndices(from: source) where isLeft[edge] && reachesHoleAlongLeftEdges[Int(graph.edgeTargets[edge])] {
				holdsPlace.insert(TypeProperty(type: builtTypes[source], property: nodeProperties[Int(graph.edgeTargets[edge])]))
			}
		}
		var carrierEdges = Set<Int>()
		for source in nodes.indices {
			for edge in graph.edgeIndices(from: source) where holdsPlace.contains(TypeProperty(type: builtTypes[source], property: nodeProperties[Int(graph.edgeTargets[edge])])) {
				carrierEdges.insert(edge)
			}
		}
		return carrierEdges
	}

	/// Each node's immediate dominator from the root, node 0, along the edges `followsEdge` keeps (Cooper, Harvey and
	/// Kennedy's iteration over reverse postorder): the root's is itself, and a node those edges do not reach has -1.
	static func immediateDominators(of graph: OrderedGraph<some Any>, followsEdge: (Int) -> Bool) -> [Int] {
		let count = graph.nodes.count
		// Postorder by an explicit stack, each node's edges in order.
		var postorderNumber = [Int](repeating: -1, count: count)
		var postorder = [Int]()
		var isVisited = [Bool](repeating: false, count: count)
		var frames = [(node: 0, edges: Array(graph.edgeIndices(from: 0)), next: 0)]
		isVisited[0] = true
		var predecessors = [[Int]](repeating: [], count: count)
		while var frame = frames.popLast() {
			if frame.next < frame.edges.count {
				let edge = frame.edges[frame.next]
				frame.next += 1
				frames.append(frame)
				guard followsEdge(edge) else { continue }
				let target = Int(graph.edgeTargets[edge])
				predecessors[target].append(frame.node)
				if !isVisited[target] {
					isVisited[target] = true
					frames.append((target, Array(graph.edgeIndices(from: target)), 0))
				}
			} else {
				postorderNumber[frame.node] = postorder.count
				postorder.append(frame.node)
			}
		}
		var dominators = [Int](repeating: -1, count: count)
		dominators[0] = 0
		func intersect(_ first: Int, _ second: Int) -> Int {
			var first = first
			var second = second
			while first != second {
				while postorderNumber[first] < postorderNumber[second] {
					first = dominators[first]
				}
				while postorderNumber[second] < postorderNumber[first] {
					second = dominators[second]
				}
			}
			return first
		}
		var changed = true
		while changed {
			changed = false
			for node in postorder.reversed() where node != 0 {
				var newDominator = -1
				for predecessor in predecessors[node] where dominators[predecessor] >= 0 {
					newDominator = newDominator < 0 ? predecessor : intersect(predecessor, newDominator)
				}
				if newDominator != dominators[node] {
					dominators[node] = newDominator
					changed = true
				}
			}
		}
		return dominators
	}

	/// The family a call builds its callee in, given the function its edge `opens` and its caller's family: a body inside a
	/// `@Sendable` function is in the `@Sendable` family, and so is every body beneath it.
	/// The family a call at an edge builds its callee in, given the caller's: its own family in a mock, and in a seam's
	/// tree where a hole is beneath the callee along every edge, fills included (`casesBeneath`); the root's `.plain`
	/// everywhere else.
	static func familyOfCall(
		forMockGeneration: Bool,
		holesArePlaces: Bool,
		casesBeneath: BitRows,
		edgeTargets: [Int32],
		edgeOpens: [TypeFactsFunctionOpened],
	) -> (_ edge: Int, _ callerFamily: VariantFamily) -> VariantFamily {
		if forMockGeneration {
			{ edge, callerFamily in familyOfCall(opening: edgeOpens[edge], callerFamily: callerFamily) }
		} else if holesArePlaces {
			{ edge, callerFamily in casesBeneath.contains(0, inRow: Int(edgeTargets[edge])) ? familyOfCall(opening: edgeOpens[edge], callerFamily: callerFamily) : .plain }
		} else {
			{ _, callerFamily in callerFamily }
		}
	}

	/// Per variant, whether a call builds its body inside a `@Sendable` function: the mark a body shared by calls inside
	/// and outside one carries, folded over every call into it, so that its function is `@Sendable` once any call needs
	/// it. A call opens such a function by `familyOfCall(opening:callerFamily:)`'s rule, and a call from a marked body
	/// hands the mark on. Where a world keys a body by family (a mock's, and a seam's that holds a hole), the mark is its
	/// family, except in a group below; elsewhere it is the one fact that tells a body's places inside and outside the
	/// function apart.
	///
	/// `oneFunctionGroups` are the variants one function serves: a body and its twins of one key, the `Sendable`
	/// wrapper's and the constant's (the lead's ruling for one `@Sendable` function), which share the mark, of any
	/// family.
	///
	/// A member a loop makes again (`TypeFactsVariants.madeAgainCallees(of:)`) needs no fold of its own: its call names the
	/// variant its maker's parent calls at an edge (oracle B, check 32), which that edge marks wherever the maker is marked,
	/// since a loop's members are all plain or all `Sendable` (a mixed loop is rejected), and a twin group's `Sendable`
	/// twin requires its type to be `Sendable`, which a plain loop member, holding a plain builder, is not. Check 34 holds
	/// every made-again call to it.
	static func sendableMarks(of variants: TypeFactsVariants, graph: OrderedGraph<TypeFactsDeclaration>, edgeOpens: [TypeFactsFunctionOpened], oneFunctionGroups: [[Int]], initiallyMarked: [Int] = []) -> [Bool] {
		var marks = [Bool](repeating: false, count: variants.count)
		for variant in initiallyMarked {
			marks[variant] = true
		}
		var groupOfVariant = [Int](repeating: -1, count: variants.count)
		for (group, members) in oneFunctionGroups.enumerated() {
			for member in members {
				groupOfVariant[member] = group
			}
		}
		// Each variant is visited once in order and again only when a call newly marks it: a call that closes a cycle
		// reaches a variant made before its caller.
		var worklist = Array((0..<variants.count).reversed())
		while let variant = worklist.popLast() {
			if marks[variant], groupOfVariant[variant] >= 0 {
				for member in oneFunctionGroups[groupOfVariant[variant]] where !marks[member] {
					marks[member] = true
					worklist.append(member)
				}
			}
			let callerFamily: VariantFamily = marks[variant] ? .sendable : .plain
			let edgeOffset = graph.edgeOffset(of: Int(variants.node(of: variant)))
			for (edgeIndex, callee) in variants.callees(of: variant).enumerated() where !marks[Int(callee)] && familyOfCall(opening: edgeOpens[edgeOffset + edgeIndex], callerFamily: callerFamily) == .sendable {
				marks[Int(callee)] = true
				worklist.append(Int(callee))
			}
		}
		return marks
	}

	/// Per variant, whether a call that closes a cycle on it makes its function `@Sendable`. That happens when the call is
	/// made inside a `@Sendable` function the variant's own function does not enclose, which then captures it, or when the
	/// call hands it to a `Sendable` wrapper of its own (`ScopeGenerator`'s `cycleClosedOnDeclarationsReferencedFromSendableFunction`).
	/// A variant whose own call opens such a function is marked only where a closing call also makes it so: what
	/// `sendableMarks(of:graph:edgeOpens:oneFunctionGroups:)` folds over every call, this folds over closing calls alone.
	///
	/// A walk from the root, depth first in edge order, as the tree is built, finds the closing calls as the tree does: a
	/// call of a node whose cycle identity (`cycleIDs`) a variant on the walk's stack has closes on the innermost such
	/// variant, its own node or its twin, whatever the call's own variant, which the facts may key apart. The call marks
	/// that variant where a function between the two, or the call's own wrapper, is `@Sendable`. A variant met again on
	/// another path is not walked again: its subtree's closings that leave it, each cycle identity once with whether a
	/// `@Sendable` function inside the subtree lies on the way (`Escape`), are resolved against the new path's stack, so
	/// no path's answer is the first met. Where the new path holds no variant of an identity, the tree builds that node
	/// there rather than closing on it, which a shared variant cannot say: the closing is dropped, and where some call opens
	/// a `@Sendable` function, without which nothing is marked on any path, the fold says so (`dropsClosingOfVariantMetAgain`),
	/// so that the world is refused rather than marked short. The other way
	/// round, a variant the first walk built beneath the shared one, first of its identity there, is a closing call on
	/// a path whose stack holds that identity: each such identity on the stack is found in the first walk's preorder
	/// interval of the shared variant, so a meeting again costs the stack's depth times a binary search, a known cost
	/// beyond linear in a deep tangle, which the growth row counts.
	///
	/// Every variant of a group one function serves (`oneFunctionGroups`) shares the mark, and the walk runs again while
	/// a walk or a group adds one, since a newly marked body is a `@Sendable` function for the closings beneath it. Marks only grow, so
	/// the walks end. Each walk visits every call once, and each body hands up its closings that leave it, at most one
	/// per cycle identity on the stack above it, as the tree's `cycleClosedOnDeclarations` sets do.
	static func closingCallSendableMarks(of variants: TypeFactsVariants, graph: OrderedGraph<TypeFactsDeclaration>, edgeOpens: [TypeFactsFunctionOpened], cycleIDs: [CycleID], oneFunctionGroups: [[Int]]) -> (marks: [Bool], dropsClosingOfVariantMetAgain: Bool) {
		var marks = [Bool](repeating: false, count: variants.count)
		guard variants.count >= 1 else { return (marks, false) }
		// A closing is marked only beneath a call that opens a `@Sendable` function, and a dropped closing counts only where
		// one does, so a world whose every edge opens none marks nothing, with none of the walks below.
		guard edgeOpens.contains(where: { familyOfCall(opening: $0, callerFamily: .plain) == .sendable }) else { return (marks, false) }
		var dropsClosingOfVariantMetAgain = false
		// Without a `@Sendable` function no closing marks anything, in the tree or here, so a dropped closing changes nothing.
		var someCallOpensSendableFunction = false
		let identityCount = Int(cycleIDs.max() ?? -1) + 1
		/// A closing in a body's subtree that leaves the body: the depth of the variant it closes on, and the depth of the
		/// deepest `@Sendable` function at or above the closing call, its own wrapper counted.
		struct Closing {
			var closedOnDepth: Int
			var sendableDepth: Int
		}
		/// A finished body's closing that leaves it: whether a `@Sendable` function in the body's subtree, the body's own
		/// counted, lies between the body's top and the call.
		struct Escape {
			let identity: Int
			let passesSendableFunction: Bool
		}
		// Walks again while a walk or a group adds a mark (see above).
		var marksBeforeWalk: [Bool]
		repeat {
			marksBeforeWalk = marks
			var state = [UInt8](repeating: 0, count: variants.count)
			var escapesByVariant = [[Escape]](repeating: [], count: variants.count)
			// The innermost variant on the stack of each cycle identity, by depth, and for each depth the one it hides.
			var innermostDepthByIdentity = [Int](repeating: -1, count: identityCount)
			struct Frame {
				let variant: Int
				let identity: Int
				let hiddenDepth: Int
				/// The depth of the deepest `@Sendable` function at or above this body: its own where its call opens one or a
				/// closing call marked it, -1 for none.
				let sendableDepth: Int
				var nextEdge = 0
				var closingsByIdentity = [Int: Closing]()
			}
			var frames = [Frame]()
			// Of each variant's first walk: its place in preorder and the last preorder index in its subtree, its depth,
			// the depth of the innermost variant of its identity above it, and the depth of the deepest `@Sendable`
			// function its call is made in, its own wrapper counted. Each identity's variants in preorder.
			var preorder = [Int](repeating: 0, count: variants.count)
			var lastPreorderInSubtree = [Int](repeating: 0, count: variants.count)
			var firstDepth = [Int](repeating: 0, count: variants.count)
			var hiddenDepthAtPush = [Int](repeating: 0, count: variants.count)
			var callSendableDepth = [Int](repeating: 0, count: variants.count)
			var pushedByIdentity = [[Int]](repeating: [], count: identityCount)
			var nextPreorder = 0
			func identity(of variant: Int) -> Int {
				Int(cycleIDs[Int(variants.node(of: variant))])
			}
			func push(_ variant: Int, opensSendableFunction: Bool) {
				state[variant] = 1
				let depth = frames.count
				let identity = identity(of: variant)
				preorder[variant] = nextPreorder
				nextPreorder += 1
				firstDepth[variant] = depth
				hiddenDepthAtPush[variant] = innermostDepthByIdentity[identity]
				callSendableDepth[variant] = opensSendableFunction ? depth : frames.last?.sendableDepth ?? -1
				pushedByIdentity[identity].append(variant)
				frames.append(Frame(
					variant: variant,
					identity: identity,
					hiddenDepth: innermostDepthByIdentity[identity],
					sendableDepth: opensSendableFunction || marks[variant] ? depth : frames.last?.sendableDepth ?? -1,
				))
				innermostDepthByIdentity[identity] = depth
			}
			/// Records, in the top body, a closing on the variant at `closedOnDepth` from a call whose deepest `@Sendable`
			/// function is at `sendableDepth`, marking that variant where the function is beneath it.
			func close(on closedOnDepth: Int, sendableDepth: Int) {
				if sendableDepth > closedOnDepth {
					marks[frames[closedOnDepth].variant] = true
				}
				let identity = frames[closedOnDepth].identity
				let top = frames.count - 1
				if let closing = frames[top].closingsByIdentity[identity] {
					frames[top].closingsByIdentity[identity]?.sendableDepth = max(closing.sendableDepth, sendableDepth)
				} else {
					frames[top].closingsByIdentity[identity] = Closing(closedOnDepth: closedOnDepth, sendableDepth: sendableDepth)
				}
			}
			push(0, opensSendableFunction: false)
			while let frame = frames.last {
				let callees = variants.callees(of: frame.variant)
				if frame.nextEdge < callees.count {
					frames[frames.count - 1].nextEdge += 1
					let callee = Int(callees[callees.startIndex + frame.nextEdge])
					let opens = familyOfCall(opening: edgeOpens[graph.edgeOffset(of: Int(variants.node(of: frame.variant))) + frame.nextEdge], callerFamily: .plain) == .sendable
					someCallOpensSendableFunction = someCallOpensSendableFunction || opens
					let calleeDepth = frames.count
					let closedOnDepth = innermostDepthByIdentity[identity(of: callee)]
					if closedOnDepth >= 0 {
						close(on: closedOnDepth, sendableDepth: opens ? calleeDepth : frame.sendableDepth)
					} else if state[callee] == 0 {
						push(callee, opensSendableFunction: opens)
					} else {
						// Met again: its subtree's closings that leave it close on this path's stack.
						let calleeSendableDepth = opens || marks[callee] ? calleeDepth : frame.sendableDepth
						// An escape whose identity this path's stack lacks builds its node again here (the drop above).
						if escapesByVariant[callee].contains(where: { innermostDepthByIdentity[$0.identity] < 0 }) {
							dropsClosingOfVariantMetAgain = true
						}
						for escape in escapesByVariant[callee] where innermostDepthByIdentity[escape.identity] >= 0 {
							close(on: innermostDepthByIdentity[escape.identity], sendableDepth: escape.passesSendableFunction ? calleeDepth : calleeSendableDepth)
						}
						// A variant its first walk built beneath it, first of its identity there, closes instead on this
						// path's innermost variant of that identity.
						for (depth, frame) in frames.enumerated() where innermostDepthByIdentity[frame.identity] == depth {
							let pushed = pushedByIdentity[frame.identity]
							var low = 0
							var high = pushed.count
							while low < high {
								let middle = (low + high) / 2
								if preorder[pushed[middle]] < preorder[callee] {
									low = middle + 1
								} else {
									high = middle
								}
							}
							var reaches = false
							var passesSendableFunction = false
							for builtBeneath in pushed[low...] {
								guard preorder[builtBeneath] <= lastPreorderInSubtree[callee] else { break }
								guard hiddenDepthAtPush[builtBeneath] < firstDepth[callee] else { continue }
								reaches = true
								passesSendableFunction = passesSendableFunction || callSendableDepth[builtBeneath] >= firstDepth[callee]
							}
							if reaches {
								close(on: depth, sendableDepth: passesSendableFunction ? calleeDepth : calleeSendableDepth)
							}
						}
					}
					continue
				}
				let finished = frames.removeLast()
				let depth = frames.count
				state[finished.variant] = 2
				lastPreorderInSubtree[finished.variant] = nextPreorder - 1
				innermostDepthByIdentity[finished.identity] = finished.hiddenDepth
				// In identity order, so the escapes a body is met again with never follow a dictionary's order.
				for identity in finished.closingsByIdentity.keys.sorted() {
					guard let closing = finished.closingsByIdentity[identity], closing.closedOnDepth < depth else { continue }
					escapesByVariant[finished.variant].append(Escape(identity: identity, passesSendableFunction: closing.sendableDepth >= depth))
					if let parent = frames.indices.last {
						if let existing = frames[parent].closingsByIdentity[identity] {
							frames[parent].closingsByIdentity[identity]?.sendableDepth = max(existing.sendableDepth, closing.sendableDepth)
						} else {
							frames[parent].closingsByIdentity[identity] = closing
						}
					}
				}
			}
			for members in oneFunctionGroups where members.contains(where: { marks[$0] }) {
				for member in members {
					marks[member] = true
				}
			}
		} while marks != marksBeforeWalk
		return (marks, dropsClosingOfVariantMetAgain && someCallOpensSendableFunction)
	}

	/// The variants of twin declarations, one cycle identity's, that read the same values from above and share a key,
	/// each group of two or more in variant order, where a twin of the identity is on a cycle, as one that closes it on
	/// the other is: one function serves each group, in a mock's world as in production's (mocks behave like
	/// production), so the group ignores family. Twins of an identity no cycle runs through are siblings built apart, a
	/// function each.
	static func twinGroups(of variants: TypeFactsVariants, cycleIDs: [CycleID], twins: [Int32], isOnCycle: (Int) -> Bool, readRow: (_ node: Int) -> ArraySlice<Int32>) -> [[Int]] {
		var identitiesOnCycles = Set<CycleID>()
		for (node, identity) in cycleIDs.enumerated() where twins[node] >= 0 && isOnCycle(node) {
			identitiesOnCycles.insert(identity)
		}
		var groupByBody = [TwinBody: Int]()
		var groups = [[Int]]()
		for variant in 0..<variants.count where identitiesOnCycles.contains(cycleIDs[Int(variants.node(of: variant))]) {
			let node = Int(variants.node(of: variant))
			let body = TwinBody(identity: cycleIDs[node], reads: Array(readRow(node)), keys: Array(variants.keys(of: variant)))
			if let group = groupByBody[body] {
				groups[group].append(variant)
			} else {
				groupByBody[body] = groups.count
				groups.append([variant])
			}
		}
		return groups.filter { $0.count > 1 }
	}

	/// A body twin declarations share: their cycle identity, the values they read from above, and the variant's key.
	/// A key is positional over its node's reads, so two twins' keys mean the same only over the same reads. Twins of
	/// one identity whose reads differ may be a shape SafeDI cannot build; the reads keep such twins apart rather than
	/// let equal positions merge bodies that differ.
	private struct TwinBody: Hashable {
		let identity: CycleID
		let reads: [Int32]
		let keys: [Int32]
	}

	static func familyOfCall(opening opens: TypeFactsFunctionOpened, callerFamily: VariantFamily) -> VariantFamily {
		switch opens {
		case .sendableInstantiatorBuilder, .sendableLazyWrapper, .otherSendableFunction:
			.sendable
		case .none, .instantiatorBuilder:
			callerFamily
		}
	}

	static func opens(_ node: TypeFactsDeclaration) -> TypeFactsFunctionOpened {
		guard node.key.leaf == .none, let property = node.property else { return .none }
		switch property.propertyType {
		case .constant:
			return .none
		case .instantiator, .erasedInstantiator:
			return .instantiatorBuilder
		case .sendableInstantiator, .sendableErasedInstantiator:
			return .sendableInstantiatorBuilder
		case .lazilyInstantiated:
			// A plain wrapper's closure is no `@Sendable` function, the only kind the outcomes fold reads, and it may capture.
			return .none
		case .sendableLazilyInstantiated:
			return .sendableLazyWrapper
		}
	}

	/// The facts of every property the world holds, interning the forms they name, each of which gets facts too:
	/// `existing`'s, then those of each property interned since.
	/// Without `comparesForms`, each property's runs of forms are empty, since nothing compares them.
	private static func propertyFacts(of ids: inout TypeFactsWorldIDs, extending existing: TypeFactsPropertyFacts, comparesForms: Bool) -> TypeFactsPropertyFacts {
		var labelIDs = existing.labels
		var unwrapped = existing.unwrapped
		var isOptional = existing.isOptional
		var instances = existing.instances
		var isBuilder = existing.isBuilder
		// The last offset ends the last run, and the runs go on past it.
		var formsReadOffsets = existing.formsReadOffsets
		formsReadOffsets.removeLast()
		var formsRead = existing.formsRead
		var formsProvidedOffsets = existing.formsProvidedOffsets
		formsProvidedOffsets.removeLast()
		var formsProvided = existing.formsProvided
		var index = existing.labels.count
		while index < ids.properties.values.count {
			let property = ids.properties.values[index]
			isOptional.append(property.typeDescription.isOptional)
			isBuilder.append(ScopeGenerator.isBuilder(property))
			labelIDs.append(ids.id(ofLabel: property.label))
			unwrapped.append(ids.id(of: property.asUnwrappedProperty))
			instances.append(property.asLazilyInstantiatedInstanceProperty.map { ids.id(of: $0) } ?? -1)
			formsReadOffsets.append(Int32(formsRead.count))
			formsProvidedOffsets.append(Int32(formsProvided.count))
			if comparesForms {
				for form in property.formsReadByOnlyIfAvailableReceive {
					formsRead.append(ids.id(of: form))
				}
				for form in CycleParameter.forms(providedBy: property).sorted() {
					formsProvided.append(ids.id(of: form))
				}
			}
			index += 1
		}
		formsReadOffsets.append(Int32(formsRead.count))
		formsProvidedOffsets.append(Int32(formsProvided.count))
		return TypeFactsPropertyFacts(
			labels: labelIDs,
			unwrapped: unwrapped,
			isOptional: isOptional,
			instances: instances,
			isBuilder: isBuilder,
			formsReadOffsets: formsReadOffsets,
			formsRead: formsRead,
			formsProvidedOffsets: formsProvidedOffsets,
			formsProvided: formsProvided,
		)
	}

	/// The reads a declaration makes itself: the label of the property it is built as, whose nearest declaration its
	/// build adds forms being built to; each label its type receives, and, for a receive only if available, whether it is
	/// handed a value, and in a mock's world what the mock root pins of it; and the label an alias is fulfilled by, unless
	/// the type instantiates or forwards a property of that label, which the alias then renames; and, for a call that passes
	/// fills, each label the fills' trees receive, whose declaration the call hands them. A leaf reads nothing of its own:
	/// its scope's own dependencies read for it.
	private static func ownReads(of node: TypeFactsDeclaration, forMockGeneration: Bool, ids: inout TypeFactsWorldIDs, recordFacts: (ConstructionScope) -> TypeFactsRecordFacts, formsReadOnlyIfAvailable: inout [OnlyIfAvailableForm]) -> [Read] {
		var reads = [Read]()
		switch node.key.leaf {
		case .none:
			break
		case .alias:
			// An alias is bound to the nearest declaration of its fulfilling label, whose form decides its text (`x` or
			// `x.instance`), so it reads that label: a required alias on the alias channel, keyed by the answer's form; one
			// only if available as a receive of it does, keyed by rule 1.
			if let fulfillingProperty = node.aliasFulfillingProperty {
				let label = ids.labelID(of: fulfillingProperty)
				if node.isOnlyIfAvailableAlias {
					appendReceiveReads(of: label, onlyIfAvailable: true, forMockGeneration: forMockGeneration, to: &reads)
					formsReadOnlyIfAvailable.append(OnlyIfAvailableForm(label: label, kind: fulfillingProperty.asUnwrappedProperty.propertyType))
				} else {
					reads.append(Read(.alias, label: label))
				}
			}
			return reads
		case .hole:
			return reads
		}
		let record = node.scope
		let recordFacts = recordFacts(record)
		if let property = node.propertyID {
			reads.append(Read(.value, label: ids.labelID(of: property)))
		}
		for (index, dependency) in record.instantiable.dependencies.enumerated() {
			switch dependency.source {
			case .instantiated, .forwarded:
				break
			case let .received(onlyIfAvailable):
				let label = ids.labelID(of: dependency.property)
				appendReceiveReads(of: label, onlyIfAvailable: onlyIfAvailable, forMockGeneration: forMockGeneration, to: &reads)
				if onlyIfAvailable {
					formsReadOnlyIfAvailable.append(OnlyIfAvailableForm(label: label, kind: dependency.property.asUnwrappedProperty.propertyType))
				}
			case let .aliased(fulfillingProperty, _, onlyIfAvailable):
				if !recordFacts.aliasFulfillingLabelIsCreated[index] {
					let label = ids.labelID(of: fulfillingProperty)
					appendReceiveReads(of: label, onlyIfAvailable: onlyIfAvailable, forMockGeneration: forMockGeneration, to: &reads)
					// A required alias that keeps its label reads it on the alias channel from its leaf, which this scope's own
					// binding of the label hides from above; the scope reads it for the leaf, so its answer reaches it.
					if !onlyIfAvailable, fulfillingProperty.label == dependency.property.label {
						reads.append(Read(.alias, label: label))
					}
					if onlyIfAvailable {
						formsReadOnlyIfAvailable.append(OnlyIfAvailableForm(label: label, kind: fulfillingProperty.asUnwrappedProperty.propertyType))
					}
				}
			}
		}
		// A call that passes fills hands each the caller's declaration of what the fill's tree receives, in the form the
		// fill takes (`Scope.callerArgument`), which it reads as a receive only if available reads it.
		if !record.holeArguments.isEmpty {
			for property in Set(record.fillReceivedProperties.values.joined()).sorted() {
				let label = ids.id(ofLabel: property.label)
				reads.append(Read(.optionalValue, label: label))
				reads.append(Read(.optional, label: label))
				formsReadOnlyIfAvailable.append(OnlyIfAvailableForm(label: label, kind: property.asUnwrappedProperty.propertyType))
			}
		}
		return reads
	}

	/// A required receive reads the nearest declaration of its label; one only if available reads it as `optionalValue`,
	/// and whether it is handed a value or `nil`, both of which key by rule 1.
	private static func appendReceiveReads(of label: Int32, onlyIfAvailable: Bool, forMockGeneration: Bool, to reads: inout [Read]) {
		guard onlyIfAvailable else {
			reads.append(Read(.value, label: label))
			return
		}
		reads.append(Read(.optionalValue, label: label))
		reads.append(Read(.optional, label: label))
		// A mock's receive only if available also reads what the mock root pins of the label, which no edge answers: the pin
		// is per place (`TypeFactsMockRootPins.receivesPassedNil(alongPath:)`), never a variant's key.
		if forMockGeneration {
			reads.append(Read(.mock, label: label))
		}
	}
}

/// Why the fill channel does not model a fill yet, so that the answers of its tree stay owed
/// (`TypeFactsOwedFacts.fillBeingBuilt`): the first that applies, in this order. Each is counted by its name.
enum TypeFactsFillRefusal: String, CaseIterable, Sendable {
	/// A mock root's world, whose fills bind what the mock root binds too.
	case mockWorld
	/// A scope of the fill's tree builds a property and type of the path the fill is built beneath: it closes a cycle on
	/// the path of the seam it fills, and builds what the place it closes on builds.
	case closer
	/// The place is built again where a cycle re-enters a scope on its path, or a call inside the fill re-enters it: what
	/// the fill reads there is handed by the cycle.
	case cycleReentry
}

/// A seam call or a call of another module's public mock that passes fills, as the graph's build reads it to find what
/// each fill binds from its site's scope struct (`ScopeGenerator.structBindings(ofFillOf:passedByPublicMockCall:labelsSomeInnerRouteLacks:handedMemoByLabel:)`).
/// Held only while the graph is built.
struct FillsOfCall {
	init(scope: ConstructionScope, fillEdges: [(edge: Int32, hole: SeamSignature.Hole)]) {
		self.scope = scope
		self.fillEdges = fillEdges
		isPublicMockCall = scope.publicMockCall != nil
		calledBuilders = scope.calledBuilders
		caseFieldsByCaseKey = scope.caseFieldsByCaseKey
		labelsSomeInnerRouteLacksBySite = scope.labelsSomeInnerRouteLacksBySite
	}

	/// What each fill edge's fill binds from its site's scope struct, and the memo it takes of each label some route hands
	/// it one of, by the edge's position: `receivedByFillTarget` gives what the subtree of an edge's target reads from above
	/// it, along the edges that are no fills.
	///
	/// Where some route hands a fill a memo, the fill binds the memo's forms of its label in place of the place's field
	/// (`ScopeGenerator.FillDispatcher.memosHanded(toFills:ofPublicMockCall:labelsReadOnlyAsPlaceField:readingSendableWrapper:among:)`,
	/// the tree's own rule, over the call's dispatchers, which the tree's rule declares from the call's builders and
	/// filled places; only their names, which no memo reads, come from an allocator of their own). The tree finds two
	/// inputs of that rule on the pass before, and here the fill's target's reads answer each, the rule run again with what
	/// they find: the labels a fill's tree reads only as the place's field, of which it hands no memo
	/// (`ScopeGenerator.FillDispatcher.readsOnlyAsPlaceField(_:placeFields:reads:carriedBySites:)`), and then the
	/// `SendableLazilyInstantiated` its tree reads beside a label it is handed a memo of, which decides only that memo's
	/// deferral (`ScopeGenerator.FillDispatcher.sendableWrapperReads(ofLabelsHandedAsMemo:labelsReadOnlyAsPlaceField:among:)`),
	/// so it hides nothing but tells which wrapper's memo the fill takes. Three inputs of the tree's are not a record's,
	/// and stay at what they are for a call outside a fill in a tree that is no seam's: the dispatchers enclosing calls
	/// declare (none), the scope values a seam's tree hands its fills (`SeamHoles.innerScope(at:innerKey:)`, none), and the
	/// fields the sites inside a fill carry (none). Each rule runs over the call's dispatchers at most three times, and each
	/// fill edge's received row is read once.
	///
	/// A call of another module's public mock hands its fills no memo, so each fill binds what its place's fields give it,
	/// which the call's record decides alone: `publicMockCallFillStructBindings`, made once per record for the module
	/// (`TypeFactsRecordFacts.publicMockCallFillStructBindings`), in the order of the call's fill arguments, which is the
	/// order of its fill edges.
	func structBindings(receivedByFillTarget: (_ edge: Int32) -> Set<Property>, publicMockCallFillStructBindings: [ScopeGenerator.FillStructBindings]) -> (bindingsByEdge: [Int32: ScopeGenerator.FillStructBindings], handedMemoByLabelByEdge: [Int32: [String: ScopeGenerator.FillDispatcher.HandedMemo]]) {
		guard !isPublicMockCall else {
			var bindingsByEdge = [Int32: ScopeGenerator.FillStructBindings]()
			for ((edge, _), bindings) in zip(fillEdges, publicMockCallFillStructBindings) {
				bindingsByEdge[edge] = bindings
			}
			return (bindingsByEdge, [:])
		}
		var handedMemosByKey = [String: ScopeGenerator.FillDispatcher.HandedMemos]()
		var emittedFills = [(fill: ScopeGenerator.FillDispatcher.EmittedFill, edge: Int32, placeFields: [SeamSignature.Hole.Field])]()
		// The labels the one fill of each case nested by type reads of the caller's scope on a route no level of which
		// holds them (`ScopeGenerator.CaseFields.callerReadLabels`), which hide nothing above the call on any route.
		var callerReadLabelsByCaseKey = [String: Set<String>]()
		if let calledBuilders {
			// Every place of a case nested by type is filled by one fill, the first place's, which takes every field any
			// place of the case carries (`ScopeGenerator.caseFields(of:)`).
			var placesByCaseKey = [String: [SeamSignature.Hole]]()
			for (_, hole) in fillEdges where hole.enumPlace != nil {
				placesByCaseKey[ScopeGenerator.fillCaseKey(of: hole), default: []].append(hole)
			}
			var emittedCaseKeys = Set<String>()
			for (edge, hole) in fillEdges {
				let caseKey = ScopeGenerator.fillCaseKey(of: hole)
				guard hole.enumPlace == nil || emittedCaseKeys.insert(caseKey).inserted else { continue }
				let places = placesByCaseKey[caseKey] ?? [hole]
				var fields = hole.fields
				if hole.enumPlace != nil {
					// The tree's rule, read over every route to the case, which one fill edge of a type reached on two
					// routes does not show: the call's record found it for each case of its fill edges, which are its fills.
					let caseFields = caseFieldsByCaseKey[caseKey, default: ScopeGenerator.CaseFields()]
					fields = caseFields.fields
					callerReadLabelsByCaseKey[caseKey] = caseFields.callerReadLabels
				}
				emittedFills.append((ScopeGenerator.FillDispatcher.EmittedFill(key: ScopeGenerator.fillKey(of: hole), hole: hole, fields: fields), edge, places.flatMap(\.fields)))
			}
			var names = GeneratedNameAllocator(reserving: [])
			let dispatchers = ScopeGenerator.FillDispatcher.dispatchers(
				of: calledBuilders,
				filledSites: Set(fillEdges.map(\.hole.site)),
				enclosingDispatchers: [:],
				fillNames: [:],
				names: &names,
			)
			func memosHanded(leavingOut labelsReadOnlyAsPlaceField: [String: Set<String>], readingSendableWrapper: [String: [String: Property]]) -> [String: ScopeGenerator.FillDispatcher.HandedMemos] {
				ScopeGenerator.FillDispatcher.memosHanded(toFills: emittedFills.map(\.fill), ofPublicMockCall: false, labelsReadOnlyAsPlaceField: labelsReadOnlyAsPlaceField, readingSendableWrapper: readingSendableWrapper, among: dispatchers)
			}
			handedMemosByKey = memosHanded(leavingOut: [:], readingSendableWrapper: [:])
			// What each fill's target reads from above, found once for a fill some route hands a memo.
			var receivedByEdge = [Int32: Set<Property>]()
			var labelsReadOnlyAsPlaceField = [String: Set<String>]()
			for (fill, edge, placeFields) in emittedFills {
				guard let memoByLabel = handedMemosByKey[fill.key]?.memoByLabel, !memoByLabel.isEmpty else { continue }
				let received = receivedByFillTarget(edge)
				receivedByEdge[edge] = received
				for field in fill.fields {
					guard let memo = memoByLabel[field.property.label],
					      ScopeGenerator.FillDispatcher.readsOnlyAsPlaceField(field.handedAsMemo(memo), placeFields: placeFields, reads: { FillTreeReadFacts.reads($0, among: received) }, carriedBySites: [])
					else { continue }
					labelsReadOnlyAsPlaceField[fill.key, default: []].insert(field.property.label)
				}
			}
			if !labelsReadOnlyAsPlaceField.isEmpty {
				handedMemosByKey = memosHanded(leavingOut: labelsReadOnlyAsPlaceField, readingSendableWrapper: [:])
			}
			var readingSendableWrapper = [String: [String: Property]]()
			for (fill, edge, _) in emittedFills {
				guard let memoByLabel = handedMemosByKey[fill.key]?.memoByLabel, !memoByLabel.isEmpty, let received = receivedByEdge[edge] else { continue }
				let instancePropertyByLabel = ScopeGenerator.FillDispatcher.sendableWrapperReads(ofLabelsHandedAsMemo: Set(memoByLabel.keys), labelsReadOnlyAsPlaceField: labelsReadOnlyAsPlaceField[fill.key] ?? [], among: received)
				if !instancePropertyByLabel.isEmpty {
					readingSendableWrapper[fill.key] = instancePropertyByLabel
				}
			}
			if !readingSendableWrapper.isEmpty {
				handedMemosByKey = memosHanded(leavingOut: labelsReadOnlyAsPlaceField, readingSendableWrapper: readingSendableWrapper)
			}
		}
		var memoByLabelByEdge = [Int32: [String: ScopeGenerator.FillDispatcher.HandedMemo]]()
		for (fill, edge, _) in emittedFills {
			memoByLabelByEdge[edge] = handedMemosByKey[fill.key]?.memoByLabel
		}
		var bindingsByEdge = [Int32: ScopeGenerator.FillStructBindings]()
		for (edge, hole) in fillEdges {
			bindingsByEdge[edge] = ScopeGenerator.structBindings(
				ofFillOf: hole,
				passedByPublicMockCall: false,
				labelsSomeInnerRouteLacks: labelsSomeInnerRouteLacksBySite[hole.site, default: []],
				handedMemoByLabel: memoByLabelByEdge[edge] ?? [:],
				callerReadLabels: hole.enumPlace == nil ? [] : callerReadLabelsByCaseKey[ScopeGenerator.fillCaseKey(of: hole)] ?? [],
			)
		}
		return (bindingsByEdge, memoByLabelByEdge)
	}

	/// The call, whose record's facts hold what a public mock call's fills bind.
	let scope: ConstructionScope
	private let fillEdges: [(edge: Int32, hole: SeamSignature.Hole)]
	private let isPublicMockCall: Bool
	private let calledBuilders: CalledBuilders?
	/// See `ScopeRecord.caseFieldsByCaseKey`.
	private let caseFieldsByCaseKey: [String: ScopeGenerator.CaseFields]
	/// See `ScopeRecord.labelsSomeInnerRouteLacksBySite`.
	private let labelsSomeInnerRouteLacksBySite: [SeamSignature.Hole.Site: Set<String>]
}

/// The facts only a world that holds a cycle has: a declaration on a cycle, or one with a twin, a value and a lazily
/// instantiated wrapper of one label and type that close on each other (`TypeFactsGraph.twins`). Only
/// `TypeFactsGraph.init` makes one, and only for such a world (`TypeFactsGraph.cycleFacts`), and every fact no world
/// without a cycle can need takes it: the order of a function's parameters (`parameterOrder(of:in:)`), a variant's
/// parameters (`parameters(of:arrivals:in:)`), and the parameters of the functions lazy cycles close on
/// (`cycleFunctionParameters(in:)`). So a caller cannot compute them for a world without a cycle, whatever it forgets
/// to check, and such a world pays nothing for them. Holds one column per node, for as long as the world lives.
struct TypeFactsCycleFacts: Sendable {
	/// For each node, the node the walk that orders a function's parameters (`parameterOrder(of:in:)`) visits in its
	/// place: the node itself, or, for a node that reaches no cycle, receives nothing from above
	/// (`ownParameterOrderLabels(of:)` is empty) and has one child, that child's target. The nodes passed over add no
	/// label, reach the target by their one edge, which is no call, and are never the target of a call (a call targets a
	/// node on a cycle), so the walk meets the labels it met before in the same order, and a chain of screens leading to
	/// one receive is crossed in one step rather than once for each declaration whose order is asked. Empty where only
	/// twins close on each other and no node is on a cycle, where every node is its own target.
	let orderWalkTargets: [Int32]
	/// For each node, the group of nodes whose functions can close on one another: its component joined with its twins'
	/// components, named by the least of them, or -1 for a node neither on a cycle nor a twin. The one cycle fold
	/// (`cycleFunctionParameters(in:)`) and every reader that asks where a cycle can close read it.
	let cycleGroups: [Int32]

	/// The facts of a world over `graph`, or `nil` where no node is on a cycle and none has a twin.
	fileprivate init?(graph: OrderedGraph<TypeFactsDeclaration>, twins: [Int32]) {
		guard (0..<graph.nodes.count).contains(where: graph.isOnCycle) || twins.contains(where: { $0 >= 0 }) else { return nil }
		orderWalkTargets = TypeFactsGraph.orderWalkTargets(of: graph)
		var groupOfComponent = [Int32: Int32]()
		func group(ofComponent component: Int32) -> Int32 {
			var group = component
			while let next = groupOfComponent[group] {
				group = next
			}
			return group
		}
		for node in graph.nodes.indices where twins[node] >= 0 {
			let ownGroup = group(ofComponent: graph.componentByNode[node])
			let twinGroup = group(ofComponent: graph.componentByNode[Int(twins[node])])
			if ownGroup != twinGroup {
				groupOfComponent[max(ownGroup, twinGroup)] = min(ownGroup, twinGroup)
			}
		}
		cycleGroups = graph.nodes.indices.map { node in
			graph.isOnCycle(node) || twins[node] >= 0 ? group(ofComponent: graph.componentByNode[node]) : -1
		}
	}
}

/// The one walk of a world's declarations from its root, before any fact is folded: the ordered graph of every declaration
/// the root builds (a child its record instantiates, an alias or a hole it declares, a fill a call passes), and what the
/// world reads of each edge as the walk asks for it. A caller asks its cycle shape (`cycleShape`) before it decides to
/// build the world, and hands it to the world and to the root's imports (`TypeFactsImports(walk:)`), so neither walks the
/// declarations again. It holds the graph and the edges' entries until its last taker drops it.
struct TypeFactsWalk {
	init(root: ConstructionScope) {
		var recordFacts = TypeFactsRecordFacts.ByRecord()
		self.init(root: root, recordFacts: &recordFacts)
	}

	/// The walk from `root`, whose calls' dispatchers are read from, and made into, `recordFacts`.
	init(root: ConstructionScope, recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		self.init(roots: [TypeFactsDeclaration(scope: root, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false)], frontierRows: { _ in nil }, recordFacts: &recordFacts)
	}

	/// The walk from each of `roots` in order; a declaration `frontierRows` gives rows of is a leaf of it. The dispatchers
	/// of each call it reaches are read from, and made into, `recordFacts`.
	init(roots: [TypeFactsDeclaration], frontierRows: (TypeFactsDeclaration) -> TypeFactsGraph.FrontierRows?, recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		// Building the graph is an edge: it reads each record's properties and labels once per node, and interns them. The
		// walk asks for a node's edges once, when it first reaches the node, so in node order, and each edge's entry among
		// its scope's properties to generate, or among its fills, is appended in edge order.
		var edgeEntries = [Int32]()
		var edgeIsFill = [Bool]()
		var fillHoles = [(edge: Int32, hole: SeamSignature.Hole)]()
		// Each call that passes fills, with what the memos it hands them read (`FillsOfCall`).
		var fillsOfCalls = [FillsOfCall]()
		// Each call that passes fills, with the fills and dispatchers that decide which are `@Sendable`
		// (`TypeFactsFillSendability`), their keys by dense IDs.
		var sendabilityCalls = [TypeFactsFillSendability.Call]()
		var fillKeys = TypeFactsInterner<String>()
		// Each node's frontier rows, from the one call of `frontierRows` per node, in node order.
		var frontiers = [TypeFactsGraph.FrontierRows?]()
		// The walk asks for a node's edges once, in node order, so this counts the nodes.
		var nodeIndex: Int32 = -1
		let graph = OrderedGraph(roots: roots) { declaration in
			nodeIndex += 1
			let frontier = frontierRows(declaration)
			frontiers.append(frontier)
			guard frontier == nil else { return [] }
			let edges = declaration.edges
			var fillEdges = [(edge: Int32, hole: SeamSignature.Hole)]()
			for edge in edges {
				if let filledHole = edge.filledHole {
					fillEdges.append((Int32(edgeEntries.count), filledHole))
				}
				edgeEntries.append(edge.entry)
				edgeIsFill.append(edge.filledHole != nil)
			}
			if !fillEdges.isEmpty {
				fillHoles += fillEdges
				fillsOfCalls.append(FillsOfCall(scope: declaration.scope, fillEdges: fillEdges))
				sendabilityCalls.append(TypeFactsGraph.sendabilityCall(at: nodeIndex, fillEdges: fillEdges, dispatchers: recordFacts.fillSendabilityDispatchers(of: declaration.scope), keys: &fillKeys))
			}
			return edges.map(\.target)
		}
		self.graph = graph
		self.edgeEntries = edgeEntries
		self.edgeIsFill = edgeIsFill
		self.fillHoles = fillHoles
		self.fillsOfCalls = fillsOfCalls
		self.sendabilityCalls = sendabilityCalls
		self.fillKeys = fillKeys
		self.frontiers = frontiers
	}

	/// What a world's cycles are, as the per-type plan of cycles reads them (`NodeRecords.cycleVariants`).
	enum CycleShape {
		/// No declaration of the world is on a cycle.
		case none
		/// Some declaration is on a cycle, and the walk never meets again a declaration it finished that is on a cycle or
		/// reaches one, so no member of a cycle is built two ways.
		case everyMemberBuiltOneWay
		/// The walk meets again a declaration it finished that is on a cycle or reaches one
		/// (`OrderedGraph.reentersFinishedNodeReachingCycle`): every world whose plan holds a cycle variant built two ways
		/// is one, and some that are not, which only cost the world being built.
		case memberMayBeBuiltTwoWays
	}

	var cycleShape: CycleShape {
		guard graph.nodes.indices.contains(where: graph.isOnCycle) else { return .none }
		return graph.reentersFinishedNodeReachingCycle ? .memberMayBeBuiltTwoWays : .everyMemberBuiltOneWay
	}

	/// Whether a declaration of the world reads a value only if one is available above it. A seam's own world whose cycle
	/// member may be built two ways keeps its tree where one does (`ownSeamRootLayout`); a root's world lays such a read out
	/// through the parameters of its variants' functions (`NodeRecords.twoWaysParameters(of:)`).
	var readsValueOnlyIfAvailable: Bool {
		graph.nodes.contains { Self.readsValueOnlyIfAvailable($0.scope) }
	}

	/// Whether `scope`'s type reads a value only if one is available above it.
	static func readsValueOnlyIfAvailable(_ scope: ConstructionScope) -> Bool {
		scope.instantiable.dependencies.contains { dependency in
			switch dependency.source {
			case let .received(onlyIfAvailable), let .aliased(_, _, onlyIfAvailable): onlyIfAvailable
			case .instantiated: dependency.isInstantiatedOnlyIfAvailable
			case .forwarded: false
			}
		}
	}

	let graph: OrderedGraph<TypeFactsDeclaration>
	/// Each edge's entry among its scope's properties to generate, or among its fills, in edge order.
	let edgeEntries: [Int32]
	let edgeIsFill: [Bool]
	let fillHoles: [(edge: Int32, hole: SeamSignature.Hole)]
	let fillsOfCalls: [FillsOfCall]
	let sendabilityCalls: [TypeFactsFillSendability.Call]
	let fillKeys: TypeFactsInterner<String>
	/// Each node's rows where it is a frontier of a mock world's top graph (a leaf whose subtree is the mock worlds' shared
	/// graph's), else `nil`, in node order: the frontier closure is called once per node, here.
	let frontiers: [TypeFactsGraph.FrontierRows?]
}
