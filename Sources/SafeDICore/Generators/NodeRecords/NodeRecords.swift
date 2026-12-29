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

extension TypeFactsGraph {
	func scope(of declaration: DeclarationID) -> ConstructionScope {
		graph.nodes[Int(declaration)].scope
	}

	func property(of declaration: DeclarationID) -> Property? {
		graph.nodes[Int(declaration)].property
	}

	/// A graph with no root (one that joins several mocks' worlds) answers a variant that is none of its own: it equals no variant, and nothing reads its
	/// edges, since no body of such a graph is the root's.
	var rootVariant: VariantID {
		hasRoot ? rootVariant(0) : TypeFactsGraph.noRoot
	}

	/// The root's declaration; a declaration that is none of its own for a graph with no root, as `rootVariant` is.
	var rootDeclaration: DeclarationID {
		hasRoot ? declaration(of: rootVariant(0)) : TypeFactsGraph.noRoot
	}

	/// What a graph with no root answers for its root: no declaration and no variant has it.
	static var noRoot: Int32 {
		-1
	}
}

/// How a node of a tree is built, as more than one part of the generator asks it: the construction its type’s functions
/// give it, the actor its arguments are sent to, and the names of the fills a caller passes.
enum NodeRecords {}
