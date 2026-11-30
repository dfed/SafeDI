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

/// The names `mock()`'s parameters are chosen from (`ScopeGenerator.treeNames(of:readsFills:)`, read without fills), read
/// from the per-type world of a mock root (`TypeFactsGraph`) rather than from its generator tree: each declaration is
/// visited at most once per inside-`@Sendable` state, never once per path. Only a test compares it with the tree's names
/// (`MockTreeNamesObservation`); `mock()` still reads the tree's.
///
/// The world's sibling order (`TypeFactsEdge.buildPosition`) is the order the tree generates each declaration's children
/// in. The tree is the world unfolded along its built edges from the root, each path cut where it would repeat a
/// declaration on it: a node whose declaration is an ancestor's closes a cycle (`isPropertyCycle`), refers to that
/// ancestor's builder function, and builds nothing. So every path of the tree is a path of the world that repeats no
/// declaration, and every such path is a path of the tree. A declaration whose cycle identity another shares (`twins`)
/// is refused: the tree closes on it where the world holds no edge back. Field by field:
/// - Which declarations the tree builds: those the root reaches, since the shortest path to one repeats nothing.
///   `builderFunctionNames` and `namesDeclaredInBuilderFunctions` are what the built declarations and the closers
///   declare, and a closer repeats a built declaration, so each is one visit per reached declaration. Beneath a frontier of
///   a top graph, a root that does not generate its dependency tree takes only the names it can ask about
///   (`MockWorldsTreeNameLists.canBeAsked(_:)`), so its sets answer every question its lowering asks of them as the tree's
///   do, but hold fewer names.
/// - "First met in a walk of the tree in generation order" (the uncovered dependencies, and the `nil`-bound ones outside
///   every `@Sendable` function) is the order a depth-first walk in generation order with a visited set first visits each
///   declaration: the tree's walk meets a declaration again either as a closer, which the walk skips as visited, or
///   beneath a declaration already visited, whose subtree's first meetings are behind it.
/// - Inside a `@Sendable` builder function: a walk of (declaration, inside-`@Sendable`) states gives the states some
///   path of the world reaches. Where no `Sendable` wrapper is on a cycle, a path that reaches a state reaches it
///   without repeating a declaration (cutting a repeated stretch removes no `Sendable` edge, which would be on a cycle),
///   and a builder function is `@Sendable` exactly where its wrapper is (a closer can make one `@Sendable` only from
///   inside a `@Sendable` function on its cycle). A `Sendable` wrapper on a cycle is refused (`sendableCycle`).
/// - Hidden by a builder function around its creator: whether a path from the root through a declaration of the label
///   to the creator repeats nothing. Through a declaration on no cycle every path does, so a fold over the components
///   in topological order hands each such declaration's labels to every declaration it reaches. Through one on a
///   cycle the world bounds it: from above, the declaration reaches the creator without passing a declaration that
///   dominates it (every path from the root to it passes those); from below, a path shown to repeat nothing (the walk's
///   first path to the declaration, then any path on from it that avoids that path; or the path on to the creator, and a
///   path from the root to the declaration that avoids it). The bounds differing is refused (`hiddenOnCycle`).
/// - The types that create a dependency, in the order of their creators' paths sorted by declaration index, then
///   generation index, are the order a depth-first walk in that order with a visited set first visits each creator, by
///   the argument for first meetings.
///
/// Each walk visits a declaration a bounded number of times, but the bounds for a declaration on a cycle, which walk
/// the declarations once for each declaration of an uncovered label on a cycle and each creator it reaches.
///
/// It refuses a root it cannot answer exactly (`Refusal`).
enum MockTreeNamesFromWorld {
	/// Why the world of a mock root cannot answer its tree's names exactly.
	enum Refusal: String, Sendable {
		/// A public mock's root, which keeps its tree for its plan and its body, so that no generation path reads its world's
		/// names yet; the tree names comparison answers it (`answerWithInputs(of:world:spelledAs:declarationVisits:)`). A public mock that
		/// builds a hole is refused as `callOrPlace`.
		case publicMockRoot
		/// A call of a seam, a call of another module's public mock that passes a builder up, a hole's site, or a fill whose
		/// tree holds a call, a place or a fill of its own: the places and passed-up builders the tree reads from its
		/// generator, which the world does not hold. A call of another module's public mock that fills every builder it
		/// takes, each fill's tree building only types, is answered (`filledFamilies`).
		case callOrPlace
		/// A declaration whose cycle identity another declaration of the world shares (a value and a lazy wrapper of one
		/// label and type): the tree closes a cycle on the other declaration, which the world holds no edge to.
		case twin
		/// A `Sendable` wrapper on a cycle: a cycle-closing node beneath it makes the builder functions it refers to
		/// `@Sendable` on some paths and not on others (`ScopeGenerator.buildsInSendableFunction`).
		case sendableCycle
		/// An uncovered dependency that a declaration on a cycle may hide: whether a path of the tree runs from the root
		/// through that declaration to the dependency's creator without repeating a declaration, which the world bounds
		/// from below and above and the two bounds differ.
		case hiddenOnCycle
	}

	/// The world's answer for one mock root: its tree's names, or why it refuses.
	enum Answer {
		case names(ScopeGenerator.TreeNames)
		case refused(Refusal)
	}

	/// The world's answer for one mock root with the inputs of its signature (`rootInputs(ofWorld:spelledAs:)`), or why it
	/// refuses.
	enum AnswerWithInputs {
		case answered(names: ScopeGenerator.TreeNames, inputs: MockRootParameterInputs, childrenInBuildOrder: [Property])
		case refused(Refusal)
	}

	/// The names of `instantiable`'s tree and its signature's inputs, read from `world`, its received properties spelled as
	/// the root binds them (`received`), for the comparison only (`MockTreeNamesObservation`), which answers a public mock.
	static func answerWithInputs(of instantiable: Instantiable, world: TypeFactsGraph, spelledAs received: Set<Property>, declarationVisits: inout Int) -> AnswerWithInputs {
		var noNameListReader: MockWorldsTreeNameListReader?
		switch treeNames(of: instantiable, world: world, declarationVisits: &declarationVisits, nameListReader: &noNameListReader, answersPublicMockRoot: true) {
		case let .names(names):
			let inputs = rootInputs(ofWorld: world, spelledAs: received)
			return .answered(names: names, inputs: inputs.inputs, childrenInBuildOrder: inputs.childrenInBuildOrder)
		case let .refused(refusal):
			return .refused(refusal)
		}
	}

	/// The children a declaration's type builds, in generation order: those that build a type, each property once, and
	/// those instantiated only if available that nothing fulfills, which bind `nil`.
	private struct Children {
		/// Each built child's declaration, its property, and its position among its parent's children: its declaration
		/// index in the parent's dependencies (`Int.max` for one the mock promotes), then its generation index.
		var built = [(declaration: DeclarationID, property: Property, declarationIndex: Int, generationIndex: Int32)]()
		var unavailable = [Property]()
		/// The labels of every child property, built or bound to `nil`.
		var labels = Set<String>()
	}

	/// The children `declaration`, whose type declares `dependencies`, builds in `world`, as the tree generates them.
	private static func children(of declaration: DeclarationID, declaredBy dependencies: [Dependency], in world: TypeFactsGraph) -> Children {
		var candidates = [(declaration: DeclarationID, property: Property, generationIndex: Int32, isUnavailable: Bool)]()
		// A fill is no child of the call that passes it: the call is a leaf of the tree's names, and its fills' trees are
		// read apart (`readsLabelsDeclaredInFills(of:)`).
		for edge in world.edgeFacts(from: declaration) where !edge.isFill {
			guard world.kind(of: edge.child) != .alias, let property = world.property(of: edge.child) else { continue }
			candidates.append((edge.child, property, edge.buildPosition, world.scope(of: edge.child).isUnavailableDependency))
		}
		candidates.sort { $0.generationIndex < $1.generationIndex }
		var result = Children()
		var listed = Set<Property>()
		// A child that lists a property a sibling before it lists is never built (`orderedPropertiesToGenerate`).
		for candidate in candidates where listed.insert(candidate.property).inserted {
			result.labels.insert(candidate.property.label)
			if candidate.isUnavailable {
				result.unavailable.append(candidate.property)
			} else {
				result.built.append((
					declaration: candidate.declaration,
					property: candidate.property,
					declarationIndex: dependencies.firstIndex { $0.property.label == candidate.property.label } ?? Int.max,
					generationIndex: candidate.generationIndex,
				))
			}
		}
		return result
	}

	/// The names of `instantiable`'s mock's tree, read from `world`, the mock root's world
	/// (`TypeFactsGraph(root:forMockGeneration:)`), which holds no frontier.
	/// - Parameters:
	///   - declarationVisits: Incremented once for each declaration a walk visits, which a test reads to show the work
	///     grows with the world rather than with the tree's paths.
	static func treeNames(of instantiable: Instantiable, world: TypeFactsGraph, declarationVisits: inout Int) -> Answer {
		var noNameListReader: MockWorldsTreeNameListReader?
		return treeNames(of: instantiable, world: world, declarationVisits: &declarationVisits, nameListReader: &noNameListReader)
	}

