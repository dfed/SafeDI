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

/// The edges each declaration of a module's worlds declares, once per declaration for the module, in one mode: the
/// children its record builds, by the module's declaration IDs (`TypeFactsModuleIDs`), in the order the record lists
/// them. A declaration's declared edges are its record's, so every world that reaches it, as its root or beneath one,
/// finds the same; a fill edge is the caller's and is left out. The first world to reach a declaration hands its edges
/// here; a later world's edges of it, and a type's edges as a world's root against its edges as another world's
/// child, are compared with them where a test observes.
///
/// Built only in the driver's serial phase (`TypeFactsModuleSet.Builder`), in the order it builds worlds: module
/// declaration IDs are dense in the order the module's worlds first give each, so each declaration's edges are appended
/// the first time its ID is given, never in an order of identities.
struct TypeFactsModuleGraph: Sendable {
	/// The edges of module declaration `declaration`, by module declaration ID, in its record's order.
	func edges(from declaration: Int32) -> ArraySlice<Int32> {
		edgeTargets[Int(edgeOffsets[Int(declaration)])..<Int(edgeOffsets[Int(declaration) + 1])]
	}

	/// How many declarations the module holds edges of.
	var declarationCount: Int {
		edgeOffsets.count - 1
	}

	/// Takes the declared edges of `world`'s declarations, which `moduleIDs` gives the module's IDs of.
	mutating func take(edgesOf world: TypeFactsGraph, moduleIDs: TypeFactsWorldModuleIDs) {
		let observer = TypeFactsModuleGraphObservation.observer
		for index in world.graph.nodes.indices {
			let declaration = moduleIDs.declarations[index]
			var edges = [Int32]()
			for edge in world.graph.edgeIndices(from: index) where !world.edgeFacts[edge].isFill {
				edges.append(moduleIDs.declarations[Int(world.graph.edgeTargets[edge])])
			}
			if observer != nil, descriptionByDeclaration[declaration] == nil {
				descriptionByDeclaration[declaration] = world.description(ofNode: index)
			}
			if Int(declaration) == declarationCount {
				edgeTargets.append(contentsOf: edges)
				edgeOffsets.append(Int32(edgeTargets.count))
			} else if let observer {
				observer(TypeFactsModuleGraphObservation(
					declaration: world.description(ofNode: index),
					comparison: .laterWorld,
					held: self.edges(from: declaration).map(description(of:)),
					taken: edges.map(description(of:)),
				))
			}
			let node = world.graph.nodes[index]
			guard let observer, node.key.leaf == .none, !node.key.isFill else { continue }
			// A type built as a world's root and as another declaration's child, whose records are apart: a child that
			// declares edges, which a seam built as another world's leaf does not.
			let type = node.scope.instantiable.concreteInstantiable
			if node.key.property < 0 {
				rootDeclarationByType[type] = declaration
			} else if !edges.isEmpty {
				nonRootDeclarationByType[type] = nonRootDeclarationByType[type] ?? declaration
			}
			if let root = rootDeclarationByType[type], let nonRoot = nonRootDeclarationByType[type], !comparedTypes.contains(type) {
				comparedTypes.insert(type)
				observer(TypeFactsModuleGraphObservation(
					declaration: descriptionByDeclaration[nonRoot] ?? "",
					comparison: .rootAgainstChild,
					held: self.edges(from: root).map(description(of:)),
					taken: self.edges(from: nonRoot).map(description(of:)),
				))
			}
		}
	}

	/// The 32-bit elements the module holds: each declaration's offset and each edge's target.
	var elementCount: Int {
		edgeOffsets.count + edgeTargets.count
	}

	private func description(of declaration: Int32) -> String {
		descriptionByDeclaration[declaration] ?? ""
	}

	private var edgeOffsets: [Int32] = [0]
	private var edgeTargets = [Int32]()
	/// For an observer alone: each declaration as the world that first gave it describes it, and the types met as a
	/// world's root and as a child.
	private var descriptionByDeclaration = [Int32: String]()
	private var rootDeclarationByType = [TypeDescription: Int32]()
	private var nonRootDeclarationByType = [TypeDescription: Int32]()
	private var comparedTypes = Set<TypeDescription>()
}

/// What a test sees of the module's edges: a declaration's edges as the module holds them, beside those a later world
/// gives it, or a type's edges as a world's root beside its edges as another world's child; each pair must be equal.
public struct TypeFactsModuleGraphObservation: Sendable {
	public enum Comparison: Sendable {
		/// A later world's edges of a declaration the module holds.
		case laterWorld
		/// A type's edges as a world's root (`held`) and as a child (`taken`).
		case rootAgainstChild
	}

	/// The declaration, as a world describes it.
	public let declaration: String
	public let comparison: Comparison
	/// The edges' targets, as the worlds describe them.
	public let held: [String]
	public let taken: [String]

	/// Called with each comparison, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsModuleGraphObservation) -> Void>?
}
