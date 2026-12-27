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

/// Which places of a loop of library types stay `nil`, where one fill is an error only while another is made
/// (`DependencyTreeGenerator.settleLoop`).
///
/// A fill is an error for a label that its tree reads and isn’t handed. Its tree reads the label where it builds a library type
/// of the loop again and some type beneath that one asks for the label. So the fill is an error if such a type is built, and
/// none if none is; and whether it is built depends on the fills around it. This goes over the types, places and labels once,
/// each after those it depends on. What depends on itself stays undecided, and so does what depends on that.
///
/// It reads what settling the loop with every fill made found, which doesn’t tell on which way a label is asked for. So it can
/// be wrong, and settling the loop with its places left `nil` checks it.
struct FillsRefusedInTurn {
	/// - Parameters:
	///   - placesInDoubt: The places whose fills are errors where every fill is made.
	///   - refusedPlaces: Those of them whose fills are errors whatever the others ask for.
	///   - seamRoots: The signatures of the library types of the loop, settled as if every fill were made, and of those they call.
	///   - loopTypes: The library types of the loop.
	///   - fulfillingType: The type that fills a hole, if any does.
	init(
		placesInDoubt: [PlaceOfCallLeftNil],
		refusedPlaces: [PlaceOfCallLeftNil],
		seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?],
		loopTypes: [Instantiable],
		instantiables: [TypeDescription: Instantiable],
		fulfillingType: (SeamSignature.Hole) -> TypeDescription?,
	) {
		var graph = Graph()
		for place in placesInDoubt {
			let node = graph.node(ofPlaceOf: place.calledType, fillCaseKey: place.fillCaseKey)
			if let labels = place.labelsNotHanded, !labels.isEmpty {
				for label in labels.sorted() {
					graph.refusals[node].append(graph.node(ofLabel: label))
				}
			} else {
				graph.isUndecidable[node] = true
			}
		}
		let refusedNodes = Set(refusedPlaces.map { graph.node(ofPlaceOf: $0.calledType, fillCaseKey: $0.fillCaseKey) })
		graph.addTypes(beneath: loopTypes, calling: seamRoots, in: instantiables, fulfillingType: fulfillingType)
		let isLeftOut = graph.nodesThatMayNotBeBuilt(refusing: refusedNodes)
		placesThatStayNil = placesInDoubt.filter { isLeftOut[graph.node(ofPlaceOf: $0.calledType, fillCaseKey: $0.fillCaseKey)] }
	}

	/// The places of those in doubt whose fills are errors, or for which that stays undecided, in the order given.
	let placesThatStayNil: [PlaceOfCallLeftNil]

	/// What the fills depend on: a type is built where something that builds it is, a place is filled where a call that has it is
	/// built and nothing asks for a label that its fill isn’t handed, and a label is asked for where a type that reads it is
	/// built.
	private struct Graph {
		/// By library type of the loop, the node of the tree that its own initializer builds.
		private var treeNodes = [TypeDescription: Int]()
		private var typeNodes = [TypeDescription: Int]()
		/// By library type called and by the case of its fill.
		private var placeNodes = [TypeDescription: [String: Int]]()
		private var labelNodes = [String: Int]()
		/// The nodes that each node follows from, any one of them.
		private var sources = [[Int]]()
		/// The labels that make a place’s fill an error.
		var refusals = [[Int]]()
		/// Whether something that this graph doesn’t hold decides a node too.
		var isUndecidable = [Bool]()

		private mutating func addNode() -> Int {
			sources.append([])
			refusals.append([])
			isUndecidable.append(false)
			return sources.count - 1
		}

		private mutating func node(ofTreeOf type: TypeDescription) -> Int {
			let node = treeNodes[type] ?? addNode()
			treeNodes[type] = node
			return node
		}

		private mutating func node(ofType type: TypeDescription) -> Int {
			let node = typeNodes[type] ?? addNode()
			typeNodes[type] = node
			return node
		}

		mutating func node(ofPlaceOf calledType: TypeDescription, fillCaseKey: String) -> Int {
			let node = placeNodes[calledType]?[fillCaseKey] ?? addNode()
			placeNodes[calledType, default: [:]][fillCaseKey] = node
			return node
		}

		mutating func node(ofLabel label: String) -> Int {
			let node = labelNodes[label] ?? addNode()
			labelNodes[label] = node
			return node
		}

		/// Adds what the trees of `loopTypes` build, with what fills the places of the library types they call, and the labels that
		/// these types ask for.
		mutating func addTypes(
			beneath loopTypes: [Instantiable],
			calling seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?],
			in instantiables: [TypeDescription: Instantiable],
			fulfillingType: (SeamSignature.Hole) -> TypeDescription?,
		) {
			let typesOfLoop = Set(loopTypes.map(\.concreteInstantiable))
			var typesToVisit = [Instantiable]()
			var visitedTypes = Set<TypeDescription>()
			func add(_ type: TypeDescription, builtBy source: Int, to graph: inout Graph) {
				guard let instantiable = instantiables[type] else { return }
				graph.sources[graph.node(ofType: instantiable.concreteInstantiable)].append(source)
				if visitedTypes.insert(instantiable.concreteInstantiable).inserted {
					typesToVisit.append(instantiable)
				}
			}
			func addDependencies(of instantiable: Instantiable, builtBy source: Int, to graph: inout Graph) {
				for dependency in instantiable.dependencies where dependency.isInstantiated {
					add(dependency.asInstantiatedType, builtBy: source, to: &graph)
				}
			}
			for loopType in loopTypes {
				addDependencies(of: loopType, builtBy: node(ofTreeOf: loopType.concreteInstantiable), to: &self)
			}
			while let instantiable = typesToVisit.popLast() {
				let type = instantiable.concreteInstantiable
				let source = node(ofType: type)
				guard let signature = (seamRoots[type] ?? nil)?.signature else {
					addDependencies(of: instantiable, builtBy: source, to: &self)
					continue
				}
				for hole in signature.holes {
					guard let fulfillingType = fulfillingType(hole) else { continue }
					let place = node(ofPlaceOf: type, fillCaseKey: hole.fillCaseKey)
					sources[place].append(source)
					add(fulfillingType, builtBy: place, to: &self)
				}
				for parameter in signature.parameters where labelNodes[parameter.property.label] != nil && !typesOfLoop.contains(type) {
					sources[node(ofLabel: parameter.property.label)].append(source)
				}
			}
			for loopType in loopTypes {
				for parameter in (seamRoots[loopType.concreteInstantiable] ?? nil)?.signature.parameters ?? [] where labelNodes[parameter.property.label] != nil {
					let label = node(ofLabel: parameter.property.label)
					if parameter.receivers.isEmpty {
						// The library type itself asks for it.
						sources[label].append(node(ofTreeOf: loopType.concreteInstantiable))
					}
					for receiver in parameter.receivers {
						if let type = instantiables[receiver.declaringType]?.concreteInstantiable, visitedTypes.contains(type) {
							sources[label].append(node(ofType: type))
						}
					}
				}
			}
			for label in labelNodes.values {
				isUndecidable[label] = sources[label].isEmpty
			}
		}

		/// By node, whether it isn’t built, filled or asked for, or stays undecided, where the fills of `refusedNodes` are errors.
		func nodesThatMayNotBeBuilt(refusing refusedNodes: Set<Int>) -> [Bool] {
			var isTree = Array(repeating: false, count: sources.count)
			for tree in treeNodes.values {
				isTree[tree] = true
			}
			let components = ScopeGenerator.stronglyConnectedComponents(of: sources.indices.map { Set(sources[$0]).union(refusals[$0]) })
			var nodesByComponent = Array(repeating: [Int](), count: sources.count)
			var successors = Array(repeating: [Int](), count: sources.count)
			for node in sources.indices {
				nodesByComponent[components[node]].append(node)
				for source in sources[node] where components[source] == components[node] {
					successors[source].append(node)
				}
			}
			var isBuilt = Array(repeating: false, count: sources.count)
			var mayBeBuilt = Array(repeating: false, count: sources.count)
			/// Finds the nodes of a component that follow from those before it and from one another, but for the places left out.
			func follow(_ nodes: [Int], into isFound: inout [Bool], from isStart: (_ node: Int) -> Bool = { _ in false }, unless isLeftOut: (_ node: Int) -> Bool) {
				let openNodes = Set(nodes.filter { !isLeftOut($0) })
				var nodesToVisit = nodes.filter { node in openNodes.contains(node) && (isTree[node] || isStart(node) || sources[node].contains { isFound[$0] }) }
				while let node = nodesToVisit.popLast() {
					guard !isFound[node] else { continue }
					isFound[node] = true
					nodesToVisit += successors[node].filter(openNodes.contains)
				}
			}
			for nodes in nodesByComponent {
				follow(nodes, into: &isBuilt) { node in
					isUndecidable[node] || refusedNodes.contains(node) || refusals[node].contains { components[$0] == components[node] || mayBeBuilt[$0] }
				}
				follow(nodes, into: &mayBeBuilt, from: { isUndecidable[$0] }) { node in
					refusedNodes.contains(node) || refusals[node].contains { isBuilt[$0] }
				}
			}
			GenerationWork.record(sources.reduce(0) { $0 + $1.count } + refusals.reduce(0) { $0 + $1.count }, by: .findingPlacesLeftNil)
			return isBuilt.map { !$0 }
		}
	}
}
