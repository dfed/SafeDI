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

/// Which fills of a world's calls build their tree in a `@Sendable` function of their own: the per-type facts' column of
/// the tree's mark, `ScopeGenerator.buildsInSendableFunction(ofFill:)`.
///
/// The tree decides it once per call, bottom-up: each fill and dispatcher of the call
/// is a node of a worklist that starts `@Sendable` where the seam takes the fill `@Sendable`, where it is a dispatcher of
/// the `@Sendable` family, or where a `@Sendable` function inside the call's fills that does not enclose the call refers to
/// it, and a node made `@Sendable` makes `@Sendable` every node it refers to. What the fills refer to of an enclosing
/// call's fills and dispatchers is the enclosing fill a call inside them passes, the enclosing dispatcher it passes by name
/// or a case of its own reuses, and each such reference is made inside a `@Sendable` function where the call passes it to a
/// builder that takes it `@Sendable` or a scope between the reference and the enclosing call builds in a `@Sendable`
/// function: a `Sendable` wrapper's, or one a cycle makes `@Sendable` (`ScopeGenerator.cycleClosings`).
///
/// The fold is one walk up the call nesting, over the world's graph, in which each node is finished once: each node's
/// summary is the set of keys of fills and dispatchers its subtree refers to (a key names a fill by its place, a
/// dispatcher by its enum, so it names the same fill or dispatcher wherever the node sits), each marked where some
/// reference to it is made inside a `@Sendable` function, and a call reads its fills' summaries, never their nodes. A key
/// is resolved at each call that has it: every call between a reference and the outermost call that has the key builds
/// that fill or dispatcher again in the tree, which passes the outermost's on. A summary so keeps a key as long as a call
/// further out may have it, and drops it where the last such call is finished (`Components.isResolved(_:above:)`): what
/// goes up is what the subtree still reads from above. It moves up, and is copied only where a second path reads it. Which
/// calls enclose a node is never an input: the summary's keys say what they refer to, not where it is declared.
///
/// A node shared by several paths is walked from the first that reaches it, and an edge to a node the walk is still
/// building is a back edge: one with no fill edge between the two closes a cycle, which refers to the builder function it
/// closes on and so to no fill, but makes that function `@Sendable` where a `@Sendable` function lies between; one with a
/// fill edge between builds its target again inside the fill, a call that hands on every fill of its own the enclosing
/// call already passes, and so refers to its keys alone; any other type refers there to all that the loop does. A fill edge of a call inside a call that passes the same key's
/// fill, one the walk has open, is that fill built again, so it takes the column of the outermost such call, decided
/// when that call is finished. Held only while the graph is built.
///
/// The first walk of a loop ends at the calls and builder functions that are open where it enters the loop, so a node of
/// the loop then holds less than its subtree refers to where a later path enters the loop at it. Such a path reads what the
/// whole loop refers to (`LoopReferences`), also through a call's fill, so that no order of the paths decides. A public
/// mock's caller passes a builder for each form that the fills ask for, so its trees are read so, and a type of its trees
/// built again inside a fill beneath it refers there to all that the loop does. A library type's and an
/// app's code read what the first walk found: a plain call that a loop also leads to from a `@Sendable` function counts as
/// plain there, and what such a loop hands on follows from that (`SeamDeclarationGraph.PlacesOfEveryHoleType`).
enum TypeFactsFillSendability {
	/// A fill a call passes: the edge it is passed along, its key, and whether the seam takes it `@Sendable`.
	struct Fill {
		let edge: Int32
		let key: Int32
		let holeIsSendable: Bool
	}

	/// A dispatcher a call declares, as the tree declares it where no enclosing call declares one of its enum: its key, whether
	/// it is of the `@Sendable` family or a `Sendable` level of a called seam leads to it, and the keys of the fills and dispatchers its cases hand on to.
	struct Dispatcher {
		let key: Int32
		let isSendableFamily: Bool
		let targets: [Int32]
	}

	/// A dispatcher a call's record declares, keyed by text rather than by a world's IDs: it reads the call's record alone
	/// (its called builders, and the sites its fills fill), so a store of record facts makes it once per record
	/// (`TypeFactsRecordFacts.ByRecord.callDispatchers(of:)`), and each world that reaches the call interns its
	/// keys.
	struct RecordDispatcher: Sendable {
		let key: String
		let isSendableFamily: Bool
		let targets: [String]
	}

