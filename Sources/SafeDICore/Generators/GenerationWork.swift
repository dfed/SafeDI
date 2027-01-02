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

/// The work a step of generation did: how many elements it read, wrote or compared. Each step counted here once did work
/// that grew with the square of a seam's places – it copied or scanned every place's names, or every fill of a call, once
/// for each place, fill or scope – and is counted so that a test can check that its work grows no faster than the paths
/// to the places. Handed to `observer`, which the tests set, never the tool.
///
/// Work is counted where each scope, fill, builder or name takes the collection it consults (`taking(_:by:)`), not where
/// the collection is built: a collection taken as a plain value counts every element, as if built or scanned for the taker,
/// so a step that builds or scans its collection again for each taker counts that work whatever its own code reports. A
/// collection built once is taken as `Shared`, which counts its building where it is built; names kept in several sets
/// are taken as `NamesConsultedInTurn`, which counts each membership test.
///
/// `observer` is task-local. It sees every step `generate` runs: building each tree and computing each seam's signature in
/// `generate`'s own task and its children, and emitting each scope's code on the task `ScopeGenerator.generateCode`
/// creates for it, which inherits the observer of the task that asks for the code. A step passes no `Step` (`taking(_:by:)` with `nil`) where its work is not counted:
/// `identifierSafeNames` counts only for a seam's signature.
public struct GenerationWork: Sendable {
	/// A step of generation whose work is counted.
	public enum Step: String, Sendable, Hashable, CaseIterable {
		/// Naming entries that share a label apart by their suffix types
		/// (`ScopeGenerator.identifierSafeNames(for:besideEntriesKeepingTheirNames:reservedNames:countingWorkAs:)`), for a
		/// seam's signature: each entry, at each suffix position it tries, takes what it must differ from there, the entries
		/// sharing its label and suffix.
		case namingEntriesApart
		/// Naming each of a seam's builders apart from the names bound in its initializer: each builder of a place takes the
		/// names it must avoid (`DependencyTreeGenerator.holes`), and the builders of each hole type the names the initializer
		/// declares before them (`DependencyTreeGenerator.shapedBuilders`).
		case namingSeamBuilders
		/// Finding the root enum of a hole type of one family of a called seam, for the dispatchers of a call
		/// (`ScopeGenerator.FillDispatcher.dispatchers`): each builder of the call once each time its dispatchers are found,
		/// and one element per lookup.
		case findingRootEnumOfAFamily
		/// Mapping each variant of a world to its first caller, for the sources of its fills' caller reads
		/// (`FillCallerSources.init(world:)`) and for the calls whose fills enclose a filled call on its route,
		/// the first of which also lists each declaration's variants in its pass, for the records of
		/// each route of a call of another module's public mock (`FillCallerSources.variants(of:)`): one element per variant
		/// each time. A world makes each map once for all of its filled calls, so the step grows with the variants, never with
		/// the variants times the calls.
		case findingCallersOfVariants
		/// Finding the types of a module that fill the places of a library type another one calls, which decides which library
		/// types are settled together (`DependencyTreeGenerator.seamSignatures`): each place, once per library type, and each type
		/// found, once per library type that calls that one.
		case findingFulfillersOfPlaces
		/// Finding which fills of calls stand around each place a library type holds (`SeamSiteWalk.ownSites`): one element for
		/// each fill on the way to a place, whose own place is read by its position (`ConstructionScope.hole(ofFillBeforeLast:)`),
		/// and one for each key in each set of the keys of the fills enclosing a call, made once for the places inside the same
		/// calls. The step grows with the places and with the fills, never with the places times the fills of a call.
		case findingFillsAroundPlaces
		/// Following each value whose type some initializer declares `@escaping` by name from a type that receives it to the
		/// types that instantiate that type (`EscapingTypeNames.init(of:)`): one element per such value and instantiating type,
		/// one per call of a seam or public mock and per value the call passes, and one per fill of such a call and per value
		/// that hides its reads from the caller. A map of scopes follows them once, so the step grows with what the calls of its
		/// trees pass, never with its roots, and is 0 where nothing declares a name `@escaping`.
		case findingEscapingTypeNames
		/// Finding which labels the levels of a called seam's inner seams hold on some routes and lack on others
		/// (`InnerScopeReaders`): one element per case of an inner enum and per field it holds, one per case and label that its
		/// payload or an enum it leads to holds and a place reads, each time such a pair is made, one per enum and label that
		/// it holds, and one per field and inner enum of each place that looks its labels up. The builders of a call are read
		/// once, so the step grows with them, never with their places times their inner levels, nor with one inner seam's
		/// labels times another's enums, and is 0 where no place's route leads through an inner seam's enum.
		case readingInnerRoutes
		/// Listing the families of hole type the calls of a mock root's world fill, with the calls' builders of each
		/// (`FilledFamily.families(ofCallsFillingEveryBuilder:)`): one element per call listed.
		case listingFilledFamiliesOfCalls
		/// Making the builders `mock()` takes for the families its calls of other modules' public mocks fill
		/// (`ScopeGenerator.seamMockBuilders`): one element per family each time they are made.
		case makingBuildersOfFilledFamilies
		/// Declaring the levels a seam's or a public mock's builders are handed (`ScopeGenerator.ownScopeTypeDeclarations`):
		/// each level filed under its hole type, each level of its hole type a root enum reads, and each value that a seam called
		/// in a `@Sendable` level is forwarded, once for each called seam. Finding the levels
		/// an actor keeps (`DependencyTreeGenerator.markLevelsKeptByActors`) reads each case twice and each level once more, and
		/// finding those whose loop leads through another library type (`markingLevelsTakenInLoops`) reads each case once.
		/// Finding the forms of the levels' builders (`LevelBuilderForms`) reads each case twice, and each level once for each
		/// way a place beneath it is spelled. It grows with the levels, never with the levels times the hole types.
		case declaringLevelsOfHoleTypes
		/// Asking whether a declaration's file is one of the module's own files (`ProjectFileSet.answeringOnceEach(of:)`):
		/// one ask for each distinct file the run's declarations record, made once for the run. Asked for each
		/// construction of each tree, a module of mock roots that each call another module's public mock with a fill for
		/// each of its places asked about every fill's declaration once for every root.
		case askingWhetherFileIsOwn
		/// Asking whether a dependency fulfills an argument of a mock node's construction, to find the fields of its
		/// configuration (`NodeRecords.mockConfigurationFieldArguments(of:builtBy:)`): one for each dependency of the
		/// argument's label. Asked of every dependency of the type, each ask compared every argument with every dependency,
		/// so a type that takes many dependencies made every ask of each of its nodes quadratic.
		case askingConfigurationFieldArgument
		/// Finding the value each receive of the module is handed (`ReceivedValues`), for `query graph`: each row a call
		/// hands a value, each value a row takes from several callers, and each value a receive finds. A body stands for every place of its type, so a
		/// tree of n layers of screens that each open screens of the next layer counts its calls, not its paths.
		case findingReceivedValueSupplies
		/// Listing what is declared between the function of a scope a cycle closes on and the calls that close on it
		/// (`SeamAssembledPlaces.declarationsBetween(closedOn:closedOnProperty:cycles:memo:)`): each declaration listed, once per
		/// scope of a library's tree. The calls on the routes through the scope share the list: found for each call, it grew
		/// with the calls times the scopes above them times what the loop declares.
		case collectingDeclarationsOfACycle
		/// Listing what the types on the way from a library type’s root to a call that passes up places declare
		/// (`SeamSiteWalk.callsPassingUpPlaces(of:view:walk:seamType:fulfillersHaveLevels:)`): each declaration, once per level.
		/// The calls beneath a level share its list: with a list for each call, it grew with the calls times what is declared
		/// above them.
		case listingDeclarationsOnTheWayToCalls
		/// Collecting what a cycle's scopes declare from a seam's facts world for the sites the facts walk places (`SeamAssembledPlaces.cycleReentries(along:to:answers:labelsLostByLevelsMadeAnew:memo:)`):
		/// each type of the loop beneath a place a cycle closes on, once per place, so the places count, not the sites
		/// or the paths through them.
		case collectingCycleReentriesFromFacts
		/// Finding the types that a seam's tree builds between a place a cycle closes on and the calls that close it
		/// (`SeamAssembledPlaces.cycleReentries(along:to:answers:labelsLostByLevelsMadeAnew:memo:)`): each call of each type of a loop, when the types built
		/// above a place are taken out of it one after another and once more for the place itself. A loop without one of its types is
		/// read once, whatever the places beneath, and no way around a loop is walked.
		case findingSeamReentrySteps
		/// Finding which values the places beneath a fill read in a round that enters the fill again, and which of them stand
		/// outside the `@Sendable` function of that round (`SeamSiteWalk.ownSites(of:view:walk:seamType:seamModule:)`): the levels above each call that enters
		/// a fill again, with each step of the route back to that fill, once per call; what each of those levels declares, once
		/// per level and again for each call beneath it that can still tell of a value; the values each place tells of, once per
		/// place on its route; and each fill around a place with what it leaves outside, once per visit of the place's owner
		/// (`SeamSiteWalk.PlacedSite.declarationsOutside(outsideReenteredFills:)`), not once per place and value. Where a loop makes a
		/// place's level anew, also the levels of the place's route from the loop down and the values bound above it, once per
		/// place, and the steps of the loops once for each such label and kind of place, once more where some step passes a
		/// level along without a case for it, and the steps beneath the loops once
		/// (`SeamLoopsThroughFills.typesLosing(_:onLoopsOf:leadingTo:levels:)`).
		case findingValuesOfLaterRounds
		/// Finding which values of a seam's loops the levels of some round leave out (`SeamValuesLeftOutOfLevels`): the steps of
		/// the seam's tree and what its types bind once, then each step between two levels once for every 64 declarations among
		/// which one of the two levels leaves a value out, and again where a loop brings its level a further value.
		case findingValuesLeftOutOfLevels
		/// Settling labels while those values are found: each label that a type or a step between two levels binds or hands on, once,
		/// and again for every 64 declarations among which the level above leaves a value out, or those values where they are fewer.
		case settlingLabelsOfLevels
		/// Finding which of the routes to the scopes of a seam's tree the walk of its places goes down
		/// (`SeamSiteWays.init(of:in:)`): each edge to a scope, once for each visit of the scope it leaves. A scope is visited
		/// once, and again where a route brings a label in a form no visit before did, so the routes themselves do not count.
		case findingSeamWays
		/// Listing the types beneath each library type of a module (`DependencyTreeGenerator.typesReachable(fromRoots:in:)`), once to
		/// order the library types and once for each time a library type's scopes are made: each type listed. In a chain of library
		/// types this grows with the chain's square, as in 2.4.6. And once for each module whose library types' signatures a caller
		/// computes itself, the types beneath that module's own roots too.
		case listingTypesBeneathLibraryTypes
		/// Finding the places each level of a called library or public mock leads to (`CalledBuilders`): each level
		/// once, with the places and levels it holds, whose places are united as bits, 64 at a time. Each library type
		/// makes the calls its own tree holds, so a chain of library types grows with its square, where 2.4.6 grows with its
		/// fourth power.
		case findingPlacesOfCalledLevels
		/// Finding the ways to a library's places through the types that lead there (`SeamPlaceWays`), for an error that
		/// names some of them and for a fill on a cycle with its place's owner: each property of each type a walk comes to, once
		/// a walk. An error walks a library once for all the places it leaves unfilled, and a few times for each of the
		/// first cycles that fills close (`SeamPlaceWays.mostSearchedClosedWays`), never once for each way.
		case findingPlaceWays
		/// Finding what stands on every way from the start of a graph to each of its nodes (`ImmediateDominators`), for the ways
		/// an error names and for the edges a library's declaration graph removes: each node and each edge once a graph, and
		/// each node that a look-up climbs through, whose paths shorten as they are read.
		case findingDominators
		/// Finding the scopes of a seam's tree that several routes, or a later visit of a loop's scope, can lead to
		/// (`SeamSiteWays.init(of:in:)`): each scope of a declaration such a route leads to, and each edge of the scope, once.
		case findingScopesOnSeveralRoutes
		/// Finding which loops and which fills of a library's tree come again beneath each of its types, along every call and along
		/// those that pass no fill (`SeamSiteWalk.joiningIntoCallers(_:wordCount:of:callers:)`): a word for every 64 loops and fills,
		/// at each call of a type once.
		case joiningWhatSeamSitesReach
		/// Finding and comparing what the routes to one scope of a seam's tree, or the ways to one place, bring of each label
		/// (`SeamSiteWays.init(of:in:)`, `SeamSignature.Hole.joining(_:)`): each label of each route to a scope that several lead
		/// to or that leads to one, with the steps of the route where a function takes a cycle's parameters and the types on it that
		/// a loop through a fill builds again in a `@Sendable` function, and each label of each way. Where a way comes back to a
		/// type of a loop, also each label that the loop binds.
		case comparingFormsOfSeamWays
		/// Keeping the forms that the labels reach the scopes of a seam's tree in (`SeamSiteWays.FormsByLabel.shareBlocks(unlike:among:)`):
		/// each form in a block of labels whose forms no earlier route to any scope has alike, once. It grows with the memory that the routes
		/// hold. Each route once kept a form of each label, so screens that all lead back to the hub that opens them kept one for each
		/// pair of screens and each label.
		case keepingFormsOfSeamWays
		/// Hashing the forms in which the ways to one place tell of one label, once there are more than are compared one by one
		/// (`SeamSignature.Hole.joining(_:)`): each declaration of each form that no compared one tells alike, once, and each
		/// comparison of two unlike forms of one hash. The places in the tree of a declaration are not read, only counted.
		case hashingFormsOfSeamWays
		/// Making a hole of a place for each way that leads to it, where a reader judges the ways one by one
		/// (`SeamSignature.Hole.ways`): each value that the library hands the place on each way after the first. A place is
		/// handed what is declared above it, so this grows with the ways times what is above, and with the square of the ways
		/// where siblings lead to the place, since each way is handed the siblings built before it.
		case holdingFieldsOfSeamWays
		/// Presenting the places the calls of a seam pass up (`DependencyTreeGenerator.presentations(of:…)`): what the fills
		/// around each call hide from a fill inside them, gathered once for the call, and each place the call passes up, with
		/// what its own list holds of the kind and what the path to the call declares. A type that declares N calls is on the
		/// path to each of them, so its calls read N² declarations. For a call beneath a filled library, also the declarations
		/// on the path and the values the libraries on it are forwarded (`SeamSiteWalk.callsPassingUpPlaces`). And what the
		/// fills around the seam's own places hide from them, gathered once for all places told of the same fills and labels.
		/// And each value a called mock binds from its caller's argument, looked for by its label on the path to the call
		/// (`SiteAdditions.presenting(_:work:)`).
		case presentingPassedUpPlaces
		/// Gathering what the calls inside fills hide from a fill of a library call around them: for a call that passes places
		/// up, each declaration on each path to such a call and each field of the place whose fill holds the path, once for all
		/// fills told of the same paths, and what each hole such a call passes a fill for holds and leaves uncarried,
		/// and what each type from the call to that hole is called with
		/// (`SeamSiteWalk.callsPassingUpPlaces(of:view:walk:seamType:fulfillersHaveLevels:)`); then, once per hole and what is
		/// hidden from it, each label that the hole doesn't hold (`DependencyTreeGenerator.HiddenFromFill`). Many routes
		/// can lead through one path, and each fill can stand inside each of the others, which adds nothing here.
		case gatheringHiddenValuesOfFills
		/// Making what the calls inside a fill hide from it as an error names it, for the labels that some place reads
		/// (`HiddenFromFill.OfLabel`): one for each declaration of the label on the way to each of those calls. A place whose
		/// scopes declare every such label makes none, so a chain of types that each open the library again counts nothing.
		case makingDeclarationsHiddenFromFills
		/// Listing the fields that a place carries on any way to it (`SeamSignature.Hole.fieldsOfEveryWay`): each field, each time
		/// a reader asks for the list, which is made anew.
		case listingFieldsOfEveryWay
		/// Making the list of the properties that a scope generates (`ConstructionScope.propertiesToGenerate`): each property,
		/// each time a reader asks for the list.
		case listingPropertiesOfScopes
		/// Listing the places in the trees of the types that a seam's scopes build (`SeamPlaceTrees.placesByScope(of:)`): each
		/// scope that a scope builds, and each place that a scope's list is joined from. A scope that adds no place shares the
		/// list of what it builds, and a loop's scopes share one. Also each property of the types that a fill of a mock's call
		/// builds, read once for the places the mock takes builders for (`MockParameterFills`).
		case listingPlacesInTrees
		/// Making the declarations that a seam's own places can't be handed (`SeamSiteWalk.ownSites`): each one, and each once more
		/// with every other list of the places in its tree. The ways to the places share them, so it grows with what the
		/// seam's levels declare: a further way through the same fills adds none. A value bound outside a `@Sendable` function is
		/// made once for each place that lacks it, since the declaration names the function on the way to that place.
		case makingDeclarationsPlacesLack
		/// Telling which declarations a call that presents a type's own place back adds to those of the calls before it, and which
		/// the calls that present a passed-up place add to those it lacks (`PropertiesByLabel`): each declaration that they tell
		/// of. It grows with what the calls tell of, not with that times what was told before.
		case comparingDeclarationsOfPresentingCalls
		/// Putting in source order what the calls inside fills hide from the seam's own places
		/// (`DependencyTreeGenerator.ReenteringTable`): each declaration of each list that is joined. Places told of the same
		/// lists share one sorted list; a place told of others sorts its own, which it stores.
		case orderingHiddenValuesOfOwnPlaces
		/// Keeping, until all calls of a seam are presented, what a fill of each place cannot read
		/// (`DependencyTreeGenerator.SiteAdditions`): each declaration kept, and each list of a call that the places the call
		/// passes up share. A place keeps the first of each label, so this grows with the places times the hidden values, as in
		/// 2.4.6, and not with the calls that present one place times what they hide.
		case keepingHiddenValuesOfPlaces
		/// Building the world of a mock root in `generateMockCode`'s loop over its mock roots: each
		/// declaration of each `TypeFactsGraph` built there. The steps that count this loop's work per mock root
		/// (`SafeDIToolMockRootLoopWorkTests`) show what each root added to a module costs, which grows with the trees the
		/// roots share as long as each root builds its whole world.
		case buildingMockRootWorld
		/// Finding whether a declaration on a cycle receives a label its cycle declares (`TypeFactsGraph.mayPassCycleFunctionParameter(in:)`,
		/// `TypeFactsGraph.mayHoldUnpassableCycleLabel`), without which no function a cycle closes on takes a parameter and
		/// their walk (`walkingCycleFunctionBodies`) is skipped: each declaration on a cycle read, with what its received row holds,
		/// and each fill likewise where no declaration on a cycle receives one.
		case findingLabelsReceivedInCycles
		/// Noting the labels a seam's or mock's root's subtree receives as required, before its reads are seeded with what
		/// arrives from outside the world (`TypeFactsReadArrivals.init(world:)`): one element per such label, once per root of
		/// each world that folds arrivals. A production root counts none.
		case seedingRootReadArrivals
		/// Working out what the mock roots of a module leave to the parameters of `mock()` (`MockParameterFacts`): each
		/// declaration and what it builds, each word a fold over them reads, each type of a loop once for each way into the
		/// loop that is judged, and each state the walk that lists one root's parameters enters. Also each name that the
		/// overrides of one `mock()` that are bound apart from their labels are named apart from, once for all of them.
		case workingOutMockParameters
		/// Listing what a tree holds where the parameters of `mock()` are worked out (`MockParameterStates.Rows.columns(of:)`): each
		/// item of its row, each time it is listed.
		case listingRowsOfMockParameters
		/// Reading the nodes a mock root's tree builds from its world, for `query needs`
		/// (`MockParameterFacts.builtNodes(ofRoot:)`): each node listed. Also finding the first wrong erased instantiator
		/// beneath each declaration of a module that holds one, once for all its mock roots
		/// (`MockParameterFacts.firstErasedInstantiatorErrorByRoot(declaredTypeNames:)`): each edge read.
		case readingMockRootBuiltNodes
		/// Promoting a mock root's received dependencies and checking its promoted scope
		/// (`DependencyTreeGenerator.promoteMockRootScope`): each scope each walk of the mock root's tree visits there (the
		/// order of the promoted children, the forwarded-property check, the hand-written mocks' parameters and
		/// `MockRootTreeChecks`), each record the cycle check walks (`validateMockRootForCycles`) and each child, insert and
		/// record the reach of unpassable cycle labels reads (`canHoldUnpassableCycleLabel(inMockTreeOf:rows:)`), both of
		/// which read the subtrees folded once per map and skip those (`MockRootCycleSubtrees`), and each construction its
		/// access check collects. The walks memoized across mock roots (the received properties, the children that
		/// require one another, the promoted scopes' hidden receives) count as steps of their own.
		case promotingMockRoot
		/// Ordering a scope's children by their union facts (`SiblingOrder.siblingGraph(of:receives:facts:)`): each child
		/// once, and each sibling a child's receives only if available name, which the child looks up rather than testing every
		/// sibling. Testing every sibling for each child made the order quadratic in a scope's children.
		case orderingSiblings
		/// Collecting what a scope's child receives from above it in the walk of received properties
		/// (`UnfinishedReceivedPropertiesWalk.record(_:)`): each property the child receives, looked up in the scope's
		/// declarations. Subtracting the declarations instead read every one for each child, quadratic in a scope's children.
		case collectingReceivedPropertiesOfChild
		/// Checking the forwarded properties of what a mock root's tree builds
		/// (`validateDeclarations(inMockTreeOf:rows:compilesGeneratedMocks:recordsWithValidatedDeclarations:)`): each node's
		/// dependencies once, indexed by property, and each child once. Scanning the dependencies for each child was
		/// quadratic in a node's children.
		case checkingForwardedPropertiesOfMockTree
		/// Checking that no record of a mock root's children's trees has children that require one another
		/// (`validateChildrenDoNotRequireEachOther(inTreesRootedAt:rows:validation:)`): each record checked, once per module's
		/// mock roots while it passes.
		case validatingMockRootChildrenRequiringEachOther
		/// Folding whether a mock root's promoted trees may hide a receive (`promotedTreesMayHideReceive`), and what the trees
		/// of the records it stops at read from above (`ReadsFromAboveFold`): each record the fold reaches, and each record
		/// whose reads from above are folded, once per module's mock roots.
		case foldingPromotedTreesHiddenReceives
		/// Judging the values that the tiers a module's roots call library types on omit (`TypeBodies.valuesTiersOmit`): each
		/// call of a body above a call that omits a parameter, and each property of the body, once for each parameter omitted.
		case judgingValuesTiersOmit
		/// Finding the values that a builder of another module’s library type would keep unread (`TypeBodies.valuesKeptUnread()`):
		/// each case of a `Sendable` level that the module’s calls reach, each value it hands and each answer of a call it makes, and,
		/// where a value is found, each step of the way to a place that the call passes up, once.
		case findingValuesKeptUnread
		/// Judging the values a mock root's tree holds for parameters the tiers of other modules' public mocks it calls omit,
		/// from a place graph of its world (`PublicMockTierOmissionsFromPlaces`): each level of the graph, once for each label a
		/// call that omits a parameter reads.
		case judgingPublicMockTierOmissionsFromPlaces
		/// Finding which declarations the module's public mocks with places of their own build alike (`TypeFactsForms`): each
		/// declaration and edge of each mock's own walk once, and one element per edge and 64 declarations of one identity
		/// where a fill and a child share theirs. The joined graph then holds each form once.
		case numberingFormsOfPublicMocks
		/// Listing the declarations and calls each public mock with places of its own reaches of the module's joined world
		/// (`TypeFactsGraph.trees(ofRootsOf:)`): each of them once per mock that writes it, never the world's others.
		case listingTreesOfPublicMocks
		/// Holding the bodies the module's public mocks with places of their own share (`PublicMockPlacesWorld`): each variant of
		/// their joined world once, however many mocks write it.
		case holdingBodiesPublicMocksShare
		/// Finding which fills of a world's calls build in a `@Sendable` function (`TypeFactsFillSendability`): each node and
		/// edge the one walk of the world's graph visits, each key a call adds or resolves, and each key that a summary joins
		/// into a larger one or that is copied for a second path. Each case of the levels that a call's routes pass
		/// through counts too, once for each time that what it leads to grows. A node stands for every place of its declaration, so the
		/// declarations and the keys count, not the paths.
		case foldingFillSendability
		/// Finding which fills of a world's calls generate code and lead to a place (`TypeFactsDrawnFills`): each node and
		/// edge the one walk of the world's graph visits, each fill a call passes, each fill the worklist marks, and each
		/// re-entry of a key it hands on. Each fill is marked at most once, so the fills and the re-entries count, not the
		/// paths.
		case drawingFills
		/// Reading what a fill's tree reads outside the fill (`DependencyTreeGenerator.FillTreeReads`), and judging those
		/// reads against a place (`DependencyTreeGenerator.findingsOfFill`): each scope the walk visits, with the properties
		/// provided above it and the fill's scopes above it that it hands its children, and each read a judgement takes.
		case readingFillTrees
		/// Reading the places a library's file says its builders reach (`LevelsRecord.placesHandedToCallers()`): each member of
		/// a level that leads on, with the labels handed there, each time what reaches the level changes, and each place, with
		/// the labels handed there and the properties on the way to it.
		case readingLevelsRecords
		/// Finding whether a fill that a call inside another fill makes again receives a value that the other fill's place leaves
		/// out (`FillFindingsFromFacts.DeclaredByFillsMemo.reads(_:beneath:in:)`): each declaration and dependency of the module
		/// listed once, each such value of a place, and, for each property such a value may give, each edge above the types
		/// that receive it, once for the module.
		case findingReadsOfValuesPlacesLeaveOut
		/// Merging the findings of fills that differ only in the places they name
		/// (`DependencyTreeGenerator.FillFindingsMerge`): each place a merged finding names. Counted only by a run that reports
		/// such findings.
		case mergingFillFindings
		/// Listing the declarations a fill of a place can't be handed
		/// (`SeamPlacesDrafts.assembledLevels(parameters:access:cycleParameters:declaresRootForwardedProperties:)`): each once for
		/// each way that tells it anew.
		case listingLabelsOutOfReach
		/// Finding the levels of called seams that a call's routes pass through (`ScopeGenerator.FillDispatcher`): each function
		/// of the call that returns a level, once for the call, and each look-up of a level by a case that leads into it or on
		/// to it. A level stands for every route through it, so the levels and their cases count, not the routes. Counted only
		/// by a call with such routes.
		case findingFunctionsOfCarriedLevels
		/// Printing the findings of fills to put them in source order (`FillFinding.inSourceOrder(_:)`): one element for each
		/// finding ordered among others, never one for each comparison. Counted only by a run that reports such findings or
		/// leaves places `nil`.
		case printingFillFindingsToOrder
		/// Printing the error for a value that a declaration inside a library's loop hides
		/// (`FillFinding.Kind.declarationBoundOnPathToReenteringCall`): each time a declaration's clause is looked up. Counted
		/// only by a run that reports such an error.
		case printingLostValues
		/// Finding the list of declarations a level of a library's places holds among those listed already
		/// (`SeamPlacesDrafts.assembledLevels(parameters:access:cycleParameters:declaresRootForwardedProperties:)`): each list
		/// that hashes alike, with the declarations it is compared by. A list is compared with the one it equals, never with
		/// the lists of other places.
		case comparingListsOfLibraryLevels
		/// Collecting what the types of a seam's tree declare (`SeamPlacesValuesTaken`), where a call inside a `@Sendable` function
		/// closes a loop on a plain builder function: each declaration with its type's dependencies, and each function made
		/// `@Sendable` with what it takes from above, once for the tree's levels and once for the nodes its builders are shaped from.
		case collectingValuesDeclaredInLibrary
		/// Joining what the places of one case hand its one fill (`ScopeGenerator.caseFields(of:)`): each field of each way that
		/// tells it anew, never each field of the place once for every way, and each look for a label that another way holds
		/// among those that a way hides (`SeamSignature.Hole.labelsHiddenOnWholeWays`).
		case joiningFieldsOfACase
		/// Finding what the calls inside a public mock call's fills hide from each fill, where the fills close a cycle
		/// (`TypeFactsGraph.hidingsWhereEachCallMakesItsFills(ofFillsOf:enclosingKeys:)`): each declaration beneath the call's
		/// own fills, by the edges that lead to it, and each declaration a call among them leaves uncarried. Once per call and
		/// set of fills around it.
		case findingDeclarationsHiddenByReenteringCalls
		/// Resolving what the module that declares a public mock sees (`SeamResolution.ForeignPublicMock.visibleDeclarations`),
		/// which reads every declaration of that module and of each module it depends on directly: each resolution counts
		/// one. A walk of the places built inline resolved it again at each scope beneath the public mock, so a mock root
		/// beneath another module's public mock spent seconds where every other root spent milliseconds; each walk resolves
		/// each module once.
		case resolvingWhatAPublicMocksModuleSees
		/// Listing the library types and public mocks that a module sees, under the SwiftPM plugin’s target graph
		/// (`SeamResolution.foreignDeclarations(seenByModuleNamed:)`): each that the module or one it depends on declares, a few
		/// times per module. Those of modules it doesn’t depend on aren’t read.
		case listingLibraryTypesAModuleSees
		/// Finding the public mocks of other modules that a module's own mocks call, rather than those which one of them calls
		/// (`DependencyTreeGenerator.CalledPublicMockWalk`): each type with its dependencies
		/// twice at most, once to find the calls and once to find the loops that lead through several modules, and, where a target
		/// graph says what a module sees, the modules that each called mock’s module sees.
		case findingPublicMocksCalled
		/// Finding the facts producers still owe each declaration of a world (`TypeFactsGraph.owedFactsByNode`): each
		/// declaration, each edge, and each declaration a walk down from the fills reaches, once per world. Asked of each
		/// declaration with a walk up its parents, a chain of n declarations walked n² parents.
		case findingOwedFacts
		/// Ordering the parameters of each builder function a lazy cycle closes on (`TypeFactsGraph.parameterOrder(of:among:in:)`):
		/// each declaration a function's walk visits. The map from a label's text to its ID is the graph's, built with it and
		/// taken as shared: built again for each function, it made a chain inside a lazy cycle's function quadratic.
		case orderingCycleParameters
		/// Folding, for a mock root whose world pins a receive, what places receive beneath a node of their own label
		/// (`TypeFactsGraph.rootLevelReceives`): each declaration of the world, and each such receive. Where no node of a
		/// label holds one, nothing is folded.
		case foldingReceivesBeneathOwnLabel
		/// The nodes and edges read to find what the functions of a loop hand on to the calls of other modules' public mocks
		/// (`TypeFactsGraph.receivesOfCallsHandedOnInLoops(of:received:hidden:followsEdge:)`): every one of a mock world that
		/// holds such a call, and a loop's own again for each value its calls receive and it declares.
		case findingReceivesHandedOnInLoops
		/// Finding the receives of `Db??` that a run reads as `Db?`
		/// (`Dictionary.readReceivesOfSeveralOptionalsAsOptional()`): each dependency the run’s types declare, once
		/// per run, and those that another module sees, once per module whose signatures the run computes. Where one
		/// declares a `Db??` that a receive spells, each dependency of the types beneath is visited once more.
		case findingReceivesOfSeveralOptionals
		/// Building a world's facts (`TypeFactsGraph.init(walk:forMockGeneration:hasRoot:recordFacts:)`): each
		/// declaration of each graph built, a world built whole, the mock worlds' shared graph, or a world's top graph.
		case buildingTypeFactsGraphs
		/// Joining what reaches each optional read of a world over the calls that pass it through (`SlotPasses.join(_:)`): each
		/// pass, once per bit the slot it starts from gains.
		case passingOptionalReads
		/// Ordering the dependencies a mock root promotes on promotion's records path
		/// (`DependencyTreeGenerator.promoteMockRoot(_:rootRecord:rows:)`), where a test compares it with the Scope path: each property
		/// and fill the order reads of the rows of the mock root and of the records it builds for required properties, each
		/// list once (`PromotionRecordFacts`). A walk of the records instead read every record the root's tree reaches, so a
		/// chain beneath a mock root was walked again for each root.
		case orderingPromotedChildren
		/// Folding, once per frozen mock scope map, what promotion's records path reads of each record
		/// (`PromotionRecordFacts`): each property and fill each record's lists hold and each child it reads, for every
		/// record of the map.
		case foldingPromotionRecordFacts
		/// Folding, once per frozen mock scope map, the subtree of each record for a mock root's cycle validation
		/// (`MockRootCycleSubtrees`): each label inserted into a subtree's set of labels that might close a cycle. A subtree
		/// keeps its largest child's set, so a chain inserts each label once, and inserts no label that another child shares
		/// with that set; a mock root reads the subtrees it shares.
		case foldingMockRootCycleSubtrees
		/// Folding, once per frozen mock scope map, the labels each record's subtree may close a cycle on with a value that is
		/// no builder, and whether one closes inside it (`MockRootCycleSubtrees.Subtree.errorLabels`, `closesInside`): each
		/// label inserted into a subtree's set, each subtree keeping its largest child's, and each child entry checked
		/// against its subtree's set. A mock root's cycle check skips each subtree in which no error can arise.
		case foldingMockRootCycleErrorReach
		/// Folding, once per frozen mock scope map, what the reach of unpassable cycle labels reads of each record's subtree
		/// (`MockRootCycleSubtrees.CycleLabelReach`): each label and each received form inserted into a subtree's sets, each
		/// subtree keeping its largest child's.
		case foldingMockRootCycleLabelReach
		/// Walking, once per frozen mock scope map, the subtree of each record on no cycle from that record, for the first
		/// cycle error a mock root's cycle validation finds in it (`MockRootCycleSubtrees.setFirstErrorInside(_:of:)`): each
		/// record walked. The walk reads the subtrees beneath it it walked before, so a chain walks each record once.
		case walkingMockRootCycleSubtrees
		/// Finding, once per frozen mock scope map, the records a mock root's cycle validation can reach
		/// (`MockRootCycleSubtrees.reached`), from the children and the dependencies it may promote of each mock root the map
		/// serves, before the module decides what the walk finds in their subtrees: each record reached, and each property
		/// read of what a record's tree receives. Only those records' subtrees are walked (`walkingMockRootCycleSubtrees`), so
		/// a subtree no mock root reaches is never walked.
		case findingRecordsMockRootCycleWalksReach
		/// Finding, once per frozen mock scope map, the records some mock root's cycle walk can reach whose subtree holds a
		/// record at which the walk can find an error (`DependencyTreeGenerator.recordsReachingCycleErrorSites`): each child
		/// edge and type of the reached records read for their cycles of constant instantiations; for each received property,
		/// its receivers, each record its search meets in each of its two states, with each parent edge read and one step of the
		/// walk down from its entries, until the walk meets a receiver, or ends and the search with it; each declaration of a
		/// record that a search asks for, once; and each record found above a site.
		/// A mock root none of whose children reaches one walks nothing, so layers of builders that link back up cost their
		/// records and edges, not their paths.
		case findingMockRootCycleErrorSites
		/// Walking the declarations and the bodies of the functions lazy cycles close on (`TypeFactsGraph.cycleFunctionParameters(in:)`):
		/// each place the walk from the root meets, and each state each pass's walk of a function's body visits. A place
		/// keeps only the members above it that its body meets, and a body visits each state once, so layers
		/// of builders that each build both builders of the next layer inside one cycle count their declarations; keyed by
		/// every member above and by the labels declared above, places and states were one per path.
		case walkingCycleFunctionBodies
		/// Finding which types of a loop above a function its body meets (`TypeFactsCyclePlaceMembers`): each type and each call of
		/// the loop, read once for each list of types that some function keeps, and each type on the list that a place is found
		/// beneath, once for each place.
		case findingTypesOfLoopThatFunctionMeets
		/// Merging the labels declared above each state of the body of a function a cycle closes on, over every way to it: each
		/// label merged. Only labels that some type receives are among them, so a loop whose types each declare a label of their
		/// own merges none.
		case mergingLabelsOfLoopBodies
		/// Finding where a route enters a group of cycles again that twins join from several components
		/// (`TypeFactsGraph.entriesOfGroupsJoinedByTwins(cycleGroups:)`): each such declaration, once per call to a component above it.
		/// Nothing where twins join no group.
		case findingEntriesOfGroupsJoinedByTwins
		/// Making the states inside the fills of calls that the folds for a library type’s own places meet
		/// (`TypeFactsGraph.ReentryFoldStates`): each state with what its scope declares, and each fill’s key and set of the
		/// fills around one, once each time the places are read, however many of the fills around them ask. A set refers to those it
		/// is joined from (`FillKeySets`), so fills inside each other add as much for each, whatever the nesting.
		case makingStatesInsideFills
		/// Finding the children of a scope of a seam's tree from its facts (`SeamSiteWalk.children(of:)`): each edge of a call's or
		/// type's own scope handed (a fill's own scope hands its one child uncounted),
		/// each time a walk asks. The walk of the seam's own sites (`SeamSiteWalk.next()`) and the nodes the builders are
		/// shaped from (`SeamFactsNode.root(of:walk:cycleParameters:)`) ask once for each route key. For each type
		/// that fills a place and that a call makes `@Sendable`, one more walk for both of them goes down the scopes beneath it,
		/// at most four times each (`isMadeSendableByClosingCall(_:building:)`). A key keeps the cycle
		/// identities on the route above that recur beneath along calls some route builds in line; the walk enters a route
		/// only where it meets a place or a call beneath. So inside a cycle whose layers of builders each build both builders
		/// of the next, which lead on only to the call that closes the cycle, both grow with the layers; keyed by every
		/// identity above that recurs along any call, and entering each route, both grew with the routes.
		case findingSeamRouteChildren
		/// Folding which calls of a seam's tree build their callees in line and which close a cycle
		/// (`SeamPlacesDrafts.routeFold(of:in:)`): each call the fold reads, each time it reads its caller, with the 64-bit words
		/// of the sets of the cycles' identities that the callee then has above it. A tree without a cycle has no such identity.
		case foldingRoutesOfSeamTrees
		/// Reading the graph of every hole type's places in a seam's tree (`SeamDeclarationGraph.PlacesOfEveryHoleType`): each
		/// build of a scope the walk visits, each node with the same hole types once. A tree read from facts shares a node per
		/// route key, so inside a cycle whose layers of builders each build both builders of the next, it grows with the
		/// layers; visiting each build along every route to it, it grew with the routes. In a loop that no single type leads
		/// into, also for each hole type the declarations of a type, when the first of them is reached: read for every one that
		/// is reached, they grew with the square of the declarations. And for each hole type each declaration that reaches a place
		/// only through a `@Sendable` function, once, when another gives its type a plain level. And in a tree that builds something
		/// in a `@Sendable` function each declaration, with its edges, once to find the loops it is on, and once for each hole type
		/// that a loop hands on through such a function.
		case readingPlacesOfEveryHoleType
		/// Walking a seam's or a public mock's tree for what its builders are shaped from (`DependencyTreeGenerator.shapedBuilders`):
		/// each scope visited by the walks for the enums of the libraries called, for the fills a call can re-enter, for the
		/// parameters and wrappers of each type's functions, for what each build binds again of what it receives
		/// (`receivesBoundAgainOfAnyBuild`), and for the places and calls (`placesAndCalls(in:)`). Scopes that build one type
		/// alike share its children, and each walk visits such a scope once, the one for what builds bind again once for each
		/// set of declarations above it, and the last one again only on the way to a place that holds a hole. So where each
		/// layer of a library or of a public mock builds both types of the next, they grow with the layers; visiting a scope
		/// along every way to it, they doubled with each layer. The walk for places and calls counts each child it asks whether
		/// to enter, entered or not.
		case walkingTreeForBuilders
		/// Building a world's graph of per-type facts (`TypeFactsGraph`): the elements its columns hold, once per world
		/// (`TypeFactsGraph.columnElementCount`). A column of what each subtree builds held, on a chain or a cycle, as many
		/// elements as the declarations squared, which no generation read.
		case holdingWorldFacts
		/// Indexing, for each variant of a production world that holds a cycle, the forms of its reads only if available that
		/// some call answers with a value (`TypeFactsFormsAnswered`): each of the variant's reads, once per variant, however
		/// many of its parameters are typed and however often they are asked for.
		case indexingFormsAnswered
		/// Holding what the declarations of a module's worlds of per-type facts read and receive from above: the 32-bit
		/// elements of each world's read and label columns with their offsets and its rows of what each subtree reads and
		/// receives (`TypeFactsGraph.readColumnsElementCount`), and of the reads table once for the module's tables, as
		/// each world adds to it (`TypeFactsModuleTables.publishedReads()`). Each world held them for every declaration it
		/// reaches, so roots that share declarations held them once per root.
		case holdingReadColumns
		/// Sizing the bit-set folds of a world's graph whose columns are the module's read or label IDs (`TypeFactsGraph.readColumns`,
		/// `ReadsBeneathFills`): the columns of each such fold, and the entries of the column space that numbers the module's
		/// IDs the world touches, once per world. A fold whose columns spanned the module's IDs set aside a word per 64 of them
		/// in every world, which grew with the worlds times the module's reads.
		case sizingWorldFoldColumns
		/// Finding what each body of a module's types binds, reads and calls, once per body for the module (`TypeBodies`):
		/// each body, each property it binds and each read it makes, which a body an earlier root reached adds nothing to, and,
		/// for a level of a library, each value handed at each of its cases and each value in reach of each of its places.
		case bindingTypeBodies
		/// Finding which builds every way to a library's open places goes through (`BuildsOnEveryWayToPlaces`): each declaration of the
		/// library's own tree and each way between two of them, once for the order its code builds in and once for each world
		/// that publishes its places. Finding which places can read a label from above (`PlacesReadingFromAbove`) counts too:
		/// each declaration, and each way for every 64 labels that come through it.
		case findingBuildsOnEveryWayToPlaces
		/// Finding which levels of the libraries a module calls are made of the same facts, so that one function forms them,
		/// once for each call (`TypeBodies.groupLevels(of:at:in:library:places:)`): each case of each level the called library's file lists,
		/// each value handed at it, and each value in reach of each of its places. And putting the calls in an order
		/// (`TypeBodies.positionsAsFirstReached(in:)`): each place the called library's file lists. And finding the levels that
		/// hand no value (`TypeBodies.levelsGivingValues()`): each call of each level, once. And finding which modules may
		/// declare what an empty place's library names (`TypeBodies.holeTypesClaimedUnderModuleNames()`): each module that the
		/// library's depends on, and each import that is read of these, once for each such library's module.
		case comparingLibraryLevels
		/// Finding what answers each read of a module's bodies, and what each reads from above, once for the module
		/// (`TypeBodies`): each look-up a read, or a row of a body called, makes in the body around it, each call that is handed a
		/// more explicit spelling of a row, and each row whose level an actor’s initializer takes, with each call of its body
		/// (`TypeBodies.markLevelsSentToActors()`). In a module of mocks with a type that instantiates only if available what
		/// nothing builds, each item, forwarded value and handed field of a body once, to find the labels that anything gives
		/// (`TypeBodies.labelsGivenBesideUnprovidedReads()`). Where a mock’s `Sendable` builder makes a type that reads the
		/// builder’s own label only if available, what every call hands a few times, to find which such types get the mock’s
		/// override (`TypeBodies.answersWithoutValue()`), with one more step for each 64 mocks that have such a builder.
		/// And each level whose places an `actor` keeps the objects of, with its calls and those of its callers for the same member
		/// (`TypeBodies.markLevelsBeneathActors()`).
		/// And in a library’s module each read, each value a level carries and each call that hands a row
		/// on, looked at for a builder that only levels read across a `@Sendable` function
		/// (`TypeBodies.handNothingToPlacesFilledInSendableFunctions()`).
		/// And where a mock makes a lazy wrapper that may be `nil` for the types beneath, what its root hands and what every
		/// call hands on, to find which types get the wrapper’s instance (`TypeBodies.instancesThatTestsSet()`).
		/// And where another module’s declaration spells a value with a name that this module hides, each answer of a call and each
		/// call that hands such a row on (`TypeBodies.rowsGivenHiddenNames()`).
		case answeringReadsFromAbove
		/// Marking the names that the module’s own types hide in other modules’ declarations (`NamesHiddenByModule`): each
		/// declaration that spells such a name once. The others are seen to spell none where a pass that lists every declaration reads them
		/// anyway, and aren’t counted.
		case markingHiddenNames
		/// Finding the places that a library builds while it makes the `actor` that keeps them: each level beneath the `actor` with
		/// its cases, and each property between two such levels once for each site of the first places beneath it
		/// (`TypeBodies.findPlacesBuiltWithActors(from:)`).
		case findingPlacesBuiltWithActors
		/// Finding the calls that enter a loop with a `@Sendable` function on some way around it, whose callee is then handed a
		/// `@Sendable` builder (`TypeFactsGraph.callsEnteringLoops(of:)`): each variant and each call of a world once, for all
		/// its trees, in a world that opens a `@Sendable` function.
		case findingLoopsEnteredWithSendableWay
		/// Telling apart two levels that a body asks its callers for around one innermost level
		/// (`TypeBodies.LevelAskedForInVain`): each key of each level that a library publishes, once, and of each level asked for,
		/// from its innermost one as far as a library publishes them. No step where no body asks for two.
		case comparingLevelsAskedFor
		/// Making a level that holds others, which the types of a loop hand one another where they lead back to a library
		/// (`TypeBodies.index(ofLevel:of:)`): each such level of a module once, however many functions read it.
		case makingLevelsHoldingOthers
		/// Finding what a way round a library type's loop through another one binds anew, for the places that the library
		/// publishes (`SeamLoopsThroughFills`): each declaration of the library's tree with its edges, once. Where a loop
		/// goes through a fill, also each case of the library's own levels (`SeamLevelsOfSteps`), and once for each type and each
		/// place that the type's levels lead to the steps of the ways round to the type, with what is bound there. And finding
		/// the places that such a loop leaves `nil` (`SeamCycleReentryMemo.loopsWithoutLevel(along:frames:places:in:)`): the steps
		/// of the loops once, and for each place on a loop with a `@Sendable` function the steps of each route to it. Where a round
		/// makes a level anew, the steps of the loops once for each type that they come back to so.
		/// And telling each route to a place of the loops on it: each of its scopes, with each label bound above the place where some
		/// loop has a label left to tell of, and what a scope is handed back only where it holds a label that no scope above did.
		/// Where a place carries a label that a loop binds anew, also each edge that leads to the place, with what the loops there
		/// bind, once for each such place (`labelsBoundPastLevelOfEarlierRound(leadingTo:of:root:levels:in:)`), and
		/// each step beneath a type that binds such a label too late, that is handed a level of an earlier round or that is on a loop
		/// one of whose levels no round opened: once for all labels, and in a loop once more for each loop around it
		/// (`labelsLacking(in:)`, `labelsOfEarlierValues(in:)`, `labelsOfLevelsNoRoundOpened(in:)`).
		/// And finding what a library type hands its places (`SeamLabelsHandedToPlaces`): each case of the levels that lead to them,
		/// again only where a further way hands on fewer labels, once for a library type with a `Sendable` level and once for each
		/// library type that another one calls. No other step where a library fills no other's place.
		case findingValuesMadeAnew
		/// Finding the types that each round of a loop builds in line, or with a plain builder, in a library's own tree
		/// (`TypeFactsGraph.variantsBuiltInEachRound(among:of:graph:edgeOpens:oneFunctionGroups:)`): each call of the tree once. No
		/// step where the tree fills no library's place or no closing call makes a type `@Sendable`.
		case findingVariantsBuiltInEachRound
		/// Spelling what the members of a loop that a call makes again answer to the reads beneath it
		/// (`TypeFactsGraph.AnswerTable.madeAgainAnswer(at:for:readID:)`): one element each time. One set of members answers one read
		/// alike at every call that makes the set again, so the step grows with the sets and the reads of each, never with the calls
		/// times the reads. No step where no call makes a loop's member again.
		case spellingAnswersMadeAgain
		/// Finding which types of a library hold a level when a loop through a fill comes back to them (`SeamTypesWithLevel`), for each
		/// kind of place: each step between the library's levels once, and once more those that hand the library's own level on.
		/// For each type that neither these reach, nor a route leads through, nor the loop hands a level to, also the steps that
		/// hand its level on, and the declarations of each route down to where the loop comes back.
		/// Once for each type that a route leads through, each step of the tree that builds it (`stepsBuildingAgain(_:)`).
		/// No step where a library fills no other's place.
		case findingTypesWithLevel
		/// Finding the places of a library type that SafeDI 2.4.6 asked for (`SeamSignature.sitesBefore()`):
		/// each of its levels and their cases, a fixed number of times. Only where a fill is an error: once a world for each call of
		/// a library type that the module fills places of, and once a module for each library type called on a way to the error.
		/// And, for a library type's own tree, the ways that its code led to a
		/// place by a member that another module alone can call (`TypeBodies.findLevelsBehindValuesOfOtherModules()`): each case
		/// of the levels on them, once for each of the library type's own levels whose place its tree lacks.
		/// Also what the check for a place lost in some property order asks (`TypesReadingFromAbove`): for each property of a type
		/// on a loop, those that wait for it, each with the properties that read it. That grows with the square of one type's
		/// properties where each reads the one before.
		case findingPlacesAskedForBefore
		/// Finding which places built only if available stay `nil`, because their fill is an error or leads to one
		/// (`PlacesLeftNil`): each label the tree of a type that fills a place reads, once a world for each such type, and for each
		/// place the labels it lacks or those its fill reads, whichever are fewer (`FillsOfCall.edgesOfRefusedFills(fillReads:)`);
		/// and where a fill is an error, each edge of the world and each step of the walk up from it, once a world. Where the module’s own judge finds one,
		/// also each place of a finding: once where it is recorded, if its fill closes a cycle, and once where its call is told to
		/// hand `nil` (`DependencyTreeGenerator.placesLeftNil(for:in:of:)`).
		case findingPlacesLeftNil