	/// The same, read from `world`, a mock root's world or its world's top graph, whose frontiers' builder function names
	/// and declared labels `nameListReader` reads beneath each frontier from the mock worlds' shared graph
	/// (`MockWorldsTreeNameListReader`), starting the root's reads; `nil` for a world with no frontier.
	/// - Parameter answersPublicMockRoot: Whether a public mock's root is answered rather than refused: only the tree names
	///   comparison reads one (`MockTreeNamesObservation`), since a public mock keeps its tree for its plan and its body.
	static func treeNames(of instantiable: Instantiable, world: TypeFactsGraph, declarationVisits: inout Int, nameListReader: inout MockWorldsTreeNameListReader?, answersPublicMockRoot: Bool = false) -> Answer {
		guard answersPublicMockRoot || instantiable.generateMock != .public else { return .refused(.publicMockRoot) }
		nameListReader?.startRoot()
		let declarationCount = world.declarationCount
		// The visits of each walk, which `declarationVisits` sums and `GenerationWork` counts step by step.
		var reachVisits = 0
		// The declarations of the fills' trees a call that fills every builder passes, read for the labels they declare.
		var fillVisits = 0
		var generationOrderVisits = 0
		var declarationOrderVisits = 0
		var hiddenVisits = 0
		defer {
			declarationVisits += reachVisits + fillVisits + generationOrderVisits + declarationOrderVisits + hiddenVisits
			GenerationWork.record(reachVisits, by: .readingMockTreeNamesReach)
			GenerationWork.record(generationOrderVisits, by: .readingMockTreeNamesInGenerationOrder)
			GenerationWork.record(declarationOrderVisits, by: .readingMockTreeNamesInDeclarationOrder)
			GenerationWork.record(hiddenVisits, by: .readingMockTreeNamesHidden)
		}

		let reach: Reach
		switch Self.reach(of: instantiable, world: world, visits: &reachVisits, fillVisits: &fillVisits) {
		case let .reached(reached):
			reach = reached
		case let .refused(refusal):
			return .refused(refusal)
		}
		let reached = reach.reached
		let namesDeclaredInFills = reach.namesDeclaredInFills
		let built = reach.built
		func dependencies(of declaration: DeclarationID) -> [Dependency] {
			declaration == 0 ? instantiable.dependencies : world.scope(of: declaration).instantiable.dependencies
		}
		func childrenOf(_ declaration: DeclarationID) -> Children {
			reach.children(of: declaration)
		}
		/// The dependencies a declaration's type instantiates that none of its children builds. A frontier of a mock world's
		/// top graph is a leaf there, whose own and whose subtree's are the shared graph's (`frontierTreeNames(of:)`).
		func uncoveredDependencies(of declaration: DeclarationID) -> [Dependency] {
			guard world.frontierTreeNames(of: declaration) == nil else { return [] }
			let labels = childrenOf(declaration).labels
			return dependencies(of: declaration).filter { $0.source.isInstantiated && !labels.contains($0.property.label) }
		}

		// The mocked type's own, in its declaration order, which its root's children and their instances cover.
		let rootChildren = childrenOf(0)
		var builtAtRoot = Set(rootChildren.unavailable)
		for child in rootChildren.built {
			builtAtRoot.insert(child.property)
			if let instanceProperty = child.property.asLazilyInstantiatedInstanceProperty {
				builtAtRoot.insert(instanceProperty)
			}
		}
		let mockedTypeUncoveredDependencies = instantiable.dependencies.filter { $0.source.isInstantiated && !builtAtRoot.contains($0.property) }

		var properties = [Property]()
		var dependencyByProperty = [Property: Dependency]()
		var propertiesInstantiatedInSendableFunction = Set<Property>()
		for dependency in mockedTypeUncoveredDependencies where dependencyByProperty[dependency.property] == nil {
			properties.append(dependency.property)
			dependencyByProperty[dependency.property] = dependency
		}

		// One walk in generation order over (declaration, inside-`@Sendable`) states: the first visit of each state keeps
		// every first meeting of a declaration, and every first meeting outside a `@Sendable` function, in the tree's order.
		var namesDeclaredInBuilderFunctions = Set<String>()
		var builderFunctionNames = Set<String>()
		var unavailableProperties = rootChildren.unavailable
		var visitedOutside = [Bool](repeating: false, count: declarationCount)
		var visitedInside = [Bool](repeating: false, count: declarationCount)
		var labelsUncoveredBeneathFrontiers = Set<String>()
		// The calls that fill builders, in the order the walk first meets each inside and outside a `@Sendable` function.
		var filledCalls = [(call: PublicMockCall, record: ObjectIdentifier, isInsideSendableFunction: Bool)]()
		var visits = rootChildren.built.reversed().map { (declaration: $0.declaration, isInside: $0.property.propertyType.isSendable) }
		while let visit = visits.popLast() {
			let index = Int(visit.declaration)
			if visit.isInside {
				guard !visitedInside[index] else { continue }
				visitedInside[index] = true
			} else {
				guard !visitedOutside[index] else { continue }
				visitedOutside[index] = true
				// One a type built inside a `@Sendable` builder function declares is bound to `nil` there.
				for property in childrenOf(visit.declaration).unavailable where !unavailableProperties.contains(property) {
					unavailableProperties.append(property)
				}
			}
			generationOrderVisits += 1
			if let property = world.property(of: visit.declaration) {
				builderFunctionNames.insert(ScopeGenerator.functionName(toBuildPropertyNamed: property.label))
			}
			if Self.isCallThatFillsEveryBuilder(visit.declaration, in: world), let call = world.scope(of: visit.declaration).publicMockCall {
				filledCalls.append((call, ObjectIdentifier(world.scope(of: visit.declaration).identity), visit.isInside))
			}
			for dependency in dependencies(of: visit.declaration) {
				namesDeclaredInBuilderFunctions.insert(dependency.property.label)
			}
			for dependency in uncoveredDependencies(of: visit.declaration) {
				if dependencyByProperty[dependency.property] == nil {
					properties.append(dependency.property)
					dependencyByProperty[dependency.property] = dependency
				}
				if visit.isInside {
					propertiesInstantiatedInSendableFunction.insert(dependency.property)
				}
			}
			// A frontier answers for its whole subtree, whose walk from the frontier the shared graph made once.
			if let beneath = world.frontierTreeNames(of: visit.declaration) {
				// Its builder function names and declared labels are read once the walk ends: for a type that generates its
				// dependency tree, each declaration beneath the root's frontiers once; for any other, only the labels it can ask
				// about beneath each frontier, which the lists hold by declaration (`MockWorldsTreeNameLists.canBeAsked(_:)`).
				if let sharedDeclaration = beneath.sharedDeclaration {
					if instantiable.generatesDependencyTree {
						nameListReader?.read(beneath: sharedDeclaration)
					} else {
						nameListReader?.readAskedNames(beneath: sharedDeclaration)
					}
				}
				if let sharedDeclaration = beneath.sharedDeclaration {
					// The uncovered dependencies beneath it, read from its runs (`MockWorldsUncoveredRuns`) in the order of first meeting.
					nameListReader?.readUncovered(from: sharedDeclaration) { dependency in
						labelsUncoveredBeneathFrontiers.insert(dependency.property.label)
						if dependencyByProperty[dependency.property] == nil {
							properties.append(dependency.property)
							dependencyByProperty[dependency.property] = dependency
						}
					}
					// Inside a `@Sendable` function where the walk enters the frontier inside one, or where the subtree builds it in one.
					nameListReader?.readInstantiatedInSendableFunction(from: sharedDeclaration, isInside: visit.isInside) { property in
						propertiesInstantiatedInSendableFunction.insert(property)
					}
					// Those bound to `nil` outside every `@Sendable` function, read from the shared tails beneath the frontier.
					if !visit.isInside {
						nameListReader?.readUnavailable(from: sharedDeclaration) { property in
							if !unavailableProperties.contains(property) {
								unavailableProperties.append(property)
							}
						}
					}
				}
			}
			visits.append(contentsOf: childrenOf(visit.declaration).built.reversed().map { child in
				(declaration: child.declaration, isInside: visit.isInside || child.property.propertyType.isSendable)
			})
		}

		if let namesBeneathFrontiers = nameListReader?.namesRead() {
			builderFunctionNames.formUnion(namesBeneathFrontiers.builderFunctionNames)
			namesDeclaredInBuilderFunctions.formUnion(namesBeneathFrontiers.namesDeclaredInBuilderFunctions)
		}

		// Whether a builder function around a creator declares the dependency's label on some path that repeats no
		// declaration. The root's level declares in no builder function. Only the labels of uncovered dependencies are kept.
		var uncoveredLabels = labelsUncoveredBeneathFrontiers
		for declaration in reached where declaration != 0 {
			for dependency in uncoveredDependencies(of: declaration) {
				uncoveredLabels.insert(dependency.property.label)
			}
		}
		var hiddenProperties = Set<Property>()
		if !uncoveredLabels.isEmpty {
			switch hidden(
				in: built,
				uncoveredLabels: uncoveredLabels,
				dependenciesOf: dependencies(of:),
				uncoveredDependenciesOf: uncoveredDependencies(of:),
				hiddenBeneathFrontier: { declaration, labelsHandedDown, meet in
					if let sharedDeclaration = world.frontierTreeNames(of: declaration)?.sharedDeclaration {
						nameListReader?.readHidden(from: sharedDeclaration, labelsHandedDown: labelsHandedDown, meet: meet)
					}
				},
				declarationVisits: &hiddenVisits,
			) {
			case let .some(hidden):
				hiddenProperties = hidden
			case .none:
				return .refused(.hiddenOnCycle)
			}
		}

		// The types that create each dependency: the mocked type, then each creator in the order its first path sorts by
		// declaration index, then generation index, each type once.
		var creatingTypesByProperty = [Property: [TypeDescription]]()
		for dependency in mockedTypeUncoveredDependencies {
			creatingTypesByProperty[dependency.property, default: []].append(instantiable.concreteInstantiable)
		}
		var visitedInDeclarationOrder = [Bool](repeating: false, count: declarationCount)
		func inDeclarationOrder(_ children: [(declaration: DeclarationID, property: Property, declarationIndex: Int, generationIndex: Int32)]) -> [DeclarationID] {
			children.sorted { ($0.declarationIndex, $0.generationIndex) < ($1.declarationIndex, $1.generationIndex) }.map(\.declaration)
		}
		var creators = Array(inDeclarationOrder(rootChildren.built).reversed())
		while let declaration = creators.popLast() {
			guard !visitedInDeclarationOrder[Int(declaration)] else { continue }
			visitedInDeclarationOrder[Int(declaration)] = true
			declarationOrderVisits += 1
			let type = world.scope(of: declaration).instantiable.concreteInstantiable
			for dependency in uncoveredDependencies(of: declaration) where !(creatingTypesByProperty[dependency.property]?.contains(type) ?? false) {
				creatingTypesByProperty[dependency.property, default: []].append(type)
			}
			if let sharedDeclaration = world.frontierTreeNames(of: declaration)?.sharedDeclaration {
				nameListReader?.readCreatingTypes(from: sharedDeclaration) { property, creatingType in
					if !(creatingTypesByProperty[property]?.contains(creatingType) ?? false) {
						creatingTypesByProperty[property, default: []].append(creatingType)
					}
				}
			}
			creators.append(contentsOf: inDeclarationOrder(childrenOf(declaration).built).reversed())
		}

		var uncoveredDependencies = [ScopeGenerator.MockTreeNames.UncoveredDependency]()
		for property in properties {
			guard let dependency = dependencyByProperty[property] else { continue }
			uncoveredDependencies.append(ScopeGenerator.MockTreeNames.UncoveredDependency(
				dependency: dependency,
				isHiddenWhereReferenced: hiddenProperties.contains(property),
				isInstantiatedInSendableFunction: propertiesInstantiatedInSendableFunction.contains(property),
				creatingTypes: creatingTypesByProperty[property] ?? [],
			))
		}
		var names = ScopeGenerator.MockTreeNames(
			rootProperties: rootChildren.built.map(\.property),
			mockedTypeUncoveredDependencies: mockedTypeUncoveredDependencies,
			uncoveredDependencies: uncoveredDependencies,
			namesDeclaredInBuilderFunctions: namesDeclaredInBuilderFunctions,
			builderFunctionNames: builderFunctionNames,
		)
		names.unavailableDependencyProperties = unavailableProperties
		names.rootHoleSiteProperties = rootChildren.unavailable
		if !filledCalls.isEmpty {
			names.namesDeclaredInFills = namesDeclaredInFills
			names.filledFamiliesOfWorld = ScopeGenerator.filledFamilies(ofCallsFillingEveryBuilder: filledCalls)
		}
		return .names(ScopeGenerator.TreeNames(names: names, mockedTypeUncoveredProperties: Set(mockedTypeUncoveredDependencies.map(\.property))))
	}

