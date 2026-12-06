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
/// is closed on by the tree where the world holds no edge back, so beneath it the tree builds less than the world: the
/// labels and builder function names it leaves out are its twin's type's, which the tree builds beneath the other twin,
/// and a root that holds one is refused where a name reads beneath it (`Refusal.twin`). Field by field:
/// - Which declarations the tree builds: those the root reaches, since the shortest path to one repeats nothing.
///   `builderFunctionNames` and `namesDeclaredInBuilderFunctions` are what the built declarations and the closers
///   declare, and a closer repeats a built declaration, so each is one visit per reached declaration.
/// - "First met in a walk of the tree in generation order" (the uncovered dependencies, and the `nil`-bound ones outside
///   every `@Sendable` function) is the order a depth-first walk in generation order with a visited set first visits each
///   declaration: the tree's walk meets a declaration again either as a closer, which the walk skips as visited, or
///   beneath a declaration already visited, whose subtree's first meetings are behind it.
/// - Inside a `@Sendable` builder function: a walk of (declaration, inside-`@Sendable`) states gives the states some
///   path of the world reaches. Where no `Sendable` wrapper is on a cycle, a path that reaches a state reaches it
///   without repeating a declaration (cutting a repeated stretch removes no `Sendable` edge, which would be on a cycle),
///   and a builder function is `@Sendable` exactly where its wrapper is (a closer can make one `@Sendable` only from
///   inside a `@Sendable` function on its cycle). A component every cycle of which passes a `Sendable` wrapper is
///   `@Sendable` from the first of its declarations a path builds on: the path holds no other declaration of the
///   component, so the tree builds a cycle from that declaration back to it, which passes a `Sendable` wrapper, and the
///   closer that ends it makes that declaration's builder function `@Sendable` (`ScopeGenerator.buildsInSendableFunction`).
///   So every declaration of such a component is reached inside a `@Sendable` function, on every path. A component that
///   holds a `Sendable` wrapper and also a cycle that passes none is refused (`sendableCycle`) where a name reads whether
///   it is inside a `@Sendable` function: whether the first of its declarations a path builds is `@Sendable` depends on
///   that path.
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
		/// A public mock's root, refused unless the caller answers it (`answersPublicMockRoot`): the tree names comparison
		/// (`answerWithInputs(of:world:spelledAs:declarationVisits:)`), and a public mock's plan read from its world, whose
		/// holes' builders its facts shape (`DependencyTreeGenerator.publicMockBuilders(of:unbuilt:mockDefaults:publicMockContext:recordFacts:)`).
		/// A hole's site is a place its tree builds nothing beneath (`Children.sites`).
		case publicMockRoot
		/// A call of a seam, or a fill whose tree holds a call or a fill of its own: the places the tree reads from its
		/// generator, which the world does not hold. A call of another module's public mock that fills builders is answered
		/// (`filledFamilies`), with the places inside its fills (`FillTreeNames`), and so is one that passes builders up
		/// (`passedUpBuilderFamilies`), and one that does both, but in a public mock, whose builders for those places only its tree shapes.
		case callOrPlace
		/// A declaration whose cycle identity another declaration of the world shares (a value and a lazy wrapper of one
		/// label and type): the tree closes a cycle on the other declaration, which the world holds no edge to, where a name
		/// reads beneath it: an uncovered dependency beneath the root, a property bound to `nil` inside a `@Sendable`
		/// function, or a call that fills builders.
		case twin
		/// A `Sendable` wrapper on a cycle whose component also holds a cycle that passes no `Sendable` wrapper: a
		/// cycle-closing node beneath the wrapper makes the builder functions it refers to `@Sendable` on some paths and not
		/// on others (`ScopeGenerator.buildsInSendableFunction`), where a name reads which: an uncovered dependency beneath
		/// the root, a property bound to `nil` inside a `@Sendable` function, or a call that fills builders.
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
			let inputs = rootInputs(ofWorld: world, spelledAs: received, surfacedByPublicMockCalls: nil)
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
		/// The sites: the properties of holes, which a builder `mock()` takes binds, and of the children bound to `nil`, in
		/// generation order (`MockTreeNames.rootHoleSiteProperties` at the root). Nothing beneath a hole is built.
		var sites = [Property]()
		/// The labels of every child property, built, a hole's site, or bound to `nil`.
		var labels = Set<String>()
	}

	/// What the trees of the fills of one call that fills every builder declare, as the tree reads them
	/// (`ScopeGenerator.fillPlaces(insideSendableFunction:)`): the labels their types declare, each fill's own property's
	/// among them, and the places inside them, each a dependency a type of those trees instantiates that no declaration
	/// fulfills, which a builder `mock()` takes builds (`ScopeGenerator.FillPlace`). A few labels and places per type of
	/// the fills' trees, held by a root's reach while its names are read, and by the module's answer for each call
	/// (`MockWorldsGraph.fillTreeNamesByCall`) while its mock roots are named.
	struct FillTreeNames: Sendable {
		/// A place inside a fill, where the call that passes the fill is made outside every `@Sendable` function: a call made
		/// inside one builds every place of its fills inside one too.
		struct Place: Sendable {
			/// The scope record of the type that instantiates the place, which stands for the tree's generator of that type:
			/// no reader of the world's names looks a place up by it (`ScopeGenerator.FillPlace.generator`).
			let record: ObjectIdentifier
			let dependency: Dependency
			/// Whether the place is bound inside a `@Sendable` function of the fill's: the fill's own, or a builder function
			/// in it or around the type that instantiates it.
			let isInsideSendableFunction: Bool
		}

		var labels = Set<String>()
		/// The places, in the order the fills' trees are generated, each type's in its declaration order, each type once
		/// inside and once outside a `@Sendable` function at most.
		var places = [Place]()

		/// The places as the tree lists them for a call made inside a `@Sendable` function where `isCallInsideSendableFunction`
		/// is set, numbered on from `first`.
		func fillPlaces(isCallInsideSendableFunction: Bool, numberedFrom first: Int) -> [ScopeGenerator.FillPlace] {
			places.enumerated().map { index, place in
				ScopeGenerator.FillPlace(generator: place.record, dependency: place.dependency, isInsideSendableFunction: isCallInsideSendableFunction || place.isInsideSendableFunction, order: first + index)
			}
		}
	}

	/// The declarations a walk of fills' trees has visited, inside and outside a `@Sendable` function, for the call it walks
	/// now: each call's walk visits each declaration at most once in each state, and no array is cleared between calls. Two
	/// stamps per declaration of the world, held for one root's reach or one module's answers.
	struct FillTreeVisits {
		init(declarationCount: Int) {
			outsideStamps = [Int](repeating: 0, count: declarationCount)
			insideStamps = [Int](repeating: 0, count: declarationCount)
		}

		private var outsideStamps: [Int]
		private var insideStamps: [Int]
		private var stamp = 0

		/// Starts the walk of another call's fills.
		mutating func startCall() {
			stamp += 1
		}

		/// Whether `declaration` is visited for the first time in this call's walk in the state `isInsideSendableFunction`,
		/// which it then is.
		mutating func visit(_ declaration: DeclarationID, isInsideSendableFunction: Bool) -> Bool {
			let index = Int(declaration)
			if isInsideSendableFunction {
				guard insideStamps[index] != stamp else { return false }
				insideStamps[index] = stamp
			} else {
				guard outsideStamps[index] != stamp else { return false }
				outsideStamps[index] = stamp
			}
			return true
		}
	}

	/// What the trees of the fills `call` passes declare (`FillTreeNames`), or `nil` where a fill's tree holds what the
	/// world's names do not answer: a call, or a fill of one. The fills' trees are walked as the tree generates them, depth first, each type's children in the order
	/// its declaration lists them, each declaration once inside and once outside a `@Sendable` function at most. `world` is a
	/// world built whole: a top graph ends a fill's tree at each frontier.
	static func fillTreeNames(of call: DeclarationID, in world: TypeFactsGraph, visits: inout FillTreeVisits, declarationVisits: inout Int) -> FillTreeNames? {
		func isCall(_ construction: TypeFactsConstruction) -> Bool {
			switch construction {
			case .publicMockCall, .seamCall, .fill:
				true
			case .initializer, .handWrittenMock, .constructionFunction:
				false
			}
		}
		visits.startCall()
		var names = FillTreeNames()
		// A stack of its own, since a fill's tree can be as deep as the module has types, each node's children pushed in
		// reverse so that they are visited in order. A fill's own declaration is built as a fill, in the `@Sendable` function
		// it opens where it opens one; every declaration beneath it is built as its type is.
		var pending = [(declaration: DeclarationID, isFill: Bool, isInsideSendableFunction: Bool)]()
		for edge in world.edgeFacts(from: call).reversed() where edge.isFill {
			pending.append((edge.child, true, edge.opens.isSendable))
		}
		while let (declaration, isFill, isInsideSendableFunction) = pending.popLast() {
			guard visits.visit(declaration, isInsideSendableFunction: isInsideSendableFunction) else { continue }
			declarationVisits += 1
			guard isFill ? world.construction(of: declaration) == .fill : !isCall(world.construction(of: declaration)) else { return nil }
			if let property = world.property(of: declaration) {
				names.labels.insert(property.label)
			}
			var builtLabels = Set<String>()
			var children = [(declaration: DeclarationID, isInsideSendableFunction: Bool)]()
			for edge in world.edgeFacts(from: declaration) {
				guard !edge.isFill else { return nil }
				if let property = world.property(of: edge.child) {
					builtLabels.insert(property.label)
				}
				children.append((edge.child, isInsideSendableFunction || edge.opens.isSendable))
			}
			// A dependency its type instantiates that no child builds, spelled as a hole can be, is a place, which the type binds
			// from a builder `mock()` takes; one spelled as no hole can be is production's error, which the module reports
			// before any mock is named (`holesFilled`).
			for dependency in world.scope(of: declaration).instantiable.dependencies {
				names.labels.insert(dependency.property.label)
				guard dependency.source.isInstantiated, !builtLabels.contains(dependency.property.label), DependencyTreeGenerator.canBeHole(dependency) else { continue }
				names.places.append(FillTreeNames.Place(record: ObjectIdentifier(world.scope(of: declaration).identity), dependency: dependency, isInsideSendableFunction: isInsideSendableFunction))
			}
			pending.append(contentsOf: children.reversed().map { ($0.declaration, false, $0.isInsideSendableFunction) })
		}
		return names
	}

	/// The children `declaration`, whose type declares `dependencies`, builds in `world`, as the tree generates them.
	private static func children(of declaration: DeclarationID, declaredBy dependencies: [Dependency], in world: TypeFactsGraph) -> Children {
		var candidates = [(declaration: DeclarationID, property: Property, generationIndex: Int32, isUnavailable: Bool, isHole: Bool)]()
		// A fill is no child of the call that passes it: the call is a leaf of the tree's names, and its fills' trees are
		// read apart (`fillTreeNames(of:in:visits:declarationVisits:)`).
		for edge in world.edgeFacts(from: declaration) where !edge.isFill {
			guard world.kind(of: edge.child) != .alias, let property = world.property(of: edge.child) else { continue }
			candidates.append((edge.child, property, edge.buildPosition, world.scope(of: edge.child).isUnavailableDependency, world.kind(of: edge.child) == .hole))
		}
		candidates.sort { $0.generationIndex < $1.generationIndex }
		var result = Children()
		var listed = Set<Property>()
		// A child that lists a property a sibling before it lists is never built (`orderedPropertiesToGenerate`).
		for candidate in candidates where listed.insert(candidate.property).inserted {
			result.labels.insert(candidate.property.label)
			if candidate.isHole {
				result.sites.append(candidate.property)
			} else if candidate.isUnavailable {
				result.unavailable.append(candidate.property)
				result.sites.append(candidate.property)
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

	/// The names of `instantiable`'s mock's tree, read from `world`, a mock root's world or its world's top graph, whose
	/// frontiers' builder function names and declared labels `nameListReader` reads beneath each frontier from the mock
	/// worlds' shared graph (`MockWorldsTreeNameListReader`), starting the root's reads; `nil` for a world with no frontier.
	/// - Parameters:
	///   - declarationVisits: Incremented once for each declaration a walk visits, which a test reads to show the work
	///     grows with the world rather than with the tree's paths.
	///   - answersPublicMockRoot: Whether a public mock's root is answered rather than refused: only the tree names
	///     comparison reads one (`MockTreeNamesObservation`), since a public mock keeps its tree for its plan and its body.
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
		switch Self.reach(of: instantiable, world: world, from: world.rootDeclaration, visits: &reachVisits, fillVisits: &fillVisits, fillTreeNamesByCall: nameListReader?.fillTreeNamesByCall ?? [:], callParts: nameListReader?.callParts ?? MockWorldsCallParts()) {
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
		var builtAtRoot = Set(rootChildren.sites)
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
		// The calls that fill builders, in the order the walk first meets each inside and outside a `@Sendable` function.
		var filledCalls = [(call: PublicMockCall, record: ObjectIdentifier, isInsideSendableFunction: Bool)]()
		// The places inside those calls' fills, call by call, as the tree lists them (`ScopeGenerator.FillPlace`).
		var fillPlaces = [ScopeGenerator.FillPlace]()
		// The family of each builder a call that passes builders up passes, by the property its leaf receives it as.
		var passedUpBuilderFamilies = [Property: MockLowering.PassedUpBuilderFamily]()
		// Whether a call that fills some builders and passes the others up is reached.
		var reachesCallThatFillsAndPassesUpBuilders = false
		var visits = rootChildren.built.reversed().map { (declaration: $0.declaration, isInside: $0.property.propertyType.isSendable || reach.isInSendableCycle[Int($0.declaration)]) }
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
			let isCallThatFillsAndPassesUpBuilders = Self.isCallThatFillsAndPassesUpBuilders(visit.declaration, in: world)
			reachesCallThatFillsAndPassesUpBuilders = reachesCallThatFillsAndPassesUpBuilders || isCallThatFillsAndPassesUpBuilders
			if Self.isCallThatFillsEveryBuilder(visit.declaration, in: world) || isCallThatFillsAndPassesUpBuilders, let call = world.scope(of: visit.declaration).publicMockCall {
				filledCalls.append((call, ObjectIdentifier(world.scope(of: visit.declaration).identity), visit.isInside))
				fillPlaces += reach.fillTreeNamesByCall[visit.declaration]?.fillPlaces(isCallInsideSendableFunction: visit.isInside, numberedFrom: fillPlaces.count) ?? []
			}
			if Self.isCallThatPassesUpEveryBuilder(visit.declaration, in: world) || isCallThatFillsAndPassesUpBuilders, let call = world.scope(of: visit.declaration).publicMockCall {
				MockLowering.PassedUpBuilderFamily.add(passedUpBy: call, receivedBy: world.scope(of: visit.declaration).instantiable.dependencies, capturesSendably: visit.isInside, to: &passedUpBuilderFamilies)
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
				// Its builder function names and declared labels are read once the walk ends, each declaration beneath the root's
				// frontiers once.
				if let sharedDeclaration = beneath.sharedDeclaration {
					nameListReader?.read(beneath: sharedDeclaration)
				}
				for uncovered in beneath.uncoveredDependencies where dependencyByProperty[uncovered.dependency.property] == nil {
					properties.append(uncovered.dependency.property)
					dependencyByProperty[uncovered.dependency.property] = uncovered.dependency
				}
				// Inside a `@Sendable` function where the walk enters the frontier inside one, or where the subtree builds it in one.
				propertiesInstantiatedInSendableFunction.formUnion(beneath.uncoveredDependencies.lazy.filter { visit.isInside || $0.isInstantiatedInSendableFunctionBeneath }.map(\.dependency.property))
				if !visit.isInside {
					for property in beneath.unavailablePropertiesOutsideSendableFunctions where !unavailableProperties.contains(property) {
						unavailableProperties.append(property)
					}
				}
			}
			visits.append(contentsOf: childrenOf(visit.declaration).built.reversed().map { child in
				(declaration: child.declaration, isInside: visit.isInside || child.property.propertyType.isSendable || reach.isInSendableCycle[Int(child.declaration)])
			})
		}

		if let namesBeneathFrontiers = nameListReader?.namesRead() {
			builderFunctionNames.formUnion(namesBeneathFrontiers.builderFunctionNames)
			namesDeclaredInBuilderFunctions.formUnion(namesBeneathFrontiers.namesDeclaredInBuilderFunctions)
		}

		// Whether a builder function around a creator declares the dependency's label on some path that repeats no
		// declaration. The root's level declares in no builder function. Only the labels of uncovered dependencies are kept.
		var uncoveredLabels = Set<String>()
		// Whether a declaration beneath the root binds a property to `nil` inside a `@Sendable` builder function.
		var bindsUnavailableProperty = false
		for declaration in reached where declaration != 0 {
			for dependency in uncoveredDependencies(of: declaration) {
				uncoveredLabels.insert(dependency.property.label)
			}
			for uncovered in world.frontierTreeNames(of: declaration)?.uncoveredDependencies ?? [] {
				uncoveredLabels.insert(uncovered.dependency.property.label)
			}
			bindsUnavailableProperty = bindsUnavailableProperty
				|| !childrenOf(declaration).unavailable.isEmpty
				|| world.frontierTreeNames(of: declaration)?.unavailablePropertiesOutsideSendableFunctions.isEmpty == false
		}
		// A `Sendable` wrapper on a cycle leaves to the tree which builder functions are `@Sendable`, and a twin leaves to it
		// where it closes a cycle on the other twin. The names read either only for an uncovered dependency beneath the root, a
		// property bound to `nil` inside a `@Sendable` function, and a call that fills builders (a call that passes one up is
		// refused already, `Refusal.callOrPlace`): each other name is a label or a builder function name of a type the tree
		// builds, which a twin's type builds again beneath the other twin. A root whose world holds none of them names the
		// same whatever the tree makes `@Sendable` or closes.
		let namesReadPaths = !uncoveredLabels.isEmpty || bindsUnavailableProperty || !filledCalls.isEmpty
		if reach.holdsSendableWrapperOnCycle, namesReadPaths {
			return .refused(.sendableCycle)
		}
		if reach.holdsTwin, namesReadPaths {
			return .refused(.twin)
		}
		var hiddenProperties = Set<Property>()
		if !uncoveredLabels.isEmpty {
			switch hidden(
				in: built,
				uncoveredLabels: uncoveredLabels,
				dependenciesOf: dependencies(of:),
				uncoveredDependenciesOf: uncoveredDependencies(of:),
				uncoveredBeneathFrontier: { world.frontierTreeNames(of: $0)?.uncoveredDependencies ?? [] },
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
			for uncovered in world.frontierTreeNames(of: declaration)?.uncoveredDependencies ?? [] {
				for creatingType in uncovered.creatingTypes where !(creatingTypesByProperty[uncovered.dependency.property]?.contains(creatingType) ?? false) {
					creatingTypesByProperty[uncovered.dependency.property, default: []].append(creatingType)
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
		// A public mock takes a builder for each place inside its calls' fills and each builder its calls pass up, which only
		// its tree shapes (`DependencyTreeGenerator.publicMockBuilders(of:unbuilt:mockDefaults:publicMockContext:recordFacts:)`
		// shapes its own hole sites alone), and so does one whose call fills some builders and passes the others up, whose
		// level functions only its tree lays out, so such a root keeps its tree.
		guard instantiable.generateMock != .public || (fillPlaces.isEmpty && passedUpBuilderFamilies.isEmpty && !reachesCallThatFillsAndPassesUpBuilders) else { return .refused(.callOrPlace) }
		var names = ScopeGenerator.MockTreeNames(
			rootProperties: rootChildren.built.map(\.property),
			mockedTypeUncoveredDependencies: mockedTypeUncoveredDependencies,
			uncoveredDependencies: uncoveredDependencies,
			namesDeclaredInBuilderFunctions: namesDeclaredInBuilderFunctions,
			builderFunctionNames: builderFunctionNames,
		)
		names.unavailableDependencyProperties = unavailableProperties
		names.rootHoleSiteProperties = rootChildren.sites
		names.passedUpBuilderFamilies = passedUpBuilderFamilies
		if !filledCalls.isEmpty {
			names.namesDeclaredInFills = namesDeclaredInFills
			names.fillPlaces = fillPlaces
			// A root whose one filled call the module's roots share holds the lists the driver made for the call.
			if filledCalls.count == 1, let stored = nameListReader?.callParts.filledCallBuilders(ofCallWithRecord: filledCalls[0].record, isInsideSendableFunction: filledCalls[0].isInsideSendableFunction) {
				names.filledFamiliesOfWorld = stored.families
				names.sharedFilledCallBuilders = stored
			} else {
				names.filledFamiliesOfWorld = FilledFamily.families(ofCallsFillingEveryBuilder: filledCalls)
			}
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
	/// `world` is the graph the root's tree is reached in from `start`: the mock worlds' rows graph, from the declaration of
	/// the root's type that builds its children (`MockWorldsCandidacies.rowsDeclaration(of:)`).
	static func reachesBeforeNames(of instantiable: Instantiable, world: TypeFactsGraph, from start: DeclarationID) -> Bool {
		var reachVisits = 0
		var fillVisits = 0
		defer {
			GenerationWork.record(reachVisits, by: .readingMockTreeNamesReach)
		}
		guard case let .reached(reach) = reach(of: instantiable, world: world, from: start, visits: &reachVisits, fillVisits: &fillVisits) else { return false }
		return !reach.holdsSendableWrapperOnCycle && !reach.holdsTwin
	}

	/// The declarations the root of a mock's tree reaches along its built edges, each with its children, and the built edges'
	/// graph, whose components are the tree's cycles; a node of it is named by its position.
	private struct Reach {
		let reached: [DeclarationID]
		let childrenByDeclaration: [Children?]
		let built: OrderedGraph<DeclarationID>
		/// The labels the trees of the fills of each call that fills every builder declare (`MockRootNames.namesDeclaredInFills`).
		let namesDeclaredInFills: Set<String>
		/// What the trees of the fills of each such call declare, by the call (`FillTreeNames`).
		let fillTreeNamesByCall: [DeclarationID: FillTreeNames]
		/// Whether a component of `built` holds a `Sendable` wrapper on a cycle and also a cycle that passes none: a cycle-closing node beneath it makes the builder functions it
		/// refers to `@Sendable` on some paths and not on others (`ScopeGenerator.buildsInSendableFunction`), so that the
		/// names read inside or outside a `@Sendable` function are not the world's to answer (`Refusal.sendableCycle`).
		let holdsSendableWrapperOnCycle: Bool
		/// Whether a declaration reached has a twin (`TypeFactsGraph.twins`): the tree closes a cycle on the other twin, which
		/// the world holds no edge to, so that the names read beneath it are not the world's to answer (`Refusal.twin`).
		let holdsTwin: Bool
		/// Whether each declaration, by its index, is on a component every cycle of which passes a `Sendable` wrapper, so that
		/// every path builds it inside a `@Sendable` function.
		let isInSendableCycle: [Bool]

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

	/// Whether `declaration` is a call of another module's public mock that passes up every builder it takes and fills none:
	/// a leaf the tree names as it names any node, whose leaf receives each builder it passes up (`PassedUpBuilderFamily`).
	private static func isCallThatPassesUpEveryBuilder(_ declaration: DeclarationID, in world: TypeFactsGraph) -> Bool {
		let scope = world.scope(of: declaration)
		return world.construction(of: declaration) == .publicMockCall
			&& !scope.holeArguments.isEmpty
			&& scope.holeArguments.allSatisfy { argument in
				switch argument {
				case .fill: false
				case .passUp: true
				}
			}
	}

	/// Whether `declaration` is a call of another module's public mock that fills some of its builders and passes the others
	/// up: its fills are read as a call's that fills every builder (`filledFamilies`, which skip the builders it passes up),
	/// and its leaf receives each builder it passes up as a call's that passes every builder up (`PassedUpBuilderFamily`).
	private static func isCallThatFillsAndPassesUpBuilders(_ declaration: DeclarationID, in world: TypeFactsGraph) -> Bool {
		guard world.construction(of: declaration) == .publicMockCall else { return false }
		var fills = false
		var passesUp = false
		for argument in world.scope(of: declaration).holeArguments {
			switch argument {
			case .fill: fills = true
			case .passUp: passesUp = true
			}
		}
		return fills && passesUp
	}

	/// A reach, or why the world cannot answer it.
	private enum ReachOutcome {
		case reached(Reach)
		case refused(Refusal)
	}

	/// The reach of the root of `instantiable`'s mock's tree in `world`, each reached declaration's children read once, or
	/// what the world cannot answer that the reach meets: a call or a place, a twin, or a `Sendable` wrapper on a cycle of a
	/// component that also holds a cycle that passes none. Each declaration of a component every cycle of which passes a
	/// `Sendable` wrapper is marked as built inside a `@Sendable` function (`Reach.isInSendableCycle`).
	/// `visits` counts the declarations reached. The reach starts at `start`, the declaration the root's dependencies are
	/// read of: the world's root, or a declaration of the root's type that builds the root's children.
	private static func reach(of instantiable: Instantiable, world: TypeFactsGraph, from start: DeclarationID, visits: inout Int, fillVisits: inout Int, fillTreeNamesByCall answered: [PublicMockCallKey: FillTreeNames] = [:], callParts: MockWorldsCallParts = MockWorldsCallParts()) -> ReachOutcome {
		let declarationCount = world.declarationCount
		var childrenByDeclaration = [Children?](repeating: nil, count: declarationCount)
		func dependencies(of declaration: DeclarationID) -> [Dependency] {
			declaration == start ? instantiable.dependencies : world.scope(of: declaration).instantiable.dependencies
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
		/// What the trees of the fills `call` passes declare (`FillTreeNames`), kept by the call, or `false` where a fill's
		/// tree holds what the world's names do not answer (`fillTreeNames(of:in:visits:declarationVisits:)`).
		var fillTreeVisits = FillTreeVisits(declarationCount: declarationCount)
		var namesDeclaredInFills = Set<String>()
		var fillTreeNamesByCall = [DeclarationID: FillTreeNames]()
		func readsFillTreeNames(of call: DeclarationID) -> Bool {
			// A top graph ends a fill's tree at each frontier, so what a call the module answered once declares is read from
			// that answer (`MockWorldsTreeNameListReader.fillTreeNamesByCall`), which a world built whole gave.
			let names: FillTreeNames
			if !answered.isEmpty, let key = callParts.key(ofCallOf: world.scope(of: call)), let answer = answered[key] {
				fillVisits += 1
				names = answer
			} else if let walked = Self.fillTreeNames(of: call, in: world, visits: &fillTreeVisits, declarationVisits: &fillVisits) {
				names = walked
			} else {
				return false
			}
			namesDeclaredInFills.formUnion(names.labels)
			fillTreeNamesByCall[call] = names
			return true
		}
		var reached = [DeclarationID]()
		var holdsTwin = false
		var isReached = [Bool](repeating: false, count: declarationCount)
		var pending: [DeclarationID] = [start]
		isReached[Int(start)] = true
		while let declaration = pending.popLast() {
			visits += 1
			reached.append(declaration)
			if declaration != start, isCallThatFillsEveryBuilder(declaration) || Self.isCallThatFillsAndPassesUpBuilders(declaration, in: world) {
				guard readsFillTreeNames(of: declaration) else { return .refused(.callOrPlace) }
			} else {
				for edge in world.edgeFacts(from: declaration) {
					// A hole's site is a place, a child that builds nothing beneath it (`Children.sites`).
					guard !edge.isFill, !isCall(world.construction(of: edge.child)) || isCallThatBindsNothing(edge.child) || isCallThatFillsEveryBuilder(edge.child) || Self.isCallThatPassesUpEveryBuilder(edge.child, in: world) || Self.isCallThatFillsAndPassesUpBuilders(edge.child, in: world) else { return .refused(.callOrPlace) }
				}
			}
			let declarationChildren = children(of: declaration, declaredBy: dependencies(of: declaration), in: world)
			childrenByDeclaration[Int(declaration)] = declarationChildren
			for child in declarationChildren.built where !isReached[Int(child.declaration)] {
				// A mock world's top graph holds both twins of every pair its world holds: the mock worlds' table shares no twin of
				// the union of the worlds, nor anything that reaches one (`MockWorldsTable`), so no twin is beneath a frontier.
				holdsTwin = holdsTwin || world.twins[Int(child.declaration)] >= 0
				isReached[Int(child.declaration)] = true
				pending.append(child.declaration)
			}
		}
		var built = OrderedGraph<DeclarationID>(root: start) { (childrenByDeclaration[Int($0)] ?? Children()).built.map(\.declaration) }
		if holdsTwin {
			switch closingTwins(in: built, world: world) {
			case let .some(closedOnByTwin):
				// Each twin every path reaches beneath another of its identity is a closer in the tree, which builds nothing and
				// refers to that twin's builder function: the edges into it go to the twin above it, which the walks' visited
				// sets close as the tree closes the twin, and what only the closer's own edges reached is reached no more.
				if !closedOnByTwin.isEmpty {
					for declaration in reached {
						guard var declarationChildren = childrenByDeclaration[Int(declaration)] else { continue }
						for index in declarationChildren.built.indices {
							if let twinAbove = closedOnByTwin[declarationChildren.built[index].declaration] {
								declarationChildren.built[index].declaration = twinAbove
							}
						}
						childrenByDeclaration[Int(declaration)] = declarationChildren
					}
					built = OrderedGraph<DeclarationID>(root: start) { (childrenByDeclaration[Int($0)] ?? Children()).built.map(\.declaration) }
					reached = reached.filter { built.index(of: $0) != nil }
				}
				holdsTwin = false
			case .none:
				break
			}
		}
		/// The edges from `node` to a node of its own component, each with whether a `Sendable` wrapper builds its target.
		func edgesInsideComponent(of node: Int) -> [(target: Int, isSendable: Bool)] {
			zip(built.edges(from: node), (childrenByDeclaration[Int(built.nodes[node])] ?? Children()).built).compactMap { target, child in
				built.componentByNode[Int(target)] == built.componentByNode[node] ? (Int(target), child.property.propertyType.isSendable) : nil
			}
		}
		// The components that hold a `Sendable` wrapper on one of their cycles.
		var holdsSendableCycle = [Bool](repeating: false, count: built.componentCount)
		for node in built.nodes.indices {
			for (target, child) in zip(built.edges(from: node), (childrenByDeclaration[Int(built.nodes[node])] ?? Children()).built) where child.property.propertyType.isSendable && built.componentByNode[Int(target)] == built.componentByNode[node] {
				holdsSendableCycle[Int(built.componentByNode[node])] = true
			}
		}
		var isInSendableCycle = [Bool](repeating: false, count: declarationCount)
		var holdsSendableWrapperOnCycle = false
		if holdsSendableCycle.contains(true) {
			// Each such component's edges without its `Sendable` wrappers must leave no cycle, which removing its nodes with
			// no such edge into them, as long as one is left, shows: a node is removed once, after its last such edge.
			var remainingEdgesInto = [Int](repeating: 0, count: built.nodes.count)
			var nodesOfSendableCycles = [Int]()
			for node in built.nodes.indices where holdsSendableCycle[Int(built.componentByNode[node])] {
				nodesOfSendableCycles.append(node)
				for edge in edgesInsideComponent(of: node) where !edge.isSendable {
					remainingEdgesInto[edge.target] += 1
				}
			}
			var removable = nodesOfSendableCycles.filter { remainingEdgesInto[$0] == 0 }
			var removedCount = 0
			while let node = removable.popLast() {
				removedCount += 1
				for edge in edgesInsideComponent(of: node) where !edge.isSendable {
					remainingEdgesInto[edge.target] -= 1
					if remainingEdgesInto[edge.target] == 0 {
						removable.append(edge.target)
					}
				}
			}
			// A component a node of which is left holds a cycle that passes no `Sendable` wrapper.
			var holdsCycleWithoutSendableWrapper = [Bool](repeating: false, count: built.componentCount)
			if removedCount != nodesOfSendableCycles.count {
				for node in nodesOfSendableCycles where remainingEdgesInto[node] > 0 {
					holdsCycleWithoutSendableWrapper[Int(built.componentByNode[node])] = true
				}
			}
			for node in nodesOfSendableCycles {
				if holdsCycleWithoutSendableWrapper[Int(built.componentByNode[node])] {
					holdsSendableWrapperOnCycle = true
				} else {
					isInSendableCycle[Int(built.nodes[node])] = true
				}
			}
		}
		return .reached(Reach(reached: reached, childrenByDeclaration: childrenByDeclaration, built: built, namesDeclaredInFills: namesDeclaredInFills, fillTreeNamesByCall: fillTreeNamesByCall, holdsSendableWrapperOnCycle: holdsSendableWrapperOnCycle, holdsTwin: holdsTwin, isInSendableCycle: isInSendableCycle))
	}

	/// Each twin (`TypeFactsGraph.twins`) of `built`, the world's built edges, that the tree closes on another declaration of
	/// its cycle identity, with the twin it closes on, or `nil` where that may depend on the path. The tree closes a
	/// declaration where a declaration of its identity is above it on the path, so a twin that a twin of its identity
	/// dominates is closed on every path, on the topmost such twin, which no twin of its identity is above. Where one twin
	/// of an identity dominates no other of it, none is above the others on every path: whether one is above another on
	/// some path, closing it there and building it elsewhere, only a walk of paths tells, so the answer is `nil`
	/// (`Refusal.twin`), also where neither reaches the other. One walk of the dominator tree, holding the topmost twin of
	/// each identity on the way down, visits each node once (`GenerationWork.Step.closingTwinsInMockTreeNamesReach`).
	private static func closingTwins(in built: OrderedGraph<DeclarationID>, world: TypeFactsGraph) -> [DeclarationID: DeclarationID]? {
		let nodeCount = built.nodes.count
		let cycleIDs = world.cycleIDs
		let twins = world.twins
		let dominators = TypeFactsGraph.immediateDominators(of: built, followsEdge: { _ in true })
		var dominated = [[Int]](repeating: [], count: nodeCount)
		for node in 0..<nodeCount where node != 0 && dominators[node] >= 0 {
			dominated[dominators[node]].append(node)
		}
		var visits = 0
		defer {
			GenerationWork.record(visits, by: .closingTwinsInMockTreeNamesReach)
		}
		var topmostByIdentity = [CycleID: Int]()
		var identitiesWithTopmost = Set<CycleID>()
		var closedOnByTwin = [DeclarationID: DeclarationID]()
		var frames = [(node: 0, isLeaving: false)]
		while let frame = frames.popLast() {
			let declaration = built.nodes[frame.node]
			let identity: CycleID? = twins[Int(declaration)] >= 0 ? cycleIDs[Int(declaration)] : nil
			guard !frame.isLeaving else {
				if let identity, topmostByIdentity[identity] == frame.node {
					topmostByIdentity[identity] = nil
				}
				continue
			}
			visits += 1
			if let identity {
				if let topmost = topmostByIdentity[identity] {
					closedOnByTwin[declaration] = built.nodes[topmost]
				} else {
					// A second twin of the identity that no twin of it dominates.
					guard identitiesWithTopmost.insert(identity).inserted else { return nil }
					topmostByIdentity[identity] = frame.node
				}
			}
			frames.append((frame.node, true))
			for child in dominated[frame.node].reversed() {
				frames.append((child, false))
			}
		}
		return closedOnByTwin
	}

	/// The uncovered dependencies a builder function around their creators hides, over `built`, the world's built edges:
	/// exact where the labels are declared on no cycle, and `nil` where a declaration on a cycle hides one on some
	/// bound of the paths that repeat no declaration and not on the other. `uncoveredBeneathFrontier` gives what a frontier
	/// of a mock world's top graph leaves uncovered in its subtree, hidden where the subtree hides it or where a label
	/// handed down to the frontier names it: the table shares nothing on or beneath a cycle (`MockWorldsTable`), so no
	/// declaration on a cycle reaches a frontier.
	private static func hidden(
		in built: OrderedGraph<DeclarationID>,
		uncoveredLabels: Set<String>,
		dependenciesOf: (DeclarationID) -> [Dependency],
		uncoveredDependenciesOf: (DeclarationID) -> [Dependency],
		uncoveredBeneathFrontier: (DeclarationID) -> [TypeFactsGraph.FrontierRows.TreeNames.UncoveredDependency],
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
				for uncovered in uncoveredBeneathFrontier(built.nodes[node]) where uncovered.isHiddenBeneath || declaredAroundByComponent[component].contains(uncovered.dependency.property.label) {
					hidden.insert(uncovered.dependency.property)
				}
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
	/// What a mock root's tree names read beneath each declaration of `graph`, the mock worlds' shared graph built for its
	/// rows, by its position there (`TypeFactsGraph.FrontierRows.TreeNames`), so that a world's top graph, which holds a
	/// shared declaration as a leaf, names its root's tree as the world built whole does
	/// (`treeNames(of:world:declarationVisits:nameListReader:answersPublicMockRoot:)`).
	///
	/// One pass over the built edges, each declaration after every declaration it builds: the table shares nothing on or
	/// beneath a cycle (`MockWorldsTable`), so each declaration is a component of its own, and its walk from it is its own
	/// facts, then each child's walk in generation order, each property once. That is the order a depth-first walk with a
	/// visited set meets them in, since what such a walk visited before it reaches a declaration is closed under the edges
	/// it took: the first meetings left are those of the walk from the declaration, in that walk's order. The facts depend
	/// on the subtree alone, never on a world or on the keys a world's call hands a variant, so they are one per shared
	/// declaration. Beside them it returns each declaration's own builder function name, declared labels and built
	/// children (`MockWorldsTreeNameLists`), which a root's walk reads beneath each frontier as a union.
	/// - Parameter declarationVisits: Incremented once per declaration the pass computes.
	static func treeNamesBeneath(eachDeclarationOf graph: TypeFactsGraph, declarationVisits: inout Int) -> (treeNames: [TypeFactsGraph.FrontierRows.TreeNames], lists: MockWorldsTreeNameLists) {
		typealias TreeNames = TypeFactsGraph.FrontierRows.TreeNames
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
		let lists = MockWorldsTreeNameLists(
			names: names,
			ownBuilderFunctionNames: ownBuilderFunctionNames,
			ownNamesDeclaredOffsets: ownNamesDeclaredOffsets,
			ownNamesDeclared: ownNamesDeclared,
			builtChildOffsets: builtChildOffsets,
			builtChildren: builtChildren,
		)
		var membersByComponent = [[Int]](repeating: [], count: built.componentCount)
		for node in built.nodes.indices {
			membersByComponent[Int(built.componentByNode[node])].append(node)
		}
		var treeNamesByDeclaration = [TreeNames](repeating: TreeNames(), count: declarationCount)
		// A component's number is lower than that of every other component that reaches it, so each declaration is computed
		// after every declaration it builds.
		for members in membersByComponent {
			for node in members {
				declarationVisits += 1
				let declaration = built.nodes[node]
				let scope = graph.scope(of: declaration)
				let declarationChildren = childrenByDeclaration[Int(declaration)]
				let dependencies = scope.instantiable.dependencies
				let ownUncovered = dependencies.filter { $0.source.isInstantiated && !declarationChildren.labels.contains($0.property.label) }
				let ownUncoveredLabels = Set(ownUncovered.map(\.property.label))
				// The labels the declaration hides from what it builds: those it declares and does not leave uncovered.
				let declaredLabels = Set(dependencies.map(\.property.label).filter { !ownUncoveredLabels.contains($0) })
				var treeNames = TreeNames()
				var indexByProperty = [Property: Int]()
				func meet(_ uncovered: TreeNames.UncoveredDependency) {
					if let index = indexByProperty[uncovered.dependency.property] {
						treeNames.uncoveredDependencies[index].isHiddenBeneath = treeNames.uncoveredDependencies[index].isHiddenBeneath || uncovered.isHiddenBeneath
						treeNames.uncoveredDependencies[index].isInstantiatedInSendableFunctionBeneath = treeNames.uncoveredDependencies[index].isInstantiatedInSendableFunctionBeneath || uncovered.isInstantiatedInSendableFunctionBeneath
					} else {
						indexByProperty[uncovered.dependency.property] = treeNames.uncoveredDependencies.count
						treeNames.uncoveredDependencies.append(TreeNames.UncoveredDependency(dependency: uncovered.dependency, isHiddenBeneath: uncovered.isHiddenBeneath, isInstantiatedInSendableFunctionBeneath: uncovered.isInstantiatedInSendableFunctionBeneath, creatingTypes: []))
					}
				}
				for dependency in ownUncovered {
					meet(TreeNames.UncoveredDependency(dependency: dependency, isHiddenBeneath: false, isInstantiatedInSendableFunctionBeneath: false, creatingTypes: []))
				}
				treeNames.unavailablePropertiesOutsideSendableFunctions = declarationChildren.unavailable
				for child in declarationChildren.built {
					let isSendable = child.property.propertyType.isSendable
					let beneath = treeNamesByDeclaration[Int(child.declaration)]
					for uncovered in beneath.uncoveredDependencies {
						meet(TreeNames.UncoveredDependency(
							dependency: uncovered.dependency,
							isHiddenBeneath: uncovered.isHiddenBeneath || declaredLabels.contains(uncovered.dependency.property.label),
							isInstantiatedInSendableFunctionBeneath: uncovered.isInstantiatedInSendableFunctionBeneath || isSendable,
							creatingTypes: [],
						))
					}
					// A child built in a `@Sendable` builder function binds to `nil` there nothing the walk outside lists.
					if !isSendable {
						for property in beneath.unavailablePropertiesOutsideSendableFunctions where !treeNames.unavailablePropertiesOutsideSendableFunctions.contains(property) {
							treeNames.unavailablePropertiesOutsideSendableFunctions.append(property)
						}
					}
				}
				// The creating types in declaration order: the declaration's own type, then each child's, its children sorted by
				// declaration index, then generation index.
				let type = scope.instantiable.concreteInstantiable
				for dependency in ownUncovered {
					if let index = indexByProperty[dependency.property] {
						treeNames.uncoveredDependencies[index].creatingTypes.append(type)
					}
				}
				for child in declarationChildren.built.sorted(by: { ($0.declarationIndex, $0.generationIndex) < ($1.declarationIndex, $1.generationIndex) }) {
					for uncovered in treeNamesByDeclaration[Int(child.declaration)].uncoveredDependencies {
						for creatingType in uncovered.creatingTypes {
							if let index = indexByProperty[uncovered.dependency.property], !treeNames.uncoveredDependencies[index].creatingTypes.contains(creatingType) {
								treeNames.uncoveredDependencies[index].creatingTypes.append(creatingType)
							}
						}
					}
				}
				treeNamesByDeclaration[Int(declaration)] = treeNames
			}
		}
		return (treeNamesByDeclaration, lists)
	}

	/// The inputs `world`, a mock root's world, holds for its root: what the root's subtree receives from above it,
	/// the names it declares `@escaping`, and its children in the order the world builds them.
	/// What the subtree receives is the world's rows, what its calls' fills read from above it among them
	/// (`readFromAboveOnlyByFills(at:in:)`), each received property spelled as `bound` spells it, or as the world
	/// spells it where `bound` holds no spelling of it: the properties
	/// `promoteMockRootScope` binds at the mock root (`MockRootPromotion.received`), each in the most explicit
	/// spelling its receivers give, before the tree is built. Only the received properties' spellings reach the signature
	/// (`MockedTypeSpellings` respells them); the required and only-if-available rows are read for membership alone, which
	/// `Property`'s `==` reads without `any`, so they keep the world's spellings.
	/// A root the world answers calls no public mock and is none, so it receives nothing only such a call does and takes no
	/// builder.
	/// `declaration` is the root's declaration in `world`: its root, or, in the mock worlds' rows graph, a declaration of the
	/// root's type that builds the root's children, whose root declares `propertiesToDeclare` (its scope's in a world).
	/// - Parameter surfacedByPublicMockCalls: What only the calls of other modules' public mocks in the root's tree receive,
	///   each a `T? = nil` parameter of the tier a call reaches that nothing in the tree declares, which they pass
	///   (`MockRootPromotionPlan.surfacedByPublicMockCalls`): an internal mock binds an override of each, named apart from its
	///   own. `nil` for the comparison with the tree (`answerWithInputs(of:world:spelledAs:declarationVisits:)`), which has no
	///   plan: the world's `PublicMockCallReceiveRows` at the root's row answer it then.
	static func rootInputs(ofWorld world: TypeFactsGraph, spelledAs bound: Set<Property>, at declaration: DeclarationID = 0, declaring propertiesToDeclare: Set<Property>? = nil, surfacedByPublicMockCalls: Set<Property>? = [], leavesOutReceivesBoundNowhere: Bool = false) -> (inputs: MockRootParameterInputs, childrenInBuildOrder: [Property]) {
		// The world tells every two spellings apart, and a set of received properties keeps the most explicit of each.
		// The elements of the root's rows read, which `GenerationWork` counts with the root's edges.
		var rowElementsRead = 0
		func properties(_ rows: BitRows) -> Set<Property> {
			var properties = Set<Property>()
			let columns = rows.columns(inRow: Int(declaration))
			rowElementsRead += columns.count
			properties.formUnionKeepingMostExplicitSpelling(columns.map { world.propertyTable[Int($0)] })
			return properties
		}
		// `==` reads two spellings of one property as one, so the bound set holds at most one spelling of each.
		// A receive promotion binds nothing for is one a property the mocked type forwards fulfills (itself, its optional
		// form, or the instance of a forwarded wrapper), so it keeps its own spelling, which the classification reads as
		// forwarded, as it reads the tree's (`isFulfilledByForwardedProperty` in `mockRootParameters`).
		var receivedProperties = Set<Property>()
		// A declaration beneath a world's root reads no root-level pins.
		let receives = declaration == 0 ? world.rootReceives : world.receives
		// Where `bound` is everything the promotion binds (`MockRootPromotionPlan.allReceived`: every receive of the tree's
		// records and what the calls of other modules' public mocks pass), a receive outside it that the mocked type does not
		// forward is one only those calls receive and every call omits: as in the tree, it is among `receivedOnlyByPublicMockCalls`
		// and not among `passedByPublicMockCalls`, so the mock takes no parameter or override for it
		// (`ScopeGenerator.receivedOnlyByPublicMockCallsLeftOut`), and a public mock takes it on no tier.
		let forwardedProperties = leavesOutReceivesBoundNowhere ? Set(world.scope(of: declaration).instantiable.dependencies.compactMap { $0.source == .forwarded ? $0.property : nil }) : []
		// What the fills of the root's calls read from above it that no other edge reads: the tree's root receives it, as it
		// receives what its children read and a call's fills are among the call's children, so `mock()` takes it and binds it
		// before its nodes, where a fill's read finds it (`FillCallerSources.readsAboveRoot`).
		let readOnlyByFills = readFromAboveOnlyByFills(at: Int(declaration), in: world)
		rowElementsRead += readOnlyByFills.columnsRead
		let readByFills = Set(readOnlyByFills.required).union(readOnlyByFills.onlyIfAvailable)
		var omittedByEveryPublicMockCall = Set<Property>()
		for property in properties(receives.received).union(readByFills) {
			if let index = bound.firstIndex(of: property) {
				receivedProperties.insert(bound[index])
			} else {
				receivedProperties.insert(property)
				if leavesOutReceivesBoundNowhere, !readByFills.contains(property), !forwardedProperties.contains(property), !forwardedProperties.contains(property.asUnwrappedProperty) {
					omittedByEveryPublicMockCall.insert(property)
				}
			}
		}
		let requiredReceivedProperties = properties(receives.required).union(readOnlyByFills.required)
		// A property some receiver requires is required, though a fill receives it only if available.
		let onlyIfAvailableUnwrappedReceivedProperties = properties(receives.onlyIfAvailableUnwrapped)
			.union(readOnlyByFills.onlyIfAvailable.map(\.asUnwrappedProperty))
			.subtracting(readOnlyByFills.required.map(\.asUnwrappedProperty))
		// A child that lists a property a sibling before it lists is never built (`orderedPropertiesToGenerate`).
		var listed = Set<Property>()
		let childrenInBuildOrder = world.edgeFacts(from: Int(declaration))
			.sorted { $0.buildPosition < $1.buildPosition }
			.compactMap { world.property(of: $0.child) }
			.filter { listed.insert($0).inserted }
		// What only the root's calls of other modules' public mocks receive, and pass, as the generator folds them.
		let receivedOnlyByCalls = receives.publicMockCallRows?.receivedOnlyByCalls(inRow: Int(declaration)) ?? []
		let passedByCalls = receives.publicMockCallRows?.passedByCalls(inRow: Int(declaration), receivedOnlyByCalls: receivedOnlyByCalls) ?? []
		// Of those, the labels a call built inside a `@Sendable` function passes: the mock binds no override of them and its
		// calls pass `nil` (`ScopeGenerator.passedByPublicMockCallLabelsReadInsideSendableFunctions(of:)`).
		let passedInsideSendableFunctions = receives.publicMockCallRows?.passedInsideSendableFunctions(inRow: Int(declaration), passedByCalls: passedByCalls) ?? []
		rowElementsRead += receivedOnlyByCalls.count + passedByCalls.count + passedInsideSendableFunctions.count
		GenerationWork.record(rowElementsRead + childrenInBuildOrder.count, by: .readingMockRootInputs)
		let inputs = MockRootParameterInputs(
			receivedProperties: receivedProperties,
			requiredReceivedProperties: requiredReceivedProperties,
			onlyIfAvailableUnwrappedReceivedProperties: onlyIfAvailableUnwrappedReceivedProperties,
			typesDeclaredEscaping: Set(world.typesDeclaredEscapingBeneathRoot(from: Int(declaration)).map { world.typeTable[Int($0)] }),
			propertiesToDeclare: propertiesToDeclare ?? world.scope(of: declaration).propertiesToDeclare,
			receivedOnlyByPublicMockCalls: (surfacedByPublicMockCalls ?? Set(receivedOnlyByCalls.map { world.propertyTable[Int($0)] })).union(omittedByEveryPublicMockCall),
			passedByPublicMockCalls: surfacedByPublicMockCalls ?? Set(passedByCalls.map { world.propertyTable[Int($0)] }),
			passedByPublicMockCallLabelsReadInsideSendableFunctions: Set(passedInsideSendableFunctions.map { world.propertyTable[Int($0)].label }),
			mockBuilders: nil,
		)
		return (inputs, childrenInBuildOrder)
	}

	/// What the fills of `world`'s calls read from above `node` that the subtree of no other edge reads: each property
	/// required, and each received only if available that none of those requires, in the world's spellings, as the fold
	/// that follows every edge, fill edges included, counts them (`TypeFactsReceives.receivedIncludingFills(inRow:)`) and
	/// the fold that follows no fill edge does not (`TypeFactsReceives.received`). Empty in a world without fills.
	/// `columnsRead` counts the rows' elements read.
	private static func readFromAboveOnlyByFills(at node: Int, in world: TypeFactsGraph) -> (required: [Property], onlyIfAvailable: [Property], columnsRead: Int) {
		let receives = world.receives
		guard let fillRows = receives.fillRows else { return ([], [], 0) }
		let receivedColumns = receives.received.columns(inRow: node)
		let requiredIncludingFillsColumns = receives.requiredIncludingFills.columns(inRow: node)
		let onlyIfAvailableIncludingFillsColumns = fillRows.onlyIfAvailableIncludingFills.columns(inRow: node)
		let received = Set(receivedColumns)
		let required = requiredIncludingFillsColumns.filter { !received.contains($0) }
		let requiredSet = Set(required)
		let onlyIfAvailable = onlyIfAvailableIncludingFillsColumns.filter { !received.contains($0) && !requiredSet.contains($0) }
		return (
			required.map { world.propertyTable[Int($0)] },
			onlyIfAvailable.map { world.propertyTable[Int($0)] },
			receivedColumns.count + requiredIncludingFillsColumns.count + onlyIfAvailableIncludingFillsColumns.count,
		)
	}

	/// The declaration each type the mock root's tree builds is built from, beneath its root, each once, in the order the
	/// tree's property nodes first meet them (`MockTreeNames.propertyNodes`: each node before its children, depth first in
	/// generation order), which is the order a depth-first walk of the world's built edges with a visited set first visits
	/// them, by the argument for first meetings. A public mock's plan reads its receivers' modules from them, and its
	/// findings their receives (`ScopeGenerator.receiverModules(in:context:)`, `treeReceivers(in:mockedType:)`); a node
	/// that closes a cycle repeats an ancestor's declaration, which the walk has met.
	/// The names the narrowest tier's body of the public mock whose root's world is `world` declares for the types its tree
	/// builds, apart from which its optional builders are named: each built property's builder function and each dependency
	/// label of the type that builds it, as `ScopeGenerator.publicMockOptionalBuilders` reads them from the tree's nodes.
	/// Each declaration once, linear in the world's declarations.
	static func namesInPublicMockBody(ofWorld world: TypeFactsGraph) -> Set<String> {
		var names = Set<String>()
		var isVisited = [Bool](repeating: false, count: world.declarationCount)
		isVisited[0] = true
		func builtChildren(of declaration: DeclarationID) -> [(declaration: DeclarationID, property: Property)] {
			children(of: declaration, declaredBy: world.scope(of: declaration).instantiable.dependencies, in: world).built.map { ($0.declaration, $0.property) }
		}
		var pending = builtChildren(of: 0)
		while let (declaration, property) = pending.popLast() {
			guard !isVisited[Int(declaration)] else { continue }
			isVisited[Int(declaration)] = true
			names.insert(ScopeGenerator.functionName(toBuildPropertyNamed: property.label))
			names.formUnion(world.scope(of: declaration).instantiable.dependencies.map(\.property.label))
			pending.append(contentsOf: builtChildren(of: declaration))
		}
		return names
	}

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

	/// A node the mock root's tree builds beneath its root, as `query needs` reads it (`MockTreeNames.PropertyNode`).
	struct BuiltNode {
		let property: Property
		/// The declaration the node builds its type from.
		let instantiable: Instantiable
		/// Whether the root's own type declares the node's property.
		let isRootLevel: Bool
		/// Whether the node builds its type erased to its property's type.
		let erasedToConcreteExistential: Bool
		/// Whether the node builds its type with the type's hand-written mock (`NodeRecords.usesHandWrittenMock(_:in:)`).
		let usesMockInitializer: Bool
	}

	/// Each node the mock root's tree builds beneath its root, read from `world`, its world built whole: each node before
	/// its children, depth first in build order (`children(of:declaredBy:in:)`, which orders a node's children by each
	/// edge's `TypeFactsEdge.buildPosition`), as the tree lists its property nodes (`MockTreeNames.propertyNodes`). A node
	/// that closes a cycle repeats an ancestor's declaration, which is listed again without its children, as the tree
	/// lists a node that closes a cycle. Each node listed is counted (`GenerationWork.Step.readingMockRootBuiltNodes`).
	static func builtNodes(ofWorld world: TypeFactsGraph) -> [BuiltNode] {
		var nodes = [BuiltNode]()
		var isEntered = [Bool](repeating: false, count: world.declarationCount)
		isEntered[0] = true
		func builtChildren(of declaration: DeclarationID, areRootLevel: Bool) -> [(declaration: DeclarationID, property: Property, isRootLevel: Bool)] {
			children(of: declaration, declaredBy: world.scope(of: declaration).instantiable.dependencies, in: world).built.map { child in
				(declaration: child.declaration, property: child.property, isRootLevel: areRootLevel)
			}
		}
		// Each child before the next, so the last pushed is visited first.
		var pending = Array(builtChildren(of: 0, areRootLevel: true).reversed())
		while let (declaration, property, isRootLevel) = pending.popLast() {
			nodes.append(BuiltNode(
				property: property,
				instantiable: world.scope(of: declaration).instantiable,
				isRootLevel: isRootLevel,
				erasedToConcreteExistential: world.isErased(declaration),
				usesMockInitializer: NodeRecords.usesHandWrittenMock(declaration, in: world),
			))
			if !isEntered[Int(declaration)] {
				isEntered[Int(declaration)] = true
				pending.append(contentsOf: builtChildren(of: declaration, areRootLevel: false).reversed())
			}
		}
		GenerationWork.record(nodes.count, by: .readingMockRootBuiltNodes)
		return nodes
	}
}

/// What `promoteMockRootScope` decides of a mock root before its tree is built, which the tree names comparison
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
	/// Handed what `promoteMockRootScope` decides of each mock root before its tree is built, where an `observer` is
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
	/// (`MockLowering.rootLevelNames(of:besideNamesTaken:renamesAbove:)`,
	/// `MockLowering.bindsOnlyNodesBesideNames(of:signature:callsBindNothing:)`): a root the world answers makes no call, so
	/// its calls bind nothing.
	static func rootLevel(of instantiable: Instantiable, signature: MockLowering.RootSignature, rootLevelNodes: [MockLowering.LevelNode]) -> (names: MockLowering.RootLevelNames, bindsOnlyNodes: Bool) {
		let names = MockLowering.rootLevelNames(of: rootLevelNodes, besideNamesTaken: MockLowering.RootLevelNamesTaken(of: signature), renamesAbove: MockLowering.rootRenamesAbove(of: instantiable, signature: signature))
		return (names, MockLowering.bindsOnlyNodesBesideNames(of: instantiable, signature: signature, callsBindNothing: true))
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
	/// each projected to text: its guard, which hashes its signature, its tiers, each parameter with its access, and each
	/// builder it takes optional for the places its calls fill with the name its body calls it by and the labels of the
	/// called builders it fills (`PublicMockParameter.internalName`, `filledCallBuilders`), which no guard hashes.
	static func fields(of tree: PublicMockPlan, besideThoseOf world: PublicMockPlan) -> [MockTreeNamesReport.Field] {
		func parameters(_ parameters: [PublicMockParameter]) -> String {
			parameters.map { "\($0.name): \($0.typeSource) = \($0.defaultSource ?? "none") \($0.access)" }.joined(separator: "; ")
		}
		func optionalBuilders(_ parameters: [PublicMockParameter]) -> String {
			parameters
				.filter { $0.optionalBuilderFamily != nil }
				.map { "\($0.name) as \($0.internalName ?? "none") fills \($0.filledCallBuilders.map(\.label).joined(separator: ", "))" }
				.joined(separator: "; ")
		}
		return [
			MockTreeNamesReport.Field(field: "publicMockGuardTypeName", tree: tree.guardTypeName, world: world.guardTypeName),
			MockTreeNamesReport.Field(field: "publicMockTiers", tree: tree.tiers.map { "\($0)" }.joined(separator: ", "), world: world.tiers.map { "\($0)" }.joined(separator: ", ")),
			MockTreeNamesReport.Field(field: "publicMockParameters", tree: parameters(tree.parameters), world: parameters(world.parameters)),
			MockTreeNamesReport.Field(field: "publicMockNoTierParameters", tree: parameters(tree.noTierParameters), world: parameters(world.noTierParameters)),
			MockTreeNamesReport.Field(field: "publicMockOptionalBuilders", tree: optionalBuilders(tree.parameters), world: optionalBuilders(world.parameters)),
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

	/// What a public mock's root level holds (`DependencyTreeGenerator.publicMockRootLevel(of:parameters:holeSiteProperties:rootChildProperties:builtInstantiables:context:)`),
	/// read from the tree's names, `tree`, beside the same read from the world's, `world`, each projected to text: its fields,
	/// what the root binds only under names apart, and each field's receivers.
	static func fields(of tree: DependencyTreeGenerator.PublicMockRootLevel, besideThoseOf world: DependencyTreeGenerator.PublicMockRootLevel) -> [MockTreeNamesReport.Field] {
		func parameters(_ level: DependencyTreeGenerator.PublicMockRootLevel) -> String {
			level.parameters
				.map { "\($0.property.asSource) \($0.access)\($0.isOnlyIfAvailable ? " = nil" : "")" }
				.joined(separator: "; ")
		}
		func namesApart(_ level: DependencyTreeGenerator.PublicMockRootLevel) -> String {
			level.namesApart.labels.sorted().joined(separator: ", ") + " | " + level.namesApart.wrappers.map(\.asSource).sorted().joined(separator: ", ")
		}
		func receivers(_ level: DependencyTreeGenerator.PublicMockRootLevel) -> String {
			level.receiversByField
				.map { property, receivers in
					"\(property.asSource): " + receivers.map { "\($0.declaringType.asSource) \($0.property.asSource)" }.joined(separator: ", ")
				}
				.sorted()
				.joined(separator: "; ")
		}
		return [
			MockTreeNamesReport.Field(field: "publicMockRootLevelFields", tree: parameters(tree), world: parameters(world)),
			MockTreeNamesReport.Field(field: "publicMockRootLevelNamesApart", tree: namesApart(tree), world: namesApart(world)),
			MockTreeNamesReport.Field(field: "publicMockRootLevelReceivers", tree: receivers(tree), world: receivers(world)),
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
			findings.map(\.sourceDiagnostics.description).joined(separator: "; ")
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
	/// `promoteMockRootScope` decided of the root before its tree was built.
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
						.map(\.sourceDiagnostics.description)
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
						calls: PublicMockPlanCalls(world: worldGraph),
						filledFamilies: world.names.filledFamiliesOfWorld.map { families in
							(families: families, namesInBody: MockTreeNamesFromWorld.namesInPublicMockBody(ofWorld: worldGraph).union(world.names.namesDeclaredInFills))
						},
						context: publicMockContext,
					),
				))
				comparedFields.append(contentsOf: fields(
					of: DependencyTreeGenerator.publicMockRootLevel(
						of: instantiable,
						parameters: treeParameters,
						holeSiteProperties: Set(tree.names.rootHoleSiteProperties),
						rootChildProperties: childrenInBuildOrder + tree.names.rootHoleSiteProperties,
						builtInstantiables: tree.names.propertyNodes.map(\.instantiable),
						context: publicMockContext,
					),
					besideThoseOf: DependencyTreeGenerator.publicMockRootLevel(
						of: instantiable,
						parameters: worldParameters,
						holeSiteProperties: Set(world.names.rootHoleSiteProperties),
						rootChildProperties: worldChildrenInBuildOrder + world.names.rootHoleSiteProperties,
						builtInstantiables: worldBuiltFrom,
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