		/// Finding whether SafeDI 2.4.6 refused a module for a loop of library types (`LoopsRefusedBefore`): each value that a plain
		/// type builds and each place of a library type beneath the module’s trees, once; and for each label that a library type of
		/// such a loop receives, each step of the loop once, and each fill that a call from outside the loop meets first; and each
		/// level of a library type whose place is filled by one that passes a place up, once. A fixed number of times a module.
		case findingLoopsRefusedBefore
		/// Settling the signatures of library types that call one another (`DependencyTreeGenerator.settleLoop`): each type of the
		/// loop, once each time that it is read. The number of times doesn't grow with a ring of library types that fill each
		/// other's places, nor with a chain of places built only if available, each of whose fills is an error only while
		/// another one is made (`FillsRefusedInTurn`).
		case settlingLoopsOfLibraryTypes
		/// Reading the types that library types which call one another build, to settle their signatures
		/// (`DependencyTreeGenerator.settleLoop`): each type once for each time that a library type of the loop whose tree holds it
		/// is read, but none beneath a type whose whole tree is built from nothing (`selfContainedTypes(in:)`), and all of them
		/// once more where the loop is confirmed.
		case readingTypesOfLoopsOfLibraryTypes
		/// Finding which receivers each parameter of a library type passes its value to
		/// (`DependencyTreeGenerator.seamParameters(of:reads:parameterReads:proof:instantiables:)`): each receiver of its tree once
		/// for each time that the library type is read, and again for each time that its label is asked for, but never for another
		/// label.
		case matchingReceiversToParameters
		/// Finding which scopes build their children by what the calls beneath them are forwarded
		/// (`TypeFactsGraph.buildersOfCallsWhoseFillsReadForwardedValues(of:fillHoles:sendableFunctions:)`): each edge and each
		/// fill, and each type and edge read again to find what lies beneath, at most twice, in a world where a call that fills a place is forwarded a value its caller may declare too.
		case findingFillsThatReadForwardedValues
		/// Reading which declaration a module means by the name of a type that an `actor`’s argument mentions
		/// (`TypeAccessProof.MentionedDeclarations.meaning(of:mentionedFrom:)`): each mention, and each declaration of that name in
		/// any module.
		case readingMentionedDeclarations
		/// Finding the member of the level that a library type has in another library type's tree, where it fills a place there
		/// (`TypeBody.Library.member(ofLevelOf:returning:at:)`): one element per member looked up, each by its place and what it
		/// returns, so the step grows with the levels handed to such places.
		case findingMembersOfFillersLevels
		/// Naming the members of a library type's levels apart (`SeamScopeEnumsByType`): each name tried.
		case namingMembersOfLevels
		/// A place of a called library type looked at to list the places a library type leaves `nil` because its initializer can’t
		/// take a builder for them (`ShapedBuilders.placesLeftNil`).
		case listingPlacesLeftNil
		/// Ordering the rows of a module's bodies as their functions take them, once for the module (`TypeBodies`): each read
		/// and each call of a body, each row a call out of the body's loop hands on, and, for a loop whose types read something
		/// only through one another, each row a call of the loop hands on.
		case orderingRowsOfTypeBodies
		/// The bodies, calls and declarations the functions a module's mocks share are found over (`MockTypeHomes`), once per
		/// module.
		case findingHomesOfMockTypes
		/// Finding the places of other modules' public mocks that a module's mocks build inline (`MockInlinePlaces`): each
		/// body and each property it binds, and each body for each kind of place that it leads to.
		case findingInlinePlacesOfMockTypes
		/// Finding the mocks that hand their `@Sendable` functions values that nothing provides (`MockUnprovidedValues`), once
		/// per module: each body, each row, each read and what each call hands; where a type reads such a value both of the
		/// mocked type and of a nearer declaration, each body, call and row again for every 64 such reads; and each body and
		/// call again for every 64 mocks.
		case findingMockValuesAnsweredApart
		/// The bodies and calls the places of a module's mocks are found over (`MockTypePlaces`), once per module.
		case findingPlacesOfMockTypes
		/// Finding the loops one mock's functions are in, in a module whose loops build a type as two types
		/// (`TypesBuiltAsTwo`): each function the mock writes or calls.
		case findingLoopsOfMock
		/// Finding the functions of one mock that no override arrives at
		/// (`MockTypePlaces.bodiesWithoutOverrides(ofMockWriting:in:)`): each function the mock writes and each call in it.
		case findingFunctionsWithoutOverrides

