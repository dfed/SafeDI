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

/// What the trees of the fills the module's calls of other modules' public mocks pass leave to `mock()`: the places inside
/// them, each a value a type of those trees instantiates that nothing fulfills, and the calls inside them that fill
/// builders themselves. Folded once for the module over its declarations, and listed per call.
struct MockParameterFills {
	enum Item: Hashable, Sendable {
		/// A value the type `node` builds instantiates and nothing fulfills, the `index`th such value.
		case place(node: Int32, index: Int32, isInsideSendableFunction: Bool)
		/// A call that fills builders.
		case filledCall(node: Int32, isInsideSendableFunction: Bool)
		/// A call that passes builders up, whose caller takes them.
		case callPassingUpBuilders(node: Int32, isInsideSendableFunction: Bool)
	}

	init(walk: TypeFactsWalk) {
		let graph = walk.graph
		let nodeCount = graph.nodes.count
		self.graph = graph
		let edgeIsFill = walk.edgeIsFill
		func opensSendableFunction(_ node: Int) -> Bool {
			TypeFactsGraph.opens(graph.nodes[node]).isSendable
		}
		let buildsInSendableFunction = TypeFactsFillSendability.buildsInSendableFunction(
			in: graph,
			edgeIsFill: edgeIsFill,
			opensSendableFunction: graph.nodes.indices.map(opensSendableFunction),
			calls: walk.sendabilityCalls,
			keyCount: walk.fillKeys.values.count,
			readsWholeLoops: true,
		).fillBuildsInSendableFunction
		func stateOfFill(atEdge edge: Int, isInside: Bool) -> Int32 {
			let target = Int(graph.edgeTargets[edge])
			return Int32(2 * target + (isInside || opensSendableFunction(target) || buildsInSendableFunction[edge] ? 1 : 0))
		}

		// The declarations the fills' trees hold.
		var isInFill = [Bool](repeating: false, count: nodeCount)
		var pending = [Int]()
		for edge in graph.edgeTargets.indices where edgeIsFill[edge] {
			pending.append(Int(graph.edgeTargets[edge]))
		}
		while let node = pending.popLast() {
			guard !isInFill[node] else { continue }
			isInFill[node] = true
			pending.append(contentsOf: graph.edges(from: node).map(Int.init))
		}

		var items = TypeFactsInterner<Item>()
		var ownItems = [[Int32]](repeating: [], count: 2 * nodeCount)
		var targets = [[Int32]](repeating: [], count: 2 * nodeCount)
		var places = [[Dependency]](repeating: [], count: nodeCount)
		var labels = TypeFactsInterner<String>()
		var ownLabels = [[Int32]](repeating: [], count: 2 * nodeCount)
		for node in 0..<nodeCount where isInFill[node] {
			let declaration = graph.nodes[node]
			let edges = graph.edgeIndices(from: node)
			// A call is a leaf of the names, whose fills' trees are read on.
			let isCall = !declaration.key.isFill && declaration.key.leaf == .none && (declaration.scope.seamCall != nil || declaration.scope.publicMockCall != nil)
			let fillsBuilders = declaration.key.leaf == .none && declaration.scope.publicMockCall != nil && edges.contains { edgeIsFill[$0] }
			let passesUpBuilders = declaration.key.leaf == .none && declaration.scope.publicMockCall?.passedUpBuilders.isEmpty == false
			var ownNames = [declaration.property?.label].compactMap(\.self)
			// A place that a public mock of the module publishes is a leaf with the scope of the type that holds it, so that type
			// alone lists its places. One instantiated only if available is `nil` there, as where no public mock publishes it.
			if !isCall, declaration.key.leaf == .none {
				let builtLabels = Set(edges.map { graph.nodes[Int(graph.edgeTargets[$0])] }.filter { $0.key.leaf != .hole || $0.property?.typeDescription.isOptional == true }.compactMap { $0.property?.label })
				for dependency in declaration.scope.instantiable.dependencies {
					ownNames.append(dependency.property.label)
					if dependency.source.isInstantiated, !builtLabels.contains(dependency.property.label), DependencyTreeGenerator.canBeHole(dependency) {
						places[node].append(dependency)
					}
				}
			}
			let ownLabelIDs = ownNames.filter(MockParameterReach.canBeGenerated).map { labels.id(of: $0) }
			for isInside in [false, true] {
				let state = 2 * node + (isInside ? 1 : 0)
				ownLabels[state] = ownLabelIDs
				if fillsBuilders {
					ownItems[state].append(items.id(of: .filledCall(node: Int32(node), isInsideSendableFunction: isInside)))
				}
				if passesUpBuilders {
					ownItems[state].append(items.id(of: .callPassingUpBuilders(node: Int32(node), isInsideSendableFunction: isInside)))
				}
				for index in places[node].indices {
					ownItems[state].append(items.id(of: .place(node: Int32(node), index: Int32(index), isInsideSendableFunction: isInside)))
				}
				if isCall {
					targets[state] = edges.filter { edgeIsFill[$0] }.map { stateOfFill(atEdge: $0, isInside: isInside) }
				} else if declaration.key.leaf != .alias {
					targets[state] = edges.map { edge in
						let target = Int(graph.edgeTargets[edge])
						return Int32(2 * target + (isInside || opensSendableFunction(target) ? 1 : 0))
					}
				}
			}
		}
		GenerationWork.record(ownItems.reduce(0) { $0 + $1.count }, by: .workingOutMockParameters)
		let states = MockParameterStates(targets: targets)
		self.places = places
		boundNames = NamesBoundInMockTree.Table(names: labels.values, ownNames: ownLabels, states: states)
		lists = MockParameterLists(states: states, items: items.values, ownItems: ownItems, rows: states.folded(columnCount: items.values.count, ownItems), children: targets)
		var fillStatesByCall = [Int: [Int32]]()
		for node in graph.nodes.indices {
			let fills = graph.edgeIndices(from: node).filter { edgeIsFill[$0] }
			if !fills.isEmpty {
				fillStatesByCall[node] = fills.map { stateOfFill(atEdge: $0, isInside: false) }
			}
		}
		self.fillStatesByCall = fillStatesByCall
		var sharedBuildersByCall = [Int: SharedFilledCallBuilders]()
		// A call inside a fill is one of several its root’s builders are made from, so it shares none.
		for node in fillStatesByCall.keys where !isInFill[node] {
			guard let call = graph.nodes[node].scope.publicMockCall else { continue }
			for isInside in [false, true] {
				sharedBuildersByCall[2 * node + (isInside ? 1 : 0)] = SharedFilledCallBuilders(families: FilledFamily.families(ofCallsFillingEveryBuilder: [(call, ObjectIdentifier(graph.nodes[node].scope.identity), isInside)]))
			}
		}
		self.sharedBuildersByCall = sharedBuildersByCall
	}

