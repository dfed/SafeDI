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

/// Whether a mock root left unbuilt may take no rows of the mock worlds' shared graph where its type has a home of its
/// own (`MockWorldsSharing.worldsLaidOut(startingFrom:isCandidate:state:adding:ownHomes:)`), decided from facts that
/// exist before any world is added to the shared graph: the root's declaration and promotion, and the declaration of its
/// type in the rows graph, the shared graph with no seed (`MockWorldsCandidacies.rowsDeclaration(of:)`), with that
/// declaration's receives, reads and the per-declaration fold of what a root's tree names read beneath it
/// (`TypeFactsGraph.FrontierRows.TreeNames`); and, once the module's `Sendable` configuration names are folded, those
/// names and the actor fold. No world's top graph is read. A candidate is a root whose `mock()` takes and binds nothing
/// beside its overrides, which is what `MockLowering.mayBeOneCallOfOwnHome(_:of:names:sendableConfigurationTypeNames:)`
/// reads from the root's names; where a test observes the layout, its report compares the two for every root, and the
/// rows graph's candidacy with the one its world's top graph gives (`MockWorldsLayoutReport.differences`).
enum MockWorldsCandidacy: Equatable, Sendable {
	case candidate
	case laidOut(Reason)

	/// Why a root is laid out from the start, the first that holds in this order.
	enum Reason: String, Sendable {
		/// The root's promotion binds a value (`DependencyTreeGenerator.PromotedMockRoot.allReceived`), or its tree receives
		/// one from above: a flat parameter of `mock()` or a value the root's level binds, which the home of the root's type
		/// would capture. Laid out in the first round, by ruling, whether or not its type has a home.
		case promotedCapture
		/// `mock()` takes a parameter of the declaration's: a forwarded property or a default-valued argument; or the type
		/// has no dependency and no default-valued argument, so its mock is one call of its construction, never of a home.
		case takesParameter
		/// A dependency instantiated that nothing builds, at the root or beneath it, which `mock()` takes as a parameter.
		case uncoveredDependency
		/// A dependency instantiated only if available that nothing fulfills, bound to `nil` outside every `@Sendable`
		/// builder function, which `mock()` takes an override of.
		case unavailableDependency
		/// Some world of the module holds an erased instantiator whose first generic argument is not the forwarded
		/// properties of the type it builds (`UnbuiltMockRoot.holdsErasedInstantiatorForwardingOtherProperties(in:declaredTypeNames:)`),
		/// which only a scan of the root's world built whole places in a world.
		case erasedInstantiatorInModule
		/// The world's own graph holds a hole or a cycle through its root (`MockWorldsSharing.reasonOwnGraphIsBuiltWhole(of:)`).
		/// Only the top graph's candidacy, the oracle's, gives it: the rows graph holds a declaration of no type a world's
		/// hole or cycle reaches (`MockWorldsTable`), so such a root is `typeNotBuiltByShared` there.
		case ownGraphBuiltWhole
		/// The table cannot share the world's calls into the shared graph (`MockWorldsSharedGraph.World.builtWholeReason`).
		/// Only the top graph's candidacy, the oracle's, gives it: it is a fact of the world's calls into the seeded shared
		/// graph, which a world left out never makes. The rows graph's candidacy asks `seedKeyUntold` in its place, and a
		/// candidate whose world's calls are built whole is laid out where its world is added, if it is.
		case callsBuiltWhole
		/// No declaration of the rows graph builds the root's type, so no row is a home of it.
		case typeNotBuiltByShared
		/// The rows graph builds the root's type, but with other children than the root's, so it holds no declaration whose
		/// facts are the root's: a fact the rows graph lacks, counted (`GenerationWork.Step.refusingMockWorldCandidatesForWantOfFact`).
		case rootsDeclarationNotShared
		/// The root's declaration in the rows graph reads from above, so which of its variants the root's own reads would seed
		/// cannot be told from the declaration and its promotion alone: a fact the rows graph lacks, counted
		/// (`GenerationWork.Step.refusingMockWorldCandidatesForWantOfFact`).
		case seedKeyUntold
		/// The root's type takes the `Sendable` form of configuration.
		case sendableConfiguration
		/// The world's actor fold reads a field of a configuration of the `Sendable` form beneath an actor.
		case readsSendableFieldBeneathActor

		/// Whether the rows graph lays the root out for want of a fact a top graph holds, which the oracle allows where the
		/// top graph's candidacy says candidate.
		var isWantOfFact: Bool {
			switch self {
			case .typeNotBuiltByShared, .rootsDeclarationNotShared, .seedKeyUntold:
				true
			case .promotedCapture, .takesParameter, .uncoveredDependency, .unavailableDependency, .erasedInstantiatorInModule, .ownGraphBuiltWhole, .callsBuiltWhole, .sendableConfiguration, .readsSendableFieldBeneathActor:
				false
			}
		}
	}

