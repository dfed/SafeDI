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

/// Which slot of an optional read hands what reaches it on to which others (`TypeFactsGraph.AnswerTable`): a call passes
/// a read through from its caller's slot to its own, or the other way round for what is found beneath a call. Held while a
/// world's answers are made: a target per pass and an offset per slot.
struct SlotPasses {
	init(slotCount: Int, passes: some Sequence<(from: Int, to: Int)>) {
		let passes = Array(passes)
		var offsets = [Int](repeating: 0, count: slotCount + 1)
		for pass in passes {
			offsets[pass.from + 1] += 1
		}
		for slot in 0..<slotCount {
			offsets[slot + 1] += offsets[slot]
		}
		var nextPositions = offsets
		var targets = [Int32](repeating: 0, count: passes.count)
		for pass in passes {
			targets[nextPositions[pass.from]] = Int32(pass.to)
			nextPositions[pass.from] += 1
		}
		self.offsets = offsets
		self.targets = targets
	}

	/// Joins into each slot the bits of every slot that passes to it, to a fixed point over cycles, which is the same in
	/// whatever order the slots are read. A slot is read again only once it gained a bit, so the passes are read at most
	/// once per bit, however many slots a read passes through.
	func join(_ bitsBySlot: inout [UInt8]) {
		var slotsToRead = bitsBySlot.indices.filter { bitsBySlot[$0] != 0 }
		var readPassCount = 0
		while let slot = slotsToRead.popLast() {
			let bits = bitsBySlot[slot]
			let passes = offsets[slot]..<offsets[slot + 1]
			readPassCount += passes.count
			for pass in passes {
				let target = Int(targets[pass])
				if bitsBySlot[target] | bits != bitsBySlot[target] {
					bitsBySlot[target] |= bits
					slotsToRead.append(target)
				}
			}
		}
		GenerationWork.record(readPassCount, by: .passingOptionalReads)
	}

	/// Marks each slot that a marked slot passes to, directly or through others.
	func join(_ marks: inout [Bool]) {
		var bitsBySlot = marks.map { $0 ? 1 : 0 } as [UInt8]
		join(&bitsBySlot)
		marks = bitsBySlot.map { $0 != 0 }
	}

	/// Each slot's first pass in `targets`, and the end of the last.
	private let offsets: [Int]
	/// The slot each pass leads to, those of one slot side by side.
	private let targets: [Int32]
}