	/// Whether the world of the internal mock root of `instantiable` answers its tree's reach, read before any name is: the
	/// reach of its built edges from the root (`reach(of:world:visits:)`) meets no call or place, twin, or `Sendable`
	/// wrapper on a cycle, so that the names, read later, refuse the root only for an uncovered dependency a declaration on
	/// a cycle may hide (`Refusal.hiddenOnCycle`) or a received property with no spelling (`Refusal.spelling`), neither of
	/// which a root whose tree instantiates nothing it does not build, and that receives nothing, can meet. The mock
	/// worlds' pre-pass reads it to leave a candidate's naming until its world is laid out (`MockWorldsTopGraphNaming`),
	/// counting the reach in `GenerationWork.Step.readingMockTreeNamesReach`. No candidate is known to meet a refusal
	/// here: the table shares nothing reaching a twin, and a world that calls is built whole; the check keeps a root that
	/// would from being left unnamed.
	static func reachesBeforeNames(of instantiable: Instantiable, world: TypeFactsGraph) -> Bool {
		var reachVisits = 0
		var fillVisits = 0
		defer {
			GenerationWork.record(reachVisits, by: .readingMockTreeNamesReach)
		}
		guard case .reached = reach(of: instantiable, world: world, visits: &reachVisits, fillVisits: &fillVisits) else { return false }
		return true
	}

	/// The declarations the root of a mock's tree reaches along its built edges, each with its children, and the built edges'
	/// graph, whose components are the tree's cycles; a node of it is named by its position.
	private struct Reach {
		let reached: [DeclarationID]
		let childrenByDeclaration: [Children?]
		let built: OrderedGraph<DeclarationID>
		/// The labels the trees of the fills of each call that fills every builder declare (`MockRootNames.namesDeclaredInFills`).
		let namesDeclaredInFills: Set<String>

		func children(of declaration: DeclarationID) -> Children {
			childrenByDeclaration[Int(declaration)] ?? Children()
		}
	}

	/// Whether `declaration` is a call of another module's public mock that fills a builder and passes none up, whose
	/// filled builders `mock()` takes optional builders for (`filledFamilies`).
	private static func isCallThatFillsEveryBuilder(_ declaration: DeclarationID, in world: TypeFactsGraph) -> Bool {
		let scope = world.scope(of: declaration)
		return world.construction(of: declaration) == .publicMockCall
			&& !scope.holeArguments.isEmpty
			&& scope.publicMockCall?.passedUpBuilders.isEmpty == true
			&& scope.holeArguments.allSatisfy { argument in
				switch argument {
				case .fill: true
				case .passUp: false
				}
			}
	}

	/// A reach, or why the world cannot answer it.
	private enum ReachOutcome {
		case reached(Reach)
		case refused(Refusal)
	}

	/// The reach of the root of `instantiable`'s mock's tree in `world`, each reached declaration's children read once, or
	/// what the world cannot answer that the reach meets: a call or a place, a twin, or a `Sendable` wrapper on a cycle.
	/// `visits` counts the declarations reached.
	private static func reach(of instantiable: Instantiable, world: TypeFactsGraph, visits: inout Int, fillVisits: inout Int) -> ReachOutcome {
		let declarationCount = world.declarationCount
		var childrenByDeclaration = [Children?](repeating: nil, count: declarationCount)
		func dependencies(of declaration: DeclarationID) -> [Dependency] {
			declaration == 0 ? instantiable.dependencies : world.scope(of: declaration).instantiable.dependencies
		}
		func isCall(_ construction: TypeFactsConstruction) -> Bool {
			switch construction {
			case .publicMockCall, .seamCall, .fill:
				true
			case .initializer, .handWrittenMock, .constructionFunction:
				false
			}
		}
		/// Whether `declaration` is a call of another module's public mock that fills no builder and passes none up: a leaf
		/// the tree names as it names any node, by the receives its scope declares.
		func isCallThatBindsNothing(_ declaration: DeclarationID) -> Bool {
			let scope = world.scope(of: declaration)
			return world.construction(of: declaration) == .publicMockCall && scope.holeArguments.isEmpty
		}
		func isCallThatFillsEveryBuilder(_ declaration: DeclarationID) -> Bool {
			Self.isCallThatFillsEveryBuilder(declaration, in: world)
		}
		/// The labels the types of the trees of the fills `call` passes declare, each fill's own property's among them, as
		/// the tree reads them (`ScopeGenerator.fillPlaces(insideSendableFunction:)`), or `nil` where a fill's tree holds what
		/// the world's names do not answer: a call, a fill, a hole's site, or a dependency its type instantiates that no
		/// child builds, a place of a builder `mock()` takes. Each declaration of the fills' trees is visited once.
		var isVisitedInFill = [Bool](repeating: false, count: declarationCount)
		var namesDeclaredInFills = Set<String>()
		func readsLabelsDeclaredInFills(of call: DeclarationID) -> Bool {
			// A fill's own declaration is built as a fill; every declaration beneath it is built as its type is.
			var pendingInFills = world.edgeFacts(from: call).filter(\.isFill).map { (declaration: $0.child, isFill: true) }
			while let (declaration, isFill) = pendingInFills.popLast() {
				guard !isVisitedInFill[Int(declaration)] else { continue }
				isVisitedInFill[Int(declaration)] = true
				fillVisits += 1
				guard world.kind(of: declaration) != .hole, isFill ? world.construction(of: declaration) == .fill : !isCall(world.construction(of: declaration)) else { return false }
				if let property = world.property(of: declaration) {
					namesDeclaredInFills.insert(property.label)
				}
				var builtLabels = Set<String>()
				for edge in world.edgeFacts(from: declaration) {
					guard !edge.isFill else { return false }
					if let property = world.property(of: edge.child) {
						builtLabels.insert(property.label)
					}
					pendingInFills.append((edge.child, false))
				}
				for dependency in world.scope(of: declaration).instantiable.dependencies {
					namesDeclaredInFills.insert(dependency.property.label)
					guard !dependency.source.isInstantiated || builtLabels.contains(dependency.property.label) else { return false }
				}
			}
			return true
		}
		var reached = [DeclarationID]()
		var isReached = [Bool](repeating: false, count: declarationCount)
		var pending: [DeclarationID] = [0]
		isReached[0] = true
		while let declaration = pending.popLast() {
			visits += 1
			reached.append(declaration)
			if declaration != 0, isCallThatFillsEveryBuilder(declaration) {
				guard readsLabelsDeclaredInFills(of: declaration) else { return .refused(.callOrPlace) }
			} else {
				for edge in world.edgeFacts(from: declaration) {
					guard !edge.isFill, world.kind(of: edge.child) != .hole, !isCall(world.construction(of: edge.child)) || isCallThatBindsNothing(edge.child) || isCallThatFillsEveryBuilder(edge.child) else { return .refused(.callOrPlace) }
				}
			}
			let declarationChildren = children(of: declaration, declaredBy: dependencies(of: declaration), in: world)
			childrenByDeclaration[Int(declaration)] = declarationChildren
			for child in declarationChildren.built where !isReached[Int(child.declaration)] {
				// A mock world's top graph holds both twins of every pair its world holds: the mock worlds' table shares no twin of
				// the union of the worlds, nor anything that reaches one (`MockWorldsTable`), so no twin is beneath a frontier.
				guard world.twins[Int(child.declaration)] < 0 else { return .refused(.twin) }
				isReached[Int(child.declaration)] = true
				pending.append(child.declaration)
			}
		}
		let built = OrderedGraph<DeclarationID>(root: 0) { (childrenByDeclaration[Int($0)] ?? Children()).built.map(\.declaration) }
		for node in built.nodes.indices {
			for (target, child) in zip(built.edges(from: node), (childrenByDeclaration[Int(built.nodes[node])] ?? Children()).built) where child.property.propertyType.isSendable {
				guard built.componentByNode[Int(target)] != built.componentByNode[node] else { return .refused(.sendableCycle) }
			}
		}
		return .reached(Reach(reached: reached, childrenByDeclaration: childrenByDeclaration, built: built, namesDeclaredInFills: namesDeclaredInFills))
	}

	/// The uncovered dependencies a builder function around their creators hides, over `built`, the world's built edges:
	/// exact where the labels are declared on no cycle, and `nil` where a declaration on a cycle hides one on some
	/// bound of the paths that repeat no declaration and not on the other. `hiddenBeneathFrontier` hands what a frontier of
	/// a mock world's top graph leaves uncovered in its subtree that the subtree hides or that a label handed down to the
	/// frontier names (`MockWorldsUncoveredRunsReader.readHidden(from:labelsHandedDown:meet:)`): the table shares nothing on or beneath a cycle (`MockWorldsTable`), so no
	/// declaration on a cycle reaches a frontier.
	private static func hidden(
		in built: OrderedGraph<DeclarationID>,
		uncoveredLabels: Set<String>,
		dependenciesOf: (DeclarationID) -> [Dependency],
		uncoveredDependenciesOf: (DeclarationID) -> [Dependency],
		hiddenBeneathFrontier: (DeclarationID, Set<String>, (Property) -> Void) -> Void,
		declarationVisits: inout Int,
	) -> Set<Property>? {
		let nodeCount = built.nodes.count
		/// The labels of uncovered dependencies the node's type declares, which hide a parameter beneath it.
		func declaredLabels(of node: Int) -> Set<String> {
			let uncovered = Set(uncoveredDependenciesOf(built.nodes[node]).map(\.property.label))
			return Set(dependenciesOf(built.nodes[node]).lazy.map(\.property.label).filter { uncoveredLabels.contains($0) && !uncovered.contains($0) })
		}
		var hidden = Set<Property>()

		// The labels declared on no cycle, folded over the components, each before every component it reaches: a
		// component's number is lower than that of every component that reaches it.
		var membersByComponent = [[Int]](repeating: [], count: built.componentCount)
		for node in 0..<nodeCount {
			membersByComponent[Int(built.componentByNode[node])].append(node)
		}
		var declaredAroundByComponent = [Set<String>](repeating: [], count: built.componentCount)
		for component in membersByComponent.indices.reversed() {
			for node in membersByComponent[component] {
				declarationVisits += 1
				for dependency in uncoveredDependenciesOf(built.nodes[node]) where declaredAroundByComponent[component].contains(dependency.property.label) {
					hidden.insert(dependency.property)
				}
				hiddenBeneathFrontier(built.nodes[node], declaredAroundByComponent[component]) { hidden.insert($0) }
				var handedDown = declaredAroundByComponent[component]
				if node != 0, !built.isOnCycle(node) {
					handedDown.formUnion(declaredLabels(of: node))
				}
				for target in built.edges(from: node) where Int(built.componentByNode[Int(target)]) != component {
					declaredAroundByComponent[Int(built.componentByNode[Int(target)])].formUnion(handedDown)
				}
			}
		}

		// The labels declared on a cycle, bounded.
		var hiddenOnlyAbove = Set<Property>()
		let dominators = TypeFactsGraph.immediateDominators(of: built, followsEdge: { _ in true })
		/// The node each node `start` reaches avoiding `avoided` was first reached from (`start`'s is itself), -1 for one it
		/// does not reach.
		func reached(from start: Int, avoiding avoided: Set<Int>) -> [Int] {
			var parentByNode = [Int](repeating: -1, count: nodeCount)
			parentByNode[start] = start
			var pending = [start]
			while let node = pending.popLast() {
				declarationVisits += 1
				for target in built.edges(from: node) where !avoided.contains(Int(target)) && parentByNode[Int(target)] < 0 {
					parentByNode[Int(target)] = node
					pending.append(Int(target))
				}
			}
			return parentByNode
		}
		for declarer in 1..<nodeCount where built.isOnCycle(declarer) {
			let labels = declaredLabels(of: declarer)
			guard !labels.isEmpty else { continue }
			var dominatorsAbove = Set<Int>()
			var dominator = dominators[declarer]
			while dominator != 0 {
				dominatorsAbove.insert(dominator)
				dominator = dominators[dominator]
			}
			dominatorsAbove.insert(0)
			let reachedAbove = reached(from: declarer, avoiding: dominatorsAbove)
			let reachedPastFirstRoute = reached(from: declarer, avoiding: Set(built.firstRoute(to: declarer).dropLast()))
			for creator in 0..<nodeCount where creator != declarer && reachedAbove[creator] >= 0 {
				let hiddenByDeclarer = uncoveredDependenciesOf(built.nodes[creator]).filter { labels.contains($0.property.label) && !hidden.contains($0.property) }
				guard !hiddenByDeclarer.isEmpty else { continue }
				var isShownToRepeatNothing = reachedPastFirstRoute[creator] >= 0
				if !isShownToRepeatNothing {
					var routeOn = Set<Int>()
					var node = creator
					while node != declarer {
						routeOn.insert(node)
						node = reachedAbove[node]
					}
					isShownToRepeatNothing = reached(from: 0, avoiding: routeOn)[declarer] >= 0
				}
				for dependency in hiddenByDeclarer {
					if isShownToRepeatNothing {
						hidden.insert(dependency.property)
					} else {
						hiddenOnlyAbove.insert(dependency.property)
					}
				}
			}
		}
		return hiddenOnlyAbove.isSubset(of: hidden) ? hidden : nil
	}
}

