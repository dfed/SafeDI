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

import Testing
@testable import SafeDICore

/// How the code laid out from node records and the walk's text declare functions in different bodies
/// (`NodeRecordsObservation.enclosingFunctionDifferences`), on texts made by hand.
struct NodeRecordsObservationTests {
	@Test
	func enclosingFunctionDifferences_nameTheFunctionAndWhereEachTextDeclaresIt_whenTheRecordsLayOutAFunctionInAnotherBody() {
		// A real layout's two texts: the tree declares `__safeDI_midBuilder` in the body of the function that calls it, and
		// the layout from node records declared it in the root's body, place for place the same records.
		let differences = NodeRecordsObservation.enclosingFunctionDifferences(tree: Self.textDeclaringMidBuilder(inABuilder: true), nodeRecords: Self.textDeclaringMidBuilder(inABuilder: false))
		#expect(differences == ["root: __safeDI_midBuilder is declared in [__safeDI_aBuilder] in the tree, in [the root’s body] by node records"])
	}

	@Test
	func enclosingFunctionDifferences_areNone_whenEachTextDeclaresEveryFunctionInTheSameBody() {
		#expect(NodeRecordsObservation.enclosingFunctionDifferences(tree: Self.textDeclaringMidBuilder(inABuilder: true), nodeRecords: Self.textDeclaringMidBuilder(inABuilder: true)) == [])
	}

	@Test
	func enclosingFunctionDifferences_nameTheFunction_whenOnlyOneTextDeclaresIt() {
		let differences = NodeRecordsObservation.enclosingFunctionDifferences(tree: Self.textDeclaringMidBuilder(inABuilder: true), nodeRecords: """
		extension Root {
		    public convenience init() {
		        @Sendable func __safeDI_aBuilder() -> A {
		            return A()
		        }
		        self.init(aBuilder: Instantiator<A>(__safeDI_aBuilder))
		    }
		}
		""")
		#expect(differences == [
			"root: __safeDI_midBuilder is declared in [__safeDI_aBuilder] in the tree, in [] by node records",
			"root: __safeDI_xBuilder is declared in [__safeDI_midBuilder] in the tree, in [] by node records",
		])
	}

	/// A root's code that declares `__safeDI_midBuilder` in the body of `__safeDI_aBuilder`, which calls it, or in the
	/// root's body before it.
	private static func textDeclaringMidBuilder(inABuilder: Bool) -> String {
		let midBuilder = """
		func __safeDI_midBuilder() -> Mid {
		    func __safeDI_xBuilder() -> X {
		        let renamed: Instantiator<X>? = Instantiator<X>(__safeDI_xBuilder)
		        return X(renamed: renamed)
		    }
		    let xBuilder = Instantiator<X>(__safeDI_xBuilder)
		    let renamed: Instantiator<X>? = xBuilder // Declared as Mid.renamed
		    let aBuilder = Instantiator<A> {
		        __safeDI_aBuilder(renamed: renamed)
		    }
		    return Mid(xBuilder: xBuilder, renamed: renamed, aBuilder: aBuilder)
		}
		"""
		func indented(_ text: String, by count: Int) -> String {
			text.split(separator: "\n").map { String(repeating: " ", count: count) + $0 }.joined(separator: "\n")
		}
		return """
		extension Root {
		    public convenience init() {
		        func __safeDI_aBuilder(renamed: Instantiator<X>?) -> A {
		\(inABuilder ? indented(midBuilder, by: 12) + "\n" : "")\
		            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
		            return A(renamed: renamed, midBuilder: midBuilder)
		        }
		\(inABuilder ? "" : indented(midBuilder, by: 8) + "\n")\
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(renamed: nil)
		        }
		        self.init(aBuilder: aBuilder)
		    }
		}
		"""
	}
}