	/// The dispatchers the tree declares for the call `scope` makes where no enclosing call declares one of their enums
	/// (`ScopeGenerator.FillDispatcher.dispatchers(of:filledSites:decidesPerRoute:)`), which `FillsOfCall` reads too. Each
	/// make is counted (`GenerationWork.Step.makingFillSendabilityDispatchers`).
	static func callDispatchers(of scope: ConstructionScope) -> [ScopeGenerator.FillDispatcher] {
		guard let calledBuilders = scope.calledBuilders else { return [] }
		GenerationWork.record(1, by: .makingFillSendabilityDispatchers)
		var filledSites = Set<SeamSignature.Hole.Site>()
		for case let .fill(hole, _, _) in scope.holeArguments {
			filledSites.insert(hole.site)
		}
		return ScopeGenerator.FillDispatcher.dispatchers(
			of: calledBuilders,
			filledSites: filledSites,
			decidesPerRoute: scope.publicMockCall != nil,
		)
	}

	/// What decides the sendability of the fills of a call whose dispatchers are `dispatchers` (`callDispatchers(of:)`).
	static func recordDispatchers(of dispatchers: [ScopeGenerator.FillDispatcher]) -> [RecordDispatcher] {
		let passesSendableLevelByKey = LevelsPassedThrough(among: dispatchers).passesSendableLevel(countedAs: .foldingFillSendability)
		var keysReachedFromSendableLevel = Set<String>()
		var targetsByDispatcher = [[String]]()
		let ownDispatchers = dispatchers.filter { !$0.isPassedThrough }
		for dispatcher in ownDispatchers {
			targetsByDispatcher.append(dispatcher.cases.compactMap { dispatcherCase in
				guard let target = dispatcherCase.target else { return nil }
				guard let level = target.levelPassedThrough else { return target.key }
				// A level that no way leaves leads to nothing the call declares.
				guard let passesSendableLevel = passesSendableLevelByKey[level] else { return nil }
				if passesSendableLevel {
					keysReachedFromSendableLevel.insert(target.key)
				}
				return target.key
			})
		}
		return zip(ownDispatchers, targetsByDispatcher).map { dispatcher, targets in
			RecordDispatcher(
				key: dispatcher.key,
				isSendableFamily: dispatcher.isSendableFamily || keysReachedFromSendableLevel.contains(dispatcher.key),
				targets: targets,
			)
		}
	}

	/// A node that passes fills.
	struct Call {
		let node: Int32
		let fills: [Fill]
		let dispatchers: [Dispatcher]
	}

	/// What a fill's tree refers to.
	private struct FillReferences {
		let key: Int32
		var references: References
	}

	/// The keys of the fills and dispatchers a subtree refers to. Joining two takes the smaller into the larger, so handing
	/// a node's up to the one node that reads them costs what the node adds, never what it holds.
	private struct References {
		/// How much of what the loop at hand refers to is read as a whole, without its keys: a path that enters a loop's node
		/// again, from inside the loop, refers to all the loop does.
		enum LoopRead: Int {
			case none
			case read
			/// Read inside a `@Sendable` function.
			case readFromSendableFunction
		}

		/// The keys no reference to which is made inside a `@Sendable` function.
		private(set) var plain = Set<Int32>()
		/// The keys some reference to which is.
		private(set) var fromSendableFunction = Set<Int32>()
		var loopRead = LoopRead.none

		var count: Int {
			plain.count + fromSendableFunction.count
		}

		func contains(_ key: Int32) -> Bool {
			plain.contains(key) || fromSendableFunction.contains(key)
		}

		/// Whether some reference to `key`, which a call of the loop at hand has where a loop is read, is made inside a
		/// `@Sendable` function.
		/// - Parameter isFromSendableFunctionInLoop: Whether the loop at hand refers to a key so, whichever way it is entered.
		func isFromSendableFunction(_ key: Int32, isFromSendableFunctionInLoop: (Int32) -> Bool) -> Bool {
			switch loopRead {
			case .none:
				fromSendableFunction.contains(key)
			case .read:
				fromSendableFunction.contains(key) || isFromSendableFunctionInLoop(key)
			case .readFromSendableFunction:
				true
			}
		}

		mutating func insert(_ key: Int32, isFromSendableFunction: Bool) {
			if isFromSendableFunction {
				plain.remove(key)
				fromSendableFunction.insert(key)
			} else if !fromSendableFunction.contains(key) {
				plain.insert(key)
			}
		}

		mutating func raiseLoopRead(to loopRead: LoopRead) {
			if loopRead.rawValue > self.loopRead.rawValue {
				self.loopRead = loopRead
			}
		}

