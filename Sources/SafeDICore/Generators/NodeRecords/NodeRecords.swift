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

/// Why a world's records are not made from its per-type facts at this stage: the first node, in declaration order, that is
/// of a kind a later stage adds. A refusal is of the whole world, which keeps the tree's path.
enum NodeRecordRefusal: String, Error, CaseIterable {
	/// The node is built by anything but its type's initializer or `instantiate()`: a seam's or a public mock's call, a
	/// hand-written mock, a construction function or a fill.
	case construction
	/// The node calls another module's public mock and fills a builder of it: its fills, dispatchers and level functions
	/// are declared in a builder function of the call's own.
	case publicMockCallFills
	/// The node calls another module's public mock and passes a builder up to it, which is bound again under the label the
	/// leaf receives it as.
	case publicMockCallPassesUp
	/// A mock root's node's type takes, in its initializer or its hand-written mock, a value no dependency fulfills, as a
	/// parameter with a default value is, which a mock holds in the type's configuration.
	case mockDefaultValuedParameter
	/// A mock root's node is a wrapper an actor is sent, whose override is read into a local before it, and another
	/// node's label or function takes the local's name. Also an actor that is sent a value built by a function that is
	/// handed the places the world's cycles enter (`NodeRecords+MockCycle.swift`).
	case mockActor
	/// The node is built in a `@Sendable` function of its own: a `SendableInstantiator`, erased or not, or a
	/// `SendableLazilyInstantiated`, which `sendableClaim(of:in:)` discharges: its record is `NodeRecordKind.sendable`'s.
	case sendable
	/// The node is built as an `ErasedInstantiator`, or as a constant or an `Instantiator` erased to its property's type,
	/// which `erasedClaim(of:in:)` discharges: its record is `NodeRecordKind.erased`'s.
	case erased
	/// The node's type declares a rename or a hole.
	case renameOrHole
	/// The node's type instantiates a dependency its scope does not build, which a mock takes as a parameter of `mock()`
	/// (`Scope.instantiatedDependenciesNotGenerated`): in a mock root's world `mockUncoveredDependencyDischarges(of:in:)`
	/// discharges it where `mock()` takes each such dependency as a plain value. A production root's world never holds one.
	case uncoveredDependency
	/// The node's call passes fills, which no record makes yet.
	case fill
	/// A fill of the node's call is, or makes, a call of a seam or a public mock whose fills records do not make yet, or the
	/// call is inside a fill of a call that declares a function in its body, which a fill declared at the root's top cannot name.
	case fillHoldsCall
	/// A fill of the node's call reads what `DependencyTreeGenerator.validateFills` judges on the tree
	/// (`FillFindingFacts.mayBeReported(_:in:)`), so the root keeps its tree for the check.
	case fillFinding
	/// A fill of the node's call of another module's public mock reads a value the call hands the called mock from the
	/// caller's scope, which the called mock's root binds as its copy: the fill reads the caller's own declaration
	/// (`Scope`'s `callersOwnLabels`), which the caller's nearest declarations decide and the world does not hold yet.
	case fillReadsCallersOwnValue
	/// A fill of the node's call is handed a seam's deferred parameter's memo where a `@Sendable` function is involved: the
	/// fill's place is built by a `@Sendable` builder and the fill is handed a memo, its tree reads a `Sendable` wrapper of a
	/// label handed as a memo other than the `@Sendable` memo it takes, or that memo's wrapper without the label's value, or
	/// it binds a `LazilyInstantiated` memo and its tree holds a seam call that fills a place, beneath which the walk of what
	/// it reads inside a `@Sendable` function cannot tell which fills are `@Sendable`, or reads that memo's label inside one
	/// in another form than its value under its own label, where the tree binds the value and the world the memo.
	case fillHandedSendableMemo
	/// The node is on a cycle, and no kind that makes a node on a cycle claims it (`cycleClaim(of:in:)`).
	case cycle
	/// In a mock's world, a place of a declaration on a cycle is built beneath a place of itself or of its twin (a value
	/// and a lazily instantiated wrapper of one label and type), whose records lay the mock out other than the walk does
	/// under some naming of its types; or a production world's function on a cycle takes a label only if available that
	/// its records take no parameter for.
	case cycleVariantsPartitionApart
	/// A node on a cycle is built at two places whose trees close the cycle on different places above them, in a production
	/// world whose loops of builders the per-type plan's calls do not make again, so that one place of its variant cannot stand
	/// for both.
	case cycleMemberBuiltTwoWays
	/// A public mock's loop whose members are built two ways, which can't be written with re-entries (`LoopReentryPlan`): a
	/// value or a label would have to reach a function no call can hand it to. The mock is laid out without them
	/// (`ScopeGenerator.nodeRecordsMockStatements(of:world:levelNames:rootBindings:sendableConfigurationTypeNames:outerDeclarations:handWrittenMockDefaultParameters:cleanWorld:prelaidRows:ownHome:declaresEnteredPlacesInModule:mockRootHoles:refused:)`),
	/// so no root is left to its tree for it.
	case loopNotWrittenWithReentries
	/// The function a call closes a cycle on takes a parameter of a label some declaration holds lazily, which a later
	/// place of it reads apart from its first call, where the place copies its first call's arguments or the world holds
	/// a seam call.
	case cycleTakesParameters
	/// Two bodies of a world with a cycle name one variant's function apart, or hand the functions its body refers to
	/// different names (`CycleFunctionNames`), where its one place cannot stand for both.
	case cycleBuilderNameShared
	/// The node is built as a `LazilyInstantiated`, which `lazyClaim(of:in:)` discharges: its record is
	/// `NodeRecordKind.lazy`'s, and in a mock root's world production's term joins the record the node's override decorates
	/// (`joiningProductionMarks(_:to:of:in:)`). Also a world whose records read a wrapper's instance where no record does
	/// yet: a rename whose variant keys no read of its fulfilling label, or that reads an instance through an optional
	/// binding, a seam's own root handed one, and a mock root's scope that declares or forwards a lazily instantiated property.
	case lazy
	/// The node's type receives a property only if available.
	case onlyIfAvailable
	/// The node stands for an unavailable dependency, or a seam built inline.
	case unavailableOrInlineSeam
	/// The node's type has no initializer to build it with.
	case noInitializer
	/// Two of a node's children wait on each other, or a child's tree receives the child's own property: a loop of builders.
	case builderLoop
	/// Two calls of one variant answer a read only if available apart, `nil` at one and a value at the other: rule 1 keys
	/// the read alike, as a parameter of the variant, which a record written in line does not take
	/// (`OnlyIfAvailableAnswers`). A node of several variants is no refusal: each variant has its own record, made from its
	/// own key.
	case onlyIfAvailableAnsweredApart
	/// A declaration whose answers a producer of the facts still owes (`TypeFactsWorld.owedFacts(of:)`): two places of one
	/// of its variants can answer a read apart, which one record per variant cannot write. The whole world is refused,
	/// whatever its kinds, until each producer lands and clears its bit.
	case readAnsweredTwoWays
	/// The engine could not lay the root out from the records.
	case notLaidOut
	/// A public mock's root whose world holds a form its records do not lay out yet
	/// (`NodeRecords.checkPublicMockSharedChildrenOfSendableFunctions(in:slots:)`): the root keeps the walk's body.
	case publicMockForm
	/// Making a node's arguments threw, which a valid initializer never does (`NodeRecords.builtByInitializerRecord`).
	/// Never a reason to keep the tree: `NodeRecords.refusingWhatRecordsThrow(_:)` throws it on.
	case recordsThrew
}

