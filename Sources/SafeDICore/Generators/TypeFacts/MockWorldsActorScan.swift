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
/// What the lowering of a mock root left unbuilt asks of its whole world before it lays its node records out: whether an
/// actor built with an initializer is in the world and some declaration beneath its root has a type whose configuration
/// takes the `Sendable` form and has configuration fields (`readsSendableFieldBeneathActor(inWorldBuiltWhole:sendableConfigurationTypeNames:)`),
/// where the walk reads a configuration whole into a local the records do not write. Answered for a world the mock
/// worlds share from its top graph and two bits per shared declaration, each OR-ed up from the declarations beneath it
/// in one pass over the shared graph, children before parents, for every world at once.
///
/// Made once per module, after the module's `Sendable` configuration names are known, and held for as long as
/// `generateMockCode` keeps it: one module's mock generation. It holds two bits per declaration of the shared graph.
struct MockWorldsActorScan: Sendable {
	/// - Parameters:
	///   - shared: The mock worlds' shared graph and top graphs.
	///   - sendableConfigurationTypeNames: The module's `Sendable` configuration names.
	init(shared: MockWorldsSharedGraph, sendableConfigurationTypeNames: Set<String>) {
		let graph = shared.graph
		let nodeCount = graph.graph.nodes.count
		var actorBeneath = [Bool](repeating: false, count: nodeCount)
		var sendableFieldBeneath = [Bool](repeating: false, count: nodeCount)
		// The table shares nothing on or beneath a cycle, so the shared graph's edges hold none: a node's bits are made once
		// every node it reaches has its own, on an explicit stack of frames, since a chain of shared declarations is as deep
		// as the module.
		var isEntered = [Bool](repeating: false, count: nodeCount)
		for start in 0..<nodeCount where !isEntered[start] {
			isEntered[start] = true
			var frames = [(node: start, edge: 0)]
			while var frame = frames.popLast() {
				let edges = graph.graph.edges(from: frame.node)
				if frame.edge < edges.count {
					let child = Int(edges[edges.startIndex + frame.edge])
					frame.edge += 1
					frames.append(frame)
					if !isEntered[child] {
						isEntered[child] = true
						frames.append((node: child, edge: 0))
					}
				} else {
					let declaration = DeclarationID(frame.node)
					var actor = NodeRecords.isActorBuiltWithInitializer(declaration, in: graph)
					var sendableField = Self.hasSendableField(declaration, in: graph, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
					for child in edges {
						actor = actor || actorBeneath[Int(child)]
						sendableField = sendableField || sendableFieldBeneath[Int(child)]
					}
					actorBeneath[frame.node] = actor
					sendableFieldBeneath[frame.node] = sendableField
				}
			}
		}
		self.actorBeneath = actorBeneath
		self.sendableFieldBeneath = sendableFieldBeneath
		declarationsVisited = nodeCount
		self.sendableConfigurationTypeNames = sendableConfigurationTypeNames
	}

	/// Whether the world at `index` of `shared.worlds` holds an actor built with an initializer and, beneath its root, a
	/// declaration with a `Sendable` configuration field, as `readsSendableFieldBeneathActor(inWorldBuiltWhole:sendableConfigurationTypeNames:)`
	/// finds it in the world built whole: its top graph's own declarations, then the bits of each of its frontiers.
	func readsSendableFieldBeneathActor(ofWorld world: MockWorldsSharedGraph.World) -> Bool {
		let topGraph = world.topGraph
		var isFrontier = [Bool](repeating: false, count: topGraph.declarationCount)
		var actor = false
		var sendableField = false
		for (topNode, sharedNode) in world.frontierNodes {
			isFrontier[Int(topNode)] = true
			actor = actor || actorBeneath[Int(sharedNode)]
			sendableField = sendableField || sendableFieldBeneath[Int(sharedNode)]
		}
		for declaration in 0..<Int32(topGraph.declarationCount) where !isFrontier[Int(declaration)] {
			actor = actor || NodeRecords.isActorBuiltWithInitializer(declaration, in: topGraph)
			sendableField = sendableField || declaration != topGraph.rootDeclaration && Self.hasSendableField(declaration, in: topGraph, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
		}
		return actor && sendableField
	}

	/// How many declarations the pass visited: each of the shared graph's once, however many worlds reach it.
	let declarationsVisited: Int

	/// The scan of a world built whole: an actor built with an initializer anywhere in it, and a declaration beneath its
	/// root whose type is among `sendableConfigurationTypeNames` and has configuration field arguments.
	static func readsSendableFieldBeneathActor(inWorldBuiltWhole world: TypeFactsGraph, sendableConfigurationTypeNames: Set<String>) -> Bool {
		(0..<Int32(world.declarationCount)).contains { NodeRecords.isActorBuiltWithInitializer($0, in: world) }
			&& (1..<Int32(world.declarationCount)).contains { hasSendableField($0, in: world, sendableConfigurationTypeNames: sendableConfigurationTypeNames) }
	}

	private static func hasSendableField(_ declaration: DeclarationID, in world: TypeFactsGraph, sendableConfigurationTypeNames: Set<String>) -> Bool {
		sendableConfigurationTypeNames.contains(world.scope(of: declaration).instantiable.concreteInstantiable.asSource)
			&& !NodeRecords.mockConfigurationFieldArguments(of: declaration, in: world).isEmpty
	}

	private let actorBeneath: [Bool]
	private let sendableFieldBeneath: [Bool]
	private let sendableConfigurationTypeNames: Set<String>
}
