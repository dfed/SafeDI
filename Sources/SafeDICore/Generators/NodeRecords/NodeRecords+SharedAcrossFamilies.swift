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

extension NodeRecords {
	/// Whether a production world's bodies, `entries`, hold a place of a variant a call closes a cycle on both inside a
	/// `@Sendable` function and outside every one. Today's tree writes a function per path for such a variant, each
	/// closing its cycle on its own, while the per-type plan writes one `@Sendable` function both families call (approved
	/// difference 24). The records write today's functions, so a world past the tree's limit would lose the plan's one
	/// function: such a world keeps its plan, or its tree, until the records write that function too.
	static func opensCycleVariantInBothFamilies(entries: [[BodyEntry]], in world: some NodeRecordSources) -> Bool {
		var isClosedOn = [Bool](repeating: false, count: entries.count)
		for case let .closer(closingOn: callee) in entries.joined() {
			isClosedOn[Int(callee)] = true
		}
		// Whether each variant's place is held inside a `@Sendable` function, outside every one, or both, by a walk of the
		// places from the root that visits each variant once per family.
		var isHeldInFamily = [[Bool]](repeating: [false, false], count: entries.count)
		var pending: [(variant: VariantID, isInSendableFunction: Bool)] = [(0, false)]
		while let (variant, isInSendableFunction) = pending.popLast() {
			let family = isInSendableFunction || variant != 0 && buildsInSendableFunction(world.declaration(of: variant), in: world) ? 1 : 0
			for case let .place(callee) in entries[Int(variant)] where !isHeldInFamily[Int(callee)][family] {
				isHeldInFamily[Int(callee)][family] = true
				pending.append((callee, family == 1))
			}
		}
		return entries.indices.contains { isClosedOn[$0] && isHeldInFamily[$0] == [true, true] }
	}
}