		mutating func formUnion(_ other: consuming References, work: inout Int) {
			if other.count > count {
				swap(&self, &other)
			}
			for key in other.fromSendableFunction {
				insert(key, isFromSendableFunction: true)
			}
			for key in other.plain {
				insert(key, isFromSendableFunction: false)
			}
			raiseLoopRead(to: other.loopRead)
			work += other.count
		}

		/// Makes every reference one from inside a `@Sendable` function.
		mutating func moveIntoSendableFunction(work: inout Int) {
			if plain.count > fromSendableFunction.count {
				swap(&plain, &fromSendableFunction)
			}
			work += plain.count
			fromSendableFunction.formUnion(plain)
			plain = []
			if loopRead == .read {
				loopRead = .readFromSendableFunction
			}
		}

		/// Takes out everything, so that whoever takes it holds it alone and adds to it without copying it.
		mutating func takeAll() -> References {
			var taken = References()
			swap(&self, &taken)
			return taken
		}

		/// Takes out what is referred to from inside a `@Sendable` function, with how the loop is read.
		mutating func takeFromSendableFunction() -> References {
			var taken = References()
			taken.loopRead = loopRead
			swap(&taken.fromSendableFunction, &fromSendableFunction)
			return taken
		}

		/// Takes out the keys for which `isTaken` holds.
		mutating func takeKeys(where isTaken: (Int32) -> Bool) -> References {
			var taken = References()
			taken.plain = plain.filter(isTaken)
			taken.fromSendableFunction = fromSendableFunction.filter(isTaken)
			plain.subtract(taken.plain)
			fromSendableFunction.subtract(taken.fromSendableFunction)
			return taken
		}

		/// Adds the keys that calls refer to of their own (`addOwnKeys(of:work:)`), and hands on what each of the calls' keys
		/// stands for, as the tree's worklist sees them (`ScopeGenerator.sendableFills`): a key referred to inside a `@Sendable`
		/// function builds its fill's tree in one, so what the tree refers to is referred to inside one too.
		/// - Parameters:
		///   - calls: The calls at hand, which are one, or all of a loop.
		///   - fills: What each of their fills' trees refers to, by the fill's key, which is taken out.
		///   - keysBuildingLoop: The keys of the fills whose tree is the loop the calls are in.
		///   - isFromSendableFunctionInLoop: Whether the loop refers to a key of the calls inside a `@Sendable` function.
		mutating func add(_ calls: [Call], fills: inout [FillReferences], keysBuildingLoop: Set<Int32>, isFromSendableFunctionInLoop: (Int32) -> Bool, work: inout Int) {
			// The calls' keys, each once, in their order, which decides what the joins cost and nothing else.
			var ownKeys = [Int32]()
			var isOwnKey = Set<Int32>()
			var handedOnByKey = [Int32: [Int32]]()
			for call in calls {
				addOwnKeys(of: call, work: &work)
				for key in call.fills.map(\.key) + call.dispatchers.map(\.key) where isOwnKey.insert(key).inserted {
					ownKeys.append(key)
				}
				for dispatcher in call.dispatchers {
					handedOnByKey[dispatcher.key, default: []] += dispatcher.targets
				}
			}
			var fillPositionsByKey = [Int32: [Int]]()
			for position in fills.indices {
				formUnion(fills[position].references.takeFromSendableFunction(), work: &work)
				fillPositionsByKey[fills[position].key, default: []].append(position)
			}
			var isVisited = Set<Int32>()
			var keysToVisit = ownKeys.filter { isFromSendableFunction($0, isFromSendableFunctionInLoop: isFromSendableFunctionInLoop) }
			while let key = keysToVisit.popLast() {
				guard isVisited.insert(key).inserted else { continue }
				work += 1
				let loopReadBefore = loopRead
				if keysBuildingLoop.contains(key) {
					raiseLoopRead(to: .readFromSendableFunction)
				}
				for reference in handedOnByKey[key] ?? [] {
					work += 1
					insert(reference, isFromSendableFunction: true)
					if isOwnKey.contains(reference) {
						keysToVisit.append(reference)
					}
				}
				for position in fillPositionsByKey[key] ?? [] {
					var references = fills[position].references.takeAll()
					references.moveIntoSendableFunction(work: &work)
					keysToVisit += references.count < ownKeys.count
						? references.fromSendableFunction.filter(isOwnKey.contains).sorted()
						: ownKeys.filter(references.contains)
					work += min(references.count, ownKeys.count)
					formUnion(references, work: &work)
				}
				if loopRead != loopReadBefore {
					keysToVisit += ownKeys.filter { isFromSendableFunction($0, isFromSendableFunctionInLoop: isFromSendableFunctionInLoop) }
					work += ownKeys.count
				}
			}
			for position in fills.indices {
				formUnion(fills[position].references.takeAll(), work: &work)
			}
		}

