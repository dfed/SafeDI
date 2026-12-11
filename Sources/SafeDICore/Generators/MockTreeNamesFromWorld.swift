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
///   So every declaration of such a component is reached inside a `@Sendable` function, on every path. On a component that
///   holds a `Sendable` wrapper and also a cycle that passes none, whether the first of its declarations a path builds is
///   `@Sendable` depends on that path, and a closer can only add `@Sendable` functions, so a state the walk reaches inside
///   one is inside on the tree too. Only a state outside one on such a component, or beneath one, is uncertain, and the
///   root is refused (`sendableCycle`) where such a state's declaration reads whether it is inside one.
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
		/// A public mock whose calls pass a builder up to a leaf that receives it, whose builders for those places only its
		/// tree shapes. Every other call is answered: one that fills builders (`filledFamilies`), with the places inside its
		/// fills (`FillTreeNames`), one that passes builders up (`passedUpBuilderFamilies`), and one that does both.
		case callOrPlace
		/// A `Sendable` wrapper on a cycle whose component also holds a cycle that passes no `Sendable` wrapper: a
		/// cycle-closing node beneath the wrapper makes the builder functions it refers to `@Sendable` on some paths and not
		/// on others (`ScopeGenerator.buildsInSendableFunction`), where a declaration some path builds outside every
		/// `@Sendable` function, on that component or beneath it, reads which: it binds a property to `nil`, instantiates an
		/// uncovered dependency, is a frontier, or is a call that fills or passes up builders.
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
		/// The calls of other modules' public mocks inside the fills' trees that fill builders, in the order the walk meets
		/// them, each with whether it is made inside a `@Sendable` function of the fill's: `mock()` takes an optional builder
		/// for each family they fill, after the families of the call whose fills hold them, as the tree takes them.
		var filledCalls = [(call: PublicMockCall, record: ObjectIdentifier, isInsideSendableFunction: Bool)]()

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

	/// What the trees of the fills `call` passes declare (`FillTreeNames`). The fills' trees are walked as the tree generates
	/// them, depth first, each type's children in the order its declaration lists them, each declaration once inside and once
	/// outside a `@Sendable` function at most; a call inside them is a leaf whose own fills' trees are read on. `world` is a
	/// world built whole: a top graph ends a fill's tree at each frontier.
	static func fillTreeNames(of call: DeclarationID, in world: TypeFactsGraph, visits: inout FillTreeVisits, declarationVisits: inout Int) -> FillTreeNames {
		visits.startCall()
		var names = FillTreeNames()
		// A stack of its own, since a fill's tree can be as deep as the module has types, each node's children pushed in
		// reverse so that they are visited in order. A fill's own declaration is built as a fill, in the `@Sendable` function
		// it opens where it opens one; every declaration beneath it is built as its type is.
		var pending = [(declaration: DeclarationID, isInsideSendableFunction: Bool)]()
		let callEdges = world.edgeFacts(from: call)
		for edgeIndex in callEdges.indices.reversed() where callEdges[edgeIndex].isFill {
			pending.append((callEdges[edgeIndex].child, world.fillBuildsInSendableFunction(atEdge: edgeIndex)))
		}
		while let (declaration, isInsideSendableFunction) = pending.popLast() {
			guard visits.visit(declaration, isInsideSendableFunction: isInsideSendableFunction) else { continue }
			declarationVisits += 1
			switch world.construction(of: declaration) {
			case .publicMockCall, .seamCall:
				// A call inside a fill's tree is a leaf of the names, as a call in the tree is: what its fills' trees declare is
				// read on, each fill once, so a fill that builds the called type again ends where it was read.
				if let property = world.property(of: declaration) {
					names.labels.insert(property.label)
				}
				if isCallThatFillsBuilders(declaration, in: world), let call = world.scope(of: declaration).publicMockCall {
					names.filledCalls.append((call, ObjectIdentifier(world.scope(of: declaration).identity), isInsideSendableFunction))
				}
				let callEdges = world.edgeFacts(from: declaration)
				for edgeIndex in callEdges.indices.reversed() where callEdges[edgeIndex].isFill {
					pending.append((callEdges[edgeIndex].child, isInsideSendableFunction || world.fillBuildsInSendableFunction(atEdge: edgeIndex)))
				}
				continue
			case .fill:
				// A fill that calls another module's public mock and fills a builder of it is a call that fills builders too:
				// the mock root takes a builder of each family it fills, as 2.4.5's does (corpus graph 62-1, where `Q`'s fill
				// calls `ServiceImpl`'s public mock, whose hole the caller's module fills). Its tree is read on beneath it.
				if world.scope(of: declaration).publicMockCall != nil, fillsBuilders(world.scope(of: declaration)), let call = world.scope(of: declaration).publicMockCall {
					names.filledCalls.append((call, ObjectIdentifier(world.scope(of: declaration).identity), isInsideSendableFunction))
				}
			case .initializer, .handWrittenMock, .constructionFunction:
				break
			}
			if let property = world.property(of: declaration) {
				names.labels.insert(property.label)
			}
			// A cycle's closing node calls the function of the declaration it closes on, which builds that declaration's
			// children: it builds none, and its type's dependencies are no places.
			guard world.kind(of: declaration) != .alias else { continue }
			var builtLabels = Set<String>()
			var children = [(declaration: DeclarationID, isInsideSendableFunction: Bool)]()
			// Only a call passes a fill, so every edge here builds a child.
			for edge in world.edgeFacts(from: declaration) {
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
			pending.append(contentsOf: children.reversed())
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
		var hiddenExactSearchVisits = 0
		defer {
			declarationVisits += reachVisits + fillVisits + generationOrderVisits + declarationOrderVisits + hiddenVisits
			GenerationWork.record(reachVisits, by: .readingMockTreeNamesReach)
			GenerationWork.record(generationOrderVisits, by: .readingMockTreeNamesInGenerationOrder)
			GenerationWork.record(declarationOrderVisits, by: .readingMockTreeNamesInDeclarationOrder)
			GenerationWork.record(hiddenVisits, by: .readingMockTreeNamesHidden)
			GenerationWork.record(hiddenExactSearchVisits, by: .searchingMockTreeNamesHiddenOnCycle)
		}

		let reach = Self.reach(of: instantiable, world: world, from: world.rootDeclaration, visits: &reachVisits, fillVisits: &fillVisits, fillTreeNamesByCall: nameListReader?.fillTreeNamesByCall ?? [:], callParts: nameListReader?.callParts ?? MockWorldsCallParts())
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
		/// Whether a name of the tree reads whether `declaration` is built inside a `@Sendable` builder function, other than
		/// through the uncovered dependencies it instantiates: it binds a property to `nil`, is a frontier, whose subtree may
		/// do either or instantiate one, or is a call that fills or passes up builders.
		func readsWhetherInsideSendableFunctionBesideUncoveredDependencies(_ declaration: DeclarationID) -> Bool {
			world.frontierTreeNames(of: declaration) != nil
				|| Self.isCallThatFillsBuilders(declaration, in: world)
				|| Self.isCallThatPassesUpBuilders(declaration, in: world)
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
		// A visit outside a `@Sendable` function is uncertain on a cycle whose component holds a `Sendable` wrapper and a cycle
		// that passes none, and beneath one: a cycle-closing node there can make a builder function on the path `@Sendable`
		// that the walk counts outside (`Reach.isOnMixedSendableCycle`). A visit inside one is inside on the tree too, which
		// only adds `@Sendable` functions. So the names are refused only where an uncertain visit reads whether it is inside
		// one (`readsWhetherInsideSendableFunctionBesideUncoveredDependencies`), or instantiates an uncovered dependency
		// whose flat parameter is `@Sendable` only where it is: that parameter is `@Sendable` where any visit of its creator
		// is inside one, so the uncertain visit decides nothing where the walk also visits the declaration inside one.
		var visitedOutsideUncertain = [Bool](repeating: false, count: declarationCount)
		var uncertainCreators = [DeclarationID]()
		var unavailablePropertiesUncertainVisitsName = [Property]()
		var unavailablePropertiesCertainVisitsName = Set<Property>()
		// A declaration on a mixed cycle every variant of which is built inside a `@Sendable` function, its own made so by a
		// call that closes a cycle on it or one it is called inside, is built inside one on every path, as the tree's closer
		// makes the builder function it refers to `@Sendable`
		// (`TypeFactsGraph.declarationsBuiltInsideSendableFunctionInEveryVariant`), so no visit of it is uncertain.
		let isBuiltInsideOnEveryPath = reach.holdsSendableWrapperOnCycle ? world.declarationsBuiltInsideSendableFunctionInEveryVariant : []
		func isBuiltInsideSendableFunctionOnEveryPath(_ declaration: DeclarationID) -> Bool {
			reach.isInSendableCycle[Int(declaration)] || reach.isOnMixedSendableCycle[Int(declaration)] && isBuiltInsideOnEveryPath[Int(declaration)]
		}
		var visits = rootChildren.built.reversed().map { child in
			let isInside = child.property.propertyType.isSendable || isBuiltInsideSendableFunctionOnEveryPath(child.declaration)
			return (declaration: child.declaration, isInside: isInside, isUncertain: !isInside && reach.isOnMixedSendableCycle[Int(child.declaration)])
		}
		while let visit = visits.popLast() {
			let index = Int(visit.declaration)
			if visit.isInside {
				guard !visitedInside[index] else { continue }
				visitedInside[index] = true
			} else if visit.isUncertain {
				guard !visitedOutsideUncertain[index] else { continue }
				visitedOutsideUncertain[index] = true
				guard !readsWhetherInsideSendableFunctionBesideUncoveredDependencies(visit.declaration) else {
					return .refused(.sendableCycle)
				}
				if !uncoveredDependencies(of: visit.declaration).isEmpty {
					uncertainCreators.append(visit.declaration)
				}
				// An uncertain visit names what an outside visit names, so that `mock()` takes an override for each property it
				// may bind outside every `@Sendable` function. Where no body of the tree reads one outside, its lowering drops
				// it again (`MockTreeNames.unavailableDependencyPropertiesUncertainVisitsName`).
				for property in childrenOf(visit.declaration).unavailable where !unavailablePropertiesUncertainVisitsName.contains(property) {
					unavailablePropertiesUncertainVisitsName.append(property)
				}
				if !visitedOutside[index] {
					for property in childrenOf(visit.declaration).unavailable where !unavailableProperties.contains(property) {
						unavailableProperties.append(property)
					}
				}
				visitedOutside[index] = true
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
			if Self.isCallThatFillsBuilders(visit.declaration, in: world), let call = world.scope(of: visit.declaration).publicMockCall {
				filledCalls.append((call, ObjectIdentifier(world.scope(of: visit.declaration).identity), visit.isInside))
				let fillTreeNames = reach.fillTreeNamesByCall[visit.declaration]
				fillPlaces += fillTreeNames?.fillPlaces(isCallInsideSendableFunction: visit.isInside, numberedFrom: fillPlaces.count) ?? []
				filledCalls += (fillTreeNames?.filledCalls ?? []).map { ($0.call, $0.record, visit.isInside || $0.isInsideSendableFunction) }
			}
			if Self.isCallThatPassesUpBuilders(visit.declaration, in: world), let call = world.scope(of: visit.declaration).publicMockCall {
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
					unavailablePropertiesCertainVisitsName.formUnion(beneath.unavailablePropertiesOutsideSendableFunctions)
					for property in beneath.unavailablePropertiesOutsideSendableFunctions where !unavailableProperties.contains(property) {
						unavailableProperties.append(property)
					}
				}
			}
			visits.append(contentsOf: childrenOf(visit.declaration).built.reversed().map { child in
				let isInside = visit.isInside || child.property.propertyType.isSendable || isBuiltInsideSendableFunctionOnEveryPath(child.declaration)
				return (declaration: child.declaration, isInside: isInside, isUncertain: !isInside && (visit.isUncertain || reach.isOnMixedSendableCycle[Int(child.declaration)]))
			})
		}

		// An uncertain creator no visit met inside a `@Sendable` function may be inside one on the tree only.
		guard uncertainCreators.allSatisfy({ visitedInside[Int($0)] }) else { return .refused(.sendableCycle) }

		if let namesBeneathFrontiers = nameListReader?.namesRead() {
			builderFunctionNames.formUnion(namesBeneathFrontiers.builderFunctionNames)
			namesDeclaredInBuilderFunctions.formUnion(namesBeneathFrontiers.namesDeclaredInBuilderFunctions)
		}

		// Whether a builder function around a creator declares the dependency's label on some path that repeats no
		// declaration. The root's level declares in no builder function. Only the labels of uncovered dependencies are kept.
		var uncoveredLabels = Set<String>()
		for declaration in reached where declaration != 0 {
			for dependency in uncoveredDependencies(of: declaration) {
				uncoveredLabels.insert(dependency.property.label)
			}
			for uncovered in world.frontierTreeNames(of: declaration)?.uncoveredDependencies ?? [] {
				uncoveredLabels.insert(uncovered.dependency.property.label)
			}
		}
		var hiddenProperties = Set<Property>()
		if !uncoveredLabels.isEmpty {
			switch hidden(
				in: built,
				uncoveredLabels: uncoveredLabels,
				dependenciesOf: dependencies(of:),
				uncoveredDependenciesOf: uncoveredDependencies(of:),
				uncoveredBeneathFrontier: { world.frontierTreeNames(of: $0)?.uncoveredDependencies ?? [] },
				cycleIdentityOf: { world.cycleIDs[Int($0)] },
				declarationVisits: &hiddenVisits,
				exactSearchVisits: &hiddenExactSearchVisits,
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
		// A public mock takes a builder for each builder its calls pass up to a leaf that receives it, which only its tree
		// shapes (`DependencyTreeGenerator.publicMockBuilders(of:unbuilt:mockDefaults:publicMockContext:recordFacts:)` shapes
		// its own hole sites, those inside its calls' fills included, the places `fillPlaces` names), so such a root keeps its
		// tree. A call that fills some builders and passes the others up is named as both kinds of call are.
		guard instantiable.generateMock != .public || passedUpBuilderFamilies.isEmpty else { return .refused(.callOrPlace) }
		var names = ScopeGenerator.MockTreeNames(
			rootProperties: rootChildren.built.map(\.property),
			mockedTypeUncoveredDependencies: mockedTypeUncoveredDependencies,
			uncoveredDependencies: uncoveredDependencies,
			namesDeclaredInBuilderFunctions: namesDeclaredInBuilderFunctions,
			builderFunctionNames: builderFunctionNames,
		)
		names.unavailableDependencyProperties = unavailableProperties
		if !unavailablePropertiesUncertainVisitsName.isEmpty {
			// Those a certain visit outside every `@Sendable` function names too stay: one walk over such visits alone, each
			// declaration once, which an uncertain visit met first may have kept the walk above from making.
			var visitedCertainly = [Bool](repeating: false, count: declarationCount)
			var certainVisits = rootChildren.built.filter { child in
				!child.property.propertyType.isSendable && !isBuiltInsideSendableFunctionOnEveryPath(child.declaration) && !reach.isOnMixedSendableCycle[Int(child.declaration)]
			}.map(\.declaration)
			while let declaration = certainVisits.popLast() {
				guard !visitedCertainly[Int(declaration)] else { continue }
				visitedCertainly[Int(declaration)] = true
				unavailablePropertiesCertainVisitsName.formUnion(childrenOf(declaration).unavailable)
				for child in childrenOf(declaration).built where !child.property.propertyType.isSendable && !isBuiltInsideSendableFunctionOnEveryPath(child.declaration) && !reach.isOnMixedSendableCycle[Int(child.declaration)] {
					certainVisits.append(child.declaration)
				}
			}
		}
		names.unavailableDependencyPropertiesUncertainVisitsName = unavailablePropertiesUncertainVisitsName
		names.unavailableDependencyPropertiesOnlyUncertainVisitsName = unavailablePropertiesUncertainVisitsName.filter { !unavailablePropertiesCertainVisitsName.contains($0) }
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

	/// Whether the world of each internal mock root answers its tree's reach, read before any name is
	/// (`reachesBeforeNames(of:from:)`), for every declaration of one graph, the mock worlds' rows graph, folded once for
	/// the module rather than walked again from each root: a root's reach is the declarations its start
	/// reaches along the built edges, which do not depend on the start (`children(of:declaredBy:in:)` reads the start's
	/// dependencies only for their order), so the components of the walk from any start are the graph's own, and what a
	/// reach holds is what its start's component holds and every component beneath it holds. One walk of Tarjan's
	/// components, started at each start asked for that no earlier walk reached, visits each declaration once in the
	/// module, and folds each component, once its components beneath are folded:
	/// - whether it holds a `Sendable` wrapper on a cycle and also a cycle that passes none (`Reach.holdsSendableWrapperOnCycle`),
	///   and whether it or a component beneath it does;
	/// - how many of its declarations have a twin, and whether a component beneath it holds one.
	/// A reach that holds a twin is walked from its start as before, since which twins the tree closes on depends on the
	/// paths from the start (`closingTwins(in:world:)`): the table shares nothing reaching a twin, so no candidate is known
	/// to.
	struct RowsReach {
		init(world: TypeFactsGraph) {
			self.world = world
			let declarationCount = world.declarationCount
			componentByDeclaration = [Int32](repeating: -1, count: declarationCount)
			discoveryByDeclaration = [Int32](repeating: -1, count: declarationCount)
		}

		/// Whether the world of the internal mock root of `instantiable` answers its tree's reach, read before any name is: the
		/// reach of its built edges from the root (`reach(of:world:from:visits:fillVisits:fillTreeNamesByCall:callParts:)`)
		/// meets no twin or `Sendable` wrapper on a cycle, so that the names, read later, refuse the root only for an
		/// uncovered dependency a declaration on a cycle may hide (`Refusal.hiddenOnCycle`) or a received property with no
		/// spelling (`Refusal.spelling`), neither of which a root whose tree instantiates nothing it does not build, and
		/// that receives nothing, can meet. The mock worlds' pre-pass reads it to leave a candidate's naming until its world
		/// is laid out (`MockWorldsTopGraphNaming`), counting one read for each root in
		/// `GenerationWork.Step.readingMockTreeNamesReach`, and a reach walked from its start there too. No candidate is
		/// known to meet either: the table shares nothing reaching a twin; the check keeps a root that would from being
		/// left unnamed. `start` is the declaration of the root's type in the rows graph that builds its children
		/// (`MockWorldsCandidacies.rowsDeclaration(of:)`).
		mutating func reachesBeforeNames(of instantiable: Instantiable, from start: DeclarationID) -> Bool {
			GenerationWork.record(1, by: .readingMockTreeNamesReach)
			// CHECK ONLY, NOT FOR LANDING: every declaration's answer against the walk from it, outside counted work.
			if !checkedAll {
				checkedAll = true
				GenerationWork.unobserved {
					for index in 0..<world.declarationCount {
						let declaration = DeclarationID(index)
						let fast = answer(of: world.scope(of: declaration).instantiable, from: declaration)
						var visits = 0
						var fillVisits = 0
						let reach = MockTreeNamesFromWorld.reach(of: world.scope(of: declaration).instantiable, world: world, from: declaration, visits: &visits, fillVisits: &fillVisits)
						if fast != (!reach.holdsSendableWrapperOnCycle && !reach.holdsTwin) {
							fatalError("REACHCHECK mismatch at \(index)")
						}
					}
				}
			}
			return answer(of: instantiable, from: start)
		}

		private var checkedAll = false

		private mutating func answer(of instantiable: Instantiable, from start: DeclarationID) -> Bool {
			if componentByDeclaration[Int(start)] < 0 {
				fold(from: start)
			}
			let component = Int(componentByDeclaration[Int(start)])
			let twinsOtherThanStart = componentTwinCounts[component] - (world.twins[Int(start)] >= 0 ? 1 : 0)
			guard twinsOtherThanStart == 0, !componentReachesTwinBeneath[component] else {
				var reachVisits = 0
				var fillVisits = 0
				defer {
					GenerationWork.record(reachVisits, by: .readingMockTreeNamesReach)
				}
				let reach = MockTreeNamesFromWorld.reach(of: instantiable, world: world, from: start, visits: &reachVisits, fillVisits: &fillVisits)
				return !reach.holdsSendableWrapperOnCycle && !reach.holdsTwin
			}
			return !componentIsMixed[component] && !componentReachesMixedBeneath[component]
		}

		private let world: TypeFactsGraph
		/// Each declaration's component, numbered in the order the walk finishes them, -1 for one no walk reached yet.
		private var componentByDeclaration: [Int32]
		private var discoveryByDeclaration: [Int32]
		private var discoveryCount: Int32 = 0
		/// By component: how many of its declarations have a twin, whether a component beneath it holds one, whether it holds
		/// a `Sendable` wrapper on a cycle and a cycle that passes none, and whether a component beneath it does.
		private var componentTwinCounts = [Int]()
		private var componentReachesTwinBeneath = [Bool]()
		private var componentIsMixed = [Bool]()
		private var componentReachesMixedBeneath = [Bool]()

		/// Walks Tarjan's components from `start`, skipping every declaration an earlier walk reached, whose component is
		/// folded already, and folds each component it finishes.
		private mutating func fold(from start: DeclarationID) {
			var visits = 0
			defer {
				GenerationWork.record(visits, by: .foldingRowsGraphReachBeforeNames)
			}
			var lowest = [Int32: Int32]()
			var componentStack = [DeclarationID]()
			var isOnComponentStack = Set<DeclarationID>()
			var childrenByDeclaration = [DeclarationID: [(declaration: DeclarationID, isSendable: Bool)]]()
			var frames = [(declaration: DeclarationID, nextEdge: Int)]()
			func open(_ declaration: DeclarationID) {
				visits += 1
				discoveryByDeclaration[Int(declaration)] = discoveryCount
				lowest[declaration] = discoveryCount
				discoveryCount += 1
				componentStack.append(declaration)
				isOnComponentStack.insert(declaration)
				childrenByDeclaration[declaration] = MockTreeNamesFromWorld.children(of: declaration, declaredBy: [], in: world).built.map { child in
					(child.declaration, child.property.propertyType.isSendable)
				}
				frames.append((declaration, 0))
			}
			open(start)
			while let frame = frames.last {
				let children = childrenByDeclaration[frame.declaration] ?? []
				if frame.nextEdge < children.count {
					frames[frames.count - 1].nextEdge += 1
					let child = children[frame.nextEdge].declaration
					if discoveryByDeclaration[Int(child)] < 0 {
						open(child)
					} else if isOnComponentStack.contains(child) {
						lowest[frame.declaration] = min(lowest[frame.declaration]!, discoveryByDeclaration[Int(child)])
					}
					continue
				}
				frames.removeLast()
				if let parent = frames.last {
					lowest[parent.declaration] = min(lowest[parent.declaration]!, lowest[frame.declaration]!)
				}
				guard lowest[frame.declaration] == discoveryByDeclaration[Int(frame.declaration)] else { continue }
				// The declarations of the component the walk finishes, each of whose edges leaves to a folded component or
				// stays inside it.
				let component = Int32(componentTwinCounts.count)
				var members = [DeclarationID]()
				while let member = componentStack.popLast() {
					isOnComponentStack.remove(member)
					componentByDeclaration[Int(member)] = component
					members.append(member)
					if member == frame.declaration {
						break
					}
				}
				var twinCount = 0
				var reachesTwinBeneath = false
				var reachesMixedBeneath = false
				var holdsSendableEdgeInside = false
				for member in members {
					visits += 1
					if world.twins[Int(member)] >= 0 {
						twinCount += 1
					}
					for child in childrenByDeclaration[member] ?? [] {
						let childComponent = Int(componentByDeclaration[Int(child.declaration)])
						if childComponent == Int(component) {
							holdsSendableEdgeInside = holdsSendableEdgeInside || child.isSendable
						} else {
							reachesTwinBeneath = reachesTwinBeneath || componentTwinCounts[childComponent] > 0 || componentReachesTwinBeneath[childComponent]
							reachesMixedBeneath = reachesMixedBeneath || componentIsMixed[childComponent] || componentReachesMixedBeneath[childComponent]
						}
					}
				}
				// A component with a `Sendable` wrapper on a cycle is mixed where its edges that build no `Sendable` wrapper
				// still leave a cycle: removing each member with no such edge into it, as long as one is left, removes all
				// of them otherwise (`reach(of:world:from:visits:fillVisits:fillTreeNamesByCall:callParts:)`).
				var isMixed = false
				if holdsSendableEdgeInside {
					var remainingEdgesInto = [DeclarationID: Int]()
					for member in members {
						for child in childrenByDeclaration[member] ?? [] where !child.isSendable && componentByDeclaration[Int(child.declaration)] == component {
							remainingEdgesInto[child.declaration, default: 0] += 1
						}
					}
					var removable = members.filter { remainingEdgesInto[$0, default: 0] == 0 }
					var removedCount = 0
					while let member = removable.popLast() {
						removedCount += 1
						for child in childrenByDeclaration[member] ?? [] where !child.isSendable && componentByDeclaration[Int(child.declaration)] == component {
							remainingEdgesInto[child.declaration]! -= 1
							if remainingEdgesInto[child.declaration] == 0 {
								removable.append(child.declaration)
							}
						}
					}
					isMixed = removedCount != members.count
				}
				componentTwinCounts.append(twinCount)
				componentReachesTwinBeneath.append(reachesTwinBeneath)
				componentIsMixed.append(isMixed)
				componentReachesMixedBeneath.append(reachesMixedBeneath)
				for member in members {
					childrenByDeclaration[member] = nil
				}
			}
		}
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
		/// Whether each declaration, by its index, is on a component that holds a `Sendable` wrapper on a cycle and also a
		/// cycle that passes none, so that whether a path builds it, or what is beneath it, inside a `@Sendable` function
		/// depends on the path.
		let isOnMixedSendableCycle: [Bool]

		func children(of declaration: DeclarationID) -> Children {
			childrenByDeclaration[Int(declaration)] ?? Children()
		}
	}

	/// Whether `declaration` is a call of another module's public mock that fills a builder: its fills' trees declare names
	/// (`FillTreeNames`), and `mock()` takes an optional builder for each builder it fills (`filledFamilies`, which skip the
	/// builders it passes up). Every such call is one, whatever it passes up, so no name a later binding takes can shadow a
	/// name its fills declare.
	private static func isCallThatFillsBuilders(_ declaration: DeclarationID, in world: TypeFactsGraph) -> Bool {
		world.construction(of: declaration) == .publicMockCall && fillsBuilders(world.scope(of: declaration))
	}

	/// Whether the call `scope` makes of another module's public mock fills a builder of it.
	private static func fillsBuilders(_ scope: ConstructionScope) -> Bool {
		scope.holeArguments.contains { argument in
			switch argument {
			case .fill: true
			case .passUp: false
			}
		}
	}

	/// Whether `declaration` is a call of another module's public mock that passes a builder up: a place it does not fill, or
	/// a builder whose routes reach a place no fill of it fills (`PublicMockCall.passedUpBuilders`). Its leaf receives each
	/// builder it passes up (`PassedUpBuilderFamily`).
	private static func isCallThatPassesUpBuilders(_ declaration: DeclarationID, in world: TypeFactsGraph) -> Bool {
		guard world.construction(of: declaration) == .publicMockCall else { return false }
		let scope = world.scope(of: declaration)
		return scope.holeArguments.contains { argument in
			switch argument {
			case .fill: false
			case .passUp: true
			}
		} || scope.publicMockCall?.passedUpBuilders.isEmpty == false
	}

	/// The reach of the root of `instantiable`'s mock's tree in `world`, each reached declaration's children read once, and
	/// the trees of the fills each call that passes one declares (`fillTreeNames(of:in:visits:declarationVisits:)`). Each declaration of a component every cycle of which passes a
	/// `Sendable` wrapper is marked as built inside a `@Sendable` function (`Reach.isInSendableCycle`).
	/// `visits` counts the declarations reached. The reach starts at `start`, the declaration the root's dependencies are
	/// read of: the world's root, or a declaration of the root's type that builds the root's children.
	private static func reach(of instantiable: Instantiable, world: TypeFactsGraph, from start: DeclarationID, visits: inout Int, fillVisits: inout Int, fillTreeNamesByCall answered: [PublicMockCallKey: FillTreeNames] = [:], callParts: MockWorldsCallParts = MockWorldsCallParts()) -> Reach {
		let declarationCount = world.declarationCount
		var childrenByDeclaration = [Children?](repeating: nil, count: declarationCount)
		func dependencies(of declaration: DeclarationID) -> [Dependency] {
			declaration == start ? instantiable.dependencies : world.scope(of: declaration).instantiable.dependencies
		}
		/// Whether `declaration` passes a fill: only a call does, and the fills' edges are its only edges that are fills.
		func passesFill(_ declaration: DeclarationID) -> Bool {
			world.scope(of: declaration).holeArguments.contains { argument in
				switch argument {
				case .fill: true
				case .passUp: false
				}
			}
		}
		/// Reads what the trees of the fills `call` passes declare (`FillTreeNames`), kept by the call
		/// (`fillTreeNames(of:in:visits:declarationVisits:)`).
		var fillTreeVisits = FillTreeVisits(declarationCount: declarationCount)
		var namesDeclaredInFills = Set<String>()
		var fillTreeNamesByCall = [DeclarationID: FillTreeNames]()
		func readFillTreeNames(of call: DeclarationID) {
			// A top graph ends a fill's tree at each frontier, so what a call the module answered once declares is read from
			// that answer (`MockWorldsTreeNameListReader.fillTreeNamesByCall`), which a world built whole gave.
			let names: FillTreeNames
			if !answered.isEmpty, let key = callParts.key(ofCallOf: world.scope(of: call)), let answer = answered[key] {
				fillVisits += 1
				names = answer
			} else {
				names = Self.fillTreeNames(of: call, in: world, visits: &fillTreeVisits, declarationVisits: &fillVisits)
			}
			namesDeclaredInFills.formUnion(names.labels)
			fillTreeNamesByCall[call] = names
		}
		var reached = [DeclarationID]()
		var holdsTwin = false
		var isReached = [Bool](repeating: false, count: declarationCount)
		var pending: [DeclarationID] = [start]
		isReached[Int(start)] = true
		while let declaration = pending.popLast() {
			visits += 1
			reached.append(declaration)
			// A call is a leaf of the names, as `children(of:declaredBy:in:)` reads no fill; a hole's site is a place, a child
			// that builds nothing beneath it (`Children.sites`).
			if declaration != start, passesFill(declaration) {
				readFillTreeNames(of: declaration)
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
		var isOnMixedSendableCycle = [Bool](repeating: false, count: declarationCount)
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
					isOnMixedSendableCycle[Int(built.nodes[node])] = true
				} else {
					isInSendableCycle[Int(built.nodes[node])] = true
				}
			}
		}
		return Reach(reached: reached, childrenByDeclaration: childrenByDeclaration, built: built, namesDeclaredInFills: namesDeclaredInFills, fillTreeNamesByCall: fillTreeNamesByCall, holdsSendableWrapperOnCycle: holdsSendableWrapperOnCycle, holdsTwin: holdsTwin, isInSendableCycle: isInSendableCycle, isOnMixedSendableCycle: isOnMixedSendableCycle)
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

	/// The most declarations, its chains merged, a component may hold for `hidden(in:uncoveredLabels:dependenciesOf:uncoveredDependenciesOf:uncoveredBeneathFrontier:cycleIdentityOf:declarationVisits:exactSearchVisits:)`
	/// to search it exactly where its bounds differ: at most `2 × 10 × 2^10` states a search, a constant. A larger component
	/// keeps the refusal (`Refusal.hiddenOnCycle`).
	static let exactSearchComponentLimit = 10

	/// The uncovered dependencies a builder function around their creators hides, over `built`, the world's built edges:
	/// exact where the labels are declared on no cycle, and `nil` where a declaration on a cycle hides one on some
	/// bound of the paths that repeat no declaration and not on the other, in a component too large to search exactly
	/// (`exactSearchComponentLimit`). `uncoveredBeneathFrontier` gives what a frontier
	/// of a mock world's top graph leaves uncovered in its subtree, hidden where the subtree hides it or where a label
	/// handed down to the frontier names it: the table shares nothing on or beneath a cycle (`MockWorldsTable`), so no
	/// declaration on a cycle reaches a frontier.
	private static func hidden(
		in built: OrderedGraph<DeclarationID>,
		uncoveredLabels: Set<String>,
		dependenciesOf: (DeclarationID) -> [Dependency],
		uncoveredDependenciesOf: (DeclarationID) -> [Dependency],
		uncoveredBeneathFrontier: (DeclarationID) -> [TypeFactsGraph.FrontierRows.TreeNames.UncoveredDependency],
		cycleIdentityOf: (DeclarationID) -> CycleID,
		declarationVisits: inout Int,
		exactSearchVisits: inout Int,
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
		/// The nodes with an edge to each node, filled where the exact search first needs them.
		var predecessorsByNode = [[Int]]()
		/// Whether a path from the root through `declarer` reaches `creator` repeating no declaration, found exactly where the
		/// component holding `declarer` has at most `exactSearchComponentLimit` declarations once its chains are merged, else
		/// `nil`. A path that repeats nothing enters that component once and leaves it once, since no component it leaves
		/// reaches it again, and every declaration outside it reaches the next without repeating one: so the search walks the
		/// component alone, from each declaration the root's path can enter it at, through `declarer`, to `creator` or a
		/// declaration with an edge out of the component to one that reaches `creator`. A declaration of the component that
		/// is none of those, with one edge in from the component and one out to it, and no other declaration of its identity
		/// there, is a link of a chain: a path takes it only between its two neighbors, at most once since it takes the one
		/// before it at most once, so the search steps over it. It keeps the identities a path took as a bit set and remembers
		/// each state that reaches nothing, so it visits at most `2 × limit × 2^limit` states, whatever the order of the edges.
		func reachesRepeatingNothing(through declarer: Int, to creator: Int) -> Bool? {
			let component = built.componentByNode[declarer]
			let members = membersByComponent[Int(component)]
			if predecessorsByNode.isEmpty {
				predecessorsByNode = [[Int]](repeating: [], count: nodeCount)
				for node in 0..<nodeCount {
					for target in built.edges(from: node) {
						predecessorsByNode[Int(target)].append(node)
					}
				}
			}
			var reachesCreator = [Bool](repeating: false, count: nodeCount)
			reachesCreator[creator] = true
			var pending = [creator]
			while let node = pending.popLast() {
				exactSearchVisits += 1
				for source in predecessorsByNode[node] where !reachesCreator[source] {
					reachesCreator[source] = true
					pending.append(source)
				}
			}
			let rootIsInComponent = built.componentByNode[0] == component
			func isEntry(_ member: Int) -> Bool {
				rootIsInComponent ? member == 0 : predecessorsByNode[member].contains { built.componentByNode[$0] != component }
			}
			func isEnd(_ member: Int) -> Bool {
				member == creator || built.edges(from: member).contains { built.componentByNode[Int($0)] != component && reachesCreator[Int($0)] }
			}
			let isPassedOver = membersNoPathRepeatingNothingTakes(
				members,
				keeping: { $0 == declarer || $0 == creator || isEntry($0) || isEnd($0) },
				isEntry: isEntry,
				isEnd: isEnd,
				targetsInComponent: { member in built.edges(from: member).map { Int($0) }.filter { built.componentByNode[$0] == component } },
			)
			func targetsInComponent(of member: Int) -> [Int] {
				built.edges(from: member).map { Int($0) }.filter { built.componentByNode[$0] == component && !isPassedOver.contains($0) }
			}
			var memberCountByIdentity = [CycleID: Int]()
			for member in members {
				memberCountByIdentity[cycleIdentityOf(built.nodes[member]), default: 0] += 1
			}
			let isLink = Set(members.filter { member in
				exactSearchVisits += 1
				return !isPassedOver.contains(member) && member != declarer && member != creator && !isEntry(member) && !isEnd(member)
					&& predecessorsByNode[member].count(where: { built.componentByNode[$0] == component && !isPassedOver.contains($0) }) == 1
					&& targetsInComponent(of: member).count == 1
					&& memberCountByIdentity[cycleIdentityOf(built.nodes[member])] == 1
			})
			let kept = members.filter { !isLink.contains($0) && !isPassedOver.contains($0) }
			guard kept.count <= exactSearchComponentLimit else { return nil }
			var localIndexByNode = [Int: Int]()
			// A path closes where it meets a declaration of an identity it took, as cycle validation compares them
			// (`TypeFactsGraph.cycleIdentitiesAndTwins(count:declaration:)`), so the bits a path takes are its identities'.
			var identityBitByIdentity = [CycleID: Int]()
			var identityBits = [Int]()
			for (index, member) in kept.enumerated() {
				localIndexByNode[member] = index
				let identity = cycleIdentityOf(built.nodes[member])
				let bit = identityBitByIdentity[identity, default: identityBitByIdentity.count]
				identityBitByIdentity[identity] = bit
				identityBits.append(1 << bit)
			}
			// Each kept declaration's targets in the component, past the links of the chains it starts.
			let targetsByIndex = kept.map { member in
				targetsInComponent(of: member).map { target in
					var next = target
					while isLink.contains(next) {
						exactSearchVisits += 1
						next = targetsInComponent(of: next)[0]
					}
					return localIndexByNode[next, default: 0]
				}
			}
			let entries = kept.indices.filter { isEntry(kept[$0]) }
			let ends = kept.map(isEnd)
			let declarerIndex = localIndexByNode[declarer, default: 0]
			var statesReachingNothing = Set<Int>()
			func search(from index: Int, taken: Int, hasPassedDeclarer: Bool) -> Bool {
				let hasPassedDeclarer = hasPassedDeclarer || index == declarerIndex
				guard !hasPassedDeclarer || !ends[index] else { return true }
				let state = (taken * exactSearchComponentLimit + index) * 2 + (hasPassedDeclarer ? 1 : 0)
				guard statesReachingNothing.insert(state).inserted else { return false }
				exactSearchVisits += 1
				for targetIndex in targetsByIndex[index] where taken & identityBits[targetIndex] == 0 {
					guard !search(from: targetIndex, taken: taken | identityBits[targetIndex], hasPassedDeclarer: hasPassedDeclarer) else { return true }
				}
				return false
			}
			return entries.contains { search(from: $0, taken: identityBits[$0], hasPassedDeclarer: false) }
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
				// The bounds differ: the component's exact answer, where it is small enough to find one.
				let isExact = isShownToRepeatNothing ? true : reachesRepeatingNothing(through: declarer, to: creator)
				for dependency in hiddenByDeclarer {
					switch isExact {
					case true?:
						hidden.insert(dependency.property)
					case false?:
						continue
					case nil:
						hiddenOnlyAbove.insert(dependency.property)
					}
				}
			}
		}
		return hiddenOnlyAbove.isSubset(of: hidden) ? hidden : nil
	}

	/// The members of a strongly connected component that no path from an entry of it to an end of it takes without
	/// repeating a declaration, among those `keeping` does not keep: a member whose immediate dominator from the entries is
	/// on every path from it to an end, or whose immediate dominator toward the ends is on every path from an entry to it.
	/// A path through such a member takes that other member before it and again after it. A ladder of declarations that
	/// each build the next and the one that built the first is such a set, as are its rungs past the first: every way
	/// into them and every way out passes that one declaration. Two dominator trees over the component, and one interval
	/// test each member, so the work is that of the dominator walks, whatever the size of the component.
	private static func membersNoPathRepeatingNothingTakes(
		_ members: [Int],
		keeping: (Int) -> Bool,
		isEntry: (Int) -> Bool,
		isEnd: (Int) -> Bool,
		targetsInComponent: (Int) -> [Int],
	) -> Set<Int> {
		let count = members.count
		var localIndexByNode = [Int: Int]()
		for (index, member) in members.enumerated() {
			localIndexByNode[member] = index
		}
		// Local edges, and a source before the entries (index `count`) and a sink after the ends (index `count` too, in the
		// reversed graph).
		var targetsByIndex = [[Int]](repeating: [], count: count + 1)
		var sourcesByIndex = [[Int]](repeating: [], count: count + 1)
		for (index, member) in members.enumerated() {
			for target in targetsInComponent(member) {
				guard let targetIndex = localIndexByNode[target] else { continue }
				targetsByIndex[index].append(targetIndex)
				sourcesByIndex[targetIndex].append(index)
			}
		}
		for (index, member) in members.enumerated() where isEntry(member) {
			targetsByIndex[count].append(index)
		}
		for (index, member) in members.enumerated() where isEnd(member) {
			sourcesByIndex[count].append(index)
		}
		let fromEntries = immediateDominators(count: count + 1, root: count, successors: targetsByIndex)
		let towardEnds = immediateDominators(count: count + 1, root: count, successors: sourcesByIndex)
		let entryIntervals = treeIntervals(dominators: fromEntries, root: count)
		let endIntervals = treeIntervals(dominators: towardEnds, root: count)
		func isAncestor(_ ancestor: Int, of node: Int, in intervals: [(enter: Int, leave: Int)]) -> Bool {
			intervals[ancestor].enter >= 0 && intervals[node].enter >= 0
				&& intervals[ancestor].enter <= intervals[node].enter && intervals[node].leave <= intervals[ancestor].leave
		}
		var passedOver = Set<Int>()
		for (index, member) in members.enumerated() where !keeping(member) {
			let entryDominator = fromEntries[index]
			let endDominator = towardEnds[index]
			guard entryDominator >= 0, endDominator >= 0 else { continue }
			if entryDominator != count, isAncestor(entryDominator, of: index, in: endIntervals) {
				passedOver.insert(member)
			} else if endDominator != count, isAncestor(endDominator, of: index, in: entryIntervals) {
				passedOver.insert(member)
			}
		}
		return passedOver
	}

	/// The immediate dominator of each node of a graph given by `successors` from `root`, -1 for one `root` does not reach
	/// (`root`'s is itself).
	private static func immediateDominators(count: Int, root: Int, successors: [[Int]]) -> [Int] {
		var postorderNumber = [Int](repeating: -1, count: count)
		var postorder = [Int]()
		var isVisited = [Bool](repeating: false, count: count)
		var predecessors = [[Int]](repeating: [], count: count)
		var frames = [(node: root, next: 0)]
		isVisited[root] = true
		while var frame = frames.popLast() {
			if frame.next < successors[frame.node].count {
				let target = successors[frame.node][frame.next]
				frame.next += 1
				frames.append(frame)
				predecessors[target].append(frame.node)
				if !isVisited[target] {
					isVisited[target] = true
					frames.append((target, 0))
				}
			} else {
				postorderNumber[frame.node] = postorder.count
				postorder.append(frame.node)
			}
		}
		var dominators = [Int](repeating: -1, count: count)
		dominators[root] = root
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
			for node in postorder.reversed() where node != root {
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

	/// The entry and leave numbers of each node in the tree `dominators` gives, (-1, -1) for a node outside it.
	private static func treeIntervals(dominators: [Int], root: Int) -> [(enter: Int, leave: Int)] {
		var children = [[Int]](repeating: [], count: dominators.count)
		for node in dominators.indices where node != root && dominators[node] >= 0 {
			children[dominators[node]].append(node)
		}
		var intervals = [(enter: Int, leave: Int)](repeating: (-1, -1), count: dominators.count)
		var clock = 0
		var frames = [(node: root, isLeaving: false)]
		while let frame = frames.popLast() {
			guard !frame.isLeaving else {
				intervals[frame.node].leave = clock
				clock += 1
				continue
			}
			intervals[frame.node].enter = clock
			clock += 1
			frames.append((frame.node, true))
			for child in children[frame.node].reversed() {
				frames.append((child, false))
			}
		}
		return intervals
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
		// before its nodes, where a fill's read finds it (`FillCallerSources.readsAnsweredAboveRoot`).
		let readOnlyByFills = readFromAboveOnlyByFills(at: Int(declaration), in: world)
		rowElementsRead += readOnlyByFills.columnsRead
		let readByFills = Set(readOnlyByFills.required).union(readOnlyByFills.onlyIfAvailable)
		// What the fills read only through calls of other modules' public mocks that each omit it is read by nothing: the calls
		// pass `nil` (`FillFacts.labelsOmittedByEveryPublicMockCall(atOrBeneath:in:)`).
		let labelsOmittedInFills = leavesOutReceivesBoundNowhere && !readByFills.isEmpty && receives.publicMockCallRows != nil ? FillFacts.labelsOmittedByEveryPublicMockCall(atOrBeneath: declaration, in: world) : []
		var omittedByEveryPublicMockCall = Set<Property>()
		for property in properties(receives.received).union(readByFills) {
			if let index = bound.firstIndex(of: property) {
				receivedProperties.insert(bound[index])
			} else {
				receivedProperties.insert(property)
				if leavesOutReceivesBoundNowhere, !readByFills.contains(property) || labelsOmittedInFills.contains(property.label), !forwardedProperties.contains(property), !forwardedProperties.contains(property.asUnwrappedProperty) {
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

	/// A receive in a mock root's tree: the type that declares it, the property it receives from the types above it (the
	/// fulfilling property of an alias), and where it is declared.
	struct Receive {
		let receivingType: TypeDescription
		let receivedProperty: Property
		let declarationLocation: Dependency.DeclarationLocation?
	}

	/// The first receive of `holeProperty`'s label in the tree of the mock root whose world is `world` that a declaration of
	/// `holeProperty` does not provide, in the order the tree's property nodes first meet the types it builds (each type
	/// before its children, depth first in generation order, as `builtInstantiables(ofWorld:)` meets them), every type's
	/// dependencies in declaration order, beneath no type that declares the label itself; `nil` where none does. A public
	/// mock's finding of a hole bound apart names it (`PublicMockFinding.holeSiteBoundApart(_:receive:of:)`).
	static func firstReceive(ofLabelOf holeProperty: Property, inWorld world: TypeFactsGraph) -> Receive? {
		let declaredProperties: Set<Property> = [holeProperty, holeProperty.asValidatedForDependencyCycles]
		/// The property a dependency receives from the types above it: the fulfilling property of an alias, the declared
		/// property of a receive, and `nil` for a property the type declares.
		func receivedProperty(of dependency: Dependency) -> Property? {
			switch dependency.source {
			case .received:
				dependency.property
			case let .aliased(fulfillingProperty, _, _):
				fulfillingProperty
			case .instantiated, .forwarded:
				nil
			}
		}
		func builtChildren(of declaration: DeclarationID) -> [DeclarationID] {
			children(of: declaration, declaredBy: world.scope(of: declaration).instantiable.dependencies, in: world).built.map(\.declaration)
		}
		var isVisited = [Bool](repeating: false, count: world.declarationCount)
		isVisited[0] = true
		// Each child before the next, so the last pushed is visited first.
		var pending = Array(builtChildren(of: 0).reversed())
		while let declaration = pending.popLast() {
			guard !isVisited[Int(declaration)] else { continue }
			isVisited[Int(declaration)] = true
			let instantiable = world.scope(of: declaration).instantiable
			for dependency in instantiable.dependencies {
				guard let property = receivedProperty(of: dependency), property.label == holeProperty.label, !ScopeGenerator.provides(property, declaredProperties: declaredProperties, forwardedProperties: []) else { continue }
				return Receive(receivingType: instantiable.concreteInstantiable, receivedProperty: property, declarationLocation: dependency.declarationLocation)
			}
			// A type that declares the label itself is what the types it builds receive under it.
			guard !instantiable.dependencies.contains(where: { !$0.source.isReceived && $0.property.label == holeProperty.label }) else { continue }
			pending.append(contentsOf: builtChildren(of: declaration).reversed())
		}
		return nil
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

/// What `promoteMockRootScope` decides of a mock root before its tree is built, which the world's names
/// read (`MockTreeNamesObservation.recordsMockRootPromotion`).
struct MockRootPromotion: Sendable {
	let mockedType: TypeDescription
	/// What the mock root binds of what its tree and its promoted scopes' trees receive (`allReceived`), each in the most
	/// explicit spelling its receivers give.
	let received: Set<Property>
}

/// What a run hands on of each mock root's promotion, which the world's names read.
enum MockTreeNamesObservation {
	/// Handed what `promoteMockRootScope` decides of each mock root before its tree is built
	/// (`DependencyTreeGenerator.generateMockCode`).
	@TaskLocal static var recordsMockRootPromotion: TaskLocalFunction<@Sendable (MockRootPromotion) -> Void>?
}