extension MockTreeNamesFromWorld {
	/// The IDs of the names `isAsked` marks that a declaration strictly beneath each declaration of `built`'s graph declares
	/// (`ownNamesDeclared`), each declaration's once, in runs by declaration (`MockWorldsTreeNameLists.askedNamesBeneath`).
	/// `membersByComponent` lists `built`'s components, each after every component it reaches, so one pass takes each
	/// child's own asked names and its run. The table shares nothing on or beneath a cycle (`MockWorldsTable`), so each
	/// component is one declaration that does not build itself, and every edge leads to a component already taken. Its work
	/// is the declarations and their edges times the asked names beneath them, which only labels with an underscore are.
	static func askedNamesBeneath(
		eachDeclarationOf declarationCount: Int,
		membersByComponent: [[Int]],
		in built: OrderedGraph<DeclarationID>,
		isAsked: [Bool],
		ownNamesDeclared: (DeclarationID) -> ArraySlice<Int32>,
	) -> (offsets: [Int32], names: [Int32]) {
		var runs = [[Int32]](repeating: [], count: declarationCount)
		guard isAsked.contains(true) else {
			return ([Int32](repeating: 0, count: declarationCount + 1), [])
		}
		var stamps = [Int](repeating: -1, count: isAsked.count)
		for (component, members) in membersByComponent.enumerated() {
			var run = [Int32]()
			func add(_ name: Int32) {
				guard isAsked[Int(name)], stamps[Int(name)] != component else { return }
				stamps[Int(name)] = component
				run.append(name)
			}
			for node in members {
				for target in built.edges(from: node) {
					let child = built.nodes[Int(target)]
					ownNamesDeclared(child).forEach(add)
					runs[Int(child)].forEach(add)
				}
			}
			for node in members {
				runs[Int(built.nodes[node])] = run
			}
		}
		var offsets = [Int32]()
		var names = [Int32]()
		for run in runs {
			offsets.append(Int32(names.count))
			names.append(contentsOf: run)
		}
		offsets.append(Int32(names.count))
		return (offsets, names)
	}
}

extension MockTreeNamesFromWorld {
	/// The properties bound to `nil` outside every `@Sendable` builder function beneath each declaration of `built`'s graph,
	/// held as shared tails (`MockWorldsUnavailableRuns`): each declaration's own (`ownUnavailable`, its children bound to
	/// `nil`) once, and, per declaration, the declarations a reader goes on to, each the nearest along an edge outside every
	/// `@Sendable` function that binds one itself or leads on to two or more, so a run is never copied into the declarations
	/// above it and a reader skips every declaration that adds nothing. A child on a cycle with the declaration is gone on to
	/// as it is, since its own are not computed yet; a reader's visited set ends the cycle. Its work is the declarations and
	/// their edges.
	static func unavailableRunsBeneath(
		eachDeclarationOf declarationCount: Int,
		membersByComponent: [[Int]],
		in built: OrderedGraph<DeclarationID>,
		builtChildren: (DeclarationID) -> [(declaration: DeclarationID, isSendable: Bool)],
		ownUnavailable: (DeclarationID) -> [Property],
	) -> MockWorldsUnavailableRuns {
		var own = [[Property]](repeating: [], count: declarationCount)
		var goesOnTo = [[Int32]](repeating: [], count: declarationCount)
		for (component, members) in membersByComponent.enumerated() {
			for node in members {
				let declaration = built.nodes[node]
				own[Int(declaration)] = ownUnavailable(declaration)
				var next = [Int32]()
				for child in builtChildren(declaration) where !child.isSendable {
					let isComputed = built.index(of: child.declaration).map { built.componentByNode[$0] != Int32(component) } ?? false
					if !isComputed || !own[Int(child.declaration)].isEmpty || goesOnTo[Int(child.declaration)].count > 1 {
						next.append(child.declaration)
					} else {
						next.append(contentsOf: goesOnTo[Int(child.declaration)])
					}
				}
				goesOnTo[Int(declaration)] = next
			}
		}
		var ownOffsets = [Int32]()
		var ownProperties = [Property]()
		var nextOffsets = [Int32]()
		var next = [Int32]()
		for declaration in 0..<declarationCount {
			ownOffsets.append(Int32(ownProperties.count))
			ownProperties.append(contentsOf: own[declaration])
			nextOffsets.append(Int32(next.count))
			next.append(contentsOf: goesOnTo[declaration])
		}
		ownOffsets.append(Int32(ownProperties.count))
		nextOffsets.append(Int32(next.count))
		return MockWorldsUnavailableRuns(ownOffsets: ownOffsets, own: ownProperties, nextOffsets: nextOffsets, next: next)
	}
}