		/// Walking back from a type that a library's tree builds and its module saw no declaration of, to the trees of the run
		/// that reach it (`ModulesBeneathSelection.routes(to:callersOfVisits:)`): one element per visit on the way.
		case walkingBackFromPlacesBeneath
		/// Following the calls whose seams fill a place beneath down to that place, to read the modules on the way: each type
		/// between a call and the place it fills, once for each place.
		case walkingToPlacesThatSeamsFill
		/// Finding the places that a public mock's `Sendable` builder fills where a test hands in no plain one
		/// (`PublicMockPlan.sendableBuildersSteppingIn(among:indent:)`): each member of the mock's levels once for the loops the
		/// levels are in, each member of a type's two levels once more, where it has both, and each member of a level that a
		/// plain builder with such a `Sendable` one reaches once more, for each `mock()`.
		case findingPlacesSendableBuildersFill
		/// Finding the closures one mock makes of values it takes plainly, in a module where another mock takes such a value as
		/// a `@Sendable` autoclosure (`MockTypeBodies.closuresOfValues(readBy:ofRoot:)`): each function the mock writes or calls,
		/// and each value such a function binds.
		case findingClosuresOfValues
		/// The visits that record the configurations of a module's mocks (`MockTypeConfigurations`), at most two of a body.
		case recordingConfigurationsOfMockTypes
		/// Finding which overrides of a mock written from its module's bodies a value the mocked type is forwarded stands in for
		/// (`MockLowering.RootSignature.bindingOverridesAsTypeBodiesReadThem(of:)`): each forwarded value and each override.
		case readingForwardedValuesOfOverrides
		/// Finding which rows of the bodies it reaches one root answers, and in which form (`RootReads`): each function the
		/// root writes and each row a call hands on, and each read of a row that may capture the root's value. Where a function
		/// constructs an `actor`, also each call and row once more, to find the builders such functions make themselves, by a function beside them or one they are handed. And where an
		/// `actor` keeps what fills a level’s places, the builders those read, each once, with each row on the way to it
		/// (`RootReads.findBuildersSharedWithActors()`), and each function the `actor` may run, with its calls
		/// (`RootReads.findFunctionsRunByActors()`). Where there is such a function, also each call of a level and each row a call
		/// hands on, to tell which values code outside the `actor` may keep (`RootReads.findRowsKeptOutsideActors()`). And each
		/// function that builds an `actor` or what an `actor`’s initializer takes, or that such a function calls, once for each
		/// such call and twice for each of its rows, to have it take what its `@Sendable` copy takes
		/// (`RootReads.findFunctionsForActors(in:)`). And each name tried for a row (`RootCode.rowNames`). And each row of the
		/// functions that lead to a place, to find the values they capture where a type binds them, with each call of those that
		/// capture one (`ValuesReadWhereBound`). It grows with what the root writes.
		case settlingReadsOfRoot
		/// The same for one mock (`RootReads`): each function the mock writes and each row a call hands on. A function that the
		/// module’s mocks share is the module’s, so what is left grows with the text of the mock’s own `mock()`: a builder for
		/// each place that a called public mock leaves to it. Also each function that
		/// builds what an `actor` takes, as for a root (`settlingReadsOfRoot`).
		case settlingReadsOfMock
		/// Finding the `@Sendable` body beside each body that builds an `actor` or what an `actor`’s initializer takes, and beside
		/// each that such a one calls, and comparing the rows of the two (`TypeBodies.findCopiesForActors()`): each such call and
		/// each such row, once for the module.
		case findingCopiesForActors
		/// Writing the loops of builders in the functions of one root (`RootCode`): each member visited, once per function that
		/// binds its loop.
		case writingLoopsOfRoot
		/// Writing the functions of one root, and those the module's file scope declares, each line at the depth it stands at
		/// (`RootCode.functionLines(_:)`): each line, once however many functions stand around it, and once more in
		/// the outermost function that an `actor` may run (`RootCode.linesCheckedOffTheMainActor(_:)`).
		case writingFunctionLines
		/// Finding whether a module names both a wrapper that is not `Sendable` and a `Sendable` builder
		/// (`DependencyTreeGenerator.namesNonSendableWrapperAndSendableBuilder`): each dependency of each of the module's
		/// types, once for the module. Read again for every root, it grew with the roots times the types.
		case findingWrappersAndSendableBuilders
		/// Finding the wrappers that are not `Sendable` which the `@Sendable` functions of a root the build refuses would
		/// capture (`RootCaptures`): each row a call hands on, each read a row with such a wrapper answers, each caller and each
		/// declaration noted for a row, each part of two sets of declarations that are joined where they differ, and each part
		/// of the set a report names.
		case findingCapturesOfRoot
		/// Numbering the declarations no freeze numbers (`TypeFactsModuleIDs.DeclarationBuilder`): a world's root, its own
		/// slots, and a record a table holds beyond its map's, counted as each world first gives one, so that the builder
		/// grows only by what each root itself adds.
		case numberingDeclarationsBeyondFreeze
		/// Holding what each declaration is and how it builds its edges: its kind and construction, and each edge's child,
		/// build position and opened function. A world counts what it holds itself, once per world, and the module what each
		/// world's build adds to its rows of clean declarations (`TypeFactsModuleEdges`).
		case holdingEdgeColumns
		/// Spelling the key the module holds a declaration's edge rows by where a place moves one of its children
		/// (`TypeFactsModuleEdges.OrderedDeclaration`): each child of such a declaration, once per world whose places move one.
		/// A declaration whose children no place moves counts nothing.
		case keyingRowsReorderedByPlaces
		/// Making the facts of each property of a module's tables (`TypeFactsModuleTables.publishedPropertyFacts(hashed:)`),
		/// once per property for the module however many worlds give it an ID: each property whose facts are made.
		case makingModulePropertyFacts
		/// Building a world's graph of per-type facts: each property, type, label, module name or declaration location it
		/// hashes to give it the world's ID, once per world (`TypeFactsWorldIDs`). A world reads by class the IDs its
		/// records hold of the properties they build, and the rest by value, which no table interns when it is frozen
		/// (`TypeFactsRecordFacts`), so it hashes a fixed number of values per declaration. Not counted: the map
		/// from its labels' text to their IDs, which the order of a lazy cycle's parameters looks labels up in.
		case hashingWorldValues
		/// Sharing the fields a call's fills bind as prefixes (`PublicMockCall.FilledPlaceFieldRuns`): each field a run holds,
		/// once per called type per module, so the fields every mock world interns for a call are flat in the mock roots and
		/// linear in the call's places, where each fill's own list held the fields bound before its place.
		case sharingFillFieldsAsPrefixes
		/// Sizing the bits that say which cycles a call beneath each declaration can close on
		/// (`TypeFactsCycleFunctionParameters.ClosableCycles`): the words set aside, for each declaration of a cycle group one
		/// for each 64 cycle identities of its own group, so separate cycles add up. Words for every group's identities grew
		/// with a world's declarations times its cycles.
		case sizingClosableCycles
		/// Building a world's graph of per-type facts: each world ID it gives a property, type, label, module name or
		/// declaration location, by class or by value, once per world (`TypeFactsWorldIDs`). Every world gives its own IDs,
		/// so a value many worlds read is given an ID in each: counted so that a module's mock roots' interning shows in the
		/// counts that double the roots.
		case givingWorldIDs
		/// Folding the module's `Sendable` configuration names over its mock worlds
		/// (`TypeFactsSendableConfigurations.typeNames(ofWorldsRootedAt:folds:)`): each fold of a declaration on no cycle of
		/// keys, of a component of keys as one, or of a component laid out per path, each at most once per context for the
		/// module.
		case foldingMockWorldsSendableNames
		/// Folding what the fold of received properties reads of every scope it may meet (`FulfillmentFold`'s
		/// `ReceivedCycleFacts`), for a mock root's promotion: each scope folded, once per mock scope map, and each scope of a
		/// promotion's validation the map does not hold.
		case foldingReceivedCycleFacts
		/// Asking a mock root's world a question of its promotion its scopes leave to it
		/// (`MockRootTreeChecks.asksWorldForCycleLabels`): each question asked, one per
		/// question and root.
		case askingMockRootWorld
		/// Each word the bindings and rebound members of a world's declarations hide in the fold of the receives only if
		/// available its subtrees read from above (`TypeFactsGraph`'s `onlyIfAvailableReceives`): the fold holds each label's
		/// folded receives in one range of columns, and a binding hides its label's range, one word per 64 of the label's
		/// receives, so none where no receive only if available shares the binding's label. Hiding every property the module
		/// declares under the label, it grew with the bindings times the types that share the label, and hiding each column
		/// of the label, with the bindings times the types whose receives share it.
		case hidingOnlyIfAvailableReceives
		/// Making a record's facts (`TypeFactsRecordFacts.ByRecord`): once per record for each store, so once per record
		/// for the module's mock graphs, which share one store, however many worlds reach the record.
		case makingRecordFacts
		/// Making, in a lowering task, the facts of a record the module's frozen store lacks
		/// (`TypeFactsRecordFacts.ByRecord.init(reading:)`): each record once per task that reaches it.
		case makingRecordFactsMissingFromModule
		/// Making the record-facts store of a run that no module store serves: one per run of another module's generator whose
		/// public mock plans a module computes (`DependencyTreeGenerator.computePublicMockPlans(ofOwnTypes:declaredBy:into:)`), one for the plans of
		/// a module's own public mocks as its callers compute them (`DependencyTreeGenerator.callersViewPlans(ofOwnTypes:foreignPublicMockPlans:)`),
		/// and one per view of a `query needs` run (`DependencyTreeGenerator.requirements(of:)`), however many plans or types
		/// the run asks for.
		case makingRecordFactsStoreOfARun
		/// Making the dispatchers a call's record declares, which decide its fills' sendability
		/// (`TypeFactsFillSendability.callDispatchers(of:)`): once per call record for each store of record facts, so once
		/// per call for the module's mock graphs however many worlds reach it, and once per walk that keeps no store. The
		/// same list is the one a call's fills bind their structs with (`FillsOfCall.structBindingLabels(receivedByFillTarget:)`).
		case makingFillSendabilityDispatchers
		/// Reading which of a seam's parameters its tree's facts read (`DependencyTreeGenerator.ParameterReads(facts:)`):
		/// each label the world's nodes read or bind, and each node a walk for a site's reads visits, one walk for every
		/// label nothing binds and one per label something binds. None of it reads the graph's label table, so it stays
		/// flat in the module's other declarations once the table's IDs are the module's.
		case readingParameterLabelsOfFacts
		/// Laying out per path the components of keys the module's fold of its worlds' `Sendable` configuration names cannot
		/// fold as one (`TypeFactsSendableConfigurations.typeNames(ofWorldsRootedAt:folds:)`): each place laid out, and each
		/// key a place built for a `Sendable` wrapper reaches beneath it, where the keys' declarations build alike and it is
		/// folded by key. Laid out per path beneath such a place too, a world of nested cycles laid out a number of places
		/// that grew 2.6 times with each level of cycles.
		case layingOutMockWorldsSendableNamesPerPath

