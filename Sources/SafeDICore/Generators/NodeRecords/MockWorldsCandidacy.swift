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
/// exist before any root is named: its declaration and promotion, its world's top graph with the per-declaration fold
/// of what a root's tree names read beneath each frontier (`TypeFactsGraph.FrontierRows.TreeNames`), the shared graph,
/// and, once the module's `Sendable` configuration names are folded, those names and the actor fold. A candidate is a
/// root whose `mock()` takes and binds nothing beside its overrides, which is what `MockLowering.mayBeOneCallOfOwnHome(_:of:names:sendableConfigurationTypeNames:)`
/// reads from the root's names; where a test observes the layout, its report compares the two for every root
/// (`MockWorldsLayoutReport.differences`).
enum MockWorldsCandidacy: Equatable, Sendable {
	case candidate
	case laidOut(Reason)

	/// Why a root is laid out from the start, the first that holds in this order.
	enum Reason: String, Sendable {
		/// The root's promotion binds a value (`DependencyTreeGenerator.PromotedMockRoot.allReceived`), or its world's root
		/// receives one from above: a flat parameter of `mock()` or a value the root's level binds, which the home of the
		/// root's type would capture. Laid out in the first round, by ruling, whether or not its type has a home.
		case promotedCapture
		/// `mock()` takes a parameter of the declaration's: a forwarded property or a default-valued argument; or the type
		/// has no dependency and no default-valued argument, so its mock is one call of its construction, never of a home.
		case takesParameter
		/// A dependency instantiated that nothing builds, at a declaration of the world's own or beneath a frontier, which
		/// `mock()` takes as a parameter.
		case uncoveredDependency
		/// A dependency instantiated only if available that nothing fulfills, bound to `nil` outside every `@Sendable`
		/// builder function, which `mock()` takes an override of.
		case unavailableDependency
		/// Some world of the module holds an erased instantiator whose first generic argument is not the forwarded
		/// properties of the type it builds (`UnbuiltMockRoot.holdsErasedInstantiatorForwardingOtherProperties(in:declaredTypeNames:)`),
		/// which only a scan of the root's world built whole places in a world.
		case erasedInstantiatorInModule
		/// The world's own graph holds a hole or a cycle through its root (`MockWorldsSharing.reasonOwnGraphIsBuiltWhole(of:)`).
		case ownGraphBuiltWhole
		/// The table cannot share the world's calls into the shared graph (`MockWorldsSharedGraph.World.builtWholeReason`).
		case callsBuiltWhole
		/// No declaration of the shared graph builds the root's type, so no row is a home of it.
		case typeNotBuiltByShared
		/// The root's type takes the `Sendable` form of configuration.
		case sendableConfiguration
		/// The world's actor fold reads a field of a configuration of the `Sendable` form beneath an actor.
		case readsSendableFieldBeneathActor
	}

	var isCandidate: Bool {
		self == .candidate
	}

