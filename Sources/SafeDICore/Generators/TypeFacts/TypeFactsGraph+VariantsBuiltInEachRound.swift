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
	/// By variant of a library's own tree, whether a type builds it in each round of a loop, in line or with a plain builder,
	/// though `marks` say that a closing call makes it `@Sendable`: each caller builds it so, and is itself built by a builder on
	/// every way to it.
	///
	/// Beneath a fill the closings start again (`closingCallSendableMarks(of:rootVariants:graph:edgeOpens:cycleIDs:oneFunctionGroups:isLibrarysOwnTree:)`),
	/// so a fill that holds a builder of the loop's type marks what the loop's type builds. That says a `@Sendable`
	/// function stands between the two, and a place beneath the variant is then told that the values of the type above it are out
	/// of reach. They aren't: each round binds them in the function of the builder that opened it, which hands them on in the
	/// call that builds the variant.
	///
	/// The work grows with the calls of the tree (`GenerationWork.Step.findingVariantsBuiltInEachRound`).
	static func variantsBuiltInEachRound(among marks: [Bool], of variants: TypeFactsVariants, graph: OrderedGraph<TypeFactsDeclaration>, edgeOpens: [TypeFactsFunctionOpened], oneFunctionGroups: [[Int]]) -> [Bool] {
		let isFill = (0..<variants.count).map { graph.nodes[Int(variants.node(of: $0))].key.isFill }
		guard marks.contains(true), isFill.contains(true) else { return [Bool](repeating: false, count: variants.count) }
		var isCalled = [Bool](repeating: false, count: variants.count)
		var isOpenedByBuilders = isFill.map(!)
		var isBuiltPlainly = isOpenedByBuilders
		var callCount = 0
		for caller in 0..<variants.count {
			let firstEdge = graph.edgeOffset(of: Int(variants.node(of: caller)))
			callCount += variants.callees(of: caller).count
			for (index, callee) in variants.callees(of: caller).enumerated() where callee >= 0 {
				isCalled[Int(callee)] = true
				switch edgeOpens[firstEdge + index] {
				case .none:
					isOpenedByBuilders[Int(callee)] = false
				case .instantiatorBuilder:
					// A plain builder may capture whatever the function that makes it binds.
					break
				case .sendableInstantiatorBuilder, .sendableLazyWrapper:
					isBuiltPlainly[Int(callee)] = false
				case .otherSendableFunction:
					isOpenedByBuilders[Int(callee)] = false
					isBuiltPlainly[Int(callee)] = false
				}
			}
		}
		GenerationWork.record(callCount, by: .findingVariantsBuiltInEachRound)
		var isBuiltInEachRound = marks.indices.map { marks[$0] && isCalled[$0] && isBuiltPlainly[$0] }
		for caller in 0..<variants.count where !isCalled[caller] || !isOpenedByBuilders[caller] {
			for callee in variants.callees(of: caller) where callee >= 0 {
				isBuiltInEachRound[Int(callee)] = false
			}
		}
		// One function serves all variants of a group, so they share the answer.
		for members in oneFunctionGroups where members.contains(where: { marks[$0] && !isBuiltInEachRound[$0] }) {
			for member in members {
				isBuiltInEachRound[member] = false
			}
		}
		return isBuiltInEachRound
	}
}