		/// Finding the labels that no one parameter can pass in the trees of the library types that a module calls with a builder
		/// (`DependencyTreeGenerator.unpassableCycleLabelsOfForeignSeamsWithHoles(in:validatedWorld:foreignSeamRoots:)`): each scope of
		/// all these trees once, and each tree's scopes once more where a scope of them declares a label that others receive in
		/// two forms.
		case findingLabelsNoParameterCanPass

		/// Finding which fills of a call are handed the memo of a library type's deferred parameter
		/// (`ScopeGenerator.FillDispatcher.memosHanded(toFills:ofPublicMockCall:labelsReadOnlyAsPlaceField:readingSendableWrapper:among:)`):
		/// each value that a case of the call's dispatchers carries once for the whole call, each field of a fill, and, for each
		/// label handed so, each case that leads to a dispatcher once for each round until nothing changes, and each case that
		/// leads to a fill that takes the label, and the cases of the levels that routes pass through, once and again for
		/// each time that what one of them leads to grows (`LevelsPassedThrough.waysOut`).
		case findingMemosHandedToFills

		/// Listing the labels that a place which a call passes up carries on each way to it
		/// (`SeamBuilderParameters.PresentedPlace`): each field and label once for the way that tells of it, but none that a way
		/// holds as the first does.
		case listingLabelsOfPresentedWays