extension MockTreeNamesFromWorld {
	/// The dependencies each declaration of `built`'s graph and the declarations beneath it instantiate that no child
	/// builds, held as runs of pointers (`MockWorldsUncoveredRuns`), in one pass over the components, each after every
	/// component it reaches. A child on a cycle with the declaration is not computed yet and adds nothing, as the copy it
	/// replaces read nothing of it; the table shares nothing on or beneath a cycle (`MockWorldsTable`), so no shared
	/// declaration has one. Its work is the declarations and their edges, plus, for each contested label, the edges between
	/// declarations at or above an entry of it.
	/// - Parameters:
	///   - children: Each declaration's built children in generation order: the child, whether its edge is built in a
	///     `@Sendable` builder function, and its declaration index, then generation index, among its parent's children.
	///   - ownUncovered: The dependencies a declaration instantiates that none of its children builds.
	///   - declaredLabels: The labels a declaration hides from what it builds: those it declares and does not leave
	///     uncovered.
	///   - labelsDeclaredAbove: Every label a declaration of a world's top graph declares, which a top graph's walk can
	///     hand down to a frontier.
	static func uncoveredRunsBeneath(
		eachDeclarationOf declarationCount: Int,
		membersByComponent: [[Int]],
		in built: OrderedGraph<DeclarationID>,
		children: (DeclarationID) -> [(declaration: DeclarationID, isSendable: Bool, declarationIndex: Int, generationIndex: Int32)],
		ownUncovered: (DeclarationID) -> [MockWorldsUncoveredRuns.Entry],
		declaredLabels: (DeclarationID) -> Set<String>,
		labelsDeclaredAbove: Set<String>,
	) -> MockWorldsUncoveredRuns {
		typealias SendablePointer = MockWorldsUncoveredRuns.SendablePointer
		typealias HiddenPointer = MockWorldsUncoveredRuns.HiddenPointer
		// Each declaration's own entries, laid out first, so a run of one label can name their positions.
		var ownOffsets = [Int32]()
		var own = [MockWorldsUncoveredRuns.Entry]()
		var uncoveredLabels = Set<String>()
		var allDeclaredLabels = labelsDeclaredAbove
		var declaredLabelsByDeclaration = [Set<String>](repeating: [], count: declarationCount)
		for node in built.nodes.indices {
			declaredLabelsByDeclaration[Int(built.nodes[node])] = declaredLabels(built.nodes[node])
			allDeclaredLabels.formUnion(declaredLabelsByDeclaration[Int(built.nodes[node])])
		}
		var ownByDeclaration = [[MockWorldsUncoveredRuns.Entry]](repeating: [], count: declarationCount)
		for node in built.nodes.indices {
			ownByDeclaration[Int(built.nodes[node])] = ownUncovered(built.nodes[node])
		}
		for declaration in 0..<declarationCount {
			ownOffsets.append(Int32(own.count))
			own.append(contentsOf: ownByDeclaration[declaration])
			uncoveredLabels.formUnion(ownByDeclaration[declaration].map(\.dependency.property.label))
		}
		ownOffsets.append(Int32(own.count))
		// A label is contested where some declaration leaves it uncovered and some declaration declares it.
		let labels = uncoveredLabels.intersection(allDeclaredLabels).sorted()
		var labelIDs = [String: Int32]()
		for (id, label) in labels.enumerated() {
			labelIDs[label] = Int32(id)
		}

		// What a pointer to each declaration's run of a kind points at: the declaration itself, or, where its run holds no
		// entry of its own and one pointer, that pointer; -1 or `nil` where the run is empty.
		var uncoveredTarget = [Int32](repeating: -1, count: declarationCount)
		var sendableTarget = [SendablePointer?](repeating: nil, count: declarationCount)
		var hiddenTarget = [HiddenPointer?](repeating: nil, count: declarationCount)
		var labelTargets = [[(label: Int32, run: Int32)]](repeating: [], count: declarationCount)
		var uncoveredNextByDeclaration = [[Int32]](repeating: [], count: declarationCount)
		var uncoveredNextInDeclarationOrderByDeclaration = [[Int32]](repeating: [], count: declarationCount)
		var sendableNextByDeclaration = [[SendablePointer]](repeating: [], count: declarationCount)
		var hiddenNextByDeclaration = [[HiddenPointer]](repeating: [], count: declarationCount)
		var labelRunOwnOffsets = [Int32]()
		var labelRunOwn = [Int32]()
		var labelRunNextOffsets = [Int32]()
		var labelRunNext = [Int32]()
		for members in membersByComponent {
			for node in members {
				let declaration = built.nodes[node]
				let declarationChildren = children(declaration)
				let ownRange = Int(ownOffsets[Int(declaration)])..<Int(ownOffsets[Int(declaration) + 1])

				var uncoveredNext = [Int32]()
				var seen = Set<Int32>()
				for child in declarationChildren where uncoveredTarget[Int(child.declaration)] >= 0 && seen.insert(uncoveredTarget[Int(child.declaration)]).inserted {
					uncoveredNext.append(uncoveredTarget[Int(child.declaration)])
				}
				var uncoveredNextInDeclarationOrder = [Int32]()
				seen.removeAll()
				for child in declarationChildren.sorted(by: { ($0.declarationIndex, $0.generationIndex) < ($1.declarationIndex, $1.generationIndex) }) where uncoveredTarget[Int(child.declaration)] >= 0 && seen.insert(uncoveredTarget[Int(child.declaration)]).inserted {
					uncoveredNextInDeclarationOrder.append(uncoveredTarget[Int(child.declaration)])
				}
				uncoveredNextByDeclaration[Int(declaration)] = uncoveredNext
				uncoveredNextInDeclarationOrderByDeclaration[Int(declaration)] = uncoveredNextInDeclarationOrder
				uncoveredTarget[Int(declaration)] = !ownRange.isEmpty || uncoveredNext.count > 1 ? Int32(declaration) : (uncoveredNext.first ?? -1)

				// `S`: a child built in a `@Sendable` function brings all of its `U`, any other its `S`.
				var sendableNext = [SendablePointer]()
				var seenSendablePointers = Set<SendablePointer>()
				for child in declarationChildren {
					let pointer: SendablePointer? = child.isSendable
						? (uncoveredTarget[Int(child.declaration)] >= 0 ? .uncovered(uncoveredTarget[Int(child.declaration)]) : nil)
						: sendableTarget[Int(child.declaration)]
					if let pointer, seenSendablePointers.insert(pointer).inserted {
						sendableNext.append(pointer)
					}
				}
				sendableNextByDeclaration[Int(declaration)] = sendableNext
				sendableTarget[Int(declaration)] = sendableNext.count > 1 ? .sendable(declaration) : sendableNext.first

				// `U_L` for each contested label: the declaration's own entries of it, then its children's runs of it.
				var runsByLabel = [Int32: (own: [Int32], next: [Int32])]()
				for position in ownRange {
					if let label = labelIDs[own[position].dependency.property.label] {
						runsByLabel[label, default: ([], [])].own.append(Int32(position))
					}
				}
				var seenLabelRuns = Set<Int64>()
				for child in declarationChildren {
					for childRun in labelTargets[Int(child.declaration)] where seenLabelRuns.insert(Int64(childRun.label) << 32 | Int64(childRun.run)).inserted {
						runsByLabel[childRun.label, default: ([], [])].next.append(childRun.run)
					}
				}
				var ownLabelTargets = [(label: Int32, run: Int32)]()
				for (label, run) in runsByLabel.sorted(by: { $0.key < $1.key }) {
					if run.own.isEmpty, run.next.count == 1 {
						ownLabelTargets.append((label, run.next[0]))
					} else {
						ownLabelTargets.append((label, Int32(labelRunOwnOffsets.count)))
						labelRunOwnOffsets.append(Int32(labelRunOwn.count))
						labelRunOwn.append(contentsOf: run.own)
						labelRunNextOffsets.append(Int32(labelRunNext.count))
						labelRunNext.append(contentsOf: run.next)
					}
				}
				labelTargets[Int(declaration)] = ownLabelTargets

				// `H`: each child's `H`, and, for each label the declaration declares, its children's runs of it, which are the
				// declaration's own run of it, since it leaves no label it declares uncovered.
				var hiddenNext = [HiddenPointer]()
				var seenHiddenPointers = Set<HiddenPointer>()
				for child in declarationChildren {
					if let pointer = hiddenTarget[Int(child.declaration)], seenHiddenPointers.insert(pointer).inserted {
						hiddenNext.append(pointer)
					}
				}
				let declared = declaredLabelsByDeclaration[Int(declaration)]
				for labelTarget in ownLabelTargets where declared.contains(labels[Int(labelTarget.label)]) {
					hiddenNext.append(.ofLabel(labelTarget.run))
				}
				hiddenNextByDeclaration[Int(declaration)] = hiddenNext
				hiddenTarget[Int(declaration)] = hiddenNext.count > 1 ? .hidden(declaration) : hiddenNext.first
			}
		}
		labelRunOwnOffsets.append(Int32(labelRunOwn.count))
		labelRunNextOffsets.append(Int32(labelRunNext.count))

		var uncoveredNextOffsets = [Int32]()
		var uncoveredNext = [Int32]()
		var uncoveredNextInDeclarationOrder = [Int32]()
		var sendableNextOffsets = [Int32]()
		var sendableNext = [SendablePointer]()
		var hiddenNextOffsets = [Int32]()
		var hiddenNext = [HiddenPointer]()
		var ofLabelOffsets = [Int32]()
		var ofLabel = [(label: Int32, run: Int32)]()
		for declaration in 0..<declarationCount {
			uncoveredNextOffsets.append(Int32(uncoveredNext.count))
			uncoveredNext.append(contentsOf: uncoveredNextByDeclaration[declaration])
			uncoveredNextInDeclarationOrder.append(contentsOf: uncoveredNextInDeclarationOrderByDeclaration[declaration])
			sendableNextOffsets.append(Int32(sendableNext.count))
			sendableNext.append(contentsOf: sendableNextByDeclaration[declaration])
			hiddenNextOffsets.append(Int32(hiddenNext.count))
			hiddenNext.append(contentsOf: hiddenNextByDeclaration[declaration])
			ofLabelOffsets.append(Int32(ofLabel.count))
			ofLabel.append(contentsOf: labelTargets[declaration])
		}
		uncoveredNextOffsets.append(Int32(uncoveredNext.count))
		sendableNextOffsets.append(Int32(sendableNext.count))
		hiddenNextOffsets.append(Int32(hiddenNext.count))
		ofLabelOffsets.append(Int32(ofLabel.count))
		return MockWorldsUncoveredRuns(
			ownOffsets: ownOffsets,
			own: own,
			uncoveredNextOffsets: uncoveredNextOffsets,
			uncoveredNext: uncoveredNext,
			uncoveredNextInDeclarationOrder: uncoveredNextInDeclarationOrder,
			sendableNextOffsets: sendableNextOffsets,
			sendableNext: sendableNext,
			hiddenNextOffsets: hiddenNextOffsets,
			hiddenNext: hiddenNext,
			ofLabelOffsets: ofLabelOffsets,
			ofLabel: ofLabel,
			labelRunOwnOffsets: labelRunOwnOffsets,
			labelRunOwn: labelRunOwn,
			labelRunNextOffsets: labelRunNextOffsets,
			labelRunNext: labelRunNext,
			labels: labels,
			labelIDs: labelIDs,
		)
	}
}

extension MockTreeNamesFromWorld {
	/// What a mock root's tree names read beneath each declaration of `graph`, the mock worlds' shared graph built for its
	/// rows, by its position there, so that a world's top graph, which holds a shared declaration as a leaf, names its root's
	/// tree as the world built whole does (`treeNames(of:world:declarationVisits:)`): each declaration's own builder function
	/// name, declared labels and built children, the names beneath it a root can ask about, the properties bound to `nil`
	/// beneath it (`MockWorldsUnavailableRuns`) and the dependencies it and the declarations beneath it leave uncovered
	/// (`MockWorldsUncoveredRuns`), each held once and read by a root's walk beneath each frontier as a union
	/// (`MockWorldsTreeNameLists`). The table shares nothing on or beneath a cycle (`MockWorldsTable`), so each declaration
	/// is a component of its own, and the folds take each after every declaration it builds.
	/// - Parameters:
	///   - labelsDeclaredAbove: Every label a declaration of a world's top graph declares, which a top graph's walk can
	///     hand down to a frontier (`MockWorldsUncoveredRuns`' runs of one label).
	///   - declarationVisits: Incremented once per declaration the pass computes.
	static func treeNamesBeneath(eachDeclarationOf graph: TypeFactsGraph, labelsDeclaredAbove: Set<String>, declarationVisits: inout Int) -> MockWorldsTreeNameLists {
		let declarationCount = graph.declarationCount
		var childrenByDeclaration = [Children](repeating: Children(), count: declarationCount)
		let built = OrderedGraph<DeclarationID>(roots: (0..<Int32(declarationCount)).filter { graph.kind(of: $0) != .alias }) { declaration in
			childrenByDeclaration[Int(declaration)] = children(of: declaration, declaredBy: graph.scope(of: declaration).instantiable.dependencies, in: graph)
			return childrenByDeclaration[Int(declaration)].built.map(\.declaration)
		}
		// Each declaration's own names, as the walk of a root's tree names takes them where it visits the declaration: the
		// builder function it is built in, and the labels that function declares, its dependencies'; and its built children.
		var nameIDs = [String: Int32]()
		var names = [String]()
		func nameID(_ name: String) -> Int32 {
			if let id = nameIDs[name] {
				return id
			} else {
				let id = Int32(names.count)
				nameIDs[name] = id
				names.append(name)
				return id
			}
		}
		var ownBuilderFunctionNames = [Int32]()
		var ownNamesDeclaredOffsets = [Int32]()
		var ownNamesDeclared = [Int32]()
		var builtChildOffsets = [Int32]()
		var builtChildren = [Int32]()
		for declaration in 0..<Int32(declarationCount) {
			ownNamesDeclaredOffsets.append(Int32(ownNamesDeclared.count))
			builtChildOffsets.append(Int32(builtChildren.count))
			guard graph.kind(of: declaration) != .alias, let property = graph.property(of: declaration) else {
				ownBuilderFunctionNames.append(-1)
				continue
			}
			ownBuilderFunctionNames.append(nameID(ScopeGenerator.functionName(toBuildPropertyNamed: property.label)))
			ownNamesDeclared.append(contentsOf: graph.scope(of: declaration).instantiable.dependencies.map { nameID($0.property.label) })
			builtChildren.append(contentsOf: childrenByDeclaration[Int(declaration)].built.map(\.declaration))
		}
		ownNamesDeclaredOffsets.append(Int32(ownNamesDeclared.count))
		builtChildOffsets.append(Int32(builtChildren.count))
		var membersByComponent = [[Int]](repeating: [], count: built.componentCount)
		for node in built.nodes.indices {
			membersByComponent[Int(built.componentByNode[node])].append(node)
		}
		let askedNamesBeneath = askedNamesBeneath(
			eachDeclarationOf: declarationCount,
			membersByComponent: membersByComponent,
			in: built,
			isAsked: names.map(MockWorldsTreeNameLists.canBeAsked),
			ownNamesDeclared: { ownNamesDeclared[Int(ownNamesDeclaredOffsets[Int($0)])..<Int(ownNamesDeclaredOffsets[Int($0) + 1])] },
		)
		let lists = MockWorldsTreeNameLists(
			names: names,
			ownBuilderFunctionNames: ownBuilderFunctionNames,
			ownNamesDeclaredOffsets: ownNamesDeclaredOffsets,
			ownNamesDeclared: ownNamesDeclared,
			builtChildOffsets: builtChildOffsets,
			builtChildren: builtChildren,
			askedNamesBeneathOffsets: askedNamesBeneath.offsets,
			askedNamesBeneath: askedNamesBeneath.names,
			unavailableRuns: unavailableRunsBeneath(
				eachDeclarationOf: declarationCount,
				membersByComponent: membersByComponent,
				in: built,
				builtChildren: { childrenByDeclaration[Int($0)].built.map { (declaration: $0.declaration, isSendable: $0.property.propertyType.isSendable) } },
				ownUnavailable: { childrenByDeclaration[Int($0)].unavailable },
			),
			uncoveredRuns: uncoveredRunsBeneath(
				eachDeclarationOf: declarationCount,
				membersByComponent: membersByComponent,
				in: built,
				children: { childrenByDeclaration[Int($0)].built.map { (declaration: $0.declaration, isSendable: $0.property.propertyType.isSendable, declarationIndex: $0.declarationIndex, generationIndex: $0.generationIndex) } },
				ownUncovered: { declaration in
					let scope = graph.scope(of: declaration)
					let labels = childrenByDeclaration[Int(declaration)].labels
					return scope.instantiable.dependencies
						.filter { $0.source.isInstantiated && !labels.contains($0.property.label) }
						.map { MockWorldsUncoveredRuns.Entry(dependency: $0, creatingType: scope.instantiable.concreteInstantiable) }
				},
				declaredLabels: { declaration in
					let dependencies = graph.scope(of: declaration).instantiable.dependencies
					let labels = childrenByDeclaration[Int(declaration)].labels
					let ownUncoveredLabels = Set(dependencies.lazy.filter { $0.source.isInstantiated && !labels.contains($0.property.label) }.map(\.property.label))
					return Set(dependencies.lazy.map(\.property.label).filter { !ownUncoveredLabels.contains($0) })
				},
				labelsDeclaredAbove: labelsDeclaredAbove,
			),
		)
		declarationVisits += built.nodes.count
		return lists
	}