	var isCandidate: Bool {
		self == .candidate
	}

	/// Whether the root is laid out for want of a fact (`Reason.isWantOfFact`).
	var isWantOfFact: Bool {
		switch self {
		case .candidate:
			false
		case let .laidOut(reason):
			reason.isWantOfFact
		}
	}

	/// The candidacy of the root of `promoted`, a root left unbuilt, from its declaration and promotion and `rows`, its
	/// type's declaration in the rows graph (`MockWorldsCandidacies.rowsDeclaration(of:)`). `scansForErasedInstantiators`
	/// says whether some world of the module holds an erased instantiator that forwards other properties.
	static func beforeNames(of promoted: DependencyTreeGenerator.PromotedMockRoot, rows: MockWorldsCandidacies.RowsDeclaration, scansForErasedInstantiators: Bool) -> Self {
		guard promoted.allReceived.isEmpty else { return .laidOut(.promotedCapture) }
		guard !MockLowering.mockTakesParameterOfDeclaration(promoted.instantiable) else { return .laidOut(.takesParameter) }
		let declaration: DeclarationID
		let graph: TypeFactsGraph
		switch rows {
		case .typeNotBuilt:
			return .laidOut(.typeNotBuiltByShared)
		case .otherChildren:
			return .laidOut(.rootsDeclarationNotShared)
		case let .declaration(found, in: rowsGraph, treeNames: treeNames):
			// What a root's tree names read beneath the declaration, its own uncovered dependencies included.
			guard treeNames.uncoveredDependencies.isEmpty else { return .laidOut(.uncoveredDependency) }
			guard treeNames.unavailablePropertiesOutsideSendableFunctions.isEmpty else { return .laidOut(.unavailableDependency) }
			declaration = found
			graph = rowsGraph
		}
		let row = Int(declaration)
		// The declaration's subtree receives nothing from above, as the root's binds or takes nothing.
		guard graph.receives.received.columns(inRow: row).isEmpty, graph.receives.onlyIfAvailableUnwrapped.columns(inRow: row).isEmpty else { return .laidOut(.promotedCapture) }
		// The seed key's reads (`TypeFactsGraph.seed(of:)`) are the declaration's reads from above. Its read of the nearest
		// declaration of its own label, which a declaration built as a property makes, keys its variants by what a caller
		// holds under that label, but no receive beneath reads it (above), so the variants it tells apart build alike: where
		// they are two rows, the type has no home and the loop lays the root out. Any other read is answered by what is
		// above, which only seeding tells.
		let ownLabel = graph.property(of: declaration)?.label
		let readsOnlyOwnLabel = (Int(graph.readOffsets[row])..<Int(graph.readOffsets[row + 1])).allSatisfy { position in
			let read = graph.readTable[Int(graph.readColumn[position])]
			return read.channel == .value && graph.labelTexts[Int(read.label)] == ownLabel
		}
		guard readsOnlyOwnLabel else { return .laidOut(.seedKeyUntold) }
		guard !scansForErasedInstantiators else { return .laidOut(.erasedInstantiatorInModule) }
		return .candidate
	}

	/// The candidacy the root of `promoted` had from its world's top graph, `sharedWorld`'s, before the rows graph decided
	/// it: the oracle's, which only a test that observes the layout computes (`MockWorldsSharing.CandidacyOracle`).
	/// `typesBuiltByShared` are the types a declaration of the shared graph builds.
	static func fromTopGraph(of promoted: DependencyTreeGenerator.PromotedMockRoot, sharedWorld: MockWorldsSharedGraph.World, typesBuiltByShared: Set<TypeDescription>, scansForErasedInstantiators: Bool) -> Self {
		let topGraph = sharedWorld.topGraph
		let root = Int(topGraph.rootDeclaration)
		guard promoted.allReceived.isEmpty, topGraph.rootReceives.received.columns(inRow: root).isEmpty, topGraph.rootReceives.onlyIfAvailableUnwrapped.columns(inRow: root).isEmpty else { return .laidOut(.promotedCapture) }
		guard !MockLowering.mockTakesParameterOfDeclaration(promoted.instantiable) else { return .laidOut(.takesParameter) }
		guard MockWorldsSharing.reasonOwnGraphIsBuiltWhole(of: sharedWorld) == nil else { return .laidOut(.ownGraphBuiltWhole) }
		if let reason = ownGraphReason(of: topGraph) {
			return .laidOut(reason)
		}
		guard sharedWorld.builtWholeReason == nil else { return .laidOut(.callsBuiltWhole) }
		guard typesBuiltByShared.contains(promoted.instantiable.concreteInstantiable) else { return .laidOut(.typeNotBuiltByShared) }
		guard !scansForErasedInstantiators else { return .laidOut(.erasedInstantiatorInModule) }
		return .candidate
	}