		/// Adds the keys a call refers to of its own: each fill's, marked where the seam takes it `@Sendable`, and each
		/// dispatcher's, marked where it is of the `@Sendable` family, as the call refers to them where it builds them again
		/// inside a fill of an enclosing call that has them.
		mutating func addOwnKeys(of call: Call, work: inout Int) {
			for fill in call.fills {
				insert(fill.key, isFromSendableFunction: fill.holeIsSendable)
			}
			for dispatcher in call.dispatchers {
				insert(dispatcher.key, isFromSendableFunction: dispatcher.isSendableFamily)
			}
			work += call.fills.count + call.dispatchers.count
		}
	}

	/// What the fold hands up from one component of a graph to the next, and what it finds of the graph's loops before its
	/// walk, which meets a loop first where the order of the paths says.
	private struct Components {
		init(graph: OrderedGraph<TypeFactsDeclaration>, calls: [Call], work: inout Int) {
			// A component is numbered after every component it reaches.
			componentByNode = ScopeGenerator.stronglyConnectedComponents(of: graph.nodes.indices.map { Set(graph.edges(from: $0).map(Int.init)) })
			var nodesByComponent = [[Int]](repeating: [], count: (componentByNode.max() ?? -1) + 1)
			for (node, component) in componentByNode.enumerated() {
				nodesByComponent[component].append(node)
			}
			self.nodesByComponent = nodesByComponent
			var isEnteredFromOutside = [Bool](repeating: false, count: graph.nodes.count)
			for node in graph.nodes.indices {
				for target in graph.edges(from: node) where componentByNode[Int(target)] != componentByNode[node] {
					isEnteredFromOutside[Int(target)] = true
				}
			}
			self.isEnteredFromOutside = isEnteredFromOutside
			work += graph.nodes.count + graph.edgeCount
			var keyByFillEdge = [Int32?](repeating: nil, count: graph.edgeCount)
			var componentsByKey = [KeyOfTree: Set<Int>]()
			// An edge from one tree into another says that trees share nodes, and then the calls of one lie beneath the other's:
			// the trees count as one. A module's graph has such edges, whose trees are numbered by component.
			let treesShareNodes = graph.nodes.indices.contains { node in
				graph.edges(from: node).contains { graph.nodes[Int($0)].key.tree != graph.nodes[node].key.tree }
			}
			work += graph.nodes.count + graph.edgeCount
			treeByComponent = nodesByComponent.map { graph.nodes[treesShareNodes ? 0 : $0[0]].key.tree }
			for call in calls {
				let component = componentByNode[Int(call.node)]
				for key in call.fills.map(\.key) + call.dispatchers.map(\.key) {
					componentsByKey[KeyOfTree(tree: treeByComponent[component], key: key), default: []].insert(component)
				}
				for fill in call.fills {
					keyByFillEdge[Int(fill.edge)] = fill.key
				}
			}
			self.keyByFillEdge = keyByFillEdge
			// A key that the calls of one component have is resolved there, so only the others ask what is above.
			componentsByKey = componentsByKey.filter { $0.value.count > 1 }
			guard !componentsByKey.isEmpty else {
				heights = []
				callsByKey = [:]
				return
			}
			var heights = [Int](repeating: 0, count: nodesByComponent.count)
			for (component, nodes) in nodesByComponent.enumerated() {
				for node in nodes {
					for target in graph.edges(from: node) where componentByNode[Int(target)] != component {
						heights[component] = max(heights[component], heights[componentByNode[Int(target)]] + 1)
					}
				}
			}
			work += graph.nodes.count + graph.edgeCount
			self.heights = heights
			callsByKey = componentsByKey.mapValues { components in
				var lastComponent = -1
				return components.sorted { (heights[$0], $0) > (heights[$1], $1) }.map { component in
					lastComponent = max(lastComponent, component)
					return (heights[component], lastComponent)
				}
			}
		}