		/// Looking for the level of a library type that fills a place and is filled itself, in every library type that a run reads
		/// (`SeamSignature.hasRequiredPlaceBeneathFulfillersLevel`): each case of each level that its signature lists once.
		case lookingForFulfillersLevels

		/// Finding the labels of the values a library type's initializer takes that its code reads
		/// (`RootCode.labelsReadOfForwarded()`), where it takes one in a wrapper: each such value that the root's own body reads or
		/// one of its functions captures, and each row the root's own body hands a function it calls. It visits no row of the
		/// functions, of which each screen's can hold one for every screen built before it.
		case findingLabelsReadOfForwarded
		/// Finding the places that a public mock would leave `nil` inside its fills though a type around them reads the builder
		/// (`ReadersInFills.placesLost(in:)`), where some type reads the builder for a kind of place that another leaves out: each
		/// body of the module and each call one makes inside a fill, once, and, for each such kind of place, each body that leads
		/// to a place left out or to a reader, with each of its callers and calls.
		case findingPlacesLostInFills
		/// Sharing the marks of `@Sendable` functions among the variants that one function serves, a group's fills apart from its
		/// others (`TypeFactsGraph.closingCallSendableMarks(of:rootVariants:entersLoopWithSendableWay:)`): each variant of a group,
		/// once each time the calls are walked.
		case sharingMarksOfOneFunction
		/// Finding the types of a library type’s tree that every way hands a value which a call beneath a fill took into a
		/// `@Sendable` function (`SeamValuesTakenIntoFills`), in a tree with a place that misses a label for such a function. Once
		/// for all labels: each edge of the tree, and for the declarations that lead to such a place, twice each edge, each
		/// dependency, and each value in the lists of a filled place. For each missed label that something in such a loop binds:
		/// the edges that lead from what binds it to such a place, once for each state their parent is met in, six at most.
		case findingValuesTakenIntoFills
		/// Generating a module a second time, computing every library type's signature and public mock's plan, after a run that read
		/// one of them from another module's file threw (`Generate.generateReadingStoredBlocksFirst`): one for each such run, two at most. Only a
		/// module that is refused needs one, to say what the files leave out.
		case generatingAgainWithoutStoredBlocks
		/// Reading a module from the copy that a listed module's file carries, as if the run's list named it
		/// (`MergedModuleInfoView.filesOfModulesNotListed`): one for each such module, and none in a run that no place behind such a module stops.
		case readingModuleNotListed
		/// Ordering the levels that a type’s function makes one after another where making them can create an object
		/// (`TypeBodies.orderLevelsHandedLazyValues()`), once per module: each use of a level by a body with several, and, where
		/// two such levels are made at one place, each item and each row a call hands over of the bodies beneath, once however
		/// many ways lead to them.
		case orderingLevelsOfLazyValues
		/// Finding which levels a library reaches more than once (`TypeBodies.levelsReachedAgain(of:in:)`), once for each library
		/// a module calls: each arrow from a level to one it leads to, to find the loops and once more behind them.
		case findingLibraryLevelsReachedAgain
		/// Following the values of an app through the bodies of its modules (`LoopValueWalk`): each value read, each body opened, and what
		/// tells a state from those met before, at most `LoopValueWalk.stepLimitPerRoot` for a root; and each body read from another module’s
		/// file for it. 0 for an app that calls no library type or in which no value can go wrong.
		case followingValuesThroughLoops
		/// Finding, for the error of a receive that nothing in its chain fulfills, the types beside the chain that instantiate the
		/// property for themselves (`InstancesBesideChain`): each scope of a tree with such a receive at most twice; each scope of the
		/// production roots’ trees at most twice in all; and each declaration and read of the property’s label once for all its
		/// receives.
		case findingInstancesBesideChains
	}

