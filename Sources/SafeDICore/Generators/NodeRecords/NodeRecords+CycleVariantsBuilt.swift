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

/// The variants on a cycle each walked variant's place builds in its tree, its own included, which a later place of the
/// variant, served by the place walked first, reads (`NodeRecords.init`). A place records only what its tree folds in, the
/// places it walks and the walked places it shares, and a variant's whole set is made from those only when a later place
/// reads it, then kept: folding every set up the walk's stack held, in a ring of places, the ring at each place, so the
/// work grew with the square of the ring.
struct CycleVariantsBuilt {
	init(variantCount: Int) {
		foldedIn = [[VariantID]](repeating: [], count: variantCount)
		sets = [Set<VariantID>?](repeating: nil, count: variantCount)
	}

	/// Records that `variant`'s place, walked, folds in the sets of `foldedIn`, the places it walked and the walked places
	/// it shares, in the order it met them.
	mutating func record(_ variant: VariantID, foldingIn foldedIn: [VariantID]) {
		self.foldedIn[Int(variant)] = foldedIn
	}

	/// The variants on a cycle that `variant`'s walked place builds, its own included where `isOnCycle` says it is on one.
	/// Every variant a place folds in was walked before it, so what it folds in is acyclic: the sets not yet made are made
	/// depth first, each after those it folds in, with no recursion.
	mutating func variants(builtBy variant: VariantID, isOnCycle: (VariantID) -> Bool) -> Set<VariantID> {
		var stack = [(variant: variant, next: 0)]
		while let (current, next) = stack.last {
			let folded = foldedIn[Int(current)]
			if let unmade = folded[next...].firstIndex(where: { sets[Int($0)] == nil }), sets[Int(current)] == nil {
				stack[stack.count - 1].next = unmade + 1
				stack.append((folded[unmade], 0))
			} else {
				stack.removeLast()
				if sets[Int(current)] == nil {
					var set: Set<VariantID> = isOnCycle(current) ? [current] : []
					for foldedVariant in folded {
						set.formUnion(sets[Int(foldedVariant)] ?? [])
					}
					sets[Int(current)] = set
				}
			}
		}
		return sets[Int(variant)] ?? []
	}

	private var foldedIn: [[VariantID]]
	private var sets: [Set<VariantID>?]
}