		/// Whether a call above `component` may resolve `key`. A component above another is higher and numbered after it, so
		/// one that has the key and is both counts as above it. Of two components beside each other, mostly one is the higher
		/// and the other numbered after it, or the key goes up a branch on which no call has it, but no higher than the highest
		/// call that has it.
		func isResolved(_ key: Int32, above component: Int) -> Bool {
			guard let calls = callsByKey[KeyOfTree(tree: treeByComponent[component], key: key)] else { return false }
			// The higher calls come first: the last of them says the last component of all.
			var low = 0
			var high = calls.count
			while low < high {
				let middle = (low + high) / 2
				if calls[middle].height > heights[component] {
					low = middle + 1
				} else {
					high = middle
				}
			}
			return low > 0 && calls[low - 1].lastComponent > component
		}

		let componentByNode: [Int]
		let nodesByComponent: [[Int]]
		/// By node, whether an edge from another component leads to it.
		let isEnteredFromOutside: [Bool]
		/// By edge, the key of the fill it is.
		let keyByFillEdge: [Int32?]

		/// Trees that share nodes count as one (`init`).
		private struct KeyOfTree: Hashable {
			let tree: Int32
			let key: Int32
		}

		private let treeByComponent: [Int32]
		/// By component, how many components the longest way down from it passes.
		private let heights: [Int]
		/// By key that calls of several components have, those components from the highest down: the height of each, and the
		/// last numbered of it and those before it.
		private let callsByKey: [KeyOfTree: [(height: Int, lastComponent: Int)]]

		func isLoop(_ component: Int) -> Bool {
			nodesByComponent[component].count > 1
		}
	}

	/// What the nodes of each loop of a graph refer to, wherever the loop is entered: every node of a loop reaches every
	/// other, and what they reach beyond it. A fill's edge is a step of a loop like any other here. What a component refers to
	/// moves to the one edge into it, and is copied only for an edge more and for a loop, whose references are kept.
	private struct LoopReferences {
		init(components: Components, graph: OrderedGraph<TypeFactsDeclaration>, opensSendableFunction: [Bool], calls: [Call], callByNode: [Int32], work: inout Int) {
			var unreadEdgeCountByComponent = [Int](repeating: 0, count: components.nodesByComponent.count)
			for node in graph.nodes.indices {
				for target in graph.edges(from: node) where components.componentByNode[Int(target)] != components.componentByNode[node] {
					unreadEdgeCountByComponent[components.componentByNode[Int(target)]] += 1
				}
			}
			forAboveByComponent = [References](repeating: References(), count: components.nodesByComponent.count)
			resolvedByComponent = [References](repeating: References(), count: components.nodesByComponent.count)
			for (component, nodes) in components.nodesByComponent.enumerated() {
				var references = References()
				var fills = [FillReferences]()
				var keysBuildingLoop = Set<Int32>()
				for node in nodes {
					for edge in graph.edgeIndices(from: node) {
						let target = components.componentByNode[Int(graph.edgeTargets[edge])]
						let fillKey = components.keyByFillEdge[edge]
						if target == component {
							if let fillKey {
								keysBuildingLoop.insert(fillKey)
							}
							continue
						}
						unreadEdgeCountByComponent[target] -= 1
						let beneath: References
						if unreadEdgeCountByComponent[target] == 0, !components.isLoop(target) {
							beneath = forAboveByComponent[target].takeAll()
						} else {
							beneath = forAboveByComponent[target]
							work += beneath.count
						}
						if let fillKey {
							fills.append(FillReferences(key: fillKey, references: beneath))
						} else {
							references.formUnion(beneath, work: &work)
						}
					}
				}
				let callsOfComponent = nodes.filter { callByNode[$0] >= 0 }.map { calls[Int(callByNode[$0])] }
				for dispatcher in callsOfComponent.flatMap(\.dispatchers) {
					for key in dispatcher.targets {
						references.insert(key, isFromSendableFunction: false)
					}
				}
				references.add(callsOfComponent, fills: &fills, keysBuildingLoop: keysBuildingLoop, isFromSendableFunctionInLoop: { _ in false }, work: &work)
				if references.loopRead == .readFromSendableFunction || nodes.contains(where: { opensSendableFunction[$0] }) {
					references.moveIntoSendableFunction(work: &work)
				}
				references.loopRead = .none
				work += references.count
				resolvedByComponent[component] = references.takeKeys { !components.isResolved($0, above: component) }
				forAboveByComponent[component] = references
			}
		}

		/// By component, what it refers to that a call above it can resolve: a loop's alone is kept.
		private(set) var forAboveByComponent: [References]
		/// By component, what it refers to that no call above it can resolve.
		private var resolvedByComponent: [References]