	/// The declarations the fills of the call at `node` build.
	func fillTargets(ofCallAt node: Int) -> [Int32] {
		(fillStatesByCall[node] ?? []).map { $0 / 2 }
	}

	/// The names the fills of the calls at `nodes` bind that a name `mock()` gives can equal.
	func names(ofCallsAt nodes: [Int]) -> NamesBoundInMockTree {
		boundNames.names(beneath: nodes.flatMap { fillStatesByCall[$0] ?? [] })
	}

	/// Whether the call at `node` fills a builder.
	func fillsBuilders(atCall node: Int) -> Bool {
		fillStatesByCall[node] != nil
	}

	/// The builders a mock takes for the call at `node` where it is the only call of the mock that fills builders, made once
	/// for every mock that makes the call; `nil` for a call inside a fill.
	func sharedBuilders(ofCallAt node: Int, isInsideSendableFunction: Bool) -> SharedFilledCallBuilders? {
		sharedBuildersByCall[2 * node + (isInsideSendableFunction ? 1 : 0)]
	}

	/// What the fills of one call hold that `mock()` reads, each in the order the fills' trees are built.
	struct Contents {
		/// The places inside the fills.
		var places = [ScopeGenerator.FillPlace]()
		/// The calls inside them that fill builders.
		var filledCalls = [FilledCall]()
		/// The declarations inside them that call a public mock that passes builders up.
		var callsPassingUpBuilders = [(node: Int, isInsideSendableFunction: Bool)]()
	}

	/// What the fills of the call at `node` hold, their places numbered on from `first`, where the call is made inside a
	/// `@Sendable` function or not.
	func contents(ofCallAt node: Int, isInsideSendableFunction: Bool, numberedFrom first: Int) -> Contents {
		var contents = Contents()
		for item in lists.items(from: fillStatesByCall[node] ?? []) {
			switch item {
			case let .place(node, index, isInside):
				contents.places.append(ScopeGenerator.FillPlace(
					generator: ObjectIdentifier(graph.nodes[Int(node)].scope.identity),
					dependency: places[Int(node)][Int(index)],
					isInsideSendableFunction: isInsideSendableFunction || isInside,
					order: first + contents.places.count,
				))
			case let .filledCall(node, isInside):
				if let filledCall = filledCall(at: Int(node), isInsideSendableFunction: isInsideSendableFunction || isInside) {
					contents.filledCalls.append(filledCall)
				}
			case let .callPassingUpBuilders(node, isInside):
				contents.callsPassingUpBuilders.append((Int(node), isInsideSendableFunction || isInside))
			}
		}
		return contents
	}

	typealias FilledCall = (call: PublicMockCall, record: ObjectIdentifier, isInsideSendableFunction: Bool)

	/// The call at `node`, as the families it fills are read from it.
	func filledCall(at node: Int, isInsideSendableFunction: Bool) -> FilledCall? {
		let scope = graph.nodes[node].scope
		return scope.publicMockCall.map { ($0, ObjectIdentifier(scope.identity), isInsideSendableFunction) }
	}

	private let graph: OrderedGraph<TypeFactsDeclaration>
	private let places: [[Dependency]]
	private let boundNames: NamesBoundInMockTree.Table
	private let lists: MockParameterLists<Item>
	/// The states of the fills each call that passes one passes, the call made outside every `@Sendable` function.
	private let fillStatesByCall: [Int: [Int32]]
	/// What `sharedBuilders(ofCallAt:isInsideSendableFunction:)` answers, by the call’s state.
	private let sharedBuildersByCall: [Int: SharedFilledCallBuilders]
}