	/// The candidacy of the root of `promoted`, a root left unbuilt whose world is `sharedWorld`, from what exists before any
	/// root is named. `typesBuiltByShared` are the types a declaration of the shared graph builds, and
	/// `treeNameLists` the shared graph's runs beneath each declaration, and `scansForErasedInstantiators` whether some world of the module holds an erased instantiator that forwards other
	/// properties.
	static func beforeNames(of promoted: DependencyTreeGenerator.PromotedMockRoot, sharedWorld: MockWorldsSharedGraph.World, treeNameLists: MockWorldsTreeNameLists, typesBuiltByShared: Set<TypeDescription>, scansForErasedInstantiators: Bool) -> Self {
		let instantiable = promoted.instantiable
		let topGraph = sharedWorld.topGraph
		let root = Int(topGraph.rootDeclaration)
		guard promoted.allReceived.isEmpty, topGraph.rootReceives.received.columns(inRow: root).isEmpty, topGraph.rootReceives.onlyIfAvailableUnwrapped.columns(inRow: root).isEmpty else { return .laidOut(.promotedCapture) }
		// A type with no dependencies and no default-valued parameter is one call of its construction, never of a home.
		guard !(instantiable.dependencies.isEmpty && (instantiable.mockInitializer ?? instantiable.initializer)?.arguments.contains(where: \.hasDefaultValue) == false),
		      !instantiable.dependencies.contains(where: { $0.source == .forwarded }),
		      ScopeGenerator.defaultValuedMockParameterArguments(of: instantiable).isEmpty
		else { return .laidOut(.takesParameter) }
		guard MockWorldsSharing.reasonOwnGraphIsBuiltWhole(of: sharedWorld) == nil else { return .laidOut(.ownGraphBuiltWhole) }
		if let reason = ownGraphReason(of: topGraph, treeNameLists: treeNameLists) {
			return .laidOut(reason)
		}
		guard sharedWorld.builtWholeReason == nil else { return .laidOut(.callsBuiltWhole) }
		guard typesBuiltByShared.contains(instantiable.concreteInstantiable) else { return .laidOut(.typeNotBuiltByShared) }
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
	private static func ownGraphReason(of topGraph: TypeFactsGraph, treeNameLists: MockWorldsTreeNameLists) -> Reason? {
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
				// The shared graph's runs beneath the frontier, which leave out every pointer to an empty run.
				if let shared = beneath.sharedDeclaration {
					if treeNameLists.leavesUncoveredDependency(beneath: shared) {
						reason = .uncoveredDependency
					} else if isReachedOutside[Int(declaration)], treeNameLists.bindsPropertyToNil(beneath: shared) {
						reason = .unavailableDependency
					}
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

/// The module's candidacies before any root is named (`MockWorldsCandidacy.beforeNames(of:sharedWorld:typesBuiltByShared:scansForErasedInstantiators:)`),
/// where the module shares its mock worlds and writes homes: the graphs, the types the shared graph builds, and each
/// world's index by mocked type, held for as long as `generateMockCode` names its roots.
struct MockWorldsCandidacies {
	/// `nil` where the module shares no mock worlds, or every world is laid out (`MockWorldsLayoutObservation.laysOutEveryWorld`),
	/// or no mock calls its type's home (`MockBuilderHomesObservation.writesHomes`).
	init?(graphs: MockWorldsGraph?, scansForErasedInstantiators: Bool) {
		guard let graphs, MockBuilderHomesObservation.writesHomes, !MockWorldsLayoutObservation.laysOutEveryWorld else { return nil }
		self.graphs = graphs
		self.scansForErasedInstantiators = scansForErasedInstantiators
		let sharedGraph = graphs.shared.graph
		typesBuiltByShared = Set((0..<Int32(sharedGraph.declarationCount)).map { sharedGraph.scope(of: $0).instantiable.concreteInstantiable })
		var indexByMockedType = [TypeDescription: Int]()
		for (index, world) in graphs.worlds.enumerated() {
			indexByMockedType[world.mockedType] = index
		}
		self.indexByMockedType = indexByMockedType
	}

	/// The candidacy of the root `promoted` holds, a root left unbuilt, from what exists before any root is named; `nil` for
	/// a root with no world among the graphs'.
	func beforeNames(of promoted: DependencyTreeGenerator.PromotedMockRoot) -> MockWorldsCandidacy? {
		indexByMockedType[promoted.instantiable.concreteInstantiable].map { index in
			MockWorldsCandidacy.beforeNames(of: promoted, sharedWorld: graphs.standInWorld(ofWorld: index), treeNameLists: graphs.shared.treeNameLists, typesBuiltByShared: typesBuiltByShared, scansForErasedInstantiators: scansForErasedInstantiators)
		}
	}

	private let graphs: MockWorldsGraph
	private let scansForErasedInstantiators: Bool
	private let typesBuiltByShared: Set<TypeDescription>
	private let indexByMockedType: [TypeDescription: Int]
}

extension MockWorldsTreeNameLists {
	/// Whether `declaration`, a declaration of the shared graph, or one beneath it leaves a dependency uncovered: its run
	/// holds an entry of its own or a pointer, since a pointer to an empty run is left out (`MockWorldsUncoveredRuns`).
	func leavesUncoveredDependency(beneath declaration: DeclarationID) -> Bool {
		!uncoveredRuns.own(of: declaration).isEmpty || !uncoveredRuns.uncoveredNext(from: declaration, inDeclarationOrder: false).isEmpty
	}

	/// Whether `declaration`, a declaration of the shared graph, or one beneath it binds a property to `nil` outside every
	/// `@Sendable` builder function: a reader goes on only to a declaration that binds one or leads on to two or more
	/// (`MockWorldsUnavailableRuns`).
	func bindsPropertyToNil(beneath declaration: DeclarationID) -> Bool {
		!unavailableRuns.own(of: declaration).isEmpty || !unavailableRuns.next(from: declaration).isEmpty
	}
}