		/// Whether some node of the loop `component` refers to `key` inside a `@Sendable` function, whichever way the loop is entered.
		func isFromSendableFunction(_ key: Int32, inLoop component: Int) -> Bool {
			forAboveByComponent[component].fromSendableFunction.contains(key) || resolvedByComponent[component].fromSendableFunction.contains(key)
		}
	}

	/// What the fold finds: of each fill, and of each node.
	struct Columns {
		/// Whether each edge's fill builds its tree in a `@Sendable` function, by edge position; `false` for an edge that is
		/// no fill.
		let fillBuildsInSendableFunction: [Bool]
		/// Whether each node's builder function is `@Sendable` (`ScopeGenerator.buildsInSendableFunction`) where the walk
		/// first reaches the node: its property is a `Sendable` wrapper's, or a cycle closed beneath it from inside a
		/// `@Sendable` function that does not enclose it refers to it. `false` for the root, which no builder function builds.
		/// Two places of one node can differ, where a cycle is entered at another of its nodes, which a node's column cannot
		/// say; and an edge to a node already finished does not hand on the cycles closed beneath it, which the tree's place
		/// there closes again (check 42 of the per-type facts' checks counts both).
		let nodeBuildsInSendableFunction: [Bool]
	}

	/// Whether each fill and each node builds in a `@Sendable` function.
	/// - Parameters:
	///   - opensSendableFunction: Whether each node builds in a `@Sendable` function of its own by the kind of its property:
	///     a `Sendable` wrapper's.
	///   - keyCount: How many keys the calls' fills and dispatchers name.
	///   - readsWholeLoops: Whether a path that enters a loop again reads what the whole loop refers to, as a mock's does.
	static func buildsInSendableFunction(
		in graph: OrderedGraph<TypeFactsDeclaration>,
		edgeIsFill: [Bool],
		opensSendableFunction: [Bool],
		calls: [Call],
		keyCount: Int,
		readsWholeLoops: Bool,
	) -> Columns {
		let nodeCount = graph.nodes.count
		var callByNode = [Int32](repeating: -1, count: nodeCount)
		for (index, call) in calls.enumerated() {
			callByNode[Int(call.node)] = Int32(index)
		}
		var column = [Bool](repeating: false, count: graph.edgeCount)
		// What each finished node refers to, while an edge not yet walked leads to it, but for a loop that is read whole.
		var references = [References](repeating: References(), count: nodeCount)
		var unwalkedEdgeCount = [Int32](repeating: 0, count: calls.isEmpty ? 0 : nodeCount)
		if !calls.isEmpty {
			for target in graph.edgeTargets {
				unwalkedEdgeCount[Int(target)] += 1
			}
		}
		// 0: not reached; 1: on the walk's stack; 2: finished.
		var state = [UInt8](repeating: 0, count: nodeCount)
		var fillEdgesAbove = [Int32](repeating: 0, count: nodeCount)
		// The cycles closed beneath each node that are not yet judged, as a list through `nextClosing`: each the node closed on.
		var closedOn = [Int32]()
		var nextClosing = [Int32]()
		var closingHead = [Int32](repeating: -1, count: nodeCount)
		var closingTail = [Int32](repeating: -1, count: nodeCount)
		var isMadeSendableByCycle = [Bool](repeating: false, count: nodeCount)
		// How many calls on the walk's stack pass each key's fill, and the fill edges of calls inside the outermost of them,
		// which build that call's fill again: each takes the column of the outermost call once it is decided.
		var openCallCountByKey = [Int32](repeating: 0, count: keyCount)
		var edgesAwaitingOutermostCallByKey = [[Int32]](repeating: [], count: keyCount)
		var work = 0
		// Without a call no key is referred to.
		let components = calls.isEmpty ? nil : Components(graph: graph, calls: calls, work: &work)
		// What the loops of the graph refer to, found where the walk first asks.
		var foundLoopReferences: LoopReferences?
		var workOfLoops = 0
		func readLoopReferences(of components: Components) -> LoopReferences {
			if let foundLoopReferences {
				return foundLoopReferences
			} else {
				let loopReferences = LoopReferences(components: components, graph: graph, opensSendableFunction: opensSendableFunction, calls: calls, callByNode: callByNode, work: &workOfLoops)
				foundLoopReferences = loopReferences
				return loopReferences
			}
		}

		struct Frame {
			let node: Int
			/// The edge the walk reached the node along; `nil` for a walk's start.
			let edge: Int?
			var nextEdge: Int
			var references = References()
			/// What the trees of the fills passed here refer to.
			var fills = [FillReferences]()
		}
		var frames = [Frame]()
		// The nodes of loops that the walk first reached from inside their loop, though an edge from outside leads to them too.
		var laterEntriesOfLoops = [Int]()
		/// Hands what the edge's target refers to to the walk's innermost node.
		func handUp(_ references: consuming References, along edge: Int, in components: Components) {
			if let key = components.keyByFillEdge[edge] {
				frames[frames.count - 1].fills.append(FillReferences(key: key, references: references))
			} else {
				frames[frames.count - 1].references.formUnion(references, work: &work)
			}
		}

		func open(_ node: Int) {
			state[node] = 1
			guard callByNode[node] >= 0 else { return }
			for fill in calls[Int(callByNode[node])].fills {
				openCallCountByKey[Int(fill.key)] += 1
			}
		}

		// Each root starts a walk: a world's graph has one, the mock worlds' shared graph one per declaration the worlds call
		// into, each the first node no earlier walk reached. A key is dropped where the last call of its tree that has it is
		// finished (`Components.isResolved(_:above:)`).
		for start in 0..<nodeCount where state[start] == 0 {
			frames = [Frame(node: start, edge: nil, nextEdge: graph.edgeOffset(of: start))]
			open(start)
			while let frame = frames.last {
				let node = frame.node
				let edges = graph.edgeIndices(from: node)
				if frame.nextEdge < edges.upperBound {
					let edge = frame.nextEdge
					frames[frames.count - 1].nextEdge += 1
					work += 1
					let target = Int(graph.edgeTargets[edge])
					if components != nil {
						unwalkedEdgeCount[target] -= 1
					}
					switch state[target] {
					case 0:
						open(target)
						fillEdgesAbove[target] = fillEdgesAbove[node] + (edgeIsFill[edge] ? 1 : 0)
						frames.append(Frame(node: target, edge: edge, nextEdge: graph.edgeOffset(of: target)))
						if let components, readsWholeLoops, components.isLoop(components.componentByNode[target]), components.componentByNode[target] == components.componentByNode[node], components.isEnteredFromOutside[target] {
							laterEntriesOfLoops.append(target)
						}
					case 1:
						if edgeIsFill[edge] {
							// A fill of the enclosing call, which this call passes on: its key is the call's own.
							continue
						} else if fillEdgesAbove[node] == fillEdgesAbove[target] {
							// A cycle closed on the target's builder function.
							let closing = Int32(closedOn.count)
							closedOn.append(Int32(target))
							nextClosing.append(-1)
							if closingTail[node] >= 0 {
								nextClosing[Int(closingTail[node])] = closing
							} else {
								closingHead[node] = closing
							}
							closingTail[node] = closing
						} else if callByNode[target] >= 0 {
							// The call built again inside a fill of its own, which passes on each fill it already passes.
							frames[frames.count - 1].references.addOwnKeys(of: calls[Int(callByNode[target])], work: &work)
						} else if readsWholeLoops {
							// A type built again inside a fill beneath it builds there what it builds anywhere, also through the calls that the
							// walk has yet to reach from it.
							frames[frames.count - 1].references.raiseLoopRead(to: .read)
						}
					default:
						guard let components else { continue }
						let component = components.componentByNode[target]
						if readsWholeLoops, component == components.componentByNode[node] {
							var wholeLoop = References()
							wholeLoop.loopRead = .read
							handUp(wholeLoop, along: edge, in: components)
						} else if readsWholeLoops, components.isLoop(component) {
							let loopReferences = readLoopReferences(of: components).forAboveByComponent[component]
							work += loopReferences.count
							handUp(loopReferences, along: edge, in: components)
						} else if unwalkedEdgeCount[target] == 0 {
							handUp(references[target].takeAll(), along: edge, in: components)
						} else {
							work += references[target].count
							handUp(references[target], along: edge, in: components)
						}
					}
					continue
				}
				var finished = frames.removeLast()
				state[node] = 2
				let isSendable = opensSendableFunction[node] || isMadeSendableByCycle[node]
				// A `@Sendable` function refers to every builder function its subtree closes a cycle on above it.
				if isSendable {
					var closing = closingHead[node]
					while closing >= 0 {
						let closedOnNode = Int(closedOn[Int(closing)])
						if state[closedOnNode] == 1 {
							isMadeSendableByCycle[closedOnNode] = true
						}
						closing = nextClosing[Int(closing)]
						work += 1
					}
					closingHead[node] = -1
					closingTail[node] = -1
				}
				if let components, callByNode[node] >= 0 {
					let call = calls[Int(callByNode[node])]
					// No enclosing call passes these fills, though their trees go on above the call: the fill of another call's
					// place built each tree there, and this call's fill builds it anew.
					let keysBuildingLoop = !readsWholeLoops ? [] : call.fills.filter { state[Int(graph.edgeTargets[Int($0.edge)])] == 1 && openCallCountByKey[Int($0.key)] == 1 }.map(\.key)
					finished.references.add(
						[call],
						fills: &finished.fills,
						keysBuildingLoop: Set(keysBuildingLoop),
						isFromSendableFunctionInLoop: { readLoopReferences(of: components).isFromSendableFunction($0, inLoop: components.componentByNode[node]) },
						work: &work,
					)
					for fill in call.fills {
						let key = Int(fill.key)
						openCallCountByKey[key] -= 1
						work += 1
						if openCallCountByKey[key] > 0 {
							edgesAwaitingOutermostCallByKey[key].append(fill.edge)
						} else {
							let buildsInSendableFunction = finished.references.isFromSendableFunction(fill.key, isFromSendableFunctionInLoop: {
								readLoopReferences(of: components).isFromSendableFunction($0, inLoop: components.componentByNode[node])
							})
							column[Int(fill.edge)] = buildsInSendableFunction
							for edge in edgesAwaitingOutermostCallByKey[key] {
								column[Int(edge)] = buildsInSendableFunction
							}
							work += edgesAwaitingOutermostCallByKey[key].count
							edgesAwaitingOutermostCallByKey[key] = []
						}
					}
				}
				if isSendable {
					finished.references.moveIntoSendableFunction(work: &work)
				}
				let parent = frames.last?.node
				if let components {
					let component = components.componentByNode[node]
					if parent.map({ components.componentByNode[$0] }) != component {
						if finished.references.loopRead != .none {
							let isReadFromSendableFunction = finished.references.loopRead == .readFromSendableFunction
							finished.references.loopRead = .none
							let loopReferences = readLoopReferences(of: components).forAboveByComponent[component]
							work += loopReferences.count
							finished.references.formUnion(loopReferences, work: &work)
							if isReadFromSendableFunction {
								finished.references.moveIntoSendableFunction(work: &work)
							}
						}
						work += finished.references.count
						_ = finished.references.takeKeys { !components.isResolved($0, above: component) }
					}
					if unwalkedEdgeCount[node] > 0, !readsWholeLoops || !components.isLoop(component) {
						references[node] = finished.references
						work += finished.references.count
					}
					if let edge = finished.edge {
						handUp(finished.references.takeAll(), along: edge, in: components)
					}
				}
				guard let parent else { continue }
				// The cycles not yet judged go up with the node.
				if closingHead[node] >= 0 {
					if closingTail[parent] >= 0 {
						nextClosing[Int(closingTail[parent])] = closingHead[node]
					} else {
						closingHead[parent] = closingHead[node]
					}
					closingTail[parent] = closingTail[node]
				}
			}
		}
		// A path that enters a loop at a later entry goes round from there, back to the first calls it meets, whose fills the walk
		// decided from the first entry, beneath other calls of the loop. One edge serves both ways.
		if let components, !laterEntriesOfLoops.isEmpty {
			let loopReferences = readLoopReferences(of: components)
			var isReached = [Bool](repeating: false, count: nodeCount)
			while let node = laterEntriesOfLoops.popLast() {
				guard !isReached[node] else { continue }
				isReached[node] = true
				let component = components.componentByNode[node]
				if callByNode[node] >= 0 {
					for fill in calls[Int(callByNode[node])].fills {
						work += 1
						if loopReferences.isFromSendableFunction(fill.key, inLoop: component) {
							column[Int(fill.edge)] = true
						}
					}
				}
				for edge in graph.edgeIndices(from: node) where !edgeIsFill[edge] {
					work += 1
					let target = Int(graph.edgeTargets[edge])
					if components.componentByNode[target] == component {
						laterEntriesOfLoops.append(target)
					}
				}
			}
		}
		GenerationWork.record(work + workOfLoops, by: .foldingFillSendability)
		let nodeColumn = (0..<nodeCount).map { node in
			node != 0 && (opensSendableFunction[node] || isMadeSendableByCycle[node])
		}
		return Columns(fillBuildsInSendableFunction: column, nodeBuildsInSendableFunction: nodeColumn)
	}
}
