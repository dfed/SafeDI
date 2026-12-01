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
	/// (`TypeFactsRecordFacts.ByRecord.fillSendabilityCall(of:)`), and each world that reaches the call interns its
	/// keys.
	struct RecordDispatcher: Sendable {
		let key: String
		let isSendableFamily: Bool
		let targets: [String]
	}

	/// What a call's record decides of its fills where nothing outside the call can change it: the record's dispatchers,
	/// and its row where it has one.
	struct RecordCall: Sendable {
		let dispatchers: [RecordDispatcher]
		/// The call's own answer, or `nil` where the fold must decide: see `RecordRow`.
		let row: RecordRow?
	}

	/// Whether each fill of a call builds its tree in a `@Sendable` function, decided by the call's record alone, by the
	/// fill's position among the call's fills: made where every fill's tree is inert (it holds no call that passes fills,
	/// no declaration that opens a `@Sendable` function of its own, and no cycle, `ByRecord.fillTreeIsInert(_:)`) and every
	/// dispatcher hands on only to the call's own fills and dispatchers. Then nothing beneath the call refers to a key, so
	/// a fill builds in a `@Sendable` function exactly where the call's own marks (a fill the seam takes `@Sendable`, a
	/// dispatcher of the `@Sendable` family) reach it through the dispatchers, as the fold's resolution at the call finds;
	/// and the call refers to nothing of another call's. A world whose call is in no fill and shares no key with another
	/// call of the world takes the row in place of folding the call (`buildsInSendableFunction(in:…)`). Made once per
	/// record for the module's run, as the dispatchers are.
	struct RecordRow: Sendable {
		let fillBuildsInSendableFunction: [Bool]
	}

	/// The row of the call `scope` makes, or `nil` where a fill's tree is not inert or a dispatcher hands on to a key
	/// that is not the call's own. Counted per fill and per dispatcher's target (`GenerationWork.Step.makingFillSendabilityRows`).
	static func recordRow(of scope: ConstructionScope, dispatchers: [RecordDispatcher], fillTreeIsInert: (TypeFactsDeclaration) -> Bool) -> RecordRow? {
		var fillKeys = [String]()
		var marked = Set<String>()
		var ownKeys = Set<String>()
		var work = 0
		for edge in TypeFactsDeclaration(scope: scope, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false).edges {
			guard let hole = edge.filledHole else { continue }
			work += 1
			guard fillTreeIsInert(edge.target) else {
				GenerationWork.record(work, by: .makingFillSendabilityRows)
				return nil
			}
			let key = ScopeGenerator.fillKey(of: hole)
			fillKeys.append(key)
			ownKeys.insert(key)
			if hole.isSendable {
				marked.insert(key)
			}
		}
		var targetsByKey = [String: [String]]()
		for dispatcher in dispatchers {
			ownKeys.insert(dispatcher.key)
			targetsByKey[dispatcher.key, default: []] += dispatcher.targets
			if dispatcher.isSendableFamily {
				marked.insert(dispatcher.key)
			}
		}
		for dispatcher in dispatchers {
			work += dispatcher.targets.count
			guard dispatcher.targets.allSatisfy(ownKeys.contains) else {
				GenerationWork.record(work, by: .makingFillSendabilityRows)
				return nil
			}
		}
		// The fold's resolution at the call: each marked key, and each key a marked dispatcher hands on to.
		var sendableKeys = marked
		var keysToVisit = Array(marked).sorted()
		while let key = keysToVisit.popLast() {
			for target in targetsByKey[key] ?? [] where sendableKeys.insert(target).inserted {
				work += 1
				keysToVisit.append(target)
			}
		}
		GenerationWork.record(work, by: .makingFillSendabilityRows)
		return RecordRow(fillBuildsInSendableFunction: fillKeys.map(sendableKeys.contains))
	}

	/// The dispatchers the tree declares for the call `scope` makes where no enclosing call declares one of their enums
	/// (`ScopeGenerator.FillDispatcher.dispatchers(of:filledSites:enclosingDispatchers:fillNames:names:innerScopeNameByKey:carriedInnerScopesByKey:enclosingCarriedInnerScopes:decidesPerRoute:)`),
	/// as `FillsOfCall` declares them: their names, which decide nothing here, from an allocator of their own. Each make is
	/// counted (`GenerationWork.Step.makingFillSendabilityDispatchers`).
	static func recordDispatchers(of scope: ConstructionScope) -> [RecordDispatcher] {
		guard let calledBuilders = scope.calledBuilders else { return [] }
		GenerationWork.record(1, by: .makingFillSendabilityDispatchers)
		var filledSites = Set<SeamSignature.Hole.Site>()
		for case let .fill(hole, _, _) in scope.holeArguments {
			filledSites.insert(hole.site)
		}
		var names = GeneratedNameAllocator(reserving: [])
		return ScopeGenerator.FillDispatcher.dispatchers(
			of: calledBuilders,
			filledSites: filledSites,
			enclosingDispatchers: [:],
			fillNames: [:],
			names: &names,
			decidesPerRoute: scope.publicMockCall != nil,
		).map { dispatcher in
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
		/// The record's row of the call (`RecordRow`), by the position of each of `fills`, or `nil`.
		let row: RecordRow?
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
		/// Whether each call, by its position among the calls, took its record's row in place of the fold: its fills'
		/// entries of `fillBuildsInSendableFunction` are then unset, and its row holds them.
		let isServedFromRow: [Bool]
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
		servesCallsFromRows: Bool = true,
	) -> Columns {
		let nodeCount = graph.nodes.count
		var callByNode = [Int32](repeating: -1, count: nodeCount)
		for (index, call) in calls.enumerated() {
			callByNode[Int(call.node)] = Int32(index)
		}
		// How many calls have each key: a key no other call has is dropped where its call resolves it.
		var callCountByKey = [Int32](repeating: 0, count: keyCount)
		for call in calls {
			var keys = Set<Int32>()
			for fill in call.fills {
				keys.insert(fill.key)
			}
			for dispatcher in call.dispatchers {
				keys.insert(dispatcher.key)
			}
			for key in keys {
				callCountByKey[Int(key)] += 1
			}
		}
		// A call with a row is folded from it where it shares no key with another call, which a call further out could
		// resolve, and passes nothing but fills, so the walk opens none of its edges; and, decided where the walk reaches it,
		// where it is in no fill, so no enclosing call of one of its keys is open.
		let isServable = calls.map { call in
			servesCallsFromRows && call.row != nil && graph.edgeIndices(from: Int(call.node)).count == call.fills.count
				&& call.fills.allSatisfy { callCountByKey[Int($0.key)] == 1 } && call.dispatchers.allSatisfy { callCountByKey[Int($0.key)] == 1 }
		}
		var isServedFromRow = [Bool](repeating: false, count: calls.count)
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

		/// Puts `node` on the walk's stack, and its frame, whose edges a call served from its row skips.
		func open(_ node: Int) -> Frame {
			state[node] = 1
			let edges = graph.edgeIndices(from: node)
			guard callByNode[node] >= 0 else { return Frame(node: node, nextEdge: edges.lowerBound) }
			let callIndex = Int(callByNode[node])
			guard !isServable[callIndex] || fillEdgesAbove[node] > 0 else {
				isServedFromRow[callIndex] = true
				return Frame(node: node, nextEdge: edges.upperBound)
			}
			for fill in calls[callIndex].fills {
				openCallCountByKey[Int(fill.key)] += 1
			}
			return Frame(node: node, nextEdge: edges.lowerBound)
		}

		// Each root starts a walk: a world's graph has one, the mock worlds' shared graph one per declaration the worlds call
		// into. A declaration only beneath a call served from its row is reached by none.
		for start in 0..<nodeCount where state[start] == 0 && graph.isRoot(start) {
			var frames = [open(start)]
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
						fillEdgesAbove[target] = fillEdgesAbove[node] + (edgeIsFill[edge] ? 1 : 0)
						frames.append(open(target))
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
						frames[frames.count - 1].referenced.formUnion(referenced[target])
						frames[frames.count - 1].referencedFromSendableFunction.formUnion(referencedFromSendableFunction[target])
						work += referenced[target].count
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
				// A call served from its row refers to no key another call has, and its row holds its fills' entries.
				let isFolded = callByNode[node] >= 0 && !isServedFromRow[Int(callByNode[node])]
				if isFolded {
					let call = calls[Int(callByNode[node])]
					addOwnKeys(of: call, to: &finished)
					// The call's own fills and dispatchers, as the tree's worklist sees them (`ScopeGenerator.sendableFills`).
					var referencesByKey = [Int32: Set<Int32>]()
					for fill in call.fills {
						let target = Int(graph.edgeTargets[Int(fill.edge)])
						if state[target] == 2 {
							referencesByKey[fill.key, default: []].formUnion(referenced[target])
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
				if isFolded {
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
		let columns = Columns(fillBuildsInSendableFunction: column, nodeBuildsInSendableFunction: nodeColumn, isServedFromRow: isServedFromRow)
		if servesCallsFromRows, let observer = TypeFactsFillSendabilityObservation.observer {
			observer(observation(of: columns, folding: graph, edgeIsFill: edgeIsFill, opensSendableFunction: opensSendableFunction, calls: calls, keyCount: keyCount))
		}
		return columns
	}

	/// What a test sees of `columns`, which served calls from their rows: each served call's row beside the fold of the
	/// same world with no call served, made with no work counted.
	private static func observation(of columns: Columns, folding graph: OrderedGraph<TypeFactsDeclaration>, edgeIsFill: [Bool], opensSendableFunction: [Bool], calls: [Call], keyCount: Int) -> TypeFactsFillSendabilityObservation {
		let folded = GenerationWork.$observer.withValue(nil) {
			buildsInSendableFunction(in: graph, edgeIsFill: edgeIsFill, opensSendableFunction: opensSendableFunction, calls: calls, keyCount: keyCount, servesCallsFromRows: false)
		}
		var differences = [String]()
		var servedCallCount = 0
		for (call, isServed) in zip(calls, columns.isServedFromRow) where isServed {
			servedCallCount += 1
			for (position, fill) in call.fills.enumerated() where call.row?.fillBuildsInSendableFunction[position] != folded.fillBuildsInSendableFunction[Int(fill.edge)] {
				differences.append("the fill at edge \(fill.edge) of the call at node \(call.node): row \(call.row?.fillBuildsInSendableFunction[position] == true), fold \(folded.fillBuildsInSendableFunction[Int(fill.edge)])")
			}
		}
		for node in folded.nodeBuildsInSendableFunction.indices where folded.nodeBuildsInSendableFunction[node] != columns.nodeBuildsInSendableFunction[node] {
			differences.append("node \(node): served \(columns.nodeBuildsInSendableFunction[node]), fold \(folded.nodeBuildsInSendableFunction[node])")
		}
		return TypeFactsFillSendabilityObservation(servedCallCount: servedCallCount, differences: differences)
	}
}

/// What a test sees of a world's fold of its fills' sendability where calls were served from their records' rows
/// (`TypeFactsFillSendability.RecordRow`): how many were, and every entry where a row, or the node column it left, differs
/// from the fold of the same world with no call served. Made only where a test observes.
public struct TypeFactsFillSendabilityObservation: Sendable {
	public let servedCallCount: Int
	public let differences: [String]

	/// Called with each world's observation, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsFillSendabilityObservation) -> Void>?
}