	/// The step that did the work.
	public let step: Step
	/// The elements it read, wrote or compared.
	public let elementCount: Int

	/// Called with the work of a counted step each time the step runs, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (GenerationWork) -> Void>?

	/// `observer` for the work of a library's module that a run asks which places a later round of a loop leaves `nil`, which
	/// is that module's own work done once more.
	@TaskLocal public static var observerOfAskedModules: TaskLocalFunction<@Sendable (GenerationWork) -> Void>?

	/// What `work` returns, run with no `observer`: work a test's check does, which no run does, so the tests that count a
	/// run's work count none of it. A synchronous scope of a task-local value inlined into an async function aborts a
	/// release build of SafeDI's tests compiled one file at a time with Swift 6.2 on Linux ("freed pointer was not the last
	/// allocation": the scope's task-local push is freed out of order with the async frame's allocations), so an async
	/// function sets no such scope itself; this one is never inlined, and its scope lives in its own synchronous frame.
	@inline(never)
	static func unobserved<Result>(_ work: () throws -> Result) rethrows -> Result {
		try $observer.withValue(nil, operation: work)
	}

	/// Hands `observer`, when set, the work `step` did, when `step` is not `nil`.
	public static func record(_ elementCount: Int, by step: Step?) {
		if let observer, let step {
			observer(GenerationWork(step: step, elementCount: elementCount))
		}
	}

