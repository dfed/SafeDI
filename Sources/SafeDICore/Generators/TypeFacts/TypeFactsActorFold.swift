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

/// What the lowering of a mock root left unbuilt asks of its world before it lays its node records out: whether an actor
/// built with an initializer is in the world and some declaration beneath its root has a type whose configuration takes
/// the `Sendable` form and has configuration fields (`readsSendableFieldBeneathActor(inWorldBuiltWhole:sendableConfigurationTypeNames:)`),
/// where the walk reads a configuration whole into a local the records do not write. Answered from bits of each
/// declaration, each a fact of the declaration and of what it reaches, never of what is above it or of the world that
/// reaches it: folded once for the module over the declarations every world of the mock worlds' table reaches, children
/// before parents, a component of declarations that reach each other folded as one. A world's answer is its root's bits,
/// and a row's its shared variant's declaration's, with no top graph and no world built.
///
/// Made once per module, after the module's `Sendable` configuration names are known, and held for as long as
/// `generateMockCode` keeps it: one module's mock generation. It holds three bits per declaration.
struct TypeFactsActorFold: Sendable {
	/// What a declaration reaches, the declaration itself among it.
	struct Bits: Equatable, Sendable {
		/// An actor the mock builds with its initializer, at the declaration or beneath it.
		let actorAtOrBeneath: Bool
		/// A declaration whose type is among the module's `Sendable` configuration names and has configuration fields, at
		/// the declaration or beneath it.
		let sendableFieldAtOrBeneath: Bool
		/// The same, beneath the declaration: at a declaration it builds or beneath one.
		let sendableFieldBeneath: Bool
	}

	/// - Parameters:
	///   - roots: The root of every world of the module's mock worlds' table.
	///   - sendableConfigurationTypeNames: The module's `Sendable` configuration names.
	init(worldsRootedAt roots: [ConstructionScope], sendableConfigurationTypeNames: Set<String>) {
		// The edges a world built whole has (`TypeFactsWalk`), so a declaration reaches what it reaches there.
		let graph = OrderedGraph(roots: roots.map { TypeFactsDeclaration(scope: $0, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false) }) { declaration in
			declaration.edges.map(\.target)
		}
		// A component's number is lower than that of every component that reaches it, so components in number order are
		// children first: each one's bits are made once every component it reaches has its own.
		var nodesByComponent = [[Int]](repeating: [], count: graph.componentCount)
		for node in graph.nodes.indices {
			nodesByComponent[graph.component(of: node)].append(node)
		}
		var actorByComponent = [Bool](repeating: false, count: graph.componentCount)
		var sendableFieldByComponent = [Bool](repeating: false, count: graph.componentCount)
		for (component, nodes) in nodesByComponent.enumerated() {
			var actor = false
			var sendableField = false
			for node in nodes {
				let declaration = graph.nodes[node]
				let instantiable = declaration.scope.instantiable
				let construction = TypeFactsGraph.construction(of: declaration, forMockGeneration: true)
				actor = actor || NodeRecords.isActorBuiltWithInitializer(instantiable, builtBy: construction)
				sendableField = sendableField || Self.hasSendableField(instantiable, builtBy: construction, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
				for target in graph.edges(from: node) {
					let targetComponent = graph.component(of: Int(target))
					actor = actor || actorByComponent[targetComponent]
					sendableField = sendableField || sendableFieldByComponent[targetComponent]
				}
			}
			actorByComponent[component] = actor
			sendableFieldByComponent[component] = sendableField
		}
		var bitsByDeclaration = [TypeFactsDeclaration: Bits]()
		for (node, declaration) in graph.nodes.enumerated() {
			let component = graph.component(of: node)
			bitsByDeclaration[declaration] = Bits(
				actorAtOrBeneath: actorByComponent[component],
				sendableFieldAtOrBeneath: sendableFieldByComponent[component],
				sendableFieldBeneath: graph.edges(from: node).contains { sendableFieldByComponent[graph.component(of: Int($0))] },
			)
		}
		self.bitsByDeclaration = bitsByDeclaration
		declarationsVisited = graph.nodes.count
	}

	/// The bits of `declaration`, a declaration a world of the module's table reaches.
	func bits(of declaration: TypeFactsDeclaration) -> Bits {
		// No world reaches what no world's root reaches, so the fold holds every declaration it is asked of; a declaration
		// it does not hold reads as everything, which lays the world out whole.
		bitsByDeclaration[declaration] ?? Bits(actorAtOrBeneath: true, sendableFieldAtOrBeneath: true, sendableFieldBeneath: true)
	}

	/// Whether the world rooted at `root` holds an actor built with an initializer and, beneath its root, a declaration with
	/// a `Sendable` configuration field, as `readsSendableFieldBeneathActor(inWorldBuiltWhole:sendableConfigurationTypeNames:)`
	/// finds it in the world built whole: the root's own bits.
	func readsSendableFieldBeneathActor(ofWorldRootedAt root: ConstructionScope) -> Bool {
		let bits = bits(of: TypeFactsDeclaration(scope: root, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false))
		return bits.actorAtOrBeneath && bits.sendableFieldBeneath
	}

	/// How many declarations the fold visited: each declaration a world reaches once, however many worlds reach it.
	let declarationsVisited: Int

	/// The scan of a world built whole: an actor built with an initializer anywhere in it, and a declaration beneath its
	/// root whose type is among `sendableConfigurationTypeNames` and has configuration field arguments.
	static func readsSendableFieldBeneathActor(inWorldBuiltWhole world: TypeFactsGraph, sendableConfigurationTypeNames: Set<String>) -> Bool {
		(0..<Int32(world.declarationCount)).contains { NodeRecords.isActorBuiltWithInitializer($0, in: world) }
			&& (1..<Int32(world.declarationCount)).contains { hasSendableField(world.scope(of: $0).instantiable, builtBy: world.construction(of: $0), sendableConfigurationTypeNames: sendableConfigurationTypeNames) }
	}

	private static func hasSendableField(_ instantiable: Instantiable, builtBy construction: TypeFactsConstruction, sendableConfigurationTypeNames: Set<String>) -> Bool {
		sendableConfigurationTypeNames.contains(instantiable.concreteInstantiable.asSource)
			&& !NodeRecords.mockConfigurationFieldArguments(of: instantiable, builtBy: construction).isEmpty
	}

	private let bitsByDeclaration: [TypeFactsDeclaration: Bits]
}
