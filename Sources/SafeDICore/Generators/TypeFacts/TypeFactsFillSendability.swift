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
/// The tree decides it once per call, bottom-up (`ScopeGenerator.fillReferences`): each fill and dispatcher of the call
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
/// that fill or dispatcher again in the tree, which passes the outermost's on, so a call keeps in its summary every key some
/// other call of the world also has, which a call further out may resolve, and drops the keys only it has. Which calls
/// enclose a node is so never an input: the summary's keys say what they refer to, not where it is declared.
///
/// A node shared by several paths is walked from the first that reaches it, and an edge to a node the walk is still
/// building is a back edge: one with no fill edge between the two closes a cycle, which refers to the builder function it
/// closes on and so to no fill, but makes that function `@Sendable` where a `@Sendable` function lies between; one with a
/// fill edge between builds its target again inside the fill, a call that hands on every fill of its own the enclosing
/// call already passes, and so refers to its keys alone. A fill edge of a call inside a call that passes the same key's
/// fill, one the walk has open, is that fill built again, so it takes the column of the outermost such call, decided
/// when that call is finished. Held only while the graph is built.
///
/// The first walk of a loop ends at the calls and builder functions that are open where it enters the loop, so a node of
/// the loop then holds less than its subtree refers to where a later path enters the loop at it. Such a path reads what the
/// whole loop refers to (`LoopSummaries`), so that no order of the paths decides.
enum TypeFactsFillSendability {
	/// A fill a call passes: the edge it is passed along, its key, and whether the seam takes it `@Sendable`.
	struct Fill {
		let edge: Int32
		let key: Int32
		let holeIsSendable: Bool
	}

	/// A dispatcher a call declares, as the tree declares it where no enclosing call declares one of its enum: its key, its
	/// family, and the keys of the fills and dispatchers its cases hand on to.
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
	/// (`ScopeGenerator.FillDispatcher.dispatchers(of:filledSites:enclosingDispatchers:fillNames:names:innerScopeNameByKey:carriedInnerScopesByKey:enclosingCarriedInnerScopes:decidesPerRoute:)`),
	/// which `FillsOfCall` reads too: their names, which decide nothing here, from an allocator of their own. Each make is
	/// counted (`GenerationWork.Step.makingFillSendabilityDispatchers`).
	static func callDispatchers(of scope: ConstructionScope) -> [ScopeGenerator.FillDispatcher] {
		guard let calledBuilders = scope.calledBuilders else { return [] }
		GenerationWork.record(1, by: .makingFillSendabilityDispatchers)
		var filledSites = Set<SeamSignature.Hole.Site>()
		// The placeholder names a call's records give its fills where no name is read (`FillDispatchers.unnamed(of:in:innerScopes:enclosing:)`),
		// which read these where no enclosing call declares a function.
		var fillNames = [String: String]()
		for case let .fill(hole, _, _) in scope.holeArguments {
			filledSites.insert(hole.site)
			let fillKey = ScopeGenerator.fillKey(of: hole)
			fillNames[fillKey] = "fill \(fillKey)"
		}
		var names = GeneratedNameAllocator(reserving: [])
		return ScopeGenerator.FillDispatcher.dispatchers(
			of: calledBuilders,
			filledSites: filledSites,
			enclosingDispatchers: [:],
			fillNames: fillNames,
			names: &names,
			decidesPerRoute: scope.publicMockCall != nil,
		)
	}

	/// What decides the sendability of the fills of a call whose dispatchers are `dispatchers` (`callDispatchers(of:)`).
	static func recordDispatchers(of dispatchers: [ScopeGenerator.FillDispatcher]) -> [RecordDispatcher] {
		dispatchers.map { dispatcher in
			RecordDispatcher(
				key: dispatcher.key,
				isSendableFamily: dispatcher.isSendableFamily,
				targets: dispatcher.cases.compactMap { $0.target?.key },
			)
		}
	}

	/// A node that passes fills.
	struct Call {
		let node: Int32
		let fills: [Fill]
		let dispatchers: [Dispatcher]

		/// The key of each of its fills and dispatchers, once.
		var keys: Set<Int32> {
			Set(fills.map(\.key) + dispatchers.map(\.key))
		}
	}

	/// The keys of the fills and dispatchers a subtree refers to.
	private struct Summary {
		var referenced = Set<Int32>()
		/// Those some reference to which is made inside a `@Sendable` function.
		var referencedFromSendableFunction = Set<Int32>()
	}