/// What one variant's record may read: its declaration's own facts, and the key every call into the variant shares
/// (`keys(of:)`) with the facts folded from it. Never what one call hands the variant (`TypeFactsWorld.sources(ofCall:of:)`)
/// nor which variants it calls (`TypeFactsWorld.calls(of:)`): a record is shared by every call of its variant, so an answer
/// it needs that its key does not carry fails to compile here rather than being read from whichever call came first. Such an
/// answer is a key part the facts owe, or a refusal.
protocol NodeRecordVariantFacts {
	func kind(of declaration: DeclarationID) -> TypeFactsKind
	func construction(of declaration: DeclarationID) -> TypeFactsConstruction
	func edges(from declaration: DeclarationID) -> ArraySlice<Int32>
	/// The root's declaration, the declaration of `rootVariant`.
	var rootDeclaration: DeclarationID { get }
	/// Whether every body that builds `declaration` is the root's, which declares what a mock root binds for it. Never so
	/// in a graph with no root: a declaration the mock worlds share is built beneath a root's child at the nearest
	/// (`MockWorldsTable`), also one the worlds call first, which has no parent in that graph.
	func isBuiltByRootAlone(_ declaration: DeclarationID) -> Bool
	func scope(of declaration: DeclarationID) -> ConstructionScope
	/// The property the declaration is built as, `nil` for the root.
	func property(of declaration: DeclarationID) -> Property?
	/// The text of a label a read asks about (`Read.label`).
	func text(ofLabel label: WorldLabelID) -> String
	/// Whether the world is a mock root's, each of whose nodes reads its override.
	var isMockWorld: Bool { get }
	/// What a mock root's lowering names: what a record reads of them, by question (`MockRootNamesReading`).
	associatedtype Names: MockRootNamesReading
	/// What a mock root's lowering names that the records of its world read; empty for a production root's world.
	var mockRootNames: Names { get }
	/// What a mock root's lowering names that only the records of the root's level read: the root's own children, and
	/// the passes over a whole world (`MockRootNames`). Asked unlogged: a row of the mock worlds' shared graph is at no
	/// root's level, since its world has no root (`TypeFactsGraph.noRoot`, from which no edge leaves), so a row's are
	/// empty, and a row that asked would differ from the world built whole (`MockWorldsRows`' check of each row).
	var rootLevelNames: MockRootNames { get }
}