	/// The inputs the world whose root is `worldRoot` holds for its root: what the root's subtree receives from above it,
	/// the names it declares `@escaping`, and its children in the order the world builds them.
	/// What the subtree receives is the world's rows, each received property spelled as `bound` spells it, or as the world
	/// spells it where `bound` holds no spelling of it: the properties
	/// `createMockRootScopeGenerator` binds at the mock root (`MockRootPromotion.received`), each in the most explicit
	/// spelling its receivers give, before the tree is built. Only the received properties' spellings reach the signature
	/// (`MockedTypeSpellings` respells them); the required and only-if-available rows are read for membership alone, which
	/// `Property`'s `==` reads without `any`, so they keep the world's spellings.
	/// A root the world answers calls no public mock and is none, so it receives nothing only such a call does and takes no
	/// builder.
	static func rootInputs(of worldRoot: ConstructionScope, spelledAs bound: Set<Property>) -> (inputs: MockRootParameterInputs, childrenInBuildOrder: [Property]) {
		rootInputs(ofWorld: TypeFactsGraph(root: worldRoot, forMockGeneration: true), spelledAs: bound)
	}

	/// The same, read from `world`, the mock root's world, which a caller that reads the world again builds once.
	static func rootInputs(ofWorld world: TypeFactsGraph, spelledAs bound: Set<Property>) -> (inputs: MockRootParameterInputs, childrenInBuildOrder: [Property]) {
		// The world tells every two spellings apart, and a set of received properties keeps the most explicit of each.
		// The elements of the root's rows read, which `GenerationWork` counts with the root's edges.
		var rowElementsRead = 0
		func properties(_ rows: BitRows) -> Set<Property> {
			var properties = Set<Property>()
			let columns = rows.columns(inRow: 0)
			rowElementsRead += columns.count
			properties.formUnionKeepingMostExplicitSpelling(columns.map { world.propertyTable[Int($0)] })
			return properties
		}
		// `==` reads two spellings of one property as one, so the bound set holds at most one spelling of each.
		// A receive promotion binds nothing for is one a property the mocked type forwards fulfills (itself, its optional
		// form, or the instance of a forwarded wrapper), so it keeps its own spelling, which the classification reads as
		// forwarded, as it reads the tree's (`isFulfilledByForwardedProperty` in `mockRootParameters`).
		var receivedProperties = Set<Property>()
		for property in properties(world.rootReceives.received) {
			if let index = bound.firstIndex(of: property) {
				receivedProperties.insert(bound[index])
			} else {
				receivedProperties.insert(property)
			}
		}
		// A child that lists a property a sibling before it lists is never built (`orderedPropertiesToGenerate`).
		var listed = Set<Property>()
		let childrenInBuildOrder = world.edgeFacts(from: 0)
			.sorted { $0.buildPosition < $1.buildPosition }
			.compactMap { world.property(of: $0.child) }
			.filter { listed.insert($0).inserted }
		GenerationWork.record(rowElementsRead + childrenInBuildOrder.count, by: .readingMockRootInputs)
		let inputs = MockRootParameterInputs(
			receivedProperties: receivedProperties,
			requiredReceivedProperties: properties(world.rootReceives.required),
			onlyIfAvailableUnwrappedReceivedProperties: properties(world.rootReceives.onlyIfAvailableUnwrapped),
			typesDeclaredEscaping: Set(world.typesDeclaredEscapingBeneathRoot().map { world.typeTable[Int($0)] }),
			propertiesToDeclare: world.scope(of: 0).propertiesToDeclare,
			receivedOnlyByPublicMockCalls: [],
			passedByPublicMockCalls: [],
			passedByPublicMockCallLabelsReadInsideSendableFunctions: [],
			mockBuilders: nil,
		)
		return (inputs, childrenInBuildOrder)
	}

	/// The declaration each type the mock root's tree builds is built from, beneath its root, each once, in the order the
	/// tree's property nodes first meet them (`MockTreeNames.propertyNodes`: each node before its children, depth first in
	/// generation order), which is the order a depth-first walk of the world's built edges with a visited set first visits
	/// them, by the argument for first meetings. A public mock's plan reads its receivers' modules from them, and its
	/// findings their receives (`ScopeGenerator.receiverModules(in:context:)`, `treeReceivers(in:mockedType:)`); a node
	/// that closes a cycle repeats an ancestor's declaration, which the walk has met.
	static func builtInstantiables(ofWorld world: TypeFactsGraph) -> [Instantiable] {
		var instantiables = [Instantiable]()
		var isVisited = [Bool](repeating: false, count: world.declarationCount)
		isVisited[0] = true
		func builtChildren(of declaration: DeclarationID) -> [DeclarationID] {
			children(of: declaration, declaredBy: world.scope(of: declaration).instantiable.dependencies, in: world).built.map(\.declaration)
		}
		// Each child before the next, so the last pushed is visited first.
		var pending = Array(builtChildren(of: 0).reversed())
		while let declaration = pending.popLast() {
			guard !isVisited[Int(declaration)] else { continue }
			isVisited[Int(declaration)] = true
			instantiables.append(world.scope(of: declaration).instantiable)
			pending.append(contentsOf: builtChildren(of: declaration).reversed())
		}
		return instantiables
	}
}

/// What `createMockRootScopeGenerator` decides of a mock root before its tree is built, which the tree names comparison
/// reads (`MockTreeNamesObservation.recordsMockRootPromotion`).
struct MockRootPromotion: Sendable {
	let mockedType: TypeDescription
	/// What the mock root binds of what its tree and its promoted scopes' trees receive (`allReceived`), each in the most
	/// explicit spelling its receivers give.
	let received: Set<Property>
}

/// The comparison of each internal mock root's tree names (`ScopeGenerator.treeNames(of:readsFills:)`) with those its
/// world answers (`MockTreeNamesFromWorld`), handed to `observer`, which only a test sets: a run that sets none builds no
/// world for it and compares nothing.
public enum MockTreeNamesObservation {
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (MockTreeNamesReport) -> Void>?
	/// Handed what `createMockRootScopeGenerator` decides of each mock root before its tree is built, where an `observer` is
	/// set (`DependencyTreeGenerator.generateMockCode`).
	@TaskLocal static var recordsMockRootPromotion: TaskLocalFunction<@Sendable (MockRootPromotion) -> Void>?

	/// Every field of `tree` beside the same field of `world`, each projected to text.
	static func fields(of tree: ScopeGenerator.TreeNames, besideThoseOf world: ScopeGenerator.TreeNames) -> [MockTreeNamesReport.Field] {
		func properties(_ properties: [Property]) -> String {
			properties.map(\.asSource).joined(separator: ", ")
		}
		func sorted(_ texts: some Sequence<String>) -> String {
			texts.sorted().joined(separator: ", ")
		}
		// Every uncovered dependency is instantiated, so its property and the type it instantiates name it.
		func dependency(_ dependency: Dependency) -> String {
			"\(dependency.property.asSource) instantiates \(dependency.asInstantiatedType.asSource)"
		}
		func uncovered(_ uncovered: ScopeGenerator.MockTreeNames.UncoveredDependency) -> String {
			"\(dependency(uncovered.dependency)) hidden: \(uncovered.isHiddenWhereReferenced) sendable: \(uncovered.isInstantiatedInSendableFunction) creatingTypes: [\(uncovered.creatingTypes.map(\.asSource).joined(separator: ", "))]"
		}
		let projections: [(field: String, tree: String, world: String)] = [
			("rootProperties", properties(tree.names.rootProperties), properties(world.names.rootProperties)),
			("mockedTypeUncoveredDependencies", tree.names.mockedTypeUncoveredDependencies.map(dependency).joined(separator: "; "), world.names.mockedTypeUncoveredDependencies.map(dependency).joined(separator: "; ")),
			("uncoveredDependencies", tree.names.uncoveredDependencies.map(uncovered).joined(separator: "; "), world.names.uncoveredDependencies.map(uncovered).joined(separator: "; ")),
			("namesDeclaredInBuilderFunctions", sorted(tree.names.namesDeclaredInBuilderFunctions), sorted(world.names.namesDeclaredInBuilderFunctions)),
			("builderFunctionNames", sorted(tree.names.builderFunctionNames), sorted(world.names.builderFunctionNames)),
			("unavailableDependencyProperties", properties(tree.names.unavailableDependencyProperties), properties(world.names.unavailableDependencyProperties)),
			("rootHoleSiteProperties", properties(tree.names.rootHoleSiteProperties), properties(world.names.rootHoleSiteProperties)),
			("mockedTypeUncoveredProperties", sorted(tree.mockedTypeUncoveredProperties.map(\.asSource)), sorted(world.mockedTypeUncoveredProperties.map(\.asSource))),
		]
		return projections.map { MockTreeNamesReport.Field(field: $0.field, tree: $0.tree, world: $0.world) }
	}