	/// The candidacy once the module's `Sendable` configuration names are folded: a candidate before them stays one unless
	/// its type takes the `Sendable` form or the actor fold of its world, rooted at `worldRoot`, reads such a field beneath an
	/// actor.
	func afterSendableConfigurations(of instantiable: Instantiable, worldRoot: ConstructionScope, sendableConfigurationTypeNames: Set<String>, actorScan: TypeFactsActorFold) -> Self {
		guard isCandidate else { return self }
		guard !sendableConfigurationTypeNames.contains(instantiable.concreteInstantiable.asSource) else { return .laidOut(.sendableConfiguration) }
		guard !actorScan.readsSendableFieldBeneathActor(ofWorldRootedAt: worldRoot) else { return .laidOut(.readsSendableFieldBeneathActor) }
		return self
	}

	/// Why the world's own graph, `topGraph`, makes its root's `mock()` take or bind something beside its overrides, or
	/// `nil`: each declaration of its own once, each frontier's fold once. A root left unbuilt holds no call, place, twin
	/// or `@Sendable` child on a cycle of its own graph, which its names refuse (`MockTreeNamesFromWorld`), so the
	/// predicate reads none of them while the names decide which roots are left unbuilt.
	private static func ownGraphReason(of topGraph: TypeFactsGraph) -> Reason? {
		let declarationCount = topGraph.declarationCount
		// Whether each declaration is reached from the root outside every `@Sendable` builder function.
		let root = topGraph.rootDeclaration
		var isReachedOutside = [Bool](repeating: false, count: declarationCount)
		isReachedOutside[Int(root)] = true
		var pending = [root]
		while let declaration = pending.popLast() {
			for edge in topGraph.edgeFacts(from: declaration) where !isReachedOutside[Int(edge.child)] && topGraph.property(of: edge.child)?.propertyType.isSendable != true {
				isReachedOutside[Int(edge.child)] = true
				pending.append(edge.child)
			}
		}
		var reason: Reason?
		for declaration in 0..<Int32(declarationCount) where reason != .uncoveredDependency {
			if let beneath = topGraph.frontierTreeNames(of: declaration) {
				if !beneath.uncoveredDependencies.isEmpty {
					reason = .uncoveredDependency
				} else if isReachedOutside[Int(declaration)], !beneath.unavailablePropertiesOutsideSendableFunctions.isEmpty {
					reason = .unavailableDependency
				}
			} else {
				let scope = topGraph.scope(of: declaration)
				if !scope.instantiatedDependenciesNotGenerated.isEmpty {
					reason = .uncoveredDependency
				} else if declaration != root, scope.isUnavailableDependency, topGraph.parents(of: Int(declaration)).contains(where: { isReachedOutside[Int($0.parent)] }) {
					reason = .unavailableDependency
				}
			}
		}
		return reason
	}
}

/// The module's candidacies before any root is named (`MockWorldsCandidacy.beforeNames(of:rows:scansForErasedInstantiators:)`),
/// where the module shares its mock worlds and writes homes: the rows graph (the shared graph with no seed), each of its
/// declarations by the type it builds, the fold of what a root's tree names read beneath each of them, and each world's
/// root by mocked type, held for as long as `generateMockCode` names its roots. It reads no world's top graph.
struct MockWorldsCandidacies {
	/// `nil` where the module shares no mock worlds, or every world is laid out (`MockWorldsLayoutObservation.laysOutEveryWorld`),
	/// or no mock calls its type's home (`MockBuilderHomesObservation.writesHomes`).
	init?(graphs: MockWorldsGraph?, scansForErasedInstantiators: Bool) {
		guard let graphs, MockBuilderHomesObservation.writesHomes, !MockWorldsLayoutObservation.laysOutEveryWorld else { return nil }
		self.graphs = graphs
		self.scansForErasedInstantiators = scansForErasedInstantiators
		// The shared graph's declarations and edges are those of the rows graph whatever worlds a round seeded it with.
		let rows = graphs.shared.graph
		self.rows = rows
		var declarationsByType = [TypeDescription: [DeclarationID]]()
		for declaration in 0..<Int32(rows.declarationCount) where rows.property(of: declaration) != nil && rows.kind(of: declaration) != .alias {
			declarationsByType[rows.scope(of: declaration).instantiable.concreteInstantiable, default: []].append(declaration)
		}
		self.declarationsByType = declarationsByType
		// One pass over the rows graph, which the shared graph's build makes too and keeps only until its worlds are added.
		var treeNamesDeclarationVisits = 0
		treeNamesBeneath = MockTreeNamesFromWorld.treeNamesBeneath(eachDeclarationOf: rows, declarationVisits: &treeNamesDeclarationVisits).treeNames
		GenerationWork.record(treeNamesDeclarationVisits, by: .foldingRowsGraphForCandidacy)
		var indexByMockedType = [TypeDescription: Int]()
		for (index, world) in graphs.worlds.enumerated() {
			indexByMockedType[world.mockedType] = index
		}
		self.indexByMockedType = indexByMockedType
	}