/// The facts of a declaration's edges: their build positions, what each opens and passes. A row of the mock worlds'
/// shared graph answers none of it, since nothing its record makes reads them.
protocol NodeRecordEdgeFacts {
	func edgeFacts(from declaration: DeclarationID) -> TypeFactsNodeEdges
}

/// How many declarations a world holds, for a walk that visits every one of them. A row of the mock worlds' shared graph
/// is asked only of the variants it reaches, so how many variants a world holds only a whole world answers
/// (`NodeRecordVariantCount`).
protocol NodeRecordWorldCounts {
}

/// How many variants a whole world holds, for a walk that visits every one of them (`NodeRecordWorldCounts`).
protocol NodeRecordVariantCount {
	var variantCount: Int { get }
}

/// What each call of a variant hands its callee, and which variant it calls: what the walk that orders the records and the
/// checks that compare a variant's calls read, never a record (`NodeRecordVariantFacts`).
protocol NodeRecordCallSources {
}

/// The declarations whose bodies build a declaration: what the mock kinds, the loops and a seam's hole read of where a
/// node is built.
///
/// Three questions a record's making asks of a declaration's parents are requirements, since a world whose parents of a
/// declaration are not its graph's answers them otherwise: a row of the mock worlds' shared graph, where the
/// declaration a world calls first has no parent and a shared declaration's parents differ by world, answers them for
/// the world it is made for and logs each answer (`MockWorldsRowWorld`, `MockWorldParents`). A mock world's top graph
/// answers them, and whether the root alone builds a declaration, from every parent the world reaches a declaration
/// through where one of them is the shared graph's (`TypeFactsGraph.parentsAcrossSharedGraph`), since its own
/// `parents(of:)` lacks those. Every other world answers them from `parents(of:)`. One question of a declaration's
/// children is a requirement too, whether it builds a child with an override of its own, since a mock world's top graph
/// holds each frontier as a leaf: it answers as the mock worlds' shared graph does, a fact of the module passed to every
/// top graph once (`TypeFactsGraph.FrontierRows`).
protocol NodeRecordParentFacts {
	func parents(of declaration: DeclarationID) -> ArraySlice<TypeFactsParent>
	/// Whether some parent of `declaration` is an actor the mock builds with its initializer
	/// (`NodeRecords.isActorBuiltWithInitializer(_:in:)`), which is sent the node.
	func isSentToActor(_ declaration: DeclarationID) -> Bool
	/// Whether some body that builds each declaration is built in a `@Sendable` function or beneath one
	/// (`NodeRecords.reachedInsideAnswers(in:)`), folded once for every declaration of a whole world ahead of
	/// its walk (`NodeRecordWholeWorldFacts.answerOverridesLocalParentChains()`), or of the shared graph a row's world reads
	/// (`MockWorldsRowWorld`); empty for any other world, whose nodes nothing fulfills keep the walk.
	var reachedInsideSendableFunctionAnswers: [Bool] { get }
}

