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
	/// What `passUpColumns(of:)` finds of the holes a world’s calls pass up.
	struct PassUpColumns {
		let passUpOffsets: [Int32]
		let passUps: [TypeFactsPassUp]
	}

	/// The holes each call of a world passes up, which the caller’s declarations hold no type to fill, each with the case
	/// of the called signature that holds it.
	static func passUpColumns(
		of nodes: [TypeFactsDeclaration],
	) -> PassUpColumns {
		var passUpOffsets: [Int32] = [0]
		var passUps = [TypeFactsPassUp]()
		for node in nodes {
			// A called signature numbers no case of its own (`HolesAndPlaces.caseIndexBySite` is never set), so no place a call
			// passes up is a case of the called graph.
			if node.key.leaf == .none, node.scope.calledBuilders != nil {
				for case let (index, .passUp) in node.scope.holeArguments.enumerated() {
					passUps.append(TypeFactsPassUp(holeIndex: Int32(index), calledCaseIndex: -1))
				}
			}
			passUpOffsets.append(Int32(passUps.count))
		}
		return PassUpColumns(passUpOffsets: passUpOffsets, passUps: passUps)
	}
}
