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

/// The loops of the module's mocks that a `@Sendable` function starts somewhere on the way around. One function builds a type
/// of such a loop in every round, whether or not the round came through that function.
///
/// Made once per module, in one pass over its bodies and their calls, where a mock calls another module's public mock or
/// builds one inline.
struct MockLoopsWithSendableWay: Sendable {
	init(in module: TypeBodies, buildsPlacesInline: Bool) {
		guard buildsPlacesInline || module.bodies.contains(where: { $0.scope.publicMockCall != nil }) else { return }
		var typeByScope = [ObjectIdentifier: Int]()
		let types = module.bodies.map { body in
			typeByScope[ObjectIdentifier(body.scope.identity)] ?? {
				typeByScope[ObjectIdentifier(body.scope.identity)] = typeByScope.count
				return typeByScope.count - 1
			}()
		}
		var children = [Set<Int>](repeating: [], count: typeByScope.count)
		var sendableEdges = [(parent: Int, child: Int)]()
		var steps = module.bodies.count
		// A loop that closes only where a caller fills a place is none: the called mock decides when to run a fill.
		for (index, body) in module.bodies.enumerated() where body.scope.calledBuilders == nil {
			steps += body.calls.count
			let parent = types[index]
			for call in body.calls {
				let child = types[Int(call.body)]
				children[parent].insert(child)
				if body.items[Int(call.spot)].property.propertyType.isSendable {
					sendableEdges.append((parent, child))
				}
			}
		}
		loopByBody = Self.loopsWithSendableWay(among: children, sendableEdges: sendableEdges, types: types)
		GenerationWork.record(steps, by: .findingInlinePlacesOfMockTypes)
	}

	/// Whether one such loop holds the types of both bodies.
	func isLoop(around caller: Int, and called: Int) -> Bool {
		loopByBody.indices.contains(caller) && loopByBody[caller] != nil && loopByBody[caller] == loopByBody[called]
	}

	/// By body: its type's loop, where one of `sendableEdges` lies on it.
	private static func loopsWithSendableWay(among children: [Set<Int>], sendableEdges: [(parent: Int, child: Int)], types: [Int]) -> [Int?] {
		let loops = ScopeGenerator.stronglyConnectedComponents(of: children)
		let withSendableWay = Set(sendableEdges.lazy.filter { loops[$0.parent] == loops[$0.child] }.map { loops[$0.parent] })
		return types.map { withSendableWay.contains(loops[$0]) ? loops[$0] : nil }
	}

	/// By body: the loop its type is in, by a number that every body of a type of the loop has.
	private var loopByBody = [Int?]()
}