extension NodeRecordParentFacts {
	func isReachedInsideSendableFunction(_ declaration: DeclarationID) -> Bool {
		reachedInsideSendableFunctionAnswers[Int(declaration)]
	}

	var parentChainAnswers: [NodeRecordParentChainAnswers] {
		[]
	}
}

/// What a declaration's chain of one-parent parents answers, folded once per whole world.
struct NodeRecordParentChainAnswers: Sendable {
	/// Whether the declaration reads its overrides beneath a child of a `@Sendable` function that captures the local
	/// (`NodeRecords.readsOverridesOfChildCapturingLocal(_:in:)`); a world not folded walks each question's chain itself.
	let readsOverridesOfChildCapturingLocal: Bool
	/// Whether the declaration lies beneath a node built in a `@Sendable` function that is handed its configuration
	/// (`NodeRecords.isBeneathSendableNodeHandedItsConfiguration(_:in:)`). Only a whole mock world's walk asks it, and that
	/// world is folded ahead of its walk; a world that takes rows answers `false` before it reads this.
	let isBeneathSendableNodeHandedItsConfiguration: Bool
}

/// What the members of a mock's loops of builders are found by (`NodeRecords.isMockLoopMember(_:in:)`): only a whole world
/// answers it, since a row of the mock worlds' shared graph holds no part of a loop of builders (`MockWorldsRows`).
protocol NodeRecordMockLoopFacts: NodeRecordVariantFacts, NodeRecordWorldCounts, NodeRecordParentFacts, NodeRecordLoopFacts {
}

/// The members a declaration of a loop of builders makes again, and the calls each makes: what the loop kinds read.
protocol NodeRecordLoopFacts {
}

/// The cycle identity of a declaration, which the cycle kinds read.
protocol NodeRecordCycleFacts {
}

/// What the parameters of a production world's cycle functions read beyond the frozen interface: only a world node records
/// are made of whole (`NodeRecords.init(world:seamHoles:outerDeclarations:declaredTypeNames:)`) holds a cycle, so
/// only `TypeFactsGraph` answers it, and a mock world's rows, whose shared graph holds none, need not.
protocol NodeRecordCycleParameterSources {
	/// The parameters each variant's function takes at the first place a walk from the root builds it, as today's tree
	/// solves them, a call that closes a cycle on any declaration being built above it included
	/// (`TypeFactsGraph.variantCycleParameters(of:)`).
	func placeCycleParameters(in cycleFacts: TypeFactsCycleFacts) -> TypeFactsVariantCycleParameters
}

/// The route the root's body first reaches a declaration by.
protocol NodeRecordRouteFacts {
	func firstRoute(to declaration: DeclarationID) -> [DeclarationID]
}

/// The fills a world's seam calls pass, and the fields each binds: what a seam call's fill levels read.
protocol NodeRecordFillFacts {
}

/// What a world's records read of a node beside the frozen interface (`TypeFactsWorld`): the scope it builds and the
/// property it builds as, from which a node's construction facts come until the facts' columns hold them. Only the walk
/// that orders the records and the checks that refuse a world read the calls; each record reads `NodeRecordVariantFacts`.
/// A kind's files take the world as only the protocols above whose asks they make, so a kind that would read more of it
/// fails to compile rather than reaching past its facts. It holds what a row of the mock worlds' shared graph answers
/// (`MockWorldsRowWorld`), whose record is made by the same maker: the claims and the maker serve every kind, and reach
/// what only a whole world answers (`NodeRecordWholeWorldFacts`) through `wholeWorld`. What takes the whole world (making the records, the cycle parameters the facts
/// compute) takes `NodeRecordWholeWorld`.
protocol NodeRecordSources: TypeFactsRecordReads, NodeRecordVariantFacts, NodeRecordWorldCounts, NodeRecordParentFacts, NodeRecordLoopFacts {
}