	/// What the nodes of each loop of a graph refer to, wherever the loop is entered: every node of a loop reaches every
	/// other, and what they reach beyond it. A fill's edge is a step of a loop like any other here. Each node, edge and
	/// call is read once, and each key once for each edge that leaves a component and each fill passed for it. A key that no
	/// call above a component has is dropped there.
	private struct LoopSummaries {
		init(graph: OrderedGraph<TypeFactsDeclaration>, opensSendableFunction: [Bool], calls: [Call], callByNode: [Int32], work: inout Int) {
			// A component is numbered after every component it reaches.
			componentByNode = ScopeGenerator.stronglyConnectedComponents(of: graph.nodes.indices.map { Set(graph.edges(from: $0).map(Int.init)) })
			var nodesByComponent = [[Int]](repeating: [], count: (componentByNode.max() ?? -1) + 1)
			for (node, component) in componentByNode.enumerated() {
				nodesByComponent[component].append(node)
			}
			work += graph.nodes.count + graph.edgeCount
			// The last component of each tree with a call that has each key: none after it, so none above it, has one. Trees that
			// share nodes count as one.
			struct KeyOfTree: Hashable {
				let tree: Int32
				let key: Int32
			}
			func keyOfTree(_ key: Int32, node: Int) -> KeyOfTree {
				KeyOfTree(tree: graph.nodes[graph.rootsShareNodes ? 0 : node].key.tree, key: key)
			}
			var lastComponentByKey = [KeyOfTree: Int]()
			for call in calls {
				for key in call.keys {
					let component = componentByNode[Int(call.node)]
					lastComponentByKey[keyOfTree(key, node: Int(call.node)), default: component] = max(component, lastComponentByKey[keyOfTree(key, node: Int(call.node)), default: component])
				}
			}
			var summaries = [Summary]()
			summaries.reserveCapacity(nodesByComponent.count)
			// The same without the keys no call above the component has.
			var summariesForAbove = [Summary]()
			summariesForAbove.reserveCapacity(nodesByComponent.count)
			for (component, nodes) in nodesByComponent.enumerated() {
				var summary = Summary()
				var isSendable = nodes.contains { opensSendableFunction[$0] }
				// What each key of the component's calls stands for, as a call's own worklist reads it: the fills passed for it
				// and the keys its dispatcher hands on to.
				var targetsByKey = [Int32: [Int]]()
				var handedOnByKey = [Int32: [Int32]]()
				for node in nodes {
					if callByNode[node] >= 0 {
						let call = calls[Int(callByNode[node])]
						for fill in call.fills {
							summary.referenced.insert(fill.key)
							if fill.holeIsSendable {
								summary.referencedFromSendableFunction.insert(fill.key)
							}
							targetsByKey[fill.key, default: []].append(componentByNode[Int(graph.edgeTargets[Int(fill.edge)])])
						}
						for dispatcher in call.dispatchers {
							summary.referenced.insert(dispatcher.key)
							if dispatcher.isSendableFamily {
								summary.referencedFromSendableFunction.insert(dispatcher.key)
							}
							handedOnByKey[dispatcher.key, default: []] += dispatcher.targets
							summary.referenced.formUnion(dispatcher.targets)
						}
						work += call.fills.count + call.dispatchers.count
					}
					for target in graph.edges(from: node) where componentByNode[Int(target)] != component {
						let beneath = summariesForAbove[componentByNode[Int(target)]]
						summary.referenced.formUnion(beneath.referenced)
						summary.referencedFromSendableFunction.formUnion(beneath.referencedFromSendableFunction)
						work += beneath.referenced.count
					}
				}
				// A fill referred to inside a `@Sendable` function builds its tree in one, so what its tree refers to is
				// referred to inside one too: where its tree is in the loop, that is all the loop refers to.
				var keysToVisit = isSendable ? [] : Array(summary.referencedFromSendableFunction)
				while !isSendable, let key = keysToVisit.popLast() {
					var references = Set(handedOnByKey[key] ?? [])
					for target in targetsByKey[key] ?? [] {
						if target == component {
							isSendable = true
						} else {
							references.formUnion(summariesForAbove[target].referenced)
						}
					}
					work += 1 + references.count
					for reference in references where summary.referencedFromSendableFunction.insert(reference).inserted {
						keysToVisit.append(reference)
					}
				}
				if isSendable {
					summary.referencedFromSendableFunction = summary.referenced
				}
				summaries.append(summary)
				func isReadAbove(_ key: Int32) -> Bool {
					lastComponentByKey[keyOfTree(key, node: nodes[0])].map { $0 > component } ?? false
				}
				work += summary.referenced.count
				summary.referenced = summary.referenced.filter(isReadAbove)
				summary.referencedFromSendableFunction = summary.referencedFromSendableFunction.filter(isReadAbove)
				summariesForAbove.append(summary)
			}
			self.summaries = summaries
			self.summariesForAbove = summariesForAbove
			isLoop = nodesByComponent.map { $0.count > 1 }
		}