	/// The declaration of a root's type in the rows graph whose facts are the root's, or why there is none.
	enum RowsDeclaration {
		/// No declaration of the rows graph builds the type.
		case typeNotBuilt
		/// Declarations of the rows graph build the type, each with other children than the root's.
		case otherChildren
		/// The first declaration, in the rows graph's order, that builds the type with the root's children, with what a
		/// root's tree names read beneath it.
		case declaration(DeclarationID, in: TypeFactsGraph, treeNames: TypeFactsGraph.FrontierRows.TreeNames)
	}

	/// The declaration of the rows graph whose facts are those of the root `promoted` holds: one that builds its type with
	/// the root's children, as the table records each declaration's (`MockWorldsTable.edges(of:)`), read before any world's
	/// top graph exists. A mock root's own declaration is never shared, but a declaration of its type built as a property
	/// that leads to the same declarations has the root's subtree. `nil` for a root with no world among the graphs'.
	func rowsDeclaration(of promoted: DependencyTreeGenerator.PromotedMockRoot) -> RowsDeclaration? {
		guard let index = indexByMockedType[promoted.instantiable.concreteInstantiable] else { return nil }
		guard let declarations = declarationsByType[promoted.instantiable.concreteInstantiable] else { return .typeNotBuilt }
		let table = graphs.table
		let rootChildren = table.edges(of: table.rootDeclaration(ofWorld: index))
		for declaration in declarations {
			if let id = table.declarationID(of: rows.graph.nodes[Int(declaration)]), table.edges(of: id).elementsEqual(rootChildren) {
				return .declaration(declaration, in: rows, treeNames: treeNamesBeneath[Int(declaration)])
			}
		}
		return .otherChildren
	}

	/// The candidacy of the root `promoted` holds, a root left unbuilt, from what exists before any root is named; `nil` for
	/// a root with no world among the graphs'.
	func beforeNames(of promoted: DependencyTreeGenerator.PromotedMockRoot) -> MockWorldsCandidacy? {
		rowsDeclaration(of: promoted).map { MockWorldsCandidacy.beforeNames(of: promoted, rows: $0, scansForErasedInstantiators: scansForErasedInstantiators) }
	}

	/// The candidacy the root of `promoted` had from its world's top graph (`MockWorldsCandidacy.fromTopGraph(of:sharedWorld:typesBuiltByShared:scansForErasedInstantiators:)`),
	/// which only the layout's oracle reads, outside counted work; `nil` for a root with no world among the graphs'.
	/// `builtWholeReasons` are why each world would be built whole for its calls (`MockWorldsSharedGraph.builtWholeReasonsSeedingEveryWorld()`).
	func fromTopGraph(of promoted: DependencyTreeGenerator.PromotedMockRoot, builtWholeReasons: [MockWorldSharingReport.BuiltWholeReason?]) -> MockWorldsCandidacy? {
		indexByMockedType[promoted.instantiable.concreteInstantiable].map { index in
			GenerationWork.$observer.withValue(nil) {
				MockWorldsCandidacy.fromTopGraph(of: promoted, sharedWorld: graphs.standInWorld(ofWorld: index, builtWholeReasons: builtWholeReasons), typesBuiltByShared: Set(declarationsByType.keys), scansForErasedInstantiators: scansForErasedInstantiators)
			}
		}
	}

	/// The rows graph: the shared graph, whose declarations and edges no round changes.
	let rows: TypeFactsGraph
	private let graphs: MockWorldsGraph
	private let scansForErasedInstantiators: Bool
	private let declarationsByType: [TypeDescription: [DeclarationID]]
	private let treeNamesBeneath: [TypeFactsGraph.FrontierRows.TreeNames]
	private let indexByMockedType: [TypeDescription: Int]
}