/// What only a world whose records are made whole answers: the calls of each variant, the cycles, the routes to holes, the
/// fills and the records of filled calls, which the walk, the claims of production's kinds and of public mock calls, and
/// their records read. A row of the mock worlds' shared graph is asked none of them (`NodeRecordSources.wholeWorld`).
protocol NodeRecordWholeWorldFacts: NodeRecordRootBody, NodeRecordCallSources, NodeRecordCycleFacts, NodeRecordRouteFacts, NodeRecordFillFacts, NodeRecordMockLoopFacts {
}

/// The root's body, which only a whole world has: a row of the mock worlds' shared graph holds declarations built beneath
/// the worlds' roots, never a root's body.
protocol NodeRecordRootBody: NodeRecordEdgeFacts {
	/// The variant the root's body is: `TypeFactsWorld.rootVariant(_:)` of the world's one root. The records read the root
	/// here, never as a literal (`SourceRule.nodeRecordsRootLiteral`).
	var rootVariant: VariantID { get }
}

/// A world whose records are made whole, every world but a row of the mock worlds' shared graph: the facts every track
/// reads (`TypeFactsWorld`) beside what a record reads (`NodeRecordSources`).
typealias NodeRecordWholeWorld = NodeRecordCycleParameterSources & NodeRecordSources & NodeRecordWholeWorldFacts & TypeFactsWorld

extension NodeRecordSources {
	func buildsMockChildWithOverride(_ declaration: DeclarationID) -> Bool {
		NodeRecords.buildsMockChildWithOverride(amongEdgesOf: declaration, in: self)
	}
}

extension TypeFactsGraph: NodeRecordSources, NodeRecordEdgeFacts, NodeRecordWholeWorldFacts, NodeRecordCycleParameterSources {
	func formProperty(_ form: Int32) -> Property? {
		form < 0 ? nil : propertyTable[Int(form)]
	}

	var rootLevelNames: MockRootNames {
		mockRootNames
	}

	func placeCycleParameters(in cycleFacts: TypeFactsCycleFacts) -> TypeFactsVariantCycleParameters {
		variantCycleParameters(of: cycleFunctionParameters(in: cycleFacts))
	}

	func scope(of declaration: DeclarationID) -> ConstructionScope {
		graph.nodes[Int(declaration)].scope
	}

	func property(of declaration: DeclarationID) -> Property? {
		graph.nodes[Int(declaration)].property
	}

	func text(ofLabel label: WorldLabelID) -> String {
		labelTexts[Int(label)]
	}

	/// A graph with no root (the mock worlds' shared graph, whose variants start from the calls the worlds make into it,
	/// `MockWorldsSharedGraph`) answers a variant that is none of its own: it equals no variant, and nothing reads its
	/// edges, since no body of such a graph is the root's.
	var rootVariant: VariantID {
		hasRoot ? rootVariant(0) : TypeFactsGraph.noRoot
	}

	/// The root's declaration; a declaration that is none of its own for a graph with no root, as `rootVariant` is.
	var rootDeclaration: DeclarationID {
		hasRoot ? declaration(of: rootVariant(0)) : TypeFactsGraph.noRoot
	}

	/// A declaration of a mock world's top graph that the world also reaches through a parent of the shared graph answers
	/// from all of the world's parents (`parentsAcrossSharedGraph`), as the world built whole does; any other from
	/// `parents(of:)`.
	func isBuiltByRootAlone(_ declaration: DeclarationID) -> Bool {
		if let acrossSharedGraph = parentsAcrossSharedGraph(of: declaration) {
			acrossSharedGraph.isBuiltByRootAlone
		} else {
			hasRoot && parents(of: declaration).allSatisfy { $0.parent == rootDeclaration }
		}
	}

	func isSentToActor(_ declaration: DeclarationID) -> Bool {
		if let acrossSharedGraph = parentsAcrossSharedGraph(of: declaration) {
			acrossSharedGraph.isSentToActor
		} else {
			parents(of: declaration).contains { NodeRecords.isActorBuiltWithInitializer($0.parent, in: self) }
		}
	}

	private func parentsAcrossSharedGraph(of declaration: DeclarationID) -> MockWorldsSharedGraph.ParentsAcrossSharedGraph? {
		parentsAcrossSharedGraph.isEmpty ? nil : parentsAcrossSharedGraph[Int(declaration)]
	}