	/// `collection`, which a scope, fill, builder or name of `step` takes: as a plain value, it was built or is scanned for
	/// the taker, so each of its elements counts.
	static func taking<Taken: Collection>(_ collection: Taken, by step: Step?) -> Taken {
		record(collection.count, by: step)
		return collection
	}

	/// The value of `shared`, built once for every taker and counted where it was built, so taking it counts nothing.
	static func taking<Value>(_ shared: Shared<Value>, by _: Step?) -> Value {
		shared.value
	}

	/// `names`, which a builder, name or call of `step` takes: taking it copies none of their names, and each membership test
	/// it is asked then counts as one.
	static func taking(_ names: NamesConsultedInTurn, by step: Step?) -> NamesConsultedInTurn {
		var names = names
		names.step = step
		return names
	}

	/// A collection built once and handed to each scope, fill or builder that takes it, which costs the taker nothing:
	/// its building is counted where it is built.
	struct Shared<Value: Sendable>: Sendable {
		init(_ value: Value) {
			self.value = value
		}

		fileprivate let value: Value
	}
}

/// Names a builder, a name or a call must avoid, held as the sets they are in and asked of each in turn: joining the sets
/// would copy every name of each for every builder, name or call that asks, where the sets grow with a seam's places.
/// Each test asks as many sets as there are calls or paths enclosing the asker, which the code generated there spells too.
///
/// A set handed here shares its storage with the collection it came from, so the holder releases this value before it
/// inserts into that collection: inserting while both hold the storage copies it.
struct NamesConsultedInTurn: Sendable {
	/// Names in `sets`, each asked in turn, apart from `exception`, which the last set does not hold for this asker.
	init(_ sets: [Set<String>], exceptFromTheLast exception: String? = nil) {
		self.sets = sets
		self.exception = exception
	}

	/// Whether any set holds `name`: one membership test of the step that took these names (`GenerationWork.taking(_:by:)`).
	func contains(_ name: String) -> Bool {
		GenerationWork.record(1, by: step)
		return sets.indices.contains { index in
			sets[index].contains(name) && (index != sets.count - 1 || name != exception)
		}
	}

	/// The step whose membership tests these are, once taken.
	fileprivate(set) var step: GenerationWork.Step?

	private let sets: [Set<String>]
	private let exception: String?
}