	/// Every input of `tree` beside the same input of `world`, each projected to text, spellings included, and the
	/// generator's children in build order beside the world's.
	static func fields(
		of tree: MockRootParameterInputs,
		besideThoseOf world: MockRootParameterInputs,
		childrenInBuildOrder: (tree: [Property], world: [Property]),
	) -> [MockTreeNamesReport.Field] {
		func sorted(_ properties: Set<Property>) -> String {
			properties.map(\.asSource).sorted().joined(separator: ", ")
		}
		let projections: [(field: String, tree: String, world: String)] = [
			("receivedProperties", sorted(tree.receivedProperties), sorted(world.receivedProperties)),
			("requiredReceivedProperties", sorted(tree.requiredReceivedProperties), sorted(world.requiredReceivedProperties)),
			("onlyIfAvailableUnwrappedReceivedProperties", sorted(tree.onlyIfAvailableUnwrappedReceivedProperties), sorted(world.onlyIfAvailableUnwrappedReceivedProperties)),
			("typesDeclaredEscaping", tree.typesDeclaredEscaping.map(\.asSource).sorted().joined(separator: ", "), world.typesDeclaredEscaping.map(\.asSource).sorted().joined(separator: ", ")),
			("propertiesToDeclare", sorted(tree.propertiesToDeclare), sorted(world.propertiesToDeclare)),
			("receivedOnlyByPublicMockCalls", sorted(tree.receivedOnlyByPublicMockCalls), sorted(world.receivedOnlyByPublicMockCalls)),
			("passedByPublicMockCalls", sorted(tree.passedByPublicMockCalls), sorted(world.passedByPublicMockCalls)),
			("passedByPublicMockCallLabelsReadInsideSendableFunctions", tree.passedByPublicMockCallLabelsReadInsideSendableFunctions.sorted().joined(separator: ", "), world.passedByPublicMockCallLabelsReadInsideSendableFunctions.sorted().joined(separator: ", ")),
			("mockBuilders", tree.mockBuilders == nil ? "none" : "some", world.mockBuilders == nil ? "none" : "some"),
			("childrenInBuildOrder", childrenInBuildOrder.tree.map(\.asSource).joined(separator: ", "), childrenInBuildOrder.world.map(\.asSource).joined(separator: ", ")),
		]
		return projections.map { MockTreeNamesReport.Field(field: $0.field, tree: $0.tree, world: $0.world) }
	}

	/// Every field of the signature `tree`, which the generator lowered, beside the same field of `world`, which the
	/// world's names and inputs lowered with no generator
	/// (`ScopeGenerator.lowerRootSignature(of:flatParameterMockDefaults:tree:inputs:)`), each projected to text, spellings
	/// included. `propertyNodes`, which only a public mock's plan reads, is the generator's alone.
	static func fields(of tree: MockLowering.RootSignature, besideThoseOf world: MockLowering.RootSignature) -> [MockTreeNamesReport.Field] {
		func parameters(_ parameters: [MockLowering.RootSignature.Parameter]) -> String {
			parameters.map { parameter in
				"\(parameter.name): \(parameter.typeSource ?? parameter.property.typeDescription.asSource) = \(parameter.defaultExpression ?? "none") for \(parameter.property.asSource)"
			}.joined(separator: "; ")
		}
		func names(_ namesByLabelAndType: [String: [TypeDescription: String]]) -> String {
			namesByLabelAndType.flatMap { label, names in names.map { "\(label): \($0.key.asSource) -> \($0.value)" } }.sorted().joined(separator: "; ")
		}
		func uncoveredRootParameters(_ signature: MockLowering.RootSignature) -> String {
			signature.uncoveredRootParameters.map { parameter in
				"\(parameter.label): \(parameter.typeSource) for \(parameter.property.asSource) instantiates \(parameter.instantiatedType.asSource) sendable: \(parameter.isSendableAutoclosure) creatingTypes: [\(parameter.creatingTypes.map(\.asSource).joined(separator: ", "))]"
			}.joined(separator: "; ")
		}
		func onlyIfAvailableOverrides(_ signature: MockLowering.RootSignature) -> String {
			signature.onlyIfAvailableOverrides.map { "\($0.name): \($0.typeDescription.asSource) for \($0.receivedProperty.asSource)" }.joined(separator: "; ")
		}
		func lazilyInstantiatedBindings(_ signature: MockLowering.RootSignature) -> String {
			signature.lazilyInstantiatedBindings.map { "\($0.name): \($0.boundType.asSource) = \($0.value)" }.joined(separator: "; ")
		}
		func unavailableDependencyOverrideNames(_ signature: MockLowering.RootSignature) -> String {
			signature.unavailableDependencyOverrideNames.map { "\($0.key.asSource) -> \($0.value)" }.sorted().joined(separator: "; ")
		}
		func builders(_ signature: MockLowering.RootSignature) -> String {
			var builders = signature.passedUpBuilders.map { "passed up \($0.label): \($0.typeSource)" }
			builders.append(contentsOf: signature.seamMockBuilders.map { "seam \($0.label): \($0.parameterType.asSource)" })
			return builders.joined(separator: "; ")
		}
		let projections: [(field: String, tree: String, world: String)] = [
			("forwardedParameters", parameters(tree.forwardedParameters), parameters(world.forwardedParameters)),
			("rootDefaultParameters", parameters(tree.rootDefaultParameters), parameters(world.rootDefaultParameters)),
			("flatReceivedParameters", parameters(tree.flatReceivedParameters), parameters(world.flatReceivedParameters)),
			("uncoveredParameters", parameters(tree.uncoveredParameters), parameters(world.uncoveredParameters)),
			("uncoveredRootParameters", uncoveredRootParameters(tree), uncoveredRootParameters(world)),
			("sharedValueDocumentation", tree.sharedValueDocumentation.joined(separator: "; "), world.sharedValueDocumentation.joined(separator: "; ")),
			("onlyIfAvailableOverrides", onlyIfAvailableOverrides(tree), onlyIfAvailableOverrides(world)),
			("renamesByLabelAndType", names(tree.renamesByLabelAndType), names(world.renamesByLabelAndType)),
			("uncoveredParameterNamesByLabelAndType", names(tree.uncoveredParameterNamesByLabelAndType), names(world.uncoveredParameterNamesByLabelAndType)),
			("signatureTypesDeclaredEscaping", tree.typesDeclaredEscaping.map(\.asSource).sorted().joined(separator: ", "), world.typesDeclaredEscaping.map(\.asSource).sorted().joined(separator: ", ")),
			("lazilyInstantiatedBindings", lazilyInstantiatedBindings(tree), lazilyInstantiatedBindings(world)),
			("lazilyInstantiatedBindingNamesByLabelAndType", names(tree.lazilyInstantiatedBindingNamesByLabelAndType), names(world.lazilyInstantiatedBindingNamesByLabelAndType)),
			("signatureNamesDeclaredInBuilderFunctions", tree.namesDeclaredInBuilderFunctions.sorted().joined(separator: ", "), world.namesDeclaredInBuilderFunctions.sorted().joined(separator: ", ")),
			("unavailableDependencyOverrideNames", unavailableDependencyOverrideNames(tree), unavailableDependencyOverrideNames(world)),
			("builders", builders(tree), builders(world)),
		]
		return projections.map { MockTreeNamesReport.Field(field: $0.field, tree: $0.tree, world: $0.world) }
	}

	/// What the mock root of `instantiable`, whose `mock()` takes `signature` and whose level's nodes are `rootLevelNodes` in
	/// build order, binds, by the one rule the walk and node records' acceptance read
	/// (`MockLowering.rootLevelNames(of:besideNamesTaken:renamesAbove:)`, `MockLowering.rootBindings(of:instantiable:signature:nodeProperties:bodyIndent:)`,
	/// `MockLowering.bindsOnlyNodesBesideNames(of:signature:callsBindNothing:)`): a root the world answers makes no call, so
	/// its calls bind nothing.
	static func rootLevel(of instantiable: Instantiable, signature: MockLowering.RootSignature, rootLevelNodes: [MockLowering.LevelNode]) -> (names: MockLowering.RootLevelNames, bindsOnlyNodes: Bool) {
		let names = MockLowering.rootLevelNames(of: rootLevelNodes, besideNamesTaken: MockLowering.RootLevelNamesTaken(of: signature), renamesAbove: MockLowering.rootRenamesAbove(of: instantiable, signature: signature))
		let bindings = MockLowering.rootBindings(of: names, instantiable: instantiable, signature: signature, nodeProperties: MockLowering.nodeProperties(of: rootLevelNodes), bodyIndent: "")
		return (names, MockLowering.bindsOnlyNodes(besideNames: MockLowering.bindsOnlyNodesBesideNames(of: instantiable, signature: signature, callsBindNothing: true), bindings: bindings))
	}

	/// Every field of what the root's level binds in the tree, `tree`, beside the same field read from the world, `world`
	/// (`rootLevel(of:signature:rootLevelNodes:)`), each projected to text.
	static func fields(of tree: (names: MockLowering.RootLevelNames, bindsOnlyNodes: Bool), besideThoseOf world: (names: MockLowering.RootLevelNames, bindsOnlyNodes: Bool)) -> [MockTreeNamesReport.Field] {
		func names(_ namesByLabelAndType: [String: [TypeDescription: String]]) -> String {
			namesByLabelAndType.flatMap { label, names in names.map { "\(label): \($0.key.asSource) -> \($0.value)" } }.sorted().joined(separator: "; ")
		}
		return [
			MockTreeNamesReport.Field(field: "rootNamesApart", tree: names(tree.names.namesApart), world: names(world.names.namesApart)),
			MockTreeNamesReport.Field(field: "rootPropertyNodeBindingNames", tree: tree.names.propertyNodeBindingNames.sorted().joined(separator: ", "), world: world.names.propertyNodeBindingNames.sorted().joined(separator: ", ")),
			MockTreeNamesReport.Field(field: "bindsOnlyNodes", tree: "\(tree.bindsOnlyNodes)", world: "\(world.bindsOnlyNodes)"),
		]
	}

