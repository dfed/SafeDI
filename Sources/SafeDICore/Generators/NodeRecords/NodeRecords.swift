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
	/// A seam's call inside a fill of the node's call reads a value of the fill's case, which the fill then takes by itself: the
	/// fill's facts do not hold that read yet.
	case fillCallReadsCasePayload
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
	/// A loop of builders in a seam's own tree, whose levels the tree holds in a box and whose members bind its holes'
	/// payloads, which node records do not write.
	case builderLoopBoxed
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
	/// The arguments of the construction of `declaration`'s scope that are fields of its mock configuration.
	func mockConfigurationFieldArguments(of declaration: DeclarationID) -> [(position: Int, argument: Initializer.Argument)]
	func isOnCycle(_ declaration: DeclarationID) -> Bool
	func edges(from declaration: DeclarationID) -> ArraySlice<Int32>
	func reads(of declaration: DeclarationID) -> ArraySlice<ReadID>
	func read(_ read: ReadID) -> Read
	func declaration(of variant: VariantID) -> DeclarationID
	/// The root's declaration, the declaration of `rootVariant`.
	var rootDeclaration: DeclarationID { get }
	/// Whether every body that builds `declaration` is the root's, which declares what a mock root binds for it. Never so
	/// in a graph with no root: a declaration the mock worlds share is built beneath a root's child at the nearest
	/// (`MockWorldsTable`), also one the worlds call first, which has no parent in that graph.
	func isBuiltByRootAlone(_ declaration: DeclarationID) -> Bool
	func keys(of variant: VariantID) -> ArraySlice<AnswerID>
	func outcomes(of variant: VariantID) -> ArraySlice<TypeFactsOutcome>
	/// The property the declaration that gives a key is declared as, `nil` for a key no declaration gives (`nil`, or a
	/// parameter's key, which names only the wrapper kind that answers it: `TypeFactsGraph.optionalParameterKey(of:)`).
	func declaredProperty(ofKey key: AnswerID) -> Property?
	func scope(of declaration: DeclarationID) -> ConstructionScope
	/// The property the declaration is built as, `nil` for the root.
	func property(of declaration: DeclarationID) -> Property?
	/// Whether the declaration's built value is erased to its property's type (`erasedToConcreteExistential`).
	func isErased(_ declaration: DeclarationID) -> Bool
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
	var declarationCount: Int { get }
}

/// How many variants a whole world holds, for a walk that visits every one of them (`NodeRecordWorldCounts`).
protocol NodeRecordVariantCount {
	var variantCount: Int { get }
}

/// What each call of a variant hands its callee, and which variant it calls: what the walk that orders the records and the
/// checks that compare a variant's calls read, never a record (`NodeRecordVariantFacts`).
protocol NodeRecordCallSources {
	func calls(of variant: VariantID) -> ArraySlice<VariantID>
	func sources(ofCall edgeIndex: Int, of variant: VariantID) -> ArraySlice<AnswerSource>
	func answer(_ answer: AnswerID) -> TypeFactsAnswer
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
	/// Whether exactly one body builds `declaration`.
	func hasExactlyOneParent(_ declaration: DeclarationID) -> Bool
	/// Whether the first parent of `declaration` is a node other than the root that is built in a `@Sendable` function
	/// of its own and captures the local its override is read into (`NodeRecords.capturesOverridesLocal(_:in:)`), as
	/// `NodeRecords.readsOverridesCapturedBySendableFunction(_:in:slots:)` asks.
	func firstParentCapturesOverridesLocal(_ declaration: DeclarationID) -> Bool
	/// Whether `declaration` builds a child with an override of its own (`NodeRecords.buildsMockChildWithOverride(_:in:)`).
	/// A frontier of a mock world's top graph is a leaf there, so it answers as the mock worlds' shared graph does
	/// (`TypeFactsGraph.FrontierRows.buildsMockChildWithOverride`); every other world answers from `edges(from:)`.
	func buildsMockChildWithOverride(_ declaration: DeclarationID) -> Bool
	/// Whether the world takes rows of the mock worlds' shared graph: a row's world (`MockWorldsRowWorld`), whose parents
	/// are the shared graph's, or a mock world's top graph with a frontier, whose frontiers hold rows: rows answer parents
	/// from the shared graph, which no world logs, so such a world keeps refusing the `@Sendable` shapes whose records read
	/// a node's parents (`NodeRecords.mockSendableRefusals(of:in:filledCalls:)`).
	var takesRows: Bool { get }
	/// What each declaration's chain of parents answers (`NodeRecordParentChainAnswers`), folded once for every declaration
	/// of a whole world ahead of its walk (`NodeRecordWholeWorldFacts.answerOverridesLocalParentChains()`); empty for any
	/// world that was not.
	var parentChainAnswers: [NodeRecordParentChainAnswers] { get }
	/// Whether some body that builds each declaration is built in a `@Sendable` function or beneath one
	/// (`NodeRecords.reachedInsideAnswers(in:)`), folded once for every declaration of a whole world ahead of
	/// its walk (`NodeRecordWholeWorldFacts.answerOverridesLocalParentChains()`), or of the shared graph a row's world reads
	/// (`MockWorldsRowWorld`); empty for any other world, whose nodes nothing fulfills keep the walk.
	var reachedInsideSendableFunctionAnswers: [Bool] { get }
	/// Whether some body that builds each declaration is built beneath an actor's argument or a cycle
	/// (`NodeRecords.reachedInsideAnswers(in:)`), folded with `reachedInsideSendableFunctionAnswers` wherever it is.
	var reachedBeneathActorArgumentOrCycleAnswers: [Bool] { get }
	/// Whether some body that builds `declaration` is built in a `@Sendable` function or beneath one, as
	/// `reachedInsideSendableFunctionAnswers` answers it, which a row's world asks of the world it is made for
	/// (`MockWorldsRowWorld`): the shared graph alone lacks the world's declarations above its frontiers.
	func isReachedInsideSendableFunction(_ declaration: DeclarationID) -> Bool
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
	/// The members any variant of `declaration` makes again (`TypeFactsWorld.madeAgainByAnyVariant(from:)`).
	func madeAgainByAnyVariant(from declaration: DeclarationID) -> ArraySlice<Int32>
	/// The strongly connected component of `declaration` over the world's edges (`TypeFactsWorld.component(of:)`): a
	/// member of a loop on a cycle is built by a parent of its own component only where a call closes the cycle on it.
	func component(of declaration: DeclarationID) -> ComponentID
}

/// The members a declaration of a loop of builders makes again, and the calls each makes: what the loop kinds read.
protocol NodeRecordLoopFacts {
	/// The world's loops of builders, which answer what a declaration's members make again (`TypeFactsWorld.madeAgain(from:)`)
	/// and the members two parents share apart (`TypeFactsWorld.loopMembersSharedApart`); `nil` where the world has none,
	/// where `madeAgain(of:)` answers nothing for every node too, so a loop's ask answers without walking the world
	/// (`NodeRecords.isMockLoopMember(_:in:)`). A row of the mock worlds' shared graph holds no part of a loop of builders
	/// (`MockWorldsRows`), so its world answers `nil`.
	var loopsOfBuilders: TypeFactsGraph? { get }
	/// The members `variant` makes again, and the property it rebinds each as (`TypeFactsWorld.madeAgain(of:)`,
	/// `madeAgainProperties(of:)`), which a record of the variant rebinds.
	func madeAgain(of variant: VariantID) -> ArraySlice<Int32>
	func madeAgainProperties(of variant: VariantID) -> [Property]
}

/// The cycle identity of a declaration, which the cycle kinds read.
protocol NodeRecordCycleFacts {
	func cycle(of declaration: DeclarationID) -> CycleID
}

/// What the parameters of a production world's cycle functions read beyond the frozen interface: only a world node records
/// are made of whole (`NodeRecords.init(world:seamTree:seamHoles:outerDeclarations:declaredTypeNames:)`) holds a cycle, so
/// only `TypeFactsGraph` answers it, and a mock world's rows, whose shared graph holds none, need not.
protocol NodeRecordCycleParameterSources {
	/// The parameters each variant's function takes at the first place a walk from the root builds it, as today's tree
	/// solves them, a call that closes a cycle on any declaration being built above it included
	/// (`TypeFactsGraph.variantCycleParameters(of:)`).
	func placeCycleParameters(in cycleFacts: TypeFactsCycleFacts) -> TypeFactsVariantCycleParameters
	/// `placeCycleParameters(in:)` from the parameters of the functions lazy cycles close on that the caller already solved
	/// (`TypeFactsGraph.cycleFunctionParameters(in:)`), so that a world's cycle functions are solved once.
	func placeCycleParameters(of solved: TypeFactsCycleFunctionParameters) -> TypeFactsVariantCycleParameters
	/// Whether no declaration's subtree receives anything from above it, fills included: then no function a cycle closes on
	/// receives a label from above its place, every function's parameters are empty, and none is solved. Linear in the
	/// world's declarations and their received rows.
	var receivesNothingFromAbove: Bool { get }
	/// `parameterOrder(of:among:in:)` with each of `joined` too, where the walk first meets a receive of it: a label the
	/// declaration's subtree receives in a form that no declaration of the label nearer to it provides. `labels(of:)` holds no
	/// such label, since the facts hide a label behind its nearest declaration, while today's tree takes it as a parameter
	/// where a place between the function and a call that closes on it declares it (`CycleParameter`), and orders it where
	/// its body first receives it (`ScopeGenerator.inOrderTheBodyFirstReceives`).
	func parameterOrder(of declaration: DeclarationID, among labels: Set<WorldLabelID>, joining joined: Set<WorldLabelID>, in cycleFacts: TypeFactsCycleFacts) -> [WorldLabelID]
	/// The ID of the label spelled `text`, or `nil` where no declaration or read of the world has it.
	func labelID(spelled text: String) -> WorldLabelID?
}

/// The route the root's body first reaches a declaration by.
protocol NodeRecordRouteFacts {
	func firstRoute(to declaration: DeclarationID) -> [DeclarationID]
}

/// The fills a world's seam calls pass, and the fields each binds: what a seam call's fill levels read.
protocol NodeRecordFillFacts {
	var fillCount: Int { get }
	func fill(_ index: Int) -> TypeFactsFill
	func fields(ofFill index: Int) -> ArraySlice<TypeFactsFillField>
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
	/// The module's call parts of the calls of other modules' public mocks (`MockWorldsCallParts`), which a world's call
	/// reads where many roots make it.
	var publicMockCallParts: MockWorldsCallParts { get }
	/// The world whose records are made whole that this world is (`NodeRecordWholeWorld`).
	associatedtype WholeWorld: NodeRecordWholeWorld
	/// This world, where its records are made whole; `nil` for a row of the mock worlds' shared graph
	/// (`MockWorldsRowWorld`). The claims and the record maker ask what only a whole world answers of this alone: a row
	/// is a mock world's, which no production kind claims, and holds no fill or call of another module's public mock.
	var wholeWorld: WholeWorld? { get }
}

/// What only a world whose records are made whole answers: the calls of each variant, the cycles, the routes to holes, the
/// fills and the records of filled calls, which the walk, the claims of production's kinds and of public mock calls, and
/// their records read. A row of the mock worlds' shared graph is asked none of them (`NodeRecordSources.wholeWorld`).
protocol NodeRecordWholeWorldFacts: NodeRecordRootBody, NodeRecordCallSources, NodeRecordCycleFacts, NodeRecordRouteFacts, NodeRecordFillFacts, NodeRecordMockLoopFacts {
	/// Whether the edge at `edgeIndex` among `declaration`'s edges is a fill a call inside an enclosing call's fill passes by
	/// name, which no record builds (`OrderedGraph.isReenteredFill`).
	func isReenteredFill(from declaration: DeclarationID, edgeIndex: Int) -> Bool
	/// Whether some fill edge of the world is re-entered (`isReenteredFill(from:edgeIndex:)`).
	var holdsReenteredFill: Bool { get }
	/// Whether the walk built a copy of a declaration beneath a fill (`TypeFactsGraph.holdsFillCopies`).
	var holdsFillCopies: Bool { get }
	/// Whether a call builds `variant`'s body inside a `@Sendable` function, folded over this world's own calls only, or
	/// `nil` where the world takes rows (`NodeRecordParentFacts.takesRows`): there the mark is the shared graph's, folded
	/// over every world (`MockWorldsSharedGraph.finishJoinedFacts()`), which no record reads, so the cycle members it would
	/// mark keep the walk. Only a whole world asks: a row of the shared graph holds no cycle (`MockWorldsTable`).
	func sendableMarkOfOwnCalls(_ variant: VariantID) -> Bool?
	/// The records of `call`, a seam call of a root's tree that fills places of the seam it calls (`FilledCallRecords`), or
	/// why node records leave the call to the tree.
	/// - Parameter seamTree: What the root, where it is a seam, is handed; `nil` for any other root.
	/// - Parameters:
	///   - variant: The variant the call is reached as: a call reached on several routes has records per variant, each read
	///     of its route's callers.
	///   - enclosing: What the calls whose fills hold the call declare (`EnclosingFilledCalls`).
	///   - callerSources: The sources of the world's fills' caller reads, made the first time any filled call's records are
	///     and read by each after it (`FilledCallRecordsMemo`).
	///   - seamCallRoutes: The routes of `seamTree`'s calls (`SeamCallRoutes`), made the first time a filled call passes a
	///     builder up and read by each after it.
	///   - findingRoutes: What the world's answers of fill findings read of its routes, made and kept the same way.
	///   - fillReferences: What the walks of the fills of calls made before found for the calls inside them, which the
	///     call reads of its own and adds to (`FillReferencesMemo`).
	func filledCallRecords(of call: DeclarationID, variant: VariantID, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, enclosing: EnclosingFilledCalls, callerSources: inout FillCallerSources?, seamCallRoutes: inout SeamCallRoutes?, findingRoutes: inout FillFindingsFromFacts.Routes?, fillReferences: inout FillReferencesMemo) -> Result<FilledCallRecords, NodeRecordRefusal>
	/// The records of `call`, a call of another module's public mock at a mock root's level that fills places of the mock it
	/// calls (`PublicMockFilledCallRecords`), reached as `variant`, or why node records leave the call to the walk. A call
	/// reached on several routes has records per variant, since one route can build it inside a `@Sendable` function and
	/// another outside one, where the builders `mock()` takes for its places are of other families.
	/// - Parameter publicMockCalls: What the records of the world's calls of public mocks made before found, which the
	///   call's records read and add to (`PublicMockFilledCallsMemo`).
	func publicMockFilledCallRecords(of call: DeclarationID, variant: VariantID, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, mockRootHoles: SeamHoles?, callPath: [Property]?, callerSources: inout FillCallerSources?, publicMockCalls: inout PublicMockFilledCallsMemo) -> Result<PublicMockFilledCallRecords, NodeRecordRefusal>
	/// The levels `call`, a call of another module's public mock, hands its fills placed at `callPath`, or along the shortest
	/// path where `callPath` is `nil` (`FillInnerScopes.ofPublicMockCall(_:in:mockRootHoles:callPath:)`); `nil` where none can be made.
	func publicMockCallLevels(of call: DeclarationID, mockRootHoles: SeamHoles, callPath: [Property]?) -> FillInnerScopes?
	/// The records of `call`, reached as `variant`, as a call inside `reenteringFill`, a fill of another call, re-enters its
	/// root level functions (`PublicMockFilledCallRecords.of(call:variant:in:mockRootHoles:callerSources:publicMockCalls:reenteredFrom:)`).
	func publicMockFilledCallRecords(of call: DeclarationID, variant: VariantID, reenteredFrom reenteringFill: VariantID, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, mockRootHoles: SeamHoles?, callerSources: inout FillCallerSources?, publicMockCalls: inout PublicMockFilledCallsMemo) -> Result<PublicMockFilledCallRecords, NodeRecordRefusal>
	/// The sources of the world's fills' caller reads, made the first time any filled call's records, or a call's variants,
	/// are asked for, and read by each after it (`FilledCallRecordsMemo`).
	func fillCallerSources(seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, callerSources: inout FillCallerSources?) -> FillCallerSources
	/// Folds `overridesLocalParentChainAnswers`, `sendableNodeHandedConfigurationAnswers` and
	/// `reachedInsideSendableFunctionAnswers` for every declaration, once, so
	/// that a mock root's walk, which asks them of each node, never walks a chain of parents again for each node beneath it.
	mutating func answerOverridesLocalParentChains()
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
	var wholeWorld: TypeFactsGraph? {
		self
	}

	var loopsOfBuilders: TypeFactsGraph? {
		madeAgain == nil ? nil : self
	}

	var rootLevelNames: MockRootNames {
		mockRootNames
	}

	func placeCycleParameters(in cycleFacts: TypeFactsCycleFacts) -> TypeFactsVariantCycleParameters {
		variantCycleParameters(of: cycleFunctionParameters(in: cycleFacts))
	}

	func placeCycleParameters(of solved: TypeFactsCycleFunctionParameters) -> TypeFactsVariantCycleParameters {
		variantCycleParameters(of: solved)
	}

	var receivesNothingFromAbove: Bool {
		graph.nodes.indices.allSatisfy { receives.receivedIncludingFills(inRow: $0).isEmpty }
	}

	/// A mock world's top graph has a frontier where any node holds rows (`frontierBuildsMockChildWithOverride`).
	var takesRows: Bool {
		!frontierBuildsMockChildWithOverride.isEmpty
	}

	/// A world that takes no rows folds the mark over its own calls alone; a top graph with a frontier takes its frontiers'
	/// marks from the shared graph, joined over every world.
	func sendableMarkOfOwnCalls(_ variant: VariantID) -> Bool? {
		takesRows ? nil : buildsInSendableFunction(variant)
	}

	func buildsMockChildWithOverride(_ declaration: DeclarationID) -> Bool {
		if !frontierBuildsMockChildWithOverride.isEmpty, let answer = frontierBuildsMockChildWithOverride[Int(declaration)] {
			answer
		} else {
			NodeRecords.buildsMockChildWithOverride(amongEdgesOf: declaration, in: self)
		}
	}

	func scope(of declaration: DeclarationID) -> ConstructionScope {
		graph.nodes[Int(declaration)].scope
	}

	func property(of declaration: DeclarationID) -> Property? {
		graph.nodes[Int(declaration)].property
	}

	func isErased(_ declaration: DeclarationID) -> Bool {
		graph.nodes[Int(declaration)].key.erasedToConcreteExistential
	}

	func text(ofLabel label: WorldLabelID) -> String {
		labelTexts[Int(label)]
	}

	func fillCallerSources(seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, callerSources: inout FillCallerSources?) -> FillCallerSources {
		let sources = callerSources ?? FillCallerSources(world: self, seamTree: seamTree)
		callerSources = sources
		return sources
	}

	func filledCallRecords(of call: DeclarationID, variant: VariantID, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, enclosing: EnclosingFilledCalls, callerSources: inout FillCallerSources?, seamCallRoutes: inout SeamCallRoutes?, findingRoutes: inout FillFindingsFromFacts.Routes?, fillReferences: inout FillReferencesMemo) -> Result<FilledCallRecords, NodeRecordRefusal> {
		let sources = fillCallerSources(seamTree: seamTree, callerSources: &callerSources)
		// A call in a seam's own tree claims its names apart from the names the seam binds for its builders, as the tree's
		// call does (`SeamHoles.namesBoundForBuilders`).
		return Result { () throws(NodeRecordRefusal) -> FilledCallRecords in try FilledCallRecords.of(call: call, variant: variant, in: self, seamTree: seamTree, reservedNames: seamTree?.namesBoundForBuilders ?? [], enclosing: enclosing, callerSources: sources, seamCallRoutes: &seamCallRoutes, findingRoutes: &findingRoutes, fillReferences: &fillReferences) }
	}

	func publicMockCallLevels(of call: DeclarationID, mockRootHoles: SeamHoles, callPath: [Property]?) -> FillInnerScopes? {
		FillInnerScopes.ofPublicMockCall(call, in: self, holdingHoles: mockRootHoles, callPath: callPath)
	}

	func publicMockFilledCallRecords(of call: DeclarationID, variant: VariantID, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, mockRootHoles: SeamHoles?, callPath: [Property]?, callerSources: inout FillCallerSources?, publicMockCalls: inout PublicMockFilledCallsMemo) -> Result<PublicMockFilledCallRecords, NodeRecordRefusal> {
		let sources = fillCallerSources(seamTree: seamTree, callerSources: &callerSources)
		// A call of a key the module's store holds is made of its part (`MockWorldsCallParts`), once for the module, which
		// takes no builders of the mock root's own places: a public mock whose tree holds places hands the call its holes, whose
		// fills take the structs of its own levels (`FillInnerScopes.ofPublicMockCall(_:in:mockRootHoles:)`).
		if mockRootHoles == nil, let records = PublicMockFilledCallRecords.ofStoredCallPart(call: call, variant: variant, in: self, callerSources: sources) {
			return .success(records)
		} else {
			return Result { () throws(NodeRecordRefusal) -> PublicMockFilledCallRecords in try PublicMockFilledCallRecords.of(call: call, variant: variant, in: self, mockRootHoles: mockRootHoles, callPath: callPath, callerSources: sources, publicMockCalls: &publicMockCalls) }
		}
	}

	func publicMockFilledCallRecords(of call: DeclarationID, variant: VariantID, reenteredFrom reenteringFill: VariantID, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, mockRootHoles: SeamHoles?, callerSources: inout FillCallerSources?, publicMockCalls: inout PublicMockFilledCallsMemo) -> Result<PublicMockFilledCallRecords, NodeRecordRefusal> {
		let sources = fillCallerSources(seamTree: seamTree, callerSources: &callerSources)
		return Result { () throws(NodeRecordRefusal) -> PublicMockFilledCallRecords in try PublicMockFilledCallRecords.of(call: call, variant: variant, in: self, mockRootHoles: mockRootHoles, callerSources: sources, publicMockCalls: &publicMockCalls, reenteredFrom: reenteringFill) }
	}

	/// The declaration `key` names, `nil` for no key and for the key of a twin being built, which stands for every twin of
	/// its cycle identity and names none.
	func declaredProperty(ofKey key: AnswerID) -> Property? {
		// An answer that stands for twins being built names no one property (`TypeFactsGraph.answers`).
		key >= 0 && answerProperties[Int(key)] >= 0 ? propertyTable[Int(answerProperties[Int(key)])] : nil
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

	func hasExactlyOneParent(_ declaration: DeclarationID) -> Bool {
		if let acrossSharedGraph = parentsAcrossSharedGraph(of: declaration) {
			acrossSharedGraph.count == 1
		} else {
			parents(of: declaration).count == 1
		}
	}

	func firstParentCapturesOverridesLocal(_ declaration: DeclarationID) -> Bool {
		if let acrossSharedGraph = parentsAcrossSharedGraph(of: declaration) {
			acrossSharedGraph.firstParentCapturesOverridesLocal
		} else {
			NodeRecords.firstParentCapturesOverridesLocal(declaration, in: self)
		}
	}

	mutating func answerOverridesLocalParentChains() {
		parentChainAnswers = zip(NodeRecords.overridesLocalParentChainAnswers(in: self), NodeRecords.sendableNodeHandedConfigurationAnswers(in: self)).map {
			NodeRecordParentChainAnswers(readsOverridesOfChildCapturingLocal: $0, isBeneathSendableNodeHandedItsConfiguration: $1)
		}
		if NodeRecords.readsOverridesIntoLocal(in: self) {
			let takenNames = NodeRecords.takenNames(in: self)
			takenNodeNames = takenNames
			capturedOverridesLocalNames = NodeRecords.capturedOverridesLocalNames(in: self, taken: takenNames)
			builtInsideSendableFunctionAnswers = NodeRecords.builtInsideSendableFunctionAnswers(in: self)
			(reachedInsideSendableFunctionAnswers, reachedBeneathActorArgumentOrCycleAnswers) = NodeRecords.reachedInsideAnswers(in: self)
		} else {
			// No node is built in a `@Sendable` function, or for an actor's argument, so no body runs inside one, and no
			// extraction's parent asks what a body beneath a cycle hands.
			builtInsideSendableFunctionAnswers = [Bool](repeating: false, count: declarationCount)
			reachedInsideSendableFunctionAnswers = builtInsideSendableFunctionAnswers
			reachedBeneathActorArgumentOrCycleAnswers = builtInsideSendableFunctionAnswers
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

extension NodeRecords {
	/// The place of a rename, a property nothing fulfills or a call written where its place is, whose record is `alias`.
	static func aliasPlace(of alias: AliasPlaceRecord) -> GeneratedCode {
		if let call = alias.call, case let statements = call.statementsBeforeLeadingStatement + call.statementsAfterLeadingStatement, statements.contains(where: \.holdsRootFunction) {
			// A call written in place whose function declares a root function (a filled call's dispatcher): the place
			// holds its statements, so the root finds the function to declare once (`RootFunctionHoisting`), inside a
			// `@Sendable` function where the call's is one, as the tree's builder function holds them.
			.place(PlacePlan(code: call.record.isSendable ? .sendableFunction(.sequence(statements)) : .sequence(statements), record: .alias(alias)))
		} else {
			// A place written as text: the engine copies it as written.
			.place(PlacePlan(code: .text(alias.text), record: .alias(alias)))
		}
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
	/// What `body`, which makes records or lays a root out from them, returns, or the refusal it throws, which keeps the
	/// world's tree. Anything else it throws, `NodeRecordRefusal.recordsThrew` among it, is an error the generation
	/// reports, never a reason to keep the tree, so a defect of the records is seen where it happens.
	static func refusingWhatRecordsThrow<Value>(_ body: () throws -> Value) throws -> Result<Value, NodeRecordRefusal> {
		do {
			return try .success(body())
		} catch let refusal as NodeRecordRefusal where refusal != .recordsThrew {
			return .failure(refusal)
		}
	}

	/// The walk that claims each declaration of `world` in turn, appending its kind to `kinds`, and stops at the first
	/// refusal, or the first error a check of a declaration throws, in declaration order.
	static func claimEachDeclaration(of world: some NodeRecordSources, seamTree _: DependencyTreeGenerator.RootScopeInfo.SeamTree?, declaredTypeNames: DeclaredTypeNames?, kinds: inout [NodeRecordKind], filledCalls: inout FilledCallRecordsMemo) throws {
		for declaration in 0..<Int32(world.declarationCount) {
			try kinds.append(kind(of: declaration, in: world, filledCalls: &filledCalls))
			try checkForwardsBuiltTypesProperties(declaration, in: world, declaredTypeNames: declaredTypeNames)
		}
	}

	/// The kind of record `declaration`, a declaration of the mock worlds' shared graph, is made as, or the first refusal
	/// it holds, as a world's walk finds it (`MockWorldsRows`).
	/// - Parameter filledCalls: The row's memo, which the shared graph's rows hand the declarations a fill builds beneath it
	///   once a round (`FilledCallRecordsMemo.init(isBuiltBeneathFillByDeclaration:)`).
	static func sharedDeclarationKind(of declaration: DeclarationID, in world: some NodeRecordSources, filledCalls: inout FilledCallRecordsMemo) throws(NodeRecordRefusal) -> NodeRecordKind {
		try kind(of: declaration, in: world, filledCalls: &filledCalls)
	}

	/// - Parameters:
	///   - world: A production root's world.
	///   - seamTree: What a seam's own root is handed: its parameters, the nearest declarations of their labels, the
	///     instances of `LazilyInstantiated` properties among them, a deferred parameter's memo included, which its tree
	///     reads through their wrappers, and the labels of those held in a wrapper a `@Sendable` function cannot capture.
	///     `nil` for any other root.
	///   - seamHoles: A seam's holes, by path, which its holes' places read (`seamHolePlace(of:in:seamHoles:heldInstanceProperties:)`);
	///     `nil` for any other root, whose holes are passed `nil`.
	///   - outerDeclarations: What a mock root's body is declared inside, the nearest declarations of their labels: the
	///     parameters of `mock()` and the overrides it binds before its nodes, which a node's receive only if available
	///     reads as a seam's tree reads the seam's parameters. Empty for any other root.
	///   - declaredTypeNames: The names the modules SafeDI read declare types by at file scope, which the check of an erased
	///     instantiator's first generic argument reads (`checkForwardsBuiltTypesProperties(_:in:declaredTypeNames:)`).
	///     `nil` for a mock root's world, where no kind claims an erased instantiator and the mock's own tree reports it.
	///   - filledCalls: The world's filled calls' records made before the walk (`FilledCallRecordsMemo.madeInParallel(in:seamTree:declaredTypeNames:)`),
	///     which the walk reads where it reaches each; `nil` where the walk makes each as it reaches it.
	///   - solvedCycleFunctionParameters: The parameters of the world's cycle functions where the caller solved them for the
	///     world's labels (`DependencyTreeGenerator.solvedCycleFunctionParameters(of:)`), which the records read rather
	///     than solve again; `nil` where the caller solved none.
	/// - Throws: A `NodeRecordRefusal` where the world holds a kind node records do not make, or what an initializer's
	///   arguments throw.
	init(world: some NodeRecordWholeWorld, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree? = nil, seamHoles: SeamHoles? = nil, outerDeclarations: [Property] = [], declaredTypeNames: DeclaredTypeNames?, filledCalls: FilledCallRecordsMemo? = nil, solvedCycleFunctionParameters: TypeFactsCycleFunctionParameters? = nil) throws {
		// The code a seam's own tree declares inside a filled call is spelled as the tree spells it, every local function
		// `@inline(never)` (`LocalFunctionInlining`), where the records make it: a fill's function and its body.
		self = try LocalFunctionInlining.$isNeverInlined.withValueInItsOwnFrame(seamTree != nil || LocalFunctionInlining.isNeverInlined) {
			try NodeRecords(world: world, seamTree: seamTree, seamHoles: seamHoles, outerDeclarations: outerDeclarations, declaredTypeNames: declaredTypeNames, frontierRows: nil, filledCalls: filledCalls, solvedCycleFunctionParameters: solvedCycleFunctionParameters)
		}
	}

	/// The walk every entry point shares: `init(world:seamTree:seamHoles:outerDeclarations:declaredTypeNames:)`, and
	/// `init(cleanWorld:frontierCalls:rows:rowOfVariant:expandedRows:outerDeclarations:)`, whose world is a mock world's top graph and
	/// whose frontier's variants take the rows' records (`FrontierRowRecords`) where any other walk makes one.
	init(world: some NodeRecordWholeWorld, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, seamHoles: SeamHoles?, outerDeclarations: [Property], declaredTypeNames: DeclaredTypeNames?, frontierRows: FrontierRowRecords?, filledCalls madeFilledCalls: FilledCallRecordsMemo? = nil, solvedCycleFunctionParameters: TypeFactsCycleFunctionParameters? = nil) throws {
		// A production function a lazy cycle closes on takes the value where its facts' parameter is the wrapper that answers
		// the read (`TypeFactsParameter.generatorProperty`), as today's tree does. Where two calls of one variant then see the
		// label apart, one through an enclosing function's value and another through a wrapper's instance, so no one call
		// passes both (`cycleTakesParameters`), the records are made again with every such function taking the facts'
		// wrapper, which each call passes and whose instance the body reads, as 2.4.6 writes it. Made again at most once, and
		// only where the first walk refuses, so every world the first walk lays out keeps its text.
		// A walk that makes a loop's mates again through the root's `_received` functions (`rootReceivedFunctionNames(of:madeAgainIn:)`)
		// and refuses is made again without them, as the line before made every world, so a world the root's functions cannot
		// lay out keeps the text it had.
		func walk(takesCycleParameterWrappers: Bool, membersTakingNoLevel: Set<DeclarationID>) throws -> NodeRecords {
			do {
				return try NodeRecords(walking: world, seamTree: seamTree, seamHoles: seamHoles, outerDeclarations: outerDeclarations, declaredTypeNames: declaredTypeNames, frontierRows: frontierRows, filledCalls: madeFilledCalls, solvedCycleFunctionParameters: solvedCycleFunctionParameters, membersTakingNoLevel: membersTakingNoLevel, takesCycleParameterWrappers: takesCycleParameterWrappers)
			} catch NodeRecordRefusal.cycleMemberBuiltTwoWays {
				return try NodeRecords(walking: world, seamTree: seamTree, seamHoles: seamHoles, outerDeclarations: outerDeclarations, declaredTypeNames: declaredTypeNames, frontierRows: frontierRows, filledCalls: madeFilledCalls, solvedCycleFunctionParameters: solvedCycleFunctionParameters, membersTakingNoLevel: membersTakingNoLevel, takesCycleParameterWrappers: takesCycleParameterWrappers, makesMatesThroughRootFunctions: false)
			}
		}
		let walked: NodeRecords
		do {
			walked = try walk(takesCycleParameterWrappers: false, membersTakingNoLevel: [])
		} catch NodeRecordRefusal.cycleTakesParameters where !world.isMockWorld {
			walked = try walk(takesCycleParameterWrappers: true, membersTakingNoLevel: [])
		}
		// A mock's member whose function reads none of its level takes none: the records are made again with the level left
		// out of its function and of every call of it. Made again at most once, since a member that takes no level hands its
		// function nothing a second walk could find unread.
		let readingNoLevel = walked.membersReadingNoLevel
		self = readingNoLevel.isEmpty ? walked : try walk(takesCycleParameterWrappers: false, membersTakingNoLevel: readingNoLevel)
	}

	/// The walk the entry point above makes once, or twice for a mock whose loop member's function reads none of its level,
	/// or for a production world whose cycle functions take their facts' wrappers (`takesCycleParameterWrappers`).
	private init(walking world: some NodeRecordWholeWorld, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree?, seamHoles: SeamHoles?, outerDeclarations: [Property], declaredTypeNames: DeclaredTypeNames?, frontierRows: FrontierRowRecords?, filledCalls madeFilledCalls: FilledCallRecordsMemo? = nil, solvedCycleFunctionParameters: TypeFactsCycleFunctionParameters? = nil, membersTakingNoLevel: Set<DeclarationID> = [], takesCycleParameterWrappers: Bool = false, makesMatesThroughRootFunctions: Bool = true) throws {
		// Each step that only reads and sets the locals below runs in a local function of its own, called once: a debug build
		// gives every value a function computes a stack slot of its own, and this initializer's frame stays on the thread's
		// stack while it makes the places, beneath which a mock root's lowering runs, on the 512 KB stack of a concurrency
		// thread on Apple platforms.
		// A mock root's walk asks each node whether it reads its overrides beneath a child of a `@Sendable` function that
		// captures the local, whose answer is its chain of parents up to the root: folded once here, the chain is read once
		// for the world rather than once for each node beneath it.
		var world = world
		if world.isMockWorld {
			world.answerOverridesLocalParentChains()
		}
		let declarationCount = world.declarationCount
		var kinds = [NodeRecordKind]()
		kinds.reserveCapacity(declarationCount)
		var filledCalls = madeFilledCalls ?? FilledCallRecordsMemo(seamTree: seamTree, publicMockRootHoles: world.mockRootNames.publicMock != nil ? seamHoles : nil)
		try Self.claimEachDeclaration(of: world, seamTree: seamTree, declaredTypeNames: declaredTypeNames, kinds: &kinds, filledCalls: &filledCalls)
		// Whether each declaration's record is `.built`, the one record a loop member wrapped through a `_received` function
		// can have (`makesBuiltRecord(_:of:in:)`), so that no other is named for one.
		let makesBuiltRecord = kinds.indices.map { Self.makesBuiltRecord(kinds[$0], of: DeclarationID($0), in: world) }
		// Which members of a mock's loops of builders take their level's overrides, and under which names.
		var madeMockLoopLevels = world.wholeWorld.map { Self.mockLoopLevels(in: $0) } ?? MockLoopLevels()
		madeMockLoopLevels.membersTakingNoLevel = membersTakingNoLevel
		let rootLazilyInstantiatedInstanceProperties = seamTree?.rootLazilyInstantiatedInstanceProperties ?? world.mockRootNames.publicMock?.instancesReadThroughWrapperParameters ?? []
		// A seam's tree binds the payloads of its holes, and of the cases its calls' cases are nested in, before the scopes on
		// their routes (`placeOnRouteToHole`).
		let bindsHolesPayloads = seamHoles.map { kinds.contains(.seamHole) || $0.bindsPayloads } ?? false
		let holdsCycle = (0..<Int32(declarationCount)).contains(where: world.isOnCycle)
		// Which declarations are on a cycle that passes through no fill, where a world with a cycle calls a seam: a place
		// beneath a call's fill closes on such a declaration's place above the call (`closedOnTwin`).
		let isOnCycleWithoutFills = holdsCycle && (0..<Int32(declarationCount)).contains(where: { world.scope(of: $0).seamCall != nil || world.wholeWorld?.holdsFillCopies == true && world.construction(of: $0) == .publicMockCall }) ? Self.declarationsOnCycleWithoutFills(in: world) : []
		// The seams a call outside every fill calls, whose fill functions a call of the seam inside a fill may name where its
		// fill closes a cycle on another seam's fill above it (`closesOnFill`).
		let seamsCalledOutsideFills = holdsCycle ? Self.seamsCalledOutsideFills(in: world) : []
		// A world with a cycle makes a record per variant, each read of its own calls; any other world, one per variant, each
		// read of its key.
		// Each declaration's first variant, which a filled call reads of its fills' nodes for what their types declare
		// escaping and the parameters of a function a cycle closes on, whichever route reaches the call.
		var variantByDeclaration = [VariantID](repeating: -1, count: declarationCount)
		for variant in 0..<Int32(world.variantCount) where variantByDeclaration[Int(world.declaration(of: variant))] < 0 {
			variantByDeclaration[Int(world.declaration(of: variant))] = variant
		}
		// What the scopes on a hole's route hold as wrappers' instances, the parameters of a function a lazy cycle closes on
		// among them once the walk has found them.
		var heldInstanceProperties = HeldInstanceProperties(root: rootLazilyInstantiatedInstanceProperties, variantByDeclaration: variantByDeclaration)
		// A world whose edges close a cycle builds each node's children in the order step 0's sibling-order fixed point gives
		// them (`TypeFactsEdge.buildPosition`), which `NodeBuildOrder` stands in for only off every cycle.
		let order: NodeBuildOrder? = holdsCycle ? nil : try NodeBuildOrder(world: world)
		// A mock root's functions on a cycle are handed the places entered above them (`NodeRecords+MockCycle.swift`), except
		// where every cycle is inside fills' trees, which production's way builds (`insideFillClaim(of:in:filledCalls:)`), but
		// at a public mock call that a fill's tree builds again, which re-enters the call's functions and enters no place
		// (`reenteredCallCycleDischarges(of:in:)`).
		var madeEnteredSlots = holdsCycle && world.isMockWorld && !filledCalls.closesCyclesOutsideFillsOnlyAtReenteredCalls(in: world) ? MockEnteredSlots(world: world) : nil
		// A public mock's function that more than one parent enters by its own route to a hole is handed each route's struct.
		func handRoutesToEnteredSlots() {
			if let seamHoles, let slots = madeEnteredSlots {
				madeEnteredSlots?.routeParametersByDeclaration = Self.mockRouteParameters(in: world, slots: slots, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties)
			}
		}
		handRoutesToEnteredSlots()
		let enteredSlots = madeEnteredSlots
		// A loop's home other than the mock root that may be entered left out hands its overrides optionally, and so does
		// the mock root where a level of the loop of another type may be entered left out, which then hands `nil` rather
		// than a value made of the fields of its configuration: making that configuration makes its defaults, which 2.4.5's
		// walk does not (`MockLoopLevels.optionalHomes`). A home handing its members a struct of their fields makes no
		// configuration there: the struct's field is `nil` where the level leaves the member out
		// (`SendableLoopStruct.Field.isNilWhereLeftOut`).
		func markOptionalHomes() {
			if let enteredSlots {
				var optionalHomes = Set<DeclarationID>()
				// A member of the mock root's own type has no configuration to enter left out with: `mock()` takes its overrides.
				let rootType = world.scope(of: world.rootDeclaration).instantiable.concreteInstantiable
				let rootHomesMemberOfRootsType = madeMockLoopLevels.homeLevelByMember.contains { member, home in
					home == world.rootDeclaration && world.scope(of: member).instantiable.concreteInstantiable == rootType
				}
				for (member, home) in madeMockLoopLevels.homeLevelByMember {
					let mayBeEnteredLeftOut = home == world.rootDeclaration
						? !rootHomesMemberOfRootsType && madeMockLoopLevels.plainStructByLevel[home] == nil && madeMockLoopLevels.loopLevelsByMember[member, default: []].contains { $0 != home && enteredSlots.mayBeEnteredLeftOutByDeclaration[Int($0)] }
						: enteredSlots.mayBeEnteredLeftOutByDeclaration[Int(home)]
					if mayBeEnteredLeftOut {
						optionalHomes.insert(home)
					}
				}
				madeMockLoopLevels.optionalHomes = optionalHomes
				// A level that lacks a field of its loop's struct hands `nil` for it, and for every field where it was entered
				// left out (`MockLoopLevels.plainStructFieldsLackedByLevel`), so each field of such a struct is optional: a
				// configuration made optional, a closure override optional already.
				if let whole = world.wholeWorld {
					let lackedByLevel = Self.mockLoopPlainStructFieldsLackedByLevel(in: whole, levels: madeMockLoopLevels)
					for level in lackedByLevel.keys where enteredSlots.mayBeEnteredLeftOutByDeclaration[Int(level)] {
						madeMockLoopLevels.plainStructLevelsMayBeEnteredLeftOut.insert(level)
					}
					let homesLacked = Set(lackedByLevel.keys.flatMap { level in
						madeMockLoopLevels.loopLevelsByMember.compactMap { member, memberLevels in memberLevels.contains(level) ? madeMockLoopLevels.homeLevelByMember[member] : nil }
					})
					for home in homesLacked {
						guard var plainStruct = madeMockLoopLevels.plainStructByLevel[home] else { continue }
						plainStruct.fields = plainStruct.fields.map { field in
							var field = field
							field.isNilWhereLeftOut = field.isNilWhereLeftOut || Self.isConfigured(field.member, in: whole)
							return field
						}
						madeMockLoopLevels.plainStructByLevel[home] = plainStruct
					}
					madeMockLoopLevels.plainStructFieldsLackedByLevel = lackedByLevel
				}
			}
		}
		markOptionalHomes()
		// Held as a constant once made: the bodies and places below hand it to a function at every place, and a variable
		// they capture is copied out of its box for each such call.
		let mockLoopLevels = madeMockLoopLevels
		// A body only fills' trees write hands its children no override (`insideFillClaim(of:in:filledCalls:)`): a leaf the
		// root's own tree builds too reads its override there, and is built inside the fill as production builds it.
		var isWrittenOnlyInsideFills = [Bool]()
		var readsOverrideOutsideFills = [Bool]()
		func foldWhereOverridesAreRead() {
			if world.isMockWorld {
				isWrittenOnlyInsideFills.reserveCapacity(world.declarationCount)
				readsOverrideOutsideFills.reserveCapacity(world.declarationCount)
				for declaration in 0..<DeclarationID(world.declarationCount) {
					isWrittenOnlyInsideFills.append(world.construction(of: declaration) == .fill || filledCalls.isBuiltOnlyBeneathFill(declaration, in: world))
					readsOverrideOutsideFills.append(filledCalls.isBuiltBeneathFill(declaration, in: world) && !filledCalls.readsNoOverrideBeneathFill(declaration, in: world))
				}
			}
		}
		foldWhereOverridesAreRead()
		let sendableAutoclosureExtractionStartByDeclaration = try Self.checkSendableAutoclosureExtractions(in: world, slots: enteredSlots)
		func checkPublicMockExtractions() throws {
			try Self.checkPublicMockActorExtractions(in: world, slots: enteredSlots)
			try Self.checkPublicMockHolesBeneathEnteredPlaces(in: world, slots: enteredSlots, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties)
			try Self.checkPublicMockSharedChildrenOfSendableFunctions(in: world, slots: enteredSlots)
		}
		try checkPublicMockExtractions()
		// Which declarations have a configuration to read their overrides from: in a mock world with no cycle, those a path
		// from the root reaches along no edge the configurations leave out, which only a module with such an edge has.
		var mockConfigurationPresenceStepCount = 0
		func madeHasConfigurationByDeclaration() -> [Bool]? {
			if let enteredSlots {
				enteredSlots.hasConfigurationByDeclaration
			} else if world.isMockWorld, !world.mockRootNames.edgesConfigurationsLeaveOut.isEmpty {
				MockEnteredSlots.isReachedAlongKeptEdgesByDeclaration(in: world, walkStepCount: &mockConfigurationPresenceStepCount)
			} else {
				nil
			}
		}
		let hasConfigurationByDeclaration = madeHasConfigurationByDeclaration()
		var mockNamesReadApart = try Self.mockNamesReadApart(in: world)
		// What the root is handed: a seam's parameters, or what a mock root binds before its nodes.
		let rootParameters = seamTree?.parameters ?? Self.mockRootBindings(outerDeclarations: outerDeclarations, in: world)
		func madeOnlyIfAvailableAnswers() throws -> OnlyIfAvailableAnswers {
			try OnlyIfAvailableAnswers(
				world: world,
				rootParameters: rootParameters,
				rootLazilyInstantiatedInstanceProperties: rootLazilyInstantiatedInstanceProperties,
				receivesPassedNil: mockNamesReadApart.receivesPassedNil,
				seamTree: seamTree,
				madeFilledCalls: filledCalls,
			)
		}
		let onlyIfAvailableAnswers = try madeOnlyIfAvailableAnswers()
		func bindNamesReadApartAnswered() throws {
			mockNamesReadApart.removeReceivesBoundAgain(passedNilBy: onlyIfAvailableAnswers)
			try mockNamesReadApart.bindNamesToNil(beneathPinsFoundBy: onlyIfAvailableAnswers, in: world)
			if world.isMockWorld, world.cycleFacts == nil {
				mockNamesReadApart.passLabelsReadSeenApartAsParameters()
			}
		}
		try bindNamesReadApartAnswered()
		let answeringDeclarations = DeclarationsAnsweringReads(
			world: world,
			rootLazilyInstantiatedInstanceProperties: seamTree?.rootLazilyInstantiatedInstanceProperties ?? world.mockRootNames.publicMock?.instancesReadThroughWrapperParameters ?? [],
			rootParameterLabels: Set(seamTree?.parameters.map(\.label) ?? []),
		)
		// The tree reports neither a capture nor a seam call's omission of a value: the root's world fold reports the capture
		// (`WorldCaptureFold`), and the omission is judged from the root's world
		// (`DependencyTreeGenerator.validateNoSeamTierOmitsProvidedValue(inTreesRootedAt:)`).
		seamCallOmitsProvidedValue = answeringDeclarations.seamCallOmitsProvidedValue
		// The call of each deferred parameter's autoclosure that the seam's own rename keeping its label is bound from.
		let autoclosureCallByLabel = seamTree?.seamRoot.autoclosureCallByLabel(of: world.scope(of: world.rootDeclaration).instantiable) ?? [:]
		// A re-entered fill is passed by name, never built, so it is no child of its call.
		func edgeIndices(of declaration: DeclarationID) -> [Int] {
			(order?.edgeIndices(of: declaration) ?? world.edgeFacts(from: declaration).enumerated().sorted { $0.element.buildPosition < $1.element.buildPosition }.map(\.offset)).filter { !world.isReenteredFill(from: declaration, edgeIndex: $0) }
		}
		// A public mock root's calls of other modules' public mocks pass up the members of its own struct by the same routes.
		func madeSeamCallRoutes() -> SeamCallRoutes {
			if let seamTree {
				SeamCallRoutes(world: world, seamTree: seamTree)
			} else if world.mockRootNames.publicMock != nil, let seamHoles, !seamHoles.callRoutes.isEmpty {
				SeamCallRoutes(world: world, callRoutes: seamHoles.callRoutes, seamHoles: seamHoles)
			} else {
				SeamCallRoutes()
			}
		}
		let seamCallRoutes = madeSeamCallRoutes()
		var recordMaker = VariantRecordMaker(
			world: world,
			seamCallRoutes: seamCallRoutes,
			mockNamesReadApart: mockNamesReadApart,
			onlyIfAvailableAnswers: onlyIfAvailableAnswers,
			mockLoopLevels: mockLoopLevels,
			loopsOfBuilders: world.loopsOfBuilders,
			enteredSlots: enteredSlots,
			autoclosureCallByLabel: autoclosureCallByLabel,
			hasConfigurationByDeclaration: hasConfigurationByDeclaration,
			sendableAutoclosureExtractionStartByDeclaration: sendableAutoclosureExtractionStartByDeclaration,
			publicMockRootHoles: world.mockRootNames.publicMock != nil ? seamHoles : nil,
		)
		// How a seam's own tree binds the payloads of its loops of builders' members, found once the walk has the bodies.
		var seamLoops = SeamLoopPayloads()
		// In a mock's world, the payloads bound just before each variant's place on a route to a hole's place, which its
		// parent's body writes before the place `mockPlace(_:record:of:builtBy:in:slots:)` makes of it, reading the names apart
		// that body passes its own node's construction.
		var payloadPlacesBeforeVariant = [([Property: String]) -> [GeneratedCode]](repeating: { _ in [] }, count: world.variantCount)
		// In a seam's tree, the variants built by parents of more than one declaration on a route to a hole's place: the struct
		// each binds before the variant's place is read from that parent's own level, so each parent's body writes the
		// payloads of its own edge before the variant's one shared place (`payloadPlacesOnEdge(to:from:in:seamHoles:heldInstanceProperties:)`),
		// one binding per edge, never a place per path.
		var payloadsWrittenByEachParent = Set<VariantID>()
		// In a seam's tree, the variants built by more than one parent whose member calls, at the top of their `@Sendable`
		// function, read a struct some of their places do not have in scope: each parent's body binds the struct of its own
		// route before the variant's one shared place (`memberLevelPlacesOnEdge(to:from:in:seamHoles:heldInstanceProperties:)`).
		var memberLevelsWrittenByEachParent = Set<VariantID>()
		// In a seam's tree, the seam calls cycles reach on more paths than the world counts, whose builders read a member of
		// the struct their parent's edge hands them: each parent's body binds it before the call's one shared place
		// (`passedUpPlacesOnEdge(to:from:in:routes:)`).
		var passedUpWrittenByEachParent = Set<VariantID>()
		// The place of `variant`, made of its children's places, its record (none for a hole's place, which is its site's
		// code), and the types its function spells `@escaping`.
		// A mock's place of a loop member wrapped through a `_received` function, which the mock's place made of the record
		// in each body (`mockPlace(_:record:of:builtBy:in:slots:)`) leaves out: each body writes it after that place.
		var mockReceivedFunctionPlaces = [DeclarationID: (DeclarationID, PlaceRecord?) -> GeneratedCode]()
		// In a public mock's world, the calls of other modules' public mocks whose records hold no override closure, each placed
		// before its parent: an extraction above one binds no local for it (`publicMockActorExtractionLocals(startedBy:in:slots:callsNothingConfigures:)`).
		var callsNothingConfigures = Set<DeclarationID>()
		// A hole's place, which `makePlace` writes in place of a record.
		func holePlace(of declaration: DeclarationID, path: (sitePath: [Property], instancePropertiesAbove: Set<Property>)?) -> GeneratedCode {
			if let path, let seamHoles {
				Self.seamHolePlace(of: declaration, in: world, seamHoles: seamHoles, at: path.sitePath, readingInstancesOf: path.instancePropertiesAbove)
			} else {
				Self.seamHolePlace(of: declaration, in: world, seamHoles: seamHoles ?? SeamHoles(), heldInstanceProperties: heldInstanceProperties)
			}
		}
		// The member calls `makePlace` writes before a place's construction, in a function of its own, so that none of its
		// locals is on the stack while the record is made.
		var memberCallFactsByVariant = [VariantID: [(bound: Property, reads: [String])]]()
		func madeMemberCallPlaces(of variant: VariantID, declaration: DeclarationID, path: (sitePath: [Property], instancePropertiesAbove: Set<Property>)?) throws -> [GeneratedCode] {
			let memberCallPlaces: [GeneratedCode]
			if let seamHoles, let enteredSlots, let readingRoutes = Self.memberCallPlacesReadingRoutes(of: declaration, handedAs: enteredSlots.routeParametersByDeclaration[declaration] ?? [], in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties) {
				memberCallPlaces = readingRoutes
			} else if let path, let seamHoles, !Self.isOneSendableFunctionOfEveryPath(declaration, in: world) {
				memberCallPlaces = Self.memberCallPlaces(seamHoles: seamHoles, at: path.sitePath, readingInstancesOf: path.instancePropertiesAbove)
			} else if let seamHoles {
				let made = try Self.memberCallPlaces(of: declaration, in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties)
				memberCallPlaces = made.places
				if made.readsLevelsWrittenByEachParent {
					memberLevelsWrittenByEachParent.insert(variant)
				}
			} else {
				memberCallPlaces = []
			}
			if path == nil, kinds[Int(declaration)] == .seamCall, seamCallRoutes.isReadByEachParent(declaration) {
				passedUpWrittenByEachParent.insert(variant)
			}
			// ZZ throwaway: what each variant's member calls bind and read.
			for place in memberCallPlaces {
				if case let .indented(inner, by: _) = place.node, case let .place(plan) = inner.node, case let .alias(alias) = plan.record {
					memberCallFactsByVariant[variant, default: []].append((bound: alias.property, reads: alias.listedReads.map(\.label)))
				}
			}
			return memberCallPlaces
		}
		func makePlace(
			of variant: VariantID,
			declaration: DeclarationID,
			children: [GeneratedCode],
			childrensEscaping: Set<TypeDescription>,
			childPlaces: [(declaration: DeclarationID, variant: VariantID, place: GeneratedCode)],
			functionName: String?,
			isMadeSendable: Bool,
			cycleParameters: [Property],
			labelsTakenAsParameters: Set<String> = [],
			rebindingCalls: [DeclarationID: ClosingPlaceRecord] = [:],
			rebindingCallsTakingNoLevel: Set<DeclarationID> = [],
			callCycleArguments: [PlaceRead],
			instanceProperties: Set<Property>,
			receivedFunction: (name: String, arguments: [PlaceRead], rebindings: [ClosingPlaceRecord])?,
			path: (sitePath: [Property], instancePropertiesAbove: Set<Property>)? = nil,
			functionsClosedOnOutsideOf: (VariantID) -> Set<String> = { _ in [] },
			functionsAroundCallClosedOnBy: (VariantID) -> Set<String> = { _ in [] },
			cycleVariantsMadeBefore: (() throws(NodeRecordRefusal) -> [CycleVariantRecord])?,
			filledCallsClosedOnBy: (VariantID) -> [(variant: VariantID, declaration: DeclarationID, instanceProperties: Set<Property>)],
		) throws -> (place: GeneratedCode, record: PlaceRecord?, escaping: Set<TypeDescription>, loopOverridesBinding: BuiltPlaceRecord?) {
			// A hole's place is its site's code, written as text, and the payloads bound before it: places, not one record.
			guard kinds[Int(declaration)] != .seamHole else {
				return (holePlace(of: declaration, path: path), nil, [], nil)
			}
			let memberCallPlaces = try madeMemberCallPlaces(of: variant, declaration: declaration, path: path)
			// A clean world's frontier takes its row's record, which holds the row's own children by reference.
			let (record, escaping) = try frontierRows?.record(of: variant) ?? recordMaker.record(
				of: variant,
				declaration: declaration,
				kind: kinds[Int(declaration)],
				// A member of a boxed loop first unboxes its payloads, as the tree's does, before its member calls.
				memberCallPlaces: seamLoops.unboxingPlacesByMember[variant, default: []] + memberCallPlaces,
				children: children,
				childrensEscaping: childrensEscaping,
				functionName: functionName,
				isMadeSendable: isMadeSendable,
				cycleParameters: cycleParameters,
				labelsTakenAsParameters: labelsTakenAsParameters,
				rebindingCalls: rebindingCalls,
				rebindingCallsTakingNoLevel: rebindingCallsTakingNoLevel,
				callCycleArguments: callCycleArguments,
				instanceProperties: instanceProperties,
				childPlaces: childPlaces,
				typesDeclaredEscapingOf: { typesDeclaredEscaping[Int(variantByDeclaration[Int($0)])] },
				functionsClosedOnOutsideOf: functionsClosedOnOutsideOf,
				functionsAroundCallClosedOnBy: functionsAroundCallClosedOnBy,
				cycleVariantsMadeBefore: cycleVariantsMadeBefore,
				filledCallsClosedOnBy: filledCallsClosedOnBy,
				sitePath: path?.sitePath,
				filledCalls: &filledCalls,
			)
			return placeOfRecord(record, escaping: escaping, of: variant, declaration: declaration, receivedFunction: receivedFunction, path: path)
		}
		// The place `makePlace` makes of its record, in a function of its own, so that none of its locals is on the stack
		// while the record is made.
		func placeOfRecord(
			_ madeRecord: PlaceRecord,
			escaping: Set<TypeDescription>,
			of variant: VariantID,
			declaration: DeclarationID,
			receivedFunction: (name: String, arguments: [PlaceRead], rebindings: [ClosingPlaceRecord])?,
			path: (sitePath: [Property], instancePropertiesAbove: Set<Property>)?,
		) -> (place: GeneratedCode, record: PlaceRecord?, escaping: Set<TypeDescription>, loopOverridesBinding: BuiltPlaceRecord?) {
			var record = madeRecord
			// A member wrapped through a `_received` function declares only its builder function: the statement after it, which
			// declares that function, binds the member's wrapper.
			// Only a member whose record is `.built` is named for one (`makesBuiltRecord(_:of:in:)`).
			var receivedFunctionPlace: GeneratedCode?
			if let receivedFunction, case var .built(built) = record {
				built.declaresOnlyItsFunction = true
				record = .built(built)
				func receivedFunctionPlacePassing(_ passedArguments: [PassedArgument]) -> GeneratedCode {
					Self.receivedFunctionPlace(
						of: declaration,
						property: built.property,
						named: receivedFunction.name,
						callingFunctionNamed: built.functionName,
						returnsPropertyType: built.returnsPropertyType,
						arguments: receivedFunction.arguments,
						passedArguments: passedArguments,
						rebindings: receivedFunction.rebindings,
						isSendable: built.isSendable || built.property.propertyType.isSendable,
						typesDeclaredEscaping: escaping,
						in: world,
					)
				}
				receivedFunctionPlace = receivedFunctionPlacePassing(built.passedArguments)
				// In a mock, each body that writes the member's `_received` function hands it what that body's place of the member
				// hands its function: its level's overrides (`mockLoopRecord(_:handingLevelValue:of:levels:)`), and the places
				// that body enters where the function takes them (`mockPlace(_:record:of:builtBy:in:slots:)`).
				if world.isMockWorld, let receivedFunctionPlace {
					let firstParent = world.parents(of: declaration).first?.parent ?? world.rootDeclaration
					mockReceivedFunctionPlaces[declaration] = { parent, placedRecord in
						guard parent != firstParent, case let .built(placed)? = placedRecord else { return receivedFunctionPlace }
						guard let enteredSlots, Self.takesMockEnteredPlaces(declaration, in: enteredSlots) else { return receivedFunctionPlacePassing(placed.passedArguments) }
						let handed = Self.mockCallArguments(to: declaration, labeled: built.property.label, from: .body(of: parent, slots: enteredSlots), bodyValues: placed.callCycleArguments, in: world).passed
						return receivedFunctionPlacePassing(handed + placed.passedArguments.dropFirst(handed.count))
					}
				}
			}
			// The record reads its configuration of the overrides the body that places it hands its children, which each
			// body resolves (`mockPlace(_:record:of:builtBy:in:slots:)`); its place stands for it in its first parent's body.
			let firstParent = world.parents(of: declaration).first?.parent ?? world.rootDeclaration
			let firstParentsOverrides = world.isMockWorld ? Self.mockOverridesOfChildren(of: firstParent, in: world, slots: enteredSlots) : nil
			// A level that leaves out a member of a loop its home holds hands the member's function its own level argument.
			let firstParentsRecord = Self.mockLoopLevelValue(of: declaration, placedBy: firstParent, in: world, levels: mockLoopLevels).map { Self.mockLoopRecord(record, handingLevelValue: $0, of: declaration, levels: mockLoopLevels) } ?? record
			// A call of another module's public mock reads its overrides in the form its first parent's configuration holds them.
			let placedRecord: PlaceRecord = if let firstParentsOverrides, case let .built(built) = firstParentsRecord {
				.built(Self.callReadingOverrides(of: built.resolvingHandedToChildrenByPlacingBody(to: firstParentsOverrides), declaration: declaration, placedBy: firstParent, in: world))
			} else if let firstParentsOverrides, case let .alias(alias) = record {
				// A call written where its place is reads its configuration as a built record does.
				.alias(alias.resolvingHandedToChildrenByPlacingBody(to: firstParentsOverrides))
			} else {
				record
			}
			// A mock's `@Sendable` function captures its override from a local its parent's body binds just before it, which
			// a node with one parent has, or with the root alone as its parents (`mockSendableRefusals(of:in:filledCalls:)`).
			func bindingPlace(_ binding: BuiltPlaceRecord) -> GeneratedCode {
				.place(PlacePlan(code: .empty, record: .built(firstParentsOverrides.map(binding.resolvingHandedToChildrenByPlacingBody(to:)) ?? binding)))
			}
			// A public mock's binds a local of each member its function reads (`publicMockSendableBindingPlaces(of:record:in:slots:)`).
			if case let .alias(alias) = record, let callRecord = alias.call?.record, world.scope(of: declaration).publicMockCall?.takesOverrides == false, !callRecord.alternatives.contains(where: { $0.bindingName == ReservedName.configurationBuilderPropertyName }) {
				callsNothingConfigures.insert(declaration)
			}
			// No override reaches a fill or a node its tree builds (`insideFillClaim(of:in:filledCalls:)`), so neither binds a local,
			// a public mock's among them.
			let readsNoOverride = world.construction(of: declaration) == .fill || filledCalls.readsNoOverrideBeneathFill(declaration, in: world)
			let publicMockBindings = readsNoOverride ? nil : Self.publicMockSendableBindingPlaces(of: declaration, record: record, in: world, slots: enteredSlots, sendableAutoclosureExtractionStartByDeclaration: sendableAutoclosureExtractionStartByDeclaration, callsNothingConfigures: callsNothingConfigures)
			// A call that nothing configures has no member of the configuration to bind (`isCallNothingConfigures(_:in:)`).
			var bindingRecord = publicMockBindings == nil && !readsNoOverride && !callsNothingConfigures.contains(declaration) ? Self.mockOverridesBindingPlace(of: declaration, record: record, in: world, slots: enteredSlots, hasConfigurationByDeclaration: hasConfigurationByDeclaration) : nil
			// A member of a loop of builders calls the functions of the others, which capture their locals, so its level
			// binds every member's local before the first member (`mockLoopOverridesBindings`).
			let isMockLoopMember = world.wholeWorld.map { Self.isMockLoopMember(declaration, in: $0) } == true
			var leadingBindings = publicMockBindings ?? (isMockLoopMember ? [] : bindingRecord.map { [$0] } ?? [])
			// A call of another module's public mock writes its guard line before the locals its parent binds for it, as the
			// walk writes the guard before the call's override locals (`MockLowering+PublicMockCalls.swift`).
			let movedLeadingLine: String? = if !leadingBindings.isEmpty, case let .built(built) = placedRecord, !built.children.contains(where: \.holdsRootFunction) {
				built.target.leadingLine
			} else {
				nil
			}
			if let movedLeadingLine {
				leadingBindings[leadingBindings.startIndex].leadingLineBefore = movedLeadingLine
				if publicMockBindings == nil {
					bindingRecord = leadingBindings[leadingBindings.startIndex]
				}
			}
			var spelledRecord = placedRecord
			if movedLeadingLine != nil, case var .built(built) = placedRecord {
				built.omitsTargetLeadingLine = true
				spelledRecord = .built(built)
			}
			let recordPlace: GeneratedCode = switch placedRecord {
			case let .alias(aliasRecord):
				if Self.isBoundBeforeMockNodes(declaration, in: world) {
					// A property nothing fulfills that `mock()` binds before its nodes is no place.
					.sequence([])
				} else {
					Self.aliasPlace(of: aliasRecord)
				}
			case let .built(builtRecord) where builtRecord.children.contains(where: \.holdsRootFunction):
				// A place whose tree holds a root function holds its children, so the root finds the function to declare once,
				// inside a `@Sendable` function where the place's is one, as the tree's builder function holds them. Its call
				// reads the overrides its first parent hands it, as every other place's does.
				.place(PlacePlan(code: builtRecord.isSendable ? .sendableFunction(.sequence(builtRecord.children)) : .sequence(builtRecord.children), record: placedRecord))
			case .built, .closer:
				.place(PlacePlan(code: .empty, record: spelledRecord))
			}
			let place: GeneratedCode = if world.isMockWorld, receivedFunctionPlace != nil {
				recordPlace
			} else {
				receivedFunctionPlace.map { GeneratedCode.sequence([recordPlace, $0]) } ?? recordPlace
			}
			let binding = bindingRecord.map(bindingPlace)
			// A loop member's binding reads the overrides of the body that places the loop, which each body resolves.
			let loopOverridesBinding = isMockLoopMember ? bindingRecord : nil
			let boundPlace: GeneratedCode = if publicMockBindings != nil {
				.sequence(leadingBindings.map(bindingPlace) + [place])
			} else if let binding, loopOverridesBinding == nil {
				.sequence([binding, place])
			} else {
				place
			}
			if bindsHolesPayloads, path != nil, world.isMockWorld {
				// A mock's body writes the payloads bound on the path before the place it makes of the record
				// (`PlaceOnPath`), as for a variant placed once below.
				return (boundPlace, record, escaping, loopOverridesBinding)
			} else if bindsHolesPayloads, let seamHoles, let path, !seamLoops.hoistedMembers.contains(variant) {
				// A member of a loop of builders binds no payloads at its place: its loop binds every member's before the first
				// (`seamLoopPayloads`), on each path its parent's body is made on.
				return (Self.placeOnRouteToHole(boundPlace, seamHoles: seamHoles, at: path.sitePath, readingInstancesOf: path.instancePropertiesAbove), record, escaping, loopOverridesBinding)
			} else if bindsHolesPayloads, let seamHoles, path == nil, !seamLoops.hoistedMembers.contains(variant), world.isMockWorld {
				payloadPlacesBeforeVariant[Int(variant)] = Self.payloadPlacesOnRouteToHole(of: declaration, in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties)
				return (boundPlace, record, escaping, loopOverridesBinding)
			} else if bindsHolesPayloads, path == nil, !seamLoops.hoistedMembers.contains(variant), Set(world.parents(of: declaration).map(\.parent)).count > 1 {
				payloadsWrittenByEachParent.insert(variant)
				return (boundPlace, record, escaping, loopOverridesBinding)
			} else if bindsHolesPayloads, let seamHoles, path == nil, !seamLoops.hoistedMembers.contains(variant) {
				return (Self.placeOnRouteToHole(boundPlace, of: declaration, in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties), record, escaping, loopOverridesBinding)
			} else {
				return (boundPlace, record, escaping, loopOverridesBinding)
			}
		}
		// What each place's body holds, found by a walk from the root with a stack, since a tree can be as deep as the
		// module has types: the places of the variants it calls, and the calls that close a cycle on a place being built
		// above them. A variant's place is made once and shared, which holds only where every place that reads it closes on
		// the same places above: each place notes the variants on a cycle its tree closes on above it and those it builds,
		// and a second place of the variant must have the first on its path and none of the second.
		// What arrives at each read of each variant, which types a function's parameters (rule 3): folded only in a world
		// whose walk meets a call that closes a cycle, the only one whose functions take parameters, and kept while the
		// records are made.
		var readArrivals: TypeFactsReadArrivals?
		func arrivals() -> TypeFactsReadArrivals {
			if let readArrivals {
				return readArrivals
			} else {
				let folded = TypeFactsReadArrivals(world: world)
				readArrivals = folded
				return folded
			}
		}
		var entries = [[BodyEntry]](repeating: [], count: world.variantCount)
		var postOrder = [VariantID]()
		var isWalked = [Bool](repeating: false, count: world.variantCount)
		var variantsClosedOn = [Set<VariantID>](repeating: [], count: world.variantCount)
		var cycleVariantsBuilt = CycleVariantsBuilt(variantCount: world.variantCount)
		let isOnCycle = { (variant: VariantID) in world.isOnCycle(world.declaration(of: variant)) }
		var isOnPath = [Bool](repeating: false, count: world.variantCount)
		var labelsDeclaredBetween = [Set<String>](repeating: [], count: world.variantCount)
		// The loop mates a member's function above the place makes again at its top, beneath the root's body, by label, where
		// the walk first reaches a place on a cycle, of mates whose types are on no cycle, the member itself among them (a
		// builder whose tree receives its own label): each is a declaration of that function's body, which the root's body
		// does not hold, so a function of the per-type plan, declared in the root's body, takes it from its calls. A mate on
		// a cycle is a member the cycle's own functions make again.
		var matesMadeAgainAbove = [[String: Property]](repeating: [:], count: world.variantCount)
		var variantsBetween = [Set<VariantID>](repeating: [], count: world.variantCount)
		// The labels a mock's cycle place receives only if available that a later call of its one function sees declared
		// otherwise than its first call does, or that only the later call sees: the function takes each as a parameter, which
		// each call passes what it sees, the first `nil` where it sees no declaration.
		var labelsOnlyLaterCallsDeclare = [Set<String>](repeating: [], count: world.variantCount)
		var twinsClosedOn = [[VariantID]](repeating: [], count: world.variantCount)
		var twins = TwinsOnPath(world: world, holdsCycle: holdsCycle)
		// Whether a variant's place is held by two bodies whose trees close the cycle on different places above it. Today's
		// tree builds it once for each, closing on what is above it; the records keep one place per variant and lay the
		// root out from the per-type plan instead (`TypeKeyBody.statements(ofRootBody:variants:)`), in which every call of
		// a member of a cycle calls its variant's one function, declared in the root's body, so a call that closes on a
		// place above and one that builds it again are one call.
		var isBuiltTwoWays = false
		// What each call into a function a cycle closes on sees of the labels a receive only if available reads: for each
		// such label something on the walk's path declares, its nearest declaration, by depth, or the depth of the place
		// whose label is still being built above the call (`PlaceFrame.nearestFollowedDeclarations`). Today's tree passes `nil` for a parameter whose nearest
		// declaration is still being built, provides no form it reads, or is missing, unless a function between holds the
		// label as its parameter (`Scope.cycleArgumentBinding`). Followed only in a world that holds a cycle and such a
		// receive.
		let followedLabels = holdsCycle ? onlyIfAvailableAnswers.followedLabels : []
		var nearestDeclarations = [CallIntoCycle: [String: NearestDeclaration]]()
		// What each call that closes a cycle on a variant sees of the followed labels, by the variant closed on.
		var nearestDeclarationsSeenByClosersOf = [VariantID: [[String: NearestDeclaration]]]()
		// Each place's parent and depth along the walk, by which a call's frames are found again once every function's
		// parameters are known.
		var walkParent = [VariantID](repeating: -1, count: followedLabels.isEmpty ? 0 : world.variantCount)
		var walkDepth = [Int](repeating: 0, count: followedLabels.isEmpty ? 0 : world.variantCount)
		// The labels each place's tree receives only if available from above it, each with the forms those receives read:
		// a form a declaration in the tree provides is answered there, while a declaration of the label in another form
		// hides nothing, as today's tree hides by form. Today's tree takes each such label a place between a function and a
		// call that closes on it declares as the function's parameter, typed by those forms, also where no call answers it
		// (`joiningLabelsNoCallAnswers(to:of:in:)`).
		var followedLabelsReceived = [[String: Set<Property>]](repeating: [:], count: followedLabels.isEmpty ? 0 : world.variantCount)
		// The forms of the followed labels each declaration's scope declares for the places it builds (an instantiated child,
		// a forwarded property, an alias), which answer those places' receives inside its body. Filled once per declaration
		// as the walk first merges a child into one of its places.
		var followedFormsDeclaredByDeclaration = [Set<Property>?](repeating: nil, count: followedLabels.isEmpty ? 0 : declarationCount)
		// The forms of the followed labels the places between each function and a call that closes on it declare. Today's
		// tree takes a label its function's tree receives only if available as a parameter only where one of them provides a
		// form that tree receives: a declaration of the label in another form hides nothing, and the body reads `nil` for it
		// (`labelsTodaysFunctionTakesOnlyIfAvailable(of:)`).
		var followedFormsDeclaredBetween = [Set<Property>](repeating: [], count: followedLabels.isEmpty ? 0 : world.variantCount)
		func followedFormsDeclared(by declaration: DeclarationID) -> Set<Property> {
			if let forms = followedFormsDeclaredByDeclaration[Int(declaration)] {
				return forms
			}
			var forms = Set<Property>()
			for dependency in world.scope(of: declaration).instantiable.dependencies where followedLabels.contains(dependency.property.label) {
				switch dependency.source {
				case .instantiated, .forwarded, .aliased:
					forms.formUnion(CycleParameter.forms(providedBy: dependency.property))
				case .received:
					break
				}
			}
			followedFormsDeclaredByDeclaration[Int(declaration)] = forms
			return forms
		}
		// Merges what a child's tree receives from above it into the frame of the place whose body builds the child, less
		// the forms that place's own declarations answer there.
		func merge(receivedBy child: VariantID, into frame: inout PlaceFrame) {
			let declared = followedFormsDeclared(by: world.declaration(of: frame.variant))
			for (label, forms) in followedLabelsReceived[Int(child)] {
				let undeclaredForms = forms.subtracting(declared)
				if !undeclaredForms.isEmpty {
					frame.followedLabelsReceived[label, default: []].formUnion(undeclaredForms)
				}
			}
		}
		func followedLabelsReceivedByOwnScope(of variant: VariantID) -> [String: Set<Property>] {
			var labels = [String: Set<Property>]()
			// An alias of a property its own scope instantiates or forwards receives nothing from above.
			let declaredLabels = Set(Self.labelsDeclared(by: world.declaration(of: variant), in: world))
			for dependency in world.scope(of: world.declaration(of: variant)).instantiable.dependencies {
				switch dependency.source {
				case .received(onlyIfAvailable: true):
					labels[dependency.property.label, default: []].insert(dependency.property)
				case let .aliased(fulfillingProperty, _, onlyIfAvailable: true) where !declaredLabels.contains(fulfillingProperty.label):
					labels[fulfillingProperty.label, default: []].insert(fulfillingProperty.asOptionalProperty)
				case .instantiated, .forwarded, .received(onlyIfAvailable: false), .aliased:
					break
				}
			}
			return labels
		}
		// What the body of a place at `depth` sees before its first child: what its caller's body sees where it calls it, its
		// own label still being built, and inside its function, what it makes again and its forwarded properties. Each body's
		// map is its caller's, copied when it changes, so a call costs the followed labels, not the depth of the path.
		func nearestFollowedDeclarations(inBodyOf variant: VariantID, at depth: Int, seenByCall nearest: [String: NearestDeclaration]) -> [String: NearestDeclaration] {
			var nearest = nearest
			let declaration = world.declaration(of: variant)
			// A declaration of the body is the nearest of its label beneath the body, and passes `nil` to a call made before
			// it is built: the walk records each as it builds it.
			for child in world.edges(from: declaration) {
				if let property = followedProperty(of: child) {
					nearest[property.label] = NearestDeclaration(depth: depth, property: nil)
				}
			}
			if let property = followedProperty(of: declaration) {
				nearest[property.label] = NearestDeclaration(depth: depth, property: nil)
			}
			for member in world.loopsOfBuilders?.madeAgain(from: declaration) ?? [] {
				if let property = followedProperty(of: member) {
					nearest[property.label] = NearestDeclaration(depth: depth, property: property)
				}
			}
			for dependency in world.scope(of: declaration).instantiable.dependencies where dependency.source == .forwarded && followedLabels.contains(dependency.property.label) {
				nearest[dependency.property.label] = NearestDeclaration(depth: depth, property: dependency.property)
			}
			return nearest
		}
		// A receive of a label under that same label (`fulfilledByDependencyNamed:` its own label) declares nothing new: a
		// cycle that builds its type again hands the function what that receive reads from above, as 2.4.5 does, so it is
		// no nearest declaration of the label. Its scope's record holds such receives, found once for the module.
		func followedProperty(of declaration: DeclarationID) -> Property? {
			guard let property = world.property(of: declaration), followedLabels.contains(property.label), world.kind(of: declaration) != .alias || !world.scope(of: declaration).receivesOfOwnLabel.contains(property) else { return nil }
			return property
		}
		func walkFromTheRoot() throws {
			var rootNearest = [String: NearestDeclaration]()
			for parameter in rootParameters where followedLabels.contains(parameter.label) {
				rootNearest[parameter.label] = NearestDeclaration(depth: 0, property: parameter)
			}
			// Whether the fills of `call`, a seam call reached as `variant`, of the node `fillNode`, a fill reading nothing from
			// above but its own label, name a function another call declares: where a call of the seam outside every fill
			// declares it, for a fill closed on inside another fill (`closedOnInsideAnotherFill`), which the per-type plan of the
			// world's cycles cannot build (`cycleVariantRecords()`), or where each calls an enclosing call's fill function, read
			// of the call's records.
			func namesFunctionInsteadOfFill(_ call: DeclarationID, variant: VariantID, ofNode fillNode: DeclarationID, closedOnInsideAnotherFill: Bool) -> Bool {
				guard world.construction(of: fillNode) == .fill, Self.readsOnlyItsOwnLabel(fillNode, in: world) else { return false }
				guard !seamsCalledOutsideFills.contains(world.scope(of: call).instantiable.concreteInstantiable) else { return closedOnInsideAnotherFill }
				guard let wholeWorld = world.wholeWorld, case let .success(records) = filledCalls.records(of: call, variant: variant, in: wholeWorld) else { return false }
				return records.callsEnclosingFill(ofNode: fillNode)
			}
			var stack = [PlaceFrame(variant: world.rootVariant, edgeIndices: edgeIndices(of: world.rootDeclaration), nearestFollowedDeclarations: followedLabels.isEmpty ? [:] : nearestFollowedDeclarations(inBodyOf: world.rootVariant, at: 0, seenByCall: rootNearest), followedLabelsReceived: followedLabels.isEmpty ? [:] : followedLabelsReceivedByOwnScope(of: world.rootVariant))]
			isOnPath[Int(world.rootVariant)] = true
			while let top = stack.last {
				if top.next < top.edgeIndices.count {
					stack[stack.count - 1].next += 1
					let calls = world.calls(of: top.variant)
					let callee = calls[calls.startIndex + top.edgeIndices[top.next]]
					// In a mock's world, a call of a declaration whose twin's place is on the path closes the cycle on that place, as
					// today's tree closes it (`ScopeGenerator.closedOnDeclaration`): a mock's function on a cycle reads its
					// configuration from the place it is handed, whatever form built it (`mockPlace`).
					// So does a call of a declaration whose own place is on the path in the other family: the facts key a mock's body
					// by whether a `@Sendable` function encloses it, for the local the walk reads its overrides into there, and a
					// function on a cycle reads no local.
					// A production world closes it the same way, on its twin's place or on another variant of its own declaration, as
					// today's tree closes it (`ScopeGenerator.closedOnDeclaration`), where the facts build the variant again
					// (`twinsClosedOn`): one rule for which twin a call closes on, in both worlds.
					let calleeDeclaration = world.declaration(of: callee)
					// Only a frame of the declaration or of its twin can match, and the walk enters every frame but the root's in
					// `twins`, so the path is searched only where `twins` holds one, or where the callee is the root's declaration:
					// a search per call made the walk quadratic in the depth of a ring.
					// So, too, does a call of another declaration of the declaration's cycle identity (`cycle(of:)`): two spellings
					// of one property, such as `ErasedInstantiator<Void, any Ring>` and `ErasedInstantiator<Void, Ring>`, built for
					// one concrete type, which today's tree closes on each other as it closes a twin.
					let mayCloseOnPlaceAbove = calleeDeclaration == world.rootDeclaration || twins.holdsPlaceOfItsCycleIdentity(calleeDeclaration)
					// A fill of a seam call closes only on a twin that is a fill of a call too, which the call's dispatcher re-enters by
					// name (`closesOnFill`): beneath a twin that is no fill, the call made again declares its fill as a place of its own, as the tree
					// declares it, so the dispatcher that calls the fill's function finds it.
					let calleeIsFill = world.scope(of: world.declaration(of: top.variant)).seamCall != nil
					// Any other call beneath a seam call's fill closes on a place above the call only where the callee is on a cycle
					// that passes through no fill, or is a seam call itself, which the fill re-enters: the tree builds the fill on the
					// seam's own path, where only the root's one function for such a cycle's member is in reach, so it builds any
					// other place afresh, as 2.4.5 does.
					let closesAboveSeamCall = isOnCycleWithoutFills.isEmpty || isOnCycleWithoutFills[Int(calleeDeclaration)] || world.scope(of: calleeDeclaration).seamCall != nil || world.wholeWorld?.holdsFillCopies == true && world.construction(of: calleeDeclaration) == .publicMockCall
					let closedOnTwin = isOnPath[Int(callee)] || !mayCloseOnPlaceAbove ? nil : stack.indices.last(where: { index in
						let declaration = world.declaration(of: stack[index].variant)
						guard calleeIsFill ? index > 0 && Self.closesOnFill(declaration, ofCall: world.declaration(of: stack[index - 1].variant), as: calleeDeclaration, ofCall: world.declaration(of: top.variant), seamsCalledOutsideFills: seamsCalledOutsideFills, in: world) : index > top.innermostSeamCall || closesAboveSeamCall else { return false }
						guard declaration == calleeDeclaration else { return world.cycle(of: declaration) == world.cycle(of: calleeDeclaration) }
						guard enteredSlots != nil, world.keys(of: stack[index].variant) != world.keys(of: callee) else { return true }
						// A mock's world with a hole or a fill builds no place of a declaration again beneath its own
						// (`TwinsOnPath.enter(_:)`): where the keys differ only at reads of labels a body between declares, the
						// call closes on the place above as today's tree closes it, and the closed-on function takes those labels
						// as parameters (`labelsDeclaredBetween`), which the call passes its own.
						guard twins.refusesEnteringAgain(calleeDeclaration) else { return false }
						let labelsBetween = Set(stack[(index + 1)...].flatMap { Self.labelsDeclared(by: world.declaration(of: $0.variant), in: world) })
						return zip(world.reads(of: calleeDeclaration), zip(world.keys(of: stack[index].variant), world.keys(of: callee))).allSatisfy { read, keys in
							keys.0 == keys.1 || labelsBetween.contains(world.text(ofLabel: world.read(read).label))
						}
					}).map { stack[$0].variant }
					if let closedOnVariant = isOnPath[Int(callee)] ? callee : closedOnTwin {
						// A fill of a seam call whose call names a function another call declares instead, that of the call of its seam
						// outside every fill (`closesOnFill`) or that of an enclosing call's fill of its node
						// (`FilledCallRecords.enclosingFillFunctionByFillKey`), builds no place and closes no cycle.
						guard !calleeIsFill || !namesFunctionInsteadOfFill(world.declaration(of: top.variant), variant: top.variant, ofNode: calleeDeclaration, closedOnInsideAnotherFill: stack.lastIndex(where: { $0.variant == closedOnVariant }).map { closedOn in stack[..<closedOn].contains { world.construction(of: world.declaration(of: $0.variant)) == .fill } } ?? false) else { continue }
						if closedOnVariant != callee, !twinsClosedOn[Int(closedOnVariant)].contains(callee) {
							twinsClosedOn[Int(closedOnVariant)].append(callee)
						}
						let callee = closedOnVariant
						// The places between the place the call closes on and the call: what they declare, and the parameters of
						// their own functions, are what the closed-on function takes as parameters rather than capturing.
						if let closedOn = stack.lastIndex(where: { $0.variant == callee }) {
							for frame in stack[(closedOn + 1)...] {
								let declared = Self.labelsDeclared(by: world.declaration(of: frame.variant), in: world)
								labelsDeclaredBetween[Int(callee)].formUnion(declared)
								if !followedLabels.isEmpty {
									followedFormsDeclaredBetween[Int(callee)].formUnion(followedFormsDeclared(by: world.declaration(of: frame.variant)))
								}
								variantsBetween[Int(callee)].insert(frame.variant)
							}
						}
						if !followedLabels.isEmpty {
							nearestDeclarations[.closer(inBodyOf: top.variant, entry: stack[stack.count - 1].entries.count)] = top.nearestFollowedDeclarations
							nearestDeclarationsSeenByClosersOf[callee, default: []].append(top.nearestFollowedDeclarations)
							let declarations = world.edges(from: world.declaration(of: top.variant))
							if let property = followedProperty(of: declarations[declarations.startIndex + top.edgeIndices[top.next]]) {
								stack[stack.count - 1].nearestFollowedDeclarations[property.label] = NearestDeclaration(depth: stack.count - 1, property: property)
							}
						}
						stack[stack.count - 1].entries.append(.closer(closingOn: callee, building: calleeDeclaration))
						stack[stack.count - 1].variantsClosedOn.insert(callee)
					} else if isWalked[Int(callee)] {
						// A mock's place on a cycle serves every call of its variant from one function, which takes the places entered
						// above it, and the records make it from the call walked first. Where a second caller below the root's body enters
						// the cycle at a place whose tree receives a label only if available, that caller's answer may differ from the
						// first's: the place it holds is checked against what that caller sees where the body is made
						// (`laterPlaceArguments(of:inBodyOf:entry:)`). A call made in the root's body reads what the mock root
						// binds around its nodes, which the function's optional parameter carries, as the walk passes it.
						if enteredSlots != nil, nearestDeclarations[.firstCall(of: callee)] != nil, !followedLabelsReceived[Int(callee)].isEmpty, top.variant != world.rootVariant, walkParent[Int(callee)] != world.rootVariant {
							nearestDeclarations[.laterPlace(inBodyOf: top.variant, entry: stack[stack.count - 1].entries.count)] = top.nearestFollowedDeclarations
							let seenFirst = nearestDeclarations[.firstCall(of: callee)] ?? [:]
							for label in followedLabelsReceived[Int(callee)].keys where seenFirst[label]?.property != top.nearestFollowedDeclarations[label]?.property {
								labelsOnlyLaterCallsDeclare[Int(callee)].insert(label)
							}
						}
						// A mock's place serves every place of its variant: whether a call in it returns to a place above or
						// enters a new one is decided when the mock runs, from the places it is handed (`mockPlace`), and where
						// two variants build one concrete type, a new place reads the nearest place of that type from the
						// entered slots (`MockEnteredSlot.nearestOfTypeSlotName`), as the walk does. A member built two ways, in either
						// world, is laid out from the per-type plan of its cycles, a mock's twins (one identity built lazily and by value)
						// included: each call of the twins' one function binds its own declaration's form.
						let calleesCycleVariantsBuilt = cycleVariantsBuilt.variants(builtBy: callee, isOnCycle: isOnCycle)
						if !variantsClosedOn[Int(callee)].allSatisfy({ isOnPath[Int($0)] }) || calleesCycleVariantsBuilt.contains(where: { isOnPath[Int($0)] }) {
							isBuiltTwoWays = true
						}
						// The shared place's closers close on places above on this path too, so what this path's places between
						// declare is what those functions take as parameters, as a closer walked on this path registers it.
						for closedOnVariant in variantsClosedOn[Int(callee)] where isOnPath[Int(closedOnVariant)] {
							if let closedOn = stack.lastIndex(where: { $0.variant == closedOnVariant }) {
								for frame in stack[(closedOn + 1)...] {
									labelsDeclaredBetween[Int(closedOnVariant)].formUnion(Self.labelsDeclared(by: world.declaration(of: frame.variant), in: world))
									if !followedLabels.isEmpty {
										followedFormsDeclaredBetween[Int(closedOnVariant)].formUnion(followedFormsDeclared(by: world.declaration(of: frame.variant)))
									}
									variantsBetween[Int(closedOnVariant)].insert(frame.variant)
								}
							}
						}
						stack[stack.count - 1].entries.append(.place(callee))
						if !followedLabels.isEmpty {
							if let property = followedProperty(of: world.declaration(of: callee)) {
								stack[stack.count - 1].nearestFollowedDeclarations[property.label] = NearestDeclaration(depth: stack.count - 1, property: property)
							}
							merge(receivedBy: callee, into: &stack[stack.count - 1])
						}
						stack[stack.count - 1].variantsClosedOn.formUnion(variantsClosedOn[Int(callee)])
						stack[stack.count - 1].cycleVariantsBuiltFoldedIn.append(callee)
					} else {
						try twins.enter(world.declaration(of: callee))
						isOnPath[Int(callee)] = true
						var nearestInBody = [String: NearestDeclaration]()
						var labelsReceived = [String: Set<Property>]()
						if !followedLabels.isEmpty {
							labelsReceived = followedLabelsReceivedByOwnScope(of: callee)
							walkParent[Int(callee)] = top.variant
							walkDepth[Int(callee)] = stack.count
							if world.isOnCycle(world.declaration(of: callee)) {
								nearestDeclarations[.firstCall(of: callee)] = top.nearestFollowedDeclarations
							}
							nearestInBody = nearestFollowedDeclarations(inBodyOf: callee, at: stack.count, seenByCall: top.nearestFollowedDeclarations)
						}
						var matesAbove = top.matesMadeAgainAbove
						if top.variant != world.rootVariant {
							for (member, property) in zip(world.madeAgain(of: top.variant), world.madeAgainProperties(of: top.variant)) where !world.isOnCycle(member) {
								matesAbove[property.label] = property
							}
						}
						if !matesAbove.isEmpty, world.isOnCycle(world.declaration(of: callee)) {
							matesMadeAgainAbove[Int(callee)] = matesAbove
						}
						var frame = PlaceFrame(variant: callee, edgeIndices: edgeIndices(of: world.declaration(of: callee)), nearestFollowedDeclarations: nearestInBody, followedLabelsReceived: labelsReceived, innermostSeamCall: world.scope(of: world.declaration(of: callee)).seamCall != nil || world.wholeWorld?.holdsFillCopies == true && world.construction(of: world.declaration(of: callee)) == .publicMockCall ? stack.count : top.innermostSeamCall)
						frame.matesMadeAgainAbove = matesAbove
						stack.append(frame)
					}
					continue
				}
				stack.removeLast()
				isOnPath[Int(top.variant)] = false
				twins.leave(world.declaration(of: top.variant))
				entries[Int(top.variant)] = top.entries
				guard let parent = stack.indices.last else { continue }
				isWalked[Int(top.variant)] = true
				postOrder.append(top.variant)
				var closedOn = top.variantsClosedOn
				closedOn.remove(top.variant)
				variantsClosedOn[Int(top.variant)] = closedOn
				cycleVariantsBuilt.record(top.variant, foldingIn: top.cycleVariantsBuiltFoldedIn)
				stack[parent].entries.append(.place(top.variant))
				if !followedLabels.isEmpty {
					if let property = followedProperty(of: world.declaration(of: top.variant)) {
						stack[parent].nearestFollowedDeclarations[property.label] = NearestDeclaration(depth: parent, property: property)
					}
					followedLabelsReceived[Int(top.variant)] = top.followedLabelsReceived
					merge(receivedBy: top.variant, into: &stack[parent])
				}
				stack[parent].variantsClosedOn.formUnion(closedOn)
				stack[parent].cycleVariantsBuiltFoldedIn.append(top.variant)
			}
		}
		try walkFromTheRoot()
		// The names each body gives the functions it declares and refers to, as today's tree names them.
		// The per-type plan names its variants' functions itself, and calls them by index rather than by name.
		// Where a type on a cycle is opened in both families, the variant built in a `@Sendable` function is laid out as one
		// function, which every call of the type's places makes (`VariantSharedAcrossFamilies`); in any other shape, every
		// variant on a cycle is one function called by index, as in a world whose cycle members are built two ways. A mock's
		// world keeps its tree for such a type (it writes today's two functions).
		var sharedAcrossFamilies: VariantSharedAcrossFamilies?
		var laysOutFamiliesByIndex = false
		func layOutVariantsSharedAcrossFamilies() {
			if holdsCycle, !isBuiltTwoWays, !world.isMockWorld {
				switch VariantSharedAcrossFamilies.layout(entries: entries, isInSeamTree: seamTree != nil, arrivals: arrivals(), in: world) {
				case .unshared:
					break
				case let .shared(shared):
					sharedAcrossFamilies = shared
				case .variantsByIndex:
					isBuiltTwoWays = true
					laysOutFamiliesByIndex = true
				}
			}
		}
		layOutVariantsSharedAcrossFamilies()
		let functionNames = try holdsCycle && !isBuiltTwoWays ? CycleFunctionNames(entries: entries, variantsClosedOn: variantsClosedOn, in: world) : nil
		if let enteredSlots {
			recordMaker.carriedLoopLevelByDeclaration = Self.mockLoopLevelCarriers(entries: entries, in: world, levels: mockLoopLevels, slots: enteredSlots)
		}
		// The per-type plan writes one function per variant whichever property builds it, so a call that closes a cycle on a
		// type re-entered as another property closes on the enclosing function of the type, where the tree can keep the path
		// key's body and write a function for the inner property: the same values, in one function fewer.
		// The variants on a cycle, each the body of one function of the per-type plan, by its index among them.
		var cycleVariantIndex = [Int?](repeating: nil, count: world.variantCount)
		var cycleVariants = [VariantID]()
		func indexCycleVariants() throws {
			if isBuiltTwoWays {
				// A loop of builders makes its members again inside its members' functions, which the plan lays out as every other
				// layout of a root's loops does (`TypeKeyBody.layOut(_:variants:outerDeclarations:namesInScope:hoisting:)`). A
				// member two parents share apart binds its place in each parent's body, which no call of the plan does: in a
				// production world, each call of a member that takes a label its loop makes again is wrapped through a
				// `_received` function that makes the mates its own variant makes again (`variantsWrappedThroughReceivedFunctions`);
				// in a mock, only the variants a level builds beside another member of their loop take the loop's level
				// (`mockLoopLevelArgument(of:variant:in:loopsOfBuilders:levels:)`).
				// A read only if available is answered at each call by what is built above that call: the function of a variant
				// takes it as an optional parameter, which each call passes its own nearest declaration of (`twoWaysParameters(of:)`).
				for variant in postOrder where world.isOnCycle(world.declaration(of: variant)) {
					cycleVariantIndex[Int(variant)] = cycleVariants.count
					cycleVariants.append(variant)
				}
				// A mock's world whose cycles build one concrete type as two types reads a node's own field before the nearest of
				// its type (`MockEnteredSlots.readsFieldBeforeNearest`), where a call finds the node of its property and type around
				// it by its slot, keyed as cycle validation keys a cycle: each cycle answers for one key of the walk's
				// (`MockLowering.cycleNodeKey(of:builtAs:)`), or the world keeps the walk.
				if world.isMockWorld, MockEnteredSlots.buildsTypeOnCycleAsTwoTypes(world: world, declarationsBuiltAsProperties: cycleVariants.lazy.compactMap { variant in
					let declaration = world.declaration(of: variant)
					return world.property(of: declaration).map { (declaration, $0) }
				}) {
					var walkKeyByCycle = [CycleID: String]()
					for variant in cycleVariants {
						let declaration = world.declaration(of: variant)
						guard let property = world.property(of: declaration) else { continue }
						let walkKey = MockLowering.cycleNodeKey(of: property, builtAs: world.scope(of: declaration).instantiable)
						let cycle = world.cycle(of: declaration)
						guard walkKeyByCycle[cycle, default: walkKey] == walkKey else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
						walkKeyByCycle[cycle] = walkKey
					}
				}
			}
		}
		try indexCycleVariants()
		// Each place, made after the places its body holds.
		// Every place a body holds is made before it (`postOrder`), so none reads `.empty`.
		var places = [GeneratedCode](repeating: .empty, count: world.variantCount)
		var records = [PlaceRecord?](repeating: nil, count: world.variantCount)
		var typesDeclaredEscaping = [Set<TypeDescription>](repeating: [], count: world.variantCount)
		var closedOnFromSendableFunction = [Set<VariantID>](repeating: [], count: world.variantCount)
		// The parameters each variant's function takes, as its record declares them (`functionParametersByVariant`).
		var functionParametersByVariant = [[Property]](repeating: [], count: world.variantCount)
		// The structs each variant's place on the path being walked reads that a place above it binds
		// (`placesOfHolesOnSeveralPaths`): empty outside that walk.
		var structsReadOnPath = [[Property]](repeating: [], count: world.variantCount)
		var loopOverridesBindings = [BuiltPlaceRecord?](repeating: nil, count: world.variantCount)
		// The parameters of the function of each variant a call beneath it closes a cycle on, and what each call of it passes
		// them, made once per variant (`NodeRecords+CycleParameters.swift`).
		var cycleParametersByVariant = [[TypeFactsParameter]?](repeating: nil, count: world.variantCount)
		// What `cycleParameters(of:)` chooses each variant's parameters from, while the variant waits on another one.
		var cycleParameterCandidatesByVariant = [VariantID: CycleParameterCandidates]()
		// The type each label a scope around one call hides (`OnlyIfAvailableAnswers.labelsAnsweredPerCall`) is
		// received only if available as, by the world's declarations, folded once; a label received as two types answers none.
		var foldedTypesReceivedOnlyIfAvailable: [String: TypeDescription?]?
		func typeReceivedOnlyIfAvailable(labeled label: String) -> TypeDescription? {
			if let foldedTypesReceivedOnlyIfAvailable {
				return foldedTypesReceivedOnlyIfAvailable[label] ?? nil
			}
			var types = [String: TypeDescription?]()
			for declaration in 0..<DeclarationID(world.declarationCount) {
				for dependency in world.scope(of: declaration).instantiable.dependencies {
					// A rename only if available reads its fulfilling label as that label's type.
					let received: Property
					switch dependency.source {
					case .received(onlyIfAvailable: true):
						received = dependency.property
					case let .aliased(fulfillingProperty, _, onlyIfAvailable: true):
						received = fulfillingProperty
					case .received, .aliased, .instantiated, .forwarded:
						continue
					}
					guard onlyIfAvailableAnswers.labelsAnsweredPerCall.contains(received.label) else { continue }
					let type = received.typeDescription.unwrapped
					if let known = types[received.label] {
						types[received.label] = known == type ? known : .some(nil)
					} else {
						types[received.label] = .some(type)
					}
				}
			}
			foldedTypesReceivedOnlyIfAvailable = types
			return types[label] ?? nil
		}
		// For each type built alike, inside a `@Sendable` function or not, whose variants one function serves
		// (`NodeRecords.BuiltAlike`), what the calls of every such variant answer each label a scope being built around one
		// call hides (`OnlyIfAvailableAnswers.labelsAnsweredPerCall`): folded once, linear in the reads of the world's variants.
		// A type with a variant on a cycle is folded not: its places are laid out as their cycle's calls enter them, each
		// variant's body a function of its own unless alike.
		var foldedAnswersOfVariantsBuiltAlike: [BuiltAlike: [WorldLabelID: TypeFactsCallAnswers]]?
		func builtAlikeKey(of variant: VariantID) -> BuiltAlike? {
			world.wholeWorld?.sendableMarkOfOwnCalls(variant).map { BuiltAlike(builtType: world.builtType(of: world.declaration(of: variant)), isSendable: $0) }
		}
		// What the calls of `variant` and of every variant built alike with it answer its read at `position`: the variants
		// share one function, so a label one answers `nil` and another a value is answered apart by the function's calls,
		// though each variant's own calls answer it one way. A read no call answers is no read only if available, whatever
		// its label.
		func answersOfVariantsBuiltAlike(with variant: VariantID, at position: Int) -> TypeFactsCallAnswers {
			let answers = world.callAnswers(of: variant, at: position)
			guard !answers.isEmpty, let key = builtAlikeKey(of: variant) else { return answers }
			let folded: [BuiltAlike: [WorldLabelID: TypeFactsCallAnswers]]
			if let foldedAnswersOfVariantsBuiltAlike {
				folded = foldedAnswersOfVariantsBuiltAlike
			} else {
				var answersByKey = [BuiltAlike: [WorldLabelID: TypeFactsCallAnswers]]()
				var keysOnCycles = Set<BuiltAlike>()
				for other in 0..<VariantID(world.variantCount) {
					guard let otherKey = builtAlikeKey(of: other) else { continue }
					if world.isOnCycle(world.declaration(of: other)) {
						keysOnCycles.insert(otherKey)
					}
					for (offset, read) in world.reads(of: world.declaration(of: other)).enumerated() {
						let label = world.read(read).label
						guard onlyIfAvailableAnswers.labelsAnsweredPerCall.contains(world.text(ofLabel: label)) else { continue }
						answersByKey[otherKey, default: [:]][label, default: []].formUnion(world.callAnswers(of: other, at: offset))
					}
				}
				for key in keysOnCycles {
					answersByKey[key] = nil
				}
				foldedAnswersOfVariantsBuiltAlike = answersByKey
				folded = answersByKey
			}
			let reads = world.reads(of: world.declaration(of: variant))
			return answers.union(folded[key]?[world.read(reads[reads.startIndex + position]).label] ?? [])
		}
		// What the function of `variant` sees answer its read at `position`: the answers of every variant built alike with it
		// where the function takes the read's label as a parameter, which each of their calls passes
		// (`answersOfVariantsBuiltAlike(with:at:)`), and else its own calls' answers, since a function that takes no such
		// parameter is one of its own, and a name of the label in it reads what sits above it.
		func answersSeenByFunction(of variant: VariantID, at position: Int) -> TypeFactsCallAnswers {
			let reads = world.reads(of: world.declaration(of: variant))
			let label = world.text(ofLabel: world.read(reads[reads.startIndex + position]).label)
			return cycleParameters(of: variant).contains(where: { $0.property.label == label }) ? answersOfVariantsBuiltAlike(with: variant, at: position) : world.callAnswers(of: variant, at: position)
		}
		// The labels a scope around one call hides that `variant` reads where its calls, or the calls of a variant
		// built alike with it, answer the read `nil` at some calls and a value at others, which the facts fold no parameter for
		// (`OnlyIfAvailableAnswers.labelsAnsweredPerCall`).
		func labelsAnsweredApartPerCall(of variant: VariantID) -> Set<String> {
			guard !onlyIfAvailableAnswers.labelsAnsweredPerCall.isEmpty else { return [] }
			let reads = world.reads(of: world.declaration(of: variant))
			let outcomes = world.outcomes(of: variant)
			var labels = Set<String>()
			for (offset, read) in reads.enumerated() where outcomes[outcomes.startIndex + offset] != .parameter && answersOfVariantsBuiltAlike(with: variant, at: offset).contains(.nilValue) && answersOfVariantsBuiltAlike(with: variant, at: offset) != .nilValue {
				let label = world.text(ofLabel: world.read(read).label)
				if onlyIfAvailableAnswers.labelsAnsweredPerCall.contains(label) {
					labels.insert(label)
				}
			}
			return labels
		}
		// The variants of a mock world with cycle facts that no call closes a cycle on and that take a label their calls see
		// apart, which each call passes the name its body sees (`argumentReadingNameSeen`), as in a world with none.
		var variantsTakingLabelsSeenApartBesideCycles = Set<VariantID>()
		// `parameters` with each label today's function takes that the facts fold no parameter for: one its tree receives only
		// if available from above it that a place between declares, which no call answers in a form it reads, so every call
		// passes it `nil` (`cycleArguments(of:holding:at:inBodyOf:)`). Each is typed as today's tree
		// types it (`CycleParameter`), and every parameter takes the order the facts give today's, the label joined among them
		// (`parameterOrder(of:among:joining:in:)`); where the facts order a label not, `parameters` stay as they are, and the
		// world keeps its tree.
		// The labels received only if available from above `variant`'s tree that a place between its function and a call that
		// closes on it declares in a form that tree receives, which today's function takes; one declared only in other forms
		// hides nothing, so the body reads `nil` for it as its calls would pass. Neither the function's own label nor one its own scope declares
		// or forwards is one: inside the function its own declaration is the nearest.
		func labelsTodaysFunctionTakesOnlyIfAvailable(of variant: VariantID) -> Set<String> {
			// A call of another module's seam takes none: its record's function declares no parameter (`seamCallRecord`), and
			// what the fills beneath it receive is answered by the seam's own values, which its builders hand them.
			guard kinds[Int(world.declaration(of: variant))] != .seamCall else { return [] }
			return labelsDeclaredBetweenReceivedOnlyIfAvailable(by: variant)
		}
		// The labels received only if available from above `variant`'s tree that a place between its function and a call that
		// closes on it declares in a form that tree receives, but its own label and those its own scope declares.
		func labelsDeclaredBetweenReceivedOnlyIfAvailable(by variant: VariantID) -> Set<String> {
			let declaration = world.declaration(of: variant)
			let received = followedLabelsReceived[Int(variant)]
			var labels = labelsDeclaredBetween[Int(variant)].filter { label in
				received[label].map { !$0.isDisjoint(with: followedFormsDeclaredBetween[Int(variant)]) } ?? false
			}
			labels.subtract(Self.labelsDeclared(by: declaration, in: world))
			if let ownLabel = world.property(of: declaration)?.label {
				labels.remove(ownLabel)
			}
			return labels
		}
		func joiningLabelsNoCallAnswers(to parameters: [TypeFactsParameter], of variant: VariantID, in cycleFacts: TypeFactsCycleFacts) -> [TypeFactsParameter] {
			GenerationWork.record(1 + followedLabelsReceived[Int(variant)].count, by: .joiningCycleLabelsNoCallAnswers)
			let declaration = world.declaration(of: variant)
			var parameterByLabel = [WorldLabelID: TypeFactsParameter]()
			for parameter in parameters {
				guard let label = world.labelID(spelled: parameter.property.label) else { return parameters }
				parameterByLabel[label] = parameter
			}
			let taken = parameterByLabel.count
			let received = followedLabelsReceived[Int(variant)]
			// The labels joined: the facts hide a label behind its nearest declaration, so they order one only where told to.
			var joined = Set<WorldLabelID>()
			for label in labelsTodaysFunctionTakesOnlyIfAvailable(of: variant) {
				guard let labelID = world.labelID(spelled: label), parameterByLabel[labelID] == nil else { continue }
				guard let forms = received[label], let (property, _) = CycleParameter.property(passing: forms, requiredForms: []) else { return parameters }
				parameterByLabel[labelID] = TypeFactsParameter(property: property, readsInstanceOfWrapper: false)
				joined.insert(labelID)
			}
			guard parameterByLabel.count > taken else { return parameters }
			let order = world.parameterOrder(of: declaration, among: Set(parameterByLabel.keys), joining: joined, in: cycleFacts)
			guard order.count == parameterByLabel.count else { return parameters }
			return order.compactMap { parameterByLabel[$0] }
		}
		// Where a production call closes on a place of a declaration the facts build again (`twinsClosedOn`), the facts'
		// variants' parameters miss what that call hands the place's function, and what the functions enclosing it take in
		// turn: every function takes the parameters today's tree solves for its place instead, read from the facts' one fold
		// of the cycles' functions, which closes a call on any declaration being built above it.
		let closesOnPlacesBuiltAgain = !world.isMockWorld && twinsClosedOn.contains { !$0.isEmpty }
		// A member of a loop of builders that makes a mate again: its one function takes each mate as a parameter, and a call
		// hands it the mate it holds where today's tree, closing on the place above, makes the mate's builder again around the
		// same function (approved difference 80). A member that makes only itself again takes no mate: its function makes
		// itself again at its top, as the tree's does.
		func makesMatesAgain(_ variant: VariantID) -> Bool {
			let declaration = world.declaration(of: variant)
			return world.madeAgain(of: variant).contains { $0 != declaration }
		}
		// Whether some place closed on so is not such a member: a world built two ways then solves every place's parameters,
		// writing the shared place once (other text, the same values), where one that closes only on such members reads the
		// facts' parameters.
		let closesOnPlacesBuiltAgainOutsideLoops = closesOnPlacesBuiltAgain && twinsClosedOn.indices.contains { variant in
			!twinsClosedOn[variant].isEmpty && !makesMatesAgain(VariantID(variant))
		}
		var solvedPlaceParameters: TypeFactsVariantCycleParameters?
		var receivesNothingFromAbove: Bool?
		func placeParameters(of variant: VariantID, in cycleFacts: TypeFactsCycleFacts) -> [TypeFactsParameter] {
			// A world where nothing is received from above solves no function's parameters, all of which are empty: solving
			// them walks every place of every function, which grows faster than the world (the growth check's layered
			// screens over a twin cycle).
			let receivesNothing = receivesNothingFromAbove ?? world.receivesNothingFromAbove
			receivesNothingFromAbove = receivesNothing
			guard !receivesNothing else { return [] }
			// The cycle functions a caller already solved for the world's labels are not solved again: a world laid out from its
			// records then solved them twice, the costliest step of a root whose twins partition its variants apart.
			let solved = solvedPlaceParameters ?? solvedCycleFunctionParameters.map { world.placeCycleParameters(of: $0) } ?? world.placeCycleParameters(in: cycleFacts)
			solvedPlaceParameters = solved
			return solved.parameters(of: variant).map { TypeFactsParameter(property: $0.parameter.property, readsInstanceOfWrapper: false) }
		}
		let labelsReadSeenApartInWorld = Set(mockNamesReadApart.labelsReadSeenApart.values.joined())
		// A constant or rename of a mock world that reads a label its calls see apart reads it where its caller is
		// built, and its caller's function, or the nearest function above it that declares or takes the label, answers it
		// (`labelsReadAsCallersParameter`). Where no function between it and the mock root's body declares the label, the
		// function the root's body calls on that path takes it as a parameter, which the root's body passes the name it sees,
		// as the walk's nested function reads the root's name (`argumentReadingNameSeen`). Each such function takes the form the
		// reading types receive; where they receive another, the world keeps the refusal. In a world with no cycle, so does a
		// reader with a function of its own, which takes the label itself (`cycleParameters(of:)`): the function above it
		// that the root's body calls serves every route to it, so it takes the label in the form the reader receives, and a
		// call beneath a lazy wrapper's declaration passes the wrapper, never its instance (rr319's
		// `mock-holder-reader-gets-root-lazy-value`: `Holder`'s call of the shared `Middle` forced its `routeValue`, and the
		// `Reader` beneath read the mock root's). A world with a cycle widens nothing: widened, it moved the layout of
		// `SafeDIToolNodeRecordsMockOnlyIfAvailableTests`' `mock_takesWrapperNamedApartAsParameter_whenScopeBeingBuiltOnCycle…`.
		var labelsTakenForCalleesBeneath = [VariantID: [Property]]()
		func takeLabelsForCalleesBeneath() {
			if world.isMockWorld, !labelsReadSeenApartInWorld.isEmpty {
				var callersByVariant = [[VariantID]](repeating: [], count: world.variantCount)
				for caller in 0..<VariantID(world.variantCount) {
					for callee in world.calls(of: caller) {
						callersByVariant[Int(callee)].append(caller)
					}
				}
				var formsTaken = [VariantID: [String: Property?]]()
				for (reader, labels) in mockNamesReadApart.labelsReadSeenApart.sorted(by: { $0.key < $1.key }) where world.cycleFacts == nil || world.kind(of: world.declaration(of: reader)) == .constant || world.kind(of: world.declaration(of: reader)) == .alias {
					for label in labels.sorted() {
						let form: Property? = world.scope(of: world.declaration(of: reader)).instantiable.dependencies.lazy.compactMap { dependency -> Property? in
							switch dependency.source {
							case let .aliased(fulfillingProperty, _, onlyIfAvailable) where fulfillingProperty.label == label:
								onlyIfAvailable ? Property(label: label, typeDescription: .optional(fulfillingProperty.typeDescription.unwrapped)) : fulfillingProperty
							case .received where dependency.property.label == label:
								dependency.property
							case .aliased, .received, .instantiated, .forwarded:
								nil
							}
						}.first
						var pending = [reader]
						var visited: Set<VariantID> = [reader]
						while let callee = pending.popLast() {
							for caller in callersByVariant[Int(callee)] {
								if caller == world.rootVariant {
									guard callee != reader else { continue }
									let taken = formsTaken[callee]?[label]
									formsTaken[callee, default: [:]][label] = taken == nil || taken == form ? form : Property?.none
								} else if !world.scope(of: world.declaration(of: caller)).declaredLabels.contains(label), visited.insert(caller).inserted {
									pending.append(caller)
								}
							}
						}
					}
				}
				for (variant, forms) in formsTaken {
					labelsTakenForCalleesBeneath[variant] = forms.values.compactMap(\.self).sorted { $0.label < $1.label }
				}
			}
		}
		takeLabelsForCalleesBeneath()
		// A mock's variant that binds a receive again from the binding a type above makes of a dependency `mock()` takes
		// as a `@Sendable` autoclosure (`mockBindingsAtTopOfFunction(of:in:)`) reads that binding's name apart, not its
		// label: its function takes the name apart as the parameter, and each call passes the binding its own body holds,
		// the caller's nearest declaration, as the walk's nested functions read it, so the autoclosure is evaluated where
		// and as often as the walk evaluates it. So does one that binds a receive again from a name apart that two of its
		// calls would see apart but for a node that binds it again (`MockNamesReadApart.labelsSeenApartByCalls`): each call
		// passes the name its own body sees, the root's binding or the node's.
		func takingAutoclosureBindingsNamedApart(_ parameters: [TypeFactsParameter], of variant: VariantID) -> [TypeFactsParameter] {
			guard world.isMockWorld else { return parameters }
			let namesApartByLabel = Dictionary(mockNamesReadApart.receivesBoundAgain[Int(variant)].compactMap { receive in
				receive.nameApart.flatMap { world.mockRootNames.uncoveredAutoclosureBinding(of: receive.property) == nil && !mockNamesReadApart.labelsSeenApartByCalls.contains(receive.property.label) ? nil : (receive.property.label, $0) }
			}, uniquingKeysWith: { first, _ in first })
			return parameters.map { parameter in
				guard let nameApart = namesApartByLabel[parameter.property.label] else { return parameter }
				return TypeFactsParameter(property: nameApart, readsInstanceOfWrapper: false)
			}
		}
		// A mock's constant with no children is built in its caller's body, unless its node is configured
		// (`isConfigured(_:in:)`) in a world with no cycle: it then passes its construction a field of its configuration and is
		// built in one function, which every place of it calls, the mock root's body among them, so that function, not a
		// caller's, answers what its calls see apart (corpus seed 4465's `S4465_T3`). In a world with a cycle a configured
		// constant still reads what its calls see apart where its callers' functions answer it, as one that is not: the cycle's
		// functions take the label as a parameter, which no function of the constant's own would be handed (corpus seed 757's
		// `S757_Cycle4Reader`).
		func isBuiltInCallersBody(_ variant: VariantID) -> Bool {
			let declaration = world.declaration(of: variant)
			return world.kind(of: declaration) == .constant && world.calls(of: variant).isEmpty && !(world.isMockWorld && world.cycleFacts == nil && Self.isConfigured(declaration, in: world))
		}
		// Where a production function takes the wrapper that answers a read of its value, today's tree takes the value, and
		// so do the records while they are compared with the tree's: the generator's form, as check 35 projects it in
		// `TypeFactsChecks`. Once the tree goes, the records take the fact's wrapper unchanged; a world whose calls see a
		// label apart in the generator's form takes it already (`takesCycleParameterWrappers`).
		func generatorForm(of parameter: TypeFactsParameter) -> TypeFactsParameter {
			guard !takesCycleParameterWrappers else { return parameter }
			return parameter.generatorProperty.map { TypeFactsParameter(property: $0, readsInstanceOfWrapper: false) } ?? parameter
		}
		/// Starts `cycleParameters(of:)` for `variant`: marks it asked, so a variant between it and a closer that reads it
		/// meanwhile finds no parameter, and returns what it chooses from, or nil where it is settled already.
		func startingCycleParameters(of variant: VariantID) -> CycleParameterCandidates? {
			// The facts list every read their outcomes fold marks a parameter, which holds today's parameters in their order
			// and also values today's function captures where a call nested in its scope closes on it. Today's function
			// takes a label as a parameter only where a place between it and a call that closes on it declares that label,
			// or takes it as a parameter of its own function (`CycleParameter`).
			cycleParametersByVariant[Int(variant)] = []
			// A function no call closes a cycle on has nothing declared between it and a closer and takes no parameter: asked
			// nothing, a tree that holds no cycle pays nothing for the facts' parameters, which only its cycle facts can ask.
			// A mock world with no cycle whose calls of a variant still see a label under different names apart
			// (`MockNamesReadApart.labelsReadSeenApart`) hands each variant whose own type receives such a label the label as a
			// parameter, which each place passes what its body sees (`cycleArguments(of:holding:at:inBodyOf:)`), as the walk
			// writes a function per body.
			if world.isMockWorld, world.cycleFacts == nil, !isBuiltTwoWays, variant != world.rootVariant, !labelsReadSeenApartInWorld.isEmpty, world.kind(of: world.declaration(of: variant)) != .alias {
				// The labels the variant's own reads see apart: its own, and those of the renames it calls, which read where it is built.
				// A constant built in its caller's body (`isBuiltInCallersBody(_:)`) has no function: it reads the labels its calls see
				// apart where its callers' functions answer them (`labelsReadAsCallersParameter`), so it takes none itself.
				var labels = isBuiltInCallersBody(variant) ? [] : mockNamesReadApart.labelsReadSeenApart[variant] ?? []
				for callee in world.calls(of: variant) where world.kind(of: world.declaration(of: callee)) == .alias {
					labels.formUnion(mockNamesReadApart.labelsReadSeenApart[callee] ?? [])
				}
				var parameters = [TypeFactsParameter]()
				for dependency in world.scope(of: world.declaration(of: variant)).instantiable.dependencies {
					switch dependency.source {
					case let .aliased(fulfillingProperty, _, onlyIfAvailable) where labels.contains(fulfillingProperty.label) && !parameters.contains(where: { $0.property.label == fulfillingProperty.label }):
						parameters.append(TypeFactsParameter(property: onlyIfAvailable ? Property(label: fulfillingProperty.label, typeDescription: .optional(fulfillingProperty.typeDescription.unwrapped)) : fulfillingProperty, readsInstanceOfWrapper: false))
					case .received where labels.contains(dependency.property.label) && !parameters.contains(where: { $0.property.label == dependency.property.label }):
						parameters.append(TypeFactsParameter(property: dependency.property, readsInstanceOfWrapper: false))
					case .aliased, .received, .instantiated, .forwarded:
						continue
					}
				}
				for property in labelsTakenForCalleesBeneath[variant] ?? [] where !parameters.contains(where: { $0.property.label == property.label }) {
					parameters.append(TypeFactsParameter(property: property, readsInstanceOfWrapper: false))
				}
				parameters.sort { $0.property.label < $1.property.label }
				cycleParametersByVariant[Int(variant)] = parameters
				return nil
			}
			let labelsSeenApart = mockNamesReadApart.labelsReadSeenApart[variant] ?? []
			let labelsAnsweredPerCall = world.isMockWorld ? labelsAnsweredApartPerCall(of: variant) : []
			guard let cycleFacts = world.cycleFacts, !labelsDeclaredBetween[Int(variant)].isEmpty || !labelsOnlyLaterCallsDeclare[Int(variant)].isEmpty || !labelsSeenApart.isEmpty || !labelsAnsweredPerCall.isEmpty || labelsTakenForCalleesBeneath[variant] != nil || variantsBetween[Int(variant)].contains(where: { $0 != variant }) else {
				return nil
			}
			// A world built two ways that closes on places built again only on members of loops of builders that make mates
			// again (not `closesOnPlacesBuiltAgainOutsideLoops`) takes their two-ways parameters: the facts' parameters serve it,
			// where solving every place's parameters grows faster than the loop.
			let takesPlaceParameters = closesOnPlacesBuiltAgain && (!isBuiltTwoWays || closesOnPlacesBuiltAgainOutsideLoops)
			let facts = takesPlaceParameters ? placeParameters(of: variant, in: cycleFacts) : world.parameters(of: variant, arrivals: arrivals(), in: cycleFacts)
			return CycleParameterCandidates(
				cycleFacts: cycleFacts,
				parameters: takesPlaceParameters ? facts.map(generatorForm(of:)) : [],
				checked: (takesPlaceParameters ? [] : facts.map { ($0, false) }) + twinsClosedOn[Int(variant)].flatMap { twin in twinsParameters(of: twin, in: cycleFacts).map { ($0, true) } },
				variantsBetween: Array(variantsBetween[Int(variant)]).filter { $0 != variant },
			)
		}
		// The labels of the parameters of the twins a call closes on `variant`'s place from (`twinsClosedOn`), in a world built
		// two ways, that the function of a member of the cycle between that place and the call takes. `variant`'s function
		// takes each (`isTaken` in `cycleParametersStep(of:)`), and so its two-ways function (`twoWaysParameters(of:)`): the
		// call, made in the member's function, hands that function's parameter, as 2.4.5's closer passes its nearest
		// declaration, where `variant`'s function would otherwise read the label as its own place reads it, `nil` beneath a
		// type still being built (`T1` built beneath `T2`, closed on from the lazy `T1` of the `T5` that `Root`'s builder makes
		// with `Root`'s `v2`). A member's function takes every parameter its facts fold (`twoWaysParametersBeforeCallers(of:)`),
		// so the facts answer it and no member's function is asked. Folded once per variant, over the variants between it and
		// its closers. A label every call of `variant`'s own place answers `nil` is passed `nil` there
		// (`labelsPassedNil(byCallOf:from:atEdge:in:amongLabelsTakenForTwins:)`), never the declaration a look-up of its label finds.
		var twinsLabelsTakenBetweenByVariant = [VariantID: Set<String>]()
		// In a mock, the labels whose reads `variant`'s calls answer apart, `nil` at some calls and a value at others, which
		// its function takes as a parameter that each call passes its own answer of: the mock root's binding of a label is
		// root-bound in the facts, which fold it no parameter (`TypeFactsWorld.parameters(of:arrivals:in:)`), so these are
		// read from the calls' answers instead. A production world's facts fold each such read a parameter, and its calls
		// answer apart through the twin rule (`labelsPassedNil(byCallOf:from:atEdge:in:amongLabelsTakenForTwins:labelsCallerTakes:)`).
		// Read once per variant, over its own reads; never over the subtree its calls build.
		var labelsCallsAnswerApartByVariant = [VariantID: Set<String>]()
		func labelsCallsAnswerApart(of variant: VariantID) -> Set<String> {
			guard world.isMockWorld else { return [] }
			if let labels = labelsCallsAnswerApartByVariant[variant] {
				return labels
			}
			let reads = world.reads(of: world.declaration(of: variant))
			var labels = Set<String>()
			for position in reads.indices {
				let answers = world.callAnswers(of: variant, at: position - reads.startIndex)
				if answers.contains(.nilValue), answers != .nilValue {
					labels.insert(world.text(ofLabel: world.read(reads[position]).label))
				}
			}
			GenerationWork.record(reads.count + 1, by: .foldingLabelsCallsAnswerApart)
			labelsCallsAnswerApartByVariant[variant] = labels
			return labels
		}
		// Of the labels `variant`'s function takes for its twins (`twinsLabelsTakenBetween(of:)`), in a mock, those some twin's
		// calls answer apart (`labelsCallsAnswerApart(of:)`): the twin rule passes them `nil` where every call of `variant`'s own
		// place answers them `nil`. Folded with the twins' labels, once per variant closed on.
		var twinsLabelsAnsweredApartBetweenByVariant = [VariantID: Set<String>]()
		func twinsLabelsAnsweredApartBetween(of variant: VariantID) -> Set<String> {
			_ = twinsLabelsTakenBetween(of: variant)
			return twinsLabelsAnsweredApartBetweenByVariant[variant] ?? []
		}
		// The parameters a twin's function takes that a call closing on `variant`'s place hands on (`twinsClosedOn`): those
		// its facts fold, and in a mock each label its calls answer apart that SafeDI reads the type of, as an optional
		// (`labelsCallsAnswerApart(of:)`).
		func twinsParameters(of twin: VariantID, in cycleFacts: TypeFactsCycleFacts) -> [TypeFactsParameter] {
			let parameters = world.parameters(of: twin, arrivals: arrivals(), in: cycleFacts)
			let labelsAnsweredApart = labelsCallsAnswerApart(of: twin).sorted().filter { label in !parameters.contains { $0.property.label == label } }
			return parameters + labelsAnsweredApart.compactMap { label in typeReceivedOnlyIfAvailable(labeled: label).map { TypeFactsParameter(property: Property(label: label, typeDescription: .optional($0)), readsInstanceOfWrapper: false) } }
		}
		// The labels of the parameters each variant's facts fold, and in a mock the labels its calls answer apart, which the
		// facts fold none for (`labelsCallsAnswerApart(of:)`), folded once per variant however many variants a cycle closes on
		// from beneath it or a twin of it.
		var factsParameterLabelsByVariant = [VariantID: Set<String>]()
		func factsParameterLabels(of variant: VariantID, in cycleFacts: TypeFactsCycleFacts) -> Set<String> {
			if let labels = factsParameterLabelsByVariant[variant] {
				return labels
			}
			let labels = Set(world.parameters(of: variant, arrivals: arrivals(), in: cycleFacts).map(\.property.label)).union(labelsCallsAnswerApart(of: variant))
			GenerationWork.record(labels.count + 1, by: .foldingTwinsLabelsTakenBetween)
			factsParameterLabelsByVariant[variant] = labels
			return labels
		}
		func twinsLabelsTakenBetween(of variant: VariantID) -> Set<String> {
			guard isBuiltTwoWays, let cycleFacts = world.cycleFacts, !twinsClosedOn[Int(variant)].isEmpty else { return [] }
			if let labels = twinsLabelsTakenBetweenByVariant[variant] {
				return labels
			}
			// Each label unioned or intersected is counted, as well as each variant met.
			var work = variantsBetween[Int(variant)].count + twinsClosedOn[Int(variant)].count
			var labelsTakenBetween = Set<String>()
			for between in variantsBetween[Int(variant)] where between != variant && cycleVariantIndex[Int(between)] != nil {
				let betweenLabels = factsParameterLabels(of: between, in: cycleFacts)
				work += betweenLabels.count
				labelsTakenBetween.formUnion(betweenLabels)
			}
			var labels = Set<String>()
			var labelsAnsweredApart = Set<String>()
			for twin in twinsClosedOn[Int(variant)] {
				let twinLabels = factsParameterLabels(of: twin, in: cycleFacts)
				work += twinLabels.count
				labels.formUnion(twinLabels.intersection(labelsTakenBetween))
				labelsAnsweredApart.formUnion(labelsCallsAnswerApart(of: twin).intersection(labelsTakenBetween))
			}
			GenerationWork.record(work, by: .foldingTwinsLabelsTakenBetween)
			twinsLabelsTakenBetweenByVariant[variant] = labels
			twinsLabelsAnsweredApartBetweenByVariant[variant] = labelsAnsweredApart
			return labels
		}
		// A mate a public mock's root promotes is read from `mock()`'s wrapper first wherever it is made again, so it is never
		// made at a caller's place: a look-up of the mate's property in the root's own promoted parameters.
		func isPromotedByPublicMock(_ member: DeclarationID) -> Bool {
			guard let publicMock = world.mockRootNames.publicMock, let property = world.property(of: member) else { return false }
			return publicMock.promotedProperties.contains(property)
		}
		// Only a mate whose function takes the places a mock's cycles entered (`MockEnteredSlots`) can be made at a caller's
		// place, as the caller's call of it closing a cycle makes it.
		func makesMateAtCallersPlace(_ member: DeclarationID) -> Bool {
			guard let enteredSlots, Self.takesMockEnteredPlaces(member, in: enteredSlots) else { return false }
			return !isPromotedByPublicMock(member)
		}
		// In a mock world built two ways, the one mate a member that takes its level's overrides takes from its callers: the
		// mate of `mates` (what it makes again) whose label its type does not declare, received labels counting as declared,
		// where there is exactly one, of a loop of plain builders, and that mate lacks the member's builder and no other. 2.4.5 hands the member's function the builder its caller's
		// scope holds there, so a member made again a lap round builds the mate where the caller does, never at its own first
		// place, which has collapsed by then (`MockEnteredSlots`). Where a member lacks two mates' builders, a variant's function
		// that makes it again hands only its own label's arguments (`rebindingCalls(of:)`), and the second mate has no
		// caller's place there; such a member, a ring of three or more members each lacking the next one's builder, a loop of `@Sendable` builders, a one-way world and a mate a public mock
		// promotes keep making each mate again at the member's top (`cycleParametersStep(of:)`), a deliberate difference from
		// 2.4.5 the rules describe ("Functions on a cycle" in mock-node-records-layout.md). The labels do not depend on
		// names or order: a set of the mates' labels.
		func undeclaredMateLabel(of declaration: DeclarationID, makingAgain mates: some Sequence<(member: DeclarationID, rebound: Property)>) -> String? {
			guard isBuiltTwoWays, world.isMockWorld, mockLoopLevels.takingLevel.contains(declaration), everyMemberLackingAMateIsPaired() else { return nil }
			return pairedMateLabel(of: declaration, makingAgain: Array(mates))
		}
		// Whether every member of the world's loops that lacks a mate's builder is one of a mutual pair: a member left
		// unpaired keeps making its mates at its top, and a pair moved beneath or beside it would be made at a place its
		// layout does not hand on (2.4.5 differs there), so such a world keeps the line's layout throughout. It reads only
		// the members that take their level (`MockLoopLevels.takingLevel`), each with what any of its variants makes again,
		// so its work grows with the world's loops, never with the variants beneath them.
		// The answer, settled the first time a member asks and held for the rest of this world's records: one `Bool`.
		var everyMemberLackingAMateIsPairedSettled: Bool?
		func everyMemberLackingAMateIsPaired() -> Bool {
			guard let settled = everyMemberLackingAMateIsPairedSettled else {
				var paired = true
				for member in mockLoopLevels.takingLevel.sorted() {
					let mates = world.madeAgainByAnyVariant(from: member).compactMap { mate in world.property(of: mate).map { (member: mate, rebound: $0) } }
					GenerationWork.record(mates.count, by: .handingMatesOfMatesOn)
					guard undeclaredMates(of: member, among: mates).isEmpty || pairedMateLabel(of: member, makingAgain: mates) != nil else {
						paired = false
						break
					}
				}
				everyMemberLackingAMateIsPairedSettled = paired
				return paired
			}
			return settled
		}
		func pairedMateLabel(of declaration: DeclarationID, makingAgain mates: [(member: DeclarationID, rebound: Property)]) -> String? {
			GenerationWork.record(mates.count, by: .handingMatesOfMatesOn)
			guard !mates.contains(where: { $0.rebound.propertyType == .sendableInstantiator || $0.rebound.propertyType == .sendableErasedInstantiator }) else { return nil }
			let undeclared = undeclaredMates(of: declaration, among: mates)
			guard undeclared.count == 1, let mate = undeclared.first else { return nil }
			// The mate's `_received` function, called at the caller's place, hands on only what the member holds of the mate
			// and of itself, so the rule is for a mutual pair: the mate lacks the member's builder and no other. A mate that
			// lacks a third member's builder (a ring of three or more) would need that member's place, which no caller holds;
			// a mate that lacks none, its type receiving the member from above, is made at a place that does not hand it the
			// member it receives. Both keep the line's layout.
			let ownLabel = world.property(of: declaration)?.label
			let matesMates = world.madeAgainByAnyVariant(from: mate.member).compactMap { member in world.property(of: member).map { (member: member, rebound: $0) } }
			GenerationWork.record(matesMates.count, by: .handingMatesOfMatesOn)
			let matesUndeclared = undeclaredMates(of: mate.member, among: matesMates)
			guard matesUndeclared.count == 1, matesUndeclared.first?.rebound.label == ownLabel else { return nil }
			return mate.rebound.label
		}
		// The mates of `mates` other than `declaration` whose labels `declaration`'s type does not declare, received labels
		// counting as declared, that a caller's place can make, one per label.
		func undeclaredMates(of declaration: DeclarationID, among mates: [(member: DeclarationID, rebound: Property)]) -> [(member: DeclarationID, rebound: Property)] {
			let declared = Set(world.scope(of: declaration).instantiable.dependencies.map(\.property.label))
			var seen = Set<String>()
			return mates.filter { $0.member != declaration && !declared.contains($0.rebound.label) && makesMateAtCallersPlace($0.member) && seen.insert($0.rebound.label).inserted }
		}
		// The answer of each variant of a member that takes its level, settled the first time it is asked and held for the
		// rest of this world's records: one entry per such variant asked, so it grows with the world's loops, never with the
		// variants beneath them.
		var undeclaredMateLabelByVariant = [VariantID: String?]()
		func undeclaredMateLabel(of variant: VariantID) -> String? {
			guard isBuiltTwoWays, world.isMockWorld, mockLoopLevels.takingLevel.contains(world.declaration(of: variant)) else { return nil }
			guard let settled = undeclaredMateLabelByVariant[variant] else {
				let label = undeclaredMateLabel(of: world.declaration(of: variant), makingAgain: zip(world.madeAgain(of: variant), world.madeAgainProperties(of: variant)).map { (member: $0.0, rebound: $0.1) })
				undeclaredMateLabelByVariant[variant] = .some(label)
				return label
			}
			return settled
		}
		func cycleParameters(of variant: VariantID) -> [TypeFactsParameter] {
			if let parameters = cycleParametersByVariant[Int(variant)] {
				return parameters
			}
			// A variant's parameters read those of each variant between it and a closer (`isTaken`), which read those of the
			// variants between them in turn, as deep as cycles nest. The variants asked wait on a stack of their own, never on the
			// thread's, whose stack is half a megabyte on Apple platforms: a step that meets a variant not asked yet stops before
			// it changes anything but its own candidates, that variant is settled, and the step runs again, so the variants are
			// met in the order a step that asked each one as it met it would meet them.
			var asked = [variant]
			while let next = asked.last {
				if let waitedFor = cycleParametersStep(of: next) {
					asked.append(waitedFor)
				} else {
					asked.removeLast()
				}
			}
			return cycleParametersByVariant[Int(variant)] ?? []
		}
		/// Settles `cycleParameters(of:)` for `variant` and returns nil, or returns a variant between it and a closer whose
		/// parameters it reads and that is not asked yet, having changed nothing but `variant`'s candidates, which the next
		/// step resumes from the parameter it stopped at.
		func cycleParametersStep(of variant: VariantID) -> VariantID? {
			var candidates: CycleParameterCandidates
			if let started = cycleParameterCandidatesByVariant[variant] {
				candidates = started
			} else if let started = startingCycleParameters(of: variant) {
				candidates = started
			} else {
				return nil
			}
			let cycleFacts = candidates.cycleFacts
			// A call that closes the cycle on its twin's place, in a mock's world, calls this variant's function, which the
			// facts fold no parameter for where only the twin's own place is closed on: the function takes the twin's too.
			// Its body and its calls read each from this variant's view, which finds what the twin's does: a label only
			// one of the two has available is refused before this (`onlyIfAvailableAnsweredApart`), and one some
			// declaration holds lazily below.
			while candidates.next < candidates.checked.count {
				let (parameter, isTwins) = candidates.checked[candidates.next]
				let label = parameter.property.label
				var isTaken = labelsDeclaredBetween[Int(variant)].contains(label)
					|| labelsOnlyLaterCallsDeclare[Int(variant)].contains(label)
					|| isTwins && twinsLabelsTakenBetween(of: variant).contains(label)
				while !isTaken, candidates.nextBetween < candidates.variantsBetween.count {
					let between = candidates.variantsBetween[candidates.nextBetween]
					guard let parameters = cycleParametersByVariant[Int(between)] else {
						cycleParameterCandidatesByVariant[variant] = candidates
						return between
					}
					isTaken = parameters.contains { $0.property.label == label }
					candidates.nextBetween += 1
				}
				if isTaken, !isTwins || !candidates.parameters.contains(where: { $0.property.label == label }) {
					candidates.parameters.append(generatorForm(of: parameter))
				}
				candidates.next += 1
				candidates.nextBetween = 0
			}
			cycleParameterCandidatesByVariant[variant] = nil
			var parameters = candidates.parameters
			let labelsSeenApart = mockNamesReadApart.labelsReadSeenApart[variant] ?? []
			let labelsAnsweredPerCall = world.isMockWorld ? labelsAnsweredApartPerCall(of: variant) : []
			// A mock's variant whose calls see a label read only if available under different names apart, which no
			// declaration between binds (`MockNamesReadApart.labelsReadSeenApart`), finds its read answered by the mock root's
			// value at some calls and `nil` at others, where a scope around the call hides it: the outcomes answer
			// every such call none, and the walk's nested functions read each call's own answer. The function takes the read as
			// one optional parameter, which each call passes the name its body sees, or `nil`
			// (`OnlyIfAvailableAnswers.labelsAnsweredPerCall`). Where the mock root binds the label's wrapper apart, which the
			// variant's body reads (`MockNamesReadApart.wrapperArgumentNames`), the parameter takes that name, so the body reads
			// the parameter and no binding of the label above the function (corpus seed 1691: `mock()` binds the value its
			// override takes as `lazyT7` and its wrapper as `lazyT7_lazilyInstantiated_S1691_T2`).
			// A variant with a function of its own whose calls see the label under different names apart, none of them `nil`,
			// takes it too, which each call passes the name its body sees, as in a world with no cycle; a constant built in its
			// caller's body (`isBuiltInCallersBody(_:)`) and a rename are built there, which answers what they read apart.
			let ownKind = world.kind(of: world.declaration(of: variant))
			let hasFunctionOfItsOwn = ownKind != .alias && !isBuiltInCallersBody(variant)
			for label in labelsSeenApart.sorted() where !parameters.contains(where: { $0.property.label == label }) {
				let reads = world.reads(of: world.declaration(of: variant))
				let answersPerCall = reads.indices.contains { position in
					let answers = world.callAnswers(of: variant, at: position - reads.startIndex)
					return world.text(ofLabel: world.read(reads[position]).label) == label && answers.contains(.nilValue) && answers != .nilValue
				}
				let received = world.scope(of: world.declaration(of: variant)).instantiable.dependencies.first { $0.property.label == label && $0.source == .received(onlyIfAvailable: true) }
				if answersPerCall || world.isMockWorld && !isBuiltTwoWays && hasFunctionOfItsOwn, let received {
					// A label some call answers `nil` is named as the mock root binds it apart, which that call's body reads;
					// any other is named as the label, which each call hands the name its own body sees
					// (`argumentReadingNameSeen`), and the variant's construction reads that parameter.
					let name = answersPerCall ? mockNamesReadApart.wrapperArgumentNames[Int(variant)][received.property] ?? label : label
					parameters.append(TypeFactsParameter(property: Property(label: name, typeDescription: received.property.typeDescription), readsInstanceOfWrapper: false))
					if !answersPerCall {
						variantsTakingLabelsSeenApartBesideCycles.insert(variant)
						recordMaker.labelsTakenUnderTheirOwnName[variant, default: []].insert(label)
					}
				}
			}
			// A variant with a function of its own that reads a label a scope around one call hides, which its
			// calls answer `nil` at some calls and a value at others, and which it takes no parameter for above, takes it as
			// one optional parameter, whether its own type receives the label or a type its function builds does: each call
			// passes its own answer, `nil` where it answers `nil` (`labelsPassedNil(byCallOf:from:atEdge:in:amongLabels:)`) and
			// otherwise the name its body sees, which is its own function's parameter where its calls answer apart too
			// (corpus seed 3046's remedied graphs: `T0`, built again beneath the `T5` being built, and `T3`, which `T0` builds,
			// each take `t5`, which the hidden call passes `nil` and the mock root's call `mock()`'s `t5`).
			if hasFunctionOfItsOwn {
				for label in labelsAnsweredPerCall.sorted() where !parameters.contains(where: { parameter in parameter.property.label == label || mockNamesReadApart.wrapperArgumentNames[Int(variant)].contains { property, name in property.label == label && name == parameter.property.label } }) {
					guard let type = typeReceivedOnlyIfAvailable(labeled: label) else { continue }
					parameters.append(TypeFactsParameter(property: Property(label: label, typeDescription: .optional(type)), readsInstanceOfWrapper: false))
				}
			}
			for property in labelsTakenForCalleesBeneath[variant] ?? [] where !parameters.contains(where: { $0.property.label == property.label }) {
				parameters.append(TypeFactsParameter(property: property, readsInstanceOfWrapper: false))
				variantsTakingLabelsSeenApartBesideCycles.insert(variant)
			}
			if !followedLabels.isEmpty, !world.isMockWorld {
				parameters = joiningLabelsNoCallAnswers(to: parameters, of: variant, in: cycleFacts)
			}
			// A mock's member of a loop of builders that takes its level's overrides makes its mates again from them
			// (`loopRebindings(of:functionName:cycleParameters:in:mockLoopLevels:ownFunctionArguments:enteredSlots:)`), and a
			// call that closes a cycle on it from a level of its loop hands that level's overrides, as a place there does: it
			// takes no mate its type declares as a parameter, where the walk wraps it in a `_received` function at each level that
			// makes them again. The one mate its type does not declare it takes from its callers, below.
			if world.isMockWorld, mockLoopLevels.takingLevel.contains(world.declaration(of: variant)) {
				let undeclaredLabel = undeclaredMateLabel(of: variant)
				let mates = Set(world.madeAgainProperties(of: variant).map(\.label)).subtracting(undeclaredLabel.map { [$0] } ?? [])
				parameters.removeAll { mates.contains($0.property.label) }
				// The one mate its type does not declare it takes from its callers (`undeclaredMateLabel(of:)`), unwrapped as a
				// mock binds its builders.
				for property in world.madeAgainProperties(of: variant) where property.label == undeclaredLabel && !parameters.contains(where: { $0.property.label == property.label }) {
					parameters.append(TypeFactsParameter(property: property.asUnwrappedProperty, readsInstanceOfWrapper: false))
				}
			}
			parameters = takingAutoclosureBindingsNamedApart(parameters, of: variant)
			cycleParametersByVariant[Int(variant)] = parameters
			return nil
		}
		// A variant whose calls see a label under different names apart, where no parent binds the name again
		// (`MockNamesReadApart.labelsReadSeenApart`), takes the label as a cycle parameter, which each call passes the name
		// its body sees (`cycleArguments(of:holding:at:inBodyOf:)`), as the walk passes it, or, on a cycle, under the name the
		// mock root binds its wrapper apart, which the variant's body reads (`MockNamesReadApart.wrapperArgumentNames`); a
		// mock world with no cycle reads the parameter instead (`passLabelsReadSeenApartAsParameters()`). One function built
		// two ways, or one that captures the label, cannot be passed it per call, so that world keeps the refusal.
		func takeLabelsReadSeenApartAsParameters() throws {
			for (variant, labels) in mockNamesReadApart.labelsReadSeenApart.sorted(by: { $0.key < $1.key }) {
				// A rename in a mock world with no cycle, or a constant of a mock world built in its caller's body
				// (`isBuiltInCallersBody(_:)`), is built there, and reads
				// the label itself where the function of each variant above it, up to the nearest whose function takes the labels
				// it sees apart (`cycleParameters(of:)`), reads it: that nearest function's parameter, which each of its calls
				// passes the name its body sees (`argumentReadingNameSeen`). A path that reaches the mock root's body first reads the
				// root's names, so that world keeps the refusal.
				let kind = world.kind(of: world.declaration(of: variant))
				if world.isMockWorld, kind == .alias && world.cycleFacts == nil || kind == .constant && isBuiltInCallersBody(variant) {
					var pendingCallees = [variant]
					var visited: Set<VariantID> = [variant]
					while let callee = pendingCallees.popLast() {
						for caller in 0..<VariantID(world.variantCount) where world.calls(of: caller).contains(callee) {
							// The mock root's body reads the label by the name it binds apart, as the walk's root-level place reads it
							// (corpus seed 4465: the root's `Reader` reads `mock()`'s override of `token`, while `Holder`'s reads the
							// parameter `mock()` takes for `Holder`'s own `token`).
							guard caller != world.rootVariant else {
								recordMaker.labelsReadInRootBody[variant, default: []].formUnion(labels)
								continue
							}
							guard !labels.isSubset(of: Set(cycleParameters(of: caller).map(\.property.label))), !labels.isSubset(of: world.scope(of: world.declaration(of: caller)).declaredLabels), visited.insert(caller).inserted else { continue }
							pendingCallees.append(caller)
						}
					}
					recordMaker.labelsReadAsCallersParameter[variant] = labels
					continue
				}
				let parameterLabels = Set(cycleParameters(of: variant).map(\.property.label)).union(mockNamesReadApart.wrapperArgumentNames[Int(variant)].compactMap { property, name in cycleParameters(of: variant).contains { $0.property.label == name } ? property.label : nil })
				guard !isBuiltTwoWays, labels.isSubset(of: parameterLabels) else { throw NodeRecordRefusal.onlyIfAvailableAnsweredApart }
			}
		}
		try takeLabelsReadSeenApartAsParameters()
		// A label a scope around one call hides, which each call answers per call
		// (`OnlyIfAvailableAnswers.labelsAnsweredPerCall`), reaches a function whose read the calls answer `nil` at some calls
		// and the mock root's value at others only as an argument: a call that passes `nil` itself
		// (`labelsPassedNil(byCallOf:from:atEdge:in:amongLabels:)`), or a parameter of the function (`cycleParameters(of:)`, under
		// the label or the name the mock root binds its wrapper apart). Where neither holds, the `nil` belongs to a call further
		// up whose function hands on what it reads, and the function would read the mock root's binding at every call, where
		// the walk passes `nil` at the hidden one, so that world keeps the refusal. `cycleParameters(of:)` gives such a function
		// above the read the label as an optional parameter where it has a function of its own and SafeDI reads the label's
		// type (corpus seed 3046's remedied graphs), so the refusal is left to a world where one of those does not hold.
		// The callers of each variant, gathered once in a pass over the calls, so the check is linear in the world's calls.
		func refuseLabelsAnsweredPerCallNoArgumentCarries() throws {
			var callersOfVariant = [[(caller: VariantID, edgeIndex: Int)]](repeating: [], count: onlyIfAvailableAnswers.labelsAnsweredPerCall.isEmpty ? 0 : world.variantCount)
			for caller in 0..<VariantID(callersOfVariant.count) {
				// Each caller's calls are read once, as the set of its callees was before, uncounted as it was.
				for (callee, edgeIndex) in Self.firstEdgeOfCallee(in: world.calls(of: caller), countingWorkAs: nil) {
					callersOfVariant[Int(callee)].append((caller, edgeIndex))
				}
			}
			for variant in 0..<VariantID(callersOfVariant.count) {
				let reads = world.reads(of: world.declaration(of: variant))
				let outcomes = world.outcomes(of: variant)
				for (offset, read) in reads.enumerated() where onlyIfAvailableAnswers.labelsAnsweredPerCall.contains(world.text(ofLabel: world.read(read).label)) && outcomes[outcomes.startIndex + offset] != .parameter && answersOfVariantsBuiltAlike(with: variant, at: offset).contains(.nilValue) && answersOfVariantsBuiltAlike(with: variant, at: offset) != .nilValue {
					let label = world.text(ofLabel: world.read(read).label)
					let names = [label] + mockNamesReadApart.wrapperArgumentNames[Int(variant)].compactMap { $0.key.label == label ? $0.value : nil }
					let someCallPassesNil = callersOfVariant[Int(variant)].contains { caller, edgeIndex in
						Self.labelsPassedNil(byCallOf: variant, from: caller, atEdge: edgeIndex, in: world, amongLabels: [label], answers: answersSeenByFunction(of:at:)).contains(label)
					}
					// A constant built in its caller's body (`isBuiltInCallersBody(_:)`) has no function: it reads what its caller's
					// body sees, so the read is answered per call where every caller's function takes the label.
					// A rename is built in its caller's body too, which answers what it reads.
					let everyCallerTakesLabel = (isBuiltInCallersBody(variant) || world.kind(of: world.declaration(of: variant)) == .alias) && !callersOfVariant[Int(variant)].isEmpty && callersOfVariant[Int(variant)].allSatisfy { caller, _ in
						cycleParameters(of: caller).contains(where: { names.contains($0.property.label) })
					}
					guard someCallPassesNil || everyCallerTakesLabel || cycleParameters(of: variant).contains(where: { names.contains($0.property.label) }) else {
						throw NodeRecordRefusal.onlyIfAvailableAnsweredApart
					}
				}
			}
		}
		try refuseLabelsAnsweredPerCallNoArgumentCarries()
		// A call of another module's seam that a call beneath it closes on is made again in that call's place, which reads each
		// label the seam passes on that a place between declares by its name there, as the tree does, rather than the
		// seam's first call's answer (`inPlaceCallRecords`).
		func markLabelsReadByNameWhereCallsCloseOn() {
			guard !world.isMockWorld, !followedLabels.isEmpty else { return }
			for variant in 0..<Int32(world.variantCount) where kinds[Int(world.declaration(of: variant))] == .seamCall && !labelsDeclaredBetween[Int(variant)].isEmpty {
				let passedOn = world.scope(of: world.declaration(of: variant)).instantiable.dependencies.compactMap { dependency in
					dependency.source == .received(onlyIfAvailable: true) ? dependency.property.label : nil
				}
				// A label whose nearest declaration a call closing on the variant sees still being built is passed `nil` there, as the
				// first call's answer is.
				let closersSee = nearestDeclarationsSeenByClosersOf[variant] ?? []
				let labels = labelsDeclaredBetweenReceivedOnlyIfAvailable(by: variant).intersection(passedOn).filter { label in
					closersSee.allSatisfy { $0[label]?.property != nil }
				}
				if !labels.isEmpty {
					recordMaker.labelsReadByNameWhereCallsCloseOn[variant] = labels
				}
			}
		}
		markLabelsReadByNameWhereCallsCloseOn()
		// Today's tree takes as a parameter each label its function's tree receives that a place between the function and a
		// call that closes on it declares. The records join each the facts take no parameter for
		// (`joiningLabelsNoCallAnswers(to:of:in:)`); a world where one is still not taken keeps its tree. A mock's world on a
		// cycle reads what its calls hand it from its own walk, so the check is production's.
		if !isBuiltTwoWays, !followedLabels.isEmpty, !world.isMockWorld {
			for variant in 0..<Int32(world.variantCount) where !labelsDeclaredBetween[Int(variant)].isEmpty {
				let labelsTaken = Set(cycleParameters(of: variant).map(\.property.label))
				guard labelsTodaysFunctionTakesOnlyIfAvailable(of: variant).isSubset(of: labelsTaken) else { throw NodeRecordRefusal.cycleVariantsPartitionApart }
			}
		}
		// The parameters of the function of `variant`, a variant of the per-type plan where a member of a cycle is built two
		// ways: a read the facts fold to a parameter (`TypeFactsWorld.parameters(of:arrivals:)`), optional where some call
		// passes `nil`, so that one function serves a call that finds the value and one that finds it still being built,
		// each passing its own (`callPlaceRecord`), rather than answering every call alike. A difference a parameter can
		// carry is never a variant. A parameter keeps the facts' form, unlike a cycle parameter's: where a lazily instantiated
		// declaration answers the read, the function takes its wrapper and the body reads the instance where the receiver
		// is built, so the instance is created where the tree creates it, never at the call (approved difference 64).
		// The payloads a seam's tree binds just before a call of a function of the per-type plan, which a hole place in the
		// function's body reads (`SeamHoles.valuesBindings(onEdgeFrom:to:)`): bound in the calling body, and passed to the
		// function, which takes each payload bound on any edge into it as a parameter of the binding's name, so each call
		// passes its own nearest binding. Two bodies can name one payload apart (a loop member called from two types
		// that each bind it under their own property's name), so `edgeBindings` renames a call's binding to the name the
		// called function's own bindings read it under.
		func nodeEdgeBindings(of entry: BodyEntry, inBodyOf variant: VariantID) -> [SeamHoles.ValuesBinding] {
			guard isBuiltTwoWays, bindsHolesPayloads, let seamHoles else { return [] }
			let calledDeclaration: DeclarationID = switch entry {
			case let .place(placed): world.declaration(of: placed)
			case let .closer(closingOn: _, building: declaration): declaration
			}
			guard let property = world.property(of: calledDeclaration) else { return [] }
			return seamHoles.valuesBindings(onEdgeFrom: world.property(of: world.declaration(of: variant)), to: property)
		}
		// The name each function of the per-type plan reads a payload of a type under: the name its own body's bindings make
		// their payloads from, where a call into it binds a payload of that type under it.
		let usesReentriesForNames = isBuiltTwoWays && bindsHolesPayloads && (world.isMockWorld || ZZFlags.seams) && !ZZFlags.isOff
		var payloadNameByVariant = [[String: String]](repeating: [:], count: isBuiltTwoWays && bindsHolesPayloads ? world.variantCount : 0)
		var zzReadsPayloadUnderTwoNames = false
		func namePayloadsReadByFunctions() {
			if isBuiltTwoWays, bindsHolesPayloads {
				var namesReadByVariant = [Set<String>](repeating: [], count: world.variantCount)
				var callsByCallee = [[(caller: VariantID, entry: BodyEntry)]](repeating: [], count: world.variantCount)
				for body in 0..<Int32(world.variantCount) {
					for (entry, index) in entries[Int(body)].compactMap({ entry in Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex).map { (entry, $0) } }) {
						namesReadByVariant[Int(body)].formUnion(nodeEdgeBindings(of: entry, inBodyOf: body).map(\.memberCall.parentName))
						callsByCallee[Int(cycleVariants[index])].append((caller: body, entry: entry))
					}
				}
				// The bodies a variant's place is in, up to the root: a hole's place reads what its own route binds.
				var placerByVariant = [VariantID?](repeating: nil, count: world.variantCount)
				// The first route a walk from the root reaches each variant's place by, which the layout keeps.
				var openBodies: [(body: VariantID, nextEntry: Int)] = [(world.rootVariant, 0)]
				var isEntered = [Bool](repeating: false, count: world.variantCount)
				isEntered[Int(world.rootVariant)] = true
				while let (body, nextEntry) = openBodies.popLast() {
					guard nextEntry < entries[Int(body)].count else { continue }
					openBodies.append((body, nextEntry + 1))
					if case let .place(placed) = entries[Int(body)][nextEntry], !isEntered[Int(placed)] {
						isEntered[Int(placed)] = true
						placerByVariant[Int(placed)] = body
						openBodies.append((placed, 0))
					}
				}
				func zzPlacers(of variant: VariantID) -> [DeclarationID] {
					var chain = [variant]
					while let last = chain.last, last != world.rootVariant, let placer = placerByVariant[Int(last)], chain.count <= world.variantCount {
						chain.append(placer)
					}
					return chain.map { world.declaration(of: $0) }
				}
				for callee in 0..<world.variantCount {
					for (caller, entry) in callsByCallee[callee] {
						for binding in nodeEdgeBindings(of: entry, inBodyOf: caller) where namesReadByVariant[callee].contains(binding.bindingName) && payloadNameByVariant[callee][binding.boundType.asSource] == nil {
							payloadNameByVariant[callee][binding.boundType.asSource] = binding.bindingName
						}
					}
					// ZZ throwaway: two bodies of a loop can bind one type's payload under two names (two loop members held under one
					// label). The function takes it under the one name its own code reads, its holes' places and its own bindings.
					guard usesReentriesForNames, let seamHoles else { continue }
					var boundNamesByType = [String: Set<String>]()
					for (caller, entry) in callsByCallee[callee] {
						for binding in nodeEdgeBindings(of: entry, inBodyOf: caller) where binding.formsRunAfter == nil {
							boundNamesByType[binding.boundType.asSource, default: []].insert(binding.bindingName)
						}
					}
					var readNamesByType = boundNamesByType.mapValues { $0.intersection(namesReadByVariant[callee]) }
					for entry in entries[callee] {
						guard case let .place(placed) = entry, let read = Self.zzPayloadRead(byHole: world.declaration(of: placed), through: zzPlacers(of: VariantID(callee)), in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties) else { continue }
						readNamesByType[read.levelType.asSource]?.insert(read.bindingName)
					}
					if ZZFlags.debug {
						FileHandle.standardError.write("ZZN \(callee) bound \(boundNamesByType) parents \(namesReadByVariant[callee].sorted()) holes \(entries[callee].compactMap { entry in if case let .place(placed) = entry { Self.zzPayloadRead(byHole: world.declaration(of: placed), through: zzPlacers(of: VariantID(callee)), in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties)?.bindingName } else { nil } })\n".data(using: .utf8)!)
					}
					for (type, names) in readNamesByType {
						if names.count > 1 {
							zzReadsPayloadUnderTwoNames = true
						} else if let name = names.first ?? boundNamesByType[type]?.min() {
							payloadNameByVariant[callee][type] = name
						}
					}
				}
			}
		}
		namePayloadsReadByFunctions()
		guard !zzReadsPayloadUnderTwoNames else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
		if ZZFlags.debug {
			for body in 0..<Int32(payloadNameByVariant.count) {
				for (entry, index) in entries[Int(body)].compactMap({ entry in Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex).map { (entry, $0) } }) {
					for binding in nodeEdgeBindings(of: entry, inBodyOf: body) {
						FileHandle.standardError.write("ZZB \(body) -> \(cycleVariants[index]) \(binding.bindingName): \(binding.boundType.asSource) from \(binding.memberCall.parentName) run \(binding.formsRunAfter != nil) names \(payloadNameByVariant[Int(cycleVariants[index])])\n".data(using: .utf8)!)
					}
				}
			}
		}
		// ZZ throwaway (closer closure): each variant of a public mock's loop built two ways binds a wrapper that enters it
		// again, and takes the re-entries of the kinds (properties) its calls, and its callees' calls, try first.
		let usesReentries = isBuiltTwoWays && bindsHolesPayloads && (world.isMockWorld || ZZFlags.seams) && !ZZFlags.isOff
		// A kind is what a variant's function returns, and whether it is of the `@Sendable` family: a call of any property of
		// that type re-enters the function, as 2.4.6's nested functions close on the nearest function of the type.
		var zzSteps = [String: Int]()
		func reentryKindKey(of variant: VariantID) -> (key: ZZKindKey, wrapper: TypeDescription, label: String)? {
			guard usesReentries, cycleVariantIndex[Int(variant)] != nil else { return nil }
			let declaration = world.declaration(of: variant)
			guard let property = world.property(of: declaration), !world.scope(of: declaration).instantiable.dependencies.contains(where: { $0.source == .forwarded }) else { return nil }
			switch property.propertyType {
			case .lazilyInstantiated, .sendableLazilyInstantiated:
				return nil
			case .constant:
				guard !world.isErased(declaration), !property.typeDescription.isOptional else { return nil }
				return (ZZKindKey(isConstant: true, type: property.typeDescription, label: property.label), .simple(name: "Instantiator", generics: [property.typeDescription]), "\(property.label)Constant")
			case .instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator:
				return (ZZKindKey(isConstant: false, type: property.typeDescription, label: property.label), property.typeDescription, property.label)
			}
		}
		func reentryKind(of variant: VariantID) -> Property? {
			guard usesReentries, !kindIndexByVariant.isEmpty, kindIndexByVariant[Int(variant)] >= 0 else { return nil }
			return reentryKinds[kindIndexByVariant[Int(variant)]]
		}
		/// The kind a call of `entry` tries, where the property it builds can take the kind's wrapper.
		func reentryKind(ofCall entry: BodyEntry, into callee: VariantID) -> Property? {
			guard let kind = reentryKind(of: callee) else { return nil }
			let built: DeclarationID = switch entry {
			case let .place(placed): world.declaration(of: placed)
			case let .closer(closingOn: _, building: declaration): declaration
			}
			guard let property = world.property(of: built) else { return nil }
			let calleeIsConstant = world.property(of: world.declaration(of: callee))?.propertyType.isConstant ?? false
			if !property.propertyType.isConstant, !calleeIsConstant, property.typeDescription == kind.typeDescription {
				return kind
			}
			if property.propertyType.isConstant, calleeIsConstant, !world.isErased(built), kind.typeDescription == .simple(name: "Instantiator", generics: [property.typeDescription]) {
				return kind
			}
			return nil
		}
		var reentryKinds = [Property]()
		var reentryKindKeys = [ZZKindKey]()
		var zzLoop = [Int]()
		var zzKindLoop = [Int]()
		var kindIndexByVariant = [Int](repeating: -1, count: usesReentries ? world.variantCount : 0)
		var reentriesTakenByVariant = [[Property]](repeating: [], count: usesReentries ? world.variantCount : 0)
		// The kinds whose re-entry every route into a variant holds, as bits: the fold starts from every kind and only takes away.
		var certainByVariant = [[UInt64]]()
		var blockedKindsByVariant = [[UInt64]]()
		// ZZ throwaway: the labels a kind's type reads from above that a variant between declares: its re-entry is handed them
		// where it is used, as 2.4.6's nested functions take them.
		var labelsHandedByKind = [[Property]]()
		func reentryType(of kind: Property) -> TypeDescription {
			guard let index = reentryKinds.firstIndex(of: kind), index < labelsHandedByKind.count, !labelsHandedByKind[index].isEmpty else { return kind.typeDescription }
			return .closure(arguments: labelsHandedByKind[index].map(\.typeDescription), isAsync: false, doesThrow: false, returnType: kind.typeDescription)
		}
		func blocks(_ variant: VariantID, _ kind: Property) -> Bool {
			guard !blockedKindsByVariant.isEmpty, let index = reentryKinds.firstIndex(of: kind) else { return false }
			return blockedKindsByVariant[Int(variant)][index / 64] & (1 << UInt64(index % 64)) != 0
		}
		if usesReentries {
			for variant in 0..<Int32(world.variantCount) {
				guard let kind = reentryKindKey(of: variant) else { continue }
				if let index = reentryKindKeys.firstIndex(of: kind.key) {
					kindIndexByVariant[Int(variant)] = index
				} else {
					kindIndexByVariant[Int(variant)] = reentryKinds.count
					reentryKindKeys.append(kind.key)
					reentryKinds.append(Property(label: kind.label, typeDescription: kind.wrapper))
				}
			}
			// A variant entered by calls of more than one kind (a constant and a wrapper of its type) holds no kind of its own:
			// which kind it is depends on the call, as 2.4.6 writes a function for each.
			var entryKeyByVariant = [ZZKindKey?](repeating: nil, count: world.variantCount)
			// The labels the kind's own wrappers are built under, which its re-entry is itself.
			var ownLabelsByKind = [Set<String>](repeating: [], count: reentryKinds.count)
			for body in 0..<Int32(world.variantCount) {
				for entry in entries[Int(body)] {
					guard let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) else { continue }
					let callee = Int(cycleVariants[index])
					let built: DeclarationID = switch entry {
					case let .place(placed): world.declaration(of: placed)
					case let .closer(closingOn: _, building: declaration): declaration
					}
					guard let property = world.property(of: built) else { continue }
					if kindIndexByVariant[callee] >= 0 {
						ownLabelsByKind[kindIndexByVariant[callee]].insert(property.label)
					}
					let key = ZZKindKey(isConstant: property.propertyType.isConstant, type: property.typeDescription, label: property.label)
					if let existing = entryKeyByVariant[callee], existing != key {
						kindIndexByVariant[callee] = -1
					} else {
						entryKeyByVariant[callee] = key
					}
				}
			}
			let words = (reentryKinds.count + 63) / 64
			// A variant that declares a label a kind's type reads from above holds no re-entry of that kind: a call beneath it
			// reads its declaration, so it builds the kind again, as 2.4.6 closes no cycle past such a declaration.
			var kindReads = [Set<String>](repeating: [], count: reentryKinds.count)
			var requiredReads = kindReads
			for variant in 0..<Int32(world.variantCount) where kindIndexByVariant[Int(variant)] >= 0 {
				let declaration = world.declaration(of: variant)
				for read in world.reads(of: declaration).lazy.map({ world.read($0) }) {
					if case .value = read.channel {
						requiredReads[kindIndexByVariant[Int(variant)]].insert(world.text(ofLabel: read.label))
					}
				}
				kindReads[kindIndexByVariant[Int(variant)]].formUnion(world.reads(of: declaration).lazy.map { world.read($0) }.filter(\.channel.readsValueOfLabel).map { world.text(ofLabel: $0.label) }.filter { !Self.labelsDeclared(by: declaration, in: world).contains($0) })
			}
			blockedKindsByVariant = (0..<Int32(world.variantCount)).map { variant in
				var blocked = [UInt64](repeating: 0, count: words)
				guard cycleVariantIndex[Int(variant)] != nil else { return blocked }
				let declared = ZZFlags.blocks ? Set(Self.labelsDeclared(by: world.declaration(of: variant), in: world)) : []
				for index in reentryKinds.indices where index != kindIndexByVariant[Int(variant)] && !kindReads[index].subtracting([reentryKinds[index].label, String(reentryKinds[index].label.dropLast(reentryKinds[index].label.hasSuffix("Constant") ? 8 : 0))]).isDisjoint(with: declared) {
					blocked[index / 64] |= 1 << UInt64(index % 64)
				}
				// A @Sendable copy closes on no function outside it, as 2.4.6 starts a @Sendable copy's closing afresh.
				switch world.property(of: world.declaration(of: variant))?.propertyType {
				case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazilyInstantiated:
					for index in reentryKinds.indices where index != kindIndexByVariant[Int(variant)] && !(!reentryKindKeys[index].isConstant && reentryKindKeys[index].type.asSource.hasPrefix("Sendable")) {
						blocked[index / 64] |= 1 << UInt64(index % 64)
					}
				case .constant, .instantiator, .erasedInstantiator, .lazilyInstantiated, nil:
					break
				}
				return blocked
			}
			if !ZZFlags.blocks {
				labelsHandedByKind = try reentryKinds.indices.map { index in
					let ownLabel = String(reentryKinds[index].label.dropLast(reentryKinds[index].label.hasSuffix("Constant") ? 8 : 0))
					var handed = [String: TypeDescription]()
					for variant in 0..<Int32(world.variantCount) where cycleVariantIndex[Int(variant)] != nil && kindIndexByVariant[Int(variant)] != index {
						for dependency in world.scope(of: world.declaration(of: variant)).instantiable.dependencies where kindReads[index].contains(dependency.property.label) && dependency.property.label != ownLabel && !ownLabelsByKind[index].contains(dependency.property.label) {
							if case .received = dependency.source {
								continue
							}
							let type = dependency.property.typeDescription.unwrapped
							guard dependency.property.propertyType != .lazilyInstantiated, dependency.property.propertyType != .sendableLazilyInstantiated, handed[dependency.property.label] == nil || handed[dependency.property.label] == type else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
							handed[dependency.property.label] = type
						}
					}
					return handed.sorted { $0.key < $1.key }.map { Property(label: $0.key, typeDescription: requiredReads[index].contains($0.key) ? $0.value : .optional($0.value)) }
				}
			}
			if ZZFlags.debug {
				FileHandle.standardError.write("ZZH \(labelsHandedByKind.map { $0.map(\.asSource) })\n".data(using: .utf8)!)
				FileHandle.standardError.write("ZZK kinds=\(reentryKinds.map(\.label)) reads=\(kindReads) blocked=\(blockedKindsByVariant.map { $0.first ?? 0 })\n".data(using: .utf8)!)
			}
			var callersOf = [[VariantID]](repeating: [], count: world.variantCount)
			var calleesOf = [[VariantID]](repeating: [], count: world.variantCount)
			for body in 0..<Int32(world.variantCount) {
				for entry in entries[Int(body)] {
					guard let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) else { continue }
					calleesOf[Int(body)].append(cycleVariants[index])
					callersOf[Int(cycleVariants[index])].append(body)
				}
			}
			// The loops: the parts of the calls in which every function reaches every other, where the functions of one kind
			// count as one function, since a call of the kind may enter any of them.
			let vertexCount = world.variantCount + reentryKinds.count
			func vertex(_ variant: Int) -> Int {
				kindIndexByVariant[variant] >= 0 ? world.variantCount + kindIndexByVariant[variant] : variant
			}
			var successors = [[Int]](repeating: [], count: vertexCount)
			var predecessors = successors
			for body in 0..<world.variantCount {
				for callee in calleesOf[body] {
					successors[vertex(body)].append(vertex(Int(callee)))
					predecessors[vertex(Int(callee))].append(vertex(body))
				}
			}
			var finished = [Int]()
			var isSeen = [Bool](repeating: false, count: vertexCount)
			for start in 0..<vertexCount where !isSeen[start] {
				isSeen[start] = true
				var stack = [(start, 0)]
				while let (at, next) = stack.last {
					if next < successors[at].count {
						stack[stack.count - 1].1 += 1
						let to = successors[at][next]
						if !isSeen[to] {
							isSeen[to] = true
							stack.append((to, 0))
						}
					} else {
						finished.append(at)
						stack.removeLast()
					}
				}
			}
			var loopOf = [Int](repeating: -1, count: vertexCount)
			var loopCount = 0
			for start in finished.reversed() where loopOf[start] < 0 {
				loopOf[start] = loopCount
				var stack = [start]
				while let at = stack.popLast() {
					for to in predecessors[at] where loopOf[to] < 0 {
						loopOf[to] = loopCount
						stack.append(to)
					}
				}
				loopCount += 1
			}
			zzLoop = (0..<world.variantCount).map { loopOf[vertex($0)] }
			zzKindLoop = reentryKinds.indices.map { loopOf[world.variantCount + $0] }
			if !ZZFlags.noGroups {
				for variant in 0..<world.variantCount where cycleVariantIndex[variant] != nil {
					for index in reentryKinds.indices where loopOf[world.variantCount + index] != loopOf[vertex(variant)] {
						blockedKindsByVariant[variant][index / 64] |= 1 << UInt64(index % 64)
					}
				}
			}
			if ZZFlags.stat {
				var kindsOf = [Int: Int](), callsOf = [Int: Int](), functionsOf = [Int: Int]()
				for index in reentryKinds.indices {
					kindsOf[loopOf[world.variantCount + index], default: 0] += 1
				}
				for body in 0..<world.variantCount where cycleVariantIndex[body] != nil {
					functionsOf[loopOf[vertex(body)], default: 0] += 1
					for callee in calleesOf[body] where loopOf[vertex(Int(callee))] == loopOf[vertex(body)] {
						callsOf[loopOf[vertex(body)], default: 0] += 1
					}
				}
				let product = functionsOf.keys.reduce(0) { $0 + (callsOf[$1] ?? 0) * (kindsOf[$1] ?? 0) }
				FileHandle.standardError.write("ZZSTAT root=\(world.scope(of: world.declaration(of: world.rootVariant)).instantiable.concreteInstantiable.asSource) functions=\(functionsOf.values.reduce(0, +)) calls=\(callsOf.values.reduce(0, +)) kinds=\(reentryKinds.count) loops=\(functionsOf.count) largestKinds=\(kindsOf.values.max() ?? 0) callsTimesKinds=\(product)\n".data(using: .utf8)!)
			}
			do {
				let all = Set(reentryKinds.indices)
				let blocked = blockedKindsByVariant.map { bits in Set(all.filter { bits[$0 / 64] & (1 << UInt64($0 % 64)) != 0 }) }
				// Over the kinds of each function's own loop: it holds no other.
				let mine = (0..<world.variantCount).map { variant in Set(all.filter { zzKindLoop[$0] == zzLoop[variant] }) }
				var start = zip(blocked, mine).map { $0.intersection($1) }
				var out = [[ZZFold.Edge]](repeating: [], count: world.variantCount)
				for caller in 0..<world.variantCount {
					for callee in calleesOf[caller] {
						if cycleVariantIndex[caller] == nil || zzLoop[caller] != zzLoop[Int(callee)] {
							start[Int(callee)] = mine[Int(callee)]
						} else {
							out[caller].append(.init(to: Int(callee), stops: kindIndexByVariant[caller] >= 0 ? [kindIndexByVariant[caller]] : []))
						}
					}
				}
				let lacking = ZZFold.spread(start: start, gains: start.map { _ in [] }, never: start.map { _ in [] }, out: out, steps: &zzSteps["H", default: 0])
				certainByVariant = (0..<world.variantCount).map { variant in
					var bits = [UInt64](repeating: 0, count: words)
					guard cycleVariantIndex[variant] != nil else { return bits }
					for kind in mine[variant].subtracting(lacking[variant]) {
						bits[kind / 64] |= 1 << UInt64(kind % 64)
					}
					return bits
				}
			}
		}
		/// The re-entry's name: its kind's label, and the kind's position where another kind shares the label.
		func reentryName(of kind: Property) -> String {
			let sharing = reentryKinds.filter { $0.label == kind.label }
			guard sharing.count > 1 else { return ReservedName.reentryName(ofLabel: kind.label) }
			return "\(ReservedName.reentryName(ofLabel: kind.label))_\(kind.typeDescription.asIdentifier)"
		}
		// ZZ throwaway: the variant whose second function, which takes no payload, is being made.
		var twinBody: VariantID?
		var witnessesByVariant = [Set<Int>](repeating: [], count: usesReentries ? world.variantCount : 0)
		var certainByFunction = [ZZFunction: Set<Int>]()
		var possibleByFunction = [ZZFunction: Set<Int>]()
		var hasTwin = [Bool](repeating: false, count: usesReentries ? world.variantCount : 0)
		var zzTwins = [VariantID]()
		var twinIndexByVariant = [Int](repeating: -1, count: usesReentries ? world.variantCount : 0)
		var reentriesTakenByTwin = [[Property]](repeating: [], count: usesReentries ? world.variantCount : 0)
		var reachedFunctions = Set<ZZFunction>()
		// ZZ throwaway: of each re-entry a function takes, the kinds it is unneeded beside: each use of it is made only where
		// the function holds none of them.
		var unneededBeside = [ZZFunction: [Int: Set<Int>]]()
		var heldByFunction = [ZZFunction: Set<Int>]()
		var callTarget: (BodyEntry, VariantID, VariantID) -> ZZCallTarget = { _, _, _ in .payload }
		func holdsCertainly(_ kind: Property, inBodyOf variant: VariantID) -> Bool {
			guard usesReentries, cycleVariantIndex[Int(variant)] != nil, let index = reentryKinds.firstIndex(of: kind) else { return false }
			return reentryKind(of: variant) == kind || certainByVariant[Int(variant)][index / 64] & (1 << UInt64(index % 64)) != 0 || (certainByFunction[ZZFunction(variant: variant, isTwin: variant == twinBody)]?.contains(index) ?? false)
		}
		/// Whether a call of `callee` from `variant`'s body is the re-entry `variant` holds on every route.
		func isCertainCall(_ entry: BodyEntry, into callee: VariantID, inBodyOf variant: VariantID) -> Bool {
			guard let kind = reentryKind(ofCall: entry, into: callee) else { return false }
			return holdsCertainly(kind, inBodyOf: variant)
		}
		func isCertainCall(into callee: VariantID, inBodyOf variant: VariantID) -> Bool {
			guard let kind = reentryKind(of: callee) else { return false }
			return holdsCertainly(kind, inBodyOf: variant)
		}
		// ZZ throwaway: the function of `variant` that takes no payload, where the re-entries `witnesses` are held.
		func zzKinds(_ bits: [UInt64]) -> Set<Int> {
			Set(reentryKinds.indices.filter { bits[$0 / 64] & (1 << UInt64($0 % 64)) != 0 })
		}
		if usesReentries {
			let cyclic = (0..<Int32(world.variantCount)).filter { cycleVariantIndex[Int($0)] != nil }
			var calls = [[(callee: VariantID, kind: Int?)]](repeating: [], count: world.variantCount)
			var always = [Bool](repeating: false, count: world.variantCount)
			for variant in 0..<Int32(world.variantCount) {
				for entry in entries[Int(variant)] {
					guard let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) else { continue }
					let callee = cycleVariants[index]
					calls[Int(variant)].append((callee, reentryKind(ofCall: entry, into: callee).flatMap { reentryKinds.firstIndex(of: $0) }))
				}
			}
			func readsPayload(_ variant: VariantID, _ visited: inout Set<VariantID>) -> Bool {
				for entry in entries[Int(variant)] {
					if let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) {
						if cycleVariantIndex[Int(variant)] == nil, !nodeEdgeBindings(of: entry, inBodyOf: variant).isEmpty {
							return true
						}
						_ = index
					} else if case let .place(placed) = entry {
						if kinds[Int(world.declaration(of: placed))] == .seamHole {
							return true
						}
						if visited.insert(placed).inserted, readsPayload(placed, &visited) {
							return true
						}
					}
				}
				return false
			}
			var hasRawPayload = [Bool](repeating: false, count: world.variantCount)
			for variant in 0..<Int32(world.variantCount) {
				for entry in entries[Int(variant)] {
					guard let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex), !nodeEdgeBindings(of: entry, inBodyOf: variant).isEmpty else { continue }
					hasRawPayload[Int(cycleVariants[index])] = true
				}
			}
			let own = (0..<world.variantCount).map { kindIndexByVariant[$0] }
			let certain = certainByVariant.map(zzKinds)
			let blocked = blockedKindsByVariant.map(zzKinds)
			var implied = [Set<Int>?](repeating: nil, count: reentryKinds.count)
			for variant in 0..<Int32(world.variantCount) {
				for call in calls[Int(variant)] {
					guard let kind = call.kind else { continue }
					var held = cycleVariantIndex[Int(variant)] == nil ? [] : certain[Int(variant)].union(own[Int(variant)] >= 0 ? [own[Int(variant)]] : [])
					held.subtract(blocked[Int(call.callee)])
					held.insert(kind)
					implied[kind] = implied[kind]?.intersection(held) ?? held
				}
			}
			// A kind some function of the loop can't hold is never held because another is.
			let heldByAll = Set(reentryKinds.indices).subtracting(cyclic.reduce(into: Set<Int>()) { result, variant in result.formUnion(blocked[Int(variant)].filter { zzLoop[Int(variant)] == zzKindLoop[$0] }) })
			for kind in reentryKinds.indices {
				implied[kind]?.formIntersection(heldByAll.filter { zzKindLoop[$0] == zzKindLoop[kind] }.union([kind]))
			}
			// A function is entered afresh by a call that tries its kind only where the caller does not hold that kind, so
			// neither does the caller hold there any kind that is never held without it.
			let heldOnlyBeside = reentryKinds.indices.map { kind in Set(reentryKinds.indices.filter { $0 != kind && implied[$0]?.contains(kind) ?? false }) }
			func notHeld(whereEntering kind: Int?) -> Set<Int> {
				guard let kind, !ZZFlags.keepsUnheld else { return [] }
				return heldOnlyBeside[kind].union([kind])
			}
			var possible: [Set<Int>]
			do {
				var out = [[ZZFold.Edge]](repeating: [], count: world.variantCount)
				for variant in cyclic {
					out[Int(variant)] = calls[Int(variant)].map { .init(to: Int($0.callee), stops: blocked[Int($0.callee)].union(notHeld(whereEntering: $0.kind))) }
				}
				possible = ZZFold.spread(start: out.map { _ in [] }, gains: own.indices.map { cycleVariantIndex[$0] != nil && own[$0] >= 0 ? [own[$0]] : [] }, never: out.map { _ in [] }, out: out, steps: &zzSteps["P", default: 0])
			}
			var changed = true
			for variant in cyclic {
				var visited = Set<VariantID>()
				always[Int(variant)] = readsPayload(variant, &visited)
			}
			var callersByVariant = [[(caller: VariantID, kind: Int?)]](repeating: [], count: world.variantCount)
			for variant in cyclic {
				for call in calls[Int(variant)] {
					callersByVariant[Int(call.callee)].append((variant, call.kind))
				}
			}
			var bitWork = cyclic.filter { always[Int($0)] }
			while let callee = bitWork.popLast() {
				for (caller, kind) in callersByVariant[Int(callee)] {
					zzSteps["N", default: 0] += 1
					guard !always[Int(caller)], kind.map({ !possible[Int(caller)].contains($0) && own[Int(caller)] != $0 }) ?? true else { continue }
					always[Int(caller)] = true
					bitWork.append(caller)
				}
			}
			var leads = always
			bitWork = cyclic.filter { leads[Int($0)] }
			while let callee = bitWork.popLast() {
				for (caller, _) in callersByVariant[Int(callee)] {
					zzSteps["N", default: 0] += 1
					guard !leads[Int(caller)] else { continue }
					leads[Int(caller)] = true
					bitWork.append(caller)
				}
			}
			// Where a body has two ways to need no value, the second function takes one of them: each choice found to leave a route
			// on the other is turned in one second round, kept where fewer are left.
			var turned = Set<[Int]>()
			var bestTurned = Set<[Int]>()
			var bestLeft = Int.max
			var isLast = false
			var tried = Set<[Int]>()
			while true {
				var ambiguous = [[Int]]()
				witnessesByVariant = [Set<Int>](repeating: [], count: world.variantCount)
				certainByFunction = [:]
				possibleByFunction = [:]
				// A call whose type's way to need no value takes a kind never held without the call's own takes its own: known from
				// the first answer, and used in the second.
				var switched = turned
				let all = Set(reentryKinds.indices)
				for pass in 0..<ZZFlags.witnessPasses {
					var start = [Set<Int>](repeating: [], count: world.variantCount)
					var out = [[ZZFold.Edge]](repeating: [], count: world.variantCount)
					var asked = [(call: [Int], callee: Int)]()
					for variant in cyclic where !always[Int(variant)] {
						for call in calls[Int(variant)] where leads[Int(call.callee)] {
							guard call.kind == nil || call.kind != own[Int(variant)] else { continue }
							if let kind = call.kind, always[Int(call.callee)] || certain[Int(variant)].contains(kind) || switched.contains([Int(variant), kind]) {
								start[Int(variant)].insert(kind)
							} else {
								out[Int(call.callee)].append(.init(to: Int(variant), stops: Set([own[Int(variant)]] + (call.kind.map { [$0] } ?? []))))
							}
							if let kind = call.kind, !always[Int(call.callee)], !certain[Int(variant)].contains(kind) {
								asked.append(([Int(variant), kind], Int(call.callee)))
							}
						}
					}
					witnessesByVariant = ZZFold.spread(start: start, gains: start.map { _ in [] }, never: always.map { $0 ? all : [] }, out: out, steps: &zzSteps["W", default: 0])
					var next = turned
					for (call, callee) in asked {
						zzSteps["W", default: 0] += 1
						let rest = witnessesByVariant[callee].subtracting([own[call[0]], call[1]]).subtracting(certain[call[0]])
						if !rest.isDisjoint(with: heldOnlyBeside[call[1]]) {
							next.insert(call)
						}
					}
					guard next != switched else { break }
					if ZZFlags.stat, pass + 1 == ZZFlags.witnessPasses {
						FileHandle.standardError.write("ZZWOPEN\n".data(using: .utf8)!)
					}
					switched = next
				}
				for variant in cyclic {
					hasTwin[Int(variant)] = !always[Int(variant)] && hasRawPayload[Int(variant)] && witnessesByVariant[Int(variant)].isDisjoint(with: blocked[Int(variant)]) && witnessesByVariant[Int(variant)].isSubset(of: possible[Int(variant)].union(certain[Int(variant)]))
				}
				func target(_ call: (callee: VariantID, kind: Int?), from variant: VariantID, asTwin: Bool) -> ZZCallTarget {
					var held = Set<Int>()
					var mayHold = Set<Int>()
					if cycleVariantIndex[Int(variant)] != nil {
						let function = ZZFunction(variant: variant, isTwin: asTwin)
						held = certainByFunction[function] ?? certain[Int(variant)]
						if own[Int(variant)] >= 0 {
							held.insert(own[Int(variant)])
						}
						if asTwin {
							held.formUnion(witnessesByVariant[Int(variant)])
						}
						mayHold = (possibleByFunction[function] ?? possible[Int(variant)]).union(held)
					}
					if let kind = call.kind, held.contains(kind) {
						return .certain
					}
					guard hasTwin[Int(call.callee)] else { return .payload }
					let needed = witnessesByVariant[Int(call.callee)].subtracting(call.kind.map { [$0] } ?? [])
					return if needed.isSubset(of: held) {
						.twin
					} else if needed.isSubset(of: mayHold) {
						.either(needed.subtracting(held).sorted())
					} else {
						.payload
					}
				}
				changed = true
				while changed {
					changed = false
					for variant in cyclic where hasTwin[Int(variant)] && calls[Int(variant)].contains(where: { call in
						guard hasRawPayload[Int(call.callee)] else { return false }
						switch target(call, from: variant, asTwin: true) { case .certain, .twin: return false; case .payload, .either: return true }
					}) {
						hasTwin[Int(variant)] = false
						changed = true
					}
				}
				// Which functions a call reaches, and the re-entries each takes: what a function's callers hold certainly, or may
				// hold, is folded over the functions the last round's calls reach, so each round only takes calls away.
				var reached = Set<ZZFunction>()
				var callersOfFunction = [ZZFunction: Set<ZZFunction>]()
				var callersTryingNoKind = [ZZFunction: Set<ZZFunction>]()
				func functionsCalled(by function: ZZFunction) -> [(call: (callee: VariantID, kind: Int?), target: ZZCallTarget, functions: [ZZFunction])] {
					calls[Int(function.variant)].map { call in
						let target = target(call, from: function.variant, asTwin: function.isTwin)
						let functions: [ZZFunction] = switch target {
						case .certain: []
						case .twin: [ZZFunction(variant: call.callee, isTwin: true)]
						case .either: [ZZFunction(variant: call.callee, isTwin: true), ZZFunction(variant: call.callee, isTwin: false)]
						case .payload: [ZZFunction(variant: call.callee, isTwin: false)]
						}
						return (call, target, functions)
					}
				}
				if ZZFlags.once {
					// What a function's callers hold certainly, or may hold, and the functions a call reaches, at once: from the bodies
					// outside the loops, each function is told the kinds it may lack and the kinds it may hold, each once.
					let none = [Set<Int>](repeating: [], count: 2 * world.variantCount)
					func id(_ function: ZZFunction) -> Int {
						2 * Int(function.variant) + (function.isTwin ? 1 : 0)
					}
					func isOnLoop(_ function: ZZFunction) -> Bool {
						cycleVariantIndex[Int(function.variant)] != nil
					}
					let mineOf = (0..<world.variantCount).map { variant in Set(reentryKinds.indices.filter { zzKindLoop[$0] == zzLoop[variant] }) }
					var lack = none, may = none, waiting = none, newLack = none, newMay = none
					var entered = [ZZFunction: Set<ZZEntry>]()
					var isReached = Set<ZZFunction>()
					var work = [ZZFunction]()
					var isInWork = Set<ZZFunction>()
					func push(_ function: ZZFunction) {
						if isInWork.insert(function).inserted {
							work.append(function)
						}
					}
					func addLack(_ kinds: Set<Int>, to function: ZZFunction) {
						let index = id(function)
						let witnesses = witnessesByVariant[Int(function.variant)]
						let new = kinds.subtracting(function.isTwin ? witnesses : []).subtracting(lack[index])
						guard !new.isEmpty else { return }
						lack[index].formUnion(new)
						newLack[index].formUnion(new)
						push(function)
						if !function.isTwin, hasTwin[Int(function.variant)], !waiting[index].isEmpty, witnesses.intersection(lack[index]).count > 1 {
							let released = waiting[index]
							waiting[index] = []
							may[index].formUnion(released)
							newMay[index].formUnion(released)
						}
					}
					func addMay(_ kinds: Set<Int>, to function: ZZFunction) {
						let index = id(function)
						var new = kinds.subtracting(may[index])
						let witnesses = witnessesByVariant[Int(function.variant)]
						if !function.isTwin, hasTwin[Int(function.variant)], witnesses.intersection(lack[index]).count < 2 {
							let open = witnesses.intersection(lack[index])
							waiting[index].formUnion(new.intersection(open))
							new.subtract(open)
						}
						guard !new.isEmpty else { return }
						may[index].formUnion(new)
						newMay[index].formUnion(new)
						push(function)
					}
					func reach(_ function: ZZFunction) {
						guard isReached.insert(function).inserted else { return }
						push(function)
						guard isOnLoop(function) else { return }
						let variant = Int(function.variant)
						addLack(blocked[variant].intersection(mineOf[variant]), to: function)
						if function.isTwin {
							addMay(witnessesByVariant[variant], to: function)
						}
					}
					for variant in (0..<Int32(world.variantCount)).reversed() where cycleVariantIndex[Int(variant)] == nil {
						reach(ZZFunction(variant: variant, isTwin: false))
					}
					while !work.isEmpty {
						let function = ZZFlags.order == 0 ? work.removeLast() : ZZFlags.order == 1 ? work.removeFirst() : work.remove(at: (work.count * 7 + ZZFlags.order * 31) % work.count)
						isInWork.remove(function)
						let index = id(function), variant = Int(function.variant)
						let movedLack = newLack[index], movedMay = newMay[index]
						newLack[index] = []
						newMay[index] = []
						if isOnLoop(function) {
							certainByFunction[function] = mineOf[variant].subtracting(lack[index])
							possibleByFunction[function] = may[index].union(certainByFunction[function] ?? [])
						}
						for (at, call) in functionsCalled(by: function).enumerated() {
							zzSteps["HP", default: 0] += max(movedLack.count + movedMay.count, 1)
							let known = entered[function] ?? []
							for called in call.functions {
								entered[function, default: []].insert(ZZEntry(call: at, function: called))
							}
							for entry in entered[function] ?? [] where entry.call == at {
								let called = entry.function, isNew = !known.contains(entry)
								reach(called)
								if !isOnLoop(function) || zzLoop[variant] != zzLoop[Int(called.variant)] {
									if isNew {
										addLack(mineOf[Int(called.variant)], to: called)
									}
									continue
								}
								let ownKinds: Set<Int> = own[variant] >= 0 ? [own[variant]] : []
								addLack((isNew ? lack[index] : movedLack).subtracting(ownKinds), to: called)
								let kind = own[Int(called.variant)] >= 0 && call.call.kind != nil ? own[Int(called.variant)] : nil
								addMay((isNew ? may[index].union(ownKinds) : movedMay).subtracting(blocked[Int(called.variant)]).subtracting(notHeld(whereEntering: kind)), to: called)
							}
						}
					}
					reached = Set((0..<Int32(world.variantCount)).filter { cycleVariantIndex[Int($0)] == nil }.map { ZZFunction(variant: $0, isTwin: false) })
					var left = Array(reached)
					while let function = left.popLast() {
						for call in functionsCalled(by: function) {
							zzSteps["read", default: 0] += 1
							for called in call.functions {
								callersOfFunction[called, default: []].insert(function)
								if reached.insert(called).inserted {
									left.append(called)
								}
							}
						}
					}
				}
				for round in 0..<(ZZFlags.once ? 0 : ZZFlags.rounds) {
					reached = Set((0..<Int32(world.variantCount)).filter { cycleVariantIndex[Int($0)] == nil }.map { ZZFunction(variant: $0, isTwin: false) })
					var functionWork = reached.sorted { $0.variant < $1.variant }
					callersOfFunction = [:]
					callersTryingNoKind = [:]
					var calledByFunction = [ZZFunction: [ZZFunction]]()
					while let function = functionWork.popLast() {
						for call in functionsCalled(by: function) {
							for called in call.functions {
								callersOfFunction[called, default: []].insert(function)
								if call.call.kind == nil {
									callersTryingNoKind[called, default: []].insert(function)
								}
								calledByFunction[function, default: []].append(called)
								if reached.insert(called).inserted {
									functionWork.append(called)
								}
							}
						}
					}
					let functions = reached.filter { cycleVariantIndex[Int($0.variant)] != nil }.sorted { ($0.variant, $0.isTwin ? 1 : 0) < ($1.variant, $1.isTwin ? 1 : 0) }
					func withOwn(_ kinds: Set<Int>, _ function: ZZFunction) -> Set<Int> {
						own[Int(function.variant)] >= 0 ? kinds.union([own[Int(function.variant)]]) : kinds
					}
					let all = Set(reentryKinds.indices)
					let count = 2 * world.variantCount
					func id(_ function: ZZFunction) -> Int {
						2 * Int(function.variant) + (function.isTwin ? 1 : 0)
					}
					func isOwnLoop(_ function: ZZFunction) -> Bool {
						cycleVariantIndex[Int(function.variant)] != nil
					}
					let none = [Set<Int>](repeating: [], count: count)
					var start = none, never = none, out = [[ZZFold.Edge]](repeating: [], count: count)
					func mine(_ function: ZZFunction) -> Set<Int> {
						all.filter { zzKindLoop[$0] == zzLoop[Int(function.variant)] }
					}
					for function in functions {
						start[id(function)] = blocked[Int(function.variant)].intersection(mine(function))
						if function.isTwin {
							never[id(function)] = witnessesByVariant[Int(function.variant)]
						}
						for caller in callersOfFunction[function, default: []] {
							zzSteps["read", default: 0] += 1
							if isOwnLoop(caller), zzLoop[Int(caller.variant)] == zzLoop[Int(function.variant)] {
								out[id(caller)].append(.init(to: id(function), stops: own[Int(caller.variant)] >= 0 ? [own[Int(caller.variant)]] : []))
							} else {
								start[id(function)] = mine(function)
							}
						}
						start[id(function)].subtract(never[id(function)])
					}
					let lacking = ZZFold.spread(start: start, gains: none, never: never, out: out, steps: &zzSteps["H", default: 0])
					let certainNow = [ZZFunction: Set<Int>](uniqueKeysWithValues: functions.map { ($0, mine($0).subtracting(lacking[id($0)])) })
					start = none
					never = none
					out = [[ZZFold.Edge]](repeating: [], count: count)
					var gains = none
					for function in functions {
						gains[id(function)] = withOwn(certainNow[function] ?? [], function)
						if function.isTwin {
							start[id(function)] = witnessesByVariant[Int(function.variant)]
						} else if hasTwin[Int(function.variant)] {
							// The function that takes the payload is called only where some witness is not held: where one is all there
							// is, it is never held there.
							let open = witnessesByVariant[Int(function.variant)].subtracting(certainNow[function] ?? [])
							if open.count == 1 {
								never[id(function)] = open
							}
						}
						for caller in callersOfFunction[function, default: []] where isOwnLoop(caller) {
							let kind = own[Int(function.variant)] >= 0 && !(callersTryingNoKind[function]?.contains(caller) ?? false) ? own[Int(function.variant)] : nil
							out[id(caller)].append(.init(to: id(function), stops: blocked[Int(function.variant)].union(notHeld(whereEntering: kind))))
						}
					}
					let held = ZZFold.spread(start: start, gains: gains, never: never, out: out, steps: &zzSteps["P", default: 0])
					let possibleNow = [ZZFunction: Set<Int>](uniqueKeysWithValues: functions.map { ($0, held[id($0)]) })
					let isSettled = certainNow == certainByFunction && possibleNow == possibleByFunction
					certainByFunction = certainNow
					possibleByFunction = possibleNow
					if ZZFlags.stat, isSettled {
						FileHandle.standardError.write("ZZROUNDS \(round + 1)\n".data(using: .utf8)!)
					}
					guard !isSettled else { break }
				}
				reachedFunctions = reached
				// What each function holds on every route on which it holds `kind`.
				let cyclicFunctions = reached.filter { cycleVariantIndex[Int($0.variant)] != nil }.sorted { ($0.variant, $0.isTwin ? 1 : 0) < ($1.variant, $1.isTwin ? 1 : 0) }
				var heldWithKind = [Int: [ZZFunction: Set<Int>]]()
				var zzTrees = [VariantID: [Int: Int]]()
				let zzBlockedSomewhere = cyclic.reduce(into: Set<Int>()) { result, variant in result.formUnion(blocked[Int(variant)].filter { zzLoop[Int(variant)] == zzKindLoop[$0] }) }
				func heldWherever(_ kind: Int, isHeldBy function: ZZFunction) -> Set<Int> {
					if ZZFlags.dominators {
						let sink = 2 * world.variantCount
						func vertex(_ function: ZZFunction) -> Int {
							own[Int(function.variant)] >= 0 ? sink + 1 + own[Int(function.variant)] : 2 * Int(function.variant) + (function.isTwin ? 1 : 0)
						}
						if zzTrees[function.variant] == nil {
							var edges = [(from: Int, to: Int)]()
							for each in cyclicFunctions {
								for caller in callersOfFunction[each, default: []] where cycleVariantIndex[Int(caller.variant)] != nil {
									zzSteps["K", default: 0] += 1
									edges.append((vertex(each), vertex(caller)))
								}
							}
							zzTrees[function.variant] = ZZFold.dominators(root: vertex(function), edges: edges, steps: &zzSteps["K", default: 0])
						}
						let above = zzTrees[function.variant] ?? [:]
						var held = implied[kind] ?? []
						var at = above[sink + 1 + kind] ?? vertex(function)
						while at != vertex(function) {
							zzSteps["climb", default: 0] += 1
							if at > sink, !zzBlockedSomewhere.contains(at - sink - 1) {
								held.insert(at - sink - 1)
							}
							at = above[at] ?? vertex(function)
						}
						return held
					}
					if let known = heldWithKind[kind] {
						return known[function] ?? []
					}
					let all = Set(reentryKinds.indices)
					var start = [Set<Int>](repeating: [], count: 2 * world.variantCount)
					var never = start, out = [[ZZFold.Edge]](repeating: [], count: 2 * world.variantCount)
					func id(_ function: ZZFunction) -> Int {
						2 * Int(function.variant) + (function.isTwin ? 1 : 0)
					}
					for each in cyclicFunctions where own[Int(each.variant)] != kind {
						never[id(each)] = certainByFunction[each] ?? []
						for caller in callersOfFunction[each, default: []] where cycleVariantIndex[Int(caller.variant)] != nil {
							zzSteps["K", default: 0] += 1
							if own[Int(caller.variant)] == kind {
								start[id(each)].formUnion(all.subtracting(certainByFunction[caller] ?? []).subtracting([kind]).union(blocked[Int(each.variant)]))
							} else if (possibleByFunction[caller] ?? []).contains(kind) || (certainByFunction[caller] ?? []).contains(kind) {
								start[id(each)].formUnion(blocked[Int(each.variant)])
								out[id(caller)].append(.init(to: id(each), stops: own[Int(caller.variant)] >= 0 ? [own[Int(caller.variant)]] : []))
							}
						}
						start[id(each)].subtract(never[id(each)])
					}
					let lacking = ZZFold.spread(start: start, gains: start.map { _ in [] }, never: never, out: out, steps: &zzSteps["K", default: 0])
					let held = [ZZFunction: Set<Int>](uniqueKeysWithValues: cyclicFunctions.map { ($0, all.subtracting(lacking[id($0)])) })
					heldWithKind[kind] = held
					return held[function] ?? []
				}
				// A value is made though nothing reads it where a body holds another set of re-entries that makes it unnecessary than
				// the one its type's second function takes: such a mock is refused.
				for variant in cyclic where hasTwin[Int(variant)] && reached.contains(ZZFunction(variant: variant, isTwin: false)) {
					let main = ZZFunction(variant: variant, isTwin: false)
					let witnesses = witnessesByVariant[Int(variant)]
					let alwaysHeld = certainByFunction[main] ?? []
					let mayHold = (possibleByFunction[main] ?? []).union(alwaysHeld)
					let relevant = calls[Int(variant)].filter { leads[Int($0.callee)] && $0.kind != own[Int(variant)] }
					/// The kinds each call but `skipped` needs held, where its type's second function takes the kind itself.
					for (index, call) in relevant.enumerated() where !always[Int(call.callee)] {
						guard let kind = call.kind, !alwaysHeld.contains(kind) else { continue }
						let beneath = witnessesByVariant[Int(call.callee)].subtracting([kind, own[Int(variant)]])
						// The way to need no value the second function does not take.
						let other: Set<Int> = witnesses.contains(kind) ? beneath : [kind]
						let others = relevant.enumerated().filter { $0.offset != index }.map(\.element)
						let forced = Set(others.compactMap { each in each.kind.flatMap { always[Int(each.callee)] && witnesses.contains($0) ? $0 : nil } })
						guard other.union(forced).isSubset(of: mayHold) else { continue }
						var held = other.union(forced).union(alwaysHeld)
						// What the function holds on every route it holds already, whatever else it is asked beside.
						for each in other.union(forced).subtracting(alwaysHeld) {
							held.formUnion(heldWherever(each, isHeldBy: main))
						}
						guard !witnesses.isSubset(of: held) else { continue }
						ambiguous.append([Int(variant), kind])
					}
				}
				if ambiguous.count < bestLeft {
					bestLeft = ambiguous.count
					bestTurned = turned
				}
				if !isLast, !ambiguous.isEmpty {
					if tried.isEmpty {
						tried.formUnion(ambiguous)
						turned = Set(ambiguous)
						continue
					}
					isLast = true
					if turned != bestTurned {
						turned = bestTurned
						continue
					}
				}
				if !ambiguous.isEmpty, ZZFlags.debug {
					FileHandle.standardError.write("ZZA ambiguous \(ambiguous) turned \(turned)\n".data(using: .utf8)!)
				}
				if !ambiguous.isEmpty, ZZFlags.refusesAmbiguous {
					throw NodeRecordRefusal.cycleMemberBuiltTwoWays
				}
				for function in reached where cycleVariantIndex[Int(function.variant)] != nil {
					heldByFunction[function] = (certainByFunction[function] ?? []).union(own[Int(function.variant)] >= 0 ? [own[Int(function.variant)]] : []).union(function.isTwin ? witnessesByVariant[Int(function.variant)] : [])
				}
				var takenByFunction = [ZZFunction: Set<Int>]()
				for passIndex in 0..<2 {
					takenByFunction = [:]
					do {
						func id(_ function: ZZFunction) -> Int {
							2 * Int(function.variant) + (function.isTwin ? 1 : 0)
						}
						var start = [Set<Int>](repeating: [], count: 2 * world.variantCount)
						var never = start, gains = start, out = [[ZZFold.Edge]](repeating: [], count: 2 * world.variantCount)
						let functions = reached.filter { cycleVariantIndex[Int($0.variant)] != nil }
						for function in functions {
							let variant = Int(function.variant)
							never[id(function)] = all.subtracting((possibleByFunction[function] ?? []).union(certainByFunction[function] ?? [])).union(blocked[variant]).union([own[variant]])
							if function.isTwin {
								gains[id(function)] = witnessesByVariant[variant]
							}
							for call in functionsCalled(by: function) {
								zzSteps["read", default: 0] += 1
								if let kind = call.call.kind {
									start[id(function)].insert(kind)
								}
								for called in call.functions {
									let held = heldByFunction[function] ?? []
									let unread = (unneededBeside[called] ?? [:]).filter { !$0.value.isDisjoint(with: held) }.keys
									out[id(called)].append(.init(to: id(function), stops: Set(unread).union(call.call.kind.map { [$0] } ?? []).union([own[Int(called.variant)]])))
								}
							}
							start[id(function)].subtract(never[id(function)])
						}
						let taken = ZZFold.spread(start: start, gains: gains, never: never, out: out, steps: &zzSteps["T", default: 0])
						for function in functions {
							takenByFunction[function] = taken[id(function)]
						}
					}
					guard passIndex == 0, ZZFlags.unneeded else { break }
					let functions = reached.filter { cycleVariantIndex[Int($0.variant)] != nil }.sorted { ($0.variant, $0.isTwin ? 1 : 0) < ($1.variant, $1.isTwin ? 1 : 0) }
					for function in functions {
						unneededBeside[function] = Dictionary(uniqueKeysWithValues: (takenByFunction[function] ?? []).map { ($0, ZZFlags.besidePasses > 0 ? [] : all) })
					}
					if ZZFlags.dominators {
						let blockedSomewhere = cyclic.reduce(into: Set<Int>()) { result, variant in result.formUnion(blocked[Int(variant)].filter { zzLoop[Int(variant)] == zzKindLoop[$0] }) }
						func id(_ function: ZZFunction) -> Int {
							2 * Int(function.variant) + (function.isTwin ? 1 : 0)
						}
						let called = functions.map { ($0, functionsCalled(by: $0)) }
						var known: [ZZFunction: [Int: Set<Int>]]?
						// The kinds a re-entry is unneeded beside are the one nearest its use, and those that one is unneeded beside: so
						// each is known from another's answer, unless that one has a use elsewhere.
						var farthest = [ZZFunction: [Int: (kind: Int, length: Int)]]()
						func steps(of kind: Int, in function: ZZFunction) -> Int {
							guard let (last, count) = farthest[function]?[kind], count > 0 else { return 1 }
							let rest = last == -1 ? nil : farthest[function]?[last]?.length
							return rest == count - 1 ? 1 : count
						}
						for _ in 0..<2 {
							// By kind, what is used or called beneath: from a use to the function that makes it, through the kind it is
							// made only without.
							let sink = 2 * world.variantCount
							var edges = [[(from: Int, to: Int)]](repeating: [], count: reentryKinds.count)
							func use(_ kind: Int, from: Int, in function: ZZFunction, beside other: Int?) {
								zzSteps["U", default: 0] += 1
								if let other {
									edges[kind].append((from, sink + 1 + other))
									edges[kind].append((sink + 1 + other, id(function)))
								} else {
									edges[kind].append((from, id(function)))
								}
							}
							for (function, calls) in called {
								let taken = takenByFunction[function] ?? []
								let held = heldByFunction[function] ?? []
								for kind in taken where held.contains(kind) {
									use(kind, from: sink, in: function, beside: nil)
								}
								for call in calls {
									let guardKind = call.call.kind.flatMap { taken.contains($0) ? $0 : nil }
									if let guardKind {
										use(guardKind, from: sink, in: function, beside: nil)
									}
									if case let .either(kinds) = call.target {
										for kind in kinds where taken.contains(kind) {
											use(kind, from: sink, in: function, beside: guardKind)
										}
									}
									for called in call.functions {
										for kind in taken where kind != call.call.kind && kind != own[Int(called.variant)] {
											if called.isTwin, witnessesByVariant[Int(called.variant)].contains(kind) {
												use(kind, from: sink, in: function, beside: guardKind)
											} else if takenByFunction[called]?.contains(kind) ?? false {
												if known != nil {
													zzSteps["path", default: 0] += steps(of: kind, in: called)
												}
												guard known?[called]?[kind]?.isDisjoint(with: held) ?? true else { continue }
												use(kind, from: id(called), in: function, beside: guardKind)
											}
										}
									}
								}
							}
							var next = [ZZFunction: [Int: Set<Int>]]()
							for kind in reentryKinds.indices where !edges[kind].isEmpty || true {
								let above = ZZFold.dominators(root: sink, edges: edges[kind], steps: &zzSteps["U", default: 0])
								var known = [sink: (kind: -1, length: 0)]
								for function in functions where above[id(function)] != nil {
									var open = [Int](), at = id(function)
									while known[at] == nil {
										open.append(at)
										at = above[at] ?? sink
									}
									for each in open.reversed() {
										zzSteps["path", default: 0] += 1
										let up = known[above[each] ?? sink] ?? (-1, 0)
										let isKind = each > sink && !blockedSomewhere.contains(each - sink - 1)
										known[each] = isKind ? (up.length == 0 ? each - sink - 1 : up.kind, up.length + 1) : up
									}
									farthest[function, default: [:]][kind] = known[id(function)]
								}
								for function in functions where takenByFunction[function]?.contains(kind) ?? false {
									guard var at = above[id(function)] else {
										next[function, default: [:]][kind] = all
										continue
									}
									var beside = Set<Int>()
									while at != sink {
										if at > sink, !blockedSomewhere.contains(at - sink - 1) {
											beside.insert(at - sink - 1)
										}
										at = above[at] ?? sink
									}
									next[function, default: [:]][kind] = beside
								}
							}
							known = next
						}
						unneededBeside = known ?? [:]
						if ZZFlags.stat {
							// What the conditions come to in the text: every name, or each path named once in a function.
							var names = 0, arguments = 0
							var named = 0
							for (function, calls) in called {
								let held = heldByFunction[function] ?? []
								for call in calls {
									for called in call.functions {
										for kind in takenByFunction[called] ?? [] {
											arguments += 1
											guard let beside = known?[called]?[kind], beside != all, beside.isDisjoint(with: held), !beside.isEmpty else { continue }
											names += beside.count
											named += steps(of: kind, in: called)
										}
									}
								}
							}
							FileHandle.standardError.write("ZZTEXT arguments=\(arguments) names=\(names) named=\(named)\n".data(using: .utf8)!)
						}
						continue
					}
					var changes = true
					var besidePass = 0
					while changes, ZZFlags.besidePasses == 0 || besidePass < ZZFlags.besidePasses {
						changes = false
						besidePass += 1
						var nextBeside = unneededBeside
						for function in functions {
							let taken = takenByFunction[function] ?? []
							let held = heldByFunction[function] ?? []
							var beside = Dictionary(uniqueKeysWithValues: taken.map { ($0, held.contains($0) ? [] : all) })
							for call in functionsCalled(by: function) {
								let guardKind = call.call.kind.flatMap { taken.contains($0) ? $0 : nil }
								if let guardKind {
									beside[guardKind] = []
								}
								if case let .either(kinds) = call.target {
									for kind in kinds where beside[kind] != nil {
										beside[kind]?.formIntersection(guardKind.map { [$0] } ?? [])
									}
								}
								for called in call.functions {
									for kind in taken where kind != call.call.kind && kind != own[Int(called.variant)] {
										let isWitness = called.isTwin && witnessesByVariant[Int(called.variant)].contains(kind)
										zzSteps["U", default: 0] += 1
										guard isWitness || (takenByFunction[called]?.contains(kind) ?? false) else { continue }
										var beneath = isWitness ? [] : unneededBeside[called]?[kind] ?? []
										guard beneath.isDisjoint(with: held) else { continue }
										beneath.formIntersection(taken)
										beside[kind]?.formIntersection(beneath.union(guardKind.map { [$0] } ?? []))
									}
								}
							}
							if beside != unneededBeside[function] {
								if ZZFlags.besidePasses > 0 {
									nextBeside[function] = beside
								} else {
									unneededBeside[function] = beside
								}
								changes = true
							}
						}
						if ZZFlags.besidePasses > 0 {
							unneededBeside = nextBeside
						}
					}
				}
				if ZZFlags.loopKeys {
					func name(_ representative: VariantID) -> String {
						let index = cycleVariantIndex[Int(representative)]
						return (0..<Int32(world.variantCount)).filter { $0 == representative || (index != nil && cycleVariantIndex[Int($0)] == index) }.map { variant in
							let declaration = world.declaration(of: variant)
							return "\(world.scope(of: declaration).instantiable.concreteInstantiable.asSource):\(world.property(of: declaration)?.asSource ?? "root")[\(world.family(of: variant))\(world.keys(of: variant).map { "\(world.answer($0).form)" })]"
						}.sorted().joined(separator: "&")
					}
					func names(_ kinds: Set<Int>) -> String {
						kinds.map { "\(reentryKinds[$0].asSource)" }.sorted().joined(separator: "+")
					}
					for loop in Set(cyclic.map { zzLoop[Int($0)] }).sorted() {
						let members = cyclic.filter { zzLoop[Int($0)] == loop && cycleVariantIndex[Int($0)].map { cycleVariants[$0] } == $0 }
						var entered = [(callee: VariantID, text: String)]()
						var enteredMembers = Set<VariantID>()
						for body in 0..<Int32(world.variantCount) where cycleVariantIndex[Int(body)] == nil || zzLoop[Int(body)] != loop {
							for call in calls[Int(body)] where zzLoop[Int(call.callee)] == loop && cycleVariantIndex[Int(call.callee)] != nil {
								let bringsValue = entries[Int(body)].contains { entry in Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex).map { cycleVariants[$0] == call.callee } ?? false && !nodeEdgeBindings(of: entry, inBodyOf: body).isEmpty }
								enteredMembers.insert(call.callee)
								entered.append((call.callee, "\(call.kind.map { reentryKinds[$0].label } ?? "-")/\(bringsValue)"))
							}
						}
						// The loop as written: its functions numbered as a walk from the entered ones reaches them, with each one's calls.
						var number = [VariantID: Int]()
						var walked = enteredMembers.sorted { (name($0), $0) < (name($1), $1) }
						for member in walked {
							number[member] = number.count
						}
						var at = 0
						while at < walked.count {
							for call in calls[Int(walked[at])] where zzLoop[Int(call.callee)] == loop && number[call.callee] == nil {
								number[call.callee] = number.count
								walked.append(call.callee)
							}
							at += 1
						}
						let key = walked.map { member in
							let bodyCalls = calls[Int(member)].filter { zzLoop[Int($0.callee)] == loop }.map { "\(number[$0.callee] ?? -1)/\($0.kind.map { reentryKinds[$0].label } ?? "-")" }
							return "\(name(member)){always=\(always[Int(member)]) value=\(hasRawPayload[Int(member)]) \(bodyCalls.joined(separator: ","))}"
						}.joined(separator: ";") + " <= " + Set(entered.map { "\(number[$0.callee] ?? -1)/\($0.text)" }).sorted().joined(separator: ",")
						let value = members.flatMap { member in
							[false, true].map { isTwin in
								let function = ZZFunction(variant: member, isTwin: isTwin)
								return "\(number[member] ?? -1) \(name(member))\(isTwin ? "'" : "") reached=\(reached.contains(function)) taken=\(names(takenByFunction[function] ?? [])) held=\(names(heldByFunction[function] ?? [])) witnesses=\(isTwin ? names(witnessesByVariant[Int(member)]) : "") beside=\((unneededBeside[function] ?? [:]).map { "\(names([$0.key])):\(names($0.value.intersection(takenByFunction[function] ?? [])))" }.filter { !$0.hasSuffix(":") }.sorted())"
							}
						}.sorted().joined(separator: " | ")
						let root = world.scope(of: world.declaration(of: world.rootVariant)).instantiable.concreteInstantiable.asSource
						FileHandle.standardError.write("ZZLOOP\t\(root)\t\(key)\t\(value)\n".data(using: .utf8)!)
					}
				}
				if ZZFlags.stat {
					FileHandle.standardError.write("ZZSTEPS \(zzSteps.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")) total=\(zzSteps.values.reduce(0, +))\n".data(using: .utf8)!)
					FileHandle.standardError.write("ZZOWN \((0..<world.variantCount).reduce(0) { $0 + (cycleVariantIndex[$1] == nil ? calls[$1].count : 0) })\n".data(using: .utf8)!)
					FileHandle.standardError.write("ZZASKED \(zzTrees.count) trees of \(reentryKinds.count)\n".data(using: .utf8)!)
					FileHandle.standardError.write("ZZBESIDE \(unneededBeside.values.flatMap { $0.values.map(\.count) }.max() ?? 0) taken=\(takenByFunction.values.reduce(0) { $0 + $1.count }) functions=\(reached.count)\n".data(using: .utf8)!)
				}
				for variant in cyclic {
					reentriesTakenByVariant[Int(variant)] = (takenByFunction[ZZFunction(variant: variant, isTwin: false)] ?? []).sorted().map { reentryKinds[$0] }
					let twin = ZZFunction(variant: variant, isTwin: true)
					guard reached.contains(twin) else { continue }
					twinIndexByVariant[Int(variant)] = zzTwins.count
					zzTwins.append(variant)
					reentriesTakenByTwin[Int(variant)] = (takenByFunction[twin] ?? []).sorted().map { reentryKinds[$0] }
				}
				callTarget = { entry, callee, variant in
					target((callee, reentryKind(ofCall: entry, into: callee).flatMap { reentryKinds.firstIndex(of: $0) }), from: variant, asTwin: variant == twinBody)
				}
				if ZZFlags.debug {
					for variant in cyclic {
						FileHandle.standardError.write("ZZW \(variant) \(world.property(of: world.declaration(of: variant))?.label ?? "-") always=\(always[Int(variant)]) raw=\(hasRawPayload[Int(variant)]) twin=\(hasTwin[Int(variant)]) W=\(witnessesByVariant[Int(variant)].sorted()) own=\(own[Int(variant)]) certain=\(certain[Int(variant)].sorted()) possible=\(possible[Int(variant)].sorted()) main=\(reached.contains(ZZFunction(variant: variant, isTwin: false))) twinReached=\(reached.contains(ZZFunction(variant: variant, isTwin: true)))\n".data(using: .utf8)!)
					}
				}
				break
			}
		}
		func reentriesTaken(inBodyOf variant: VariantID) -> [Property] {
			guard usesReentries else { return [] }
			return variant == twinBody ? reentriesTakenByTwin[Int(variant)] : reentriesTakenByVariant[Int(variant)]
		}
		func reentryParameter(of kind: Property, of variant: VariantID) -> TypeFactsParameter {
			TypeFactsParameter(property: Property(label: reentryName(of: kind), typeDescription: holdsCertainly(kind, inBodyOf: variant) ? reentryType(of: kind) : .optional(reentryType(of: kind))), readsInstanceOfWrapper: false)
		}
		// ZZ throwaway: a `@Sendable` payload a cycle variant's function makes at its top from its parent's payload is a
		// parameter of the function, which each call passes its own nearest binding of, as an edge's payload is.
		var memberCallNamesBoundByVariant = [Set<String>](repeating: [], count: usesReentries ? world.variantCount : 0)
		var memberCallParentReadsByVariant = [[TypeFactsParameter]](repeating: [], count: usesReentries ? world.variantCount : 0)
		if usesReentries, ZZFlags.send, let seamHoles {
			for variant in 0..<Int32(world.variantCount) where cycleVariantIndex[Int(variant)] != nil && memberCallFactsByVariant[variant] == nil {
				let declaration = world.declaration(of: variant)
				if ZZFlags.debug {
					do { let m = try Self.memberCallPlaces(of: declaration, in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties); FileHandle.standardError.write("ZZE \(variant) places=\(m.places.count) each=\(m.readsLevelsWrittenByEachParent) routes=\(enteredSlots?.routeParametersByDeclaration[declaration]?.count ?? -1)\n".data(using: .utf8)!) } catch { FileHandle.standardError.write("ZZE \(variant) threw \(error)\n".data(using: .utf8)!) }
				}
				let places: [GeneratedCode] = if !Self.isOneSendableFunctionOfEveryPath(declaration, in: world), let made = try? Self.memberCallPlaces(of: declaration, in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties) {
					made.places
				} else {
					[]
				}
				for place in places {
					if case let .indented(inner, by: _) = place.node, case let .place(plan) = inner.node, case let .alias(alias) = plan.record {
						memberCallFactsByVariant[variant, default: []].append((bound: alias.property, reads: alias.listedReads.map(\.label)))
					}
				}
			}
			if ZZFlags.debug {
				if ZZFlags.debug {
					for v in 0..<Int32(world.variantCount) {
						let d = world.declaration(of: v); FileHandle.standardError.write("ZZI \(v) \(world.property(of: d)?.label ?? "root") cyc=\(cycleVariantIndex[Int(v)] != nil) oneSendable=\(Self.isOneSendableFunctionOfEveryPath(d, in: world)) parents=\(world.parents(of: d).count) onCycle=\(world.isOnCycle(d))\n".data(using: .utf8)!)
					}
				}
				for (v, f) in memberCallFactsByVariant.sorted(by: { $0.key < $1.key }) {
					FileHandle.standardError.write("ZZF \(v) \(f.map { "\($0.bound.label)<-\($0.reads)" })\n".data(using: .utf8)!)
				}
			}
			var typeByName = [String: TypeDescription]()
			for facts in memberCallFactsByVariant.values {
				for fact in facts where typeByName[fact.bound.label] == nil {
					typeByName[fact.bound.label] = fact.bound.typeDescription
				}
			}
			for variant in 0..<world.variantCount where cycleVariantIndex[variant] != nil {
				let facts = memberCallFactsByVariant[Int32(variant)] ?? []
				let bound = Set(facts.map(\.bound.label))
				memberCallNamesBoundByVariant[variant] = bound
				for read in facts.flatMap(\.reads) where !bound.contains(read) && !memberCallParentReadsByVariant[variant].contains(where: { $0.property.label == read }) {
					guard let type = typeByName[read] else { continue }
					memberCallParentReadsByVariant[variant].append(TypeFactsParameter(property: Property(label: read, typeDescription: type), readsInstanceOfWrapper: false))
				}
			}
		}
		func zzNeedsPayload(_ entry: BodyEntry, into callee: VariantID, inBodyOf variant: VariantID) -> Bool {
			switch callTarget(entry, callee, variant) {
			case .certain, .twin: false
			case .either, .payload: true
			}
		}
		func edgeBindings(of entry: BodyEntry, inBodyOf variant: VariantID) -> [SeamHoles.ValuesBinding] {
			if usesReentries, let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex), !zzNeedsPayload(entry, into: cycleVariants[index], inBodyOf: variant) {
				return []
			}
			let bindings = nodeEdgeBindings(of: entry, inBodyOf: variant)
			guard !payloadNameByVariant.isEmpty, let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) else { return bindings }
			let names = payloadNameByVariant[Int(cycleVariants[index])]
			return bindings.map { binding in
				guard let name = names[binding.boundType.asSource], name != binding.bindingName, binding.formsRunAfter == nil else { return binding }
				return binding.renamed(to: name)
			}
		}
		/// ZZ throwaway: the payloads a call binds under a name of their own, by the name of the parameter each is passed as: the
		/// calling body reads the parameter's name as another payload, its own or another call's.
		func payloadsBoundApart(by entry: BodyEntry, inBodyOf variant: VariantID) -> [String: SeamHoles.ValuesBinding] {
			guard usesReentries, let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) else { return [:] }
			let names = payloadNameByVariant[Int(cycleVariants[index])]
			var apart = [String: SeamHoles.ValuesBinding]()
			for binding in nodeEdgeBindings(of: entry, inBodyOf: variant) where binding.formsRunAfter == nil {
				guard let name = names[binding.boundType.asSource], name != binding.bindingName else { continue }
				let isReadHere = payloadNameByVariant[Int(variant)].values.contains(name) || entries[Int(variant)].contains { other in
					nodeEdgeBindings(of: other, inBodyOf: variant).contains { $0.memberCall.parentName == name || ($0.boundType != binding.boundType && $0.bindingName == name) }
				}
				if isReadHere {
					apart[name] = binding
				}
			}
			return apart
		}
		var edgeBindingParametersByVariant = [[TypeFactsParameter]](repeating: [], count: isBuiltTwoWays && bindsHolesPayloads ? world.variantCount : 0)
		var payloadMakersByVariant = [[SeamPayloadMaker]](repeating: [], count: isBuiltTwoWays && bindsHolesPayloads ? world.variantCount : 0)
		// Every maker, in the order the variants that make their payloads first take them: a caller that cannot make a
		// closure takes it from its own callers, so a function may take a closure of a maker beneath it.
		var payloadMakers = [SeamPayloadMaker]()
		var payloadsHeldByVariant = [Set<String>]()
		// Whether the call `entry` of `caller`'s body makes `maker`'s closure itself: from the payload its edge binds (`true`),
		// from the payload it holds or its edge binds (`false`), or neither (`nil`), where it takes the closure from its own
		// callers. A caller that takes the closure hands it on, even where it holds the payload: a function several paths call
		// holds the payload of whichever call entered it, which a lap of a cycle makes again from its own values.
		func makesFromBinding(_ maker: SeamPayloadMaker, at entry: BodyEntry, inBodyOf caller: VariantID) -> Bool? {
			let bindings = edgeBindings(of: entry, inBodyOf: caller)
			return if bindings.contains(where: { $0.bindingName == maker.madeFromName }) {
				true
			} else if edgeBindingParametersByVariant[Int(caller)].contains(where: { $0.property.label == maker.name }) {
				nil
			} else if payloadsHeldByVariant[Int(caller)].contains(maker.binding.bindingName) || bindings.contains(where: { $0.bindingName == maker.binding.bindingName }) {
				false
			} else {
				nil
			}
		}
		// The makers whose closures `variant`'s function takes: its own, and those it takes from its callers.
		func payloadMakersTaken(by variant: VariantID) -> [SeamPayloadMaker] {
			guard !payloadMakers.isEmpty else { return [] }
			GenerationWork.record(payloadMakers.count, by: .foldingEdgeBindingParameters)
			return payloadMakers.filter { maker in edgeBindingParametersByVariant[Int(variant)].contains { $0.property.label == maker.name } }
		}
		let self_entries = entries
		var passesPayloadOn = false
		func foldEdgeBindingParameters() {
			if isBuiltTwoWays, bindsHolesPayloads {
				// ZZ throwaway: a call that is a certain re-entry binds nothing and passes nothing.
				let entries = usesReentries ? (0..<Int32(world.variantCount)).map { body in self_entries[Int(body)].filter { entry in
					guard let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) else { return true }
					return reachedFunctions.contains(ZZFunction(variant: body, isTwin: false)) && zzNeedsPayload(entry, into: cycleVariants[index], inBodyOf: body)
				} } : self_entries
				for body in 0..<Int32(world.variantCount) {
					GenerationWork.record(entries[Int(body)].count, by: .foldingEdgeBindingParameters)
					for entry in entries[Int(body)] {
						guard let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) else { continue }
						let callee = cycleVariants[index]
						let bindings = edgeBindings(of: entry, inBodyOf: body)
						GenerationWork.record(bindings.count * (edgeBindingParametersByVariant[Int(callee)].count + 1), by: .foldingEdgeBindingParameters)
						for binding in bindings where !edgeBindingParametersByVariant[Int(callee)].contains(where: { $0.property.label == binding.bindingName }) {
							edgeBindingParametersByVariant[Int(callee)].append(TypeFactsParameter(property: Property(label: binding.bindingName, typeDescription: binding.boundType), readsInstanceOfWrapper: false))
						}
					}
				}
				for variant in 0..<world.variantCount where usesReentries && ZZFlags.send {
					for parameter in memberCallParentReadsByVariant[variant] where !edgeBindingParametersByVariant[variant].contains(where: { $0.property.label == parameter.property.label }) {
						edgeBindingParametersByVariant[variant].append(parameter)
					}
				}
				// A payload a variant's body binds from one that only some calls into it bind is made through a closure each call
				// makes (`SeamPayloadMaker`): the variant takes the closure in place of the payload it was made from, unless
				// another binding of its body reads that payload too.
				payloadsHeldByVariant = edgeBindingParametersByVariant.map { Set($0.map(\.property.label)) }
				var callsInto = [[(caller: VariantID, entry: BodyEntry)]](repeating: [], count: world.variantCount)
				for body in 0..<Int32(world.variantCount) {
					for entry in entries[Int(body)] {
						guard let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) else { continue }
						callsInto[Int(cycleVariants[index])].append((caller: body, entry: entry))
					}
				}
				for variant in 0..<Int32(world.variantCount) where !callsInto[Int(variant)].isEmpty && !edgeBindingParametersByVariant[Int(variant)].isEmpty {
					let boundByCalls = callsInto[Int(variant)].map { Set(edgeBindings(of: $0.entry, inBodyOf: $0.caller).map(\.bindingName)) }
					var keptBindingReads = Set<String>()
					for entry in entries[Int(variant)] where Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) != nil {
						let bindings = edgeBindings(of: entry, inBodyOf: variant)
						GenerationWork.record(bindings.count * boundByCalls.count, by: .foldingEdgeBindingParameters)
						for binding in bindings {
							let madeFrom = binding.memberCall.parentName
							guard !usesReentries, boundByCalls.contains(where: { $0.contains(madeFrom) }), !boundByCalls.allSatisfy({ $0.contains(madeFrom) }), let maker = SeamPayloadMaker(binding: binding) else {
								keptBindingReads.formUnion(binding.reads(readingInstancesOf: []).map(\.label))
								continue
							}
							if !payloadMakersByVariant[Int(variant)].contains(where: { $0.name == maker.name }) {
								payloadMakersByVariant[Int(variant)].append(maker)
							}
							if !payloadMakers.contains(where: { $0.name == maker.name }) {
								payloadMakers.append(maker)
							}
						}
					}
					// The payload a maker's payload was made from, and the structs of the runs of values bound before it on the
					// edges into the variant, which that binding read where the variant's caller made it, are read no more unless
					// another binding of the body reads them.
					guard !payloadMakersByVariant[Int(variant)].isEmpty else { continue }
					let madeFromNames = Set(payloadMakersByVariant[Int(variant)].map(\.madeFromName))
					let runStructNames = Set(callsInto[Int(variant)].flatMap { edgeBindings(of: $0.entry, inBodyOf: $0.caller).filter { $0.formsRunAfter != nil }.map(\.bindingName) })
					edgeBindingParametersByVariant[Int(variant)].removeAll { (madeFromNames.contains($0.property.label) || runStructNames.contains($0.property.label)) && !keptBindingReads.contains($0.property.label) }
					edgeBindingParametersByVariant[Int(variant)].append(contentsOf: payloadMakersByVariant[Int(variant)].map(\.parameter))
				}
				// A function that holds a maker's payload, which a call from a function that takes the maker's closure binds, takes
				// the closure too, and hands it on where it calls the maker's function again: its other calls bind the payload
				// apart from the cycle, and hand on that payload (`makesFromBinding(_:at:inBodyOf:)`). One function then serves
				// both, and each lap makes its payload from its own values, as each of the tree's laps does. A body that would make
				// the closure both ways, from the payload one call binds and from the payload another binds to make it from, would
				// declare it twice, so its function keeps handing on the payload it holds.
				func makesClosureOneWay(_ maker: SeamPayloadMaker, forCallsInto callee: VariantID) -> Bool {
					callsInto[Int(callee)].allSatisfy { call in
						GenerationWork.record(entries[Int(call.caller)].count, by: .foldingEdgeBindingParameters)
						return edgeBindingParametersByVariant[Int(call.caller)].contains { $0.property.label == maker.name }
							|| !edgeBindings(of: call.entry, inBodyOf: call.caller).contains { $0.bindingName == maker.binding.bindingName }
							|| !entries[Int(call.caller)].contains { entry in edgeBindings(of: entry, inBodyOf: call.caller).contains { $0.bindingName == maker.madeFromName } }
					}
				}
				var takersToHandOn = (0..<Int32(world.variantCount)).filter { !payloadMakersByVariant[Int($0)].isEmpty }.reversed().map(\.self)
				while let caller = takersToHandOn.popLast() {
					let makersTaken = payloadMakersTaken(by: caller)
					for entry in entries[Int(caller)] {
						guard let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) else { continue }
						let callee = cycleVariants[index]
						let bound = Set(edgeBindings(of: entry, inBodyOf: caller).map(\.bindingName))
						GenerationWork.record(makersTaken.count, by: .foldingEdgeBindingParameters)
						var takesNewMaker = false
						for maker in makersTaken where bound.contains(maker.binding.bindingName) && payloadsHeldByVariant[Int(callee)].contains(maker.binding.bindingName) && !edgeBindingParametersByVariant[Int(callee)].contains(where: { $0.property.label == maker.name }) && makesClosureOneWay(maker, forCallsInto: callee) {
							edgeBindingParametersByVariant[Int(callee)].append(maker.parameter)
							takesNewMaker = true
						}
						if takesNewMaker {
							takersToHandOn.append(callee)
						}
					}
				}
				// A variant whose body calls a function that takes a payload no binding on that edge binds passes what it reads of
				// the label above its call: inside an enclosing function's body, the payload that function took, which a capture
				// would read where the type key declares every function of the plan in the root's body. So the variant takes the
				// payload as a parameter too, and each of its calls passes its own nearest binding: the enclosing function its own
				// parameter, and a call that enters the cycle again the one it was given. A call that makes a maker's closure
				// (`makesFromBinding(_:at:inBodyOf:)`) binds it. Each variant takes each label at most
				// once, and a variant that takes a new one has its callers' edges looked at again, so the fold costs the calls
				// times the labels.
				var callingEntries = [[(caller: VariantID, entry: BodyEntry)]](repeating: [], count: world.variantCount)
				for body in 0..<Int32(world.variantCount) where cycleVariantIndex[Int(body)] != nil {
					for entry in entries[Int(body)] {
						guard let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) else { continue }
						callingEntries[Int(cycleVariants[index])].append((caller: body, entry: entry))
					}
				}
				// A struct of a run of values is read where the payload it ends is bound, in the body that binds it. In a world
				// with a payload maker, a function whose own bindings read none takes none and hands none on, since a caller past
				// the binding that consumes it into the next run could not pass it. Every such world was refused before makers.
				var runStructNames = Set<String>()
				var namesReadByBindings = [Set<String>](repeating: [], count: world.variantCount)
				for body in 0..<Int32(world.variantCount) where !payloadMakers.isEmpty {
					for entry in entries[Int(body)] where Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) != nil {
						for binding in edgeBindings(of: entry, inBodyOf: body) {
							GenerationWork.record(1, by: .foldingEdgeBindingParameters)
							if binding.formsRunAfter != nil {
								runStructNames.insert(binding.bindingName)
							}
							if !payloadMakersByVariant[Int(body)].contains(where: { $0.binding.bindingName == binding.bindingName }) {
								namesReadByBindings[Int(body)].formUnion(binding.reads(readingInstancesOf: []).map(\.label))
							}
						}
					}
				}
				for variant in 0..<world.variantCount where !runStructNames.isEmpty {
					edgeBindingParametersByVariant[variant].removeAll { runStructNames.contains($0.property.label) && !namesReadByBindings[variant].contains($0.property.label) }
				}
				var calleesToPassOn = (0..<Int32(world.variantCount)).filter { !edgeBindingParametersByVariant[Int($0)].isEmpty }.reversed().map(\.self)
				while let callee = calleesToPassOn.popLast() {
					for (caller, entry) in callingEntries[Int(callee)] {
						let bound = Set(edgeBindings(of: entry, inBodyOf: caller).map(\.bindingName) + payloadMakersTaken(by: callee).filter { makesFromBinding($0, at: entry, inBodyOf: caller) != nil }.map(\.name) + (usesReentries ? Array(memberCallNamesBoundByVariant[Int(caller)]) : []))
						GenerationWork.record(bound.count + edgeBindingParametersByVariant[Int(callee)].count, by: .foldingEdgeBindingParameters)
						var takesNewPayload = false
						for parameter in edgeBindingParametersByVariant[Int(callee)] where !bound.contains(parameter.property.label) && !edgeBindingParametersByVariant[Int(caller)].contains(where: { $0.property.label == parameter.property.label }) && (!runStructNames.contains(parameter.property.label) || namesReadByBindings[Int(callee)].contains(parameter.property.label)) {
							if ZZFlags.debug {
								FileHandle.standardError.write("ZZP \(caller) -> \(callee) binds no \(parameter.property.label)\n".data(using: .utf8)!)
							}
							edgeBindingParametersByVariant[Int(caller)].append(parameter)
							takesNewPayload = true
							passesPayloadOn = usesReentries
						}
						if takesNewPayload {
							calleesToPassOn.append(caller)
						}
					}
				}
			}
		}
		foldEdgeBindingParameters()
		// ZZ throwaway: a call made afresh whose edge makes no value has none to pass.
		guard !passesPayloadOn || ZZFlags.passOn else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
		// A place outside the cycle of a world laid out by index because a cycle is opened in both families, whose type no
		// member shares, is one function for every place of its variant, where today's tree writes one in each body that
		// builds it. Where it makes a mate of its loop of builders again, the one function would read the mate's `_received`
		// function of the outermost body (base corpus seeds 281 and 3880): it takes the mate as a parameter, as a member
		// does, and each body wraps its call through a `_received` function of its own that makes the mate again first.
		func makesMatesAgainOutsideTheCycle(_ variant: VariantID) -> Bool {
			guard laysOutFamiliesByIndex, cycleVariantIndex[Int(variant)] == nil, variant != world.rootVariant, !world.madeAgainProperties(of: variant).isEmpty else { return false }
			let concreteType = world.scope(of: world.declaration(of: variant)).instantiable.concreteInstantiable
			return !cycleVariants.contains { world.scope(of: world.declaration(of: $0)).instantiable.concreteInstantiable == concreteType }
		}
		var twoWaysParametersByVariant = [[TypeFactsParameter]?](repeating: nil, count: isBuiltTwoWays ? world.variantCount : 0)
		// The variants whose bodies hold each variant's place or a call that closes a cycle on it, gathered once where a
		// mock's function built two ways first asks (`twoWaysParameters(of:)`).
		var callingVariantsByVariant: [Set<VariantID>]?
		func callingVariants(of variant: VariantID) -> Set<VariantID> {
			if let callingVariantsByVariant {
				return callingVariantsByVariant[Int(variant)]
			}
			var gathered = [Set<VariantID>](repeating: [], count: world.variantCount)
			GenerationWork.record(entries.reduce(0) { $0 + $1.count }, by: .foldingTwoWaysParameters)
			for (caller, callerEntries) in entries.enumerated() {
				for entry in callerEntries {
					switch entry {
					case let .place(called):
						gathered[Int(called)].insert(VariantID(caller))
					case let .closer(closingOn, _):
						gathered[Int(closingOn)].insert(VariantID(caller))
					}
				}
			}
			callingVariantsByVariant = gathered
			return gathered[Int(variant)]
		}
		// The labels the variants of the per-type plan read, gathered once where `twoWaysParameters(of:)` first asks.
		var labelsReadByCycleVariantsMemo: Set<String>?
		func labelsReadByCycleVariants() -> Set<String> {
			if let labelsReadByCycleVariantsMemo {
				return labelsReadByCycleVariantsMemo
			}
			var labels = Set<String>()
			for member in cycleVariants {
				for read in world.reads(of: world.declaration(of: member)) {
					labels.insert(world.text(ofLabel: world.read(read).label))
				}
			}
			labelsReadByCycleVariantsMemo = labels
			return labels
		}
		// The places outside the cycle a call closes on from beneath a declaration between of a label its tree reads, by the
		// first member of their type, gathered once where `twoWaysParameters(of:)` first asks.
		var outsidePlacesTakingLabelsByFirstMember: [VariantID: [VariantID]]?
		func outsidePlacesTakingLabels(ofTypeFirstBuiltBy variant: VariantID) -> [VariantID] {
			if let outsidePlacesTakingLabelsByFirstMember {
				return outsidePlacesTakingLabelsByFirstMember[variant] ?? []
			}
			var firstMemberByType = [TypeDescription: VariantID]()
			for member in cycleVariants where firstMemberByType[world.scope(of: world.declaration(of: member)).instantiable.concreteInstantiable] == nil {
				firstMemberByType[world.scope(of: world.declaration(of: member)).instantiable.concreteInstantiable] = member
			}
			var gathered = [VariantID: [VariantID]]()
			for outside in 0..<VariantID(world.variantCount) where outside != world.rootVariant && cycleVariantIndex[Int(outside)] == nil && !labelsDeclaredBetween[Int(outside)].isEmpty {
				if let firstMember = firstMemberByType[world.scope(of: world.declaration(of: outside)).instantiable.concreteInstantiable] {
					gathered[firstMember, default: []].append(outside)
				}
			}
			outsidePlacesTakingLabelsByFirstMember = gathered
			return gathered[variant] ?? []
		}
		// A mock's cycle built two ways inside a fill's tree whose members' trees read a label only through a call that
		// re-enters a fill (`isReenteredFill(from:edgeIndex:)`) reads, as 2.4.5's nested functions capture it, the value the
		// place a call returns to received: a call that closes on a place above hands it nothing of the label, and one that
		// enters a new place hands its own nearest declaration. Whether a call of a member's one function returns to a place
		// above or enters a new one is known only when the mock runs, so each member's function takes the places entered
		// above it (`MockEnteredPlacesDeclaration`), each holding the labels its place captured (`capturedPlaces`).
		let capturedLabelsByVariant = Self.labelsCapturedFromReenteredFills(
			cycleVariants: isBuiltTwoWays && world.isMockWorld && enteredSlots == nil ? cycleVariants : [],
			labelsDeclaredBetween: labelsDeclaredBetween,
			in: world,
		)
		var capturedParametersByVariant = [VariantID: [TypeFactsParameter]]()
		/// The parameters of the labels `variant`'s place captures (`capturedLabelsByVariant`), `nil` where the world's places
		/// capture none.
		func capturedParameters(of variant: VariantID) -> [TypeFactsParameter]? {
			guard !capturedLabelsByVariant.isEmpty else { return nil }
			_ = twoWaysParameters(of: variant)
			return capturedParametersByVariant[variant] ?? []
		}
		// The parameters of `variant`'s function built two ways before a mock's callers add theirs (`twoWaysParameters(of:)`).
		func twoWaysParametersBeforeCallers(of variant: VariantID) -> [TypeFactsParameter] {
			GenerationWork.record(world.reads(of: world.declaration(of: variant)).count, by: .foldingTwoWaysParameters)
			var parameters = world.cycleFacts.map { world.parameters(of: variant, arrivals: arrivals(), in: $0) } ?? []
			// A mock's function built two ways takes a label a type between it and a call that closes on it, or a type whose
			// body calls it, declares as a dependency `mock()` takes as a `@Sendable` autoclosure under that binding's name
			// apart, where every such type binds it so: each call passes the binding its own body holds, as the walk's nested
			// function captures it there, and the receives inside read the parameter by that name
			// (`takingAutoclosureBindingsNamedApart`).
			parameters = takingAutoclosureBindingsNamedApart(parameters, of: variant)
			if world.isMockWorld {
				parameters = parameters.map { parameter in
					let label = parameter.property.label
					let names = Set(variantsBetween[Int(variant)].union(callingVariants(of: variant)).compactMap { between -> String? in
						let declaration = world.declaration(of: between)
						guard Self.labelsDeclared(by: declaration, in: world).contains(label) else { return nil }
						return Self.uncoveredArgumentNames(of: declaration, in: world).first(where: { $0.key.label == label && world.mockRootNames.uncoveredAutoclosureBinding(of: $0.key) != nil })?.value ?? label
					})
					guard names.count == 1, let name = names.first, name != label else { return parameter }
					return TypeFactsParameter(property: Property(label: name, typeDescription: parameter.property.typeDescription), readsInstanceOfWrapper: false)
				}
			}
			// A member of a loop of builders takes each mate it makes again as a parameter, as today's tree does: each call
			// makes again the mates its own body declares, through their `_received` functions, and passes the others it
			// holds, where the variant making them again at its top would make again a mate a call that closes on it holds.
			if cycleVariantIndex[Int(variant)] != nil || makesMatesAgainOutsideTheCycle(variant) {
				let declaration = world.declaration(of: variant)
				for (member, property) in zip(world.madeAgain(of: variant), world.madeAgainProperties(of: variant)) where member != declaration && !parameters.contains(where: { $0.property.label == property.label }) {
					parameters.append(TypeFactsParameter(property: property, readsInstanceOfWrapper: false))
				}
			}
			// A variant beneath a member's function that makes a loop mate again at its top reads that function's mate, which the
			// root's body does not hold, where its cycle reads the mate's label: it takes the mate as a parameter, which each call
			// passes as its nearest declaration, so every variant of the cycle reads the one mate the function made, as the walk's
			// functions nested in it capture it.
			// A variant that declares the mate's label itself reads its own declaration, the nearer one, as the walk's function
			// nested in it does: a loop of builders inside the cycle's body makes that mate again there.
			if cycleVariantIndex[Int(variant)] != nil {
				let declaredLabels = Set(Self.labelsDeclared(by: world.declaration(of: variant), in: world))
				for (label, property) in matesMadeAgainAbove[Int(variant)].sorted(by: { $0.key < $1.key }) where labelsReadByCycleVariants().contains(label) && !parameters.contains(where: { $0.property.label == label }) && !declaredLabels.contains(label) {
					parameters.append(TypeFactsParameter(property: property, readsInstanceOfWrapper: false))
				}
			}
			// A variant a call closes a cycle on, from beneath a declaration between them of a label its tree reads, takes
			// that label as a parameter, as a world built one way takes it (`cycleParameters(of:)`): each call passes its
			// own nearest declaration, as today's tree's closer does, where a capture would read the declaration above the
			// variant's first place (`C` declaring its own `mark` beneath `Hub`'s `T`).
			if !labelsDeclaredBetween[Int(variant)].isEmpty {
				for parameter in cycleParameters(of: variant) where !parameters.contains(where: { $0.property.label == parameter.property.label }) {
					// Where a lazily instantiated declaration answers the variant's own read, the function takes the wrapper, as a
					// parameter the facts fold takes it, and a call that holds the value wraps it.
					if let wrapper = Self.lazilyInstantiatedWrapper(answeringReceiveOf: parameter.property.label, of: world.declaration(of: variant), variant: variant, in: world) {
						parameters.append(TypeFactsParameter(property: wrapper, readsInstanceOfWrapper: true))
					} else {
						parameters.append(parameter)
					}
				}
			}
			// The first member of a type is the one function of every place of that type outside the cycle
			// (`entryParameters(of:)`), so it takes too each label such a place takes because a call closes on it from beneath
			// a declaration between of a label its tree reads: each place and each call pass their own nearest declaration
			// (`C` declaring its own `zMark` and closing on the root's `B`, beside an `X` whose lazy `B` no call closes on).
			for outside in outsidePlacesTakingLabels(ofTypeFirstBuiltBy: variant) {
				for parameter in cycleParameters(of: outside) where !parameters.contains(where: { $0.property.label == parameter.property.label }) {
					if let wrapper = Self.lazilyInstantiatedWrapper(answeringReceiveOf: parameter.property.label, of: world.declaration(of: outside), variant: outside, in: world) {
						parameters.append(TypeFactsParameter(property: wrapper, readsInstanceOfWrapper: true))
					} else {
						parameters.append(parameter)
					}
				}
			}
			// A mock's variant whose calls answer a read only if available `nil` at some calls and a value at others, where a
			// scope being built around one call hides the label (`OnlyIfAvailableAnswers.labelsAnsweredPerCall`), takes the
			// label as one optional parameter, as a world built one way takes it (`cycleParameters(of:)`): each call passes its
			// own answer, the mock root's override at the root's call, as 2.4.5 writes each call's (read review D-4: `T5`'s
			// one function, called by the mock root's `t5Builder`, by `T5`'s own, and beneath the `T4` being built).
			if world.isMockWorld {
				for label in labelsAnsweredApartPerCall(of: variant).sorted() where !parameters.contains(where: { $0.property.label == label }) {
					guard let type = typeReceivedOnlyIfAvailable(labeled: label) else { continue }
					parameters.append(TypeFactsParameter(property: Property(label: label, typeDescription: .optional(type)), readsInstanceOfWrapper: false))
				}
			}
			// ZZ throwaway: a re-entry handed a label hands it on to its function, which takes it wherever its tree reads it.
			if usesReentries, let kind = reentryKind(of: variant), let index = reentryKinds.firstIndex(of: kind), index < labelsHandedByKind.count {
				let declaration = world.declaration(of: variant)
				let read = Set(world.reads(of: declaration).lazy.map { world.read($0) }.filter(\.channel.readsValueOfLabel).map { world.text(ofLabel: $0.label) }).subtracting(Self.labelsDeclared(by: declaration, in: world))
				for property in labelsHandedByKind[index] where read.contains(property.label) && !parameters.contains(where: { $0.property.label == property.label }) {
					parameters.append(TypeFactsParameter(property: property, readsInstanceOfWrapper: false))
				}
			}
			if !edgeBindingParametersByVariant.isEmpty {
				parameters.append(contentsOf: edgeBindingParametersByVariant[Int(variant)])
			}
			if usesReentries {
				parameters.append(contentsOf: reentriesTakenByVariant[Int(variant)].map { reentryParameter(of: $0, of: variant) })
			}
			if ZZFlags.debug {
				FileHandle.standardError.write("ZZ params \(variant) \(parameters.map(\.property.label))\n".data(using: .utf8)!)
			}
			return parameters
		}
		// The frame of `variant`, whose parameters before its callers are asked are known: a mock's variant answers them to a
		// caller that asks about it while it is being asked.
		func twoWaysParametersFrame(of variant: VariantID) -> TwoWaysParametersFrame {
			let parameters = twoWaysParametersBeforeCallers(of: variant)
			guard world.isMockWorld else {
				return TwoWaysParametersFrame(variant: variant, parameters: parameters, labelsReadFromAbove: [], callers: [])
			}
			twoWaysParametersByVariant[Int(variant)] = parameters
			let declaration = world.declaration(of: variant)
			let labelsReadFromAbove = Set(world.reads(of: declaration).lazy.map { world.read($0) }.filter(\.channel.readsValueOfLabel).map { world.text(ofLabel: $0.label) })
				.subtracting(Self.labelsDeclared(by: declaration, in: world))
			guard !labelsReadFromAbove.isEmpty else {
				return TwoWaysParametersFrame(variant: variant, parameters: parameters, labelsReadFromAbove: [], callers: [])
			}
			let callers = callingVariants(of: variant)
			GenerationWork.record(callers.count, by: .foldingTwoWaysParameters)
			return TwoWaysParametersFrame(variant: variant, parameters: parameters, labelsReadFromAbove: labelsReadFromAbove, callers: callers.sorted().filter { $0 != world.rootVariant && $0 != variant })
		}
		// Adds to `frame` each parameter of its caller `caller`, `callerParameters`, of a label its tree reads from above that
		// the caller does not declare.
		func adding(_ callerParameters: [TypeFactsParameter], ofCaller caller: VariantID, to frame: inout TwoWaysParametersFrame) {
			let callerDeclares = Self.labelsDeclared(by: world.declaration(of: caller), in: world)
			for parameter in callerParameters where frame.labelsReadFromAbove.contains(parameter.property.label) && !callerDeclares.contains(parameter.property.label) && !frame.parameters.contains(where: { $0.property.label == parameter.property.label }) {
				frame.parameters.append(parameter)
			}
		}
		// `parameters` of `variant` without the labels its place captures, which its function takes as the captured places'
		// parameters instead (`capturedParameters(of:)`).
		func withoutCapturedLabels(_ parameters: [TypeFactsParameter], of variant: VariantID) -> [TypeFactsParameter] {
			guard let captured = capturedLabelsByVariant[variant] else { return parameters }
			capturedParametersByVariant[variant] = captured.map { property in parameters.first { $0.property.label == property.label } ?? TypeFactsParameter(property: property, readsInstanceOfWrapper: false) }
			return parameters.filter { parameter in !captured.contains { $0.label == parameter.property.label } }
		}
		func twoWaysParameters(of variant: VariantID) -> [TypeFactsParameter] {
			GenerationWork.record(1, by: .foldingTwoWaysParameters)
			if let parameters = twoWaysParametersByVariant[Int(variant)] {
				return parameters
			}
			// A mock's variant whose tree reads from above a label a variant whose body calls it takes as a parameter, and does not
			// declare, takes that label too: the variant's one function is declared in the root's body, beside its caller's, so
			// it reads what each call passes, as the walk's function nested in its caller's reads the caller's parameter
			// (`Screen6` beneath `Screen5`, which takes the `mark` the `Screen0` a cycle builds again declares). A caller still
			// being asked answers what it takes so far, so a cycle of callers ends.
			// The callers are asked from a stack of the variants being asked, in the order a call of each caller in turn would ask
			// them, so a chain of callers as long as the world deepens no thread's stack (`TwoWaysParametersFrame`).
			var frame = twoWaysParametersFrame(of: variant)
			var framesAbove = [TwoWaysParametersFrame]()
			while true {
				if frame.next < frame.callers.count {
					let caller = frame.callers[frame.next]
					GenerationWork.record(1, by: .foldingTwoWaysParameters)
					if let callerParameters = twoWaysParametersByVariant[Int(caller)] {
						adding(callerParameters, ofCaller: caller, to: &frame)
						frame.next += 1
					} else {
						framesAbove.append(frame)
						frame = twoWaysParametersFrame(of: caller)
					}
				} else {
					let parameters = withoutCapturedLabels(frame.parameters, of: frame.variant)
					twoWaysParametersByVariant[Int(frame.variant)] = parameters
					guard var callee = framesAbove.popLast() else { return parameters }
					adding(parameters, ofCaller: frame.variant, to: &callee)
					callee.next += 1
					frame = callee
				}
			}
		}
		/// ZZ throwaway: the parameters of `variant`'s function, or of its second, which takes no payload.
		func parametersOfFunction(_ variant: VariantID, isTwin: Bool) -> [TypeFactsParameter] {
			let parameters = twoWaysParameters(of: variant)
			guard isTwin else { return parameters }
			let payloads = Set(edgeBindingParametersByVariant[Int(variant)].map(\.property.label))
			let bodyBefore = twinBody
			twinBody = variant
			defer { twinBody = bodyBefore }
			return parameters.filter { !payloads.contains($0.property.label) && !$0.property.label.contains("_reenter") } + reentriesTakenByTwin[Int(variant)].map { reentryParameter(of: $0, of: variant) }
		}
		if bindsHolesPayloads, holdsCycle {
			// A world built two ways takes each variant's parameters as its function's (`twoWaysParameters(of:)`), so a value
			// on a hole's route inside the function reads the parameter, never the instance of a wrapper above the function
			// that a cycle parameter of its label hides.
			heldInstanceProperties.cycleParametersByVariant = (0..<Int32(world.variantCount)).map { (isBuiltTwoWays ? twoWaysParameters(of: $0) : cycleParameters(of: $0)).map(\.property) }
		}
		// What a receive by value reads as a wrapper's instance (`lazilyInstantiatedInstanceProperties`), at each place's
		// own construction and at the call of its function. A place's own type's reads come from its key
		// (`lazilyInstantiatedInstanceProperties(of:variant:in:)`), and what a call passes its function's parameters from
		// the declarations above every read its whole tree makes (`DeclarationsAnsweringReads`), since a cycle parameter is
		// any label the body receives from above, not only its own type's. Inside a function a lazy cycle closes on, though,
		// the function's parameter is the nearest declaration of its label, as
		// today's tree has it (`CycleParameter`): a parameter by value hides a wrapper above, and a wrapper parameter offers
		// its instance, read through the optional where `nil` arrives. Found by a walk from the root with a stack; a place
		// shared by two bodies must see one set from both, or the world keeps its tree.
		// Every variant of `postOrder` is a place the walk from the root reaches, so the walk resolves each.
		var instancePropertiesAtCall = [Set<Property>](repeating: [], count: world.variantCount)
		var isResolved = [Bool](repeating: false, count: world.variantCount)
		var instancePropertiesInFunction = [Set<Property>](repeating: [], count: world.variantCount)
		// The same of the labels the variant's whole tree reads from above, which the calls in its body that close a cycle pass.
		var instancePropertiesReadInFunction = [Set<Property>](repeating: [], count: world.variantCount)
		func applying(_ parameters: [String: TypeFactsParameter], to properties: Set<Property>) -> Set<Property> {
			guard !parameters.isEmpty else { return properties }
			var applied = properties.filter { parameters[$0.label] == nil }
			for parameter in parameters.values {
				let wrapper = parameter.property.asUnwrappedProperty
				guard wrapper.propertyType.isLazilyInstantiated, let instance = wrapper.asLazilyInstantiatedInstanceProperty else { continue }
				applied.insert(parameter.property.typeDescription.isOptional ? instance.asOptionalProperty : instance)
			}
			return applied
		}
		func resolveInstancePropertiesAtCalls() throws {
			let worldHoldsSeamCall = (0..<Int32(world.declarationCount)).contains { world.scope(of: $0).seamCall != nil }
			var placesToResolve: [(variant: VariantID, parametersInScope: [String: TypeFactsParameter])] = [(world.rootVariant, [:])]
			while let (variant, parametersInScope) = placesToResolve.popLast() {
				// Only the labels the variant's own function takes are read at its call (`cycleArguments`), so a parameter of an
				// enclosing function the variant does not take never sets two places of it apart.
				let labelsTaken = Set(cycleParameters(of: variant).map(\.property.label))
				let atCall = applying(parametersInScope, to: answeringDeclarations.lazilyInstantiatedInstanceProperties(readBy: variant)).filter { labelsTaken.contains($0.label) }
				if isResolved[Int(variant)] {
					// A later place of a variant the per-type plan calls by its function (`cycleVariantIndex`) passes what its own
					// body reads (`callPlaceRecord`), so only the first call reads `atCall`. The check of what a seam call drops
					// judges each label once per variant (`DeclarationsAnsweringReads.seamCallOmitsProvidedValue`), so a world with
					// a seam call keeps its tree.
					// A label the function takes as a lazy wrapper is passed the binding of the wrapper at every call
					// (`cycleArguments(of:lazilyInstantiatedInstanceProperties:)`), so what its instance is at a call sets no two places apart.
					let labelsTakenAsWrappers = Set(cycleParameters(of: variant).lazy.filter(\.property.asUnwrappedProperty.propertyType.isLazilyInstantiated).map(\.property.label))
					guard instancePropertiesAtCall[Int(variant)].filter({ !labelsTakenAsWrappers.contains($0.label) }) == atCall.filter({ !labelsTakenAsWrappers.contains($0.label) }) || cycleVariantIndex[Int(variant)] != nil && !worldHoldsSeamCall else { throw NodeRecordRefusal.cycleTakesParameters }
					continue
				}
				instancePropertiesAtCall[Int(variant)] = atCall
				isResolved[Int(variant)] = true
				var parametersInFunction = parametersInScope
				for parameter in cycleParameters(of: variant) {
					parametersInFunction[parameter.property.label] = parameter
				}
				// Rule 3: a variant keyed with a wrapper where some call passes `nil` takes the optional wrapper, which its own
				// construction reads through (`theme?.instance`), whichever call resolved it. Its children read their own.
				var parametersOfConstruction = parametersInFunction
				let keys = world.keys(of: variant)
				if let cycleFacts = world.cycleFacts, keys.contains(TypeFactsGraph.optionalLazilyInstantiatedParameterKey) || keys.contains(TypeFactsGraph.optionalSendableLazilyInstantiatedParameterKey) {
					// A label the variant's own function does not take is the enclosing function's parameter, in the form that
					// function takes it.
					for parameter in world.parameters(of: variant, arrivals: arrivals(), in: cycleFacts) where parameter.readsInstanceOfWrapper && parameter.property.typeDescription.isOptional && (labelsTaken.contains(parameter.property.label) || parametersInScope[parameter.property.label] == nil) {
						parametersOfConstruction[parameter.property.label] = parameter
					}
				}
				// A rename reads what its fulfilling label's nearest declaration offers, which only a mock root's wrapper parameter
				// answers through `answeringDeclarations` (`renameRecord`).
				instancePropertiesInFunction[Int(variant)] = world.kind(of: world.declaration(of: variant)) == .alias
					? answeringDeclarations.lazilyInstantiatedInstanceProperties(readBy: variant)
					: applying(parametersOfConstruction, to: Self.lazilyInstantiatedInstanceProperties(of: world.declaration(of: variant), variant: variant, in: world))
				instancePropertiesReadInFunction[Int(variant)] = applying(parametersOfConstruction, to: answeringDeclarations.lazilyInstantiatedInstanceProperties(readBy: variant))
				// A label the place declares is its own children's nearest declaration.
				for label in Self.labelsDeclared(by: world.declaration(of: variant), in: world) {
					parametersInFunction[label] = nil
				}
				for case let .place(callee) in entries[Int(variant)].reversed() {
					placesToResolve.append((callee, parametersInFunction))
				}
			}
		}
		try resolveInstancePropertiesAtCalls()
		// A loop member whose function takes cycle parameters, or whose place closes a cycle on such a function, is wrapped
		// through a `__safeDI_<label>_received` function its parent's body declares after it (`ScopeGenerator`'s loop
		// rebindings), named in that body by the member's declaration: a call's that closes a cycle, the one it closes on. A
		// mock world's loop members are rebound from the mock's loop levels instead
		// (`loopRebindings(of:functionName:cycleParameters:in:mockLoopLevels:ownFunctionArguments:enteredSlots:)`).
		var receivedFunctionNames = [VariantID: [DeclarationID: String]]()
		// The labels a type declares on some chain of calls from the mock or production root's body down to each variant,
		// the variant's own type among them and the root's not, made at the first ask by passing each type's labels down
		// every call until nothing changes.
		var labelsDeclaredOnChainsAbove: [Set<String>]?
		// The root body's `_received` function names of the mates in `madeAgain` that `body` wraps through no function of its
		// own, where no type declares any of their labels on a chain down to `body`: there the root's functions make again the
		// same mates the body's chains would.
		func rootReceivedFunctionNames(of madeAgain: [(member: DeclarationID, rebound: Property)], madeAgainIn body: VariantID) throws(NodeRecordRefusal) -> [DeclarationID: String] {
			let labelsAbove = labelsDeclaredOnChainsAbove ?? {
				var labels = [Set<String>](repeating: [], count: world.variantCount)
				var pending = [VariantID]()
				for variant in 0..<VariantID(world.variantCount) where variant != world.rootVariant {
					labels[Int(variant)] = world.scope(of: world.declaration(of: variant)).declaredLabels
					pending.append(variant)
				}
				while let caller = pending.popLast() {
					for callee in world.calls(of: caller) where !labels[Int(caller)].isSubset(of: labels[Int(callee)]) {
						labels[Int(callee)].formUnion(labels[Int(caller)])
						pending.append(callee)
					}
				}
				return labels
			}()
			labelsDeclaredOnChainsAbove = labelsAbove
			// Where a chain to the body declares the label of a mate the body would make again through the root's functions,
			// the root's function would make a mate the chain declares apart: that mate is made again through its own function,
			// as the line before made every mate. A mate whose label no chain to the body declares is the root's own, and is
			// made again through the root's function, which reads what the root's place reads: its own function would read the
			// body's declarations, which a type of the chain may declare again.
			let rootNames = receivedFunctionNames[world.rootVariant] ?? [:]
			let ownNames = receivedFunctionNames[body] ?? [:]
			let members = madeAgain.map(\.member).filter { rootNames[$0] != nil && ownNames[$0] == nil && world.property(of: $0).map { !labelsAbove[Int(body)].contains($0.label) } ?? false }
			return rootNames.filter { declaration, _ in members.contains(declaration) }
		}
		var parentByVariant = [VariantID: VariantID]()
		// Each call that closes a cycle on a member's function taking cycle parameters, outside a world built two ways, which
		// its body wraps through a `_received` function: the body, the member's declaration and the variant it closes on.
		var closersWrappedThroughReceivedFunctions = [(parent: VariantID, declaration: DeclarationID, callee: VariantID)]()
		// The names the seam's initializer binds for its builders and deferred parameters, which no name the tree gives a
		// loop may hide (`ScopeGenerator.namesReceivedFunctionsAvoid`).
		let namesBoundBySeam = seamHoles.map { GenerationWork.taking($0.namesBoundBySeam, by: nil) } ?? []
		// The property of a place that declares a builder function where a body holds it, as the tree's child does
		// (`ScopeGenerator.declaresBuilderFunction`): every property but an alias's, and a hole's only where it is not constant.
		func propertyDeclaringFunction(of variant: VariantID) -> Property? {
			let declaration = world.declaration(of: variant)
			guard let property = world.property(of: declaration) else { return nil }
			switch world.kind(of: declaration) {
			case .constant, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy:
				return property
			case .hole:
				return property.propertyType.isConstant ? nil : property
			case .alias:
				return nil
			}
		}
		// Each body's names for its `_received` functions and a boxed loop's box, claimed with underscores appended while a
		// name is taken, member by member in the order the body builds them, from every name in scope where they are declared
		// or read: the names
		// the seam binds, the builder functions the body's places declare, the enclosing functions a call beneath them closes
		// a cycle on, and the builder functions each loop member's places declare, with their `_received` names.
		var namesByBody = [VariantID: GeneratedNameAllocator]()
		func namesAvoided(inBodyOf body: VariantID) -> Set<String> {
			let loopMembers = Set(world.edgeFacts(from: world.declaration(of: body)).filter { $0.loop >= 0 }.map(\.child))
			var names = Set(namesBoundBySeam)
			var variantsClosedOnBeneath = Set<VariantID>()
			for entry in entries[Int(body)] {
				switch entry {
				case let .closer(closingOn: callee, _):
					variantsClosedOnBeneath.insert(callee)
				case let .place(callee):
					variantsClosedOnBeneath.formUnion(variantsClosedOn[Int(callee)])
					if let property = propertyDeclaringFunction(of: callee) {
						names.insert(functionNames?.functionName(of: callee) ?? ScopeGenerator.functionName(toBuildPropertyNamed: property.label))
					}
					guard loopMembers.contains(world.declaration(of: callee)) else { continue }
					for case let .place(memberPlace) in entries[Int(callee)] {
						guard let property = propertyDeclaringFunction(of: memberPlace) else { continue }
						let functionName = ScopeGenerator.functionName(toBuildPropertyNamed: property.label)
						names.insert(functionName)
						names.insert(ReservedName.receivedBuilderFunctionName(of: functionName))
					}
				}
			}
			for variant in variantsClosedOnBeneath {
				guard let property = world.property(of: world.declaration(of: variant)) else { continue }
				names.insert(functionNames?.closedOnFunctionName(of: variant, inBodyOf: body) ?? ScopeGenerator.functionName(toBuildPropertyNamed: property.label))
			}
			return names
		}
		// A fill's or dispatcher's function, which a call inside a fill refers to by name, is avoided too: every one the
		// records of the world's filled calls declare, made before these names by the claim walk
		// (`FilledCallRecordsMemo.fillAndDispatcherFunctionNames`), asked in turn rather than copied into each body's names.
		let fillAndDispatcherFunctionNames = (0..<DeclarationID(world.declarationCount)).contains { world.construction(of: $0) == .fill } ? filledCalls.fillAndDispatcherFunctionNames : []
		func claimName(_ base: String, inBodyOf body: VariantID) -> String {
			var names = namesByBody[body] ?? GeneratedNameAllocator(reserving: NamesConsultedInTurn([namesAvoided(inBodyOf: body), fillAndDispatcherFunctionNames]))
			let name = names.claim(base)
			namesByBody[body] = names
			return name
		}
		func nameReceivedFunctions() {
			for parent in [world.rootVariant] + postOrder {
				let loopEdges = world.edgeFacts(from: world.declaration(of: parent)).filter { $0.loop >= 0 }
				let loopMembers = Set(loopEdges.map(\.child))
				for entry in entries[Int(parent)] where !loopMembers.isEmpty {
					// A place's own function takes parameters only where a cycle closes on it. A call that closes a cycle receives
					// what the function it closes on receives, less what that function binds, its own wrapper made again among them:
					// it is wrapped through a function of its own, which makes again the mates its function takes
					// (`receivedFunctionRebindings(of:inBodyOf:)`).
					if case let .closer(closingOn: callee, building: closingDeclaration) = entry {
						// A call that closes a cycle on a member's function that takes cycle parameters is wrapped through a
						// `_received` function of the body's, as a place of the member is, which makes again first the mates whose
						// labels the function takes (`receivedFunctionRebindings(ofCloser:closingOn:inBodyOf:)`).
						guard !isBuiltTwoWays,
						      loopMembers.contains(closingDeclaration),
						      makesBuiltRecord[Int(closingDeclaration)],
						      !cycleParameters(of: callee).isEmpty,
						      receivedFunctionNames[parent]?[closingDeclaration] == nil,
						      let property = world.property(of: closingDeclaration)
						else { continue }
						let name = claimName(ReservedName.receivedBuilderFunctionName(of: functionNames?.functionName(of: callee) ?? ScopeGenerator.functionName(toBuildPropertyNamed: property.label)), inBodyOf: parent)
						receivedFunctionNames[parent, default: [:]][closingDeclaration] = name
						closersWrappedThroughReceivedFunctions.append((parent: parent, declaration: closingDeclaration, callee: callee))
						continue
					}
					guard case let .place(placed) = entry else { continue }
					parentByVariant[placed] = parent
					let declaration = world.declaration(of: placed)
					guard !variantsBetween[Int(placed)].isEmpty,
					      loopMembers.contains(declaration),
					      makesBuiltRecord[Int(declaration)],
					      !cycleParameters(of: placed).isEmpty,
					      let property = world.property(of: declaration)
					else { continue }
					// A world built two ways wraps its members below (`variantsWrappedThroughReceivedFunctions`). A body wraps a member
					// through one `_received` function, which a call closing on it and its place share, as a closer named after its
					// place does above.
					guard !isBuiltTwoWays, receivedFunctionNames[parent]?[declaration] == nil else { continue }
					let name = claimName(ReservedName.receivedBuilderFunctionName(of: functionNames?.functionName(of: placed) ?? ScopeGenerator.functionName(toBuildPropertyNamed: property.label)), inBodyOf: parent)
					receivedFunctionNames[parent, default: [:]][declaration] = name
				}
			}
		}
		nameReceivedFunctions()
		// A public mock's world binds its loops' payloads as a seam's tree does: every member's before the loop's first.
		func bindLoopsPayloads() throws {
			if bindsHolesPayloads, let seamHoles, !world.isMockWorld || world.mockRootNames.publicMock != nil {
				seamLoops = try Self.seamLoopPayloads(
					in: world,
					bodies: [world.rootVariant] + postOrder,
					entries: entries,
					seamHoles: seamHoles,
					heldInstanceProperties: heldInstanceProperties,
					functionName: { variant in
						functionNames?.functionName(of: variant) ?? world.property(of: world.declaration(of: variant)).map { ScopeGenerator.functionName(toBuildPropertyNamed: $0.label) } ?? ""
					},
					claimingName: { body, name in
						claimName(name, inBodyOf: body)
					},
				)
			}
		}
		try bindLoopsPayloads()
		// Where a member of a cycle is built two ways, today's tree closes the cycle on the first place of a member's type on
		// the path, which can be a place the plan holds outside the cycle, built as the call that enters it: the tree's
		// function for it takes the parameters the member's does, so the plan's place of that type does too, and the two
		// are one function (`twoWaysParameters(of:)`): the first member's, of the members of that type.
		var cycleVariantsByConcreteType = [TypeDescription: [VariantID]]()
		for variant in cycleVariants {
			cycleVariantsByConcreteType[world.scope(of: world.declaration(of: variant)).instantiable.concreteInstantiable, default: []].append(variant)
		}
		func entryParameters(of variant: VariantID) -> [TypeFactsParameter] {
			guard isBuiltTwoWays, cycleVariantIndex[Int(variant)] == nil, variant != world.rootVariant else { return [] }
			guard let firstMember = cycleVariantsByConcreteType[world.scope(of: world.declaration(of: variant)).instantiable.concreteInstantiable]?.first else {
				// A place outside the cycle whose type no member shares is a function of its own. Where a call closes a cycle on it
				// from beneath a declaration between of a label its tree reads (a lazy `model` built beneath `First` and again
				// beneath the `Second` its own tree builds, which declares `theme`), it takes that label, as today's tree's
				// function for it does, and its place and each call pass their own nearest declaration
				// (`twoWaysParameters(of:)`, which a call that closes on it passes too).
				return labelsDeclaredBetween[Int(variant)].isEmpty && !makesMatesAgainOutsideTheCycle(variant) ? [] : twoWaysParameters(of: variant)
			}
			return twoWaysParameters(of: firstMember)
		}
		// A place outside the cycle that a call closes a cycle on takes the parameters of its type's one function, the first
		// member's, while today's function for it takes each label a place between declares that its tree reads
		// (`cycleParameters(of:)`). Where that member's function takes no such label, as where every call closes on the place
		// outside the cycle and none on the member, the one function would capture the declaration above it, where the tree
		// passes each call's nearest: a type the cycle builds again would read another value. The world keeps its tree.
		if isBuiltTwoWays {
			for variant in 0..<Int32(world.variantCount) where variant != world.rootVariant && cycleVariantIndex[Int(variant)] == nil && !labelsDeclaredBetween[Int(variant)].isEmpty {
				let labelsTaken = Set(entryParameters(of: variant).map(\.property.label))
				guard cycleParameters(of: variant).allSatisfy({ labelsTaken.contains($0.property.label) }) else { throw NodeRecordRefusal.cycleVariantsPartitionApart }
			}
		}
		// A place outside the cycle of a world built two ways calls its type's one function, passing what the body around
		// it holds (`entryParameters(of:)`), and a variant on the cycle, or a call that closes a cycle on a place above, its
		// own. Where it is a member of a loop of builders whose function takes a label the loop makes again, today's tree
		// makes that label again at the top of the member's function or in its `_received` function, where the call would
		// pass what the body holds, `nil` before the mate is built. Such a member is wrapped through a `_received` function
		// that makes the mate again first, through the mate's own `_received` function, so each mate made again is wrapped
		// too: the rebindings of each member each body wraps, by its declaration.
		var receivedFunctionRebindingsByBody = [VariantID: [DeclarationID: [ClosingPlaceRecord]]]()
		// In a mock, the members each body wraps through a `_received` function whose call takes no level's overrides: the
		// variant it closes on takes none (`mockLoopLevelArgument(of:variant:in:levels:)`), so a loop rebinding of the
		// member hands it none either.
		var receivedFunctionsTakingNoLevelByBody = [VariantID: Set<DeclarationID>]()
		// The parameters a place's call of its function passes: a variant on the cycle's own, every other its type's.
		func parametersOfCall(of variant: VariantID) -> [TypeFactsParameter] {
			cycleVariantIndex[Int(variant)] == nil ? entryParameters(of: variant) : twoWaysParameters(of: variant)
		}
		// The members of `variant`'s loop it makes again whose labels its function takes as cycle parameters, each a call of
		// the member's own `_received` function in `parent`'s body, which the call reads as the nearest declarations of their
		// labels.
		func receivedFunctionRebindings(of variant: VariantID, inBodyOf parent: VariantID) throws -> [ClosingPlaceRecord] {
			let labels = Set(cycleParameters(of: variant).map(\.property.label))
			return try Self.receivedFunctionRebindings(
				of: zip(world.madeAgain(of: variant), world.madeAgainProperties(of: variant)).filter { labels.contains($0.1.label) }.map { (member: $0.0, rebound: $0.1) },
				named: receivedFunctionNames[parent] ?? [:],
				in: world,
			)
		}
		func rebindMatesOfClosersWrappedThroughReceivedFunctions() throws {
			for closer in closersWrappedThroughReceivedFunctions {
				let labels = Set(cycleParameters(of: closer.callee).map(\.property.label))
				var madeAgain = zip(world.madeAgain(of: closer.callee), world.madeAgainProperties(of: closer.callee)).filter { labels.contains($0.1.label) }.map { (member: $0.0, rebound: $0.1) }
				// A mate of the closer's loop in the body that the closed-on function takes as a cycle parameter is made again
				// first too, as the tree's `_received` function wraps each cycle argument that is a member of the same loop.
				for member in Set(world.edgeFacts(from: world.declaration(of: closer.parent)).filter { $0.loop >= 0 }.map(\.child)).sorted() where member != closer.declaration && !madeAgain.contains(where: { $0.member == member }) {
					guard let property = world.property(of: member), labels.contains(property.label) else { continue }
					madeAgain.append((member: member, rebound: property))
				}
				var rebindings = try Self.receivedFunctionRebindings(
					of: madeAgain,
					named: receivedFunctionNames[closer.parent] ?? [:],
					in: world,
				)
				// In a mock, each rebinding hands its mate's function what a call closing a cycle on it in the body hands it, which
				// the body reads (`receivedFunctionPlace(of:property:named:returning:rebindings:isSendable:typesDeclaredEscaping:in:)`).
				if let enteredSlots {
					for (index, (member, _)) in madeAgain.enumerated() {
						rebindings[index].passedArguments = Self.mockArgumentsOfCallClosingOn(member, labeled: rebindings[index].property.label, from: world.declaration(of: closer.parent), in: world, levels: mockLoopLevels, slots: enteredSlots)
					}
				}
				receivedFunctionRebindingsByBody[closer.parent, default: [:]][closer.declaration] = rebindings
				if world.isMockWorld, mockLoopLevels.takingLevel.contains(closer.declaration), Self.mockLoopLevelArgument(of: closer.declaration, variant: closer.callee, in: world, loopsOfBuilders: world.loopsOfBuilders, levels: mockLoopLevels) == nil {
					receivedFunctionsTakingNoLevelByBody[closer.parent, default: []].insert(closer.declaration)
				}
			}
		}
		try rebindMatesOfClosersWrappedThroughReceivedFunctions()
		func wrapMatesMadeAgainThroughReceivedFunctions() throws {
			for parent in [world.rootVariant] + postOrder where isBuiltTwoWays {
				let parentDeclaration = world.declaration(of: parent)
				let loopMembers = Set(world.edgeFacts(from: parentDeclaration).filter { $0.loop >= 0 }.map(\.child))
				// Each call of a member of the body's loops: what it makes again whose label its call passes, and its variant
				// where the body places it.
				var callsByDeclaration = [DeclarationID: (madeAgain: [(member: DeclarationID, rebound: Property)], placed: VariantID?)]()
				var members = [DeclarationID]()
				for entry in entries[Int(parent)] {
					switch entry {
					case let .place(placed):
						let declaration = world.declaration(of: placed)
						guard loopMembers.contains(declaration) else { continue }
						let labels = Set(parametersOfCall(of: placed).map(\.property.label))
						let madeAgain = zip(world.madeAgain(of: placed), world.madeAgainProperties(of: placed)).filter { labels.contains($0.1.label) }.map { (member: $0.0, rebound: $0.1) }
						callsByDeclaration[declaration] = (madeAgain, placed)
						if !madeAgain.isEmpty {
							members.append(declaration)
						}
					case let .closer(closingOn: callee, building: declaration):
						// Today's tree wraps a call that closes a cycle on a member's place above through a `_received` function of the
						// body's, which makes again the members of the body's loops whose labels the function takes.
						guard cycleVariantIndex[Int(callee)] != nil else { continue }
						let labels = Set(twoWaysParameters(of: callee).map(\.property.label))
						var madeAgain = !loopMembers.contains(declaration) ? [] : loopMembers.sorted().compactMap { member in
							world.property(of: member).flatMap { labels.contains($0.label) ? (member: member, rebound: $0) : nil }
						}
						// A call no mate of the body's loops wraps, closing on a member whose function takes a label it makes again at
						// its top, where today's tree re-enters the function, which makes the mate again on every lap, is wrapped
						// through a `_received` function that makes those mates again first, through their own functions: the call
						// hands the function what the tree's function makes, never the mates the body holds. The body is one for
						// every chain that reaches it, so a chain the tree builds beneath another place of the member's type, one that
						// makes no mate again, is handed a builder made again too, where the tree's hands it the one above: a builder
						// holds nothing, so either one builds the same values from the same function and captures. A mate made again
						// is always a builder: a loop of received values through a `LazilyInstantiated` is a dependency cycle
						// validation rejects (`DependencyTreeGenerator+Errors.swift`, "A lazily instantiated dependency is created once").
						if madeAgain.isEmpty {
							madeAgain = zip(world.madeAgain(of: callee), world.madeAgainProperties(of: callee)).filter { labels.contains($0.1.label) }.map { (member: $0.0, rebound: $0.1) }
						}
						callsByDeclaration[declaration] = (madeAgain, nil)
						if !madeAgain.isEmpty {
							members.append(declaration)
						}
					}
				}
				var wrapped = Set(members)
				var next = 0
				while next < members.count {
					guard let call = callsByDeclaration[members[next]] else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
					// A mate outside the body's loops is made again through its own function, which no call of the body wraps.
					for (mate, _) in call.madeAgain where loopMembers.contains(mate) && wrapped.insert(mate).inserted {
						members.append(mate)
					}
					next += 1
				}
				// A call of a seam that is a member makes its mates again before its guard (`seamCallRecord`) and takes no cycle
				// parameter, so no `_received` function wraps it: a mate's `_received` function makes it again through its own
				// function, as the tree does.
				members.removeAll { !world.isMockWorld && kinds[Int($0)] == .seamCall }
				for declaration in members {
					guard let call = callsByDeclaration[declaration],
					      let property = world.property(of: declaration),
					      receivedFunctionNames[parent]?[declaration] == nil,
					      makesBuiltRecord[Int(declaration)]
					else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
					let name = claimName(ReservedName.receivedBuilderFunctionName(of: ScopeGenerator.functionName(toBuildPropertyNamed: property.label)), inBodyOf: parent)
					receivedFunctionNames[parent, default: [:]][declaration] = name
					if let placed = call.placed {
						parentByVariant[placed] = parent
					}
				}
				// A mate the body's own function takes as a parameter in the very form its rebinding would make, under a label the
				// body's type does not declare, is handed on as the body's caller handed it: that is the label's nearest
				// declaration at the call that closes the cycle, which 2.4.5's tree hands the mate's reader. Made again, the
				// mate's function would read the body's own declarations, such as a `Screen`'s `badge`, where the mate was
				// declared above the body (loop mates chain draw, `Row` declaring every mate's label). Read once per body.
				// A mate the body's type receives only if available, which the body's function takes in its optional form, is
				// handed on the same way where the mate's function takes the wrapper itself: the rebinding tries first what the
				// body's caller handed, and makes the mate again only where it handed `nil`, where no declaration of the label is
				// above the body (loop mates chain draw seeds 27, 122 and 2624, whose `Screen` receives `otherPanelBuilder` only if
				// available: made again, the `Panel` it builds a lap below reads that `Screen`'s `badge`, where 2.4.5's reads the
				// root's). Read in the same pass over the body's own dependencies.
				let (matesHandedOn, matesTriedFirst, labelsBodyDeclares): (Set<Property>, Set<Property>, Set<String>) = {
					guard !members.isEmpty, parent != world.rootVariant else { return ([], [], []) }
					let dependencies = world.scope(of: parentDeclaration).instantiable.dependencies
					GenerationWork.record(dependencies.count, by: .readingLabelsOfBodiesWrappingMates)
					let labelsBodyDeclares = Set(Self.labelsDeclared(by: parentDeclaration, in: world))
					let labelsBodyReceivesIfAvailable = Set(dependencies.compactMap { $0.source == .received(onlyIfAvailable: true) ? $0.property.label : nil })
					let mates = twoWaysParameters(of: parent).filter { !$0.readsInstanceOfWrapper && $0.generatorProperty == nil && !labelsBodyDeclares.contains($0.property.label) }.map(\.property)
					let triedFirst = mates.filter { $0.typeDescription.isOptional && labelsBodyReceivesIfAvailable.contains($0.label) }.map { Property(label: $0.label, typeDescription: $0.typeDescription.unwrapped) }
					return (Set(mates), Set(triedFirst), labelsBodyDeclares)
				}()
				// The member each rebinding makes again, by the rebinding's index, for the pass below.
				var reboundMembersByDeclaration = [DeclarationID: [DeclarationID]]()
				for declaration in members {
					guard let call = callsByDeclaration[declaration] else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
					// A mock's member that takes its level's overrides makes its mates again from them at the top of its own function,
					// which takes none of them its type declares (`cycleParameters(of:)`): its `_received` function makes only the one
					// mate its type does not declare again, at the caller's place. But a place outside
					// the cycle calls its type's one function, the first member's (`entryParameters(of:)`), which takes the mates where
					// that member takes no level: its `_received` function makes them again, as any member's does, or the call would
					// pass a mate not built yet.
					let takesLevel = world.isMockWorld && mockLoopLevels.takingLevel.contains(declaration)
					let callsFunctionTakingMates = takesLevel && call.placed.flatMap { placed in
						cycleVariantIndex[Int(placed)] == nil ? cycleVariantsByConcreteType[world.scope(of: declaration).instantiable.concreteInstantiable]?.first : nil
					}.map { !mockLoopLevels.takingLevel.contains(world.declaration(of: $0)) } ?? false
					// Its `_received` function makes again, at the caller's place, the one mate it takes from its callers
					// (`undeclaredMateLabel(of:)`), which its function no longer makes at its top.
					let undeclaredLabel = takesLevel && !callsFunctionTakingMates ? call.placed.map { undeclaredMateLabel(of: $0) } ?? undeclaredMateLabel(of: declaration, makingAgain: call.madeAgain) : nil
					let madeAgain = (takesLevel && !callsFunctionTakingMates ? call.madeAgain.filter { $0.member != declaration && $0.rebound.label == undeclaredLabel } : call.madeAgain).filter { !matesHandedOn.contains($0.rebound) }
					// A mate the body wraps through no `_received` function of its own, which the root's body wraps through one,
					// is made again through the root's: its own function can take its own wrapper as a parameter, which a
					// rebinding of it would have nothing to pass for, where today's tree calls the root's function, which makes
					// the root's builders again at its top (graph fuzzer seed 30000495). Only a mate whose label no other
					// type declares on a chain down to the body: a chain beneath another declaration of it makes that
					// declaration's mates again, which the root's function would not (`rootReceivedFunctionNames(of:madeAgainIn:)`).
					var rebindings = try Self.receivedFunctionRebindings(of: madeAgain, named: (makesMatesThroughRootFunctions ? try rootReceivedFunctionNames(of: madeAgain, madeAgainIn: parent) : [:]).merging(receivedFunctionNames[parent] ?? [:]) { $1 }, in: world)
					// Only where the mate's function takes a label the body declares: then the `_received` function reads the body's
					// declarations, so it is declared inside the body's function, which holds what its caller handed. A mate that
					// reads nothing of the body is made again from above alike, and its `_received` function may be declared above
					// the body, where no such parameter is in scope (seeds 17 and 22 of the draw: `Screen` receiving its `badge`).
					// Where each function is declared is not known here: the layout places functions after the records are built,
					// from the reads the records give it (`TypeKeyLayout.computePlacement()`), these rebindings' among them, so the
					// rule asks what forces the function into the body, not where the layout puts it.
					// A renamed mate (`rebindsRenameAs`) is left out, a deliberate gap: it binds the label the body renames, and no
					// graph of the loop mates draws or their sets has a body that receives a renamed mate only if available, so
					// whether it needs what the caller handed tried first is not shown. Stated also where
					// `receivedFunctionRebindings(of:named:in:)` sets the rename.
					for (index, (member, _)) in madeAgain.enumerated() where rebindings[index].rebindsRenameAs == nil && matesTriedFirst.contains(rebindings[index].property) {
						let readsBodysDeclarations = cycleVariantsByConcreteType[world.scope(of: member).instantiable.concreteInstantiable]?.first.map { variant in
							let parameters = twoWaysParameters(of: variant)
							GenerationWork.record(parameters.count, by: .readingParametersOfMatesTriedFirst)
							return parameters.contains { labelsBodyDeclares.contains($0.property.label) }
						} ?? false
						if readsBodysDeclarations {
							rebindings[index].wrapperValueTriedFirst = rebindings[index].property.label
						}
					}
					// A call of a seam among the mates is made again through its own function, declared where its place is in the body.
					for (index, (member, _)) in madeAgain.enumerated() where !world.isMockWorld && kinds[Int(member)] == .seamCall {
						rebindings[index].callsFunctionDeclaredWhereItsPlaceIs = true
					}
					// In a mock, each rebinding hands its mate's function what a call closing a cycle on it in the body hands it. A
					// member that makes itself again calls its own `_received` function, which also takes what it hands that rebinding
					// named apart (`receivedFunctionPlace(of:property:named:returning:rebindings:isSendable:typesDeclaredEscaping:bindsNothing:in:)`):
					// the same values, as each level of the recursion closes on the same call.
					if let enteredSlots {
						// A mate such a member makes again through a `_received` function of its own that takes its level's overrides is
						// handed the level its place in the body is handed.
						for (index, (member, _)) in madeAgain.enumerated() where callsFunctionTakingMates && member != declaration && receivedFunctionNames[parent]?[member] != nil {
							if let levelArgument = Self.mockLoopLevelArgument(of: member, variant: callsByDeclaration[member]?.placed, in: world, loopsOfBuilders: world.loopsOfBuilders, levels: mockLoopLevels) {
								// The mate's function takes its own overrides too where it takes them of its level's (`mockLoopRebindingArguments`),
								// read of the level its place in the body is handed.
								rebindings[index].passedArguments = Self.mockLoopRebindingArguments(of: member, level: levelArgument, readingLevelAs: levelArgument.value, reboundIn: declaration, in: world, levels: mockLoopLevels, slots: enteredSlots)
							}
						}
						for (index, (member, _)) in madeAgain.enumerated() where receivedFunctionNames[parent]?[member] == nil || member == declaration || takesLevel && !callsFunctionTakingMates {
							let label = rebindings[index].property.label
							let closing = Self.mockArgumentsOfCallClosingOn(member, labeled: label, from: parentDeclaration, in: world, levels: mockLoopLevels, slots: enteredSlots)
							rebindings[index].passedArguments = member == declaration ? closing + closing.map { argument in
								PassedArgument(parameterName: Self.receivedFunctionParameterName(of: argument, rebinding: label), type: argument.type, value: argument.value, staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
							} : closing
						}
					}
					receivedFunctionRebindingsByBody[parent, default: [:]][declaration] = rebindings
					reboundMembersByDeclaration[declaration] = madeAgain.map(\.member)
				}
				// A mate that a member's `_received` function makes again at the caller's place makes again, in its own `_received`
				// function, the mates it takes from its callers in turn: the member's function hands it, for each, what it holds of
				// that mate: its own parameters for itself, the ones named apart for another. The pass copies the arguments the
				// body's rebindings already hold, found by the mate's declaration (`reboundMembersByDeclaration`), so it counts one
				// step per argument the body's `_received` calls write.
				if world.isMockWorld, var byDeclaration = receivedFunctionRebindingsByBody[parent] {
					let original = byDeclaration
					for (declaration, rebindings) in original.sorted(by: { $0.key < $1.key }) where mockLoopLevels.takingLevel.contains(declaration) {
						let ownLabel = world.property(of: declaration)?.label
						var patched = rebindings
						for index in patched.indices where patched[index].property.label != ownLabel {
							guard let mateDeclaration = reboundMembersByDeclaration[declaration]?[index], let mateRebindings = original[mateDeclaration] else { continue }
							for mateRebinding in mateRebindings where mateRebinding.property.label != patched[index].property.label {
								for argument in mateRebinding.passedArguments where argument.value != .passedArgument(argument.parameterName) {
									let held = mateRebinding.property.label == ownLabel ? argument.parameterName : Self.receivedFunctionParameterName(of: argument, rebinding: mateRebinding.property.label)
									GenerationWork.record(1, by: .handingMatesOfMatesOn)
									patched[index].passedArguments.append(PassedArgument(parameterName: Self.receivedFunctionParameterName(of: argument, rebinding: mateRebinding.property.label), type: argument.type, value: .passedArgument(held), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions))
								}
							}
						}
						byDeclaration[declaration] = patched
					}
					receivedFunctionRebindingsByBody[parent] = byDeclaration
				}
			}
		}
		try wrapMatesMadeAgainThroughReceivedFunctions()
		// What the body of `variant` reads as a wrapper's instance, where a call in it closes a cycle: its function's, but for
		// the labels it declares itself, whose own declarations are nearer.
		func instancePropertiesInBody(of variant: VariantID) -> Set<Property> {
			let scope = world.scope(of: world.declaration(of: variant))
			return instancePropertiesReadInFunction[Int(variant)].filter { !scope.declaredLabels.contains($0.label) }.union(scope.declaredLazilyInstantiatedInstanceProperties)
		}
		// Each call of a function passes each parameter what the nearest declaration of its label at the call is: the place's
		// own call what the body around it holds, and a call that closes a cycle on it what the body holding that call holds,
		// so a call that holds the wrapper and another that holds the value each pass their own.
		// A parameter whose label nothing above the call answers with a form it reads is passed `nil`, as today's tree passes
		// it, unless a function the call is in, nearer than that label's nearest declaration, takes the label as its
		// parameter.
		func cycleArguments(of variant: VariantID, holding instanceProperties: Set<Property>, at call: CallIntoCycle, inBodyOf callingVariant: VariantID) -> [PlaceRead] {
			let arguments = Self.cycleArguments(
				of: cycleParameters(of: variant),
				lazilyInstantiatedInstanceProperties: instanceProperties,
			).map { argumentReadingNameSeen($0, byCallOf: variant, inBodyOf: callingVariant) }.map { world.isMockWorld && callingVariant >= 0 ? argumentReadingNameApart($0, inBodyOf: callingVariant) : $0 }
			return arguments.map { argumentPassingNilWhereNothingIsAvailable($0, at: call, inBodyOf: callingVariant, parameters: cycleParameters(of:)) }
		}
		// Today's tree passes `nil` for a parameter whose label a receive only if available reads where the nearest
		// declaration at the call is still being built or provides no form the receive reads, unless a function between
		// holds the label as its parameter (`Scope.cycleArgumentBinding`): `parameters` are the parameters each function
		// between takes. A label the root's body declares, or the walk declares nowhere above the call, is left to the
		// layout, which finds what the root's own declarations around the walk hold of it, as a seam's world holds its fill's
		// parameters: a place several bodies share records the label as its first call saw it, which another call need not.
		// ZZ throwaway: a body that holds no re-entry of a kind (one blocked there) passes `nil` for it.
		func zzNilWhileHeld(callOf callee: VariantID, isTwin: Bool, inBodyOf caller: VariantID) -> (always: Set<String>, beside: [String: String]) {
			var always = Set<String>()
			var beside = [String: String]()
			guard usesReentries, let unneeded = unneededBeside[ZZFunction(variant: callee, isTwin: isTwin)] else { return (always, beside) }
			let function = ZZFunction(variant: caller, isTwin: caller == twinBody)
			let held = heldByFunction[function] ?? []
			let taken = reentriesTaken(inBodyOf: caller)
			for (kind, kinds) in unneeded where !kinds.isEmpty && !(isTwin && witnessesByVariant[Int(callee)].contains(kind)) {
				let name = reentryName(of: reentryKinds[kind])
				if !kinds.isDisjoint(with: held) {
					always.insert(name)
				} else {
					let names = kinds.sorted().map { reentryKinds[$0] }.filter { taken.contains($0) }.map(reentryName(of:))
					if !names.isEmpty {
						beside[name] = names.map { "\($0) == nil" }.joined(separator: " && ")
					}
				}
			}
			return (always, beside)
		}
		func argumentPassingNilForReentryNotHeld(_ argument: PlaceRead, inBodyOf callingVariant: VariantID, alwaysNil: Set<String> = []) -> PlaceRead {
			if alwaysNil.contains(argument.label) {
				return PlaceRead(argumentLabel: argument.argumentLabel, label: argument.label, property: argument.property, source: .nil)
			}
			guard usesReentries, argument.label.contains("_reenter"), let kind = reentryKinds.first(where: { reentryName(of: $0) == argument.label }), reentryKind(of: callingVariant) != kind, !reentriesTaken(inBodyOf: callingVariant).contains(kind) else { return argument }
			return PlaceRead(argumentLabel: argument.argumentLabel, label: argument.label, property: argument.property, source: .nil)
		}
		func argumentPassingNilWhereNothingIsAvailable(_ argument: PlaceRead, at call: CallIntoCycle, inBodyOf callingVariant: VariantID, parameters: (VariantID) -> [TypeFactsParameter]) -> PlaceRead {
			guard let nearestDeclaration = nearestDeclarations[call]?[argument.label], nearestDeclaration.depth > 0, argument.property.typeDescription.isOptional, followedLabels.contains(argument.label), !(nearestDeclaration.property.map { ScopeGenerator.provides($0, aFormReadBy: argument.property) } ?? false) else { return argument }
			var frame = callingVariant
			while frame >= 0, walkDepth[Int(frame)] > nearestDeclaration.depth {
				guard !parameters(frame).contains(where: { $0.property.label == argument.label }) else { return argument }
				frame = walkParent[Int(frame)]
			}
			// A builder's function makes its own builder again, so a call inside it of a builder label still being built is
			// handed that builder, as the tree hands it.
			guard frame < 0 || walkDepth[Int(frame)] < nearestDeclaration.depth || !(world.property(of: world.declaration(of: frame)).map { $0.label == argument.label && ($0.propertyType.isInstantiator || $0.propertyType.isErasedInstantiator) && ScopeGenerator.provides($0, aFormReadBy: argument.property) } ?? false) else { return argument }
			return PlaceRead(argumentLabel: argument.argumentLabel, label: argument.label, property: argument.property, source: .nil)
		}
		// A call of a variant whose calls see the argument's label under different names apart
		// (`MockNamesReadApart.labelsReadSeenApart`), or that takes the label for a reader beneath it
		// (`labelsTakenForCalleesBeneath`), passes the name apart the body it is made in sees for the parameter's form, or
		// for its unwrapped form, which the mock root binds a value of where the parameter is optional; a body that sees none
		// passes the label, its nearest declaration. The root's body sees the mock root's names. A body whose function takes
		// the label as a parameter sees that parameter, which the call passes: the function serves calls beneath other
		// declarations of the label, whose names apart its first call's body does not see (rr319's
		// `mock-holder-reader-gets-root-lazy-value`: a `Middle` built beneath the root and beneath a `Holder` that declares
		// the lazy `routeValue` a `Reader` beneath `Middle` receives only if available).
		func argumentReadingNameSeen(_ argument: PlaceRead, byCallOf variant: VariantID, inBodyOf callingVariant: VariantID) -> PlaceRead {
			// A call of a variant above a rename or constant that reads the label itself passes it too, unless the body it is
			// made in takes the label as a parameter, which is what that body sees (`labelsReadAsCallersParameter`).
			// Not where the body's own type has a dependency of the label that provides no form the call reads: the body's name
			// is that dependency, so the call reads what the mock root names apart, as the walk does.
			let callingTypeDeclaresLabelInAnotherForm = callingVariant >= 0 && world.scope(of: world.declaration(of: callingVariant)).instantiable.dependencies.contains { $0.property.label == argument.label && !ScopeGenerator.provides($0.property, aFormReadBy: argument.property) }
			let takesLabelAsParameter = callingVariant >= 0 && !callingTypeDeclaresLabelInAnotherForm && cycleParameters(of: callingVariant).contains { $0.property.label == argument.label }
			let isReadByCallersParameter = recordMaker.labelsReadAsCallersParameter.values.contains { $0.contains(argument.label) } && !takesLabelAsParameter
			// A body that takes the label as a parameter providing the form the call passes sees that parameter, its nearest
			// declaration, whatever the mock root names apart above it, as the walk's function reads its own parameter.
			// Only in a world with cycles, whose functions take their cycle parameters: in a mock world without one, a function
			// takes such a label only where its body reads it (`labelsTakenForCalleesBeneath`), so its body may have no such name,
			// and the call passes what the mock root names apart, as the walk does.
			let callingVariantIsRoot = callingVariant < 0 || callingVariant == world.rootVariant
			if !callingVariantIsRoot, world.cycleFacts != nil, !callingTypeDeclaresLabelInAnotherForm, cycleParameters(of: callingVariant).contains(where: { $0.property.label == argument.label && ScopeGenerator.provides($0.property, aFormReadBy: argument.property) }) {
				return argument
			}
			// The root's body sees a lazy wrapper `mock()` makes of a value it takes under the wrapper's name apart: a call there
			// that passes the wrapper passes that name, as the walk's root passes it, where its label names the value.
			let passesWrapperRootNamesApart = callingVariantIsRoot
				&& argument.property.typeDescription.unwrapped.lazilyInstantiatedInstanceType != nil
				&& mockNamesReadApart.namesApartSeenInBodies[world.rootVariant]?[argument.label]?[argument.property.typeDescription] != nil
			let isSeenApart = (mockNamesReadApart.labelsReadSeenApart[variant]?.contains(argument.label) == true || labelsTakenForCalleesBeneath[variant]?.contains { $0.label == argument.label } == true) && !takesLabelAsParameter
			guard isSeenApart || isReadByCallersParameter || passesWrapperRootNamesApart,
			      let names = mockNamesReadApart.namesApartSeenInBodies[callingVariant >= 0 ? callingVariant : world.rootVariant]?[argument.label],
			      let name = [argument.property.typeDescription, argument.property.typeDescription.unwrapped].lazy.compactMap({ names[$0] }).first
			else { return argument }
			return PlaceRead(argumentLabel: argument.argumentLabel, label: name, property: Property(label: name, typeDescription: argument.property.typeDescription), source: .binding(label: name), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
		}
		// A mock's call of a variant of a member built two ways, made beneath a type whose dependency `mock()` takes as a
		// parameter named apart, which no declaration nearer the call hides, hands that parameter, as the walk routes the receives beneath the type to it
		// (`ScopeGenerator.routingReceives(of:toParametersNamed:in:)`), so the call reads no binding a variant's body would
		// take as a parameter it does not declare.
		func argumentReadingNameApart(_ argument: PlaceRead, inBodyOf callingVariant: VariantID) -> PlaceRead {
			guard argument.source == .binding(label: argument.label) else { return argument }
			var frame = callingVariant
			while frame >= 0 {
				let declaration = world.declaration(of: frame)
				guard !cycleParameters(of: frame).contains(where: { $0.property.label == argument.label }) else { return argument }
				// A receive the frame binds again under its label at the top of its builder function is the nearest declaration
				// of the label there, which the call reads, as a call beneath the walk's rebinding reads it.
				guard !mockNamesReadApart.receivesBoundAgain[Int(frame)].contains(where: { $0.property.label == argument.label && ScopeGenerator.provides($0.property, aFormReadBy: argument.property) }) else { return argument }
				for (property, name) in Self.uncoveredArgumentNames(of: declaration, in: world) where property.label == argument.label && ScopeGenerator.provides(property, aFormReadBy: argument.property) {
					return PlaceRead(argumentLabel: argument.argumentLabel, label: name, property: Property(label: name, typeDescription: argument.property.typeDescription), source: .binding(label: name), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
				}
				guard !world.scope(of: declaration).declaredLabels.contains(argument.label) else { return argument }
				frame = Int(frame) < walkParent.count ? walkParent[Int(frame)] : -1
			}
			return argument
		}
		// A production world with no hole and no fill passes `nil` at each call that answers a read only if available `nil`
		// where another call of the callee's one function answers it otherwise (`labelsPassedNil(byCallOf:from:atEdge:in:)`). A
		// world with one writes the places beneath it from its sites' code, which passes `nil` itself.
		let passesNilPerCall = !world.isMockWorld && !(0..<Int32(world.declarationCount)).contains { declaration in
			world.kind(of: declaration) == .hole || world.edgeFacts(from: declaration).contains(where: \.isFill)
		}
		// For each type built alike, inside a `@Sendable` function or not, whose variants one function may serve, the labels
		// some variant's calls answer otherwise than `nil` (`labelsPassedNil(byCallOf:from:atEdge:in:labelsAnsweredByVariantsBuiltAlike:)`):
		// folded once, linear in the reads of the world's variants, and only for a world with a call that hands on a `nil`.
		// A copy's `@Sendable` mark is this world's own (`NodeRecordWholeWorldFacts.sendableMarkOfOwnCalls(_:)`), never the
		// mark joined over every mock world, which a row decided while the set of worlds grows must not read.
		func builtAlike(_ variant: VariantID) -> BuiltAlike? {
			world.wholeWorld?.sendableMarkOfOwnCalls(variant).map { BuiltAlike(builtType: world.builtType(of: world.declaration(of: variant)), isSendable: $0) }
		}
		var foldedLabelsAnsweredByVariantsBuiltAlike: [BuiltAlike: Set<WorldLabelID>]?
		func labelsAnsweredByVariantsBuiltAlike() -> [BuiltAlike: Set<WorldLabelID>] {
			if let foldedLabelsAnsweredByVariantsBuiltAlike {
				return foldedLabelsAnsweredByVariantsBuiltAlike
			}
			var labels = [BuiltAlike: Set<WorldLabelID>]()
			for variant in 0..<Int32(world.variantCount) {
				let declaration = world.declaration(of: variant)
				guard let key = builtAlike(variant) else { continue }
				for (position, read) in world.reads(of: declaration).enumerated() where !world.callAnswers(of: variant, at: position).subtracting(.nilValue).isEmpty {
					labels[key, default: []].insert(world.read(read).label)
				}
			}
			foldedLabelsAnsweredByVariantsBuiltAlike = labels
			return labels
		}
		// What a later place of `callee`, the `entry`th of `variant`'s body, passes apart from the place the first call made,
		// for each label the callee's tree receives only if available that the two callers answer apart: `nil` where the first
		// call passes what it sees and this one sees nothing, and this call's own argument where the first call passes `nil`
		// or another declaration (the function takes such a label, `labelsOnlyLaterCallsDeclare`). A label the callee's function captures rather than
		// takes the one place cannot answer, and the world keeps its tree.
		func laterPlaceArguments(of callee: VariantID, inBodyOf variant: VariantID, entry: Int) throws(NodeRecordRefusal) -> (labelsPassedNil: Set<String>, argumentsRead: [PlaceRead]) {
			// In a mock world with no cycle, no walk records the declarations a place sees, and a function that takes the labels
			// its calls see apart (`cycleParameters(of:)`, a configured constant's among them) is handed, at each later place,
			// the name the body that place is in sees, where it differs from the first call's (corpus seed 4465's `S4465_T3`,
			// whose call inside `S4465_T2` reads the parameter `mock()` takes for `S4465_T2`'s uncovered `t0`, while the
			// root's call reads the override).
			if world.isMockWorld, world.cycleFacts == nil, nearestDeclarations[.firstCall(of: callee)] == nil, !cycleParameters(of: callee).isEmpty {
				let firstArguments = cycleArguments(of: callee, holding: instancePropertiesAtCall[Int(callee)], at: .firstCall(of: callee), inBodyOf: walkParent.isEmpty ? -1 : walkParent[Int(callee)])
				let arguments = cycleArguments(of: callee, holding: instancePropertiesInBody(of: variant), at: .laterPlace(inBodyOf: variant, entry: entry), inBodyOf: variant)
				// A place passes `nil` for the label it builds (as its first call does), and where one call passes `nil` the
				// labels each call answers `nil` say so already: only a name apart differs here.
				let ownLabel = world.property(of: world.declaration(of: callee))?.label
				return ([], zip(firstArguments, arguments).compactMap { first, argument in
					guard argument.argumentLabel != ownLabel, argument.source != first.source, argument.source != .nil, first.source != .nil else { return nil }
					return argument
				})
			}
			// The mock root's call of a variant whose first call is in another body, in a world with cycle facts, passes the
			// name the root's body sees for each parameter where it names it apart from the first call's, such as the wrapper
			// `mock()` binds apart around an override (`MockNamesReadApart.namesApartSeenInBodies`), which the layout's look-up
			// of the label at the root would not find in the form the parameter reads (read review D-5: `T4`, first called
			// beneath `T2`'s own lazy `v1`, and by the root, which binds `v1_lazilyInstantiated`). The walk records no
			// declarations for the root's body, which `nearestDeclarations` below needs.
			if world.isMockWorld, variant == world.rootVariant, walkParent.indices.contains(Int(callee)), walkParent[Int(callee)] != world.rootVariant, !cycleParameters(of: callee).isEmpty {
				let firstArguments = cycleArguments(of: callee, holding: instancePropertiesAtCall[Int(callee)], at: .firstCall(of: callee), inBodyOf: walkParent[Int(callee)])
				let arguments = cycleArguments(of: callee, holding: instancePropertiesInBody(of: variant), at: .laterPlace(inBodyOf: variant, entry: entry), inBodyOf: variant)
				return ([], zip(firstArguments, arguments).compactMap { first, argument in
					guard argument.label != argument.argumentLabel, argument.source != first.source, argument.source != .nil, first.source != .nil else { return nil }
					return argument
				})
			}
			guard let seen = nearestDeclarations[.laterPlace(inBodyOf: variant, entry: entry)], let seenFirst = nearestDeclarations[.firstCall(of: callee)] else { return ([], []) }
			let parameters = Set(cycleParameters(of: callee).map(\.property.label))
			var labels = Set<String>()
			var argumentsRead = [PlaceRead]()
			// A label the callee takes under the name the mock root binds its wrapper apart (`cycleParameters(of:)`) is passed
			// under that name.
			for label in followedLabelsReceived[Int(callee)].keys.sorted() where seen[label]?.property != seenFirst[label]?.property {
				let name = parameters.contains(label) ? label : mockNamesReadApart.wrapperArgumentNames[Int(callee)].filter { $0.key.label == label && parameters.contains($0.value) }.map(\.value).min()
				guard let name,
				      let firstArgument = cycleArguments(of: callee, holding: instancePropertiesAtCall[Int(callee)], at: .firstCall(of: callee), inBodyOf: walkParent[Int(callee)]).first(where: { $0.label == name }),
				      let argument = cycleArguments(of: callee, holding: instancePropertiesInBody(of: variant), at: .laterPlace(inBodyOf: variant, entry: entry), inBodyOf: variant).first(where: { $0.label == name })
				else { throw .onlyIfAvailableAnsweredApart }
				if argument.source == .nil, firstArgument.source != .nil {
					labels.insert(name)
				} else if argument.source != firstArgument.source {
					argumentsRead.append(argument)
				}
			}
			return (labels, argumentsRead)
		}
		// ZZ throwaway: what a call of a loop's function adds to a body, which no route to the body changes: made once for
		// every route the body is placed on.
		var zzPlacedCalls = [ZZPlacedCall: [GeneratedCode]]()
		var zzCalls = [(caller: VariantID, callee: VariantID, bindsNode: Bool)]()
		// `placesOnPath` holds the places of the children placed once for each path (`placesOfHolesOnSeveralPaths`) at the
		// path the body is made at.
		func body(of variant: VariantID, placesOnPath: [VariantID: PlaceOnPath] = [:]) throws -> (children: [GeneratedCode], childPlaces: [(declaration: DeclarationID, variant: VariantID, place: GeneratedCode)], escaping: Set<TypeDescription>, closedOnFromSendableFunction: Set<VariantID>, closedOn: Set<VariantID>) {
			let indentation = variant == world.rootVariant ? TypeKeyBody.rootStatementIndentation : ScopeGenerator.standardIndent
			var children = [GeneratedCode]()
			// A place that captures labels binds them first, of the place its function returned to or entered.
			if cycleVariantIndex[Int(variant)] != nil, let captured = capturedParameters(of: variant) {
				for place in Self.capturedLabelBindings(of: captured, declaredBy: world.declaration(of: variant), in: world) {
					children.append(.indented(place, by: indentation))
				}
			}
			// ZZ throwaway: a variant of a public mock's loop binds the wrapper that enters it again, of its own parameters.
			if let kind = reentryKind(of: variant), let ownIndex = cycleVariantIndex[Int(variant)], case var .closer(selfCall) = try Self.callPlaceRecord(callingVariant: ownIndex, of: world.declaration(of: variant), cycleArguments: Self.cycleArguments(of: parametersOfFunction(variant, isTwin: variant == twinBody), lazilyInstantiatedInstanceProperties: instancePropertiesInBody(of: variant)), from: variant, in: world, enteredSlots: enteredSlots) {
				if variant == twinBody {
					selfCall.targetVariant = cycleVariants.count + twinIndexByVariant[Int(variant)]
				}
				if selfCall.property.typeDescription != kind.typeDescription {
					var wrapped = ClosingPlaceRecord(property: Property(label: selfCall.property.label, typeDescription: kind.typeDescription), isErased: false, isExtension: selfCall.isExtension, closedOnFunctionName: selfCall.closedOnFunctionName, forwardedProperties: selfCall.forwardedProperties, cycleArguments: selfCall.cycleArguments, passedArguments: selfCall.passedArguments, targetVariant: selfCall.targetVariant)
					wrapped.rebindsLoopMember = selfCall.rebindsLoopMember
					selfCall = wrapped
				}
				selfCall.passedArguments = selfCall.passedArguments.map { PassedArgument(parameterName: $0.parameterName, type: $0.type, value: .passedArgument($0.parameterName), staysOutsideSendableFunctions: $0.staysOutsideSendableFunctions) }
				selfCall.rebindsRenameAs = Property(label: reentryName(of: kind), typeDescription: reentryType(of: kind))
				if case .closure = reentryType(of: kind) {
					selfCall.reentryLabels = Dictionary(labelsHanded(to: kind).map { ($0.label, $0.typeDescription) }, uniquingKeysWith: { first, _ in first })
					selfCall.reentryParameters = "(\(labelsHanded(to: kind).map(\.asSource).joined(separator: ", ")))"
				}
				children.append(.indented(.place(PlacePlan(code: .empty, record: .closer(selfCall))), by: indentation))
			}
			// Each child's declaration and place before it is indented, which a filled call's fills are built from.
			var childPlaces = [(declaration: DeclarationID, variant: VariantID, place: GeneratedCode)]()
			var escaping = Set<TypeDescription>()
			var fromSendableFunction = Set<VariantID>()
			var closedOn = Set<VariantID>()
			// Where the locals of the loop members' overrides go: before the first member.
			var loopBindingsIndex: Int?
			var loopBindings = [GeneratedCode]()
			// Where the body places the first member of a loop it is home to through the member's `_received` function, before
			// anything sets `loopBindingsIndex`: the loop's locals and struct go before it, since its function, or one it
			// calls, may read them (2.4.5 binds them before the loop's functions).
			var firstMemberFunctionIndex: Int?
			// The labels of the root's places, whose override locals the root binds where it binds a loop's struct.
			var labelsPlacedByRoot = Set<String>()
			var makersMadeInBody = Set<String>()
			// The first edge of each callee among `variant`'s calls, which a call below that may pass `nil` reads, gathered
			// in one pass over the calls the first time one asks, so a body of many calls is not searched once for each of
			// them, and a body whose calls pass nothing is not indexed.
			var firstEdgesOfCallees: [VariantID: Int]?
			func firstEdge(of callee: VariantID) -> Int? {
				let edges = firstEdgesOfCallees ?? Self.firstEdgeOfCallee(in: world.calls(of: variant), countingWorkAs: .foldingTwoWaysParameters)
				firstEdgesOfCallees = edges
				return edges[callee]
			}
			// Each kind of entry is placed by a function of its own, so that the stack beneath a place holds no other kind's
			// values.
			func labelsHanded(to kind: Property) -> [Property] {
				reentryKinds.firstIndex(of: kind).flatMap { $0 < labelsHandedByKind.count ? labelsHandedByKind[$0] : nil } ?? []
			}
			/// ZZ throwaway: what a use of `kind`'s re-entry hands it: what the call would pass the function for each label.
			func zzHanded(to kind: Property, by entry: BodyEntry, at entryIndex: Int, into callee: VariantID) -> (text: String, reads: [PlaceRead]) {
				let labels = labelsHanded(to: kind)
				guard !labels.isEmpty else { return ("", []) }
				let call: CallIntoCycle? = switch entry {
				case let .place(placed): followedLabels.isEmpty || walkParent[Int(placed)] == variant ? .firstCall(of: placed) : nil
				case .closer: .closer(inBodyOf: variant, entry: entryIndex)
				}
				let arguments = Self.cycleArguments(of: twoWaysParameters(of: callee), lazilyInstantiatedInstanceProperties: instancePropertiesInBody(of: variant)).map { argumentReadingNameApart($0, inBodyOf: variant) }.map { argument in call.map { argumentPassingNilWhereNothingIsAvailable(argument, at: $0, inBodyOf: variant, parameters: twoWaysParameters(of:)) } ?? argument }
				let handed = labels.map { label in arguments.first { $0.argumentLabel == label.label && $0.source != .nil } }
				return ("(\(zip(labels, handed).map { label, read in read.map { "⟦\($0.label)⇢\(label.typeDescription.asSource)⟧" } ?? "nil" }.joined(separator: ", ")))", handed.compactMap(\.self))
			}
			func placeCallIntoCycle(_ entry: BodyEntry, at entryIndex: Int, callingVariant index: Int) throws {
				let callee = cycleVariants[index]
				if isCertainCall(entry, into: callee, inBodyOf: variant), let kind = reentryKind(ofCall: entry, into: callee) {
					let builtDeclaration: DeclarationID = switch entry {
					case let .place(placed): world.declaration(of: placed)
					case let .closer(closingOn: _, building: declaration): declaration
					}
					guard let property = world.property(of: builtDeclaration) else { throw NodeRecordRefusal.noInitializer }
					let name = reentryName(of: kind)
					let read = PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: kind.typeDescription), source: .binding(label: name))
					let handed = zzHanded(to: kind, by: entry, at: entryIndex, into: callee)
					children.append(.indented(.place(PlacePlan(code: .empty, record: .alias(AliasPlaceRecord(property: property, fulfillingProperty: nil, text: property.propertyType.isConstant ? "let \(property.label) = \(name)\(handed.text).instantiate()" : "let \(property.label) = \(name)\(handed.text)", reads: [read] + handed.reads)))), by: indentation))
					return
				}
				// ZZ throwaway: judged once every body is made (`zzCalls`).
				if usesReentries, callee != variant, variant != world.rootVariant {
					zzCalls.append((variant, callee, !nodeEdgeBindings(of: entry, inBodyOf: variant).isEmpty))
				}
				let makers = payloadMakersByVariant.isEmpty ? [] : payloadMakersByVariant[Int(variant)]
				let boundApart = payloadsBoundApart(by: entry, inBodyOf: variant)
				for renamed in edgeBindings(of: entry, inBodyOf: variant) {
					let binding = boundApart[renamed.bindingName] ?? renamed
					if let maker = makers.first(where: { $0.binding.bindingName == binding.bindingName }) {
						children.append(.indented(maker.bindingPlace(readingInstancesOf: instancePropertiesInBody(of: variant)), by: indentation))
					} else {
						for place in HoleSitePlaces.valuesBindingPlaces(of: [binding], readingInstancesOf: instancePropertiesInBody(of: variant)) ?? [] {
							children.append(.indented(place, by: indentation))
						}
					}
				}
				for maker in payloadMakersTaken(by: callee) {
					// ZZ throwaway: a body makes each maker's closure once.
					if let makesFromBinding = makesFromBinding(maker, at: entry, inBodyOf: variant), !usesReentries || makersMadeInBody.insert(maker.name).inserted {
						children.append(.indented(maker.closurePlace(makesFromBinding: makesFromBinding), by: indentation))
					}
				}
				// The call builds its own declaration's property, which a twin of the callee's declaration (one cycle identity built
				// lazily and by value) binds in its own form, calling the variant's one function.
				// A place several bodies share records what is available at its first call only, which this body's call
				// need not be: another body's call keeps its arguments.
				let (builtDeclaration, call): (DeclarationID, CallIntoCycle?) = switch entry {
				case let .place(placed): (world.declaration(of: placed), followedLabels.isEmpty || walkParent[Int(placed)] == variant ? .firstCall(of: placed) : nil)
				case let .closer(closingOn: _, building: declaration): (declaration, .closer(inBodyOf: variant, entry: entryIndex))
				}
				// Each call passes `nil` where nothing is available to it, as a call of a function a cycle closes on passes
				// (`argumentPassingNilWhereNothingIsAvailable(_:at:inBodyOf:parameters:)`), rather than a label its body would
				// look up past the declaration still being built.
				let zzTarget = usesReentries ? callTarget(entry, callee, variant) : .payload
				func zzRecord(isTwin: Bool) throws -> PlaceRecord {
					let nilWhileHeld = zzNilWhileHeld(callOf: callee, isTwin: isTwin, inBodyOf: variant)
					let record = try Self.callPlaceRecord(
						callingVariant: isTwin ? cycleVariants.count + twinIndexByVariant[Int(callee)] : index,
						of: builtDeclaration,
						cycleArguments: Self.cycleArguments(of: parametersOfFunction(callee, isTwin: isTwin), lazilyInstantiatedInstanceProperties: instancePropertiesInBody(of: variant)).map { world.isMockWorld ? argumentReadingNameApart($0, inBodyOf: variant) : $0 }.map { argument in call.map { argumentPassingNilWhereNothingIsAvailable(argument, at: $0, inBodyOf: variant, parameters: twoWaysParameters(of:)) } ?? argument }.map { argumentPassingNilForReentryNotHeld($0, inBodyOf: variant, alwaysNil: nilWhileHeld.always) }.map { argument in
							guard let binding = boundApart[argument.label], argument.source == .binding(label: argument.label) else { return argument }
							return PlaceRead(argumentLabel: argument.argumentLabel, label: binding.bindingName, property: Property(label: binding.bindingName, typeDescription: argument.property.typeDescription), source: .binding(label: binding.bindingName), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
						},
						from: variant,
						in: world,
						enteredSlots: enteredSlots,
					)
					guard case var .closer(closer) = record else { return record }
					closer.nilWhileHeld = nilWhileHeld.beside.filter { key, _ in reentriesTaken(inBodyOf: variant).contains { reentryName(of: $0) == key } || reentryKind(of: variant).map(reentryName(of:)) == key }
					for name in nilWhileHeld.always {
						closer.nilWhileHeld[name] = "always"
					}
					return .closer(closer)
				}
				var record = switch zzTarget {
				case .twin: try zzRecord(isTwin: true)
				case .certain, .either, .payload: try zzRecord(isTwin: false)
				}
				if zzTarget.isTwinCall, receivedFunctionRebindingsByBody[variant]?[builtDeclaration] != nil {
					throw NodeRecordRefusal.cycleMemberBuiltTwoWays
				}
				if case let .either(kindsNeeded) = zzTarget, case var .closer(known) = try zzRecord(isTwin: true), case var .closer(closer) = record {
					let name = "__safeDI_\(known.property.label)_known"
					known.rebindsRenameAs = Property(label: name, typeDescription: .optional(known.property.typeDescription.unwrapped))
					known.heldNames = kindsNeeded.map { reentryName(of: reentryKinds[$0]) }
					if known.property.propertyType.isConstant, let kind = reentryKind(ofCall: entry, into: callee), reentriesTaken(inBodyOf: variant).contains(kind) {
						known.notHeldName = reentryName(of: kind)
					}
					children.append(.indented(.place(PlacePlan(code: .empty, record: .closer(known))), by: indentation))
					closer.knownFirst = name
					record = .closer(closer)
				}
				// ZZ throwaway: a call into a kind a re-entry is held for tries the re-entry first.
				if let kind = reentryKind(ofCall: entry, into: callee), reentryKind(of: variant) == kind || reentriesTaken(inBodyOf: variant).contains(kind), case var .closer(closer) = record {
					closer.wrapperValueTriedFirst = reentryName(of: kind)
					let handed = zzHanded(to: kind, by: entry, at: entryIndex, into: callee)
					closer.reentryArguments = handed.text
					closer.reentryArgumentReads = handed.reads
					record = .closer(closer)
				}
				// A call of a member whose world's places capture labels enters the member's place, or returns to it.
				if let captured = capturedParameters(of: callee), case var .closer(closer) = record {
					let reads = Self.cycleArguments(of: captured, lazilyInstantiatedInstanceProperties: instancePropertiesInBody(of: variant)).map { world.isMockWorld ? argumentReadingNameApart($0, inBodyOf: variant) : $0 }.map { argument in call.map { argumentPassingNilWhereNothingIsAvailable(argument, at: $0, inBodyOf: variant, parameters: twoWaysParameters(of:)) } ?? argument }
					let handed = Self.capturedValuesHanded(reads: reads, captured: captured, byCallerCapturing: cycleVariantIndex[Int(variant)] != nil ? capturedParameters(of: variant) ?? [] : [], building: builtDeclaration, from: world.declaration(of: variant), in: world)
					closer.passedArguments = [Self.capturedPlacesArgument(slot: index, captured: captured, handed: handed, takesPlaces: cycleVariantIndex[Int(variant)] != nil)]
					record = .closer(closer)
				}
				// A mock's call of a member of a loop of builders hands the member's function its level's overrides, as a call
				// that closes a cycle on it does.
				if enteredSlots != nil, case var .closer(call) = record, let level = Self.mockCloserLevelArgument(closingOn: world.declaration(of: callee), variant: callee, from: world.declaration(of: variant), in: world, levels: mockLoopLevels, slots: enteredSlots) ?? Self.mockCarriedLevelArgument(recordMaker.carriedLoopLevelByDeclaration[world.declaration(of: callee)], handedBy: world.declaration(of: variant), in: world, levels: mockLoopLevels, slots: enteredSlots) {
					call.passedArguments.append(level)
					record = .closer(call)
				}
				// A mock's call of a member of a loop of builders that takes its level's overrides, whose label neither the body's
				// own type nor another call in it takes, binds what nothing reads: the mates make the member again from their level,
				// and no other call in it passes it. A call of another member that takes its level hands that level, and passes
				// only its cycle's parameters (`cycleParameters(of:)`); any other call passes what it takes either way
				// (`twoWaysParameters(of:)`). Its `_received` function is still declared, which calls elsewhere call.
				let bindsNothing = if world.isMockWorld, case let .closer(call) = record, mockLoopLevels.takingLevel.contains(world.declaration(of: callee)) {
					!world.scope(of: world.declaration(of: variant)).instantiable.dependencies.contains(where: { $0.property.label == call.property.label }) && !entries[Int(variant)].contains(where: { other in
						let otherVariant = switch other {
						case let .place(other): other
						case let .closer(closingOn: closedOn, building: _): closedOn
						}
						let passed = mockLoopLevels.takingLevel.contains(world.declaration(of: otherVariant)) ? cycleParameters(of: otherVariant) : twoWaysParameters(of: otherVariant)
						return passed.contains { $0.property.label == call.property.label }
					})
				} else {
					false
				}
				// A body that takes no places binds the configuration the call hands a `@Sendable` function to a local before
				// it, as before a place of the node (`mockPlace(_:record:of:builtBy:in:slots:)`), unless the call binds nothing, whose
				// function reads no such local.
				if !bindsNothing, let enteredSlots, let label = world.property(of: world.declaration(of: callee))?.label, let binding = Self.mockEnteredConfigurationBinding(of: world.declaration(of: callee), labeled: label, handedBy: world.declaration(of: variant), in: world, slots: enteredSlots) {
					children.append(.indented(.place(PlacePlan(code: .empty, record: .built(binding))), by: indentation))
				}
				// A member of a loop of builders wrapped through a `_received` function hands its wrapper that function, which
				// makes the mates the variant makes again and then calls the variant's function.
				if case let .closer(call) = record, let rebindings = receivedFunctionRebindingsByBody[variant]?[builtDeclaration], let name = receivedFunctionNames[variant]?[builtDeclaration] {
					if firstMemberFunctionIndex == nil, loopBindingsIndex == nil, mockLoopLevels.homeLevelByMember[builtDeclaration] == world.declaration(of: variant) {
						firstMemberFunctionIndex = children.count
					}
					children.append(.indented(Self.receivedFunctionPlace(
						of: builtDeclaration,
						property: call.property,
						named: name,
						returning: call,
						rebindings: rebindings,
						isSendable: call.property.propertyType.isSendable,
						typesDeclaredEscaping: typesDeclaredEscaping[Int(callee)],
						bindsNothing: bindsNothing,
						returnsPropertyType: world.isMockWorld && Self.isMockErased(world.declaration(of: callee), in: world),
						in: world,
					), by: indentation))
					return
				}
				children.append(.indented(.place(PlacePlan(code: .empty, record: record)), by: indentation))
			}
			func placeCloser(closingOn callee: VariantID, building builtDeclaration: DeclarationID, at entryIndex: Int) throws {
				let closedOnDeclaration = world.declaration(of: callee)
				let functionName = functionNames?.closedOnFunctionName(of: callee, inBodyOf: variant)
				let arguments = cycleArguments(of: callee, holding: instancePropertiesInBody(of: variant), at: .closer(inBodyOf: variant, entry: entryIndex), inBodyOf: variant) + structsReadOnPath[Int(callee)].map(Self.structRead)
				var closer = try Self.closingRecord(
					closingOn: closedOnDeclaration,
					building: builtDeclaration,
					from: variant,
					functionName: functionName,
					cycleArguments: arguments,
					in: world,
					enteredSlots: enteredSlots,
				)
				// A mock's call that closes a cycle on a member of a loop of builders hands the member's function the level
				// that function was handed, which the bodies around the call take under the same name: a closer is no level
				// of the member (`mockLoopLevelsByMember(ofComponent:in:)`).
				if enteredSlots != nil, case var .closer(record) = closer, let level = Self.mockCloserLevelArgument(closingOn: closedOnDeclaration, variant: callee, from: world.declaration(of: variant), in: world, levels: mockLoopLevels, slots: enteredSlots) ?? Self.mockCarriedLevelArgument(recordMaker.carriedLoopLevelByDeclaration[closedOnDeclaration], handedBy: world.declaration(of: variant), in: world, levels: mockLoopLevels, slots: enteredSlots) {
					record.passedArguments.append(level)
					closer = .closer(record)
				}
				// A call wrapped through a `_received` function of the body's, which a mate placed in the body makes again by
				// that function's name (`rebindingCalls(of:)`), is that function's returned call: the function makes again first
				// the mates whose labels the closed-on function takes (`closersWrappedThroughReceivedFunctions`). A call no mate
				// makes again by name keeps its closure.
				if case let .closer(call) = closer,
				   let rebindings = receivedFunctionRebindingsByBody[variant]?[builtDeclaration],
				   let name = receivedFunctionNames[variant]?[builtDeclaration],
				   entries[Int(variant)].contains(where: { Self.isPlace($0, ofMateMakingAgain: builtDeclaration, makesMatesAgain: makesMatesAgain, in: world) })
				{
					children.append(.indented(Self.receivedFunctionPlace(
						of: builtDeclaration,
						property: call.property,
						named: name,
						returning: call,
						rebindings: rebindings,
						isSendable: call.property.propertyType.isSendable,
						typesDeclaredEscaping: typesDeclaredEscaping[Int(callee)],
						returnsPropertyType: world.isMockWorld && Self.isMockErased(closedOnDeclaration, in: world),
						in: world,
					), by: indentation))
				} else {
					// A closer that hands a member the struct of its loop’s `@Sendable` members follows the struct, as a place
					// that reads it does.
					if Self.readsSendableStructLocal(closer, levels: mockLoopLevels) {
						loopBindingsIndex = loopBindingsIndex ?? children.count
					}
					children.append(.indented(.place(PlacePlan(code: .empty, record: sharedAcrossFamilies?.callingSharedVariant(closer, closingOn: callee) ?? closer)), by: indentation))
				}
				closedOn.insert(callee)
				// A call that hands a `Sendable` wrapper its function refers to the function it closes on from a
				// `@Sendable` function.
				if Self.buildsInSendableFunction(builtDeclaration, in: world) {
					fromSendableFunction.insert(callee)
				}
			}
			// What a place of the callee's is made of before `mockPlace(_:record:of:builtBy:in:slots:bindsEnteredConfigurationAhead:bindsLoopOverridesLocalAhead:differsFromFirstParentsPlace:isWrittenInsideFillOnly:)`
			// resolves it in this body, and what is placed after: each in a function of its own, so that neither's values are on
			// the stack beneath that call.
			func placeToResolve(_ callee: VariantID, at entryIndex: Int) throws -> (place: GeneratedCode, record: PlaceRecord?, bindsEnteredConfigurationAhead: Bool, bindsLoopOverridesLocalAhead: Bool, differsFromFirstParentsPlace: Bool) {
				// Whether this body binds a loop member's override local of its own overrides, which its place then binds no more.
				var bindsLoopOverridesLocalAhead = false
				if let binding = loopOverridesBindings[Int(callee)] {
					// The member's local is a field of the overrides this body hands its children: a loop placed by two
					// parents of one type, one inside a `@Sendable` function and one outside it, binds each its own, and a
					// body that takes the places entered binds it of the configuration it is handed, which its function can
					// read where the first parent's overrides are out of its reach.
					loopBindingsIndex = loopBindingsIndex ?? children.count
					bindsLoopOverridesLocalAhead = true
					let overrides = Self.mockOverridesOfChildren(of: world.declaration(of: variant), in: world, slots: enteredSlots)
					loopBindings.append(.indented(.place(PlacePlan(code: .empty, record: .built(binding.resolvingHandedToChildrenByPlacingBody(to: overrides)))), by: indentation))
				}
				// A `@Sendable` member of a loop whose level's body binds the configuration it hands the member's function to a
				// local, as on a cycle of the mock (`mockEnteredConfigurationLocal(of:labeled:handedBy:in:slots:)`), is a field of
				// the struct the level hands the loop's members, which every member's place reads: the local is bound with the
				// loop's other locals, ahead of the struct and of the first member's place.
				let enteredConfigurationAhead = enteredSlots.flatMap { slots in
					Self.mockLoopEnteredConfigurationBinding(of: world.declaration(of: callee), variant: callee, atLevel: world.declaration(of: variant), record: records[Int(callee)], in: world, levels: mockLoopLevels, slots: slots)
				}
				if let enteredConfigurationAhead {
					loopBindingsIndex = loopBindingsIndex ?? children.count
					loopBindings.append(.indented(.place(PlacePlan(code: .empty, record: .built(enteredConfigurationAhead))), by: indentation))
				}
				if payloadsWrittenByEachParent.contains(callee), placesOnPath[callee] == nil, let seamHoles {
					for place in Self.payloadPlacesOnEdge(to: world.declaration(of: callee), from: world.declaration(of: variant), in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties, namesReadApart: mockNamesReadApart.wrapperArgumentNames[Int(variant)]) {
						children.append(.indented(place, by: indentation))
					}
				}
				if memberLevelsWrittenByEachParent.contains(callee), placesOnPath[callee] == nil || Self.isOneSendableFunctionOfEveryPath(world.declaration(of: callee), in: world), let seamHoles {
					for place in Self.memberLevelPlacesOnEdge(to: world.declaration(of: callee), from: world.declaration(of: variant), in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties) {
						children.append(.indented(place, by: indentation))
					}
				}
				if passedUpWrittenByEachParent.contains(callee), placesOnPath[callee] == nil {
					for place in Self.passedUpPlacesOnEdge(to: world.declaration(of: callee), from: world.declaration(of: variant), in: world, routes: seamCallRoutes) {
						children.append(.indented(place, by: indentation))
					}
				}
				var placeOnPath = placesOnPath[callee]?.place ?? places[Int(callee)]
				// A variant placed per path is made of its record on this path where the path leads to a site of the seam's
				// signature (`PlaceOnPath.record`).
				var record = if let onPath = placesOnPath[callee], onPath.isOnSiteOfSignature {
					onPath.record
				} else {
					records[Int(callee)]
				}
				// The mock root's call beneath its own type's pin passes the names apart it pins `nil`, which another call
				// of the callee's one function passes the mock root's binding (`MockNamesReadApart.namesPassedNilByRootCall`).
				// A production call passes `nil` for each read only if available it answers `nil` where another call of the
				// callee's one function answers it otherwise (the facts' call answers), and so does a call in a mock's world
				// with a cycle of each label a scope around one call of a variant hides
				// (`OnlyIfAvailableAnswers.labelsAnsweredPerCall`). Both the place and its record pass `nil`, so the
				// call does whichever of them the mock's place is made from (`mockPlace`).
				var labelsPassedNil: Set<String> = if variant == world.rootVariant, let names = mockNamesReadApart.namesPassedNilByRootCall[callee] {
					names
				} else if passesNilPerCall {
					Self.labelsPassedNil(byCallOf: callee, from: variant, atEdge: firstEdge(of: callee), in: world) { variant in
						builtAlike(variant).map { labelsAnsweredByVariantsBuiltAlike()[$0] ?? [] }
					}
				} else {
					[]
				}
				// In production, a label the callee's function takes for the twins a call closes on it from, which every call
				// of its own place answers `nil`, is passed `nil` where this call answers it `nil`. A mock's world answers
				// each call apart (`OnlyIfAvailableAnswers.labelsAnsweredPerCall`), and its look-up finds no declaration a
				// scope being built hides, but for the mock root's binding, which its facts fold no parameter for: the mock
				// takes those labels from its calls' answers (`labelsCallsAnswerApart(of:)`), production from its facts.
				if passesNilPerCall {
					labelsPassedNil.formUnion(Self.labelsPassedNil(byCallOf: callee, from: variant, atEdge: firstEdge(of: callee), in: world, amongLabelsTakenForTwins: twinsLabelsTakenBetween(of: callee), labelsCallerTakes: twinsLabelsTakenBetween(of: variant)))
				} else if world.isMockWorld, case let labelsAnsweredApart = twinsLabelsAnsweredApartBetween(of: callee), !labelsAnsweredApart.isEmpty {
					// A mock's twin rule passes `nil` only for the labels its twins' calls answer apart
					// (`twinsLabelsAnsweredApartBetween(of:)`), which the mock root's binding would otherwise answer by name where
					// a scope being built hides it. Every other label a mock's twin takes reads its look-up, as before. The rule is
					// asked only where some label is answered apart, so a mock's body indexes its calls only where one passes `nil`.
					labelsPassedNil.formUnion(Self.labelsPassedNil(byCallOf: callee, from: variant, atEdge: firstEdge(of: callee), in: world, amongLabelsTakenForTwins: labelsAnsweredApart, labelsCallerTakes: twinsLabelsTakenBetween(of: variant)))
				}
				// A call beneath a pin of a label that every other call of the callee sees declared again passes `nil` for it
				// (`OnlyIfAvailableAnswers.labelsPassedNilByCall(of:from:)`).
				labelsPassedNil.formUnion(onlyIfAvailableAnswers.labelsPassedNilByCall(of: callee, from: variant))
				if !onlyIfAvailableAnswers.labelsAnsweredPerCall.isEmpty {
					let labelsAnsweredNil = Self.labelsPassedNil(byCallOf: callee, from: variant, atEdge: firstEdge(of: callee), in: world, amongLabels: onlyIfAvailableAnswers.labelsAnsweredPerCall, answers: answersSeenByFunction(of:at:), labelsCallerTakes: world.isMockWorld ? twinsLabelsTakenBetween(of: variant) : [])
					labelsPassedNil.formUnion(labelsAnsweredNil)
					// A parameter named by the wrapper the mock root binds apart is passed `nil` under that name.
					labelsPassedNil.formUnion(mockNamesReadApart.wrapperArgumentNames[Int(callee)].compactMap { labelsAnsweredNil.contains($0.key.label) ? $0.value : nil })
				}
				let laterPlace = try laterPlaceArguments(of: callee, inBodyOf: variant, entry: entryIndex)
				let labelsPassedNilHere = labelsPassedNil.union(laterPlace.labelsPassedNil)
				if !labelsPassedNilHere.isEmpty {
					placeOnPath = Self.passingNil(toLabels: labelsPassedNilHere, in: placeOnPath)
					record = record.map { Self.passingNil(toLabels: labelsPassedNilHere, in: $0) }
				}
				if !laterPlace.argumentsRead.isEmpty {
					placeOnPath = Self.passing(laterPlace.argumentsRead, in: placeOnPath)
					record = record.map { Self.passing(laterPlace.argumentsRead, in: $0) }
				}
				// A child a public mock's root promotes reads the value `mock()` takes only where the root builds it: another
				// parent builds its own, as the walk does.
				// So does a call of another module's public mock written in place there (`InPlaceCall`).
				if world.declaration(of: variant) != world.rootDeclaration, let triedRecord = record, Self.triesPromotedValueFirst(triedRecord) {
					placeOnPath = Self.withoutPromotedValue(placeOnPath)
					record = Self.withoutPromotedValue(triedRecord)
				}
				// A level that leaves out a member of a loop its home holds hands the member's function its own level argument,
				// which the place its first parent's body holds may not (`mockLoopLevelValue(of:placedBy:in:levels:)`).
				let levelValue = Self.mockLoopLevelValue(of: world.declaration(of: callee), placedBy: world.declaration(of: variant), in: world, levels: mockLoopLevels)
				let firstParentsLevelValue = Self.mockLoopLevelValue(of: world.declaration(of: callee), placedBy: world.parents(of: world.declaration(of: callee)).first?.parent ?? world.rootDeclaration, in: world, levels: mockLoopLevels)
				if let levelValue {
					record = Self.mockLoopRecord(record, handingLevelValue: levelValue, of: world.declaration(of: callee), levels: mockLoopLevels)
				}
				record = Self.mockLoopPlaceCarriedLevelValue(record, carrier: recordMaker.carriedLoopLevelByDeclaration[world.declaration(of: callee)], placedBy: world.declaration(of: variant), levels: mockLoopLevels)
				if let placeLevelValue = Self.mockLoopPlaceLevelValue(of: world.declaration(of: callee), placedBy: world.declaration(of: variant), carriedLevel: recordMaker.carriedLoopLevelByDeclaration[world.declaration(of: variant)]?.argument, in: world, levels: mockLoopLevels) {
					record = Self.mockLoopRecord(record, handingPlaceLevelValue: placeLevelValue.value, replacingOnlyHandedOverrides: placeLevelValue.replacesOnlyHandedOverrides, of: world.declaration(of: callee), levels: mockLoopLevels)
				}
				// A `@Sendable` member a level of another type than its home builds is handed the struct made of that level's
				// overrides, as a call there that closes a cycle on a member is.
				let sendableLevelValue = Self.mockLoopSendablePlaceLevelValue(of: world.declaration(of: callee), placedBy: world.declaration(of: variant), in: world, levels: mockLoopLevels)
				if let sendableLevelValue {
					record = Self.mockLoopRecord(record, handingSendableLevelValue: sendableLevelValue, of: world.declaration(of: callee), levels: mockLoopLevels)
				}
				// A member of the root's loop that the root binds nowhere (`declaresOnlyItsFunction`) is bound by every other
				// level that builds it, as the walk binds it there. A member wrapped through its `_received` function stays
				// unbound: the function's statement after it binds the wrapper.
				// The place is a plan node of its own: the layout reads a node's binding from one of its places, and the root's
				// place of the member declares only its function, so a node shared with it would leave the binding out and the
				// level's body would call a builder it never declares.
				var bindsMemberTheRootBindsNowhere = false
				if variant != world.rootVariant, mockReceivedFunctionPlaces[world.declaration(of: callee)] == nil, case var .built(built) = record, built.declaresOnlyItsFunction {
					built.declaresOnlyItsFunction = false
					built.node = PlanNode()
					record = .built(built)
					bindsMemberTheRootBindsNowhere = true
				}
				// The struct a level binds for its loop's `@Sendable` members precedes every place that reads it, a member's
				// place that closes a cycle on the mock root among them.
				if Self.readsSendableStructLocal(record, levels: mockLoopLevels) {
					loopBindingsIndex = loopBindingsIndex ?? children.count
				}
				if variant == world.rootVariant, let label = world.property(of: world.declaration(of: callee))?.label {
					labelsPlacedByRoot.insert(label)
				}
				return (placeOnPath, record, enteredConfigurationAhead != nil, bindsLoopOverridesLocalAhead, levelValue != firstParentsLevelValue || sendableLevelValue != nil || bindsMemberTheRootBindsNowhere)
			}
			func appendPlace(_ builtPlace: GeneratedCode, of callee: VariantID, record: PlaceRecord?) {
				let payloadPlaces = (placesOnPath[callee]?.payloadsBefore ?? payloadPlacesBeforeVariant[Int(callee)])(mockNamesReadApart.wrapperArgumentNames[Int(variant)])
				// A member's `_received` function is handed the places each body enters, and its level's overrides as each body
				// that writes it hands its children. The body reads one level of a sequence of places as its statements
				// (`TypeKeyBody.statementCodes(of:)`), so the function's place joins the pieces of the built place.
				// Read from the level's storage (`GeneratedCode.sequencePieces`): a place's `node` copies its record.
				let builtPieces = builtPlace.sequencePieces ?? [builtPlace]
				// Only a place that declares only its function is wrapped through the `_received` function: another variant of
				// the member, beneath a parent that wraps it through none (`receivedFunctionNames`), binds its wrapper itself.
				let receivedFunctionOfPlace = if case let .built(built)? = record, built.declaresOnlyItsFunction {
					mockReceivedFunctionPlaces[world.declaration(of: callee)]
				} else {
					nil as ((DeclarationID, PlaceRecord?) -> GeneratedCode)?
				}
				let placeWithReceivedFunction = receivedFunctionOfPlace.map { receivedFunction in
					GeneratedCode.sequence(builtPieces + [Self.receivedFunctionPlace(receivedFunction(world.declaration(of: variant), record), resolvingHandedToChildrenByPlacingBodyTo: Self.mockOverridesOfChildren(of: world.declaration(of: variant), in: world, slots: enteredSlots), isWrittenByRootBody: variant == world.rootVariant)])
				} ?? builtPlace
				// The payloads join the pieces of a place that is itself a sequence, as a place on a path in a `@Sendable` function
				// is, so the body still reads one level of places.
				let placePieces = placeWithReceivedFunction.sequencePieces ?? [placeWithReceivedFunction]
				let place: GeneratedCode = payloadPlaces.isEmpty ? placeWithReceivedFunction : .sequence(payloadPlaces + placePieces)
				children.append(.indented(place, by: indentation))
				childPlaces.append((world.declaration(of: callee), callee, place))
				escaping.formUnion(typesDeclaredEscaping[Int(callee)])
				closedOn.formUnion(variantsClosedOn[Int(callee)])
				fromSendableFunction.formUnion(closedOnFromSendableFunction[Int(callee)])
			}
			func placePlace(_ callee: VariantID, at entryIndex: Int) throws {
				let toResolve = try placeToResolve(callee, at: entryIndex)
				let builtPlace = enteredSlots != nil || world.isMockWorld ? Self.mockPlace(toResolve.place, record: toResolve.record, of: world.declaration(of: callee), builtBy: world.declaration(of: variant), in: world, slots: enteredSlots, bindsEnteredConfigurationAhead: toResolve.bindsEnteredConfigurationAhead, bindsLoopOverridesLocalAhead: toResolve.bindsLoopOverridesLocalAhead, differsFromFirstParentsPlace: toResolve.differsFromFirstParentsPlace, isWrittenInsideFillOnly: !isWrittenOnlyInsideFills.isEmpty && isWrittenOnlyInsideFills[Int(world.declaration(of: variant))] && readsOverrideOutsideFills[Int(world.declaration(of: callee))]) : toResolve.place
				appendPlace(builtPlace, of: callee, record: toResolve.record)
			}
			let zzFirstChunk = children.count
			var zzChunkStarts = [Int]()
			for (entryIndex, entry) in entries[Int(variant)].enumerated() {
				zzChunkStarts.append(children.count)
				// A loop's first member follows the places that bind every member's payloads (`SeamLoopPayloads`).
				for place in seamLoops.placesBeforeEntry[variant]?[entryIndex] ?? [] {
					children.append(.indented(place, by: indentation))
				}
				if let index = Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) {
					let zzKey = ZZPlacedCall(body: variant, isTwin: variant == twinBody, entry: entryIndex)
					if usesReentries, receivedFunctionRebindingsByBody[variant] == nil, let placed = zzPlacedCalls[zzKey] {
						children.append(contentsOf: placed)
					} else {
						let firstAdded = children.count
						try placeCallIntoCycle(entry, at: entryIndex, callingVariant: index)
						if usesReentries {
							zzPlacedCalls[zzKey] = Array(children[firstAdded...])
						}
					}
					continue
				}
				switch entry {
				case let .closer(closingOn: callee, building: builtDeclaration):
					try placeCloser(closingOn: callee, building: builtDeclaration, at: entryIndex)
				case let .place(callee) where sharedAcrossFamilies?.callsSharedVariant(callee) == true:
					// The variant's place calls its one function, which the layout declares.
					let call = try Self.closingRecord(closingOn: world.declaration(of: callee), from: variant, cycleArguments: cycleArguments(of: callee, holding: instancePropertiesInBody(of: variant), at: .firstCall(of: callee), inBodyOf: variant), in: world)
					children.append(.indented(.place(PlacePlan(code: .empty, record: sharedAcrossFamilies?.callingSharedVariant(call, closingOn: callee) ?? call)), by: indentation))
				case let .place(callee):
					try placePlace(callee, at: entryIndex)
				}
			}
			// ZZ throwaway: a call that hands a builder values of this body follows the siblings those values are.
			if isBuiltTwoWays, bindsHolesPayloads, world.isMockWorld {
				let bodyEntries = entries[Int(variant)]
				let boundLabels = bodyEntries.map { entry -> String? in
					let declaration: DeclarationID = switch entry {
					case let .place(placed): world.declaration(of: placed)
					case let .closer(closingOn: _, building: declaration): declaration
					}
					return world.property(of: declaration)?.label
				}
				let readByPayload = bodyEntries.map { entry -> Set<String> in
					guard Self.calledVariant(of: entry, cycleVariantIndex: cycleVariantIndex) != nil else { return [] }
					return Set(edgeBindings(of: entry, inBodyOf: variant).flatMap { $0.reads(readingInstancesOf: instancePropertiesInBody(of: variant), bindingNamesPassedByName: [:]).map(\.label) })
				}
				func chunk(_ index: Int) -> ArraySlice<GeneratedCode> {
					children[zzChunkStarts[index]..<(index + 1 < zzChunkStarts.count ? zzChunkStarts[index + 1] : children.count)]
				}
				func chunkReads(_ label: String, at index: Int) -> Bool {
					for code in chunk(index) {
						if let record = code.placeRecord, case let .alias(alias) = record, alias.function == nil, let reads = alias.reads {
							if reads.contains(where: { $0.label == label }) {
								return true
							}
						} else if Self.codeReads(localNamed: label, in: [code]) {
							return true
						}
					}
					return false
				}
				var order = [Int]()
				var state = [Int](repeating: 0, count: bodyEntries.count)
				var isConflicting = false
				func place(_ index: Int) {
					guard state[index] != 2 else { return }
					guard state[index] == 0 else {
						isConflicting = true
						return
					}
					state[index] = 1
					for other in bodyEntries.indices where other != index && state[other] != 2 {
						guard let label = boundLabels[other] else { continue }
						if readByPayload[index].contains(label) || (other < index && chunkReads(label, at: index)) {
							place(other)
						}
					}
					state[index] = 2
					order.append(index)
				}
				bodyEntries.indices.forEach(place)
				if order != Array(bodyEntries.indices) {
					if isConflicting || loopBindingsIndex != nil {
						if ZZFlags.debug {
							FileHandle.standardError.write("ZZO order \(variant) \(isConflicting) loop=\(String(describing: loopBindingsIndex)) \(boundLabels) \(readByPayload)\n".data(using: .utf8)!)
						}
						if usesReentries {
							throw NodeRecordRefusal.cycleMemberBuiltTwoWays
						}
					} else {
						children = Array(children[..<zzFirstChunk]) + order.flatMap { chunk($0) }
					}
				}
			}
			if let loopBindingsIndex {
				// After the locals, the struct a loop of `@Sendable` members is handed is made of them (`NodeRecords+Loops.swift`).
				let declaration = world.declaration(of: variant)
				// The root binds no local of a member it binds nowhere, but where it places the member's function and binds its
				// override local ahead, and a level that takes the places entered binds none of its members': each such field
				// reads the overrides the level hands its children.
				let fieldsReadOfOverridesOrLocals: Set<String> = if let enteredSlots, Self.takesMockEnteredPlaces(declaration, in: enteredSlots) {
					Set(world.edges(from: declaration).compactMap { world.property(of: $0)?.label })
				} else if variant == world.rootVariant {
					Set(world.rootLevelNames.loopMembersBoundNowhere.map(\.label))
				} else {
					[]
				}
				let fieldsReadOfOverrides = fieldsReadOfOverridesOrLocals.subtracting(labelsPlacedByRoot)
				let overrides = Self.mockOverridesOfChildren(of: declaration, in: world, slots: enteredSlots)
				// Where a member takes no level (`MockLoopLevels.membersTakingNoLevel`), a struct no statement of the body reads is
				// not bound.
				let structBindings = Self.mockLoopSendableStructBindings(atLevel: declaration, in: world, levels: mockLoopLevels, slots: enteredSlots, fieldsReadOfOverrides: fieldsReadOfOverrides).filter { binding in
					mockLoopLevels.membersTakingNoLevel.isEmpty || Self.codeReads(localNamed: binding.property.label, in: children)
				}
				loopBindings += structBindings.map { binding in
					.indented(.place(PlacePlan(code: .empty, record: .built(binding.resolvingHandedToChildrenByPlacingBody(to: overrides)))), by: indentation)
				}
				children.insert(contentsOf: loopBindings, at: min(firstMemberFunctionIndex ?? loopBindingsIndex, loopBindingsIndex))
			}
			return (children, childPlaces, escaping, fromSendableFunction, closedOn)
		}
		// The variants on a route to a hole, or to a seam call that reads each path's struct, the tree reaches along several
		// paths are placed once for each path, after the rest (`placesOfHolesOnSeveralPaths`).
		let holesOnSeveralPaths = Self.holesPlacedOnSeveralPaths(entries: entries, postOrder: postOrder, kinds: kinds, seamCallsPlacedPerPath: seamCallRoutes.callsPlacedPerPath, in: world)
		let isPlacedPerPath = Self.variantsPlacedPerPath(holesOnSeveralPaths: holesOnSeveralPaths, entries: entries, postOrder: postOrder, in: world)
		// The calls `variant`'s function makes of the members of its loop it makes again at its top, by declaration, where a
		// call by name would find no function: a member its parent wraps calls its `_received` function.
		func rebindingCalls(of variant: VariantID) throws -> [DeclarationID: ClosingPlaceRecord] {
			guard let parent = parentByVariant[variant], makesMatesAgain(variant) else { return [:] }
			var calls = [DeclarationID: ClosingPlaceRecord]()
			let declaration = world.declaration(of: variant)
			for member in world.madeAgain(of: variant) where member != declaration && calls[member] == nil {
				guard let property = world.property(of: member) else { continue }
				// A member its parent builds as a variant of the per-type plan is never one a loop's mate makes again here: across
				// every graph of the base corpus, no such member is a variant of the plan's cycle, so it is rebound by name.
				guard let name = receivedFunctionNames[parent]?[member] else { continue }
				// A variant of the per-type plan is written at the root's level, where a `_received` function of another body is
				// out of scope. The walk through the root's functions refuses there, and the walk without them (the line's) is
				// made instead.
				if makesMatesThroughRootFunctions, cycleVariantIndex[Int(variant)] != nil, parent != world.rootVariant {
					throw NodeRecordRefusal.cycleMemberBuiltTwoWays
				}
				var call = Self.rebindingRecord(of: member, property: property, closedOnFunctionName: name, cycleArguments: [], in: world)
				// In a mock, the `_received` function takes as parameters what its rebinding of each mate hands that mate's
				// function (`receivedFunctionPlace(of:property:named:returning:rebindings:isSendable:typesDeclaredEscaping:in:)`):
				// the variant's own function hands its rebinding of the variant what it was itself handed, after what its loop
				// rebinding hands the member (`loopRebindings`).
				// A rebinding of the member itself hands the member's function the same values at each level of the loop
				// (`receivedFunctionPlace(of:property:named:returning:rebindings:isSendable:typesDeclaredEscaping:bindsNothing:in:)`),
				// which the variant's function hands it as the parent's body does: a value read of what the body holds under another
				// name the variant's function takes reads the variant's parameter instead. The arguments follow the function's
				// parameters, in the order of its rebindings.
				let rebindings = receivedFunctionRebindingsByBody[parent]?[member] ?? []
				let variantArguments = rebindings.filter { $0.property.label == world.property(of: declaration)?.label }.flatMap(\.passedArguments)
				let variantTakes = Set(variantArguments.map(\.parameterName))
				for rebinding in rebindings where !rebinding.passedArguments.isEmpty {
					if rebinding.property.label == property.label {
						let namesApart = Set(rebinding.passedArguments.map { Self.receivedFunctionParameterName(of: $0, rebinding: property.label) })
						let handedByParent = Self.mockOverridesOfChildren(of: world.declaration(of: parent), in: world, slots: enteredSlots)
						let readAsVariantTakes = variantArguments.compactMap { argument -> (name: String, replacement: String)? in
							guard case let .passedArgument(name) = argument.value.resolvingHandedToChildrenByPlacingBody(to: handedByParent) else { return nil }
							return (name, argument.parameterName)
						}
						for argument in rebinding.passedArguments where !namesApart.contains(argument.parameterName) {
							var value = argument.value
							for (name, replacement) in readAsVariantTakes {
								value = value.readingPassedArgument(name, as: replacement)
							}
							guard value.passedArgumentNames.allSatisfy(variantTakes.contains) else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
							call.passedArguments.append(PassedArgument(parameterName: Self.receivedFunctionParameterName(of: argument, rebinding: property.label), type: argument.type, value: value, staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions))
						}
					} else {
						guard rebinding.property.label == world.property(of: declaration)?.label else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
						call.passedArguments += rebinding.passedArguments.map { argument in
							PassedArgument(parameterName: Self.receivedFunctionParameterName(of: argument, rebinding: rebinding.property.label), type: argument.type, value: .passedArgument(argument.parameterName), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
						}
					}
				}
				calls[member] = call
			}
			return calls
		}
		// The place of `variant` from its body, in its function where it has one, or on the path given, where it is placed per path.
		// The places the root's body builds, made once for the root, and only where a fill's call closes a cycle on a place
		// above it: a set made per call would grow with the fills times the root's places.
		lazy var rootPlaces: Set<VariantID> = {
			var places = Set<VariantID>()
			for case let .place(placed) in entries[Int(world.rootVariant)] {
				places.insert(placed)
			}
			return places
		}()
		/// The functions of the places above a fill's call that its tree closes cycles on by name: places the root's body builds,
		/// whose functions the root declares around every fill it lays out on its own, and which read from above only the
		/// cycle's own labels, so they build what the fill's own tree would.
		func functionsClosedOnOutsideOf(_ fillVariant: VariantID) -> Set<String> {
			functionsClosedOn(by: fillVariant, where: { rootPlaces.contains($0) })
		}
		/// The functions of the places above a fill's call, beneath the places the root's body builds, that its tree closes
		/// cycles on by name, other than a call that fills a place, which the fill builds again in its own place
		/// (`filledCallsClosedOnBy`), and a fill, which a call closing on it names by its function (`closesOnFill`): declared
		/// around the call, so in reach of a fill declared where its call is
		/// (`FilledCallRecords.fillsClosingOnPlacesOfEnclosingFills(of:variant:pathToCall:in:)`), never of one the root
		/// declares at its top. Each reads from above only the cycle's own labels, as `functionsClosedOnOutsideOf` asks.
		func functionsAroundCallClosedOnBy(_ fillVariant: VariantID) -> Set<String> {
			functionsClosedOn(by: fillVariant, where: { closedOn in
				closedOn != world.rootVariant && !rootPlaces.contains(closedOn) && !NodeRecords.fillsAPlace(world.declaration(of: closedOn), in: world) && world.construction(of: world.declaration(of: closedOn)) != .fill
			})
		}
		func functionsClosedOn(by fillVariant: VariantID, where isClosedOnPlace: (VariantID) -> Bool) -> Set<String> {
			let closedOnVariants = variantsClosedOn[Int(fillVariant)]
			guard !closedOnVariants.isEmpty else { return [] }
			var names = Set<String>()
			// Only a function whose tree reads from above nothing but the labels of the cycle itself (the places it closes on,
			// and the fill's own): inside the fill another label can resolve to a nearer declaration than the root's, which the
			// root's function would not read.
			let cycleLabels = Set((closedOnVariants.union([fillVariant])).compactMap { world.property(of: world.declaration(of: $0))?.label })
			func readsOnlyCycleLabels(_ closedOn: VariantID) -> Bool {
				world.reads(of: world.declaration(of: closedOn)).allSatisfy { read in
					let label = world.read(read).label
					return label >= 0 && cycleLabels.contains(world.text(ofLabel: label))
				}
			}
			for closedOn in closedOnVariants where isClosedOnPlace(closedOn) && readsOnlyCycleLabels(closedOn) {
				if let name = functionNames?.functionName(of: closedOn) ?? world.property(of: world.declaration(of: closedOn)).map({ ScopeGenerator.functionName(toBuildPropertyNamed: $0.label) }) {
					names.insert(name)
				}
			}
			return names
		}

		// The records of the per-type plan's variants made so far, in the plan's order (`cycleVariants`), which a fill's
		// loop of builders calls by index: every variant under a call is made before it (`postOrder`). The records stop at
		// the first variant not made yet, or one the plan's records refuse (`self.cycleVariants`), which a fill calling it
		// then does not read.
		var cycleVariantRecordsMade = [CycleVariantRecord]()
		func cycleVariantsMadeBefore() -> [CycleVariantRecord] {
			guard sharedAcrossFamilies == nil else { return [] }
			for variant in cycleVariants.dropFirst(cycleVariantRecordsMade.count) {
				guard case var .built(built)? = records[Int(variant)], let isInSendableFamily = world.wholeWorld?.sendableMarkOfOwnCalls(variant) else { break }
				// A variant whose world's places capture labels takes the places it entered, as `self.cycleVariants` records it.
				if let captured = capturedParameters(of: variant) {
					built.passedArguments = [Self.capturedPlacesArgument(slot: cycleVariantIndex[Int(variant)] ?? 0, captured: captured, handed: [], takesPlaces: true)]
				}
				cycleVariantRecordsMade.append(CycleVariantRecord(record: built, isInSendableFamily: isInSendableFamily, parameters: twoWaysParameters(of: variant).map(\.property)))
			}
			return cycleVariantRecordsMade
		}
		/// The filled calls, of seams and of other modules' public mocks, a fill's tree closes cycles on, which the fill builds again in its place, naming their
		/// dispatchers (`inPlaceCallRecords(of:variant:in:records:answers:lazilyInstantiatedInstanceProperties:typesDeclaredEscaping:)`).
		func filledCallsClosedOnBy(_ fillVariant: VariantID) -> [(variant: VariantID, declaration: DeclarationID, instanceProperties: Set<Property>)] {
			variantsClosedOn[Int(fillVariant)].sorted().compactMap { closedOn in
				let declaration = world.declaration(of: closedOn)
				guard kinds[Int(declaration)] == .seamCall || kinds[Int(declaration)] == .publicMockCall, NodeRecords.fillsAPlace(declaration, in: world) else { return nil }
				return (closedOn, declaration, instancePropertiesInFunction[Int(closedOn)])
			}
		}

		func place(of variant: VariantID, body: (children: [GeneratedCode], childPlaces: [(declaration: DeclarationID, variant: VariantID, place: GeneratedCode)], escaping: Set<TypeDescription>, closedOnFromSendableFunction: Set<VariantID>, closedOn: Set<VariantID>), path: (sitePath: [Property], instancePropertiesAbove: Set<Property>)? = nil) throws -> (place: GeneratedCode, record: PlaceRecord?, escaping: Set<TypeDescription>, loopOverridesBinding: BuiltPlaceRecord?) {
			let declaration = world.declaration(of: variant)
			let entryParameters = entryParameters(of: variant)
			// A place's function is `@Sendable` where its wrapper is, or where a call beneath it that closes a cycle on it
			// refers to it from a `@Sendable` function; such a function holds every reference its tree makes to the
			// functions enclosing it, which must then be `@Sendable` too.
			var fromSendableFunction = body.closedOnFromSendableFunction
			let isMadeSendable = fromSendableFunction.contains(variant)
			if isMadeSendable || Self.buildsInSendableFunction(declaration, in: world) {
				fromSendableFunction.formUnion(body.closedOn)
			}
			fromSendableFunction.remove(variant)
			closedOnFromSendableFunction[Int(variant)] = fromSendableFunction
			// A loop member wrapped through a `_received` function is called by that function, which passes its parameters.
			let takesParametersWithoutCycle = world.isMockWorld && !isBuiltTwoWays && !cycleParameters(of: variant).isEmpty && (world.cycleFacts == nil || variantsTakingLabelsSeenApartBesideCycles.contains(variant) && !body.closedOn.contains(variant))
			var callArguments = !isBuiltTwoWays && (body.closedOn.contains(variant) || takesParametersWithoutCycle) ? cycleArguments(of: variant, holding: instancePropertiesAtCall[Int(variant)], at: .firstCall(of: variant), inBodyOf: walkParent.isEmpty ? -1 : walkParent[Int(variant)]) : []
			// A place that builds the label it reads is passed `nil` for it, as the walk passes a read beneath a declaration still
			// being built. Every other label is read under the name apart the body of its first call sees
			// (`argumentReadingNameSeen`), which a body between the root and the place that declares the label hides
			// (`TypeKeyLayout.nameSeen(by:atEdge:)`).
			if takesParametersWithoutCycle {
				let ownLabel = world.property(of: declaration)?.label
				callArguments = callArguments.map { argument in
					argument.argumentLabel == ownLabel
						? PlaceRead(argumentLabel: argument.argumentLabel, label: argument.argumentLabel, property: Property(label: argument.argumentLabel, typeDescription: argument.property.typeDescription), source: .nil)
						: argument
				}
			}
			var receivedFunction: (name: String, arguments: [PlaceRead], rebindings: [ClosingPlaceRecord])?
			if let parent = parentByVariant[variant], let name = receivedFunctionNames[parent]?[declaration] {
				if isBuiltTwoWays {
					// The mates whose labels the member's function takes are made again first (`receivedFunctionRebindingsByBody`).
					receivedFunction = (name, Self.cycleArguments(of: entryParameters, lazilyInstantiatedInstanceProperties: answeringDeclarations.lazilyInstantiatedInstanceProperties(readBy: variant)), receivedFunctionRebindingsByBody[parent]?[declaration] ?? [])
				} else {
					receivedFunction = (name, callArguments, try receivedFunctionRebindings(of: variant, inBodyOf: parent))
				}
			}
			// Only a function a cycle closes on takes parameters; every other captures what it reads. A member of a loop of
			// builders that makes itself again, where no `_received` function hands it its own wrapper, cannot be handed it by
			// the place that binds that wrapper around the function: the function makes itself again first, as the walk does,
			// and takes no parameter of its own label (`loopRebindings(of:functionName:cycleParameters:labelsTakenAsParameters:rebindingCalls:in:mockLoopLevels:ownFunctionArguments:enteredSlots:)`).
			let ownLabel = receivedFunction == nil && world.madeAgain(of: variant).contains(declaration) ? world.property(of: declaration)?.label : nil
			// A place on a path to a hole reached along several paths whose member calls read a struct a place above it binds,
			// and which a call beneath closes a cycle on, takes that struct as a parameter: the call closing the cycle is made
			// in a body that binds the struct again, and hands its own, as 2.4.6 writes each path's function.
			let structsTaken = path != nil && body.closedOn.contains(variant) ? structsReadOnPath[Int(variant)] : []
			let functionParameters = (isBuiltTwoWays ? entryParameters.map(\.property) : body.closedOn.contains(variant) || takesParametersWithoutCycle ? cycleParameters(of: variant).map(\.property) : []).filter { $0.label != ownLabel } + structsTaken
			functionParametersByVariant[Int(variant)] = functionParameters
			return try makePlace(
				of: variant,
				declaration: declaration,
				children: body.children,
				childrensEscaping: body.escaping,
				childPlaces: body.childPlaces,
				functionName: functionNames?.functionName(of: variant),
				isMadeSendable: isMadeSendable,
				cycleParameters: functionParameters,
				// A variant of the per-type plan takes its parameters as the plan's function, where its loop's members are made
				// again by the `_received` function that calls it (`receivedFunctionRebindingsByBody`).
				labelsTakenAsParameters: (isBuiltTwoWays && cycleVariantIndex[Int(variant)] != nil && !world.isMockWorld && makesMatesAgain(variant) ? Set(twoWaysParameters(of: variant).map(\.property.label)) : []).union(undeclaredMateLabel(of: variant).map { [$0] } ?? []),
				rebindingCalls: try rebindingCalls(of: variant),
				rebindingCallsTakingNoLevel: parentByVariant[variant].flatMap { receivedFunctionsTakingNoLevelByBody[$0] } ?? [],
				callCycleArguments: (isBuiltTwoWays
					? Self.cycleArguments(of: entryParameters, lazilyInstantiatedInstanceProperties: answeringDeclarations.lazilyInstantiatedInstanceProperties(readBy: variant))
					: receivedFunction == nil ? callArguments : []).filter { $0.label != ownLabel } + structsTaken.map(Self.structRead),
				instanceProperties: instancePropertiesInFunction[Int(variant)],
				receivedFunction: receivedFunction,
				path: path,
				functionsClosedOnOutsideOf: functionsClosedOnOutsideOf,
				functionsAroundCallClosedOnBy: functionsAroundCallClosedOnBy,
				cycleVariantsMadeBefore: cycleVariantsMadeBefore,
				filledCallsClosedOnBy: filledCallsClosedOnBy,
			)
		}
		for variant in postOrder where isPlacedPerPath?[Int(variant)] != true {
			let (place, record, escaping, loopOverridesBinding) = try place(of: variant, body: body(of: variant))
			records[Int(variant)] = record
			places[Int(variant)] = place
			loopOverridesBindings[Int(variant)] = loopOverridesBinding
			typesDeclaredEscaping[Int(variant)] = escaping
		}
		let root = if let isPlacedPerPath {
			try Self.placesOfHolesOnSeveralPaths(
				isPlacedPerPath: isPlacedPerPath,
				entries: entries,
				// The walk made one entry of each body for each edge, in this order.
				edgeOffsets: { edgeIndices(of: world.declaration(of: $0)) },
				kinds: kinds,
				seamHoles: seamHoles ?? SeamHoles(),
				heldInstanceProperties: heldInstanceProperties,
				in: world,
				makePlace: { variant, placesOnPath, sitePath, instancePropertiesAbove in
					let made = try place(of: variant, body: body(of: variant, placesOnPath: placesOnPath), path: (sitePath, instancePropertiesAbove))
					// A mock's place of a node on the path is made of its record, so the payloads bound before it go beside it. A
					// hole's place is its site's code, which writes the payloads bound before it itself (`seamHolePlace`). A member of
					// a loop of builders binds none at its place: its loop binds every member's before the first (`seamLoopPayloads`).
					let payloadsBefore: (_ namesReadApart: [Property: String]) -> [GeneratedCode] = if bindsHolesPayloads, world.isMockWorld, kinds[Int(world.declaration(of: variant))] != .seamHole, !seamLoops.hoistedMembers.contains(variant), let seamHoles {
						{ namesReadApart in Self.payloadPlacesOnRouteToHole(seamHoles: seamHoles, at: sitePath, readingInstancesOf: instancePropertiesAbove, namesReadApart: namesReadApart) }
					} else {
						{ _ in [] }
					}
					return (PlaceOnPath(place: made.place, record: made.record, payloadsBefore: payloadsBefore), made.record, made.escaping)
				},
				placed: { variant, record, escaping in
					records[Int(variant)] = record
					typesDeclaredEscaping[Int(variant)] = escaping
				},
				entered: { variant, structsBoundAbove in
					structsReadOnPath[Int(variant)] = structsBoundAbove
				},
				rootBody: { placesOnPath in try body(of: world.rootVariant, placesOnPath: placesOnPath) },
			)
		} else {
			try body(of: world.rootVariant)
		}
		// A member reached from a `@Sendable` function and from one that is not is one function, `@Sendable` once any call
		// builds it inside one, also where today's tree writes the cycle once per family (two builders of a member's type,
		// neither beneath the other, built in different families): each family's calls reach the one function, which builds
		// the values today's tree builds. A member's family is its `@Sendable` mark over this world's own calls; a world whose
		// mark is joined over every mock world (`NodeRecordWholeWorldFacts.sendableMarkOfOwnCalls(_:)`) keeps the walk.
		func ownSendableMark(of variant: VariantID) throws(NodeRecordRefusal) -> Bool {
			guard let mark = world.wholeWorld?.sendableMarkOfOwnCalls(variant) else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
			return mark
		}
		// The labels a loop of builders makes again at the top of a member's function, which today's tree binds afresh there
		// (`TypeFactsWorld.madeAgain(of:)`). A function of the per-type plan that takes such a label as a parameter is passed
		// what each call finds above it, `nil` where nothing is built yet, so a world where one does keeps its tree.
		func refuseMatesMadeAgainThatCallsPass() throws {
			let variantsWrappedThroughReceivedFunctions = Set(receivedFunctionRebindingsByBody.flatMap { parent, rebindings in
				entries[Int(parent)].compactMap { entry -> VariantID? in
					guard case let .place(placed) = entry, rebindings[world.declaration(of: placed)] != nil else { return nil }
					return placed
				}
			})
			// In a production world, each place that passes a label it makes again is wrapped (`receivedFunctionRebindingsByBody`),
			// and every other variant makes its loop's members again at the top of its function.
			if isBuiltTwoWays {
				for parent in [world.rootVariant] + postOrder {
					// A call of a seam makes its mates again before its guard and takes no cycle parameter (`seamCallRecord`).
					for case let .place(placed) in entries[Int(parent)] where !variantsWrappedThroughReceivedFunctions.contains(placed) && kinds[Int(world.declaration(of: placed))] != .seamCall {
						let labels = Set(world.madeAgainProperties(of: placed).map(\.label))
						guard labels.isEmpty || !parametersOfCall(of: placed).contains(where: { labels.contains($0.property.label) }) else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
					}
					// A call that closes a cycle on such a variant from a body no `_received` function wraps it in would hand the function
					// the mates its own call sees, where the tree re-enters the member's function, which makes them again on every lap.
					for case let .closer(closingOn: callee, building: declaration) in entries[Int(parent)] where receivedFunctionRebindingsByBody[parent]?[declaration] == nil {
						let labels = Set(world.madeAgainProperties(of: callee).map(\.label))
						guard labels.isEmpty || !twoWaysParameters(of: callee).contains(where: { labels.contains($0.property.label) }) else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
					}
				}
			}
		}
		try refuseMatesMadeAgainThatCallsPass()
		// A mock's function on a cycle built two ways that makes again a label it takes as a parameter would read the
		// parameter where the walk's copy of the function reads the member it made again at its top, so such a world keeps
		// the walk (`NodeRecords.loopRebindings`, which makes no member again under a parameter's label). A label the function
		// takes that only another member makes again is handed, at each call, what that call's body binds, the member made
		// again where the call is made inside its function, as the walk's nested function captures it there.
		let refusesParametersMadeAgain = false
		// The shared variant takes no cycle parameter (`VariantSharedAcrossFamilies`), and is built by its initializer.
		// The function is `@Sendable`, since a `@Sendable` function calls it.
		func cycleVariantRecords() throws -> [CycleVariantRecord] {
			if let sharedAcrossFamilies, case let .built(record)? = records[Int(sharedAcrossFamilies.variantNamingFunction)], case let .built(sendableRecord) = Self.record(.built(record), functionName: nil, isMadeSendable: true, cycleParameters: [], callCycleArguments: []) {
				[CycleVariantRecord(record: sendableRecord, isInSendableFamily: true, labels: [], answers: [])]
			} else {
				try cycleVariants.map { variant in
					guard case let .built(built) = records[Int(variant)] else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
					let parameters = twoWaysParameters(of: variant).map(\.property)
					// The plan's function takes these, which the fold of `@Sendable` captures reads a call that closes on it as passing.
					functionParametersByVariant[Int(variant)] = parameters
					let labelsMadeAgain = refusesParametersMadeAgain ? Set(world.madeAgainProperties(of: variant).map(\.label)) : []
					guard !parameters.contains(where: { labelsMadeAgain.contains($0.label) }) else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
					// A member reached from a `@Sendable` function and from one that is not is one function, `@Sendable` once any call
					// builds it inside one, as the facts fold it over every call (`TypeFactsGraph.sendableMarks(of:graph:edgeOpens:oneFunctionGroups:initiallyMarked:)`)
					// and today's tree's plan marks its body (`VariantBodies.isSendable(_:)`).
					let isInSendableFamily = try ownSendableMark(of: variant)
					guard let captured = capturedParameters(of: variant) else {
						return CycleVariantRecord(record: built, isInSendableFamily: isInSendableFamily, parameters: parameters)
					}
					// The places stay outside `@Sendable` functions (`capturedPlacesArgument`), so a world that hands them to one is
					// not laid out (`TypeKeyLayout.checkSendableMarks()`).
					var withPlaces = built
					withPlaces.passedArguments = [Self.capturedPlacesArgument(slot: cycleVariantIndex[Int(variant)] ?? 0, captured: captured, handed: [], takesPlaces: true)]
					return CycleVariantRecord(record: withPlaces, isInSendableFamily: isInSendableFamily, parameters: parameters)
				}
			}
		}
		var twinRecords = [CycleVariantRecord]()
		for variant in zzTwins {
			twinBody = variant
			let made = try place(of: variant, body: body(of: variant))
			guard case let .built(built)? = made.record, capturedParameters(of: variant) == nil, sharedAcrossFamilies == nil else { throw NodeRecordRefusal.cycleMemberBuiltTwoWays }
			try twinRecords.append(CycleVariantRecord(record: built, isInSendableFamily: ownSendableMark(of: variant), parameters: parametersOfFunction(variant, isTwin: true).map(\.property)))
			twinBody = nil
		}
		self.cycleVariants = try cycleVariantRecords() + twinRecords
		// ZZ throwaway: a function that makes a builder value at its top, of the root's, would not read that of a caller that
		// holds its own: one function cannot take both (the `@Sendable` functions, head 2).
		for call in zzCalls where !(memberCallFactsByVariant[call.callee] ?? []).isEmpty {
			let holdsOwn = call.bindsNode || !(memberCallFactsByVariant[call.caller] ?? []).isEmpty || edgeBindingParametersByVariant[Int(call.caller)].contains { $0.property.label.contains("Builder_") }
			if ZZFlags.debug {
				FileHandle.standardError.write("ZZP \(call) \(holdsOwn)\n".data(using: .utf8)!)
			}
			if holdsOwn {
				throw NodeRecordRefusal.cycleMemberBuiltTwoWays
			}
		}
		// Last, so that a world refused for a kind reports that kind first.
		for declaration in 0..<Int32(declarationCount) where Self.owesFacts(declaration, in: world) {
			throw NodeRecordRefusal.readAnsweredTwoWays
		}
		rootBody = root.children
		// The root's declaration spells its own, as the tree's root does, then every place's.
		rootTypesDeclaredEscaping = world.scope(of: world.rootDeclaration).instantiable.typesDeclaredEscapingByItsDeclaration.union(root.escaping)
		holesPlacedPerPath = holesOnSeveralPaths.filter { kinds[Int($0)] == .seamHole }
		self.functionParametersByVariant = functionParametersByVariant
		self.records = records
		loopLevelsTypesInTree = seamLoops.loopLevelsTypes
		mockLoopSendableStructDeclarations = mockLoopLevels.sendableStructByLevel.sorted(by: { $0.key < $1.key }).flatMap(\.value.declaration)
			+ mockLoopLevels.plainStructByLevel.sorted(by: { $0.key < $1.key }).flatMap(\.value.declaration)
		mockEnteredPlacesUse = enteredSlots.flatMap { $0.slots.isEmpty ? nil : $0.use }
			?? (capturedLabelsByVariant.isEmpty ? nil : MockEnteredPlacesUse(entersNearest: false, passes: false, leavesOut: false, readsFieldBeforeNearest: false, sharesWalkKeys: false, slotCount: cycleVariants.count))
		mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable = enteredSlots.flatMap { Self.mockConfigurationTypeNamesHandedWithPlacesThatMustBeSendable(in: world, slots: $0) }
		self.kinds = kinds
		bodyEntries = world.isMockWorld ? entries : []
		declarationByVariant = (0..<Int32(world.variantCount)).map(world.declaration(of:))
		self.onlyIfAvailableAnswers = onlyIfAvailableAnswers
		membersReadingNoLevel = membersTakingNoLevel.isEmpty ? Self.membersReadingNoLevel(records: records, in: world, levels: mockLoopLevels) : []
	}

	/// The members of a mock's loops of builders taking their level (`MockLoopLevels.takingLevel`) whose every function
	/// `records` makes takes the level and reads none of it (`functionReads(passedArgumentNamed:of:)`).
	private static func membersReadingNoLevel(records: [PlaceRecord?], in world: some NodeRecordSources, levels: MockLoopLevels) -> Set<DeclarationID> {
		guard world.isMockWorld, !levels.takingLevel.isEmpty else { return [] }
		var reads = [DeclarationID: Bool]()
		for (variant, record) in records.enumerated() {
			guard case let .built(built)? = record, built.hasFunction else { continue }
			let member = world.declaration(of: VariantID(variant))
			guard levels.takingLevel.contains(member),
			      let levelName = levels.homeLevelByMember[member].flatMap({ levels.parameterNameByLevel[$0] })
			else { continue }
			let readsLevel = !built.passedArguments.contains(where: { $0.parameterName == levelName }) || functionReads(passedArgumentNamed: levelName, of: built)
			reads[member] = (reads[member] ?? false) || readsLevel
		}
		return Set(reads.compactMap { $0.value ? nil : $0.key })
	}

	/// How the records answer the world's receives and renames only if available, which a mock world's rows are compared
	/// against (`MockWorldsRows.differences(fromWorldsBuiltWhole:)`). Held as long as the records: a set and an answer per
	/// variant.
	let onlyIfAvailableAnswers: OnlyIfAvailableAnswers

	/// The record of `declaration`'s place in `variant`'s body. The root's variant has none.
	func record(of _: DeclarationID, variant: VariantID) -> PlaceRecord? {
		records[Int(variant)]
	}

	/// The root's body: a place for each of the root's children, in the order the root builds them, indented as a root's
	/// statements are.
	let rootBody: [GeneratedCode]
	/// The members of a mock's loops of builders whose every function this walk made takes their level and reads none of
	/// it, which a second walk leaves the level out of (`init(world:seamTree:seamHoles:outerDeclarations:declaredTypeNames:frontierRows:filledCalls:solvedCycleFunctionParameters:)`);
	/// empty for a second walk and for every other world.
	let membersReadingNoLevel: Set<DeclarationID>

	/// The names the root's tree declares `@escaping`, as the tree's root collects them (`ScopeGenerator.typesDeclaredEscaping`),
	/// which a seam's own root spells its parameters with.
	let rootTypesDeclaredEscaping: Set<TypeDescription>

	/// The class of each box a seam's own loop of builders holds its payloads in, by name, which the seam declares beside
	/// its initializers (`LoopLevelsType`); empty in every other world.
	let loopLevelsTypesInTree: [String: String]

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

	/// The index among `cycleVariantIndex`'s variants of the variant `entry` builds or closes on, or `nil` where it builds
	/// a place of its own.
	private static func calledVariant(of entry: BodyEntry, cycleVariantIndex: [Int?]) -> Int? {
		switch entry {
		case let .place(callee), let .closer(closingOn: callee, building: _):
			cycleVariantIndex[Int(callee)]
		}
	}

	/// A read of the struct `property`, which a place above binds under its label, as a call hands it on.
	private static func structRead(_ property: Property) -> PlaceRead {
		PlaceRead(argumentLabel: property.label, label: property.label, property: property, source: .binding(label: property.label))
	}

	/// The record of a call of the function of the per-type plan's variant at `index`, which builds `declaration`, passing
	/// its parameters `cycleArguments`: each the label's nearest declaration where the call is made, which the layout
	/// resolves there, `nil` where none is available yet, so each call hands its own answer.
	private static func callPlaceRecord(callingVariant index: Int, of declaration: DeclarationID, cycleArguments: [PlaceRead], from caller: VariantID, in world: some NodeRecordSources, enteredSlots: MockEnteredSlots?) throws(NodeRecordRefusal) -> PlaceRecord {
		// Every node a call reaches is built as a property: the root is called by none.
		guard let property = world.property(of: declaration) else { throw .noInitializer }
		let instantiable = world.scope(of: declaration).instantiable
		var closer = ClosingPlaceRecord(
			property: property,
			isErased: world.isErased(declaration),
			isExtension: instantiable.declarationType.isExtension,
			closedOnFunctionName: ScopeGenerator.functionName(toBuildPropertyNamed: property.label),
			forwardedProperties: instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property).sorted(),
			cycleArguments: cycleArguments,
		)
		closer.targetVariant = index
		// A mock's function on a cycle is handed its overrides and the places entered, as a call that closes the cycle on
		// it hands them (`closingRecord(closingOn:building:from:functionName:cycleArguments:in:enteredSlots:)`).
		if let enteredSlots {
			closer.passedArguments = mockCallArguments(to: declaration, labeled: property.label, from: .body(of: world.declaration(of: caller), slots: enteredSlots), bodyValues: cycleArguments, in: world).passed
		}
		return .closer(closer)
	}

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

	/// How many variants have a record, which is every variant but the root's.
	var recordCount: Int {
		declarationByVariant.indices.dropFirst().count { record(of: declarationByVariant[$0], variant: VariantID($0)) != nil }
	}

	/// Each variant's declaration.
	let declarationByVariant: [DeclarationID]

	/// By variant.
	let records: [PlaceRecord?]

	/// Each declaration's kind.
	let kinds: [NodeRecordKind]

	/// What each variant's body holds, in the order it builds it, by variant, in a mock root's world; empty in a production
	/// root's.
	let bodyEntries: [[BodyEntry]]

	/// The nearest declaration of a label above a call, by the depth on the walk's path of the place that declares it, or
	/// of the place still being built under the label, whose property is `nil`.
	private struct NearestDeclaration {
		let depth: Int
		let property: Property?
	}

	/// A call into a function a cycle closes on: the call that first builds the variant's place, or a call that closes the
	/// cycle, by the variant whose body holds it and its position among the body's entries.
	private enum CallIntoCycle: Hashable {
		case firstCall(of: VariantID)
		case closer(inBodyOf: VariantID, entry: Int)
		/// A later place of a mock's variant on a cycle, whose one function the first call's place makes.
		case laterPlace(inBodyOf: VariantID, entry: Int)
	}

	/// A place `init(world:seamTree:seamHoles:declaredTypeNames:)`'s walk is making: its variant, its node's edges in build
	/// order and the next to walk, what its body holds so far, and what the places walked beneath it hand it.
	private struct PlaceFrame {
		let variant: VariantID
		let edgeIndices: [Int]
		var next = 0
		var entries = [BodyEntry]()
		/// The variants on a cycle above the place that its tree closes on.
		var variantsClosedOn = Set<VariantID>()
		/// The places walked beneath the place and the walked places it shares, whose variants on a cycle its tree builds
		/// (`CycleVariantsBuilt`).
		var cycleVariantsBuiltFoldedIn = [VariantID]()
		/// What the body sees so far of each label a receive only if available reads, where its tree reads one.
		var nearestFollowedDeclarations: [String: NearestDeclaration]
		/// The labels the place's tree walked so far receives only if available from above it, with the forms they read.
		var followedLabelsReceived: [String: Set<Property>]
		/// The loop mates the functions of the places above it, beneath the root's body, make again at their tops, by label.
		var matesMadeAgainAbove = [String: Property]()
		/// The position on the walk's path of the nearest seam call at or above the place, or -1 where none is.
		var innermostSeamCall = -1
	}

	/// Whether a producer of the facts still owes `declaration`'s answers (`TypeFactsWorld.owedFacts(of:)`), which refuses
	/// its world as `readAnsweredTwoWays`. The mock root's records and bindings are not owed where mock roots are laid out
	/// from their records (`NodeRecordsObservation.laysOutMockRoots`, on by default); with it off, every mock world is
	/// refused. Nor, where records of filled calls are on too (`NodeRecordsObservation.recordsFilledCalls`), is the fill
	/// channel's bit of any world's declaration, which the channel owes beneath every fill it refuses
	/// (`TypeFactsFillRefusal`: every fill of a mock world, and a production fill that closes a cycle on its seam's path or is
	/// built again by a cycle): the one call whose fills the records make reads nothing of the caller's scope in them
	/// (`filledCallRefusal(of:in:filledCalls:)`), and every other refuses its world, a call on a cycle among them.
	private static func owesFacts(_ declaration: DeclarationID, in world: some NodeRecordWholeWorld) -> Bool {
		var owedOnlyOutsideTests: TypeFactsOwedFacts = [.mockRootRecord, .mockRootBinding]
		if NodeRecordsObservation.recordsFilledCalls(inMockWorld: world.isMockWorld) {
			owedOnlyOutsideTests.insert(.fillBeingBuilt)
		}
		return !world.owedFacts(of: declaration).subtracting(owedOnlyOutsideTests).isEmpty
	}

	/// Refuses `declaration`'s world where it is an `ErasedInstantiator` or a `SendableErasedInstantiator` whose first
	/// generic argument is not the `@Forwarded` properties of the type it builds: an error the tree reports where it builds
	/// the place (`ErasedInstantiatorForwardedPropertiesMismatchError`), which the records cannot, so the world keeps its
	/// tree, in a run no test observes too, which builds no tree beside a root's records. A production fill's place is not
	/// checked here: the tree checked it seeing through its hole's modules, and a seam world's root throws its error before
	/// its records are made (`erasedInstantiatorForwardedPropertiesMismatchAtHole(in:declaredTypeNames:)`). A mock world's
	/// fill is checked here without them.
	private static func checkForwardsBuiltTypesProperties(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts, declaredTypeNames: DeclaredTypeNames?) throws(NodeRecordRefusal) {
		switch world.kind(of: declaration) {
		case .erasedInstantiator, .sendableErasedInstantiator:
			guard let declaredTypeNames, let property = world.property(of: declaration), world.isMockWorld || world.construction(of: declaration) != .fill else { return }
			let forwardsBuiltTypesProperties = property.firstGenericMatchesForwardedProperties(of: world.scope(of: declaration).instantiable, declaringModuleNames: [], declaredTypeNames: declaredTypeNames)
			guard forwardsBuiltTypesProperties else { throw .erased }
		case .constant, .instantiator, .sendableInstantiator, .lazy, .sendableLazy, .alias, .hole:
			break
		}
	}

	/// The kind of record `declaration` is made as, or the first refusal it holds (`kindAndRefusals(of:in:filledCalls:)`).
	private static func kind(of declaration: DeclarationID, in world: some NodeRecordSources, filledCalls: inout FilledCallRecordsMemo) throws(NodeRecordRefusal) -> NodeRecordKind {
		let (kind, refusals) = kindAndRefusals(of: declaration, in: world, filledCalls: &filledCalls)
		if let refusal = refusals.first {
			throw refusal
		}
		return kind
	}

	/// The kind `declaration` is made as, and every refusal it holds: those of the claim a kind makes of it, and
	/// every check of `builtByInitializer` the claim does not discharge (`refusalsOfBuiltByInitializer(_:in:)`). A node of two kinds,
	/// one claimed, is still refused for the other.
	/// - Parameter filledCalls: The records of the world's filled calls made so far, which a filled call's claim reads.
	static func kindAndRefusals(of declaration: DeclarationID, in world: some NodeRecordSources, filledCalls: inout FilledCallRecordsMemo) -> (kind: NodeRecordKind, refusals: [NodeRecordRefusal]) {
		let claim = claim(of: declaration, in: world, filledCalls: &filledCalls)
		var discharged = claim?.discharges ?? []
		// A production node on a cycle that a lane's kind claims is that kind's record, and the walk closes the cycle on it
		// as on a node of kind `cycle` (`NodeRecords+Cycle.swift`).
		if claim != nil, !world.isMockWorld, world.isOnCycle(declaration) {
			discharged.insert(.cycle)
		}
		let refusals = (claim?.refusals ?? []) + refusalsOfBuiltByInitializer(declaration, in: world).filter { !discharged.contains($0) } + loopRefusals(of: declaration, in: world)
		return (claim?.kind ?? .builtByInitializer, refusals)
	}

	/// What a kind claims of `declaration`, or `nil` where none does. Each production kind is one term of the production
	/// chain, after the test's, in the order of `NodeRecordKind`'s cases, calling its file's classifier, which returns
	/// `nil` for a node not of its kind: `?? <kind>Claim(of: declaration, in: world)`. A mock root's world asks the terms
	/// that make a record of their own first, at most one of which applies to a node: a public mock call, a test's claim, a
	/// rename, which reads no override, and last the production record decorated with the node's override
	/// (`mockConstructionClaim(of:in:filledCalls:)`); production's terms that only mark the node join the term that makes its record,
	/// in a union whose order cannot matter (`joiningProductionMarks(_:to:of:in:)`).
	private static func claim(of declaration: DeclarationID, in world: some NodeRecordSources, filledCalls: inout FilledCallRecordsMemo) -> NodeRecordClaim? {
		// A test's claim comes first, so that it can claim a node another kind would. A row of the mock worlds' shared graph
		// is a mock world's, so production's kinds are claimed of a whole world alone.
		guard !world.isMockWorld, let world = world.wholeWorld else {
			// One term makes the record, and production's marks join it (`joiningProductionMarks(_:to:of:in:)`).
			// A row holds no call of another module's public mock (`MockWorldsTable`), so only a whole world's claims one.
			return world.wholeWorld.flatMap { publicMockCallClaim(of: declaration, in: $0, filledCalls: &filledCalls) }.map { joiningProductionMarks([.erased, .lazy], to: $0, of: declaration, in: world) }
				?? testClaim(of: declaration, in: world)
				// A public mock's place is its builder's site, as a seam's is (`seamHoleClaim(of:in:)`); an internal mock's
				// world holds no place, only values `mock()` takes that its tree cannot build.
				?? (world.mockRootNames.publicMock != nil ? seamHoleClaim(of: declaration, in: world) : nil)
				?? renameClaim(of: declaration, in: world)
				// A fill of a call is built as its type's initializer builds it, reading no override (`fillClaim(of:in:)`). A row
				// holds no fill.
				?? world.wholeWorld.flatMap { fillClaim(of: declaration, in: $0) }
				// So is each node only a fill's tree builds (`insideFillClaim(of:in:filledCalls:)`).
				?? world.wholeWorld.flatMap { insideFillClaim(of: declaration, in: $0, filledCalls: &filledCalls) }
				// Asked last: it claims every node of a mock root's world that no kind before it claimed.
				?? mockConstructionClaim(of: declaration, in: world, filledCalls: &filledCalls)
		}
		// A hole is claimed apart from the chains below, which the compiler cannot type-check as one.
		guard let claim = testClaim(of: declaration, in: world) ?? seamHoleClaim(of: declaration, in: world) else {
			let seamClaim = inlineSeamClaim(of: declaration, in: world)
				?? filledSeamCallClaim(of: declaration, in: world, filledCalls: &filledCalls)
				?? seamCallClaim(of: declaration, in: world)
			let answerReadingClaim = seamClaim
				?? fillClaim(of: declaration, in: world)
				?? unavailableDependencyClaim(of: declaration, in: world)
				?? receivesOnlyIfAvailableClaim(of: declaration, in: world)
				?? renameClaim(of: declaration, in: world)
			return answerReadingClaim
				?? erasedClaim(of: declaration, in: world)
				?? lazyClaim(of: declaration, in: world)
				?? sendableClaim(of: declaration, in: world)
				?? cycleClaim(of: declaration, in: world)
		}
		return claim
	}

	/// The claim a test makes of `declaration` by its type's name (`NodeRecordsObservation.claimsForTesting`).
	private static func testClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> NodeRecordClaim? {
		NodeRecordsObservation.claimsForTesting[world.scope(of: declaration).instantiable.concreteInstantiable.asSource].map { discharged in
			NodeRecordClaim(kind: .builtByInitializer, discharges: Set(discharged.compactMap(NodeRecordRefusal.init(rawValue:))))
		}
	}
}

/// What a kind claims of a node (`NodeRecords.claim(of:in:)`): the kind its record is made as, the refusals of
/// `refusalsOfBuiltByInitializer(_:in:)` the kind discharges, which are the kinds it makes, and any refusal of its own the node holds, of its
/// kind but a shape it does not make yet.
struct NodeRecordClaim: Sendable {
	let kind: NodeRecordKind
	let discharges: Set<NodeRecordRefusal>
	var refusals = [NodeRecordRefusal]()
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

extension NodeRecords {
	/// Whether a node of `kind` gets a `.built` record (`VariantRecordMaker.record(of:declaration:kind:…)`), the one record
	/// that declares a builder function, which a loop member's `__safeDI_<label>_received` function calls. A kind that makes
	/// an alias record, a call of another module's public mock that fills a place among them, declares none, so no such
	/// function is named for it.
	static func makesBuiltRecord(_ kind: NodeRecordKind, of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Bool {
		switch kind {
		case .builtByInitializer, .inlineSeam, .receivesOnlyIfAvailable, .erased, .lazy, .sendable, .seamHole, .cycle, .mockConstruction:
			true
		case .seamCall, .unavailableDependency, .rename, .mockUnavailableDependency:
			false
		case .publicMockCall:
			!fillsAPlace(declaration, in: world)
		}
	}

	/// The types `declaration`'s function spells `@escaping`: those its initializer, its hand-written mock or its seam's
	/// signature declares so, and `childrensEscaping`, its children's.
	static func typesDeclaredEscaping(by declaration: DeclarationID, in world: some NodeRecordSources, besideChildrens childrensEscaping: Set<TypeDescription>) -> Set<TypeDescription> {
		let scope = world.scope(of: declaration)
		let instantiable = scope.instantiable
		// Starting from the children's set shares its storage, so a node that declares nothing `@escaping`, nearly every one,
		// copies and hashes nothing. The declaration spells its own, a name a non-erased rename hands a receiver that
		// declares it `@escaping` included, as the tree's scope does (`ScopeGenerator.typesDeclaredEscaping`).
		var escaping = childrensEscaping
		escaping.formUnion(instantiable.typesDeclaredEscapingByItsDeclaration)
		// A call of a seam spells the builder types its signature declares `@escaping` so, as its tree does.
		escaping.formUnion(scope.seamCall?.typesDeclaredEscaping ?? [])
		return escaping
	}

	/// What makes one variant's record, from its children's places and what the whole-world passes found
	/// (`init(world:seamTree:seamHoles:outerDeclarations:declaredTypeNames:)`): the per-variant function a world's walk and
	/// the rows of the mock worlds' shared graph (`MockWorldsRows`) share. It holds what the passes found for as long as the
	/// walk that made it.
	struct VariantRecordMaker<World: NodeRecordSources> {
		let world: World
		let seamCallRoutes: SeamCallRoutes
		let mockNamesReadApart: MockNamesReadApart
		let onlyIfAvailableAnswers: OnlyIfAvailableAnswers
		let mockLoopLevels: MockLoopLevels
		/// The world's loops of builders (`NodeRecordLoopFacts.loopsOfBuilders`), read once for the walk.
		let loopsOfBuilders: TypeFactsGraph?
		/// The level's overrides each function between a member of a mock's loop of builders and a call inside it that closes
		/// a cycle on a member of that loop takes, to hand on (`mockLoopLevelCarriers(entries:in:levels:slots:)`).
		var carriedLoopLevelByDeclaration = [DeclarationID: NodeRecords.MockLoopLevelCarrier]()
		let enteredSlots: MockEnteredSlots?
		/// The call of each deferred parameter's autoclosure that the seam's own rename keeping its label is bound from.
		let autoclosureCallByLabel: [String: String]
		/// By declaration, whether it has a configuration to read its overrides from; `nil` where every declaration has one.
		let hasConfigurationByDeclaration: [Bool]?
		/// By declaration, the node that starts the `@Sendable` `@autoclosure` extraction whose locals it reads
		/// (`checkSendableAutoclosureExtractions(in:slots:)`); `nil` where no node starts one.
		let sendableAutoclosureExtractionStartByDeclaration: [DeclarationID?]?
		/// The holes of a public mock root whose tree holds places, on whose routes its calls of other modules' public mocks
		/// find the members of its own struct they pass builders up as; `nil` for any other root.
		var publicMockRootHoles: SeamHoles?
		/// The labels each rename of a mock world with no cycle, and each constant of a mock world, reads under the label
		/// itself, by variant: a label its calls see under different names apart, which the function of every variant above
		/// it up to the nearest that takes the label as a parameter reads there (`cycleParameters(of:)`), rather than the
		/// name apart its first call sees.
		var labelsReadAsCallersParameter = [VariantID: Set<String>]()
		/// The labels of `labelsReadAsCallersParameter` each such variant is built with in the mock root's body too, by variant:
		/// its read there is of the name the mock root binds the label's form apart by (`PlaceRead.rootBodyLabel`).
		var labelsReadInRootBody = [VariantID: Set<String>]()
		/// The labels each variant of a mock world takes as parameters named as the labels themselves because its calls see
		/// them under different names apart (`cycleParameters(of:)`), by variant: its construction reads the parameter, never
		/// the name apart its first call sees.
		var labelsTakenUnderTheirOwnName = [VariantID: Set<String>]()
		/// The labels a call of another module's seam, made again where a call beneath it closes on it, reads by its name there
		/// rather than its first call's answer, by variant.
		var labelsReadByNameWhereCallsCloseOn = [VariantID: Set<String>]()

		/// `record` with each read of a label `variant` is built with in the mock root's body (`labelsReadInRootBody`) marked
		/// with the name the root's body sees the read's form, or its unwrapped form, apart by.
		func readingRootNames(of variant: VariantID, in record: BuiltPlaceRecord) -> BuiltPlaceRecord {
			guard let labels = labelsReadInRootBody[variant], let rootVariant = world.wholeWorld?.rootVariant, let namesByLabel = mockNamesReadApart.namesApartSeenInBodies[rootVariant] else { return record }
			var record = record
			for index in record.arguments.indices where labels.contains(record.arguments[index].label) {
				let read = record.arguments[index]
				record.arguments[index].rootBodyLabel = namesByLabel[read.label].flatMap { names in [read.property.typeDescription, read.property.typeDescription.unwrapped].lazy.compactMap { names[$0] }.first }
			}
			return record
		}

		/// The record of `variant`, a node of `kind`, made of `memberCallPlaces` (empty but on a route to a seam's hole) and
		/// `children`, its children's places, and the types its function
		/// spells `@escaping`. `instanceProperties` are what a receive by value reads as a wrapper's instance, which every
		/// record of a construction passes its arguments. A filled call's record reads `childPlaces`, its children's places
		/// by declaration, and `typesDeclaredEscapingOf`, the escaping types of a declaration's first variant.
		func record(
			of variant: VariantID,
			declaration: DeclarationID,
			kind: NodeRecordKind,
			memberCallPlaces: [GeneratedCode],
			children: [GeneratedCode],
			childrensEscaping: Set<TypeDescription>,
			functionName: String?,
			isMadeSendable: Bool,
			cycleParameters: [Property],
			labelsTakenAsParameters: Set<String>,
			rebindingCalls: [DeclarationID: ClosingPlaceRecord] = [:],
			rebindingCallsTakingNoLevel: Set<DeclarationID> = [],
			callCycleArguments: [PlaceRead],
			instanceProperties: Set<Property>,
			childPlaces: [(declaration: DeclarationID, variant: VariantID, place: GeneratedCode)],
			typesDeclaredEscapingOf: (DeclarationID) -> Set<TypeDescription>,
			functionsClosedOnOutsideOf: (VariantID) -> Set<String>,
			functionsAroundCallClosedOnBy: (VariantID) -> Set<String>,
			cycleVariantsMadeBefore: (() throws(NodeRecordRefusal) -> [CycleVariantRecord])? = nil,
			filledCallsClosedOnBy: (VariantID) -> [(variant: VariantID, declaration: DeclarationID, instanceProperties: Set<Property>)],
			sitePath: [Property]?,
			filledCalls: inout FilledCallRecordsMemo,
		) throws(NodeRecordRefusal) -> (record: PlaceRecord, escaping: Set<TypeDescription>) {
			let escaping = NodeRecords.typesDeclaredEscaping(by: declaration, in: world, besideChildrens: childrensEscaping)
			// A member of a loop of builders first makes again the members its tree receives, whatever its kind
			// (`NodeRecords+Loops.swift`).
			// A place of a seam's own mock is bound from its builder, and a dependency `mock()` takes as a `@Sendable` autoclosure
			// from its local, before the node's children, which read it, and the member
			// calls a `@Sendable` builder function makes on a route to a hole's place (`memberCallPlaces`) come first of all.
			let builtChildren = children
			// A member of a loop of builders that makes again a member taking overrides takes its level's overrides
			// (`mockLoopLevels(in:)` puts it in `takingLevel`), which `mockLoopLevelArgument` hands it, entered places included,
			// so a member's rebinding never lacks the places a member it makes again takes.
			// A fill that returns an instantiator's builder first calls each inner seam's function it is handed with the value the
			// instantiator forwards, `()` where it forwards nothing, one value as itself, several as the labeled tuple it forwards,
			// as the tree does.
			let forwardedInnerScopePlaces: [GeneratedCode] = world.wholeWorld.map { wholeWorld -> [GeneratedCode] in
				let innerScopes = filledCalls.innerScopesCalledWithForwardedValue(byFill: variant, in: wholeWorld)
				guard !innerScopes.isEmpty else { return [] }
				let forwardedLabels = world.scope(of: declaration).instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property).sorted().map(\.label)
				let forwardedValue = forwardedLabels.count == 1 ? forwardedLabels.joined() : "(\(forwardedLabels.map { "\($0.spelledAsArgumentLabel): \($0)" }.joined(separator: ", ")))"
				// Each binding is a place of its own, which declares the struct under the label of the function it calls, typed as
				// the struct the places of the fill's tree read, so they read the struct, declared in the builder function, not the
				// function the fill takes.
				return innerScopes.map { innerScope in
					let label = innerScope.label
					let line = "let \(label) = \(label)(\(forwardedValue))"
					let reads = ([label] + forwardedLabels).map { name in
						PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: .simple(name: name)), source: .binding(label: name))
					}
					let record = AliasPlaceRecord(property: innerScope, fulfillingProperty: nil, text: line, reads: reads)
					return .indented(.place(PlacePlan(code: .text("\(line)\n"), record: .alias(record))), by: ScopeGenerator.standardIndent)
				}
			} ?? []
			let leadingPlaces = forwardedInnerScopePlaces + memberCallPlaces
			// A call of a seam takes no cycle parameter (`seamCallRecord`): it makes again before its guard each mate its parent
			// wraps through a `_received` function, as the tree does, since a mate's `_received` function makes it again through
			// its own function, which would capture the mate before it is declared.
			let loopCycleParameters = kind == .seamCall && !world.isMockWorld ? cycleParameters.filter { parameter in
				!rebindingCalls.keys.contains { world.property(of: $0)?.label == parameter.label }
			} : cycleParameters
			func childrenRebindingItself(with ownFunctionArguments: [PassedArgument]) -> [GeneratedCode] {
				leadingPlaces + NodeRecords.mockBindingsAtTopOfFunction(of: declaration, in: world).map(\.place) + NodeRecords.loopRebindings(
					of: variant,
					functionName: functionName,
					cycleParameters: loopCycleParameters,
					labelsTakenAsParameters: labelsTakenAsParameters,
					rebindingCalls: rebindingCalls,
					rebindingCallsTakingNoLevel: rebindingCallsTakingNoLevel,
					in: world,
					mockLoopLevels: mockLoopLevels,
					ownFunctionArguments: ownFunctionArguments,
					enteredSlots: enteredSlots,
					namesApartSeen: mockNamesReadApart.namesApartSeenInBodies[variant] ?? [:],
				) + builtChildren
			}
			// A fill, or a node a fill's tree builds, passes `nil` for a receive only if available that no declaration answers
			// anywhere on its path (`fillOnlyIfAvailableDischarges`); one the world finds unavailable otherwise keeps the tree.
			// In a mock's world the answers hand a fill of a called public mock what the called mock's places carry to it, as
			// they hand a seam call's fills theirs (`OnlyIfAvailableAnswers`), so every receive they find unavailable there
			// is one nothing answers, which the walk passes `nil` too.
			if kind == .builtByInitializer, !world.isMockWorld {
				let passedNil = onlyIfAvailableAnswers.unavailableProperties(of: variant).subtracting(onlyIfAvailableAnswers.unavailablePropertiesAnsweredByNothing(of: variant))
				guard !world.scope(of: declaration).instantiable.dependencies.contains(where: { $0.source == .received(onlyIfAvailable: true) && passedNil.contains($0.property) }) else { throw NodeRecordRefusal.onlyIfAvailable }
			}
			// A hand-written mock a fill's tree builds the node with passes an argument without a default no dependency of the
			// type is passed to (one only an `#if` clause the build does not select declares, in a build that compiles no
			// generated mock) the value of its own name, as the walk does (`Initializer.createHandWrittenMockArgumentList`) and
			// as a node the mock's own tree builds so is passed it (`argumentsPassedTheirOwnName(of:given:)`).
			let fillTreeHandWrittenMock = kind == .mockConstruction ? nil : NodeRecords.fillTreeHandWrittenMock(of: declaration, in: world)
			// Each kind's record, in a function of its own, so that the stack beneath a record holds no other kind's values.
			func builtByInitializerPlace(children: [GeneratedCode]) throws(NodeRecordRefusal) -> PlaceRecord {
				try .built(NodeRecords.readingInlinePlaceBuilder(NodeRecords.builtByInitializerRecord(of: declaration, variant: variant, in: world, unavailableProperties: onlyIfAvailableAnswers.unavailableProperties(of: variant), lazilyInstantiatedInstanceProperties: instanceProperties.union(onlyIfAvailableAnswers.optionalWrappersInstancesRead(by: variant)), construction: fillTreeHandWrittenMock, argumentsOfOtherValues: NodeRecords.argumentsPassedTheirOwnName(of: fillTreeHandWrittenMock?.function, given: world.scope(of: declaration).instantiable.dependencies), typesDeclaredEscaping: escaping, children: children), of: declaration, variant: variant, in: world))
			}
			func inlineSeamPlace(children: [GeneratedCode]) throws(NodeRecordRefusal) -> PlaceRecord {
				try .built(NodeRecords.inlineSeamRecord(of: declaration, variant: variant, in: world, lazilyInstantiatedInstanceProperties: instanceProperties, typesDeclaredEscaping: escaping, children: children))
			}
			func seamCallPlace(children: [GeneratedCode]) throws(NodeRecordRefusal) -> PlaceRecord {
				try .alias(NodeRecords.fillsAPlace(declaration, in: world)
					? NodeRecords.filledSeamCallRecord(of: declaration, variant: variant, in: world, records: filledSeamCallRecords(), answers: onlyIfAvailableAnswers, lazilyInstantiatedInstanceProperties: instanceProperties, typesDeclaredEscaping: escaping, childPlaces: childPlaces, typesDeclaredEscapingOf: typesDeclaredEscapingOf, functionsClosedOnOutsideOf: functionsClosedOnOutsideOf, functionsAroundCallClosedOnBy: functionsAroundCallClosedOnBy, cycleVariantsMadeBefore: cycleVariantsMadeBefore, reenteredCallsClosedOnBy: reenteredCallsClosedOnBy, closesOnCall: { fillVariant in filledCallsClosedOnBy(fillVariant).contains { $0.declaration == declaration } }, loopRebindings: Array(children.dropLast(builtChildren.count)), labelsReadByNameWhereCallsCloseOn: labelsReadByNameWhereCallsCloseOn[variant] ?? [])
					: NodeRecords.seamCallRecord(of: declaration, variant: variant, in: world, routes: seamCallRoutes, sitePath: sitePath, answers: onlyIfAvailableAnswers, lazilyInstantiatedInstanceProperties: instanceProperties, typesDeclaredEscaping: escaping, loopRebindings: Array(children.dropLast(builtChildren.count)), children: builtChildren))
			}
			func receivesOnlyIfAvailablePlace(children: [GeneratedCode]) throws(NodeRecordRefusal) -> PlaceRecord {
				try .built(NodeRecords.receivesOnlyIfAvailableRecord(
					of: declaration,
					variant: variant,
					in: world,
					answers: onlyIfAvailableAnswers,
					cycleParameterLabels: Set(cycleParameters.map(\.label)),
					lazilyInstantiatedInstanceProperties: instanceProperties,
					typesDeclaredEscaping: escaping,
					children: children,
				))
			}
			func renamePlace() throws(NodeRecordRefusal) -> PlaceRecord {
				try .alias(NodeRecords.renameRecord(
					of: declaration,
					variant: variant,
					in: world,
					answers: onlyIfAvailableAnswers,
					rootWrapperInstances: instanceProperties,
					// The root declares no rename through a variant of its own, so it is the scope of each rename among its edges.
					autoclosureCall: world.edges(from: world.rootDeclaration).contains(declaration) ? world.property(of: declaration).flatMap { autoclosureCallByLabel[$0.label] } : nil,
					nameReadApart: labelsReadAsCallersParameter[variant] == nil ? mockNamesReadApart.namesReadByRenames[variant] : nil,
					wrapperReadApart: mockNamesReadApart.wrapperNamesReadByRenames[variant],
					// A rename inside a fill reads what its fill binds of the label: the value of a memo its tree reads inside a
					// `@Sendable` function, or the memo of a deferred field.
					fillBinding: world.wholeWorld.flatMap { wholeWorld in
						NodeRecords.rename(of: declaration, in: world).flatMap { filledCalls.fillBinding(ofLabel: $0.fulfillingProperty.label, above: variant, in: wholeWorld) }
					},
				))
			}
			func cyclePlace(children: [GeneratedCode]) throws(NodeRecordRefusal) -> PlaceRecord {
				try .built(NodeRecords.cycleRecord(of: declaration, variant: variant, in: world, lazilyInstantiatedInstanceProperties: instanceProperties, typesDeclaredEscaping: escaping, children: children))
			}
			func mockConstructionPlace(children: [GeneratedCode]) throws(NodeRecordRefusal) -> PlaceRecord {
				// A place whose function takes a label as a cycle parameter reads it from that parameter, which each call passes
				// as it sees it, as a production place does (`receivesOnlyIfAvailableRecord`). The label names the form: a
				// declaration of the label of another type than a receive of it beneath is rejected as hiding it
				// (`DependencyTreeGeneratorError.hiddenReceivedProperties`).
				try .built(readingRootNames(of: variant, in: NodeRecords.mockDecoratedRecord(of: declaration, variant: variant, in: world, unavailableProperties: onlyIfAvailableAnswers.unavailableProperties(of: variant).filter { property in !cycleParameters.contains { $0.label == property.label } }, lazilyInstantiatedInstanceProperties: instanceProperties, receivesBoundAgain: mockNamesReadApart.receivesBoundAgain[Int(variant)].filter { labelsReadAsCallersParameter[variant]?.contains($0.property.label) != true }, enteredSlots: enteredSlots, hasConfigurationByDeclaration: hasConfigurationByDeclaration, sendableAutoclosureExtractionStartByDeclaration: sendableAutoclosureExtractionStartByDeclaration, wrapperArgumentNames: mockNamesReadApart.wrapperArgumentNames[Int(variant)].filter { labelsReadAsCallersParameter[variant]?.contains($0.key.label) != true && labelsTakenUnderTheirOwnName[variant]?.contains($0.key.label) != true }, instanceArgumentNames: (mockNamesReadApart.instanceArgumentNames[variant] ?? [:]).filter { !onlyIfAvailableAnswers.unavailableProperties(of: variant).contains($0.key) }, typesDeclaredEscaping: escaping, children: children)))
			}
			func makeRecord(children: [GeneratedCode]) throws(NodeRecordRefusal) -> PlaceRecord {
				switch kind {
				// A hole's place is made above, from no record.
				case .builtByInitializer, .erased, .lazy, .sendable, .seamHole:
					// One record serves the four: what tells them apart, it reads of the node. A fill, or a node a fill's tree builds,
					// passes `nil` for each receive only if available the world finds unavailable on its path, as the walk does
					// (`fillOnlyIfAvailableDischarges`); every other node of these kinds that receives one is refused by its claim.
					try builtByInitializerPlace(children: children)
				case .inlineSeam:
					try inlineSeamPlace(children: children)
				case .seamCall:
					// A call of a seam makes again the members of a loop of builders it makes before its guard, and builds its
					// children after it. A filled call's record holds its fills and dispatchers (`filledSeamCallRecord`), whose
					// escaping types it reads by declaration, each fill's node reached on the call's one route.
					try seamCallPlace(children: children)
				case .receivesOnlyIfAvailable:
					try receivesOnlyIfAvailablePlace(children: children)
				case .unavailableDependency:
					try .alias(NodeRecords.unavailableDependencyRecord(of: declaration, in: world))
				case .rename:
					try renamePlace()
				case .cycle:
					try cyclePlace(children: children)
				case .mockConstruction:
					try mockConstructionPlace(children: children)
				case .mockUnavailableDependency:
					try .alias(NodeRecords.mockUnavailableDependencyRecord(of: declaration, in: world))
				case .publicMockCall:
					try publicMockCallPlace(children: children)
				}
			}
			// A filled seam call's records read its callers from the world's parents, which differ by world; the table shares no
			// fill (`MockWorldsTable`), so no row holds such a call, and a row refuses one rather than read them unlogged.
			func filledSeamCallRecords() -> Result<FilledCallRecords, NodeRecordRefusal> {
				world.wholeWorld.map { filledCalls.records(of: declaration, variant: variant, in: $0) } ?? .failure(.fill)
			}
			// The filled calls enclosing this one that a fill of it builds again, each as the fill declares it in its place
			// (`inPlaceCallRecords(of:variant:in:records:answers:lazilyInstantiatedInstanceProperties:typesDeclaredEscaping:)`), by
			// its function's name.
			// Each is the call's function declared again (`NodeRecords.reenteredCall`): it begins with the rebindings the call's
			// own function begins with, and reads by name a label the fill, or a fill of the enclosing call whose tree holds this
			// call, declares around the place.
			func reenteredCallsClosedOnBy(_ fillVariant: VariantID, declaredAroundFill: [Property]) -> Result<[String: AliasPlaceRecord], NodeRecordRefusal> {
				var calls = [String: AliasPlaceRecord]()
				for closedOn in filledCallsClosedOnBy(fillVariant) where closedOn.declaration != declaration && world.scope(of: closedOn.declaration).publicMockCall == nil {
					guard let wholeWorld = world.wholeWorld, case let .success(records) = filledCalls.records(of: closedOn.declaration, variant: closedOn.variant, in: wholeWorld) else { return .failure(.fill) }
					let labelsReadByName = labelsReadByNameWhereCallsCloseOn[closedOn.variant] ?? []
					let typesDeclaredEscaping = NodeRecords.typesDeclaredEscaping(by: closedOn.declaration, in: world, besideChildrens: [])
					let reentered = Result { () throws(NodeRecordRefusal) in
						let made = try NodeRecords.inPlaceCallRecords(of: closedOn.declaration, variant: closedOn.variant, in: world, records: records, answers: onlyIfAvailableAnswers, lazilyInstantiatedInstanceProperties: closedOn.instanceProperties, typesDeclaredEscaping: typesDeclaredEscaping, labelsReadByName: labelsReadByName)
						// The enclosing call's record is made after this one, so of the rebindings its function begins with only the one of
						// its own builder is known here, which needs nothing of its walk: a mate it makes again is read where the fill
						// declares it, as before (a deliberate gap beside the call's own fills, `filledSeamCallRecord`, which hand every
						// rebinding; `seam-hole-fills.md`).
						var loopRebindings = [GeneratedCode]()
						for rebinding in NodeRecords.loopRebindings(of: closedOn.variant, functionName: nil, cycleParameters: [], in: world, mockLoopLevels: mockLoopLevels, ownFunctionArguments: [], enteredSlots: enteredSlots) {
							if case let .closer(closer)? = rebinding.placeRecord, closer.closedOnFunctionName == made.construction.functionName {
								loopRebindings.append(rebinding)
							}
						}
						// Only a call made again that is passed `nil` for a label it receives only if available reads one by name.
						let isPassedNil = onlyIfAvailableAnswers.unavailableProperties(of: closedOn.variant).contains { !labelsReadByName.contains($0.label) }
						let declaredAround = declaredAroundFill + (isPassedNil ? NodeRecords.declarationsAroundEveryFill(of: records, holding: declaration, in: world) : [])
						return try (made.construction.functionName, NodeRecords.reenteredCall(made.reentered, of: closedOn.declaration, variant: closedOn.variant, in: world, records: records, answers: onlyIfAvailableAnswers, lazilyInstantiatedInstanceProperties: closedOn.instanceProperties, typesDeclaredEscaping: typesDeclaredEscaping, labelsReadByName: labelsReadByName, loopRebindings: loopRebindings, declaredAround: declaredAround))
					}
					guard case let .success((functionName, call)) = reentered else { return reentered.map { _ in [:] } }
					calls[functionName] = call
				}
				return .success(calls)
			}
			// A row of the mock worlds' shared graph holds no call of another module's public mock (`MockWorldsTable`), so only a
			// whole world's walk makes the record of one.
			func publicMockCallPlace(children: [GeneratedCode]) throws(NodeRecordRefusal) -> PlaceRecord {
				guard let wholeWorld = world.wholeWorld else { throw NodeRecordRefusal.publicMockCallFills }
				// A public mock root's call passes up the members of the root's own struct on its route.
				let ownStructRoute = publicMockRootHoles == nil ? nil : PublicMockCallRoute(routes: seamCallRoutes, sitePath: sitePath)
				// A call that fills a builder declares its fills and level functions in its function (`publicMockFilledCallRecord`).
				guard NodeRecords.fillsAPlace(declaration, in: wholeWorld) else {
					return try .built(NodeRecords.publicMockCallRecord(of: declaration, variant: variant, in: wholeWorld, receivesBoundAgain: mockNamesReadApart.receivesBoundAgain[Int(variant)], wrapperArgumentNames: mockNamesReadApart.wrapperArgumentNames[Int(variant)], enteredSlots: enteredSlots, typesDeclaredEscaping: escaping, ownStructRoute: ownStructRoute, loopRebindings: Array(children.dropLast(builtChildren.count)), isInsideFillTree: FillInnerScopes.isInsideFill(declaration, in: wholeWorld)))
				}
				let records = filledCalls.publicMockRecords(of: declaration, variant: variant, placedAt: publicMockRootHoles == nil ? nil : sitePath, in: wholeWorld)
				// The enclosing calls of other modules' public mocks that this call's fills close cycles on, each as a fill declares
				// it in its place (`publicMockFilledCallRecord`), by its function's name.
				var enclosingCallsReenteredByFills = [String: AliasPlaceRecord]()
				if case let .success(made) = records {
					for (_, fillVariant, _) in childPlaces where made.fills.contains(where: { $0.facts.declaration == world.declaration(of: fillVariant) }) {
						for (closedOn, closedOnDeclaration, _) in filledCallsClosedOnBy(fillVariant) where closedOnDeclaration != declaration && world.scope(of: closedOnDeclaration).publicMockCall != nil {
							// The enclosing call's root level functions are called with what this call's fill binds of the values
							// they read, as the walk hands them the fill's own value, and with the caller's declaration of the rest.
							let closedOnRecords = filledCalls.publicMockRecords(of: closedOnDeclaration, variant: closedOn, reenteredFrom: fillVariant, in: wholeWorld)
							let reentered = try NodeRecords.publicMockFilledCallRecord(of: closedOnDeclaration, variant: closedOn, in: wholeWorld, records: closedOnRecords, fillsSharingTheirType: [], receivesBoundAgain: mockNamesReadApart.receivesBoundAgain[Int(closedOn)], wrapperArgumentNames: mockNamesReadApart.wrapperArgumentNames[Int(closedOn)], loopRebindings: [], enteredSlots: enteredSlots, typesDeclaredEscaping: NodeRecords.typesDeclaredEscaping(by: closedOnDeclaration, in: world, besideChildrens: []), childPlaces: [], typesDeclaredEscapingOf: typesDeclaredEscapingOf, variantIsBuiltInSendableFunction: wholeWorld.sendableMarkOfOwnCalls(closedOn) ?? false, ownStructRoute: ownStructRoute, makesReenteredCallOnly: true)
							for name in reentered.declaredFunctionNames {
								enclosingCallsReenteredByFills[name] = reentered
							}
						}
					}
				}
				// The fills whose type another fill of the world builds, whose function calls the body they may share
				// (`publicMockFilledCallRecord`).
				var fillsSharingTheirType = Set<String>()
				if case let .success(made) = records {
					for fill in made.fills where !filledCalls.isOnlyFillOfItsType(fill.facts.declaration, in: wholeWorld) {
						fillsSharingTheirType.insert(fill.facts.key)
					}
				}
				return try .alias(NodeRecords.publicMockFilledCallRecord(of: declaration, variant: variant, in: wholeWorld, records: records, fillsSharingTheirType: fillsSharingTheirType, receivesBoundAgain: mockNamesReadApart.receivesBoundAgain[Int(variant)], wrapperArgumentNames: mockNamesReadApart.wrapperArgumentNames[Int(variant)], loopRebindings: Array(children.dropLast(builtChildren.count)), enteredSlots: enteredSlots, typesDeclaredEscaping: escaping, childPlaces: childPlaces, typesDeclaredEscapingOf: typesDeclaredEscapingOf, variantIsBuiltInSendableFunction: wholeWorld.sendableMarkOfOwnCalls(variant) ?? false, ownStructRoute: ownStructRoute, cycleVariantsMadeBefore: cycleVariantsMadeBefore, enclosingCallsReenteredByFills: enclosingCallsReenteredByFills, reenteredOutsideTheirCalls: NodeRecords.callsReenteredBeneath(declaration, in: wholeWorld, filledCalls: &filledCalls)))
			}
			// What a record is given once made, in a function of its own, so that none of its locals is on the stack while the
			// record is made.
			func finished(_ madeRecord: PlaceRecord) -> PlaceRecord {
				var record = NodeRecords.record(madeRecord, functionName: functionName, isMadeSendable: isMadeSendable, cycleParameters: cycleParameters, callCycleArguments: callCycleArguments)
				// A mock's member of a loop of builders is handed its level's overrides after its own (`NodeRecords+Loops.swift`).
				// Each test runs before the record is bound, which copies it.
				if case .built = record, let level = NodeRecords.mockLoopLevelArgument(of: declaration, variant: variant, in: world, loopsOfBuilders: loopsOfBuilders, levels: mockLoopLevels) ?? carriedLoopLevelByDeclaration[declaration]?.argument, case var .built(built) = record {
					built.passedArguments.append(level)
					record = .built(built)
				}
				// A member of a mock root's loop of builders that nothing outside its loop reads has its function declared and its
				// wrapper bound nowhere, as the walk writes it (`ScopeGenerator.loopMembersReadOnlyInsideTheirLoop`). The set holds
				// the member's declared property, which a member the root names apart is not built as.
				if !world.rootLevelNames.loopMembersBoundNowhere.isEmpty, world.parents(of: declaration).contains(where: { $0.parent == world.rootDeclaration }), case var .built(built) = record, world.rootLevelNames.loopMembersBoundNowhere.contains(world.property(of: declaration) ?? built.property) {
					built.declaresOnlyItsFunction = true
					record = .built(built)
				}
				// A fill of a wrapper's place returns what the seam's builder of the wrapper takes, as the tree's fill does.
				if world.construction(of: declaration) == .fill, NodeRecordsObservation.recordsFilledCalls(inMockWorld: world.isMockWorld), case var .built(built) = record, !built.property.propertyType.isConstant {
					built.returnsInsteadOfBindingItsWrapper = true
					record = .built(built)
				}
				// So does a fill's node built as a call of a seam, whose function the call declares where its place is (`InPlaceCall`).
				if world.construction(of: declaration) == .fill, NodeRecordsObservation.recordsFilledCalls(inMockWorld: world.isMockWorld), case var .alias(alias) = record, let call = alias.call, !call.record.property.propertyType.isConstant {
					var returning = call.record
					returning.returnsInsteadOfBindingItsWrapper = true
					alias.call = InPlaceCall(record: returning, statementsBeforeLeadingStatement: call.statementsBeforeLeadingStatement, statementsAfterLeadingStatement: call.statementsAfterLeadingStatement)
					record = .alias(alias)
				}
				return record
			}
			var madeRecord = try makeRecord(children: childrenRebindingItself(with: []))
			// A member whose variant makes only itself again rebinds itself with what its own function takes, which the record
			// says once it is made (`loopRebindings(of:functionName:cycleParameters:in:mockLoopLevels:ownFunctionArguments:enteredSlots:)`).
			// The variant's own set says so: another variant of the member may make nothing again.
			if world.madeAgain(of: variant).contains(declaration), NodeRecords.mockLoopLevelArgument(of: declaration, variant: variant, in: world, loopsOfBuilders: loopsOfBuilders, levels: mockLoopLevels) == nil, case let .built(built) = madeRecord, !built.passedArguments.isEmpty {
				madeRecord = try makeRecord(children: childrenRebindingItself(with: built.passedArguments))
			}
			return (finished(madeRecord), escaping)
		}
	}
}

extension NodeRecords {
	/// The labels of the reads only if available of `callee` that `variant`'s call of it answers `nil` (`TypeFactsCallAnswers`)
	/// while another call of `callee`, or of another variant of its type built alike, whose one function serves both, answers
	/// them otherwise, and the label of the property the call binds where the call
	/// answers it `nil`: the call is made while that property is being built, which hides every other declaration of its
	/// label from what the call builds, and the type's one function may serve another variant of it whose calls see one.
	/// A type built inside a `@Sendable` function or outside one: one function may serve the variants of one such.
	struct BuiltAlike: Hashable {
		let builtType: TypeID
		let isSendable: Bool
	}

	/// The edge of each callee's first call among `calls`, by callee: one pass over the calls, counted as `step`.
	static func firstEdgeOfCallee(in calls: ArraySlice<VariantID>, countingWorkAs step: GenerationWork.Step?) -> [VariantID: Int] {
		var firstEdgeOfCallee = [VariantID: Int]()
		for (edgeIndex, callee) in calls.enumerated() where firstEdgeOfCallee[callee] == nil {
			firstEdgeOfCallee[callee] = edgeIndex
		}
		GenerationWork.record(calls.count + 1, by: step)
		return firstEdgeOfCallee
	}

	static func labelsPassedNil(byCallOf callee: VariantID, from variant: VariantID, atEdge edgeIndex: Int?, in world: some TypeFactsWorld & NodeRecordVariantFacts, labelsAnsweredByVariantsBuiltAlike: (VariantID) -> Set<WorldLabelID>?) -> Set<String> {
		guard let edgeIndex else { return [] }
		let boundLabel = world.property(of: world.declaration(of: callee))?.label
		var labels = Set<String>()
		// A call that hands on what `variant` reads at a position answers `nil` where every call of `variant` answers it `nil`
		// and no other variant of the same type built alike (`sendableMarkOfOwnCalls(_:)`), which shares its function,
		// answers it otherwise: `variant`'s function then takes no parameter of the label, whose name there would read
		// another declaration.
		func answersNil(_ answer: TypeFactsCallAnswer) -> Bool {
			guard case let .callersOwn(position: ownPosition) = answer else { return answer == .nilValue }
			guard world.callAnswers(of: variant, at: Int(ownPosition)) == .nilValue else { return false }
			let declaration = world.declaration(of: variant)
			let reads = world.reads(of: declaration)
			let label = world.read(reads[reads.startIndex + Int(ownPosition)]).label
			// A world without its own `@Sendable` marks names no copies built alike, and hands on what it hands on.
			guard let answered = labelsAnsweredByVariantsBuiltAlike(variant) else { return false }
			return !answered.contains(label)
		}
		for (position, read) in world.reads(of: world.declaration(of: callee)).enumerated() where answersNil(world.callAnswer(ofCall: edgeIndex, of: variant, at: position)) && world.callAnswers(of: callee, at: position).contains(.nilValue) {
			let label = world.text(ofLabel: world.read(read).label)
			// Where every call of `callee` answers the read `nil`, a variant built alike that a call answers otherwise still
			// makes the one function take the label: a parent that builds a declaration of it after the call hides the one
			// above from the call, which passes `nil` where the function would read that declaration (2.4.5 passes `nil`).
			if world.callAnswers(of: callee, at: position) != .nilValue || label == boundLabel || labelsAnsweredByVariantsBuiltAlike(callee)?.contains(world.read(read).label) == true {
				labels.insert(label)
			}
		}
		return labels
	}

	/// Of `labels`, those `variant`'s call of `callee` passes `nil` in a mock's world, at a read the callee's calls answer
	/// `nil` or a value (`OnlyIfAvailableAnswers.labelsAnsweredPerCall`): the call answers the read `nil`, or hands on its
	/// caller's own answer where every call into the caller answers that read `nil` and the caller's function takes no
	/// parameter of the label for its twins (`labelsCallerTakes`). A call that hands on an answer its caller's calls make
	/// apart, or that the caller's function takes, reads the caller's own parameter of the label, which each call passes.
	/// A variant whose function also serves variants built alike with it (`BuiltAlike`) sees what each of their calls
	/// answers, which `answers` gives.
	static func labelsPassedNil(byCallOf callee: VariantID, from variant: VariantID, atEdge edgeIndex: Int?, in world: some TypeFactsWorld & NodeRecordVariantFacts, amongLabels labels: Set<String>, answers: (VariantID, Int) -> TypeFactsCallAnswers, labelsCallerTakes: Set<String> = []) -> Set<String> {
		guard let edgeIndex else { return [] }
		var labelsPassedNil = Set<String>()
		for (position, read) in world.reads(of: world.declaration(of: callee)).enumerated() {
			let label = world.text(ofLabel: world.read(read).label)
			let calleeAnswers = answers(callee, position)
			guard labels.contains(label), calleeAnswers.contains(.nilValue), calleeAnswers != .nilValue else { continue }
			let answer = world.callAnswer(ofCall: edgeIndex, of: variant, at: position)
			let passesNil = if case let .callersOwn(position: callersPosition) = answer {
				answers(variant, Int(callersPosition)) == .nilValue && !labelsCallerTakes.contains(label)
			} else {
				answer == .nilValue
			}
			if passesNil {
				labelsPassedNil.insert(label)
			}
		}
		return labelsPassedNil
	}

	/// Of `labels`, which `callee`'s function takes for the twins a call closes on it from (`twinsLabelsTakenBetween(of:)`),
	/// those `variant`'s call passes `nil`: each read only if available that every call of the callee's own place answers
	/// `nil`, and that this call answers `nil` outright, or hands on from its caller where every call of the caller answers
	/// it `nil` and the caller's function takes no parameter of it (`labelsCallerTakes`). A required read, which the call
	/// answers `nil` wherever it hands it on, is passed as the body holds it.
	static func labelsPassedNil(byCallOf callee: VariantID, from variant: VariantID, atEdge edgeIndex: Int?, in world: some TypeFactsWorld & NodeRecordVariantFacts, amongLabelsTakenForTwins labels: Set<String>, labelsCallerTakes: Set<String>) -> Set<String> {
		guard !labels.isEmpty, let edgeIndex else { return [] }
		var labelsPassedNil = Set<String>()
		for (position, read) in world.reads(of: world.declaration(of: callee)).enumerated() {
			let label = world.text(ofLabel: world.read(read).label)
			guard labels.contains(label), world.callAnswers(of: callee, at: position) == .nilValue else { continue }
			let answer = world.callAnswer(ofCall: edgeIndex, of: variant, at: position)
			let passesNil = if case let .callersOwn(position: callersPosition) = answer {
				world.callAnswers(of: variant, at: Int(callersPosition)) == .nilValue && !labelsCallerTakes.contains(label)
			} else {
				answer == .nilValue
			}
			if passesNil {
				labelsPassedNil.insert(label)
			}
		}
		return labelsPassedNil
	}

	/// `place`, whose record reads no value `mock()` takes for it (`withoutPromotedValue(_:)` of its record).
	static func withoutPromotedValue(_ place: GeneratedCode) -> GeneratedCode {
		guard case let .place(plan) = place.node else { return place }
		return .place(plan.with(record: withoutPromotedValue(plan.record)))
	}

	/// `record`, which reads no value `mock()` takes for it: its binding tries no value first
	/// (`BuiltPlaceRecord.wrapperValueTriedFirst`), and a constant's construction drops the alternative that reads it, its
	/// first (`mockConstructionRecord`).
	static func withoutPromotedValue(_ record: PlaceRecord) -> PlaceRecord {
		if case let .built(built) = record {
			return .built(withoutPromotedValue(built))
		}
		// A call written in place builds its node in its own function, whose construction is the call's record.
		guard case let .alias(alias) = record, let call = alias.call, call.record.wrapperValueTriedFirst != nil else { return record }
		var withoutValue = alias
		withoutValue.call = InPlaceCall(record: withoutPromotedValue(call.record), statementsBeforeLeadingStatement: call.statementsBeforeLeadingStatement, statementsAfterLeadingStatement: call.statementsAfterLeadingStatement)
		return .alias(withoutValue)
	}

	/// Whether `record` reads the value `mock()` takes for its node first: its binding, or that of the call it writes in
	/// place (`BuiltPlaceRecord.wrapperValueTriedFirst`).
	static func triesPromotedValueFirst(_ record: PlaceRecord) -> Bool {
		if case let .alias(alias) = record {
			return alias.call?.record.wrapperValueTriedFirst != nil
		}
		guard case let .built(built) = record else { return false }
		return built.wrapperValueTriedFirst != nil
	}

	private static func withoutPromotedValue(_ built: BuiltPlaceRecord) -> BuiltPlaceRecord {
		var built = built
		if built.property.propertyType.isConstant {
			built.alternatives.removeFirst()
		}
		built.wrapperValueTriedFirst = nil
		return built
	}

	/// `place`, whose call passes `nil` for each of `labels` (`passingNil(toLabels:in:)` of its record).
	static func passing(_ arguments: [PlaceRead], in place: GeneratedCode) -> GeneratedCode {
		guard case let .place(plan) = place.node else { return place }
		return .place(plan.with(record: passing(arguments, in: plan.record)))
	}

	/// `record`, whose call passes `arguments` for the cycle parameters they name in place of what its call passed.
	static func passing(_ arguments: [PlaceRead], in record: PlaceRecord) -> PlaceRecord {
		guard case var .built(built) = record else { return record }
		built.callCycleArguments = built.callCycleArguments.map { argument in
			// By the parameter it passes: a later place reads the parameter under the name its own body sees.
			arguments.first { $0.argumentLabel == argument.argumentLabel } ?? argument
		}
		return .built(built)
	}

	static func passingNil(toLabels labels: Set<String>, in place: GeneratedCode) -> GeneratedCode {
		guard case let .place(plan) = place.node else { return place }
		return .place(plan.with(record: passingNil(toLabels: labels, in: plan.record)))
	}

	/// `record`, whose call passes `nil` for each of `labels`: a function's call through `labelsCallPassesNil`, which the
	/// type key's look-up reads, and a construction written where its place is through its arguments' sources.
	static func passingNil(toLabels labels: Set<String>, in record: PlaceRecord) -> PlaceRecord {
		guard case var .built(built) = record else { return record }
		built.labelsCallPassesNil = labels
		if !built.hasFunction {
			built.arguments = built.arguments.map { argument in
				labels.contains(argument.label) ? PlaceRead(argumentLabel: argument.argumentLabel, label: argument.label, property: argument.property, source: .nil) : argument
			}
		}
		return .built(built)
	}
}

extension NodeRecords {
	/// What `cycleParameters(of:)` chooses a variant's parameters from: the parameters taken so far, which start as the
	/// places' where the facts' parameters are those, and the candidates still to check in order (the facts' parameters
	/// otherwise, then those of each twin a call closes the cycle on, which a label taken already skips).
	fileprivate struct CycleParameterCandidates {
		let cycleFacts: TypeFactsCycleFacts
		var parameters: [TypeFactsParameter]
		let checked: [(parameter: TypeFactsParameter, isTwins: Bool)]
		/// The variants between this one and a closer, in the order the scan for each checked parameter meets them.
		let variantsBetween: [VariantID]
		var next = 0
		/// Where the scan of `variantsBetween` for the parameter at `next` resumes after a wait, so each variant between is
		/// met once per parameter, as a scan that asked each one as it met it would.
		var nextBetween = 0
	}

	/// A variant a world built two ways is asking its callers about for the parameters of its function
	/// (`twoWaysParameters(of:)` in `init(walking:…)`): its parameters so far, the labels its tree reads from above that it does
	/// not declare, its callers to ask, in order, and the next of them.
	fileprivate struct TwoWaysParametersFrame {
		let variant: VariantID
		var parameters: [TypeFactsParameter]
		let labelsReadFromAbove: Set<String>
		let callers: [VariantID]
		var next = 0
	}
}

// ZZ throwaway: debug switches, read once.
/// ZZ throwaway: one of the two functions of a variant: the second takes no payload.
struct ZZEntry: Hashable {
	let call: Int
	let function: ZZFunction
}

struct ZZFunction: Hashable {
	let variant: VariantID
	let isTwin: Bool
}

/// ZZ throwaway: what a call into the cycle is: a re-entry its body certainly holds, a call of the function that takes no
/// payload, either by whether the body holds the kinds named, or a call of the function that takes the payload.
enum ZZCallTarget {
	case certain
	case twin
	case either([Int])
	case payload

	var isTwinCall: Bool {
		switch self {
		case .twin, .either: true
		case .certain, .payload: false
		}
	}
}

/// ZZ throwaway: makes each payload only in the branch that enters its function afresh, on the generated text.
struct ZZPlacedCall: Hashable {
	let body: VariantID
	let isTwin: Bool
	let entry: Int
}

enum ZZFresh {
	static func rewritten(_ text: String) -> String {
		guard text.contains("_reenter") else { return text }
		var lines = text.components(separatedBy: "\n")
		var dead = Set<Int>()
		for index in lines.indices {
			let line = lines[index]
			let indent = line.prefix { $0 == " " || $0 == "\t" }
			let statement = line.dropFirst(indent.count)
			guard statement.hasPrefix("let __safeDI_"), let equals = statement.range(of: " = ") else { continue }
			let name = String(statement[..<equals.lowerBound].dropFirst(4).prefix { $0 != ":" })
			guard name.contains("Builder_"), !name.contains("_reenter"), !name.hasSuffix("_known") else { continue }
			let expression = String(statement[equals.upperBound...])
			if index + 1 < lines.count, lines[index + 1] == line {
				dead.insert(index)
				continue
			}
			var uses = [Int]()
			for later in lines.indices where later > index {
				let other = lines[later]
				let otherIndent = other.prefix { $0 == " " || $0 == "\t" }
				if !other.isEmpty, otherIndent.count < indent.count {
					break
				}
				if other.contains(": \(name)") || other.contains(" \(name).") || other.contains("(\(name).") {
					uses.append(later)
				}
			}
			guard uses.count == 1 else {
				if ZZFlags.debug, uses.count != 1 {
					FileHandle.standardError.write("ZZL \(name) uses=\(uses.count)\n".data(using: .utf8)!)
				}
				continue
			}
			let use = lines[uses[0]]
			guard let branch = use.range(of: " } else { ", options: .backwards), use.contains("\(name): \(name)") else { continue }
			let tail = String(use[branch.upperBound...])
			if let brace = tail.range(of: " { "), tail[..<brace.lowerBound].allSatisfy({ $0.isLetter || $0.isNumber || "_<>(), .?".contains($0) }), !tail.hasPrefix("__safeDI_") {
				lines[uses[0]] = String(use[..<branch.upperBound]) + tail[..<brace.upperBound] + "[\(name) = \(expression)" + (tail[brace.upperBound...].hasPrefix("[__safeDI_") ? ", " + tail[brace.upperBound...].dropFirst() : "] in " + tail[brace.upperBound...])
			} else {
				lines[uses[0]] = String(use[..<branch.upperBound]) + tail.replacingOccurrences(of: "\(name): \(name)", with: "\(name): \(expression)")
			}
			dead.insert(index)
		}
		for index in lines.indices where !dead.contains(index) && lines[index].contains("== nil ? ") {
			while let open = lines[index].range(of: ": (__safeDI_") {
				let line = lines[index]
				guard let close = line.range(of: " : nil)", range: open.upperBound..<line.endIndex) else { break }
				let value = String(line[line.index(open.lowerBound, offsetBy: 3)..<line.index(before: close.upperBound)])
				let name = String(value[value.range(of: " ? ")!.upperBound...].dropLast(6))
				let before = line[..<open.lowerBound]
				guard let brace = before.range(of: "> { ", options: .backwards) else {
					lines[index] = String(before) + ": " + value + String(line[close.upperBound...])
					continue
				}
				let inner = before[brace.upperBound...]
				lines[index] = String(before[..<brace.upperBound]) + "[\(name) = \(value)" + (inner.hasPrefix("[__safeDI_") ? ", " + inner.dropFirst() : "] in " + inner) + ": \(name)" + String(line[close.upperBound...])
			}
		}
		// A re-entry nothing in its function reads is not bound.
		for index in lines.indices where !dead.contains(index) {
			let indent = lines[index].prefix { $0 == " " || $0 == "\t" }
			let statement = lines[index].dropFirst(indent.count)
			guard statement.hasPrefix("let __safeDI_") else { continue }
			let name = String(statement.dropFirst(4).prefix { $0 != ":" && $0 != " " })
			guard name.contains("_reenter") else { continue }
			var isRead = false
			for later in lines.indices where later > index && !dead.contains(later) {
				let other = lines[later]
				if !other.isEmpty, other.prefix(while: { $0 == " " || $0 == "\t" }).count < indent.count {
					break
				}
				if other.replacingOccurrences(of: "\(name): ", with: "").replacingOccurrences(of: "\(name) = ", with: "").contains(name) {
					isRead = true
					break
				}
			}
			if !isRead {
				dead.insert(index)
			}
		}
		return lines.indices.filter { !dead.contains($0) }.map { lines[$0] }.joined(separator: "\n")
	}
}

struct ZZKindKey: Hashable {
	let isConstant: Bool
	let type: TypeDescription
	let label: String
}

enum ZZFold {
	struct Edge {
		let to: Int
		let stops: Set<Int>
	}

	/// The nearest vertex every path from `root` to a vertex passes, for each vertex a path reaches (Lengauer-Tarjan).
	static func dominators(root: Int, edges: [(from: Int, to: Int)], steps: inout Int) -> [Int: Int] {
		var out = [Int: [Int]](), into = [Int: [Int]]()
		for edge in edges {
			steps += 1
			out[edge.from, default: []].append(edge.to)
			into[edge.to, default: []].append(edge.from)
		}
		var number = [root: 0], order = [root], parent = [0]
		var stack = [(root, 0)]
		while let (at, next) = stack.last {
			let targets = out[at] ?? []
			guard next < targets.count else {
				stack.removeLast()
				continue
			}
			stack[stack.count - 1].1 += 1
			let to = targets[next]
			if number[to] == nil {
				number[to] = order.count
				parent.append(number[at] ?? 0)
				order.append(to)
				stack.append((to, 0))
			}
		}
		let count = order.count
		var semi = Array(0..<count), label = Array(0..<count), ancestor = [Int](repeating: -1, count: count)
		var nearest = [Int](repeating: 0, count: count), bucket = [[Int]](repeating: [], count: count)
		func evaluate(_ vertex: Int, _ steps: inout Int) -> Int {
			var path = [Int]()
			var at = vertex
			while ancestor[at] >= 0 {
				path.append(at)
				at = ancestor[at]
				steps += 1
			}
			guard path.count > 1 else { return label[vertex] }
			let top = path[path.count - 1]
			for index in path.indices.dropLast().reversed() {
				let node = path[index]
				if semi[label[path[index + 1]]] < semi[label[node]] {
					label[node] = label[path[index + 1]]
				}
				ancestor[node] = ancestor[top]
			}
			return label[vertex]
		}
		for index in (0..<count).reversed() where index > 0 {
			for from in into[order[index]] ?? [] {
				guard let vertex = number[from] else { continue }
				steps += 1
				semi[index] = min(semi[index], semi[evaluate(vertex, &steps)])
			}
			bucket[semi[index]].append(index)
			ancestor[index] = parent[index]
			for vertex in bucket[parent[index]] {
				let least = evaluate(vertex, &steps)
				nearest[vertex] = semi[least] < semi[vertex] ? least : parent[index]
			}
			bucket[parent[index]] = []
		}
		var answer = [Int: Int]()
		for index in 0..<count where index > 0 {
			if nearest[index] != semi[index] {
				nearest[index] = nearest[nearest[index]]
			}
			answer[order[index]] = order[nearest[index]]
		}
		return answer
	}

	/// Each kind a node gains goes once along each of its edges. A step is one kind going along one edge.
	static func spread(start: [Set<Int>], gains: [Set<Int>], never: [Set<Int>], out: [[Edge]], steps: inout Int) -> [Set<Int>] {
		var state = start
		var pending = start.indices.map { start[$0].union(gains[$0]) }
		var work = pending.indices.filter { !pending[$0].isEmpty }
		while let node = work.popLast() {
			let moving = pending[node]
			pending[node] = []
			for edge in out[node] where !moving.isEmpty {
				steps += moving.count
				let new = moving.subtracting(edge.stops).subtracting(never[edge.to]).subtracting(state[edge.to])
				guard !new.isEmpty else { continue }
				state[edge.to].formUnion(new)
				let toMove = new.subtracting(gains[edge.to])
				if pending[edge.to].isEmpty, !toMove.isEmpty {
					work.append(edge.to)
				}
				pending[edge.to].formUnion(toMove)
			}
		}
		return state
	}
}

enum ZZFlags {
	static let dominators = ProcessInfo.processInfo.environment["ZZ_NODOM"] == nil
	static let order = ProcessInfo.processInfo.environment["ZZ_ORDER"].flatMap { Int($0) } ?? 0
	static let once = ProcessInfo.processInfo.environment["ZZ_NOONCE"] == nil
	static let rounds = ProcessInfo.processInfo.environment["ZZ_ROUNDS"].flatMap { Int($0) } ?? 12
	static let witnessPasses = ProcessInfo.processInfo.environment["ZZ_WPASSES"].flatMap { Int($0) } ?? 2
	static let besidePasses = ProcessInfo.processInfo.environment["ZZ_UPASSES"].flatMap { Int($0) } ?? 0
	static let noGroups = ProcessInfo.processInfo.environment["ZZ_NOGROUPS"] != nil
	static let loopKeys = ProcessInfo.processInfo.environment["ZZ_LOOPKEYS"] != nil
	static let keepsUnheld = ProcessInfo.processInfo.environment["ZZ_KEEPUNHELD"] != nil
	static let seams = ProcessInfo.processInfo.environment["ZZ_SEAMS"] != nil
	static let stat = ProcessInfo.processInfo.environment["ZZ_STAT"] != nil
	@TaskLocal static var isOff = false
	static let unneeded = ProcessInfo.processInfo.environment["ZZ_KEEPALL"] == nil
	static let debug = ProcessInfo.processInfo.environment["ZZ_RE"] != nil
	/// Head 1 leaves the @Sendable member-call payloads to head 2: on only with ZZ_SEND.
	static let blocks = ProcessInfo.processInfo.environment["ZZ_BLOCKS"] != nil
	static let refusesAmbiguous = ProcessInfo.processInfo.environment["ZZ_KEEPAMB"] == nil
	static let passOn = ProcessInfo.processInfo.environment["ZZ_PASSON"] != nil
	static let send = ProcessInfo.processInfo.environment["ZZ_SEND"] != nil
}