	/// What a graph with no root answers for its root: no declaration and no variant has it.
	static var noRoot: Int32 {
		-1
	}
}

/// The records of one world's places, made from its per-type facts (`TypeFactsWorld`) with no `ScopeGenerator`: one
/// `BuiltPlaceRecord` per variant, and the root's body as the places it builds, in order. A variant's place is made once
/// and shared by every call of it, so the engine reads it once per view (`TypeKeyLayout.read(_:)`).
///
/// Records are made only for a world each of whose nodes is built by its type's initializer, off every cycle, a record per
/// variant, as a constant or in any of SafeDI's wrappers, erased or not (`NodeRecordKind`); any other world is refused
/// with the first kind it holds. A `@Sendable` function that captures a wrapper that is not `Sendable` is reported from
/// the world's fold (`WorldCaptureFold`), whatever the root is laid out from.
///
/// A record reads only what every call into its variant gives alike: the variant's key and its declaration's own facts
/// (`NodeRecordVariantFacts`), never one call's sources. Each `PlaceRead.source` is the label `createInitializerArguments`
/// names, which the engine resolves per view, or the instance of a lazily instantiated property declared above the node,
/// which a receive by value reads where the variant's key says a lazy wrapper answers it
/// (`lazilyInstantiatedInstanceProperties(of:variant:in:)`). That holds only while both key projections are inert: no receive only if available,
/// and no cycle, so nothing is still being built where it is read. A node that receives a property only if available
/// (`receivesOnlyIfAvailable`) reads what each call of its variant finds (`OnlyIfAvailableAnswers`, from the calls and
/// `TypeFactsEdge.buildPosition`, since the world's answers do not model sibling order), never a variant's keys, and a
/// world whose calls of one variant find different answers is refused. Records still carry today's `functionName`, which
/// the engine's allocator names apart.
struct NodeRecords: Sendable {

	/// How the records answer the world's receives and renames only if available, which a mock world's rows are compared
	/// against (`MockWorldsRows.differences(fromWorldsBuiltWhole:)`). Held as long as the records: a set and an answer per
	/// variant.
	let onlyIfAvailableAnswers: OnlyIfAvailableAnswers

	/// The root's body: a place for each of the root's children, in the order the root builds them, indented as a root's
	/// statements are.
	let rootBody: [GeneratedCode]
	/// The members of a mock's loops of builders whose every function this walk made takes their level and reads none of
	/// it, which a second walk leaves the level out of (`init(world:seamHoles:outerDeclarations:declaredTypeNames:frontierRows:filledCalls:solvedCycleFunctionParameters:)`);
	/// empty for a second walk and for every other world.
	let membersReadingNoLevel: Set<DeclarationID>

	/// The holes the root's tree reaches along more than one path, each placed once for each path
	/// (`placesOfHolesOnSeveralPaths`).
	let holesPlacedPerPath: Set<DeclarationID>
	/// Whether a seam call of the world passes `nil` for a parameter its tier omits, or no tier takes, where the world holds
	/// a value for it (`DeclarationsAnsweringReads.seamCallOmitsProvidedValue`): the root's world is judged for the error.
	let seamCallOmitsProvidedValue: Bool
	/// The parameters each variant's function takes, by variant, as its record declares them: empty for a variant no call
	/// closes a cycle on. The capture fold reads them (`WorldCaptureFold`), so a root laid out from its records solves its
	/// cycle functions only as the records solve them.
	let functionParametersByVariant: [[Property]]
	/// The bodies of the per-type plan's variants, each a variant on a cycle, which the root's body and theirs call by index
	/// (`ClosingPlaceRecord.targetVariant`): the variant `VariantSharedAcrossFamilies` lays out, or the variants of a world
	/// whose cycle members are built two ways, or none where the root's body holds each place as today's tree builds it.
	let cycleVariants: [CycleVariantRecord]

	/// The declarations of the `Sendable` structs a mock root's loops of `@Sendable` members are handed their level's
	/// overrides in, which `mock()` declares before its body, their lines unindented (`NodeRecords.SendableLoopStruct`).
	let mockLoopSendableStructDeclarations: [String]