	/// Every field of the plan of a public mock its module stores for its callers, `tree`, computed from its tree, beside the
	/// same field of `world`, computed from its world with no tree
	/// (`ScopeGenerator.publicMockPlan(of:parameters:parameterNames:rootLevelProperties:builtInstantiables:treePropertyNodes:context:)`),
	/// each projected to text: its guard, which hashes its signature, its tiers, and each parameter with its access.
	static func fields(of tree: PublicMockPlan, besideThoseOf world: PublicMockPlan) -> [MockTreeNamesReport.Field] {
		func parameters(_ parameters: [PublicMockParameter]) -> String {
			parameters.map { "\($0.name): \($0.typeSource) = \($0.defaultSource ?? "none") \($0.access)" }.joined(separator: "; ")
		}
		return [
			MockTreeNamesReport.Field(field: "publicMockGuardTypeName", tree: tree.guardTypeName, world: world.guardTypeName),
			MockTreeNamesReport.Field(field: "publicMockTiers", tree: tree.tiers.map { "\($0)" }.joined(separator: ", "), world: world.tiers.map { "\($0)" }.joined(separator: ", ")),
			MockTreeNamesReport.Field(field: "publicMockParameters", tree: parameters(tree.parameters), world: parameters(world.parameters)),
			MockTreeNamesReport.Field(field: "publicMockNoTierParameters", tree: parameters(tree.noTierParameters), world: parameters(world.noTierParameters)),
		]
	}

	/// What the public mock of `instantiable` reads of the declarations its tree builds its types from, from the tree's
	/// nodes, `tree`, beside the same read from the world's, `world`, each projected to text: the modules of each label's
	/// receivers, which its plan admits (`ScopeGenerator.receiverModules(ofTypesBuiltFrom:context:)`), and its receivers in
	/// tree order, which its findings name (`ScopeGenerator.treeReceivers(ofTypesBuiltFrom:mockedType:)`).
	static func fields(ofPublicMock instantiable: Instantiable, treeBuiltFrom tree: [Instantiable], worldBuiltFrom world: [Instantiable], context: PublicMockContext) -> [MockTreeNamesReport.Field] {
		func receiverModules(_ instantiables: [Instantiable]) -> String {
			ScopeGenerator.receiverModules(ofTypesBuiltFrom: instantiables, context: context)
				.map { label, modules in "\(label): \(modules.map { $0 ?? "none" }.sorted().joined(separator: ", "))" }
				.sorted()
				.joined(separator: "; ")
		}
		func receivers(_ instantiables: [Instantiable]) -> String {
			ScopeGenerator.treeReceivers(ofTypesBuiltFrom: instantiables, mockedType: instantiable)
				.map { "\($0.declaringType.asSource) \($0.dependency.property.asSource)" }
				.joined(separator: "; ")
		}
		return [
			MockTreeNamesReport.Field(field: "publicMockReceiverModules", tree: receiverModules(tree), world: receiverModules(world)),
			MockTreeNamesReport.Field(field: "publicMockTreeReceivers", tree: receivers(tree), world: receivers(world)),
		]
	}

	/// The report of the public mock of `instantiable` that its tree's findings, `treeFindings`, keep from being generated, so
	/// that it is lowered with no report of its own (`report(of:tree:inputs:childrenInBuildOrder:rootLevelNodes:signature:flatParameterMockDefaults:worldRoot:promotion:publicMockContext:)`),
	/// beside the findings its world answers with no tree, `worldRoot` its world's root and `received` what its promotion
	/// binds: a type narrower than `public`, an enclosing one, or the required parameters no `public` tier can take
	/// (`ScopeGenerator.publicMockParameterFindings(of:parameters:builtInstantiables:context:)`). A world that answers holds
	/// no hole, so no hole's site is bound apart.
	static func findingsReport(
		of instantiable: Instantiable,
		treeFindings: [PublicMockFinding],
		flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		worldRoot: ConstructionScope,
		received: Set<Property>,
		context: PublicMockContext,
	) -> MockTreeNamesReport {
		func diagnostics(_ findings: [PublicMockFinding]) -> String {
			findings.flatMap(\.sourceDiagnostics).map(\.description).joined(separator: "; ")
		}
		let world = TypeFactsGraph(root: worldRoot, forMockGeneration: true)
		var declarationVisits = 0
		switch MockTreeNamesFromWorld.answerWithInputs(of: instantiable, world: world, spelledAs: received, declarationVisits: &declarationVisits) {
		case let .answered(names, inputs, _):
			let worldFindings = ScopeGenerator.publicMockEnclosingTypeFindings(of: instantiable, context: context) ?? ScopeGenerator.publicMockParameterFindings(
				of: instantiable,
				parameters: ScopeGenerator.mockRootParameters(instantiable: instantiable, mockDefaults: flatParameterMockDefaults, treeNames: names.names, inputs: inputs),
				builtInstantiables: MockTreeNamesFromWorld.builtInstantiables(ofWorld: world),
				context: context,
			)
			return MockTreeNamesReport(
				root: instantiable.concreteInstantiable.asSource,
				refusal: nil,
				fields: [MockTreeNamesReport.Field(field: "publicMockFindings", tree: diagnostics(treeFindings), world: diagnostics(worldFindings))],
				declarationVisits: declarationVisits,
			)
		case let .refused(refusal):
			return MockTreeNamesReport(root: instantiable.concreteInstantiable.asSource, refusal: refusal.rawValue, fields: [], declarationVisits: declarationVisits)
		}
	}

	/// The report of the mocked type `instantiable`, whose tree's names are `tree`, whose generator's other inputs to
	/// `mockRootParameters(instantiable:mockDefaults:treeNames:inputs:)` are `inputs`, whose root builds its children in
	/// `childrenInBuildOrder`, and whose signature the generator lowered as `signature` with `flatParameterMockDefaults`,
	/// against its world's answer and the signature that answer lowers with no generator. `promotion` is what
	/// `createMockRootScopeGenerator` decided of the root before its tree was built.
	static func report(
		of instantiable: Instantiable,
		tree: ScopeGenerator.TreeNames,
		inputs: MockRootParameterInputs,
		childrenInBuildOrder: [Property],
		rootLevelNodes: [MockLowering.LevelNode],
		signature: MockLowering.RootSignature,
		flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		worldRoot: ConstructionScope,
		promotion: MockRootPromotion,
		publicMockContext: PublicMockContext? = nil,
	) -> MockTreeNamesReport {
		var declarationVisits = 0
		let worldGraph = TypeFactsGraph(root: worldRoot, forMockGeneration: true)
		switch MockTreeNamesFromWorld.answerWithInputs(of: instantiable, world: worldGraph, spelledAs: promotion.received, declarationVisits: &declarationVisits) {
		case let .answered(world, worldInputs, worldChildrenInBuildOrder):
			let worldSignature = ScopeGenerator.lowerRootSignature(of: instantiable, flatParameterMockDefaults: flatParameterMockDefaults, tree: world, inputs: worldInputs)
			var comparedFields = fields(of: tree, besideThoseOf: world)
			comparedFields.append(contentsOf: fields(of: inputs, besideThoseOf: worldInputs, childrenInBuildOrder: (childrenInBuildOrder, worldChildrenInBuildOrder)))
			comparedFields.append(contentsOf: fields(of: signature, besideThoseOf: worldSignature))
			// What the root's level binds, which node records' acceptance reads (`bindsOnlyNodes`).
			comparedFields.append(contentsOf: fields(
				of: rootLevel(of: instantiable, signature: signature, rootLevelNodes: rootLevelNodes),
				besideThoseOf: rootLevel(of: instantiable, signature: worldSignature, rootLevelNodes: MockLowering.rootLevelNodes(ofWorld: worldGraph)),
			))
			if let publicMockContext {
				// What a public mock's plan and findings read of the types its tree builds, and the findings.
				let worldBuiltFrom = MockTreeNamesFromWorld.builtInstantiables(ofWorld: worldGraph)
				comparedFields.append(contentsOf: fields(
					ofPublicMock: instantiable,
					treeBuiltFrom: tree.names.propertyNodes.map(\.instantiable),
					worldBuiltFrom: worldBuiltFrom,
					context: publicMockContext,
				))
				func findings(_ parameters: ScopeGenerator.MockRootParameters, builtFrom instantiables: [Instantiable]) -> String {
					ScopeGenerator.publicMockParameterFindings(of: instantiable, parameters: parameters, builtInstantiables: instantiables, context: publicMockContext)
						.flatMap(\.sourceDiagnostics)
						.map(\.description)
						.joined(separator: "; ")
				}
				let treeParameters = ScopeGenerator.mockRootParameters(instantiable: instantiable, mockDefaults: flatParameterMockDefaults, treeNames: tree.names, inputs: inputs)
				let worldParameters = ScopeGenerator.mockRootParameters(instantiable: instantiable, mockDefaults: flatParameterMockDefaults, treeNames: world.names, inputs: worldInputs)
				var worldRootLevelProperties = [Property]()
				for case let .property(property, isUnavailableDependency: false) in MockLowering.rootLevelNodes(ofWorld: worldGraph) {
					worldRootLevelProperties.append(property)
				}
				comparedFields.append(contentsOf: fields(
					of: ScopeGenerator.publicMockPlan(of: instantiable, parameters: treeParameters, parameterNames: ScopeGenerator.mockRootParameterNames(of: treeParameters), context: publicMockContext),
					besideThoseOf: ScopeGenerator.publicMockPlan(
						of: instantiable,
						parameters: worldParameters,
						parameterNames: ScopeGenerator.mockRootParameterNames(of: worldParameters),
						rootLevelProperties: worldRootLevelProperties,
						builtInstantiables: worldBuiltFrom,
						treePropertyNodes: [],
						context: publicMockContext,
					),
				))
				comparedFields.append(MockTreeNamesReport.Field(
					field: "publicMockParameterFindings",
					tree: findings(treeParameters, builtFrom: tree.names.propertyNodes.map(\.instantiable)),
					world: findings(worldParameters, builtFrom: worldBuiltFrom),
				))
			}
			return MockTreeNamesReport(root: instantiable.concreteInstantiable.asSource, refusal: nil, fields: comparedFields, declarationVisits: declarationVisits)
		case let .refused(refusal):
			return MockTreeNamesReport(root: instantiable.concreteInstantiable.asSource, refusal: refusal.rawValue, fields: [], declarationVisits: declarationVisits)
		}
	}
}

/// One mock root's comparison (`MockTreeNamesObservation`).
public struct MockTreeNamesReport: Sendable {
	/// A field's value in the tree and in the world, each projected to text.
	public struct Field: Sendable, Equatable {
		public let field: String
		public let tree: String
		public let world: String
	}

	/// The mocked type.
	public let root: String
	/// Why the world refused to answer (`MockTreeNamesFromWorld.Refusal`), or `nil` where it answered.
	public let refusal: String?
	/// Every field compared, in a fixed order, empty where the world refused.
	public let fields: [Field]
	/// How many declarations the world's walks visited (`MockTreeNamesFromWorld.answerWithInputs(of:world:spelledAs:declarationVisits:)`).
	public let declarationVisits: Int

	/// The fields whose two values differ.
	public var differences: [Field] {
		fields.filter { $0.tree != $0.world }
	}

	/// The world's value of `field`, or `nil` where the world refused.
	public func worldValue(of field: String) -> String? {
		fields.first { $0.field == field }?.world
	}
}