		/// What `node`'s subtree refers to that `reader`, which leads to it, can meet; `nil` for a node on no loop, whose first
		/// walk finds it.
		func summary(of node: Int, readFrom reader: Int) -> Summary? {
			let component = componentByNode[node]
			guard isLoop[component] else { return nil }
			return component == componentByNode[reader] ? summaries[component] : summariesForAbove[component]
		}

		private let componentByNode: [Int]
		private let isLoop: [Bool]
		private let summaries: [Summary]
		private let summariesForAbove: [Summary]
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
	static func buildsInSendableFunction(
		in graph: OrderedGraph<TypeFactsDeclaration>,
		edgeIsFill: [Bool],
		opensSendableFunction: [Bool],
		calls: [Call],
		keyCount: Int,
	) -> Columns {
		let nodeCount = graph.nodes.count
		var callByNode = [Int32](repeating: -1, count: nodeCount)
		for (index, call) in calls.enumerated() {
			callByNode[Int(call.node)] = Int32(index)
		}
		// How many calls of the tree at hand have each key: a key no other call has is dropped where its call resolves it.
		var callCountByKey = [Int32](repeating: 0, count: keyCount)
		/// Adds `count` for each key of the calls of `tree`.
		func countKeys(ofCallsIn tree: ArraySlice<Call>, adding count: Int32) {
			for call in tree {
				for key in call.keys {
					callCountByKey[Int(key)] += count
				}
			}
		}
		var column = [Bool](repeating: false, count: graph.edgeCount)
		// Each finished node's summary: the keys its subtree refers to, and those referred to inside a `@Sendable` function.
		var referenced = [Set<Int32>](repeating: [], count: nodeCount)
		var referencedFromSendableFunction = [Set<Int32>](repeating: [], count: nodeCount)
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
		// What the loops of the graph refer to, found where the walk first asks.
		var foundLoopSummaries: LoopSummaries?
		func readLoopSummaries() -> LoopSummaries {
			if let foundLoopSummaries {
				return foundLoopSummaries
			} else {
				let loopSummaries = LoopSummaries(graph: graph, opensSendableFunction: opensSendableFunction, calls: calls, callByNode: callByNode, work: &work)
				foundLoopSummaries = loopSummaries
				return loopSummaries
			}
		}

		struct Frame {
			let node: Int
			var nextEdge: Int
			var referenced = Set<Int32>()
			var referencedFromSendableFunction = Set<Int32>()
		}
		/// The keys a call refers to of its own: each fill's, marked where the seam takes it `@Sendable`, and each
		/// dispatcher's, marked where it is of the `@Sendable` family, as the call refers to them where it builds them again
		/// inside a fill of an enclosing call that has them.
		func addOwnKeys(of call: Call, to frame: inout Frame) {
			for fill in call.fills {
				frame.referenced.insert(fill.key)
				if fill.holeIsSendable {
					frame.referencedFromSendableFunction.insert(fill.key)
				}
			}
			for dispatcher in call.dispatchers {
				frame.referenced.insert(dispatcher.key)
				if dispatcher.isSendableFamily {
					frame.referencedFromSendableFunction.insert(dispatcher.key)
				}
			}
			work += call.fills.count + call.dispatchers.count
		}

		func open(_ node: Int) {
			state[node] = 1
			guard callByNode[node] >= 0 else { return }
			for fill in calls[Int(callByNode[node])].fills {
				openCallCountByKey[Int(fill.key)] += 1
			}
		}

		// Each root starts a walk: a world's graph has one, the mock worlds' shared graph one per declaration the worlds call
		// into, each the first node no earlier walk reached.
		var callsOfTree = calls[..<0]
		// The nodes of the tree at hand end where the next root of another tree starts. Trees that share nodes are counted
		// as one: a key a call of any of them has is dropped by none of the others.
		let roots = graph.rootNodes
		var nextRoot = 0
		var treeEnd = 0
		for start in 0..<nodeCount where state[start] == 0 {
			let tree = graph.nodes[start].key.tree
			if start >= treeEnd {
				while nextRoot < roots.count, roots[nextRoot] <= start || graph.rootsShareNodes || graph.nodes[roots[nextRoot]].key.tree == tree {
					nextRoot += 1
				}
				treeEnd = nextRoot < roots.count ? roots[nextRoot] : nodeCount
				countKeys(ofCallsIn: callsOfTree, adding: -1)
				callsOfTree = calls[callsOfTree.endIndex...].prefix { Int($0.node) < treeEnd }
				countKeys(ofCallsIn: callsOfTree, adding: 1)
			}
			var frames = [Frame(node: start, nextEdge: graph.edgeOffset(of: start))]
			open(start)
			while let frame = frames.last {
				let node = frame.node
				let edges = graph.edgeIndices(from: node)
				if frame.nextEdge < edges.upperBound {
					let edge = frame.nextEdge
					frames[frames.count - 1].nextEdge += 1
					work += 1
					let target = Int(graph.edgeTargets[edge])
					switch state[target] {
					case 0:
						open(target)
						fillEdgesAbove[target] = fillEdgesAbove[node] + (edgeIsFill[edge] ? 1 : 0)
						frames.append(Frame(node: target, nextEdge: graph.edgeOffset(of: target)))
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
							addOwnKeys(of: calls[Int(callByNode[target])], to: &frames[frames.count - 1])
						}
					default:
						let summary = (calls.isEmpty ? nil : readLoopSummaries().summary(of: target, readFrom: node)) ?? Summary(referenced: referenced[target], referencedFromSendableFunction: referencedFromSendableFunction[target])
						frames[frames.count - 1].referenced.formUnion(summary.referenced)
						frames[frames.count - 1].referencedFromSendableFunction.formUnion(summary.referencedFromSendableFunction)
						work += summary.referenced.count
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
				if callByNode[node] >= 0 {
					let call = calls[Int(callByNode[node])]
					addOwnKeys(of: call, to: &finished)
					// The call's own fills and dispatchers, as the tree's worklist sees them (`ScopeGenerator.sendableFills`).
					var referencesByKey = [Int32: Set<Int32>]()
					for fill in call.fills {
						let target = Int(graph.edgeTargets[Int(fill.edge)])
						if state[target] == 2 {
							referencesByKey[fill.key, default: []].formUnion(referenced[target])
						} else if openCallCountByKey[Int(fill.key)] == 1 {
							// No enclosing call passes this fill, though its tree goes on above the call: the fill of another
							// call's place built that tree there, and this call's fill builds it anew.
							referencesByKey[fill.key, default: []].formUnion(readLoopSummaries().summary(of: target, readFrom: node)?.referenced ?? [])
						}
					}
					for dispatcher in call.dispatchers {
						referencesByKey[dispatcher.key, default: []].formUnion(dispatcher.targets)
					}
					var sendableKeys = Set<Int32>()
					var keysToVisit = [Int32]()
					for key in referencesByKey.keys where finished.referencedFromSendableFunction.contains(key) {
						sendableKeys.insert(key)
						keysToVisit.append(key)
					}
					while let key = keysToVisit.popLast() {
						for reference in referencesByKey[key] ?? [] {
							work += 1
							finished.referenced.insert(reference)
							finished.referencedFromSendableFunction.insert(reference)
							if referencesByKey[reference] != nil, sendableKeys.insert(reference).inserted {
								keysToVisit.append(reference)
							}
						}
					}
					for fill in call.fills {
						let key = Int(fill.key)
						openCallCountByKey[key] -= 1
						work += 1
						if openCallCountByKey[key] > 0 {
							edgesAwaitingOutermostCallByKey[key].append(fill.edge)
						} else {
							let buildsInSendableFunction = sendableKeys.contains(fill.key)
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
					finished.referencedFromSendableFunction = finished.referenced
				}
				if callByNode[node] >= 0 {
					let call = calls[Int(callByNode[node])]
					for key in call.fills.map(\.key) + call.dispatchers.map(\.key) where callCountByKey[Int(key)] == 1 {
						finished.referenced.remove(key)
						finished.referencedFromSendableFunction.remove(key)
					}
				}
				referenced[node] = finished.referenced
				referencedFromSendableFunction[node] = finished.referencedFromSendableFunction
				guard let parent = frames.last?.node else { continue }
				frames[frames.count - 1].referenced.formUnion(finished.referenced)
				frames[frames.count - 1].referencedFromSendableFunction.formUnion(finished.referencedFromSendableFunction)
				work += finished.referenced.count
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
		GenerationWork.record(work, by: .foldingFillSendability)
		let nodeColumn = (0..<nodeCount).map { node in
			node != 0 && (opensSendableFunction[node] || isMadeSendableByCycle[node])
		}
		return Columns(fillBuildsInSendableFunction: column, nodeBuildsInSendableFunction: nodeColumn)
	}
}