	/// Which functions a mock root's calls enter the places of its cycles with, which decides what `mock()` declares for
	/// them (`MockEnteredSlot.mockEnteredPlacesDeclaration(form:entersNearest:passes:leavesOut:slotCount:)`); `nil` for a world with no
	/// cycle and for a production root's.
	let mockEnteredPlacesUse: MockEnteredPlacesUse?

	/// The types of the configurations a mock root's functions that take the places entered are handed, where an actor
	/// is sent a value such a function builds (`mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable(in:slots:)`);
	/// `nil` where none is, and for a world with no cycle and a production root's.
	let mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable: MockConfigurationTypeNamesThatMustBeSendable?

	/// Each variant's declaration.
	let declarationByVariant: [DeclarationID]

	/// By variant.
	let records: [PlaceRecord?]

	/// Each declaration's kind.
	let kinds: [NodeRecordKind]

	/// What each variant's body holds, in the order it builds it, by variant, in a mock root's world; empty in a production
	/// root's.
	let bodyEntries: [[BodyEntry]]

}

/// The kinds of node `NodeRecords` makes a record of. Each is made by one file of this folder, `NodeRecords+<Kind>.swift`,
/// which holds its classifier (whether a node is of the kind) and its record. A world holding a node of no kind is
/// refused whole.
enum NodeRecordKind: Sendable {
	/// A constant or an `Instantiator` built by its type's initializer or `instantiate()`, off every cycle, with nothing
	/// received only if available, renamed or filled in its scope.
	case builtByInitializer
	/// A seam of another module built inline, because no module SafeDI knows generates its initializer, and otherwise a
	/// node `builtByInitializer` makes: its line ends with the comment that says why (`NodeRecords+InlineSeam.swift`).
	case inlineSeam
	/// A call of another module's seam that passes it no builder, made as a node `builtByInitializer` makes the seam's leaf,
	/// whose builder function begins with the call's guard line (`NodeRecords+SeamCall.swift`).
	case seamCall
	/// A property instantiated only if available that no declaration fulfills, bound to `nil` and written as text
	/// (`NodeRecords+UnavailableDependency.swift`).
	case unavailableDependency
	/// A node that would be of kind `builtByInitializer` but that its type receives a property only if available, which its
	/// construction is passed where the variant's calls find it available, and `nil` where not (`OnlyIfAvailableAnswers`).
	case receivesOnlyIfAvailable
	/// A rename a scope declares (`@Received(fulfilledByDependencyNamed:ofType:)`), written as text: bound from its fulfilling
	/// property, or, only if available, to `nil` where no declaration it reads is available (`NodeRecords+Rename.swift`).
	case rename
	/// An `ErasedInstantiator`, or a constant or an `Instantiator` erased to its property's type (`NodeRecords+Erased.swift`).
	case erased
	/// A `LazilyInstantiated`, erased or not (`NodeRecords+Lazy.swift`).
	case lazy
	/// A `SendableInstantiator`, erased or not, or a `SendableLazilyInstantiated` (`NodeRecords+Sendable.swift`).
	case sendable
	/// A hole a seam's tree declares, whose place is its site's code, or a property passed `nil` in any other world
	/// (`NodeRecords+SeamHole.swift`).
	case seamHole
	/// A node on a cycle, otherwise of stage 1's kinds, whose children's places include the closing place of each call back
	/// to a place being built above it (`NodeRecords+Cycle.swift`).
	case cycle
	/// A node of a mock root's world whose record is the one production makes of it (`builtByInitializer`'s, erased or
	/// lazy as the node is), decorated with its override, which it reads before it calls its type's initializer
	/// (`NodeRecords+MockDecoration.swift`).
	case mockConstruction
	/// A constant or an `Instantiator` built by a call of another module's public mock, which passes the called mock its own
	/// `SafeDIOverrides` and fills no builder (`NodeRecords+PublicMockCall.swift`).
	case publicMockCall
	/// A property instantiated only if available that no declaration fulfills, in a mock root's world: bound to the
	/// override `mock()` takes of it, or to `nil` where it takes none (`NodeRecords+MockUnavailableDependency.swift`).
	case mockUnavailableDependency
}

