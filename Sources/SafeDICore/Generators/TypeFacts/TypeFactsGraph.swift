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
		/// Whether the declaration is a fill's own copy of one a body outside the fills builds too (`FillCopies`): beneath
		/// the fill, it reads no override, as 2.4.5 builds it there, while the body outside reads its overrides.
		let isFillCopy: Bool
		let leaf: Leaf
		/// A leaf's position among its record's properties to generate, or -1.
		let leafIndex: Int32
		/// Which of the trees a graph holds side by side the declaration is of (`TypeFactsTree`): 0 for the declaration of a
		/// graph of one tree, and of one whose roots share what they build. Two trees share no declaration, so what each
		/// says of its own is what a graph of it alone says.
		var tree: Int32 = 0
	}

	/// - Parameters:
	///   - moduleID: The declaration's module ID where the freeze gave one (`FrozenModuleDeclarations`), and -1 otherwise.
	///   - baseRecordIndex: The position of `scope`'s record among its map's own records, or -1 for a record that is not one.
	init(scope: ConstructionScope, property: Property?, propertyID: PropertyID?, erasedToConcreteExistential: Bool, isFill: Bool, moduleID: Int32 = -1, baseRecordIndex: Int32 = -1) {
		payload = Payload(scope: scope, property: property, propertyID: propertyID, alias: nil, isOnlyIfAvailableAlias: false, moduleID: moduleID, baseRecordIndex: baseRecordIndex, isBeneathFill: false, fillCopies: nil)
		key = Key(record: ObjectIdentifier(scope.identity), property: propertyID?.raw ?? -1, erasedToConcreteExistential: erasedToConcreteExistential, isFill: isFill, isFillCopy: false, leaf: .none, leafIndex: -1)
	}

	/// A leaf `scope` declares: an alias of `fulfillingProperty`, or a hole where that is `nil`.
	init(leafOf scope: ConstructionScope, property: Property, at index: Int, erasedToConcreteExistential: Bool, aliasOf fulfillingProperty: Property?, onlyIfAvailable: Bool, moduleID: Int32) {
		payload = Payload(scope: scope, property: property, propertyID: nil, alias: fulfillingProperty.map { Alias(property: property, fulfillingProperty: $0) }, isOnlyIfAvailableAlias: onlyIfAvailable, moduleID: moduleID, baseRecordIndex: -1, isBeneathFill: false, fillCopies: nil)
		key = Key(record: ObjectIdentifier(scope.identity), property: -1, erasedToConcreteExistential: erasedToConcreteExistential, isFill: false, isFillCopy: false, leaf: fulfillingProperty == nil ? .hole : .alias, leafIndex: Int32(index))
	}

	private init(key: Key, payload: Payload) {
		self.key = key
		self.payload = payload
	}

	/// This declaration as a child of `parent`: beneath a fill where the parent is a fill or beneath one, a copy of its
	/// own where the parent is one or the walk's fill copies name it there, and carrying the walk's fill copies on.
	func reached(from parent: TypeFactsDeclaration) -> TypeFactsDeclaration {
		let isBeneathFill = parent.key.isFill || parent.isBeneathFill
		let fillCopies = parent.payload.fillCopies
		let tree = parent.key.tree
		guard isBeneathFill || fillCopies != nil else { return inTree(tree) }
		// A call of another module's public mock beneath a copy is a copy only where a route outside the fills reaches it
		// too (`isCopiedBeneathFill(_:)`): elsewhere it is the call itself, built again, whose fill re-enters the call's
		// functions, as 2.4.5 builds it.
		let isFillCopy = (scope.publicMockCall == nil && parent.key.isFillCopy) || (isBeneathFill && fillCopies?.keys.contains(inTree(tree).key) == true)
		let key = Key(record: key.record, property: key.property, erasedToConcreteExistential: key.erasedToConcreteExistential, isFill: key.isFill, isFillCopy: isFillCopy, leaf: key.leaf, leafIndex: key.leafIndex, tree: tree)
		return TypeFactsDeclaration(key: key, payload: Payload(scope: scope, property: property, propertyID: propertyID, alias: alias, isOnlyIfAvailableAlias: isOnlyIfAvailableAlias, moduleID: moduleID, baseRecordIndex: baseRecordIndex, isBeneathFill: isBeneathFill, fillCopies: fillCopies))
	}

	/// This declaration as one of the tree numbered `tree` (`Key.tree`).
	func inTree(_ tree: Int32) -> TypeFactsDeclaration {
		guard tree != key.tree else { return self }
		var key = key
		key.tree = tree
		return TypeFactsDeclaration(key: key, payload: payload)
	}

	/// This root declaration, whose walk makes a copy of each of `fillCopies` beneath a fill.
	func splitting(_ fillCopies: FillCopies) -> TypeFactsDeclaration {
		TypeFactsDeclaration(key: key, payload: Payload(scope: scope, property: property, propertyID: propertyID, alias: alias, isOnlyIfAvailableAlias: isOnlyIfAvailableAlias, moduleID: moduleID, baseRecordIndex: baseRecordIndex, isBeneathFill: isBeneathFill, fillCopies: fillCopies))
	}

	/// Whether a fill's tree builds the declaration, beneath the fill.
	var isBeneathFill: Bool {
		payload.isBeneathFill
	}

	/// The declarations of a mock root's world, by key, that the tree of a fill of another module's public mock call builds
	/// and a body outside the fills builds too, each of which a fill's tree builds as a copy of its own
	/// (`TypeFactsWalk.fillCopies(of:)`).
	final class FillCopies: Sendable {
		init(keys: Set<Key>) {
			self.keys = keys
		}

		let keys: Set<Key>
	}

	let key: Key
	/// The scope built, or the scope that declares a leaf, which only the graph's build and text read.
	var scope: ConstructionScope {
		payload.scope
	}

	/// The property built, `nil` for a world's root, which only the graph's build and text read.
	var property: Property? {
		payload.property
	}

	/// The run's ID of the property built, `nil` for a world's root and a leaf, whose property the world reads by value.
	var propertyID: PropertyID? {
		payload.propertyID
	}

	/// For an alias, its own property and the property it is fulfilled by.
	var alias: Alias? {
		payload.alias
	}

	/// For an alias, the property it is fulfilled by.
	var aliasFulfillingProperty: Property? {
		alias?.fulfillingProperty
	}

	var isOnlyIfAvailableAlias: Bool {
		payload.isOnlyIfAvailableAlias
	}

	/// The declaration's module ID where the freeze of its table's map gave one (`FrozenModuleDeclarations`): a slot of one
	/// of that map's own records. -1 for one the module's serial builder numbers (`TypeFactsModuleIDs.DeclarationBuilder`).
	var moduleID: Int32 {
		payload.moduleID
	}

	/// The position of the declaration's record among the records of its table's map, which `edges` reads its slots' IDs
	/// by, or -1 for a leaf and for a record that is not one of them.
	var baseRecordIndex: Int32 {
		payload.baseRecordIndex
	}

	/// What the declaration builds beside its key, held once behind a reference: a world's graph, and each walk of it,
	/// holds a declaration per node, and a copy of the payload in each would cost every copy of the node its size.
	/// Nothing compares it, since a declaration's identity is its key; it lives as long as the last node that holds it.
	private final class Payload: Sendable {
		init(scope: ConstructionScope, property: Property?, propertyID: PropertyID?, alias: Alias?, isOnlyIfAvailableAlias: Bool, moduleID: Int32, baseRecordIndex: Int32, isBeneathFill: Bool, fillCopies: FillCopies?) {
			self.isBeneathFill = isBeneathFill
			self.fillCopies = fillCopies
			self.scope = scope
			self.property = property
			self.propertyID = propertyID
			self.alias = alias
			self.isOnlyIfAvailableAlias = isOnlyIfAvailableAlias
			self.moduleID = moduleID
			self.baseRecordIndex = baseRecordIndex
		}

		let scope: ConstructionScope
		let property: Property?
		let propertyID: PropertyID?
		let alias: Alias?
		let isOnlyIfAvailableAlias: Bool
		let moduleID: Int32
		let baseRecordIndex: Int32
		let isBeneathFill: Bool
		let fillCopies: FillCopies?
	}

	private let payload: Payload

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
	///     it: what a mock root's body is declared inside; empty for a production root.
	init(root: ConstructionScope, forMockGeneration: Bool, mockRootNames: MockRootNames = MockRootNames(), rootDeclarations: [Property] = []) {
		var recordFacts = TypeFactsRecordFacts.ByRecord()
		self.init(root: root, forMockGeneration: forMockGeneration, mockRootNames: mockRootNames, rootDeclarations: rootDeclarations, recordFacts: &recordFacts)
	}

	/// A world's graph from its root, whose records' facts are read from, and made into, `recordFacts`: a store of its own,
	/// or the mock driver's, which every mock graph of the module shares (`TypeFactsRecordFacts.ByRecord`).
	///
	/// A mock root's world whose places of one hole type are read apart by the public mock built inline above them reads
	/// `inlinePlaceBuilderReads` too (`TypeFactsInlinePlaceBuilderReads`).
	init(root: ConstructionScope, forMockGeneration: Bool, mockRootNames: MockRootNames = MockRootNames(), rootDeclarations: [Property] = [], inlinePlaceBuilderReads: TypeFactsInlinePlaceBuilderReads? = nil, recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		let walk = TypeFactsWalk(root: root, recordFacts: &recordFacts)
		self.init(walk: walk, forMockGeneration: forMockGeneration, mockRootNames: mockRootNames, seeds: nil, rootDeclarations: rootDeclarations, recordFacts: &recordFacts, inlinePlaceBuilderReads: inlinePlaceBuilderReads)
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
	///     module's type facts hand one to every world they build (`TypeFactsModuleSet`).
	init(walk: TypeFactsWalk, forMockGeneration: Bool, mockRootNames: MockRootNames, seeds: [Seed]?, rootDeclarations: [Property] = [], recordFacts: inout TypeFactsRecordFacts.ByRecord, inlinePlaceBuilderReads: TypeFactsInlinePlaceBuilderReads? = nil) {
		var discarded = SeedInputs.empty
		self.init(walk: walk, forMockGeneration: forMockGeneration, mockRootNames: mockRootNames, seeds: seeds, rootDeclarations: rootDeclarations, recordFacts: &recordFacts, seedInputs: &discarded, inlinePlaceBuilderReads: inlinePlaceBuilderReads)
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
		/// The places whose fills the world asks its caller nothing for, since filling them is an error or leads to one
		/// (`PlacesLeftNil`).
		let placesLeftNil: [PlaceOfCallLeftNil]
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
		var parentChainAnswers = [NodeRecordParentChainAnswers]()
		var builtInsideSendableFunctionAnswers = [Bool]()
		var reachedInsideSendableFunctionAnswers = [Bool]()
		var reachedBeneathActorArgumentOrCycleAnswers = [Bool]()
		var takenNodeNames: Set<String>?
		var capturedOverridesLocalNames: Set<String>?
		var variants: TypeFactsVariants
		var oneFunctionGroups: [[Int]]
		var variantBuildsInSendableFunction: [Bool]
		var variantIsMadeSendableByClosingCall: [Bool]
		var dropsClosingOfVariantMetAgain: Bool
		var outcomes: TypeFactsOutcomes
		/// `nil` for a mock world, whose reads name no form, and for a world that holds no cycle, whose functions take no parameter.
		var formsAnswered: TypeFactsFormsAnswered?
		var answerIsBeingBuilt: [Bool]
		var answerIsMadeAgain: [Bool]
		let madeAgain: MadeAgainEdges?
		var loopMembersSharedApart: [Int32]
		var loopMembersSharedApartMadeAgain: [[Int32]]
		var madeAgainSetByNode: [Int32]
		let rootLoopMembersReadOutsideTheirLoop: [DeclarationID]
		var answerTexts: [String]
		let graph: OrderedGraph<TypeFactsDeclaration>
		let forMockGeneration: Bool
		let hasRoot: Bool
		let holesArePlaces: Bool
		var mockRootNames: MockRootNames
		var publicMockCallParts: MockWorldsCallParts = .init()
		let reads: BitRows
		/// Each node's kind and construction, and each edge's child, position and opened function, the module's where it
		/// serves the node (`TypeFactsWorldEdgeRows`).
		let edgeRows: TypeFactsWorldEdgeRows
		let mockConfigurationFieldArguments: MockConfigurationFieldArgumentColumn
		let nodeProperties: [Int32]
		let builtTypes: [Int32]
		/// What the world holds of each edge whatever the module serves (`TypeFactsEdgeFlags`).
		let edgeFlags: [TypeFactsEdgeFlags]
		/// Each edge's entry among its scope's properties to generate, or for a fill among its scope's hole arguments
		/// (`TypeFactsDeclaration.Edge.entry`), parallel to `graph.edgeTargets`.
		let edgeEntries: [Int32]
		let buildsInsideSendableFunction: [Bool]
		let cycleFacts: TypeFactsCycleFacts?
		/// Whether the walk built a copy of a declaration beneath a fill (`TypeFactsDeclaration.Key.isFillCopy`).
		let holdsFillCopies: Bool
		/// When each edge's child starts among its siblings (`TypeFactsGraph.carrierEdges`), parallel to `graph.edgeTargets`. Empty
		/// where every child starts with its siblings, and for mocks, whose bodies don't read it (`propertiesStartingLast(in:)`).
		let edgeStarts: [SiblingOrder.Start]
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
		let fillHandedMemos: [TypeFactsHandedMemo]
		var propertyFacts: TypeFactsPropertyFacts
		var readTable: TypeFactsSharedValues<Read>
		let readIDs: [Int32]
		var labelTexts: TypeFactsSharedValues<String>
		var labelIDs: [Int32]
		var labelIDsByText: GenerationWork.Shared<TypeFactsLabelIDsByText>
		let fillKeyTexts: [String]
		var propertyTable: TypeFactsSharedValues<Property>
		var typeTable: TypeFactsSharedValues<TypeDescription>
		var typeIDs: [Int32]
		let moduleNames: [String]
		let declarationLocations: [Dependency.DeclarationLocation]
		let owedFactsByNode: [TypeFactsOwedFacts]
		/// The dispatchers of each call that passes fills, as the walk's store made them for its record.
		let callDispatchers: TypeFactsCallDispatchers

		init(walk: TypeFactsWalk, forMockGeneration: Bool, mockRootNames: MockRootNames, seeds: [Seed]?, rootDeclarations: [Property], recordFacts recordFactsByRecord: inout TypeFactsRecordFacts.ByRecord, seedInputs: inout SeedInputs, inlinePlaceBuilderReads: TypeFactsInlinePlaceBuilderReads?) {
			let graph = walk.graph
			GenerationWork.record(graph.nodes.count, by: .buildingTypeFactsGraphs)
			let edgeEntries = walk.edgeEntries
			let edgeIsFill = walk.edgeIsFill
			let fillHoles = walk.fillHoles
			var fillKeys = walk.fillKeys
			let nodes = graph.nodes
			// The world's IDs, read from the IDs the records hold, and by value for what a record holds no ID of
			// (`TypeFactsRecordFacts`): every record of the world is its root's table's. A graph of no roots, the mock
			// worlds' shared graph where every world is built whole, holds no
			// record, and asks an empty table nothing.
			// The snapshot of the module's IDs taken last names what every root's records hold.
			let interner = graph.rootNodes.map { graph.nodes[$0].scope.interner }.max { $0.internedCount < $1.internedCount } ?? .empty
			// The world numbers its labels in the tables of its store of record facts, which every world of the store numbers
			// them in, and gives them back once built.
			var ids = TypeFactsWorldIDs(interner: interner, tables: recordFactsByRecord.tables)
			recordFactsByRecord.tables = .empty
			// Each node's frontier rows, from the walk's one call of the frontier closure per node.
			let frontiers = walk.frontiers
			// A mock root's world, whose root is its first node: the mock root's pins, made once for the root's level and the
			// outcomes' pinned sources. The joined world of several public mocks (`TypeFactsForms`), whose outcomes no plan
			// reads, makes none.
			let mockRootPinsOfEveryLabel = forMockGeneration && seeds == nil && graph.rootNodes.count == 1
				? TypeFactsMockRootPins(graph: graph, root: 0, edgeIsFill: edgeIsFill, requiredSetsBeneath: { frontiers[$0]?.requiredSetsBeneath ?? [] })
				: nil

			// Per node: the property it is built as, the type it builds, and its kind.
			let nodeProperties = nodes.map { node in ids.id(ofPropertyOf: node) ?? -1 }
			let builtTypes = TypeFactsGraph.builtTypes(of: nodes, ids: &ids)
			let kinds = nodes.map(TypeFactsGraph.kind(of:))
			let constructions = nodes.map { TypeFactsGraph.construction(of: $0, forMockGeneration: forMockGeneration) }
			let mockConfigurationFieldArguments = MockConfigurationFieldArgumentColumn(of: nodes, builtBy: constructions, forMockGeneration: forMockGeneration)

			// What each edge opens and which nodes are built inside a `@Sendable` function, which the receives' folds read
			// (what the calls of public mocks pass inside one) before the edges' facts are made.
			let sendableFunctions = TypeFactsGraph.sendableFunctionColumns(of: graph, fillHoles: fillHoles)
			// A library’s own bodies make the fills of a call again at every call, so each reads the siblings of the call it stands in,
			// and the order of the values that the library publishes follows from the same reads (`TypeFactsModuleDeclarations`).
			let receiveColumns = TypeFactsGraph.receiveColumns(of: walk, forMockGeneration: forMockGeneration, seeds: seeds, mockRootPins: mockRootPinsOfEveryLabel, makesFillsAtEveryCall: !forMockGeneration, nodeProperties: nodeProperties, builtTypes: builtTypes, sendableFunctions: sendableFunctions, ids: &ids, recordFacts: &recordFactsByRecord)
			// The texts of the declarations' forms of each record whose facts the world reads, which the answers read.
			var declaredPropertyFormsTextsByRecord = [ObjectIdentifier: [String]]()
			for (index, node) in nodes.enumerated() where node.key.leaf == .none && walk.frontiers[index] == nil {
				let record = ObjectIdentifier(node.scope.identity)
				if declaredPropertyFormsTextsByRecord[record] == nil {
					declaredPropertyFormsTextsByRecord[record] = recordFactsByRecord.facts(of: node.scope).declaredPropertyFormsTexts
				}
			}
			let ownOnlyIfAvailable = receiveColumns.ownOnlyIfAvailable
			let comparesForms = receiveColumns.comparesForms
			let propertyFactsOfNodes = receiveColumns.propertyFactsOfNodes
			let onlyIfAvailableRows = receiveColumns.onlyIfAvailableRows
			let onlyIfAvailableUnwrappedIncludingRequired = receiveColumns.onlyIfAvailableUnwrappedIncludingRequired
			let receives = receiveColumns.receives
			let rootLevelReceives = receiveColumns.rootLevelReceives
			let mockRootPins = receiveColumns.mockRootPins
			let ownEscapingTypeColumn = receiveColumns.ownEscapingTypeColumn
			let ownEscapingTypeOffsets = receiveColumns.ownEscapingTypeOffsets
			let frontierTypesBeneath = receiveColumns.frontierTypesBeneath
			aliasHiddenColumnCount = receiveColumns.aliasHiddenColumnCount
			placesLeftNil = receiveColumns.placesLeftNil

			let moduleDeclarationIDs = ids.moduleDeclarationIDs(of: nodes)
			let buildOrder = TypeFactsGraph.buildOrder(of: graph, edgeIsFill: edgeIsFill, carrierEdges: walk.carrierEdges, forMockGeneration: forMockGeneration, seeds: seeds, nodeProperties: nodeProperties, builtTypes: builtTypes, childProperties: receiveColumns.childProperties, siblingOrderReceives: receiveColumns.siblingOrderReceives, rootLevelSiblingOrderReceives: receiveColumns.rootLevelSiblingOrderReceives, propertyFactsOfNodes: propertyFactsOfNodes, ids: &ids)
			let holesArePlaces = buildOrder.holesArePlaces
			let casesBeneath = buildOrder.casesBeneath
			let rootLoopMembersReadOutsideTheirLoop = buildOrder.rootLoopMembersReadOutsideTheirLoop

			let worldBindings = TypeFactsGraph.worldBindings(of: graph, edgeEntries: edgeEntries, edgeIsFill: edgeIsFill, builtTypes: builtTypes, positions: buildOrder.positions, loops: buildOrder.loops, ids: &ids, recordFacts: &recordFactsByRecord)
			let bindings = worldBindings.bindings
			let bindingOffsets = worldBindings.bindingOffsets
			let bindingsBefore = worldBindings.bindingsBefore

			let edgeColumns = TypeFactsGraph.edgeColumns(of: graph, edgeIsFill: edgeIsFill, positions: buildOrder.positions, inlinePositions: buildOrder.inlinePositions, loops: buildOrder.loops, carrierEdges: buildOrder.carrierEdges, bindingOffsets: bindingOffsets, bindingsBefore: bindingsBefore, sendableFunctions: sendableFunctions)
			let cycleIDs = edgeColumns.cycleIDs
			let twins = edgeColumns.twins
			let edgeFacts = edgeColumns.edgeFacts
			let buildsInsideSendableFunction = edgeColumns.buildsInsideSendableFunction
			let parentOffsets = edgeColumns.parentOffsets
			let parents = edgeColumns.parents

			let fillColumns = TypeFactsGraph.fillColumns(of: walk, forMockGeneration: forMockGeneration, builtTypes: builtTypes, handedMemoByLabelByEdge: receiveColumns.handedMemoByLabelByEdge, fillKeys: &fillKeys, ids: &ids)
			let fills = fillColumns.fills
			let fillFields = fillColumns.fillFields
			let sendability = fillColumns.sendability
			let fillPathEntries = fillColumns.fillPathEntries
			let fillSitePathLabels = fillColumns.fillSitePathLabels
			let fillHandedMemos = fillColumns.fillHandedMemos
			let fillCaseKeys = fillColumns.fillCaseKeys
			let fillCaseKeyIDs = fillColumns.fillCaseKeyIDs

			// The bindings and fills intern properties no node holds, whose facts an answer's provided forms read. The root's
			// declarations are interned just before the answers, the one phase that reads them (below). No graph is built with
			// seeds that hold an answer: a seed's answer is interned by the round that adds it (`SeededRounds.add(_:)`).
			let propertyFacts = ids.propertyFacts(comparesForms: comparesForms)

			// The module holds a clean declaration's edges once (`TypeFactsModuleEdges`). A root, whose key builds no property,
			// binds what it declares at the root. A member of a loop of builders makes again the members its edge from its
			// parent lists (`madeAgainByEdge`), so its fold reads what they read in this world alone.
			var makesMembersAgain = [Bool](repeating: false, count: nodes.count)
			for edge in 0..<buildOrder.madeAgainByEdge.count where !buildOrder.madeAgainByEdge[edge].isEmpty {
				makesMembersAgain[Int(graph.edgeTargets[edge])] = true
			}
			func isNodeWorldBound(_ node: Int) -> Bool {
				(nodes[node].key.property < 0 && nodes[node].key.leaf == .none) || frontiers[node] != nil || makesMembersAgain[node]
			}
			func isEdgeWorldBound(_ edge: Int) -> Bool {
				edgeIsFill[edge] || !buildOrder.madeAgainByEdge[edge].isEmpty
			}
			let isCleanNode = seeds != nil ? [Bool](repeating: false, count: nodes.count) : TypeFactsCleanDeclarations.clean(
				in: graph,
				isNodeWorldBound: isNodeWorldBound,
				isEdgeWorldBound: isEdgeWorldBound,
			)
			callDispatchers = TypeFactsCallDispatchers(nodes: walk.fillsOfCallNodes, dispatchers: walk.fillsOfCalls.map(\.dispatchers))
			// The module serves the clean nodes' rows, and the world holds the others' (`TypeFactsWorldEdgeRows`).
			edgeRows = TypeFactsGraph.servedEdgeRows(
				of: graph,
				kinds: kinds,
				constructions: constructions,
				edgeFacts: edgeFacts,
				nodesReorderedByPlaces: buildOrder.nodesReorderedByPlaces,
				isCleanNode: isCleanNode,
				moduleDeclarationIDs: moduleDeclarationIDs,
				isNodeWorldBound: isNodeWorldBound,
				isEdgeWorldBound: isEdgeWorldBound,
				forMockGeneration: forMockGeneration,
				holesArePlaces: holesArePlaces,
				ids: &ids,
			)
			self.edgeEntries = edgeEntries
			edgeFlags = edgeFacts.map { TypeFactsEdgeFlags(loop: $0.loop, isFill: $0.isFill, bindingsBefore: $0.bindingsBefore, isCallEdge: $0.isCallEdge, isCarrier: $0.isCarrier, inlinePosition: $0.inlinePosition) }
			let readColumns = TypeFactsGraph.readColumns(of: walk, forMockGeneration: forMockGeneration, bindings: bindings, bindingOffsets: bindingOffsets, fills: fills, fillFields: fillFields, hasLoop: buildOrder.hasLoop, madeAgainByEdge: buildOrder.madeAgainByEdge, inlinePlaceBuilderReads: inlinePlaceBuilderReads, ids: &ids, recordFacts: &recordFactsByRecord)
			// Every read of the world has its ID once its read columns are made: the world keeps the reads as published.
			let readTable = ids.publishedReads()
			let madeAgain = readColumns.madeAgain
			self.madeAgain = madeAgain
			self.rootLoopMembersReadOutsideTheirLoop = rootLoopMembersReadOutsideTheirLoop

			self.graph = graph
			holdsFillCopies = graph.nodes.contains { $0.key.isFillCopy }
			edgeStarts = forMockGeneration || buildOrder.carrierEdges.isEmpty ? [] : graph.edgeTargets.indices.map { buildOrder.carrierEdges[$0] ?? .withSiblings }
			self.forMockGeneration = forMockGeneration
			hasRoot = seeds == nil
			self.mockRootNames = mockRootNames
			self.holesArePlaces = holesArePlaces
			self.mockConfigurationFieldArguments = mockConfigurationFieldArguments
			self.nodeProperties = nodeProperties
			self.builtTypes = builtTypes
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
			self.parents = parents.trimmedToCount()
			self.fills = fills.trimmedToCount()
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
			self.fillFields = fillFields.trimmedToCount()
			refusedFillDeclarations = Array(Set(fills.compactMap { $0.refusal == nil ? nil : graph.edgeTargets[Int($0.edge)] })).sorted()
			self.fillSitePathLabels = fillSitePathLabels
			self.fillHandedMemos = fillHandedMemos
			owedFactsByNode = TypeFactsGraph.owedFacts(of: graph, forMockGeneration: forMockGeneration, refusedFillDeclarations: refusedFillDeclarations)
			moduleNames = ids.modules.values
			declarationLocations = ids.locations.values
			let reads = ReadsFromAbove(graph: graph, own: readColumns.own, hidden: readColumns.hidden, hiddenAtEdge: readColumns.hiddenAtEdge, madeAgain: madeAgain).rows
			self.reads = reads
			let labelFolds = TypeFactsGraph.labelFolds(of: graph, frontiers: frontiers, bindings: bindings, bindingOffsets: bindingOffsets, nodeProperties: nodeProperties, propertyFacts: propertyFacts, ownOnlyIfAvailable: ownOnlyIfAvailable, madeAgain: madeAgain, madeAgainByEdge: buildOrder.madeAgainByEdge, formInterner: readColumns.formInterner, ownFormsByNode: readColumns.ownFormsByNode)
			let formInterner = readColumns.formInterner
			let formsReadFromAbove = labelFolds.formsReadFromAbove
			let onlyIfAvailableReceivesByLabel = labelFolds.onlyIfAvailableReceivesByLabel
			self.readTable = readTable
			readIDs = ids.readsGiven
			fillKeyTexts = fillKeys.values.trimmedToCount()
			let readAndLabelColumns = TypeFactsGraph.readAndLabelColumns(of: graph, reads: reads, readTable: readTable)
			readColumn = readAndLabelColumns.readColumn
			readOffsets = readAndLabelColumns.readOffsets
			labelColumn = readAndLabelColumns.labelColumn
			labelOffsets = readAndLabelColumns.labelOffsets
			frontierBuildsMockChildWithOverride = frontiers.contains { $0 != nil } ? frontiers.map { $0?.buildsMockChildWithOverride } : []
			frontierTreeNames = frontiers.contains { $0 != nil } ? frontiers.map { $0?.treeNames } : []
			frontierRequiredSetsBeneath = frontiers.contains { $0 != nil } ? frontiers.map { $0?.requiredSetsBeneath ?? [] } : []
			self.cycleIDs = cycleIDs
			// The root's declarations, which only the answers read, are interned last, with the facts of any property they add.
			let rootDeclarationIDs = rootDeclarations.map { (property: $0, id: ids.id(of: $0)) }
			let answeredPropertyFacts = ids.hasPropertiesWithoutFacts ? ids.propertyFacts(comparesForms: comparesForms) : propertyFacts
			self.propertyFacts = answeredPropertyFacts
			let published = PublishedIDs(&ids)
			propertyTable = published.propertyTable
			typeIDs = published.typeIDs
			labelIDs = published.labelIDs
			labelIDsByText = published.labelIDsByText
			let valuesHashed = ids.valuesHashed
			let worldIDsGiven = ids.propertiesGiven.count + ids.typesGiven.count + ids.labelsGiven.count + ids.modules.values.count + ids.locations.values.count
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
					firstFieldPositionByLabelByRunStart: fillColumns.firstFieldPositionByLabelByRunStart,
					declaredPropertyFormsTextsByRecord: declaredPropertyFormsTextsByRecord,
				),
				reads: reads,
				readTable: readTable,
				nodeProperties: nodeProperties,
				bindings: bindings,
				bindingOffsets: bindingOffsets,
				propertyFacts: answeredPropertyFacts,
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
				readRows: readAndLabelColumns,
				mockRootPins: mockRootPins,
				inlinePlaceBuilderAnswersByBinder: readColumns.inlinePlaceBuilderAnswersByBinder,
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
			loopMembersSharedApartMadeAgain = seedAnswers.joined.loopMembersSharedApartMadeAgain
			outcomes = seedAnswers.outcomes
			formsAnswered = seedAnswers.formsAnswered
			GenerationWork.record(valuesHashed, by: .hashingWorldValues)
			GenerationWork.record(worldIDsGiven, by: .givingWorldIDs)
			// The labels and types go back to the store with what this world added, and the world keeps them as published.
			var tables = ids.returningTables()
			labelTexts = tables.publishedLabelTexts()
			typeTable = tables.publishedTypes()
			recordFactsByRecord.tables = tables
		}
	}

	/// The graph’s values behind one reference; holds them as long as some copy of the graph does. It holds `Fields` as
	/// one value: copied into or out of stored properties of their own one at a time, the fields of an `-Osize` build go
	/// through their types’ metadata, which the runtime builds at start-up for about thirty more generic types, at about
	/// 5 million instructions on every run of `generate`.
	private final class Storage: Sendable {
		let fields: Fields

		init(_ fields: Fields) {
			self.fields = fields
		}
	}

	private var storage: Storage

	/// The graph with each table it publishes, of properties, their facts, reads, label texts and types, as one run of
	/// exactly its count (`TypeFactsSharedValues.compacted()`): for a mock world's top graph, whose tables are its task's
	/// own (`MockWorldsSharedGraph.builtTopGraph(ofWorld:from:)`), so that a world kept until its root is lowered holds
	/// each table in one block rather than one per publication.
	mutating func compactingWorldTables() {
		changeFields { fields in
			fields.propertyFacts = fields.propertyFacts.compacted()
			fields.propertyTable = fields.propertyTable.compacted()
			fields.readTable = fields.readTable.compacted()
			fields.labelTexts = fields.labelTexts.compacted()
			fields.typeTable = fields.typeTable.compacted()
		}
	}

	/// Changes the graph's columns through one copy of them, in a frame of its own: a caller that sets a column at a time
	/// would copy every column once per column set, and, inlined, hold a copy of `Fields` in its own frame for each.
	@inline(never)
	private mutating func changeFields(_ change: (inout Fields) -> Void) {
		var fields = storage.fields
		change(&fields)
		storage = Storage(fields)
	}

	init(walk: TypeFactsWalk, forMockGeneration: Bool, mockRootNames: MockRootNames, seeds: [Seed]?, rootDeclarations: [Property], recordFacts recordFactsByRecord: inout TypeFactsRecordFacts.ByRecord, seedInputs: inout SeedInputs, inlinePlaceBuilderReads: TypeFactsInlinePlaceBuilderReads? = nil) {
		storage = Storage(Fields(walk: walk, forMockGeneration: forMockGeneration, mockRootNames: mockRootNames, seeds: seeds, rootDeclarations: rootDeclarations, recordFacts: &recordFactsByRecord, seedInputs: &seedInputs, inlinePlaceBuilderReads: inlinePlaceBuilderReads))
		GenerationWork.record(columnElementCount, by: .holdingWorldFacts)
		GenerationWork.record(readColumnsElementCount, by: .holdingReadColumns)
		GenerationWork.record(storage.fields.edgeRows.ownElementCount, by: .holdingEdgeColumns)
	}

	/// The fills whose code is generated and whose tree leads to a place, which a call inside a fill of the same call can
	/// re-enter (`TypeFactsDrawnFills`).
	var drawnFills: TypeFactsDrawnFills {
		storage.fields.drawnFills
	}

	/// Each node's cycle identity, dense in first-reach order: the property as cycle validation sees it and the
	/// concrete type built, by the run's IDs, so two nodes of one identity close cycles on each other. A leaf's is its own.
	var cycleIDs: [CycleID] {
		storage.fields.cycleIDs
	}

	/// How many columns the declarations hide from the rows of what is required through an alias, over every node: a
	/// declaration hides the aliases of its label, so this grows with declarations and aliases, never with the properties
	/// that share a label. Only tests read it, to count how the rows' cost grows: the rows are built and dropped inside
	/// `init`, so the count a test needs exists only there, and a stored `Int` on the graph a generation already hands
	/// tests costs less than a hook threaded through `GenerationWork` for one number.
	var aliasHiddenColumnCount: Int {
		storage.fields.aliasHiddenColumnCount
	}

	/// The places left `nil` (`Fields.placesLeftNil`).
	var placesLeftNil: [PlaceOfCallLeftNil] {
		storage.fields.placesLeftNil
	}

	/// Each node's reads from above, in increasing read ID, one run per node at `readOffsets`: what `reads(of:)` slices.
	var readColumn: [Int32] {
		storage.fields.readColumn
	}

	var readOffsets: [Int32] {
		storage.fields.readOffsets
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
		storage.fields.labelColumn
	}

	var labelOffsets: [Int32] {
		storage.fields.labelOffsets
	}

	/// Each answer ID's key: the answer without what a parameter carries.
	var answerKeys: [Int32] {
		storage.fields.answerKeys
	}

	/// Each answer ID's declaration, by the world's property ID: what `providesFormRead(by:_:beneath:)` compares. -1 for
	/// the key of a twin being built, which stands for every twin of its cycle identity.
	var answerProperties: [Int32] {
		storage.fields.answerProperties
	}

	/// Each answer ID's declared kind, by its position among `Property.PropertyType.allCases`, which is not `Sendable`,
	/// and whether a wrapper answering a read only if available is in the form the callee's subtree reads: what a seed of
	/// the shared graph carries of a key by value (`MockWorldsSharedGraph`).
	var answerKindPositions: [Int] {
		storage.fields.answerKindPositions
	}

	var answerIsInReadForm: [Bool] {
		storage.fields.answerIsInReadForm
	}

	/// Whether each frontier of a mock world's top graph builds a child with an override of its own, as the shared graph's
	/// rows say (`FrontierRows.buildsMockChildWithOverride`), `nil` for a node of the world's own; empty for a graph with no
	/// frontier.
	var frontierBuildsMockChildWithOverride: [Bool?] {
		storage.fields.frontierBuildsMockChildWithOverride
	}

	/// Whether the walk built a copy of a declaration beneath a fill (`TypeFactsDeclaration.Key.isFillCopy`): only such a
	/// world closes a cycle from a fill's tree through a call of another module's public mock, which the fill re-enters.
	var holdsFillCopies: Bool {
		storage.fields.holdsFillCopies
	}

	/// The properties of each type of `tree` that start after their siblings: those that hold an open place or lead to one. The
	/// values a library publishes are listed in the order this gives, so its bodies build in it too
	/// (`ScopeGenerator.SeamRoot.propertiesStartingLast`).
	func propertiesStartingLast(in tree: TypeFactsTree) -> [TypeDescription: [Property: SiblingOrder.Start]] {
		let edgeStarts = storage.fields.edgeStarts
		var properties = [TypeDescription: [Property: SiblingOrder.Start]]()
		var steps = tree.declarations.count
		defer { GenerationWork.record(steps, by: .bindingTypeBodies) }
		for declaration in tree.declarations {
			let source = Int(declaration)
			for edge in graph.edgeIndices(from: source) {
				steps += 1
				guard !edgeStarts.isEmpty, edgeStarts[edge] != .withSiblings, !storage.fields.edgeFlags[edge].isFill, let property = graph.nodes[Int(graph.edgeTargets[edge])].property else { continue }
				// Each declaration of a type starts its children in one order, whichever is read last.
				properties[graph.nodes[source].scope.instantiable.concreteInstantiable, default: [:]][property] = edgeStarts[edge]
			}
		}
		return properties
	}

	/// What a mock root's tree names read beneath each frontier of a mock world's top graph, as the shared graph computed it
	/// (`FrontierRows.treeNames`), `nil` for a node of the world's own; empty for a graph with no frontier.
	var frontierTreeNames: [FrontierRows.TreeNames?] {
		storage.fields.frontierTreeNames
	}

	/// What a mock root's tree names read beneath `declaration` where it is a frontier of a mock world's top graph, a leaf
	/// there (`FrontierRows.TreeNames`); `nil` for a declaration of the world's own and in every other graph.
	func frontierTreeNames(of declaration: DeclarationID) -> FrontierRows.TreeNames? {
		frontierTreeNames.isEmpty ? nil : frontierTreeNames[Int(declaration)]
	}

	/// The required receives' sets beneath each frontier of a mock world's top graph, as the mock worlds' pin columns fold
	/// them (`FrontierRows.requiredSetsBeneath`), empty for a node of the world's own; empty for a graph with no frontier.
	private var frontierRequiredSetsBeneath: [[MockWorldsPinColumns.RequiredSet]] {
		storage.fields.frontierRequiredSetsBeneath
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
		get { storage.fields.parentsAcrossSharedGraph }
		set { changeFields { $0.parentsAcrossSharedGraph = newValue } }
	}

	/// What each declaration's chain of parents answers, folded once ahead of a walk
	/// (`NodeRecordParentFacts.parentChainAnswers`); empty until then.
	var parentChainAnswers: [NodeRecordParentChainAnswers] {
		get { storage.fields.parentChainAnswers }
		set { changeFields { $0.parentChainAnswers = newValue } }
	}

	/// Whether some body of each declaration runs inside a `@Sendable` function (`NodeRecords.isBuiltInsideSendableFunction(_:in:)`),
	/// folded once ahead of a walk of the whole world (`NodeRecordWholeWorldFacts.answerOverridesLocalParentChains()`); empty
	/// until then.
	var builtInsideSendableFunctionAnswers: [Bool] {
		get { storage.fields.builtInsideSendableFunctionAnswers }
		set { changeFields { $0.builtInsideSendableFunctionAnswers = newValue } }
	}

	/// Whether some body that builds each declaration is built in a `@Sendable` function or beneath one
	/// (`NodeRecords.reachedInsideAnswers(in:)`), folded once ahead of a walk of the whole world
	/// (`NodeRecordWholeWorldFacts.answerOverridesLocalParentChains()`); empty until then.
	var reachedInsideSendableFunctionAnswers: [Bool] {
		get { storage.fields.reachedInsideSendableFunctionAnswers }
		set { changeFields { $0.reachedInsideSendableFunctionAnswers = newValue } }
	}

	/// Whether some body that builds each declaration is built beneath an actor's argument or a cycle
	/// (`NodeRecords.reachedInsideAnswers(in:)`), folded with `reachedInsideSendableFunctionAnswers`; empty until then.
	var reachedBeneathActorArgumentOrCycleAnswers: [Bool] {
		get { storage.fields.reachedBeneathActorArgumentOrCycleAnswers }
		set { changeFields { $0.reachedBeneathActorArgumentOrCycleAnswers = newValue } }
	}

	/// The labels and builder functions of every node but the root (`NodeRecords.takenNames(in:)`), which a local the
	/// records name is kept apart from (`NodeRecords.freshName(_:apartFrom:)`), found once ahead of a walk where a node
	/// reads its override into a local (`answerOverridesLocalParentChains()`); `nil` until then, or for a world that
	/// takes rows, which finds them where asked.
	var takenNodeNames: Set<String>? {
		get { storage.fields.takenNodeNames }
		set { changeFields { $0.takenNodeNames = newValue } }
	}

	/// The locals of the root's children that capture their own (`NodeRecords.capturedOverridesLocalNames(in:taken:)`),
	/// found with `takenNodeNames` ahead of a walk where a node reads its override into a local, after the mock root's
	/// names, which their bound labels read, are set (`answerOverridesLocalParentChains()`); `nil` until then.
	var capturedOverridesLocalNames: Set<String>? {
		get { storage.fields.capturedOverridesLocalNames }
		set { changeFields { $0.capturedOverridesLocalNames = newValue } }
	}

	/// The variants of the world's bodies, answered by what each node binds at its edges (`answers(of:reads:…)`).
	private(set) var variants: TypeFactsVariants {
		get { storage.fields.variants }
		set { changeFields { $0.variants = newValue } }
	}

	/// The variants one function serves, twins' bodies of one key (`twinGroups(of:cycleIDs:twins:isOnCycle:readRow:)`).
	private(set) var oneFunctionGroups: [[Int]] {
		get { storage.fields.oneFunctionGroups }
		set { changeFields { $0.oneFunctionGroups = newValue } }
	}

	/// Per variant, whether a call builds its body inside a `@Sendable` function (`sendableMarks(of:graph:edgeOpens:oneFunctionGroups:)`).
	private(set) var variantBuildsInSendableFunction: [Bool] {
		get { storage.fields.variantBuildsInSendableFunction }
		set { changeFields { $0.variantBuildsInSendableFunction = newValue } }
	}

	/// Per variant, whether a call that closes a cycle on it makes its function `@Sendable`
	/// (`closingCallSendableMarks(of:rootVariants:)`).
	private(set) var variantIsMadeSendableByClosingCall: [Bool] {
		get { storage.fields.variantIsMadeSendableByClosingCall }
		set { changeFields { $0.variantIsMadeSendableByClosingCall = newValue } }
	}

	/// Whether the fold of closing calls dropped a closing of a variant met again
	/// (`closingCallSendableMarks(of:rootVariants:)`): a path on which the variant's subtree
	/// builds again a node it closed on where first walked, whose own closings no shared variant can say. The records
	/// refuse such a world (`NodeRecordRefusal.closingOfVariantMetAgainDropped`); a library's signature reads its marks.
	private(set) var dropsClosingOfVariantMetAgain: Bool {
		get { storage.fields.dropsClosingOfVariantMetAgain }
		set { changeFields { $0.dropsClosingOfVariantMetAgain = newValue } }
	}

	/// By declaration, whether every variant of it is built inside a `@Sendable` function: one of the `Sendable` family,
	/// which only calls inside such a function make, or one whose function a call that closes a cycle on it makes
	/// `@Sendable` (`variantIsMadeSendableByClosingCall`), as the tree's closer makes the function it refers to from inside
	/// one. Where the graph keeps no closing marks (a shared graph's) or the fold of closing calls dropped one, whose marks
	/// no reader trusts, only the family counts. One pass over the variants.
	var declarationsBuiltInsideSendableFunctionInEveryVariant: [Bool] {
		let marks = dropsClosingOfVariantMetAgain ? [] : variantIsMadeSendableByClosingCall
		var isBuiltInside = [Bool](repeating: false, count: declarationCount)
		var isMet = [Bool](repeating: false, count: declarationCount)
		for variant in 0..<variants.count {
			let declaration = Int(variants.node(of: variant))
			let isInsideHere = variants.family(of: variant) == .sendable || variant < marks.count && marks[variant]
			isBuiltInside[declaration] = isInsideHere && (isBuiltInside[declaration] || !isMet[declaration])
			isMet[declaration] = true
		}
		return isBuiltInside
	}

	/// What each read of each variant comes to in its body.
	var outcomes: TypeFactsOutcomes {
		storage.fields.outcomes
	}

	/// By variant, the forms some call answers with a value (`TypeFactsFormsAnswered`).
	var formsAnswered: TypeFactsFormsAnswered? {
		storage.fields.formsAnswered
	}

	/// Whether each answer ID's declaration is still being built where it answers.
	var answerIsBeingBuilt: [Bool] {
		storage.fields.answerIsBeingBuilt
	}

	/// Whether each answer ID is a member of a loop of builders that the node answering makes again at its top.
	var answerIsMadeAgain: [Bool] {
		storage.fields.answerIsMadeAgain
	}

	/// The world's made-again calls, `nil` where it has no loop of builders.
	var madeAgain: MadeAgainEdges? {
		storage.fields.madeAgain
	}

	/// The members of loops of builders whose variants make different sets again, in node order: by node they make
	/// nothing again (`madeAgain(from:)`), and a stage that writes from nodes refuses the world.
	private(set) var loopMembersSharedApart: [Int32] {
		get { storage.fields.loopMembersSharedApart }
		set { changeFields { $0.loopMembersSharedApart = newValue } }
	}

	/// For each member of `loopMembersSharedApart`, in its order, the members any of its variants makes again, in
	/// declaration order: the union of its variants' sets, which a mock's loop levels read where a member's levels make
	/// different members of it again.
	private(set) var loopMembersSharedApartMadeAgain: [[Int32]] {
		get { storage.fields.loopMembersSharedApartMadeAgain }
		set { changeFields { $0.loopMembersSharedApartMadeAgain = newValue } }
	}

	/// Per node, the set every variant of it makes again, 0 for none or for a member shared apart, -1 for a node with no
	/// variant; empty in a world with no loop of builders.
	private(set) var madeAgainSetByNode: [Int32] {
		get { storage.fields.madeAgainSetByNode }
		set { changeFields { $0.madeAgainSetByNode = newValue } }
	}

	/// The root's children on a loop of builders that a sibling outside their loop, or a rename, reads
	/// (`SiblingOrder.Result.readOutsideTheirLoop`): a mock root binds a wrapper of each, and of no other member its
	/// construction does not read. Sorted.
	var rootLoopMembersReadOutsideTheirLoop: [DeclarationID] {
		storage.fields.rootLoopMembersReadOutsideTheirLoop
	}

	/// The position at which the body of `member`'s builder function first receives each of `labels`: its own type's
	/// receives, then its tree's, depth first in edge order, each node once, as `ScopeGenerator.reboundProperties` walks
	/// the scope's generators. A rename or a hole is met among the receives of the type that declares it.
	static func firstReceivePositions(of labels: Set<String>, beneath member: Int, in graph: OrderedGraph<TypeFactsDeclaration>) -> [String: Int] {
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
	struct LoopTarget {
		let node: Int32
		let label: Int32
		let memberLabel: Int32
		let parentEdge: Int32
		let reboundDeclaration: Int32
	}

	/// Each answer ID's text, which only a report reads.
	var answerTexts: [String] {
		storage.fields.answerTexts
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

	/// Rule 1's key for `nil` at a call that fills a place. Each filled call writes its fills' trees in its own function,
	/// which reads a label by name: where one filled call is passed `nil` for a read only if available and another a value, the
	/// two key apart, so each call's fills read variants of their own, as the walk's copy of a fill's tree on each route does
	/// (generate_passesEachPublicMockCallInsideFillsWhatItsCallerHolds_whenOneCallerIsBuiltBeforeLabelAndAnotherAfter). So does
	/// every call of a node that reaches a filled call through its calls: a key is applied once, where a call answers the read, and
	/// passed through below unchanged, so a `nil` handed above the filled call and passed through to it keys there as the
	/// one it was given; keyed as a value's, the filled call that is passed it and one that is handed a value would share
	/// their fills' text, spelled from the first call's caller
	/// (generate_passesEachSeamCallsFillWhatItsCallerHolds_whenFirstCallerDeclaresNoLabelItsFillReadsOnlyIfAvailable). It keys
	/// `nil` apart from a wrapper too, which an optional wrapper's parameter can carry everywhere else: the fills read the
	/// wrapper by name as well
	/// (generate_passesEachSeamCallsFillWhatItsCallerHolds_whenFirstCallerDeclaresLazyWrapperOfLabelItsFillReadsOnlyIfAvailable).
	/// A place beneath the call's fills is reached through the call's own key. Its answer reads as `optionalParameterKey`'s.
	static let optionalParameterKeyFillingCall: Int32 = -5

	/// The key rule 1 gives an answer declared with `kind`.
	/// The fills and dispatchers of a call that decide which of its fills are `@Sendable` (`TypeFactsFillSendability.Call`):
	/// each fill edge's place, and the dispatchers its record declares (`TypeFactsRecordFacts.ByRecord.callDispatchers(of:)`),
	/// their keys interned into the world's.
	/// - Parameter fillKeyTexts: The key of each of `fillEdges`' holes, in their order (`TypeFactsRecordFacts.fillKeyTexts`).
	fileprivate static func sendabilityCall(at node: Int32, fillEdges: [(edge: Int32, hole: SeamSignature.Hole)], fillKeyTexts: [String], dispatchers: [TypeFactsFillSendability.RecordDispatcher], keys: inout TypeFactsInterner<String>) -> TypeFactsFillSendability.Call {
		let fills = zip(fillEdges, fillKeyTexts).map { fillEdge, fillKeyText in
			TypeFactsFillSendability.Fill(edge: fillEdge.edge, key: keys.id(of: fillKeyText), holeIsSendable: fillEdge.hole.isSendable)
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
				rootHandsValues: false,
			)
			worklist = TypeFactsVariants.Worklist(tracksOffered: true, rootSources: [], keepsCycleApartBeneathMember: true)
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
			let extendedPropertyFacts = ids.hasPropertiesWithoutFacts
				? ids.propertyFacts(comparesForms: inputs.comparesForms)
				: nil
			let labelValues = ids.labelValues
			let labelIDsByText = extendedPropertyFacts.map { _ in
				GenerationWork.Shared(TypeFactsLabelIDsByText(labels: ids.labelsGiven) { labelValues[Int($0)] })
			}
			inputs = inputs.replacing(ids: ids)
			self.seeds += seeds
			// The copy's variants and outcomes are set again below; dropped here, the columns the round appends to are held once.
			copy.changeFields { fields in
				if let extendedPropertyFacts, let labelIDsByText {
					fields.propertyFacts = extendedPropertyFacts
					fields.propertyTable = ids.publishedProperties()
					fields.labelTexts = TypeFactsSharedValues(labelValues)
					fields.labelIDsByText = labelIDsByText
				}
				fields.variants = TypeFactsVariants(roundOf: TypeFactsVariants.Worklist(tracksOffered: true, rootSources: [], keepsCycleApartBeneathMember: true))
				fields.outcomes = TypeFactsOutcomes.Rounds().outcomes
			}
			let family = TypeFactsGraph.familyOfCall(forMockGeneration: copy.forMockGeneration, holesArePlaces: copy.holesArePlaces, casesBeneath: copy.casesBeneath, edgeTargets: copy.graph.edgeTargets, edgeOpens: edgeOpens)
			answers.run(seeds, on: &worklist, ids: ids, family: family)
			let variants = TypeFactsVariants(roundOf: worklist)
			let world = copy
			let seedOutcomes = TypeFactsGraph.seedOutcomes(
				of: seeds,
				seedVariants: worklist.seedVariants.suffix(seeds.count),
				statements: &statements,
				variants: variants,
				readTable: copy.readTable,
				labels: labelValues,
				readRow: { world.readRow(ofNode: $0) },
			)
			let readTable = copy.readTable
			let graph = copy.graph
			let variantsFolded = outcomeRounds.add(
				variants,
				cellRule: { variant, position in
					let reads = world.readRow(ofNode: Int(variants.node(of: variant)))
					return .init(channel: readTable[Int(reads[reads.startIndex + position])].channel)
				},
				edgeOffset: { graph.edgeOffset(of: $0) },
				seedOutcomes: seedOutcomes,
			)
			GenerationWork.record(variantsFolded, by: .findingSharedGraphOutcomes)
			let answerIsBeingBuilt = answers.isBeingBuilt
			let answerIsMadeAgain = answers.isMadeAgain
			let answerTexts = answers.texts
			let answerKeys = answers.keys
			let answerProperties = answers.answerProperties
			let answerKindPositions = answers.kinds.map(OnlyIfAvailableForm.position(of:))
			let answerIsInReadForm = answers.isInReadForm
			let outcomes = outcomeRounds.outcomes
			copy.changeFields { fields in
				fields.answerIsBeingBuilt = answerIsBeingBuilt
				fields.answerIsMadeAgain = answerIsMadeAgain
				fields.answerTexts = answerTexts
				fields.answerKeys = answerKeys
				fields.answerProperties = answerProperties
				fields.answerKindPositions = answerKindPositions
				fields.answerIsInReadForm = answerIsInReadForm
				fields.variants = variants
				fields.oneFunctionGroups = []
				fields.variantBuildsInSendableFunction = []
				fields.variantIsMadeSendableByClosingCall = []
				fields.dropsClosingOfVariantMetAgain = false
				fields.outcomes = outcomes
			}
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
			let joined = TypeFactsGraph.joinedFacts(of: finished.variants, seeds: seeds, forMockGeneration: copy.forMockGeneration, graph: copy.graph, edgeFacts: copy.edgeFacts, madeAgain: copy.madeAgain, cycleIDs: copy.cycleIDs, twins: copy.twins, readRow: copy.readRow(ofNode:))
			finished.oneFunctionGroups = joined.oneFunctionGroups
			finished.variantBuildsInSendableFunction = joined.variantBuildsInSendableFunction
			finished.variantIsMadeSendableByClosingCall = joined.variantIsMadeSendableByClosingCall
			finished.dropsClosingOfVariantMetAgain = joined.dropsClosingOfVariantMetAgain
			finished.madeAgainSetByNode = joined.madeAgainSetByNode
			finished.loopMembersSharedApart = joined.loopMembersSharedApart
			finished.loopMembersSharedApartMadeAgain = joined.loopMembersSharedApartMadeAgain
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
	/// Held by one reference, so that a world's build, its answers and the stores that keep it share it without copying each
	/// of its columns: its values never change once made.
	final class SeedInputs: Sendable {
		/// Inputs no world has made, which a caller that drops what a build hands out passes, made once.
		static let empty = SeedInputs()

		init(
			ids: TypeFactsWorldIDs = TypeFactsWorldIDs(interner: .empty),
			propertyLabels: TypeFactsSharedValues<Int32> = TypeFactsSharedValues<Int32>(),
			bindingsBefore: [Int32] = [],
			forms: (table: [OnlyIfAvailableForm], rows: BitRows) = ([], .empty),
			onlyIfAvailableReceivesByLabel: [[Int32: [Int32]]] = [],
			comparesForms: Bool = false,
			onlyIfAvailable: BitRows = .empty,
			onlyIfAvailableUnwrappedIncludingRequired: BitRows = .empty,
			firstFieldPositionByLabelByRunStart: [Int32: [String: Int32]] = [:],
			declaredPropertyFormsTextsByRecord: [ObjectIdentifier: [String]] = [:],
		) {
			self.ids = ids
			self.propertyLabels = propertyLabels
			self.bindingsBefore = bindingsBefore
			self.forms = forms
			self.onlyIfAvailableReceivesByLabel = onlyIfAvailableReceivesByLabel
			self.comparesForms = comparesForms
			self.onlyIfAvailable = onlyIfAvailable
			self.onlyIfAvailableUnwrappedIncludingRequired = onlyIfAvailableUnwrappedIncludingRequired
			self.firstFieldPositionByLabelByRunStart = firstFieldPositionByLabelByRunStart
			self.declaredPropertyFormsTextsByRecord = declaredPropertyFormsTextsByRecord
		}

		/// These inputs with `ids` in place of their own: a round's, whose seeds interned their properties after the graph's.
		func replacing(ids: TypeFactsWorldIDs) -> SeedInputs {
			SeedInputs(
				ids: ids,
				propertyLabels: propertyLabels,
				bindingsBefore: bindingsBefore,
				forms: forms,
				onlyIfAvailableReceivesByLabel: onlyIfAvailableReceivesByLabel,
				comparesForms: comparesForms,
				onlyIfAvailable: onlyIfAvailable,
				onlyIfAvailableUnwrappedIncludingRequired: onlyIfAvailableUnwrappedIncludingRequired,
				firstFieldPositionByLabelByRunStart: firstFieldPositionByLabelByRunStart,
				declaredPropertyFormsTextsByRecord: declaredPropertyFormsTextsByRecord,
			)
		}

		/// The world's IDs, every property a round's seeds name interned after the graph's own.
		let ids: TypeFactsWorldIDs
		/// Each node property's label, by the world's property ID.
		let propertyLabels: TypeFactsSharedValues<Int32>
		let bindingsBefore: [Int32]
		let forms: (table: [OnlyIfAvailableForm], rows: BitRows)
		let onlyIfAvailableReceivesByLabel: [[Int32: [Int32]]]
		/// Whether the build compares the forms of its properties, which the facts a round extends follow.
		let comparesForms: Bool
		let onlyIfAvailable: BitRows
		let onlyIfAvailableUnwrappedIncludingRequired: BitRows
		/// The first position of each label in each run of fill fields a call's fills share, by where the world lays the run
		/// out in its fill fields: the module's, made once (`PublicMockCall.FilledPlaceFieldRuns`).
		let firstFieldPositionByLabelByRunStart: [Int32: [String: Int32]]
		/// The texts of each declaration's forms (`TypeFactsRecordFacts.declaredPropertyFormsTexts`), by the identity of the
		/// record of each node the world's facts read its record's facts of: a node of no other record, a leaf or a
		/// frontier, has its record's texts spelled where the answers are made. Each key's record is alive while a node
		/// of the graph holds it.
		let declaredPropertyFormsTextsByRecord: [ObjectIdentifier: [String]]
	}

	/// What a world publishes of its IDs once it has given every property it reads one: its properties, the types and
	/// labels it gave IDs, and the lookup of a label's text, which the cycle parameters' order asks. A build reads it once
	/// it has interned its root's declarations.
	private struct PublishedIDs {
		init(_ ids: inout TypeFactsWorldIDs) {
			propertyTable = ids.publishedProperties()
			typeIDs = ids.typesGiven
			labelIDs = ids.labelsGiven
			let labelValues = ids.labelValues
			labelIDsByText = GenerationWork.Shared(TypeFactsLabelIDsByText(labels: ids.labelsGiven) { labelValues[Int($0)] })
		}

		let propertyTable: TypeFactsSharedValues<Property>
		let typeIDs: [Int32]
		let labelIDs: [Int32]
		let labelIDsByText: GenerationWork.Shared<TypeFactsLabelIDsByText>
	}

	/// The facts joined over every call into a variant, which only the final set of seeds decides.
	struct JoinedFacts {
		let oneFunctionGroups: [[Int]]
		let variantBuildsInSendableFunction: [Bool]
		let variantIsMadeSendableByClosingCall: [Bool]
		let dropsClosingOfVariantMetAgain: Bool
		let madeAgainSetByNode: [Int32]
		let loopMembersSharedApart: [Int32]
		let loopMembersSharedApartMadeAgain: [[Int32]]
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
		let formsAnswered: TypeFactsFormsAnswered?
	}

	private static func seedAnswers(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		seeds: [Seed]?,
		inputs: SeedInputs,
		reads: BitRows,
		readTable: TypeFactsSharedValues<Read>,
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
		readRows: ReadAndLabelColumns,
		mockRootPins: TypeFactsMockRootPins?,
		inlinePlaceBuilderAnswersByBinder: [Int32: [Int32: Bool]] = [:],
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
			// A mock root binds every label its tree reads from above it before its nodes (`mock()`'s parameters and the
			// overrides it binds), so what reaches a read from above the root is a value, never `nil` (rule A).
			rootHandsValues: forMockGeneration,
			seeds: seeds,
			inlinePlaceBuilderAnswersByBinder: inlinePlaceBuilderAnswersByBinder,
			forMockGeneration: forMockGeneration,
		)
		let joined = Self.joinedFacts(of: variants, seeds: seeds, forMockGeneration: forMockGeneration, graph: graph, edgeFacts: edgeFacts, madeAgain: madeAgain, cycleIDs: cycleIDs, twins: twins, readRow: readRows.readRow(ofNode:))
		let outcomes = Self.outcomes(of: variants, seeds: seeds, isBeingBuilt: answers.isBeingBuilt, graph: graph, readTable: readTable, readRows: readRows, answersCalls: mockRootPins != nil || (!forMockGeneration && seeds == nil), rootTakesMockValues: forMockGeneration, sourcePin: mockRootPins.flatMap { pins in
			Self.sourcePin(by: pins, variants: variants, graph: graph, edgeIsFill: edgeFacts.map(\.isFill), readTable: readTable, labels: inputs.ids.labelValues, properties: inputs.ids.propertyValues, onlyIfAvailableReceivesByLabel: inputs.onlyIfAvailableReceivesByLabel, readRows: readRows)
		})
		let formsAnswered: TypeFactsFormsAnswered? = if !forMockGeneration, TypeFactsCycleFacts.hasCycleFacts(graph: graph, twins: twins) {
			TypeFactsFormsAnswered(
				variantCount: variants.count,
				readsOf: { readRows.readRow(ofNode: Int(variants.node(of: Int($0)))) },
				formOf: { readTable[Int($0)].form },
				outcomes: outcomes,
			)
		} else {
			nil
		}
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
			formsAnswered: formsAnswered,
		)
	}

	/// The facts joined over every call into a variant, which only the final set of seeds decides: the twin groups and,
	/// over them, the `@Sendable` marks, each seed's variant marked where its caller builds it in a `@Sendable` function,
	/// the marks of the closing calls, and the set each node makes again.
	private static func joinedFacts(of variants: TypeFactsVariants, seeds: [Seed]?, forMockGeneration: Bool, graph: OrderedGraph<TypeFactsDeclaration>, edgeFacts: some Sequence<TypeFactsEdge>, madeAgain: MadeAgainEdges?, cycleIDs: [CycleID], twins: [Int32], readRow: (_ node: Int) -> ArraySlice<Int32>) -> JoinedFacts {
		let edgeOpens = edgeFacts.map(\.opens)
		let oneFunctionGroups = twinGroups(of: variants, cycleIDs: cycleIDs, twins: twins, isOnCycle: graph.isOnCycle, readRow: readRow)
		var initiallyMarked = [Int]()
		for (seed, variant) in zip(seeds ?? [], variants.seedVariants) where seed.buildsInSendableFunction {
			initiallyMarked.append(Int(variant))
		}
		let variantBuildsInSendableFunction = sendableMarks(of: variants, graph: graph, edgeOpens: edgeOpens, oneFunctionGroups: oneFunctionGroups, initiallyMarked: initiallyMarked)
		// Where the roots share what they build, which calls close a cycle differs from one root's tree to another's, so each
		// tree asks for its own (`TypeFactsTree.madeSendableByClosingCall`), and no mark holds for all of them. A world whose
		// every edge opens no `@Sendable` function marks nothing, and neither does one whose seeds call no variant yet.
		let mayMark = variants.count > 0 && !graph.rootsShareNodes && edgeOpens.contains { familyOfCall(opening: $0, callerFamily: .plain) == .sendable }
		let closingCalls = !mayMark ? nil : ClosingCalls(of: variants, in: graph, edgeOpens: edgeOpens, cycleIDs: cycleIDs, oneFunctionGroups: oneFunctionGroups)
		let rootVariants = seeds == nil ? variants.seedVariants.map(Int.init) : [0]
		var variantIsMadeSendableByClosingCall = [Bool](repeating: false, count: variants.count)
		var dropsClosingOfVariantMetAgain = false
		if let closingCalls {
			let entersLoopWithSendableWay = callsEnteringLoops(of: closingCalls)
			(variantIsMadeSendableByClosingCall, dropsClosingOfVariantMetAgain) = closingCallSendableMarks(of: closingCalls, rootVariants: rootVariants, entersLoopWithSendableWay: entersLoopWithSendableWay)
			if !forMockGeneration {
				let isBuiltInEachRound = variantsBuiltInEachRound(among: variantIsMadeSendableByClosingCall, of: variants, graph: graph, edgeOpens: edgeOpens, oneFunctionGroups: oneFunctionGroups)
				if isBuiltInEachRound.contains(true) {
					// A variant that a closing of the whole tree marks too stays marked. The entries of loops are not marked before
					// this walk: a library's type has a body for `@Sendable` functions beside its plain one, so the way into a loop
					// alone says nothing of the function that a closing call reaches.
					let marksOfWholeTree = closingCallSendableMarks(of: closingCalls.withoutFills, rootVariants: rootVariants, entersLoopWithSendableWay: [Bool](repeating: false, count: entersLoopWithSendableWay.count)).marks
					for variant in 0..<variants.count where isBuiltInEachRound[variant] && !marksOfWholeTree[variant] {
						variantIsMadeSendableByClosingCall[variant] = false
					}
				}
			}
		}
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
		// The members each member shared apart makes again under any of its parents, gathered in one pass over the variants.
		let sharedApart = membersSharedApart.sorted()
		var madeAgainBySharedApart = [Set<Int32>](repeating: [], count: sharedApart.count)
		if let madeAgain, !sharedApart.isEmpty {
			var indexByNode = [Int32: Int]()
			for (index, node) in sharedApart.enumerated() {
				indexByNode[node] = index
			}
			for variant in 0..<variants.count {
				if let index = indexByNode[variants.node(of: variant)] {
					madeAgainBySharedApart[index].formUnion(madeAgain.targets(ofSet: variants.madeAgainSet(of: variant)))
				}
			}
		}
		return JoinedFacts(
			oneFunctionGroups: oneFunctionGroups,
			variantBuildsInSendableFunction: variantBuildsInSendableFunction,
			variantIsMadeSendableByClosingCall: variantIsMadeSendableByClosingCall,
			dropsClosingOfVariantMetAgain: dropsClosingOfVariantMetAgain,
			madeAgainSetByNode: madeAgainSetByNode,
			loopMembersSharedApart: sharedApart,
			loopMembersSharedApartMadeAgain: madeAgainBySharedApart.map { $0.sorted() },
		)
	}

	/// Every variant's outcomes, from the root where `seeds` is `nil`, else, for the shared graph's rows, whose `seeds` are
	/// empty, from no seed: the shared graph's seeds offer their outcomes round by round (`TypeFactsOutcomes.Rounds.add`).
	private static func outcomes(of variants: TypeFactsVariants, seeds: [Seed]?, isBeingBuilt: [Bool], graph: OrderedGraph<TypeFactsDeclaration>, readTable: TypeFactsSharedValues<Read>, readRows: ReadAndLabelColumns, answersCalls: Bool, rootTakesMockValues: Bool, sourcePin: ((_ variant: Int, _ edgeIndex: Int, _ position: Int) -> TypeFactsOutcomes.Input.SourcePin)?) -> TypeFactsOutcomes {
		TypeFactsOutcomes(.init(
			variants: variants,
			cellRule: { variant, position in
				let reads = readRows.readRow(ofNode: Int(variants.node(of: variant)))
				return .init(channel: readTable[Int(reads[reads.startIndex + position])].channel)
			},
			isBeingBuilt: { isBeingBuilt[Int($0)] },
			// No call builds its callee in its caller's body until the edge facts say which edges open no function and the
			// layout gives the callee none: false costs only a parameter, where true could capture a function's local.
			buildsInCallersBody: { _, _ in false },
			edgeOffset: { graph.edgeOffset(of: $0) },
			hasRoot: seeds == nil,
			rootTakesMockValues: rootTakesMockValues,
			sourcePin: sourcePin,
			readsOnlyIfAvailable: !answersCalls ? nil : { variant, position in
				let reads = readRows.readRow(ofNode: Int(variants.node(of: variant)))
				let channel = readTable[Int(reads[reads.startIndex + position])].channel
				return channel == .optional || channel == .optionalValue
			},
			// Only a production world's calls ask whether every call answers a read `nil` (`everyCallAnswersNil(_:at:)`).
			isFill: !answersCalls || rootTakesMockValues ? nil : { graph.nodes[Int(variants.node(of: $0))].key.isFill },
		))
	}

	/// What the mock root's pins make of each source of a mock root's world (`TypeFactsOutcomes.Input.sourcePins`): a
	/// call's source of a read only if available of a label some required receive can pin is pinnable, and pinned at an
	/// edge that is no fill and not the root's edge to a child it promotes, whose caller's type requires the label in a
	/// form that pins every receive only if available of it beneath the callee. `nil` where the world pins nothing.
	private static func sourcePin(
		by pins: TypeFactsMockRootPins,
		variants: TypeFactsVariants,
		graph: OrderedGraph<TypeFactsDeclaration>,
		edgeIsFill: [Bool],
		readTable: TypeFactsSharedValues<Read>,
		labels: [String],
		properties: [Property],
		onlyIfAvailableReceivesByLabel: [[Int32: [Int32]]],
		readRows: ReadAndLabelColumns,
	) -> ((_ variant: Int, _ edgeIndex: Int, _ position: Int) -> TypeFactsOutcomes.Input.SourcePin)? {
		guard pins.pinsAnyReceive else { return nil }
		return { variant, edgeIndex, position in
			let node = Int(variants.node(of: variant))
			let edge = graph.edgeOffset(of: node) + edgeIndex
			let target = Int(graph.edgeTargets[edge])
			let reads = readRows.readRow(ofNode: target)
			let read = readTable[Int(reads[reads.startIndex + position])]
			guard read.channel == .optional || read.channel == .optionalValue, pins.isPinnable(labels[Int(read.label)]) else { return .unpinnable }
			guard !edgeIsFill[edge], node != 0 || !pins.isPromotedChild(target),
			      let receives = onlyIfAvailableReceivesByLabel[target][read.label],
			      !receives.isEmpty,
			      receives.allSatisfy({ pins.requiredReceive(of: node, pinsEveryReceiveOf: properties[Int($0)]) })
			else { return .pinnable }
			return .pinned
		}
	}

	private static func answers(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		reads: BitRows,
		readTable: TypeFactsSharedValues<Read>,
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
		rootHandsValues: Bool,
		seeds: [Seed]?,
		inlinePlaceBuilderAnswersByBinder: [Int32: [Int32: Bool]],
		forMockGeneration: Bool,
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
			rootHandsValues: rootHandsValues,
			inlinePlaceBuilderAnswersByBinder: inlinePlaceBuilderAnswersByBinder,
		)
		if let seeds {
			var worklist = TypeFactsVariants.Worklist(tracksOffered: true, rootSources: [], keepsCycleApartBeneathMember: true)
			table.run(seeds, on: &worklist, ids: inputs.ids, family: family)
			return (TypeFactsVariants(finishing: worklist, graph: graph), table)
		}
		let variants = TypeFactsVariants(
			graph: graph,
			reads: reads,
			rootAnswer: { table.rootAnswer(of: $0) },
			binding: { edge, readID in table.binding(at: edge, of: readID) },
			family: family,
			// Through a mutating call: a closure that calls the nonmutating `key` on the table it captures copies the whole
			// table for each call, retaining every column (Swift 6.2).
			key: { table.keyInPlace($0, $1, $2) },
			madeAgain: madeAgain,
			keepsCycleApartBeneathMember: forMockGeneration,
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
			reads: BitRows,
			readTable: TypeFactsSharedValues<Read>,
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
			rootHandsValues: Bool,
			inlinePlaceBuilderAnswersByBinder: [Int32: [Int32: Bool]] = [:],
		) {
			self.inlinePlaceBuilderAnswersByBinder = inlinePlaceBuilderAnswersByBinder
			var ids = inputs.ids
			let propertyLabels = inputs.propertyLabels
			let bindingsBefore = inputs.bindingsBefore
			let forms = inputs.forms
			let onlyIfAvailableReceivesByLabel = inputs.onlyIfAvailableReceivesByLabel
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
				let declaredForms = scope.sortedDeclaredPropertyForms
				let formsTexts = inputs.declaredPropertyFormsTextsByRecord[ObjectIdentifier(scope.identity)] ?? declaredForms.map(\.forms.spelledInOrder)
				for ((property, _), formsText) in zip(declaredForms, formsTexts) {
					guard let label = ids.existingID(ofLabel: property.label) else { continue }
					declarations[label, default: []].append((property, ids.existingID(of: property) ?? -1, formsText))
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
			var edgeTargets = [Int32]()
			for index in graph.nodes.indices {
				edgeTargets.append(contentsOf: graph.edges(from: index))
			}
			// Fills of one call share a run of fields, each a prefix of it (`PublicMockCall.FilledPlaceFieldRuns`), whose first
			// position of each label the module found once, and a fill reads its label's field where that position is in its
			// prefix. A fill of fields no call's run holds, a seam's, has its first field of each label found here.
			var longestFieldCountByStart = [Int32: Int32]()
			var fieldsByEdge = [Int: (start: Int32, count: Int32)]()
			for fill in fills {
				fieldsByEdge[Int(fill.edge)] = (fill.fieldStart, fill.fieldCount)
				guard inputs.firstFieldPositionByLabelByRunStart[fill.fieldStart] == nil else { continue }
				longestFieldCountByStart[fill.fieldStart] = max(longestFieldCountByStart[fill.fieldStart] ?? 0, fill.fieldCount)
			}
			let firstFieldPositionByLabelByRunStart = inputs.firstFieldPositionByLabelByRunStart
			let fillFieldLabelTexts = ids.labelValues
			let fillFieldPropertyTable = ids.publishedProperties()
			var fieldsByLabelByStart = [Int32: [Int32: (property: Property, id: Int32, position: Int32)]]()
			for (start, count) in longestFieldCountByStart {
				var fields = [Int32: (property: Property, id: Int32, position: Int32)]()
				for (offset, field) in fillFields[Int(start)..<Int(start + count)].enumerated() where fields[field.label] == nil {
					fields[field.label] = (fillFieldPropertyTable[Int(field.property)], field.property, Int32(offset))
				}
				fieldsByLabelByStart[start] = fields
			}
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
			// What the root is handed answers its reads of each label it is handed, as a declaration bound above the root's
			// edges: keyed as a binding of the same property is (rules 1 and 2), and never being built.
			// Each with its forms as an answer's text spells them, spelled once here rather than at each read of the label.
			var rootDeclarationByLabel = [Int32: (property: Property, id: Int32, forms: String)]()
			for declaration in rootDeclarations {
				if let label = ids.existingID(ofLabel: declaration.property.label), rootDeclarationByLabel[label] == nil {
					rootDeclarationByLabel[label] = (declaration.property, declaration.id, CycleParameter.spelledForms(providedBy: declaration.property))
				}
			}
			// Rule A's second stage: `nil` passes through an optional wrapper parameter as well as through the declared form's,
			// so where no answer in the declared form reaches a read and a wrapper of its value does, `nil` keys with the
			// wrapper (the lazy one where both kinds reach), and its call shares that wrapper's function. What reaches a read is
			// folded over the reads it passes through to, beneath the call: down from every binding, then up the edges that
			// bind nothing for it, to a fixed point over cycles. Bits: 1 the declared form, 2 a lazy wrapper, 4 a Sendable lazy
			// wrapper, 8 `nil`.
			// By read, looked up as asked: the table holds the reads of every world of the module, so mapping it whole would
			// grow each world with the module.
			let isOptionalRead = OptionalReads(readTable: readTable)
			// Each node's optional reads from above get a slot; `slotByRank` holds a node's slots by the rank of each of its
			// reads from above, -1 for a read of another channel.
			var rankOffsets = [Int32](repeating: 0, count: graph.nodes.count + 1)
			var slotByRank = [Int32]()
			var slotCount: Int32 = 0
			for node in graph.nodes.indices {
				reads.forEachColumn(inRow: node) { read, _ in
					if isOptionalRead[Int(read)] {
						slotByRank.append(slotCount)
						slotCount += 1
					} else {
						slotByRank.append(-1)
					}
				}
				rankOffsets[node + 1] = Int32(slotByRank.count)
			}
			// Each call that fills a place, whose `nil` keys apart from a value (`optionalParameterKeyFillingCall`): an edge from
			// it carries fields (`fieldsByEdge`). So does each node that reaches one through its edges, whose `nil` reaches the
			// filled call passed through.
			var reachesFillingCall = [Bool](repeating: false, count: graph.nodes.count)
			var edgeStart = 0
			for node in graph.nodes.indices {
				let edgeEnd = edgeStart + graph.edges(from: node).count
				reachesFillingCall[node] = (edgeStart..<edgeEnd).contains { fieldsByEdge[$0] != nil }
				edgeStart = edgeEnd
			}
			let isFillingCall = reachesFillingCall
			var callersToVisit = graph.nodes.indices.filter { reachesFillingCall[$0] }
			var callersByNode = [[Int]](repeating: [], count: graph.nodes.count)
			for node in graph.nodes.indices {
				for target in graph.edges(from: node) {
					callersByNode[Int(target)].append(node)
				}
			}
			while let node = callersToVisit.popLast() {
				for caller in callersByNode[node] where !reachesFillingCall[caller] && !graph.isOnCycle(caller) {
					reachesFillingCall[caller] = true
					callersToVisit.append(caller)
				}
			}
			self.reachesFillingCall = reachesFillingCall
			fixed = Fixed(graph: graph, reads: reads, readTable: readTable, nodeProperties: nodeProperties, propertyLabels: propertyLabels, bindings: bindings, bindingOffsets: bindingOffsets, bindingsBefore: bindingsBefore, forms: forms, onlyIfAvailableReceivesByLabel: onlyIfAvailableReceivesByLabel, propertyFacts: propertyFacts, madeAgain: madeAgain, sourceByEdge: sourceByEdge, declarationsByLabelByNode: declarationsByLabelByNode, edgeTargets: edgeTargets, fieldsByEdge: fieldsByEdge, fieldsByLabelByStart: fieldsByLabelByStart, fillFields: fillFields, firstFieldPositionByLabelByRunStart: firstFieldPositionByLabelByRunStart, fillFieldLabelTexts: fillFieldLabelTexts, fillFieldPropertyTable: fillFieldPropertyTable, reboundByLabelBySet: reboundByLabelBySet, rootDeclarationByLabel: rootDeclarationByLabel, isOptionalRead: isOptionalRead, rankOffsets: rankOffsets, slotByRank: slotByRank)
			self.ids = ids
			var reaching = [UInt8](repeating: 0, count: Int(slotCount))
			// What each edge's optional reads are bound to, by slot of the target, and the caller's slot each passes through.
			var edgeClasses = [(target: Int, slot: Int, bound: UInt8, passedFrom: Int?, isFill: Bool)]()
			var edgeIndex = 0
			for node in graph.nodes.indices {
				// The node's own optional reads and their slots, which each of its edges' reads are looked up in.
				let slotByOwnRead = Dictionary(optionalSlots(of: node), uniquingKeysWith: { first, _ in first })
				for target in graph.edges(from: node) {
					let edge = edgeIndex
					edgeIndex += 1
					for (read, slot) in optionalSlots(of: Int(target)) {
						if let bound = binding(at: edge, of: read) {
							// A binding answered none passes `nil`, as a read nothing answers does.
							edgeClasses.append((Int(target), slot, bound.answer < 0 ? (bound.answer == Self.nilOfAFillField ? 1 : 8) : bit(of: bound.answer), nil, fieldsByEdge[edge] != nil))
						} else if let callerSlot = slotByOwnRead[read] {
							edgeClasses.append((Int(target), slot, 0, callerSlot, fieldsByEdge[edge] != nil))
						} else {
							// A mock root hands its own calls a value for every label its tree reads from above it (`rootHandsValues`),
							// as its slots say. Only the root's own edges: a read of any other node with no slot of its caller's is
							// beneath a declaration of its label, which hides what the root hands, so `nil` reaches it.
							edgeClasses.append((Int(target), slot, node == 0 && hasRoot && rootHandsValues ? 1 : 8, nil, false))
						}
					}
				}
			}
			// The root's slots come first: what the root is handed answers its own reads, and nothing answers the rest, but in a
			// mock root's world, whose root binds a value for each of them (`rootHandsValues`). The
			// shared graph has no root: its seeds' reads are answered by the calls into it, and the table shares nothing whose
			// `nil` keys apart (`MockWorldsTable`).
			for root in hasRoot ? graph.rootNodes : [] {
				for read in reads.columns(inRow: root) {
					guard let slot = optionalSlot(of: read, in: root) else { continue }
					reaching[slot] = if let bound = rootAnswer(of: read) {
						bit(of: bound.answer)
					} else if rootHandsValues {
						// A mock root's parameter or override: a value of the declared form, which no wrapper's optional
						// parameter takes, so a call it reaches keys apart from a wrapper's.
						1
					} else {
						8
					}
				}
			}
			// Each slot is read again only after what reaches it grew, so a fold over the passes grows with them, never with the
			// levels a read passes through.
			let callees = SlotPasses(slotCount: Int(slotCount), passes: edgeClasses.lazy.compactMap { edge in edge.passedFrom.map { ($0, edge.slot) } })
			let callers = SlotPasses(slotCount: Int(slotCount), passes: edgeClasses.lazy.compactMap { edge in edge.passedFrom.map { (edge.slot, $0) } })
			for edge in edgeClasses {
				reaching[edge.slot] |= edge.bound
			}
			callees.join(&reaching)
			var beneath = reaching
			// A fill's function takes no optional wrapper of a label its call passes through: only its case binds one, so a
			// wrapper beneath a fill keys no `nil` that reaches its call alike (graph fuzzer seed 4686: a case binding the
			// wrapper and one binding nothing, whose fill spells `nil`, as 2.4.6 does).
			SlotPasses(slotCount: Int(slotCount), passes: edgeClasses.lazy.compactMap { edge in edge.isFill ? nil : edge.passedFrom.map { (edge.slot, $0) } })
				.join(&beneath)
			self.beneath = beneath
			// Each slot whose read passes through to a filled call: the filled calls' own slots, then up the edges that pass the
			// read through unbound, to a fixed point over cycles.
			var passesToFillingCall = [Bool](repeating: false, count: Int(slotCount))
			for node in graph.nodes.indices where isFillingCall[node] {
				for rank in rankOffsets[node]..<rankOffsets[node + 1] where slotByRank[Int(rank)] >= 0 {
					passesToFillingCall[Int(slotByRank[Int(rank)])] = true
				}
			}
			callers.join(&passesToFillingCall)
			// Each slot whose read passes through to a node on a cycle, whose one function takes the label as a parameter both
			// laps pass: a `nil` keyed apart there must key as the cycle's values do, which only a value's key can
			// (`valueKeysWithFillingCallNil`).
			var passesToCycle = [Bool](repeating: false, count: Int(slotCount))
			for node in graph.nodes.indices where graph.isOnCycle(node) {
				for rank in rankOffsets[node]..<rankOffsets[node + 1] where slotByRank[Int(rank)] >= 0 {
					passesToCycle[Int(slotByRank[Int(rank)])] = true
				}
			}
			callers.join(&passesToCycle)
			self.passesToCycle = passesToCycle
			// Each slot a `nil` keyed apart for a filled call (`optionalParameterKeyFillingCall`) reaches: the slots of a node
			// reaching a filled call that `nil` reaches, then down the edges that pass the read through unbound, to a fixed point
			// over cycles. A value bound at a call of such a slot keys with that `nil`: a cycle's node reached both ways has one
			// function, which takes the label as a parameter either route passes
			// (generate_handsFillTheValueItsCaseCarries_whenFillBuildingCalledTypeAgainAlsoEntersCycleWhoseFunctionTakesParameter).
			var reachedByFillingCallNil = [Bool](repeating: false, count: Int(slotCount))
			for node in graph.nodes.indices where reachesFillingCall[node] {
				for rank in rankOffsets[node]..<rankOffsets[node + 1] where slotByRank[Int(rank)] >= 0 {
					let slot = Int(slotByRank[Int(rank)])
					reachedByFillingCallNil[slot] = reaching[slot] & 8 != 0 && passesToFillingCall[slot] && !passesToCycle[slot]
				}
			}
			callees.join(&reachedByFillingCallNil)
			// Of the slots that `nil` reaches, those a value reaches bound at a call that is no fill's, whose read reaches no
			// filled call: a filled call handed `nil` and one handed a value read apart, as does a fill whose case binds the
			// value.
			var valueKeysWithFillingCallNil = [Bool](repeating: false, count: Int(slotCount))
			for edge in edgeClasses where reachedByFillingCallNil[edge.slot] && !passesToFillingCall[edge.slot] && !edge.isFill && edge.bound & 7 != 0 {
				valueKeysWithFillingCallNil[edge.slot] = true
			}
			self.valueKeysWithFillingCallNil = valueKeysWithFillingCallNil
			self.passesToFillingCall = passesToFillingCall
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
				key: { keyInPlace($0, $1, $2) },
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
			for readID in reads.columns(inRow: node) {
				let read = readTable[Int(readID)]
				// A seed carries a key and an outcome for every read of its declaration from above, since its frontier's reads
				// are this graph's; a read it carried none for would take none, and no class.
				let seedRead = Seed.Read(channel: read.channel, label: read.label >= 0 ? ids.labelValues[Int(read.label)] : nil)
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
			CycleParameter.spelledForms(providedBy: property)
		}

		/// The answer the target of `edge` binds at its top for a read of a label it rebinds there, or `nil` for any other
		/// read. Its text names the member's node, and it keys as the wrapper alone (rule 2), as a wrapper being built
		/// does: a body beneath the member reads a wrapper either way. What tells the member's variants apart is the set
		/// they make again (`TypeFactsVariants`), never a key, so a member under a loop and the same node built off it
		/// are two variants while the bodies beneath them are one.
		private mutating func madeAgainAnswer(at edge: Int, for read: Read, readID: Int32) -> VariantBinding? {
			guard let madeAgain else {
				return nil
			}
			let set = madeAgain.set(ofEdge: edge)
			guard set != 0, read.channel != .mock, let declaration = reboundByLabelBySet[Int(set) - 1][read.label], !declaration.isMembersOwnLabel || declaration.node != edgeTargets[edge] else {
				return nil
			}
			guard read.form < 0 || propertyFacts.provides(declaration.property, aFormReadBy: read.form) else {
				return VariantBinding(answer: -1, declaration: edgeTargets[edge])
			}
			let answered = RowPair(first: set, second: readID)
			if let known = madeAgainAnswers[answered] {
				return VariantBinding(answer: known, declaration: edgeTargets[edge])
			}
			let keyText = "\(read.channel.name) \(declaration.forms)"
			let id = answer(text: "\(keyText) made again as node \(declaration.node)", beingBuilt: false, madeAgain: true, keyText: keyText, kind: declaration.kind, property: declaration.property)
			madeAgainAnswers[answered] = id
			GenerationWork.record(1, by: .spellingAnswersMadeAgain)
			return VariantBinding(answer: id, declaration: edgeTargets[edge])
		}

		/// The answers of a set of members made again (`first`), by the read (`second`). One set answers one read alike at every
		/// edge that makes it again, and a loop's edges ask it once per call and read, so its text is spelled once.
		private var madeAgainAnswers = [RowPair: Int32]()

		/// What a fill's field answers a read of a form it does not provide: `nil`, keyed as a value of the form read, so that
		/// the fill's own places, which take no parameter, stay apart from a place whose function takes a wrapper.
		static let nilOfAFillField: Int32 = -2

		mutating func binding(at edge: Int, of readID: Int32) -> VariantBinding? {
			// Every read the graph interns asks about a label: `ownReads` makes only value, optional, alias and mock reads, and
			// no edge answers a mock read.
			let read = readTable[Int(readID)]
			guard read.channel != .mock else {
				return nil
			}
			guard read.channel != .inlinePlaceBuilder else {
				return inlinePlaceBuilderBinding(at: edge, of: read)
			}
			// A member's rebinding at its top answers every read of the label from beneath it, before what its parent
			// binds, its own label's included: a loop of one makes its own wrapper again.
			if let rebinding = madeAgainAnswer(at: edge, for: read, readID: readID) {
				return rebinding
			}
			let node = Int(sourceByEdge[edge])
			if let fields = fieldsByEdge[edge], let field = fillField(at: fields, labeled: read.label) {
				if read.form >= 0, !propertyFacts.provides(propertyFacts.unwrapped[Int(field.id)], aFormReadBy: read.form),
				   // A deferred optional parameter's memo, `LazilyInstantiated<X?>`, is read as `memo.instance`. A wrapper of an
				   // optional that a type declares provides only itself (`lazily-instantiated.md`).
				   !field.isMemo || field.property.typeDescription.unwrapped.lazilyInstantiatedInstanceType?.unwrapped != fillFieldPropertyTable[Int(read.form)].typeDescription
				{
					return VariantBinding(answer: Self.nilOfAFillField, declaration: Int32(node))
				}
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
			// A read only if available is answered none, where the tree passes `nil` (`Property.formsReadByOnlyIfAvailableReceive`):
			// by the declaration being built, but an instantiator, which a loop of builders makes again at the top of the
			// callee's function and so answers as the rebinding does (rule 2), and by a declaration that provides no form any
			// receive of the label beneath reads, which hides every declaration farther up. A declaration bound after the edge
			// answers nothing, and the node's bindings hide the read from above it, so it is answered none too
			// (`TypeFactsVariants`).
			if read.channel == .optional || read.channel == .optionalValue {
				guard !beingBuilt || declaration.property.propertyType.isAnyInstantiator else {
					return VariantBinding(answer: -1, declaration: Int32(node))
				}
				// A production world's read names its one form; a mock world's asks for the label in any form beneath, a
				// deliberate gap (`Read.form`).
				if read.form >= 0 {
					guard propertyFacts.provides(property, aFormReadBy: read.form) else { return VariantBinding(answer: -1, declaration: Int32(node)) }
				} else if let receives = onlyIfAvailableReceivesByLabel[target][read.label],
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
				inReadForm = read.form < 0 || fillFieldPropertyTable[Int(read.form)].propertyType == kind
				if read.form < 0 {
					forms.rows.forEachColumn(inRow: target) { form, _ in
						if forms.table[Int(form)].label == read.label, forms.table[Int(form)].kind != OnlyIfAvailableForm.position(of: kind) {
							inReadForm = false
						}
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

		/// What a public mock of another module built inline binds at `edge`, one of its own, for its places' read of their
		/// builder: `mock()`'s builder where its module cannot see the type the place instantiates, none where it can, which
		/// hides the read from above as a declaration of its label does; `nil` from any other node, whose caller's answer
		/// passes through. The answer is the builder's, alike beneath every public mock that reads it, so it keys apart only
		/// routes that read another builder: the hole type is the read's label, and the family the variant's.
		private mutating func inlinePlaceBuilderBinding(at edge: Int, of read: Read) -> VariantBinding? {
			let node = sourceByEdge[edge]
			guard let readsBuilder = inlinePlaceBuilderAnswersByBinder[node]?[read.label] else { return nil }
			guard readsBuilder else { return VariantBinding(answer: -1, declaration: node) }
			let text = "\(read.channel.name) mock()'s builder"
			return VariantBinding(answer: answer(text: text, beingBuilt: false, keyText: text, kind: .constant, property: -1), declaration: node)
		}

		/// What the root is handed for a read of a label it is handed, as a declaration bound above the root's edges, or
		/// `nil` for any other read.
		mutating func rootAnswer(of readID: Int32) -> VariantBinding? {
			let read = readTable[Int(readID)]
			guard read.channel != .mock, let declaration = rootDeclarationByLabel[read.label] else { return nil }
			let kind = declaration.property.propertyType
			let declarationForms = declaration.forms
			// Only a seam's own root is handed a label, as a parameter of its signature, which provides every form the seam's tree
			// receives (two forms no one parameter provides are an error): a read only if available is never answered none.
			let inReadForm = kind.isLazilyInstantiated && read.form >= 0 && fillFieldPropertyTable[Int(read.form)].propertyType == kind
			let text = "\(read.channel.name) \(declarationForms)\(inReadForm ? " in the form read" : "")"
			return VariantBinding(answer: answer(text: text, beingBuilt: false, keyText: text, kind: kind, property: declaration.id, inReadForm: inReadForm), declaration: 0)
		}

		/// Each optional read `node` makes from above, with its slot.
		private func optionalSlots(of node: Int) -> [(read: Int32, slot: Int)] {
			zip(reads.columns(inRow: node), slotByRank[Int(rankOffsets[node])..<Int(rankOffsets[node + 1])]).compactMap { read, slot in
				slot < 0 ? nil : (read, Int(slot))
			}
		}

		/// The slot of `read` among `node`'s optional reads from above, nil where it reads no such read.
		private func optionalSlot(of read: Int32, in node: Int) -> Int? {
			guard isOptionalRead[Int(read)], let rank = reads.rank(of: read, inRow: node) else { return nil }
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

		/// `key`, a value's at a call of `target` for `read`, as the `nil` keyed apart for a filled call that reaches the
		/// same slot keys (`valueKeysWithFillingCallNil`), where both are the one optional parameter.
		private func keyedWithFillingCallNil(_ key: Int32, of read: Int32, at target: Int32) -> Int32 {
			guard key == optionalParameterKey, let slot = optionalSlot(of: read, in: Int(target)), valueKeysWithFillingCallNil[slot] else { return key }
			return optionalParameterKeyFillingCall
		}

		/// Whether `read`'s slot at `target` passes the read through to a filled call: a `nil` keyed apart there reaches the call.
		/// A `nil` that passes through to a node on a cycle keys as `nilKey(of:at:)` does: the cycle's one function takes the
		/// label as a parameter that both laps pass, so a `nil` keyed apart would split the laps' reads of it.
		private func passesToFillingCall(_ read: Int32, at target: Int32) -> Bool {
			guard let slot = optionalSlot(of: read, in: Int(target)) else { return true }
			return passesToFillingCall[slot] && !passesToCycle[slot]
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

		/// `key`, for a closure that holds the table in place: `answers(of:…)` and `run(_:on:ids:family:)` hand it to the
		/// worklist.
		mutating func keyInPlace(_ readID: Int32, _ answer: Int32, _ target: Int32) -> Int32 {
			key(readID, answer, target)
		}

		func key(_ readID: Int32, _ answer: Int32, _ target: Int32) -> Int32 {
			switch readTable[Int(readID)].channel {
			case .optional, .optionalValue:
				// Rule 1, where a value or wrapper still being built is passed `nil`, as a read nothing answers is: whichever
				// twin the path entered, and wherever else the label is bound (rule 3, case 2).
				// An answer already in the form every receive of the label declares passes through the one optional
				// parameter `nil` passes through: only a wrapper answering a read of its value keys apart. The form is the
				// read's, never a place's, so which places a type has, and their order, decide nothing.
				if answer == Self.nilOfAFillField {
					optionalParameterKey
				} else if answer >= 0, !(isBeingBuilt[Int(answer)] && isTwin(kinds[Int(answer)])),
				          !isInReadForm[Int(answer)]
				{
					keyedWithFillingCallNil(optionalParameterKey(of: kinds[Int(answer)]), of: readID, at: target)
				} else if answer >= 0, isInReadForm[Int(answer)] {
					keyedWithFillingCallNil(optionalParameterKey, of: readID, at: target)
				} else if reachesFillingCall[Int(target)], passesToFillingCall(readID, at: target) {
					optionalParameterKeyFillingCall
				} else {
					nilKey(of: readID, at: target)
				}
			case .alias:
				// An alias's text follows only the form of the declaration it is bound to: the value itself, or a lazy
				// wrapper's instance.
				answer < 0 ? answer : optionalParameterKey(of: kinds[Int(answer)])
			case .value, .madeAgain, .mock, .carrier, .fill, .family, .override, .inlinePlaceBuilder:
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

		/// What the table reads and never changes, held once: a copy of the table, which the walk makes, retains it alone.
		private final class Fixed: Sendable {
			init(graph: OrderedGraph<TypeFactsDeclaration>, reads: BitRows, readTable: TypeFactsSharedValues<Read>, nodeProperties: [Int32], propertyLabels: TypeFactsSharedValues<Int32>, bindings: [TypeFactsWorldBinding], bindingOffsets: [Int32], bindingsBefore: [Int32], forms: (table: [OnlyIfAvailableForm], rows: BitRows), onlyIfAvailableReceivesByLabel: [[Int32: [Int32]]], propertyFacts: TypeFactsPropertyFacts, madeAgain: MadeAgainEdges?, sourceByEdge: [Int32], declarationsByLabelByNode: [[Int32: [(property: Property, worldProperty: Int32, forms: String)]]], edgeTargets: [Int32], fieldsByEdge: [Int: (start: Int32, count: Int32)], fieldsByLabelByStart: [Int32: [Int32: (property: Property, id: Int32, position: Int32)]], fillFields: [TypeFactsFillField], firstFieldPositionByLabelByRunStart: [Int32: [String: Int32]], fillFieldLabelTexts: [String], fillFieldPropertyTable: TypeFactsSharedValues<Property>, reboundByLabelBySet: [[Int32: Rebound]], rootDeclarationByLabel: [Int32: (property: Property, id: Int32, forms: String)], isOptionalRead: OptionalReads, rankOffsets: [Int32], slotByRank: [Int32]) {
				self.graph = graph
				self.reads = reads
				self.readTable = readTable
				self.nodeProperties = nodeProperties
				self.propertyLabels = propertyLabels
				self.bindings = bindings
				self.bindingOffsets = bindingOffsets
				self.bindingsBefore = bindingsBefore
				self.forms = forms
				self.onlyIfAvailableReceivesByLabel = onlyIfAvailableReceivesByLabel
				self.propertyFacts = propertyFacts
				self.madeAgain = madeAgain
				self.sourceByEdge = sourceByEdge
				self.declarationsByLabelByNode = declarationsByLabelByNode
				self.edgeTargets = edgeTargets
				self.fieldsByEdge = fieldsByEdge
				self.fieldsByLabelByStart = fieldsByLabelByStart
				self.fillFields = fillFields
				self.firstFieldPositionByLabelByRunStart = firstFieldPositionByLabelByRunStart
				self.fillFieldLabelTexts = fillFieldLabelTexts
				self.fillFieldPropertyTable = fillFieldPropertyTable
				self.reboundByLabelBySet = reboundByLabelBySet
				self.rootDeclarationByLabel = rootDeclarationByLabel
				self.isOptionalRead = isOptionalRead
				self.rankOffsets = rankOffsets
				self.slotByRank = slotByRank
			}

			let graph: OrderedGraph<TypeFactsDeclaration>
			let reads: BitRows
			let readTable: TypeFactsSharedValues<Read>
			let nodeProperties: [Int32]
			let propertyLabels: TypeFactsSharedValues<Int32>
			let bindings: [TypeFactsWorldBinding]
			let bindingOffsets: [Int32]
			let bindingsBefore: [Int32]
			let forms: (table: [OnlyIfAvailableForm], rows: BitRows)
			let onlyIfAvailableReceivesByLabel: [[Int32: [Int32]]]
			let propertyFacts: TypeFactsPropertyFacts
			let madeAgain: MadeAgainEdges?
			let sourceByEdge: [Int32]
			let declarationsByLabelByNode: [[Int32: [(property: Property, worldProperty: Int32, forms: String)]]]
			let edgeTargets: [Int32]
			let fieldsByEdge: [Int: (start: Int32, count: Int32)]
			let fieldsByLabelByStart: [Int32: [Int32: (property: Property, id: Int32, position: Int32)]]
			let fillFields: [TypeFactsFillField]
			let firstFieldPositionByLabelByRunStart: [Int32: [String: Int32]]
			let fillFieldLabelTexts: [String]
			let fillFieldPropertyTable: TypeFactsSharedValues<Property>
			let reboundByLabelBySet: [[Int32: Rebound]]
			let rootDeclarationByLabel: [Int32: (property: Property, id: Int32, forms: String)]
			let isOptionalRead: OptionalReads
			let rankOffsets: [Int32]
			let slotByRank: [Int32]
		}

		private let fixed: Fixed

		/// Whether each node is a call that fills a place, or reaches one through its edges (`optionalParameterKeyFillingCall`).
		private let reachesFillingCall: [Bool]

		/// What each public mock of another module built inline binds of its places' builders, by node and label: whether its
		/// places read `mock()`'s builder (`TypeFactsInlinePlaceBuilderReads.answersByBinder`). Empty in every world that
		/// reads no builder from above.
		private let inlinePlaceBuilderAnswersByBinder: [Int32: [Int32: Bool]]

		private var graph: OrderedGraph<TypeFactsDeclaration> {
			fixed.graph
		}

		private var reads: BitRows {
			fixed.reads
		}

		private var readTable: TypeFactsSharedValues<Read> {
			fixed.readTable
		}

		/// The graph's IDs, which every binding, child property and declaration is among; a seed's properties are looked up
		/// in the IDs its round is handed.
		private var ids: TypeFactsWorldIDs
		private var nodeProperties: [Int32] {
			fixed.nodeProperties
		}

		private var propertyLabels: TypeFactsSharedValues<Int32> {
			fixed.propertyLabels
		}

		private var bindings: [TypeFactsWorldBinding] {
			fixed.bindings
		}

		private var bindingOffsets: [Int32] {
			fixed.bindingOffsets
		}

		private var bindingsBefore: [Int32] {
			fixed.bindingsBefore
		}

		private var forms: (table: [OnlyIfAvailableForm], rows: BitRows) {
			fixed.forms
		}

		private var onlyIfAvailableReceivesByLabel: [[Int32: [Int32]]] {
			fixed.onlyIfAvailableReceivesByLabel
		}

		private var propertyFacts: TypeFactsPropertyFacts {
			fixed.propertyFacts
		}

		private var madeAgain: MadeAgainEdges? {
			fixed.madeAgain
		}

		private var sourceByEdge: [Int32] {
			fixed.sourceByEdge
		}

		private var declarationsByLabelByNode: [[Int32: [(property: Property, worldProperty: Int32, forms: String)]]] {
			fixed.declarationsByLabelByNode
		}

		private var edgeTargets: [Int32] {
			fixed.edgeTargets
		}

		/// Each fill edge's run of `fillFields`: where it starts and how many of its fields the fill binds.
		private var fieldsByEdge: [Int: (start: Int32, count: Int32)] {
			fixed.fieldsByEdge
		}

		/// The first field of each label in each run of `fillFields`, by where the run starts, with its position in the run.
		private var fieldsByLabelByStart: [Int32: [Int32: (property: Property, id: Int32, position: Int32)]] {
			fixed.fieldsByLabelByStart
		}

		/// The world's fill fields, which a fill of a call's run reads at its label's first position in the run.
		private var fillFields: [TypeFactsFillField] {
			fixed.fillFields
		}

		/// The module's first position of each label in each run of a call's fill fields, by where the run starts.
		private var firstFieldPositionByLabelByRunStart: [Int32: [String: Int32]] {
			fixed.firstFieldPositionByLabelByRunStart
		}

		/// The world's label texts and properties when the table is made, which name every fill field and every read's label.
		private var fillFieldLabelTexts: [String] {
			fixed.fillFieldLabelTexts
		}

		private var fillFieldPropertyTable: TypeFactsSharedValues<Property> {
			fixed.fillFieldPropertyTable
		}

		/// The first field labeled `label` among a fill's `fields`, with its property and the world's ID of it.
		private func fillField(at fields: (start: Int32, count: Int32), labeled label: Int32) -> (property: Property, id: Int32, isMemo: Bool)? {
			if let firstPositionByLabel = firstFieldPositionByLabelByRunStart[fields.start] {
				guard let position = firstPositionByLabel[fillFieldLabelTexts[Int(label)]], position < fields.count else { return nil }
				let field = fillFields[Int(fields.start + position)]
				return (fillFieldPropertyTable[Int(field.property)], field.property, field.isMemo)
			} else {
				guard let field = fieldsByLabelByStart[fields.start]?[label], field.position < fields.count else { return nil }
				return (field.property, field.id, fillFields[Int(fields.start + field.position)].isMemo)
			}
		}

		private var reboundByLabelBySet: [[Int32: Rebound]] {
			fixed.reboundByLabelBySet
		}

		private var rootDeclarationByLabel: [Int32: (property: Property, id: Int32, forms: String)] {
			fixed.rootDeclarationByLabel
		}

		private var isOptionalRead: OptionalReads {
			fixed.isOptionalRead
		}

		/// Whether a read is of an optional channel, by its ID.
		struct OptionalReads: Sendable {
			let readTable: TypeFactsSharedValues<Read>

			subscript(read: Int) -> Bool {
				readTable[read].channel == .optional || readTable[read].channel == .optionalValue
			}
		}

		/// Each node's optional reads from above, by slot: `slotByRank` holds a node's slots by the rank of each of its reads
		/// from above, from `rankOffsets`, -1 for a read of another channel.
		private var rankOffsets: [Int32] {
			fixed.rankOffsets
		}

		private var slotByRank: [Int32] {
			fixed.slotByRank
		}

		/// What reaches each slot, beneath its call too (rule A's bits).
		private var beneath = [UInt8]()

		/// Whether a value bound at a call of each slot keys as the `nil` keyed apart for a filled call that reaches the slot
		/// too (`optionalParameterKeyFillingCall`).
		private var valueKeysWithFillingCallNil = [Bool]()

		/// Whether the read of each slot passes through to a filled call, unbound on the way.
		private var passesToFillingCall = [Bool]()

		/// Whether the read of each slot passes through to a node on a cycle, unbound on the way.
		private var passesToCycle = [Bool]()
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
		storage.fields.graph
	}

	/// Whether the world is a mock root's.
	var forMockGeneration: Bool {
		storage.fields.forMockGeneration
	}

	/// Whether the graph has a root, declaration 0 with variant 0: every world's graph but the mock worlds' shared graph,
	/// whose variants start from seeds (`MockWorldsSharedGraph`).
	var hasRoot: Bool {
		storage.fields.hasRoot
	}

	/// Whether the world's holes are places: a seam's own tree, or a public mock's.
	var holesArePlaces: Bool {
		storage.fields.holesArePlaces
	}

	/// What a mock root’s lowering names that the node records of its world read (`NodeRecordSources`). Its names apart
	/// are set once the world is made, from the world’s edges from the root (`MockLowering.rootLevelNames(of:besideNamesTaken:renamesAbove:)`).
	var mockRootNames: MockRootNames {
		get { storage.fields.mockRootNames }
		set { changeFields { $0.mockRootNames = newValue } }
	}

	/// The call parts of the module's filled calls of other modules' public mocks that a mock root's world reads rather
	/// than makes (`MockWorldsGraph.callParts`): set by the root's lowering, empty in every other world.
	/// The dispatchers of `call`, a node that passes fills, as the tree declares them where no enclosing call declares one
	/// of their enums, named apart from any call's names: made once for the call's record however many worlds and passes
	/// read them (`TypeFactsRecordFacts.ByRecord.callDispatchers(of:)`). `nil` for a node that passes no fill.
	func callDispatchers(ofCall call: DeclarationID) -> [ScopeGenerator.FillDispatcher]? {
		storage.fields.callDispatchers.dispatchers(ofCall: call)
	}

	var publicMockCallParts: MockWorldsCallParts {
		get { storage.fields.publicMockCallParts }
		set { changeFields { $0.publicMockCallParts = newValue } }
	}

	/// What each node's subtree reads from above it, by read ID.
	var reads: BitRows {
		storage.fields.reads
	}

	/// Each node's kind: the form of the property it is built as.
	var kinds: TypeFactsNodeKinds {
		TypeFactsNodeKinds(rows: storage.fields.edgeRows)
	}

	/// Whether the world is a mock root's (`forMockGeneration`).
	var isMockWorld: Bool {
		forMockGeneration
	}

	/// How each node's type comes to exist.
	var constructions: TypeFactsNodeConstructions {
		TypeFactsNodeConstructions(rows: storage.fields.edgeRows)
	}

	/// The arguments of the construction of `declaration`'s scope that are fields of its mock configuration
	/// (`NodeRecords.mockConfigurationFieldArguments(of:builtBy:)`), found once per scope and construction of the world.
	func mockConfigurationFieldArguments(of declaration: DeclarationID) -> [(position: Int, argument: Initializer.Argument)] {
		storage.fields.mockConfigurationFieldArguments.arguments(of: declaration)
	}

	/// The world's ID of the property each node is built as, or -1 for the root.
	var nodeProperties: [Int32] {
		storage.fields.nodeProperties
	}

	/// The world's ID of the type each node builds: a leaf's, the type its property instantiates.
	var builtTypes: [Int32] {
		storage.fields.builtTypes
	}

	/// The position among its scope's properties to generate of the property edge `edge` builds, `nil` for a fill's
	/// edge. A mock root can list a property again, and its declaration's edges hold only the first listing
	/// (`TypeFactsDeclaration.edges`), so an edge's index is not its property's position.
	func propertyEntry(ofEdge edge: Int) -> Int? {
		storage.fields.edgeFlags[edge].isFill ? nil : Int(storage.fields.edgeEntries[edge])
	}

	/// Each edge's facts, parallel to `graph.edgeTargets`.
	var edgeFacts: TypeFactsEdgeColumn {
		TypeFactsEdgeColumn(graph: graph, rows: storage.fields.edgeRows, flags: storage.fields.edgeFlags)
	}

	/// Whether some route builds each node inside a `@Sendable` function.
	private var buildsInsideSendableFunction: [Bool] {
		storage.fields.buildsInsideSendableFunction
	}

	/// What only a world that holds a cycle has (`TypeFactsCycleFacts`): `nil` where no declaration is on a cycle and
	/// none has a twin, so no caller can ask such a world a cycle's facts.
	var cycleFacts: TypeFactsCycleFacts? {
		storage.fields.cycleFacts
	}

	/// Every node's bindings, each node's in a run starting at its offset; the last offset is the count.
	var bindings: [TypeFactsWorldBinding] {
		storage.fields.bindings
	}

	var bindingOffsets: [Int32] {
		storage.fields.bindingOffsets
	}

	/// Each node's twin, the first other node of its cycle identity, or -1.
	var twins: [Int32] {
		storage.fields.twins
	}

	/// Whether each node's builder function is `@Sendable` (`ScopeGenerator.buildsInSendableFunction`): its property is a
	/// `Sendable` wrapper's, or a cycle-closing scope beneath it refers to it from inside a `@Sendable` builder function
	/// that does not enclose it (`TypeFactsFillSendability.Columns.nodeBuildsInSendableFunction`).
	var buildsInSendableFunction: [Bool] {
		storage.fields.buildsInSendableFunction
	}

	/// What each node's subtree receives from above it.
	var receives: TypeFactsReceives {
		storage.fields.receives
	}

	/// The names each node's own scope declares `@escaping`, by the world's type ID, each node's in a run starting at its
	/// offset (the last offset is the count), which only `unionFacts()` folds.
	private var ownEscapingTypeColumn: [Int32] {
		storage.fields.ownEscapingTypeColumn
	}

	private var ownEscapingTypeOffsets: [Int32] {
		storage.fields.ownEscapingTypeOffsets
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
			// The types this world gave, numbered for the folds, so no fold is as wide as the module's types.
			typeSpace: BitColumnSpace(ids: typeIDs),
			ownEscapingTypes: (column: ownEscapingTypeColumn, offsets: ownEscapingTypeOffsets),
			frontierTypesBeneath: frontierTypesBeneath,
		)
	}

	/// The names the root's subtree declares `@escaping`, by the world's type ID, in the order the walk first meets them:
	/// the root's row of `unionFacts().typesDeclaredEscaping`, which a mock root reads, found by one walk over the edges
	/// that build children, without folding every node's row.
	/// `root` is the node the walk starts at: the world's root, or a declaration of the mock worlds' rows graph that stands for
	/// a mock root's (`MockWorldsCandidacies.rowsDeclaration(of:)`). `followsFills` leads the walk through each fill, whose
	/// construction a seam's tree builds and its signature reads, as it reads the receives of fills.
	func typesDeclaredEscapingBeneathRoot(from root: Int = 0, followsFills: Bool = false) -> [Int32] {
		var isReached = [Bool](repeating: false, count: graph.nodes.count)
		// By the types listed, never as wide as the module's types (`typeTable`).
		var isListed = Set<Int32>()
		var types = [Int32]()
		var stack = [root]
		isReached[root] = true
		while let node = stack.popLast() {
			for type in ownEscapingTypeColumn[Int(ownEscapingTypeOffsets[node])..<Int(ownEscapingTypeOffsets[node + 1])] where isListed.insert(type).inserted {
				types.append(type)
			}
			let edgeOffset = graph.edgeOffset(of: node)
			for (edgeIndex, child) in graph.edges(from: node).enumerated() where (followsFills || !edgeFacts[edgeOffset + edgeIndex].isFill) && !isReached[Int(child)] {
				isReached[Int(child)] = true
				stack.append(Int(child))
			}
		}
		return types
	}

	/// The names the construction of `node` declares `@escaping`, by the world's type ID.
	func ownEscapingTypes(ofNode node: Int) -> ArraySlice<Int32> {
		ownEscapingTypeColumn[Int(ownEscapingTypeOffsets[node])..<Int(ownEscapingTypeOffsets[node + 1])]
	}

	/// What `unionFacts()` folds, from the graph's parts, for a top graph's build, which reads them before the graph is
	/// whole. A frontier of a top graph (one `frontierTypesBeneath` gives rows of) builds the types its shared subtree
	/// builds, which the shared graph's rows hold.
	static func unionFacts<EdgeFacts: RandomAccessCollection<TypeFactsEdge>>(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		edgeFacts: EdgeFacts,
		builtTypes: [Int32],
		typeSpace: BitColumnSpace,
		ownEscapingTypes: (column: [Int32], offsets: [Int32]),
		frontierTypesBeneath: FrontierTypesBeneath,
	) -> UnionFacts where EdgeFacts.Index == Int {
		let nodes = graph.nodes
		func followsEdge(_ edge: Int) -> Bool {
			!edgeFacts[edge].isFill
		}
		let noneHidden = BitRows(rowCount: nodes.count, space: typeSpace) { _, _ in }
		let typesBeneath = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, space: typeSpace) { node, insert in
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
			own: BitRows(rowCount: nodes.count, space: typeSpace) { node, insert in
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
		storage.fields.frontierTypesBeneath
	}

	/// In a mock root's world whose pins pin a receive, what the root and each of its children receive from above it with
	/// the pins applied (`rootLevelReceives(of:…)`); `nil` elsewhere.
	var rootLevelReceives: TypeFactsReceives? {
		storage.fields.rootLevelReceives
	}

	/// What the root and each of its children receive from above it, as the root's level orders and binds them.
	var rootReceives: TypeFactsReceives {
		rootLevelReceives ?? receives
	}

	/// In a seam's own tree, whether a hole is beneath each node along every edge, fills included: column 0. Empty in any
	/// other world.
	var casesBeneath: BitRows {
		storage.fields.casesBeneath
	}

	/// Every node's parents, each node's in a run starting at its offset; the last offset is the count.
	var parentOffsets: [Int32] {
		storage.fields.parentOffsets
	}

	var parents: [TypeFactsParent] {
		storage.fields.parents
	}

	/// The fills of every call, in edge order.
	var fills: [TypeFactsFill] {
		storage.fields.fills
	}

	/// What tells `fill` from the other fills that the world's calls take.
	func takenFill(_ fill: TypeFactsFill) -> TypeFactsTakenFill {
		TypeFactsTakenFill(key: fill.key, declaration: DeclarationID(graph.edgeTargets[Int(fill.edge)]))
	}

	/// Every fill's path, each fill's in a run.
	var fillPathEntries: [TypeFactsFillPathEntry] {
		storage.fields.fillPathEntries
	}

	/// The fields every fill binds, each fill's in a run, in their declared order.
	var fillFields: [TypeFactsFillField] {
		storage.fields.fillFields
	}

	/// The fill declarations an edge the fill channel refuses leads to (`TypeFactsFill.refusal`), whose trees' answers stay
	/// owed, sorted.
	var refusedFillDeclarations: [DeclarationID] {
		storage.fields.refusedFillDeclarations
	}

	/// The labels of every fill's site path before the hole's property, by label ID, each fill's in a run.
	var fillSitePathLabels: [Int32] {
		storage.fields.fillSitePathLabels
	}

	/// The memos the fills take of labels some route hands them a memo of (`TypeFactsFill.handedMemoStart`), each fill's
	/// run by label.
	var fillHandedMemos: [TypeFactsHandedMemo] {
		storage.fields.fillHandedMemos
	}

	var propertyFacts: TypeFactsPropertyFacts {
		storage.fields.propertyFacts
	}

	/// Each read ID's read.
	var readTable: TypeFactsSharedValues<Read> {
		storage.fields.readTable
	}

	/// By label, the forms the subtree of `declaration` reads only if available from above it (`Read.form`): one pass over
	/// the declaration's row of reads.
	func formsReadByLabel(beneath declaration: DeclarationID) -> [String: Set<Property>] {
		let row = readRow(ofNode: Int(declaration))
		GenerationWork.record(row.count, by: .readingFormsWhereCallsMerge)
		var forms = [String: Set<Property>]()
		for read in row.lazy.map({ readTable[Int($0)] }) {
			if let form = formProperty(read.form) {
				forms[text(ofLabel: read.label), default: []].insert(form)
			}
		}
		return forms
	}

	/// Each read the world gave an ID, in the order it first gave each: `readTable` holds those of every world of its
	/// module before it too.
	var readIDs: [Int32] {
		storage.fields.readIDs
	}

	/// Each label ID's text, which only text reads.
	var labelTexts: TypeFactsSharedValues<String> {
		storage.fields.labelTexts
	}

	/// Each label the world gave an ID, in the order it first gave each: `labelTexts` holds those of every world of its
	/// module before it too.
	var labelIDs: [Int32] {
		storage.fields.labelIDs
	}

	/// Each label's ID by its text, built once with the graph, so a lookup by a declaration's label costs no pass over
	/// the module's labels. It lives as long as the graph.
	var labelIDsByText: GenerationWork.Shared<TypeFactsLabelIDsByText> {
		storage.fields.labelIDsByText
	}

	/// The keys of the calls' fills and dispatchers (`ScopeGenerator.fillKey(of:)`, `ScopeGenerator.FillDispatcher.key(of:returnsBuilderStruct:)`),
	/// by their IDs, which only text reads.
	var fillKeyTexts: [String] {
		storage.fields.fillKeyTexts
	}

	/// Each property ID's property, which only text and a spelling lookup read.
	var propertyTable: TypeFactsSharedValues<Property> {
		storage.fields.propertyTable
	}

	/// Each type ID's type, which only text and a spelling lookup read.
	var typeTable: TypeFactsSharedValues<TypeDescription> {
		storage.fields.typeTable
	}

	/// Each type the world gave an ID, in the order it first gave each: `typeTable` holds those of every world of its
	/// module before it too.
	var typeIDs: [Int32] {
		storage.fields.typeIDs
	}

	/// Each module ID's name.
	var moduleNames: [String] {
		storage.fields.moduleNames
	}

	/// Each declaration location ID's location.
	var declarationLocations: [Dependency.DeclarationLocation] {
		storage.fields.declarationLocations
	}

	/// The facts producers still owe each node's answers (`TypeFactsOwedFacts`), found once for the whole world.
	var owedFactsByNode: [TypeFactsOwedFacts] {
		storage.fields.owedFactsByNode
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
		// A fill a call inside an enclosing call's fill re-enters (`OrderedGraph.isReenteredFill`) is being built there, as a
		// fill on a cycle is.
		for source in graph.nodes.indices where graph.holdsReenteredFill {
			for edge in graph.edgeIndices(from: source) where graph.isReentered(edge) && !owed[Int(graph.edgeTargets[edge])].contains(.fillBeingBuilt) {
				owed[Int(graph.edgeTargets[edge])].insert(.fillBeingBuilt)
				pending.append(Int(graph.edgeTargets[edge]))
			}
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

	func edgeFacts(from index: Int) -> TypeFactsNodeEdges {
		edgeFacts.from(index)
	}

	/// Whether some route builds `declaration` inside a `@Sendable` function: its own, or one around it.
	func isBuiltInsideSendableFunction(_ declaration: DeclarationID) -> Bool {
		buildsInsideSendableFunction[Int(declaration)]
	}

	/// The node's bindings, in the order its scope binds them.
	func worldBindings(of index: Int) -> ArraySlice<TypeFactsWorldBinding> {
		bindings[Int(bindingOffsets[index])..<Int(bindingOffsets[index + 1])]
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
		Self.description(ofNode: index, in: graph)
	}

	/// The declaration at `index` of `graph` as text (`description(ofNode:)`).
	static func description(ofNode index: Int, in graph: OrderedGraph<TypeFactsDeclaration>) -> String {
		description(of: graph.nodes[index])
	}

	/// `node` as text, for reports and a test's observations.
	static func description(of node: TypeFactsDeclaration) -> String {
		let key = node.key
		var description = switch key.leaf {
		case .none:
			node.scope.instantiable.concreteInstantiable.asSource
		case .alias:
			"alias"
		case .hole:
			"hole"
		}
		if let property = node.property {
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

	/// The world's ID of the type each of `nodes` builds.
	static func builtTypes(of nodes: [TypeFactsDeclaration], ids: inout TypeFactsWorldIDs) -> [Int32] {
		nodes.map { node in
			switch node.key.leaf {
			case .none:
				ids.id(of: node.scope.concreteTypeID)
			case .alias, .hole:
				// A leaf builds its own property's instantiated type, which its scope's record holds by ID.
				ids.id(of: node.scope.instantiatedTypeID(at: Int(node.key.leafIndex)))
			}
		}
	}

	/// The property as cycle validation sees it, with the concrete type built, as text, for reports: two nodes of one key
	/// have one `cycleIDs` entry.
	func cycleKey(ofNode index: Int) -> String {
		Self.cycleKey(of: graph.nodes[index], at: index)
	}

	/// A leaf builds no scope and so closes no cycle: its key is its own.
	static func cycleKey(of node: TypeFactsDeclaration, at index: Int) -> String {
		guard node.key.leaf == .none else { return "leaf \(index)" }
		return "\(node.property?.asValidatedForDependencyCycles.asSource ?? "root") for \(node.scope.instantiable.concreteInstantiable.asSource)"
	}

	/// What the graph's folds hold, beside the nodes it keeps for text and the spellings it keeps for lookups: the 32-bit
	/// elements of its columns (each 64-bit word of a bit set counts two, each edge's and binding's facts eight, a byte or
	/// a flag one), which a test counts per node and per edge.
	var columnElementCount: Int {
		var count = graph.columnElementCount + storage.fields.mockConfigurationFieldArguments.listIndices.count + nodeProperties.count + builtTypes.count
		// The rows the world holds itself, where each node's row is, and what it holds of each edge whatever the module serves.
		count += storage.fields.edgeRows.ownElementCount + 2 * storage.fields.edgeRows.addressByNode.count + TypeFactsEdgeFlags.elementCount * edgeFacts.count
		count += 11 * bindings.count + bindingOffsets.count
		count += cycleIDs.count + twins.count + buildsInSendableFunction.count + parentOffsets.count + 3 * parents.count
		count += 17 * fills.count + 2 * fillPathEntries.count + 3 * fillFields.count + refusedFillDeclarations.count + fillSitePathLabels.count + 3 * fillHandedMemos.count + readIDs.count
		count += readColumn.count + readOffsets.count + labelColumn.count + labelOffsets.count + answerKeys.count + variants.columnElementCount
		count += 2 * (reads.wordCount + receives.wordCount + (rootLevelReceives?.wordCount ?? 0)) + ownEscapingTypeColumn.count + ownEscapingTypeOffsets.count + frontierTypesBeneath.count
		count += madeAgain?.columnElementCount ?? 0
		return count
	}

	/// The elements of `columnElementCount` that hold what the declarations read and receive from above, of those the world
	/// owns: its read and label columns with their offsets, and its rows of reads and receives. The read table is the
	/// tables', recorded once where the tables publish it (`TypeFactsModuleTables.publishedReads()`), and the property
	/// facts are the tables', recorded by `makingModulePropertyFacts`: storage the module holds is recorded once, by the
	/// module, never by each world that sees it.
	var readColumnsElementCount: Int {
		var count = readColumn.count + readOffsets.count + labelColumn.count + labelOffsets.count
		count += 2 * (reads.wordCount + receives.wordCount)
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
			let reads = reads.columns(inRow: index)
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
		/// The node's tree (`TypeFactsDeclaration.Key.tree`): a cycle closes in one tree.
		let tree: Int32

		/// The identity of `node`, `nil` for a leaf, which builds no scope and closes no cycle.
		init?(of node: TypeFactsDeclaration) {
			guard node.key.leaf == .none else { return nil }
			property = node.propertyID.map { node.scope.interner.asValidatedForDependencyCycles($0).raw } ?? -1
			concreteType = node.scope.concreteTypeID.raw
			tree = node.key.tree
		}

		/// The identity a cycle repeats `node` by, `nil` for a leaf: its property and concrete type by class, as
		/// cycle validation compares, so two spellings of one property (`any P` and `P`) close on each other.
		init?(classOf node: TypeFactsDeclaration) {
			guard node.key.leaf == .none else { return nil }
			let interner = node.scope.interner
			property = node.propertyID.map { interner.classID(of: interner.asValidatedForDependencyCycles($0)).raw } ?? -1
			concreteType = interner.classID(of: node.scope.concreteTypeID).raw
			tree = node.key.tree
		}

		init(property: Int32, concreteType: Int32) {
			self.property = property
			self.concreteType = concreteType
			tree = 0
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
		// A cycle repeats a declaration by class, as cycle validation compares, so two spellings of one property (`any P` and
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

	/// Whether a scope of the tree of the fill at `edge` builds `calledType`, the seam whose place the fill fills: that call
	/// re-enters the seam inside its own fill, where the tree passes the fill on or fills the place again by the path.
	static func callsItsSeamAgain(fillAt edge: Int, calledType: Int32, builtTypes: [Int32], in graph: OrderedGraph<TypeFactsDeclaration>) -> Bool {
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
	static func receives(
		addingRequired: [[Int32]],
		addingOnlyIfAvailableUnwrapped: [[Int32]],
		to receives: TypeFactsReceives,
		ownRequired: [[Int32]],
		ownOnlyIfAvailableUnwrapped: [[Int32]],
		onlyIfAvailableRows: BitRows,
		unwrapped: TypeFactsSharedValues<Int32>,
		graph: OrderedGraph<TypeFactsDeclaration>,
		hidden: BitRows,
		hiddenFromOnlyIfAvailableUnwrapped: BitRows,
		followsEdge: (Int) -> Bool,
	) -> TypeFactsReceives {
		let required = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: graph.nodes.count, columnsOf: hidden) { node, insert in
				ownRequired[node].forEach(insert)
				addingRequired[node].forEach(insert)
			},
			hidden: hidden,
			followsEdge: followsEdge,
		).rows
		let received = BitRows(rowCount: graph.nodes.count, columnsOf: hidden) { node, insert in
			required.columns(inRow: node).forEach(insert)
			onlyIfAvailableRows.columns(inRow: node).forEach(insert)
		}
		let onlyIfAvailableUnwrappedIncludingRequired = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: graph.nodes.count, columnsOf: hidden) { node, insert in
				ownOnlyIfAvailableUnwrapped[node].forEach(insert)
				addingOnlyIfAvailableUnwrapped[node].forEach(insert)
			},
			hidden: hiddenFromOnlyIfAvailableUnwrapped,
			followsEdge: followsEdge,
		).rows
		let onlyIfAvailableUnwrapped = BitRows(rowCount: graph.nodes.count, columnsOf: hidden) { node, insert in
			let requiredUnwrapped = Set(required.columns(inRow: node).map { unwrapped[Int($0)] })
			for property in onlyIfAvailableUnwrappedIncludingRequired.columns(inRow: node) where !requiredUnwrapped.contains(property) {
				insert(property)
			}
		}
		// What the fold including fills counts already holds what a fill's caller requires: only sibling order reads the
		// rows made again.
		return TypeFactsReceives(received: received, required: required, requiredIncludingFills: receives.requiredIncludingFills, fillRows: receives.fillRows, onlyIfAvailableUnwrapped: onlyIfAvailableUnwrapped, requiredAliasFulfilling: receives.requiredAliasFulfilling, publicMockCallRows: receives.publicMockCallRows)
	}

	/// A run of a call's fill fields in one world: the type the call calls, which names its `PublicMockCall` in the module,
	/// and the run's index.
	struct FillFieldRunKey: Hashable {
		let calledType: Int32
		let run: Int
	}

	/// Where the fields of the fill of `hole` made by `node`, a call of another module's public mock, are among the call's
	/// runs (`PublicMockCall.FilledPlaceFieldRuns`), or `nil` for a fill whose fields are no call's run: a seam's, or one
	/// whose hole is not the one the module settled for its site.
	static func fillFieldRun(of hole: SeamSignature.Hole, madeBy node: TypeFactsDeclaration, calledType: Int32) -> (key: FillFieldRunKey, placement: PublicMockCall.FilledPlaceFieldRuns.Placement, runs: PublicMockCall.FilledPlaceFieldRuns)? {
		guard let runs = node.scope.publicMockCall?.filledPlaceFieldRuns,
		      let placement = runs.placementBySite[hole.site],
		      placement.unfilteredCount == hole.fields.count
		else { return nil }
		return (FillFieldRunKey(calledType: calledType, run: placement.run), placement, runs)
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
	static func kind(of node: TypeFactsDeclaration) -> TypeFactsKind {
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
		} else if forMockGeneration, isBuiltByHandWrittenMock(node) {
			return .handWrittenMock
		} else {
			return .initializer
		}
	}

	/// Whether a mock builds the type of `node`, no leaf and no call, with the type's hand-written mock, also where the node
	/// is a fill, whose construction is `fill`.
	static func isBuiltByHandWrittenMock(_ node: TypeFactsDeclaration) -> Bool {
		guard node.scope.instantiable.mockInitializer != nil, let property = node.property else { return false }
		return node.scope.instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType)
	}

	/// The edges whose children start after their siblings that hold no place (`ScopeGenerator.startsAsCarrier(_:)`), as
	/// `SeamDeclarationGraph` finds them: an edge whose target dominates its source, a lazily instantiated property taken
	/// as the constant it stands for (`declarationsByValue`), closes a cycle on every build and is removed; a fill is
	/// entered where its tree reaches a hole, unless a call above every route to it takes the same fill beneath one of its
	/// fills, which is entered again there, never built (`OrderedGraph.isReenteredFill`); and a child holds a place where
	/// the edge for its property out of any declaration of its parent's type is left and reaches a hole along what is
	/// left. Of the children that hold one, those that reach it only through the parent, built again further around a cycle,
	/// start first in a library where the way there goes through a fill (`BuildsOnEveryWayToPlaces`), and so do those that reach
	/// it only through a fill that is entered again. So do, in a mock too, those
	/// that reach it only around a cycle entered as a lazily instantiated property, and entered again as the constant the
	/// property stands for: a hole may read what they build. In a library, what leads to a call of another library type that closes
	/// a loop starts after its siblings too where a hole stands beneath a `@Sendable` function on the loop, since that function
	/// captures only what is bound before the call. A fact of the parent's type
	/// in one tree, so every declaration of it there starts its children in one order. The graph's trees share no node, and what one says of a type says nothing of
	/// another's; where the graph holds the trees of several roots as one, a declaration of the type that leads to no hole is
	/// another root's, and takes nothing of it.
	static func carrierEdges(of graph: OrderedGraph<TypeFactsDeclaration>, forMockGeneration: Bool, edgeIsFill: [Bool], builtTypes: [Int32], nodeProperties: [Int32], childProperties: [(instance: Int32, aliasFulfilling: Int32)]) -> [Int: SiblingOrder.Start] {
		let nodes = graph.nodes
		// In a mock, a fill a call above every route to it takes beneath one of its fills, marked once by the graph. In a library a
		// child starts after its siblings where it leads to a place through such a fill too: the fill's function is called again
		// there, with what the levels on the way hand on.
		let isReentered: (Int) -> Bool = { forMockGeneration && graph.isReentered($0) }
		// The nodes that reach a hole along every edge but a re-entered fill: a fill whose tree reaches none is left out, as
		// the generator's graph skips a fill whose tree holds no site.
		var predecessors = [[Int]](repeating: [], count: nodes.count)
		for source in nodes.indices {
			for edge in graph.edgeIndices(from: source) where !isReentered(edge) {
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
			!edgeIsFill[edge] || (reachesHole[Int(graph.edgeTargets[edge])] && !isReentered(edge))
		}
		let dominators = immediateDominators(of: graph, followsEdge: isInGraph)
		// One node above the roots, last, which leads to each: a node none but itself dominates is beneath it.
		let aboveRoots = nodes.count
		let dominatorTree = DominatorTree(immediateDominators: dominators.enumerated().map { $1 == $0 ? aboveRoots : $1 } + [aboveRoots], root: aboveRoots)
		/// A type as one tree builds it.
		struct TypeInTree: Hashable {
			let tree: Int32
			let type: Int32
		}
		func typeInTree(builtBy node: Int) -> TypeInTree {
			TypeInTree(tree: nodes[node].key.tree, type: builtTypes[node])
		}
		// The same with a lazily instantiated property and the constant it stands for as one node: a cycle entered as one
		// closes at the other. In a mock that calls another module's public mock, a type the call takes in a fill is one node with
		// the same type built for that property outside the call, so that a cycle entered outside the call closes inside its fill.
		let declarationsByValue = declarationsByValue(nodeProperties: nodeProperties, childProperties: childProperties, joinsEveryBuild: forMockGeneration && edgeIsFill.contains(true), builtType: typeInTree(builtBy:))
		var successorsByValue = [[Int]](repeating: [], count: nodes.count)
		for source in nodes.indices {
			for edge in graph.edgeIndices(from: source) where isInGraph(edge) {
				successorsByValue[declarationsByValue[source]].append(declarationsByValue[Int(graph.edgeTargets[edge])])
			}
		}
		successorsByValue.append(graph.rootNodes.map { declarationsByValue[$0] })
		let dominatorTreeByValue = DominatorTree(immediateDominators: MockTreeNamesFromWorld.immediateDominators(count: nodes.count + 1, root: aboveRoots, successors: successorsByValue), root: aboveRoots)
		var leftPredecessors = [[Int]](repeating: [], count: nodes.count)
		var leftPredecessorsOutsideFills = leftPredecessors
		var leftEdgesOutsideFills = leftPredecessors
		var predecessorsBeforeReentry = leftPredecessors
		// The edges that close a cycle on every build only with the lazily instantiated property told apart from its constant.
		var predecessorsClosingApart = leftPredecessors
		var isLeft = [Bool](repeating: false, count: graph.edgeCount)
		var isClosingApart = isLeft
		for source in nodes.indices where dominators[source] >= 0 {
			for edge in graph.edgeIndices(from: source) where isInGraph(edge) {
				let target = Int(graph.edgeTargets[edge])
				guard !dominatorTreeByValue.dominates(declarationsByValue[target], declarationsByValue[source]) else { continue }
				guard !dominatorTree.dominates(target, source) else {
					isClosingApart[edge] = true
					predecessorsClosingApart[target].append(source)
					continue
				}
				isLeft[edge] = true
				leftPredecessors[target].append(source)
				if !graph.isReentered(edge) {
					predecessorsBeforeReentry[target].append(source)
				}
				if !edgeIsFill[edge] {
					leftPredecessorsOutsideFills[target].append(source)
					leftEdgesOutsideFills[target].append(edge)
				}
			}
		}
		let reachesHoleAlongLeftEdges = reachingHoles(along: leftPredecessors)
		// In a library, a child that leads to a place only through a fill entered again starts before the places beside it: what
		// fills such a place may read the child, and the fill entered again never reads the place beside the child, which no
		// caller hands it there.
		let reachesHoleBeforeReentry = forMockGeneration || !graph.holdsReenteredFill ? reachesHoleAlongLeftEdges : reachingHoles(along: predecessorsBeforeReentry)
		let reachesHoleClosingApart = isClosingApart.contains(true) ? reachingHoles(along: zip(leftPredecessors, predecessorsClosingApart).map { $0 + $1 }) : reachesHoleAlongLeftEdges
		// By the parent's type and the child's property, the latest start that some declaration's edge asks for.
		struct TypeProperty: Hashable {
			let type: TypeInTree
			let property: Int32
		}
		let buildsOnEveryWay = forMockGeneration ? nil : BuildsOnEveryWayToPlaces(roots: graph.rootNodes, sources: leftPredecessors, sourcesOutsideFills: leftPredecessorsOutsideFills) { node in
			nodes[node].key.leaf == .hole ? nil : .init(type: typeInTree(builtBy: node), property: childProperties[node].instance >= 0 ? childProperties[node].instance : nodeProperties[node])
		}
		var starts = TableByKey<TypeProperty, SiblingOrder.Start>()
		for source in nodes.indices {
			for edge in graph.edgeIndices(from: source) where (isLeft[edge] || isClosingApart[edge]) && reachesHoleClosingApart[Int(graph.edgeTargets[edge])] {
				let target = Int(graph.edgeTargets[edge])
				let start: SiblingOrder.Start = isLeft[edge] && reachesHoleBeforeReentry[target] && buildsOnEveryWay?.everyWay(from: target, passes: source) != true ? .last : .afterSiblings
				let key = TypeProperty(type: typeInTree(builtBy: source), property: nodeProperties[target])
				starts.setValue(max(start, starts[key] ?? start), for: key)
			}
		}
		if !forMockGeneration, edgeIsFill.contains(true) {
			// A call of another library type that closes a loop takes along what stands bound before it (`SeamValuesTakenIntoFills`), so
			// in a library what leads to one starts after its siblings that hold no place, whatever order the type declares them in. Only
			// a place beneath a `@Sendable` function, in the called type or in this library, misses what is bound after the call, so any
			// other loop keeps the declared order. Each edge is read a fixed number of times, the last from the calls back.
			let takesValuesAlong = nodes.indices.map { source in
				// The scope’s fill edges are its last.
				zip(graph.edgeIndices(from: source).reversed(), nodes[source].scope.fillsBuiltInSendableFunctions.reversed()).contains { edge, isBuiltInSendableFunction in
					isBuiltInSendableFunction && reachesHole[Int(graph.edgeTargets[edge])]
				}
			}
			var isBuiltInSendableFunction = nodes.map { opens($0).opensSendableFunction }
			var nodesToEnter = isBuiltInSendableFunction.indices.filter { isBuiltInSendableFunction[$0] }
			while let source = nodesToEnter.popLast() {
				for edge in graph.edgeIndices(from: source) where isInGraph(edge) {
					let target = Int(graph.edgeTargets[edge])
					if !isBuiltInSendableFunction[target] {
						isBuiltInSendableFunction[target] = true
						nodesToEnter.append(target)
					}
				}
			}
			var leadsToLoopCall = [Bool](repeating: false, count: nodes.count)
			var nodesToVisit = [Int]()
			func startAfterSiblings(_ edge: Int, of source: Int) {
				let key = TypeProperty(type: typeInTree(builtBy: source), property: nodeProperties[Int(graph.edgeTargets[edge])])
				starts.setValue(max(.afterSiblings, starts[key] ?? .afterSiblings), for: key)
				if !leadsToLoopCall[source] {
					leadsToLoopCall[source] = true
					nodesToVisit.append(source)
				}
			}
			for source in nodes.indices where dominators[source] >= 0 {
				for edge in graph.edgeIndices(from: source) where isInGraph(edge) && !edgeIsFill[edge] && !isLeft[edge] && !isClosingApart[edge] {
					let target = Int(graph.edgeTargets[edge])
					if reachesHole[target], takesValuesAlong[target] || isBuiltInSendableFunction[source] {
						startAfterSiblings(edge, of: source)
					}
				}
			}
			while let target = nodesToVisit.popLast() {
				GenerationWork.record(leftEdgesOutsideFills[target].count, by: .findingValuesTakenIntoFills)
				for edge in leftEdgesOutsideFills[target] {
					startAfterSiblings(edge, of: graph.source(ofEdge: edge))
				}
			}
		}
		let holdsSeveralRootsInOneTree = graph.rootNodes.count > 1 && graph.rootNodes.allSatisfy { nodes[$0].key.tree == nodes[0].key.tree }
		var carrierEdges = [Int: SiblingOrder.Start]()
		for source in nodes.indices where !holdsSeveralRootsInOneTree || reachesHole[source] {
			for edge in graph.edgeIndices(from: source) {
				carrierEdges[edge] = starts[TypeProperty(type: typeInTree(builtBy: source), property: nodeProperties[Int(graph.edgeTargets[edge])])]
			}
		}
		return carrierEdges
	}

	/// For each node, the first that builds the same type for the same property, where a lazily instantiated property is the
	/// constant it stands for (`Property.asValidatedForDependencyCycles`): a scope closes a cycle on either. Every other
	/// property stays a node for each of its declarations unless `joinsEveryBuild`.
	static func declarationsByValue<BuiltType: Hashable>(nodeProperties: [Int32], childProperties: [(instance: Int32, aliasFulfilling: Int32)], joinsEveryBuild: Bool = false, builtType: (Int) -> BuiltType) -> [Int] {
		var declarationsByValue = Array(nodeProperties.indices)
		let instances = Set(childProperties.lazy.map(\.instance).filter { $0 >= 0 })
		guard joinsEveryBuild || !instances.isEmpty else { return declarationsByValue }
		var firstByTypeByProperty = [Int32: [BuiltType: Int]]()
		for node in nodeProperties.indices {
			let property = childProperties[node].instance >= 0 ? childProperties[node].instance : nodeProperties[node]
			guard joinsEveryBuild || instances.contains(property) else { continue }
			let type = builtType(node)
			let first = firstByTypeByProperty[property]?[type] ?? node
			firstByTypeByProperty[property, default: [:]][type] = first
			declarationsByValue[node] = first
		}
		return declarationsByValue
	}

	/// Each node's immediate dominator from its tree's root, along the edges `followsEdge` keeps (Cooper, Harvey and
	/// Kennedy's iteration over reverse postorder): a root's is itself, as is that of a node several roots reach along ways
	/// that share no node, and a node those edges do not reach has -1.
	static func immediateDominators(of graph: OrderedGraph<some Any>, followsEdge: (Int) -> Bool) -> [Int] {
		let roots = graph.rootNodes
		let count = graph.nodes.count
		// Postorder by an explicit stack, each node's edges in order.
		var postorderNumber = [Int](repeating: -1, count: count)
		var postorder = [Int]()
		var isVisited = [Bool](repeating: false, count: count)
		var frames = roots.reversed().map { (node: $0, edges: Array(graph.edgeIndices(from: $0)), next: 0) }
		for root in roots {
			isVisited[root] = true
		}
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
		// One node above every root, which dominates what no single node of the graph does.
		let aboveRoots = count
		postorderNumber.append(postorder.count)
		var dominators = [Int](repeating: -1, count: count + 1)
		dominators[aboveRoots] = aboveRoots
		for root in roots {
			dominators[root] = aboveRoots
		}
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
			for node in postorder.reversed() where !graph.isRoot(node) {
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
		return (0..<count).map { dominators[$0] == aboveRoots ? $0 : dominators[$0] }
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

	/// The calls of a set of variants that call no other, as `closingCallSendableMarks(of:rootVariants:)` walks them: every
	/// variant of a world, or those of one root's tree in a world whose roots share what they build, each numbered by its
	/// position among them.
	struct ClosingCalls {
		/// Every variant's calls.
		init(of variants: TypeFactsVariants, in graph: OrderedGraph<TypeFactsDeclaration>, edgeOpens: [TypeFactsFunctionOpened], cycleIDs: [CycleID], oneFunctionGroups: [[Int]]) {
			self.init(
				nodes: (0..<variants.count).map(variants.node(of:)),
				graph: graph,
				callees: { variants.callees(of: $0) },
				opens: { edgeOpens[$0] },
				identityOfNode: { cycleIDs[Int($0)] },
				identityCount: Int(cycleIDs.max() ?? -1) + 1,
				treeOfNode: { graph.nodes[Int($0)].key.tree },
				oneFunctionGroups: oneFunctionGroups,
			)
		}

		/// The calls of the variants `tree` holds of `world`, whose roots share what they build.
		/// - Parameter oneFunctionGroupByVariant: For each variant of the world one function serves with others, the position
		///   of its group (`TypeFactsGraph.oneFunctionGroups`).
		init(of tree: TypeFactsTree, in world: TypeFactsGraph, oneFunctionGroupByVariant: [VariantID: Int]) {
			let nodes = tree.variants.map { world.variants.node(of: Int($0)) }
			// The identities the tree's variants have, numbered in the world's order, which the walk hands closings up in.
			var identities = TypeFactsInterner<CycleID>()
			for identity in Set(nodes.map(world.cycle(of:))).sorted() {
				_ = identities.id(of: identity)
			}
			var groups = TypeFactsInterner<Int>()
			var members = [[Int]]()
			for (position, variant) in tree.variants.enumerated() {
				guard let group = oneFunctionGroupByVariant[variant] else { continue }
				let (index, isNew) = groups.insertingID(of: group)
				if isNew {
					members.append([])
				}
				members[Int(index)].append(position)
			}
			self.init(
				nodes: nodes,
				graph: world.graph,
				callees: { position in world.variants.callees(of: Int(tree.variants[position])).map { Int32(tree.variants.position(of: Int($0))) }[...] },
				opens: { world.edgeFacts[$0].opens },
				identityOfNode: { identities.existingID(of: world.cycle(of: $0)) ?? 0 },
				identityCount: identities.values.count,
				treeOfNode: { _ in 0 },
				oneFunctionGroups: members,
			)
		}

		private init(
			nodes: [DeclarationID],
			graph: OrderedGraph<TypeFactsDeclaration>,
			callees calleesOfVariant: (Int) -> ArraySlice<VariantID>,
			opens: (_ edge: Int) -> TypeFactsFunctionOpened,
			identityOfNode: (DeclarationID) -> CycleID,
			identityCount: Int,
			treeOfNode: (DeclarationID) -> Int32,
			oneFunctionGroups: [[Int]],
		) {
			var callOffsets: [Int32] = [0]
			callOffsets.reserveCapacity(nodes.count + 1)
			var callees = [Int32]()
			var opensSendableFunction = [Bool]()
			for (variant, node) in nodes.enumerated() {
				let edgeOffset = graph.edgeOffset(of: Int(node))
				for (index, callee) in calleesOfVariant(variant).enumerated() {
					callees.append(callee)
					opensSendableFunction.append(familyOfCall(opening: opens(edgeOffset + index), callerFamily: .plain) == .sendable)
				}
				callOffsets.append(Int32(callees.count))
			}
			self.callOffsets = callOffsets
			self.callees = callees
			self.opensSendableFunction = opensSendableFunction
			identityByVariant = nodes.map(identityOfNode)
			isFill = nodes.map { graph.nodes[Int($0)].key.isFill }
			self.identityCount = identityCount
			treeByVariant = nodes.map(treeOfNode)
			self.oneFunctionGroups = oneFunctionGroups
		}

		var variantCount: Int {
			identityByVariant.count
		}

		/// The variant each edge of `variant`'s node calls, at the calls' positions in `opensSendableFunction`.
		func callees(of variant: Int) -> ArraySlice<Int32> {
			callees[positions(ofCallsBy: variant)]
		}

		func positions(ofCallsBy variant: Int) -> Range<Int> {
			Int(callOffsets[variant])..<Int(callOffsets[variant + 1])
		}

		/// The same calls with no closing starting again beneath a fill.
		var withoutFills: Self {
			var calls = self
			calls.isFill = [Bool](repeating: false, count: variantCount)
			return calls
		}

		/// By call, whether it opens a `@Sendable` function of its own.
		let opensSendableFunction: [Bool]
		let identityByVariant: [CycleID]
		let identityCount: Int
		/// By variant, the tree of the world it is in, whose trees share no declaration.
		let treeByVariant: [Int32]
		/// By variant, whether its node is a fill.
		private(set) var isFill: [Bool]
		/// The variants one function serves, each group's together.
		let oneFunctionGroups: [[Int]]
		/// By call, the variant it calls, each variant's calls together.
		let callees: [Int32]
		private let callOffsets: [Int32]
	}

	/// Per variant, whether a call that closes a cycle on it makes its function `@Sendable`. That happens when the call is
	/// made inside a `@Sendable` function the variant's own function does not enclose, which then captures it, or when the
	/// call hands it to a `Sendable` wrapper of its own (`ScopeGenerator`'s `cycleClosedOnDeclarationsReferencedFromSendableFunction`).
	/// A variant whose own call opens such a function is marked only where a closing call also makes it so: what
	/// `sendableMarks(of:graph:edgeOpens:oneFunctionGroups:)` folds over every call, this folds over closing calls alone.
	///
	/// A walk from the root, depth first in edge order, as the tree is built, finds the closing calls as the tree does: a
	/// call of a node whose cycle identity (`ClosingCalls.identityByVariant`) a variant on the walk's stack has closes on the innermost such
	/// variant, its own node or its twin, whatever the call's own variant, which the facts may key apart. The call marks
	/// that variant where a function between the two, or the call's own wrapper, is `@Sendable`. A variant met again on
	/// another path is not walked again: its subtree's closings that leave it, each cycle identity once with whether a
	/// `@Sendable` function inside the subtree lies on the way (`Escape`), are resolved against the new path's stack, so
	/// no path's answer is the first met. Where the new path holds no variant of an identity, the tree builds that node
	/// there rather than closing on it, which the variant's walk cannot say: where some call opens a `@Sendable`
	/// function, without which nothing is marked on any path, the variant's loop is walked again on that path, once at
	/// most, and a later meeting is resolved against both walks: which of two ways into a loop comes first follows the
	/// order of a type's properties, which no mark may. A closing dropped after that stays dropped. Either way
	/// the fold says so (`dropsClosingOfVariantMetAgain`), so that the records refuse a mock's world rather than read
	/// marks that hold for one path. The other way round, a variant a walk built beneath the shared one, first of its
	/// identity there, is a closing call on a path whose stack holds that identity: each such identity on the stack is
	/// found in the walk's preorder interval of the shared variant, so a meeting again costs the stack's depth times a
	/// binary search, a known cost beyond linear in a deep tangle, which the growth row counts.
	///
	/// A call beneath a fill (`ClosingCalls.isFill`) closes here only on a declaration beneath that fill or on a fill: a library
	/// or a public mock filled here is called again beneath its own fill, not handed the function above it (`SeamSiteWalk`), and
	/// no call from inside a `@Sendable` function reaches the plain function above it. A second call of a library whose tree is
	/// being walked hands on that tree's fills and closes nothing.
	///
	/// The entries of loops with a `@Sendable` function on some way around are marked before the walk
	/// (`callsEnteringLoops(of:)`), which can miss them.
	///
	/// Every variant of a group one function serves (`ClosingCalls.oneFunctionGroups`) shares the mark, but the fills of a
	/// group and its other variants don't share theirs. The walk runs again while a walk or a group adds a mark, since a
	/// newly marked body is a `@Sendable` function for the closings beneath it.
	/// Marks only grow, so the walks end. Each walk visits every call once, or twice within a loop that is walked again,
	/// and each body hands up its closings that leave it, at most one per cycle identity on the stack above it, as the
	/// tree's `cycleClosedOnDeclarations` sets do.
	///
	/// - Parameter entersLoopWithSendableWay: By call, whether it enters such a loop (`callsEnteringLoops(of:)`).
	static func closingCallSendableMarks(of calls: ClosingCalls, rootVariants: [Int], entersLoopWithSendableWay: [Bool]) -> (marks: [Bool], dropsClosingOfVariantMetAgain: Bool) {
		// A closing is marked only beneath a call that opens a `@Sendable` function, and a dropped closing counts only where
		// one does, so no caller asks where none does.
		var marks = [Bool](repeating: false, count: calls.variantCount)
		for (callee, entersLoop) in zip(calls.callees, entersLoopWithSendableWay) where entersLoop {
			marks[Int(callee)] = true
		}
		// The trees of one world share no declaration (`TypeFactsDeclaration.Key.tree`), so what the walks of one tree tell the
		// next step or the next round is kept for that tree alone: a library type's marks never follow the library types it is
		// settled with.
		let treeByRoot = rootVariants.map { Int(calls.treeByVariant[$0]) }
		let treeCount = (treeByRoot.max() ?? -1) + 1
		var dropsClosingOfVariantMetAgain = [Bool](repeating: false, count: treeCount)
		/// The variants of each loop, and by variant the loop it is in, found where a loop is first walked again.
		var loops: (variants: [[Int]], loopByVariant: [Int])?
		// Without a `@Sendable` function no closing marks anything, in the tree or here, so a dropped closing changes nothing.
		var someCallOpensSendableFunction = [Bool](repeating: false, count: treeCount)
		let identityCount = calls.identityCount
		/// A closing in a body's subtree that leaves the body: the depth of the variant it closes on, and the depth of the
		/// deepest `@Sendable` function at or above the closing call, its own wrapper counted.
		struct Closing {
			var closedOnDepth: Int
			var sendableDepth: Int
			/// The depth of the deepest fill at or above the closing call, of the calls that close there the one with the least.
			var fillDepth: Int
		}
		/// A finished body's closing that leaves it: whether a `@Sendable` function in the body's subtree, the body's own
		/// counted, lies between the body's top and the call.
		struct Escape {
			let identity: Int
			let passesSendableFunction: Bool
			/// Whether a fill in the body's subtree, the body's own counted, lies between the body's top and the call.
			let passesFill: Bool
		}
		/// A finished walk of a variant's body: its place in preorder and the last preorder index in its subtree, its depth,
		/// and the closings that leave it.
		struct FinishedWalk {
			let preorder: Int
			let lastPreorderInSubtree: Int
			let depth: Int
			let escapes: [Escape]
		}
		// A fill's mark says nothing of the function outside the fill that builds the same type. A call beneath the fill reaches
		// that function too where the library type holds the filling type itself, but never from inside a `@Sendable` function,
		// which is all that a mark records: each type has a body for `@Sendable` functions beside its plain one, and a call
		// from inside such a function builds that body (`TypeBodies.Key.type`).
		let groupsSharingMark = calls.oneFunctionGroups.flatMap { members in
			[true, false].map { isFill in members.filter { calls.isFill[$0] == isFill } }
		}
		// Walks a tree again while a walk or a group adds a mark in it (see above).
		var isWalkedNext = [Bool](repeating: true, count: treeCount)
		while isWalkedNext.contains(true) {
			let isWalked = isWalkedNext
			isWalkedNext = [Bool](repeating: false, count: treeCount)
			var state = [UInt8](repeating: 0, count: calls.variantCount)
			// By variant, its finished walks: one, or two where its loop is walked again.
			var finishedWalksByVariant = [[FinishedWalk]](repeating: [], count: calls.variantCount)
			// The innermost variant on the stack of each cycle identity, by depth, and for each depth the one it hides.
			var innermostDepthByIdentity = [Int](repeating: -1, count: identityCount)
			// The same of the fills on the stack alone.
			var innermostFillDepthByIdentity = [Int](repeating: -1, count: identityCount)
			struct Frame {
				let variant: Int
				let identity: Int
				let hiddenDepth: Int
				let preorder: Int
				/// The place of the body's walk among its identity's (`pushedByIdentity`).
				let pushedIndex: Int
				/// The depth of the deepest `@Sendable` function at or above this body: its own where its call opens one or a
				/// closing call marked it, -1 for none.
				let sendableDepth: Int
				/// Where this body is a fill's, the depth of the fill of its identity it hides, `nil` where it is none.
				let hiddenFillDepth: Int?
				/// The depth of the deepest fill at or above this body, -1 for none.
				let fillDepth: Int
				var nextEdge = 0
				/// By the identity closed on, twice it, and one more where a fill lies between the two.
				var closingsByIdentity = [Int: Closing]()
			}
			var frames = [Frame]()
			/// A variant's walk: its place in preorder, the depth of the innermost variant of its identity above it, and the
			/// depth of the deepest `@Sendable` function its call is made in, its own wrapper counted.
			struct Pushed {
				let preorder: Int
				let hiddenDepth: Int
				let callSendableDepth: Int
				let fillDepth: Int
				/// The last preorder index in its subtree, once the walk has left it.
				var lastPreorderInSubtree = Int.max
			}
			// Each identity's walks in preorder.
			var pushedByIdentity = [[Pushed]](repeating: [], count: identityCount)
			var nextPreorder = 0
			/// The loops walked a second time, on a path that builds a node one of their variants closed on before.
			var loopsWalkedAgain = Set<Int>()
			func identity(of variant: Int) -> Int {
				Int(calls.identityByVariant[variant])
			}
			func tree(of variant: Int) -> Int {
				Int(calls.treeByVariant[variant])
			}
			func isFill(_ variant: Int) -> Bool {
				calls.isFill[variant]
			}
			/// The depth of the variant a call of `identity` closes on, whose deepest fill is at `fillDepth`, -1 for none.
			func depthClosedOn(by identity: Int, beneathFillAt fillDepth: Int) -> Int {
				let innermostDepth = innermostDepthByIdentity[identity]
				return innermostDepth >= fillDepth ? innermostDepth : innermostFillDepthByIdentity[identity]
			}
			/// The depth of the variant a closing that leaves a body met again closes on, on this path, -1 for none.
			func depthClosedOn(by escape: Escape) -> Int {
				depthClosedOn(by: escape.identity, beneathFillAt: escape.passesFill ? frames.count : frames.last?.fillDepth ?? -1)
			}
			func push(_ variant: Int, opensSendableFunction: Bool) {
				state[variant] = 1
				let depth = frames.count
				let identity = identity(of: variant)
				let isFill = isFill(variant)
				let fillDepth = isFill ? depth : frames.last?.fillDepth ?? -1
				pushedByIdentity[identity].append(Pushed(
					preorder: nextPreorder,
					hiddenDepth: innermostDepthByIdentity[identity],
					callSendableDepth: opensSendableFunction ? depth : frames.last?.sendableDepth ?? -1,
					fillDepth: fillDepth,
				))
				frames.append(Frame(
					variant: variant,
					identity: identity,
					hiddenDepth: innermostDepthByIdentity[identity],
					preorder: nextPreorder,
					pushedIndex: pushedByIdentity[identity].count - 1,
					sendableDepth: opensSendableFunction || marks[variant] ? depth : frames.last?.sendableDepth ?? -1,
					hiddenFillDepth: isFill ? innermostFillDepthByIdentity[identity] : nil,
					fillDepth: fillDepth,
				))
				nextPreorder += 1
				innermostDepthByIdentity[identity] = depth
				if isFill {
					innermostFillDepthByIdentity[identity] = depth
				}
			}
			func record(_ closing: Closing, by key: Int, inBodyAt depth: Int) {
				var recorded = frames[depth].closingsByIdentity[key] ?? closing
				recorded.sendableDepth = max(recorded.sendableDepth, closing.sendableDepth)
				recorded.fillDepth = min(recorded.fillDepth, closing.fillDepth)
				frames[depth].closingsByIdentity[key] = recorded
			}
			/// Records, in the top body, a closing on the variant at `closedOnDepth` from a call whose deepest `@Sendable`
			/// function is at `sendableDepth` and whose deepest fill is at `fillDepth`, marking that variant where the function
			/// is beneath it.
			func close(on closedOnDepth: Int, sendableDepth: Int, fillDepth: Int) {
				let closedOn = frames[closedOnDepth].variant
				if sendableDepth > closedOnDepth, !marks[closedOn] {
					marks[closedOn] = true
					isWalkedNext[tree(of: closedOn)] = true
				}
				let key = 2 * frames[closedOnDepth].identity + (fillDepth > closedOnDepth ? 1 : 0)
				record(Closing(closedOnDepth: closedOnDepth, sendableDepth: sendableDepth, fillDepth: fillDepth), by: key, inBodyAt: frames.count - 1)
			}
			/// Whether the path at hand builds a node that a walk of `variant`, met again on it, closed on.
			func buildsNodeClosedOnBefore(at variant: Int) -> Bool {
				finishedWalksByVariant[variant].contains { $0.escapes.contains { depthClosedOn(by: $0) < 0 } }
			}
			/// The loop of a variant met again, where this path builds a node the variant's walk closed on and the loop
			/// wasn't walked again yet.
			func loopToWalkAgain(at variant: Int) -> (index: Int, variants: [Int])? {
				guard buildsNodeClosedOnBefore(at: variant) else { return nil }
				let foundLoops = loops ?? variantsByLoop(of: calls)
				loops = foundLoops
				let index = foundLoops.loopByVariant[variant]
				guard !loopsWalkedAgain.contains(index) else { return nil }
				return (index, foundLoops.variants[index])
			}
			for (rootVariant, tree) in zip(rootVariants, treeByRoot) where isWalked[tree] {
				push(rootVariant, opensSendableFunction: false)
				while let frame = frames.last {
					let callees = calls.callees(of: frame.variant)
					if frame.nextEdge < callees.count {
						frames[frames.count - 1].nextEdge += 1
						let callee = Int(callees[callees.startIndex + frame.nextEdge])
						let opens = calls.opensSendableFunction[callees.startIndex + frame.nextEdge]
						someCallOpensSendableFunction[tree] = someCallOpensSendableFunction[tree] || opens
						let calleeDepth = frames.count
						let fillDepth = isFill(callee) ? calleeDepth : frame.fillDepth
						let closedOnDepth = depthClosedOn(by: identity(of: callee), beneathFillAt: fillDepth)
						if closedOnDepth >= 0 {
							close(on: closedOnDepth, sendableDepth: opens ? calleeDepth : frame.sendableDepth, fillDepth: fillDepth)
						} else if state[callee] == 0 {
							push(callee, opensSendableFunction: opens)
						} else if state[callee] == 1 {
							// A library called again beneath its own fill, whose tree is being walked: the call hands on that tree's fills.
							continue
						} else if someCallOpensSendableFunction[tree], let loop = loopToWalkAgain(at: callee) {
							// This path builds again a node that the variant's first walk closed on, so the loop beneath it closes
							// elsewhere here: the loop is walked on this path, once more at most.
							dropsClosingOfVariantMetAgain[tree] = true
							loopsWalkedAgain.insert(loop.index)
							for variant in loop.variants where state[variant] == 2 {
								state[variant] = 0
							}
							push(callee, opensSendableFunction: opens)
						} else {
							// Met again: its subtree's closings that leave it close on this path's stack.
							let calleeSendableDepth = opens || marks[callee] ? calleeDepth : frame.sendableDepth
							// An escape whose identity this path's stack lacks builds its node again here (the drop above).
							if buildsNodeClosedOnBefore(at: callee) {
								dropsClosingOfVariantMetAgain[tree] = true
							}
							for walk in finishedWalksByVariant[callee] {
								for escape in walk.escapes {
									let closedOnDepth = depthClosedOn(by: escape)
									guard closedOnDepth >= 0 else { continue }
									close(on: closedOnDepth, sendableDepth: escape.passesSendableFunction ? calleeDepth : calleeSendableDepth, fillDepth: escape.passesFill ? calleeDepth : fillDepth)
								}
								// A variant this walk built beneath it, first of its identity there, closes instead on this path's
								// innermost variant of that identity.
								var closingsHere = [(depth: Int, builtBeneath: Pushed)]()
								for (depth, frame) in frames.enumerated() where innermostDepthByIdentity[frame.identity] == depth || innermostFillDepthByIdentity[frame.identity] == depth {
									let pushed = pushedByIdentity[frame.identity]
									var low = 0
									var high = pushed.count
									while low < high {
										let middle = (low + high) / 2
										if pushed[middle].preorder < walk.preorder {
											low = middle + 1
										} else {
											high = middle
										}
									}
									for builtBeneath in pushed[low...] {
										guard builtBeneath.preorder <= walk.lastPreorderInSubtree else { break }
										guard builtBeneath.hiddenDepth < walk.depth, depthClosedOn(by: frame.identity, beneathFillAt: builtBeneath.fillDepth >= walk.depth ? calleeDepth : fillDepth) == depth else { continue }
										closingsHere.append((depth, builtBeneath))
									}
								}
								// What the walk built beneath one that closes here isn't built on this path, so it closes on nothing: which
								// of a loop's types were walked first follows the order of a type's properties.
								closingsHere.sort { $0.builtBeneath.preorder < $1.builtBeneath.preorder }
								var lastPreorderClosedAbove = -1
								var waysByDepth = [Int: (passesSendableFunction: Bool, passesFill: Bool)]()
								for (depth, builtBeneath) in closingsHere where builtBeneath.preorder > lastPreorderClosedAbove {
									lastPreorderClosedAbove = builtBeneath.lastPreorderInSubtree
									let ways = waysByDepth[depth] ?? (passesSendableFunction: false, passesFill: true)
									waysByDepth[depth] = (
										passesSendableFunction: ways.passesSendableFunction || builtBeneath.callSendableDepth >= walk.depth,
										passesFill: ways.passesFill && builtBeneath.fillDepth >= walk.depth,
									)
								}
								for (depth, ways) in waysByDepth.sorted(by: { $0.key < $1.key }) {
									close(on: depth, sendableDepth: ways.passesSendableFunction ? calleeDepth : calleeSendableDepth, fillDepth: ways.passesFill ? calleeDepth : fillDepth)
								}
							}
						}
						continue
					}
					let finished = frames.removeLast()
					let depth = frames.count
					state[finished.variant] = 2
					pushedByIdentity[finished.identity][finished.pushedIndex].lastPreorderInSubtree = nextPreorder - 1
					var escapes = [Escape]()
					innermostDepthByIdentity[finished.identity] = finished.hiddenDepth
					if let hiddenFillDepth = finished.hiddenFillDepth {
						innermostFillDepthByIdentity[finished.identity] = hiddenFillDepth
					}
					// In identity order, so the escapes a body is met again with never follow a dictionary's order.
					for key in finished.closingsByIdentity.keys.sorted() {
						guard let closing = finished.closingsByIdentity[key], closing.closedOnDepth < depth else { continue }
						escapes.append(Escape(identity: key / 2, passesSendableFunction: closing.sendableDepth >= depth, passesFill: closing.fillDepth >= depth))
						if let parent = frames.indices.last {
							record(closing, by: key, inBodyAt: parent)
						}
					}
					finishedWalksByVariant[finished.variant].append(FinishedWalk(
						preorder: finished.preorder,
						lastPreorderInSubtree: nextPreorder - 1,
						depth: depth,
						escapes: escapes,
					))
				}
			}
			GenerationWork.record(groupsSharingMark.reduce(0) { $0 + $1.count }, by: .sharingMarksOfOneFunction)
			for members in groupsSharingMark where members.contains(where: { marks[$0] }) {
				for member in members where !marks[member] {
					marks[member] = true
					isWalkedNext[tree(of: member)] = true
				}
			}
		}
		return (marks, zip(dropsClosingOfVariantMetAgain, someCallOpensSendableFunction).contains { $0 && $1 })
	}

	/// By call, whether it enters a loop from outside and some way around the loop goes through a `@Sendable` function. A
	/// closing call inside that function, or inside one that it makes `@Sendable`, then reaches the callee. A walk that
	/// meets the loop on several paths can miss this at every entry but the first, so which entries it marks would follow
	/// the order of the calls.
	///
	/// Loops are of cycle identities, since the call that closes one can be of another variant than the one it closes on. A
	/// call of a fill is on no loop: what is beneath the fill closes on nothing above it. A loop is the same in every tree
	/// that enters it, since a tree holds all that its variants call, so a world whose trees share variants is read once for
	/// all of them, every call a fixed number of times (`GenerationWork.Step.findingLoopsEnteredWithSendableWay`). Which
	/// variants are entered is each tree's own: it reads the answers of the calls it holds.
	static func callsEnteringLoops(of calls: ClosingCalls) -> [Bool] {
		var calledByIdentity = [Set<Int>](repeating: [], count: calls.identityCount)
		var callerIdentityByCall = [Int]()
		callerIdentityByCall.reserveCapacity(calls.callees.count)
		func isOutsideFills(_ callee: Int32) -> Bool {
			!calls.isFill[Int(callee)]
		}
		for variant in 0..<calls.variantCount {
			let callerIdentity = Int(calls.identityByVariant[variant])
			for callee in calls.callees(of: variant) {
				callerIdentityByCall.append(callerIdentity)
				if isOutsideFills(callee) {
					calledByIdentity[callerIdentity].insert(Int(calls.identityByVariant[Int(callee)]))
				}
			}
		}
		GenerationWork.record(calls.variantCount + calls.callees.count, by: .findingLoopsEnteredWithSendableWay)
		let loopByIdentity = ScopeGenerator.stronglyConnectedComponents(of: calledByIdentity)
		func isOnLoop(_ call: Int) -> Bool {
			loopByIdentity[callerIdentityByCall[call]] == loopByIdentity[Int(calls.identityByVariant[Int(calls.callees[call])])]
		}
		var loopsWithSendableWay = Set<Int>()
		for (call, callee) in calls.callees.enumerated() where calls.opensSendableFunction[call] && isOutsideFills(callee) && isOnLoop(call) {
			loopsWithSendableWay.insert(loopByIdentity[callerIdentityByCall[call]])
		}
		return calls.callees.enumerated().map { call, callee in
			isOutsideFills(callee) && !isOnLoop(call) && loopsWithSendableWay.contains(loopByIdentity[Int(calls.identityByVariant[Int(callee)])])
		}
	}

	/// The variants of each loop of calls, a variant on none alone, and by variant the index of its own.
	private static func variantsByLoop(of calls: ClosingCalls) -> (variants: [[Int]], loopByVariant: [Int]) {
		let loopByVariant = ScopeGenerator.stronglyConnectedComponents(of: (0..<calls.variantCount).map { Set(calls.callees(of: $0).map(Int.init)) })
		var variantsByLoop = [[Int]](repeating: [], count: (loopByVariant.max() ?? -1) + 1)
		for (variant, loop) in loopByVariant.enumerated() {
			variantsByLoop[loop].append(variant)
		}
		return (variantsByLoop, loopByVariant)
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

	/// The reads a declaration makes itself: the label of the property it is built as, whose nearest declaration its
	/// build adds forms being built to; each label its type receives, and, for a receive only if available, whether it is
	/// handed a value, and in a mock's world what the mock root pins of it; and the label an alias is fulfilled by, unless
	/// the type instantiates or forwards a property of that label, which the alias then renames; and, for a call that passes
	/// fills, each label the fills' trees receive, whose declaration the call hands them. A leaf reads nothing of its own:
	/// its scope's own dependencies read for it.
	static func ownReads(of node: TypeFactsDeclaration, forMockGeneration: Bool, ids: inout TypeFactsWorldIDs, recordFacts: (ConstructionScope) -> TypeFactsRecordFacts, formsReadOnlyIfAvailable: inout [OnlyIfAvailableForm]) -> [Read] {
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
					appendReceiveReads(of: label, as: forMockGeneration ? -1 : ids.id(of: fulfillingProperty.asUnwrappedProperty), onlyIfAvailable: true, forMockGeneration: forMockGeneration, to: &reads)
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
				appendReceiveReads(of: label, as: forMockGeneration || !onlyIfAvailable ? -1 : ids.id(of: dependency.property.asUnwrappedProperty), onlyIfAvailable: onlyIfAvailable, forMockGeneration: forMockGeneration, to: &reads)
				if onlyIfAvailable {
					formsReadOnlyIfAvailable.append(OnlyIfAvailableForm(label: label, kind: dependency.property.asUnwrappedProperty.propertyType))
				}
			case let .aliased(fulfillingProperty, _, onlyIfAvailable):
				if !recordFacts.aliasFulfillingLabelIsCreated[index] {
					let label = ids.labelID(of: fulfillingProperty)
					appendReceiveReads(of: label, as: forMockGeneration || !onlyIfAvailable ? -1 : ids.id(of: fulfillingProperty.asUnwrappedProperty), onlyIfAvailable: onlyIfAvailable, forMockGeneration: forMockGeneration, to: &reads)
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
				let form = forMockGeneration ? -1 : ids.id(of: property.asUnwrappedProperty)
				reads.append(Read(.optionalValue, label: label, form: form))
				reads.append(Read(.optional, label: label, form: form))
				formsReadOnlyIfAvailable.append(OnlyIfAvailableForm(label: label, kind: property.asUnwrappedProperty.propertyType))
			}
		}
		return reads
	}

	/// A required receive reads the nearest declaration of its label; one only if available reads it as `optionalValue`,
	/// and whether it is handed a value or `nil`, both of which key by rule 1.
	private static func appendReceiveReads(of label: Int32, as form: Int32, onlyIfAvailable: Bool, forMockGeneration: Bool, to reads: inout [Read]) {
		guard onlyIfAvailable else {
			reads.append(Read(.value, label: label))
			return
		}
		reads.append(Read(.optionalValue, label: label, form: form))
		reads.append(Read(.optional, label: label, form: form))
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
	/// `dispatchers` are the call's, as the walk's store of record facts made them once for its record
	/// (`TypeFactsRecordFacts.ByRecord.callDispatchers(of:)`).
	init(scope: ConstructionScope, fillEdges: [(edge: Int32, hole: SeamSignature.Hole)], dispatchers: [ScopeGenerator.FillDispatcher]) {
		self.scope = scope
		self.fillEdges = fillEdges
		self.dispatchers = dispatchers
		isPublicMockCall = scope.publicMockCall != nil
		calledBuilders = scope.calledBuilders
		caseFieldsByCaseKey = scope.caseFieldsByCaseKey
		labelsSomeInnerRouteLacksBySite = scope.labelsSomeInnerRouteLacksBySite
	}

	/// For a call of another module's public mock, what each fill edge's fill binds from its site's scope struct, by the
	/// generator's ID of each property, made once with the call's record (`ScopeRecord.publicMockCallFillStructBindingIDs`),
	/// in the order of the call's fill arguments, which is the order of its fill edges.
	func publicMockCallBindingIDsByEdge() -> [Int32: ScopeRecord.FillStructBindingIDs] {
		var bindingIDsByEdge = [Int32: ScopeRecord.FillStructBindingIDs]()
		for ((edge, _), bindingIDs) in zip(fillEdges, scope.publicMockCallFillStructBindingIDs) {
			bindingIDsByEdge[edge] = bindingIDs
		}
		return bindingIDsByEdge
	}

	/// The positions of the edges of the fills that are errors, because their tree reads a label they are not handed
	/// (`ScopeRecord.labelsNotHandedToFillBySite`). One fill serves every place of a case, so what holds for one of them holds
	/// for all.
	/// - Parameters:
	///   - fillReads: Whether the tree of an edge's fill requires one of `labels` from above it, or reads one other than
	///     `ownLabel` only if available.
	///   - readsAnotherForm: Whether the tree of an edge's fill reads a label in a form that the hole's field of it doesn't give
	///     (`SeamSignature.Hole.refusesFill(readsOfLabel:)`).
	func edgesOfRefusedFills(fillReads: (_ labels: Set<String>, _ edge: Int32, _ ownLabel: String) -> Bool, readsAnotherForm: (_ edge: Int32, _ hole: SeamSignature.Hole) -> Bool) -> [Int32] {
		guard !isPublicMockCall else { return [] }
		let labelsNotHandedToFillBySite = scope.labelsNotHandedToFillBySite
		var refusedCaseKeys = Set<String>()
		for (edge, hole) in fillEdges {
			// A fill that reads the place it builds only if available is handed `nil` for it, as inline, and is made.
			if labelsNotHandedToFillBySite[hole.site].map({ fillReads($0, edge, hole.property.label) }) == true || readsAnotherForm(edge, hole) {
				refusedCaseKeys.insert(hole.fillCaseKey)
			}
		}
		return refusedCaseKeys.isEmpty ? [] : fillEdges.filter { refusedCaseKeys.contains($0.hole.fillCaseKey) }.map(\.edge)
	}

	/// Whether the call fills a place built only if available, so that one can stay `nil`.
	var fillsPlaceBuiltOnlyIfAvailable: Bool {
		!isPublicMockCall && scope.seamCall?.leavesNoPlaceNil != true && fillEdges.contains { $0.hole.builtType.isOptional }
	}

	/// The positions of the edges of the fills whose place can stay `nil` (`SeamSignature.SitesBefore.canStayNil(_:)`). Read only
	/// where a fill is an error, so a world without one walks no level of the libraries it calls.
	func edgesOfPlacesThatCanStayNil() -> [Int32] {
		guard !isPublicMockCall, scope.seamCall?.leavesNoPlaceNil != true, let calledBuilders else { return [] }
		let sites = SeamSignature.sitesBefore(ofPlacesReachedFrom: calledBuilders.builders, enumsByKey: calledBuilders.enumsByKey)
		return fillEdges.filter { sites.canStayNil($0.hole) }.map(\.edge)
	}

	/// The places filled at `edges`, whose targets `builtType` names. `labelsNotHanded` finds which of the labels that the fill
	/// of a hole isn’t handed its tree reads (`PlaceOfCallLeftNil.labelsNotHanded`).
	func placesLeftNil(atEdges edges: Set<Int>, builtType: (_ edge: Int) -> TypeDescription, labelsNotHanded: (_ edge: Int32, _ hole: SeamSignature.Hole, _ labels: Set<String>) -> Set<String>?) -> [PlaceOfCallLeftNil] {
		let labelsNotHandedToFillBySite = scope.labelsNotHandedToFillBySite
		return fillEdges.filter { edges.contains(Int($0.edge)) }.map { edge, hole in
			PlaceOfCallLeftNil(
				calledType: scope.instantiable.concreteInstantiable,
				fillCaseKey: hole.fillCaseKey,
				fulfillingType: builtType(Int(edge)),
				labelsNotHanded: labelsNotHanded(edge, hole, labelsNotHandedToFillBySite[hole.site] ?? []),
			)
		}
	}

	/// What each fill edge's fill binds from its site's scope struct, and the memo it takes of each label some route hands
	/// it one of, by the edge's position: `receivedByFillTarget` gives what the subtree of an edge's target reads from above
	/// it, along the edges that are no fills; the call's dispatchers are those the walk's store made for its record.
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
	/// which the call's record decides alone (`publicMockCallBindingIDsByEdge()`): this is asked only of a seam's call.
	func structBindings(receivedByFillTarget: (_ edge: Int32) -> Set<Property>) -> (bindingsByEdge: [Int32: ScopeGenerator.FillStructBindings], handedMemoByLabelByEdge: [Int32: [String: ScopeGenerator.FillDispatcher.HandedMemo]]) {
		let (labelsByEdge, handedMemoByLabelByEdge) = structBindingLabels(receivedByFillTarget: receivedByFillTarget)
		return (labelsByEdge.mapValues(\.bindings), handedMemoByLabelByEdge)
	}

	/// The fields and labels of `structBindings(receivedByFillTarget:)`'s bindings, by the edge's position
	/// (`ScopeGenerator.FillStructBindingLabels`), for a world that numbers each form as it reads it.
	func structBindingLabels(receivedByFillTarget: (_ edge: Int32) -> Set<Property>) -> (labelsByEdge: [Int32: ScopeGenerator.FillStructBindingLabels], handedMemoByLabelByEdge: [Int32: [String: ScopeGenerator.FillDispatcher.HandedMemo]]) {
		var handedMemosByKey = [String: ScopeGenerator.FillDispatcher.HandedMemos]()
		var emittedFills = [(fill: ScopeGenerator.FillDispatcher.EmittedFill, edge: Int32, placeFields: [SeamSignature.Hole.Field])]()
		// The labels the one fill of each case nested by type reads of the caller's scope on a route no level of which
		// holds them (`ScopeGenerator.CaseFields.callerReadLabels`), which hide nothing above the call on any route.
		var callerReadLabelsByCaseKey = [String: Set<String>]()
		if calledBuilders != nil {
			// Every place of a case nested by type is filled by one fill, the first place's, which takes every field any
			// place of the case carries (`ScopeGenerator.caseFields(of:)`).
			var placeFieldsByCaseKey = [String: [SeamSignature.Hole.Field]]()
			for (_, hole) in fillEdges where hole.enumPlace != nil {
				placeFieldsByCaseKey[ScopeGenerator.fillCaseKey(of: hole), default: []] += hole.fieldsOfEveryWay
			}
			var emittedCaseKeys = Set<String>()
			for (edge, hole) in fillEdges {
				let caseKey = ScopeGenerator.fillCaseKey(of: hole)
				guard hole.enumPlace == nil || emittedCaseKeys.insert(caseKey).inserted else { continue }
				var fields = hole.fields
				if hole.enumPlace != nil {
					// The tree's rule, read over every route to the case, which one fill edge of a type reached on two
					// routes does not show: the call's record found it for each case of its fill edges, which are its fills.
					let caseFields = caseFieldsByCaseKey[caseKey, default: ScopeGenerator.CaseFields()]
					fields = caseFields.fields
					callerReadLabelsByCaseKey[caseKey] = caseFields.callerReadLabels
				}
				emittedFills.append((ScopeGenerator.FillDispatcher.EmittedFill(key: ScopeGenerator.fillKey(of: hole), hole: hole, fields: fields), edge, placeFieldsByCaseKey[caseKey] ?? hole.fields))
			}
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
		var labelsByEdge = [Int32: ScopeGenerator.FillStructBindingLabels]()
		for (edge, hole) in fillEdges {
			labelsByEdge[edge] = ScopeGenerator.structBindingLabels(
				ofFillOf: hole,
				passedByPublicMockCall: false,
				labelsSomeInnerRouteLacks: labelsSomeInnerRouteLacksBySite[hole.site, default: []],
				handedMemoByLabel: memoByLabelByEdge[edge] ?? [:],
				callerReadLabels: hole.enumPlace == nil ? [] : callerReadLabelsByCaseKey[ScopeGenerator.fillCaseKey(of: hole)] ?? [],
			)
		}
		return (labelsByEdge, memoByLabelByEdge)
	}

	/// The call, whose record's facts hold what a public mock call's fills bind.
	let scope: ConstructionScope
	private let fillEdges: [(edge: Int32, hole: SeamSignature.Hole)]
	let isPublicMockCall: Bool
	private let calledBuilders: CalledBuilders?
	let dispatchers: [ScopeGenerator.FillDispatcher]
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

	/// Whether a world of `graph` has the facts of a cycle: some declaration is on one, or has a twin.
	///
	/// Asked of a graph no world is built over, whose twins no one else reads.
	static func hasCycleFacts(of graph: OrderedGraph<TypeFactsDeclaration>) -> Bool {
		(0..<graph.nodes.count).contains(where: graph.isOnCycle)
			|| TypeFactsGraph.cycleIdentitiesAndTwins(count: graph.nodes.count) { graph.nodes[$0] }.twins.contains { $0 >= 0 }
	}

	/// Whether a world over `graph` has facts of its cycles, by the twins its edges' columns name.
	fileprivate static func hasCycleFacts(graph: OrderedGraph<TypeFactsDeclaration>, twins: [Int32]) -> Bool {
		(0..<graph.nodes.count).contains(where: graph.isOnCycle) || twins.contains { $0 >= 0 }
	}

	/// The facts of a world over `graph`, or `nil` where no node is on a cycle and none has a twin.
	fileprivate init?(graph: OrderedGraph<TypeFactsDeclaration>, twins: [Int32]) {
		guard Self.hasCycleFacts(graph: graph, twins: twins) else { return nil }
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
	///
	/// `callsDeclareEnclosingLevelsAgain` is whether a call declares an enclosing call's levels again in its own place, as the
	/// laid-out mocks' nested functions do (`keysTakenBeneathFills(of:in:)`). Where each type has one function, none does, and
	/// a call inside such a fill reads what its own fills read.
	init(roots: [TypeFactsDeclaration], callsDeclareEnclosingLevelsAgain: Bool = true, frontierRows: (TypeFactsDeclaration) -> TypeFactsGraph.FrontierRows?, recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		let walk = TypeFactsWalk(building: roots, callsDeclareEnclosingLevelsAgain: callsDeclareEnclosingLevelsAgain, frontierRows: frontierRows, recordFacts: &recordFacts)
		// A declaration a fill's tree builds and a body outside the fills builds too reads its overrides outside alone: the
		// walk is made again, with a copy of it beneath the fills (`fillCopies(of:)`), where there is one.
		if let fillCopies = walk.fillCopies(fromRoots: roots) {
			self = TypeFactsWalk(building: roots.map { $0.splitting(fillCopies) }, callsDeclareEnclosingLevelsAgain: callsDeclareEnclosingLevelsAgain, frontierRows: frontierRows, recordFacts: &recordFacts)
		} else {
			self = walk
		}
	}

	/// The declarations of the walk a fill of another module's public mock call builds in its tree and a route from a root
	/// that enters no fill reaches too, which build a child, are on no cycle, and beneath which nothing is on a cycle,
	/// calls a seam or a public mock, or is a fill: a copy of each beneath the fills reads no override, as 2.4.5 builds the
	/// fill's tree, while the body outside reads its overrides. `nil` where there is none.
	private func fillCopies(fromRoots roots: [TypeFactsDeclaration]) -> TypeFactsDeclaration.FillCopies? {
		guard !fillsOfCalls.isEmpty else { return nil }
		let nodes = graph.nodes
		var isReachedOutsideFills = [Bool](repeating: false, count: nodes.count)
		var isBeneathFill = [Bool](repeating: false, count: nodes.count)
		// Beneath a fill of a seam call, only a seam call its own fill builds again is copied, with the declarations between
		// (below).
		var isBeneathSeamFill = [Bool](repeating: false, count: nodes.count)
		var pendingOutside = [Int]()
		var pendingBeneath = [Int]()
		var pendingBeneathSeam = [Int]()
		pendingOutside.append(contentsOf: roots.compactMap(graph.index(of:)))
		while let node = pendingOutside.popLast() {
			guard !isReachedOutsideFills[node] else { continue }
			isReachedOutsideFills[node] = true
			for target in graph.targets(from: node) {
				if nodes[target].key.isFill {
					if nodes[node].scope.publicMockCall != nil {
						pendingBeneath.append(contentsOf: graph.targets(from: target))
					} else if nodes[node].scope.seamCall != nil {
						pendingBeneathSeam.append(contentsOf: graph.targets(from: target))
					}
				} else {
					pendingOutside.append(target)
				}
			}
		}
		while let node = pendingBeneath.popLast() {
			guard !isBeneathFill[node] else { continue }
			isBeneathFill[node] = true
			pendingBeneath.append(contentsOf: graph.targets(from: node))
		}
		while let node = pendingBeneathSeam.popLast() {
			guard !isBeneathSeamFill[node] else { continue }
			isBeneathSeamFill[node] = true
			pendingBeneathSeam.append(contentsOf: graph.targets(from: node))
		}
		var keys = Set<TypeFactsDeclaration.Key>()
		for node in nodes.indices where isBeneathFill[node] && isReachedOutsideFills[node] && !graph.edges(from: node).isEmpty && isCopiedBeneathFill(node) {
			keys.insert(nodes[node].key)
		}
		// A seam call its own fill builds again, and that a route outside the fills reaches too, is copied beneath the fills
		// with the declarations a fill reaches it through that a route outside reaches too: a declaration's children are
		// made once, where the walk first reaches it, so a declaration shared with a route outside would hold the call
		// itself rather than its copy. Only a builder of the seam is: it is the fill's own builder, which 2.4.5 builds inside
		// the fill. A call built as a constant is not: the call its own fill makes again closes its cycle on the call's place
		// above, as 2.4.5 closes it.
		var copiedSeamCalls = Set<Int>()
		for node in nodes.indices where isBeneathSeamFill[node] && !isBeneathFill[node] && isReachedOutsideFills[node] && nodes[node].scope.seamCall != nil && nodes[node].property?.propertyType.isConstant == false && isBuiltAgainByOwnFill(node, throughSeamCalls: false) {
			copiedSeamCalls.insert(node)
			keys.insert(nodes[node].key)
		}
		if !copiedSeamCalls.isEmpty {
			var callersByNode = [[Int]](repeating: [], count: nodes.count)
			for node in nodes.indices where !nodes[node].key.isFill {
				for target in graph.targets(from: node) {
					callersByNode[target].append(node)
				}
			}
			var pending = Array(copiedSeamCalls)
			var isReaching = Set(copiedSeamCalls)
			while let node = pending.popLast() {
				for caller in callersByNode[node] where isBeneathSeamFill[caller] && isReachedOutsideFills[caller] && caller != node && isReaching.insert(caller).inserted {
					keys.insert(nodes[caller].key)
					pending.append(caller)
				}
			}
		}
		return keys.isEmpty ? nil : TypeFactsDeclaration.FillCopies(keys: keys)
	}

	/// Whether `node`, a declaration beneath a fill that a route outside the fills reaches too, is copied beneath the fills
	/// (`TypeFactsDeclaration.reached(from:)`): a call of another module's public mock is, with its fills; any other
	/// declaration is where it and every declaration beneath it, down to such calls, call no seam, are no fill, and are on
	/// no cycle but one through such a call: a cycle that crosses from a fill's tree to a body outside the fills closes
	/// where the call is built again, as 2.4.5 closes it.
	private func isCopiedBeneathFill(_ node: Int) -> Bool {
		let start = graph.nodes[node]
		// A call that its own fill's tree builds again, through no other call, and that a route outside the fills reaches
		// too is copied whole, its fills with it: the copy reads no override, as 2.4.5 builds the call inside the fill, while
		// the call outside reads the caller's. A call built again through another call's fill re-enters the enclosing call's
		// functions instead (`NodeRecords.publicMockFilledCallRecords`).
		guard start.scope.publicMockCall == nil else { return isBuiltAgainByOwnFill(node, throughSeamCalls: true) }
		guard !start.key.isFill, start.scope.seamCall == nil else { return false }
		// A walk down to the calls, in one pass: a target still being walked closes a cycle that avoids every call.
		var state = [Int: Bool]()
		var stack = [(node: node, targets: graph.targets(from: node), next: 0)]
		state[node] = false
		while let top = stack.last {
			guard top.next < top.targets.count else {
				state[top.node] = true
				stack.removeLast()
				continue
			}
			stack[stack.count - 1].next += 1
			let target = top.targets[top.next]
			let declaration = graph.nodes[target]
			guard declaration.scope.publicMockCall == nil else { continue }
			guard !declaration.key.isFill, declaration.scope.seamCall == nil else { return false }
			switch state[target] {
			case .some(false):
				return false
			case .some(true):
				continue
			case .none:
				state[target] = false
				stack.append((target, graph.targets(from: target), 0))
			}
		}
		return true
	}

	/// Whether a fill of `call`, a call of another module's public mock or of a seam, builds `call` again beneath it through
	/// no other call of a public mock, nor of a seam where `throughSeamCalls` is false: a walk of the fills' trees, each node
	/// once.
	private func isBuiltAgainByOwnFill(_ call: Int, throughSeamCalls: Bool) -> Bool {
		var isVisited = Set<Int>()
		var pending = graph.targets(from: call).filter { graph.nodes[$0].key.isFill }
		while let node = pending.popLast() {
			guard isVisited.insert(node).inserted else { continue }
			for target in graph.targets(from: node) {
				if target == call {
					return true
				} else if graph.nodes[target].scope.publicMockCall == nil, throughSeamCalls || graph.nodes[target].scope.seamCall == nil {
					pending.append(target)
				}
			}
		}
		return false
	}

	/// The walk of every root of `forms` as one graph, which holds each form once: a tree of one root is the declarations
	/// that root's own walk finds (`TypeFactsForms.declarations(ofRoot:)`), some of which other roots' trees hold too.
	init(joining forms: TypeFactsForms, recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		self.init(building: forms.roots, callsDeclareEnclosingLevelsAgain: true, edgesOf: forms.edges(of:), frontierRows: { _ in nil }, recordFacts: &recordFacts)
		carrierEdges = forms.carrierEdges(in: graph)
	}

	private init(building roots: [TypeFactsDeclaration], callsDeclareEnclosingLevelsAgain: Bool, edgesOf: (TypeFactsDeclaration) -> [TypeFactsDeclaration.Edge] = \.edges, frontierRows: (TypeFactsDeclaration) -> TypeFactsGraph.FrontierRows?, recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		// Building the graph is an edge: it reads each record's properties and labels once per node, and interns them. The
		// walk asks for a node's edges once, when it first reaches the node, so in node order, and each edge's entry among
		// its scope's properties to generate, or among its fills, is appended in edge order.
		var edgeEntries = [Int32]()
		var edgeIsFill = [Bool]()
		var fillHoles = [(edge: Int32, hole: SeamSignature.Hole)]()
		// Each call that passes fills, with what the memos it hands them read (`FillsOfCall`).
		var fillsOfCalls = [FillsOfCall]()
		// The node of each of `fillsOfCalls`, ascending.
		var fillsOfCallNodes = [DeclarationID]()
		// Each call that passes fills, with the fills and dispatchers that decide which are `@Sendable`
		// (`TypeFactsFillSendability`), their keys by dense IDs.
		var sendabilityCalls = [TypeFactsFillSendability.Call]()
		var fillKeys = TypeFactsInterner<String>()
		// Each node's frontier rows, from the one call of `frontierRows` per node, in node order.
		var frontiers = [TypeFactsGraph.FrontierRows?]()
		// The walk asks for a node's edges once, in node order, so this counts the nodes.
		var nodeIndex: Int32 = -1
		var graph = OrderedGraph(roots: roots) { declaration in
			nodeIndex += 1
			let frontier = frontierRows(declaration)
			frontiers.append(frontier)
			guard frontier == nil else { return [] }
			let edges = edgesOf(declaration)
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
				let callDispatchers = recordFacts.callDispatchers(of: declaration.scope)
				fillsOfCalls.append(FillsOfCall(scope: declaration.scope, fillEdges: fillEdges, dispatchers: callDispatchers.dispatchers))
				fillsOfCallNodes.append(nodeIndex)
				sendabilityCalls.append(TypeFactsGraph.sendabilityCall(at: nodeIndex, fillEdges: fillEdges, fillKeyTexts: recordFacts.facts(of: declaration.scope).fillKeyTexts, dispatchers: callDispatchers.sendabilityDispatchers, keys: &fillKeys))
			}
			return edges.map(\.target)
		}
		// In every world: the tree never builds a fill a call inside an enclosing call's fill passes by name. Each fill edge's
		// key is the ID the sendability facts already interned for it, so no key is spelled or hashed again here.
		if !sendabilityCalls.isEmpty {
			var edgeFillKeys = [Int32](repeating: -1, count: edgeEntries.count)
			for call in sendabilityCalls {
				for fill in call.fills {
					edgeFillKeys[Int(fill.edge)] = fill.key
				}
			}
			graph.leaveReenteredFillsOutOfComponents(edgeFillKeys: edgeFillKeys, keysTakenBeneathFillsByCall: callsDeclareEnclosingLevelsAgain ? Self.keysTakenBeneathFills(of: sendabilityCalls, in: graph) : [:])
		}
		self.graph = graph
		self.edgeEntries = edgeEntries
		self.edgeIsFill = edgeIsFill
		self.fillHoles = fillHoles
		self.fillsOfCalls = fillsOfCalls
		self.fillsOfCallNodes = fillsOfCallNodes
		self.sendabilityCalls = sendabilityCalls
		self.fillKeys = fillKeys
		self.frontiers = frontiers
	}

	/// The keys of the fills a call's fills take beside their own: where a call inside a fill of the call is of another
	/// call's type, on a cycle, and a call of its type encloses it through a fill on its first route without enclosing the
	/// call, the call declares that enclosing call's levels again in its own place, which the inner call re-enters as it
	/// does beneath the enclosing call itself (`NodeRecords.callsReenteredBeneath`): so the inner call's fills of those
	/// keys are re-entered on every route, whichever call's fill holds it. Empty in nearly every world: only a call inside
	/// a fill of a call of another type makes an entry.
	static func keysTakenBeneathFills(of calls: [TypeFactsFillSendability.Call], in graph: OrderedGraph<TypeFactsDeclaration>) -> [Int: [Int32]] {
		var fillKeysByCall = [Int: [Int32]]()
		for call in calls {
			fillKeysByCall[Int(call.node), default: []] += call.fills.map(\.key)
		}
		func isPublicMockCall(_ node: Int) -> Bool {
			TypeFactsGraph.construction(of: graph.nodes[node], forMockGeneration: true) == .publicMockCall
		}
		func calledType(of node: Int) -> TypeDescription {
			graph.nodes[node].scope.instantiable.concreteInstantiable
		}
		var parents: [[Int]]?
		var keysByCall = [Int: [Int32]]()
		for call in calls {
			let node = Int(call.node)
			guard isPublicMockCall(node) else { continue }
			var enclosingCalls = [Int]()
			for fill in call.fills {
				let fillNode = Int(graph.edgeTargets[Int(fill.edge)])
				for inner in graph.edges(from: fillNode).map(Int.init) where fillKeysByCall[inner] != nil && isPublicMockCall(inner) && graph.isOnCycle(inner) && calledType(of: inner) != calledType(of: node) {
					let route = graph.firstRoute(to: inner)
					for (caller, child) in zip(route, route.dropFirst()) where caller != node && !enclosingCalls.contains(caller) && isPublicMockCall(caller) && graph.nodes[child].key.isFill && calledType(of: caller) == calledType(of: inner) {
						enclosingCalls.append(caller)
					}
				}
			}
			guard !enclosingCalls.isEmpty else { continue }
			// A call above the call on some route is left out: the call declares no level of it again, as its record
			// re-enters only a call outside its own.
			if parents == nil {
				var made = [[Int]](repeating: [], count: graph.nodes.count)
				for source in graph.nodes.indices {
					for target in graph.edges(from: source) {
						made[Int(target)].append(source)
					}
				}
				parents = made
			}
			var isAncestor = [Bool](repeating: false, count: graph.nodes.count)
			var nodesToVisit = parents?[node] ?? []
			while let ancestor = nodesToVisit.popLast() {
				guard !isAncestor[ancestor] else { continue }
				isAncestor[ancestor] = true
				nodesToVisit += parents?[ancestor] ?? []
			}
			for enclosing in enclosingCalls where !isAncestor[enclosing] {
				keysByCall[node, default: []] += fillKeysByCall[enclosing] ?? []
			}
		}
		return keysByCall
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

	let graph: OrderedGraph<TypeFactsDeclaration>
	/// Each edge's entry among its scope's properties to generate, or among its fills, in edge order.
	let edgeEntries: [Int32]
	let edgeIsFill: [Bool]
	let fillHoles: [(edge: Int32, hole: SeamSignature.Hole)]
	let fillsOfCalls: [FillsOfCall]
	/// The node of each of `fillsOfCalls`, ascending.
	let fillsOfCallNodes: [DeclarationID]
	let sendabilityCalls: [TypeFactsFillSendability.Call]
	let fillKeys: TypeFactsInterner<String>
	/// Each node's rows where it is a frontier of a mock world's top graph (a leaf whose subtree is the mock worlds' shared
	/// graph's), else `nil`, in node order: the frontier closure is called once per node, here.
	let frontiers: [TypeFactsGraph.FrontierRows?]
	/// The edges whose children start after their siblings that hold no place, and when, where the walk was told them: an
	/// answer for one root's tree, which a graph whose roots share declarations cannot find. `nil` where the graph finds them.
	private(set) var carrierEdges: [Int: SiblingOrder.Start]?
}

/// The arguments of each node's construction that are fields of its mock configuration, in a mock root's world
/// (`NodeRecords.mockConfigurationFieldArguments(of:builtBy:)`), found once per scope and construction: a leaf a scope
/// declares, a hole or an alias, is asked of its scope's arguments, so a type that declares many holes asked its whole
/// argument list once for every hole. Each node holds the index of its list among the world's distinct lists; empty
/// outside a mock root's world, which asks nothing of it. Held as long as its world.
struct MockConfigurationFieldArgumentColumn: Sendable {
	init(of nodes: [TypeFactsDeclaration], builtBy constructions: [TypeFactsConstruction], forMockGeneration: Bool) {
		guard forMockGeneration else {
			listIndices = []
			lists = []
			return
		}
		var listIndices = [Int32]()
		listIndices.reserveCapacity(nodes.count)
		var lists = [[(position: Int, argument: Initializer.Argument)]]()
		// Keyed by the scope's record, compared by identity alone: the lists are numbered in node order.
		var indexByKey = [Key: Int32]()
		for (node, construction) in zip(nodes, constructions) {
			let key = Key(record: ObjectIdentifier(node.scope.identity), construction: construction)
			if let index = indexByKey[key] {
				listIndices.append(index)
			} else {
				let index = Int32(lists.count)
				lists.append(NodeRecords.mockConfigurationFieldArguments(of: node.scope.instantiable, builtBy: construction))
				indexByKey[key] = index
				listIndices.append(index)
			}
		}
		self.listIndices = listIndices
		self.lists = lists
	}

	func arguments(of declaration: DeclarationID) -> [(position: Int, argument: Initializer.Argument)] {
		lists[Int(listIndices[Int(declaration)])]
	}

	let listIndices: [Int32]

	private let lists: [[(position: Int, argument: Initializer.Argument)]]

	private struct Key: Hashable {
		let record: ObjectIdentifier
		let construction: TypeFactsConstruction
	}
}

/// The dispatchers of each node of a world that passes fills (`TypeFactsGraph.callDispatchers(ofCall:)`): one entry per
/// such call, which shares its array with the record's store, so a world holds one reference per call.
struct TypeFactsCallDispatchers: Sendable {
	/// The node of each call, ascending.
	let nodes: [DeclarationID]
	/// Each call's dispatchers, in the order of `nodes`.
	let dispatchers: [[ScopeGenerator.FillDispatcher]]

	/// The dispatchers of `call`, or `nil` for a node that passes no fill.
	func dispatchers(ofCall call: DeclarationID) -> [ScopeGenerator.FillDispatcher]? {
		var low = 0
		var high = nodes.count
		while low < high {
			let middle = (low + high) / 2
			if nodes[middle] < call {
				low = middle + 1
			} else {
				high = middle
			}
		}
		guard low < nodes.count, nodes[low] == call else { return nil }
		return dispatchers[low]
	}
}
