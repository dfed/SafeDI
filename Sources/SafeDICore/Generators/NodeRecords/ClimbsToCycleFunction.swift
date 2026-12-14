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

/// For each function of a world's per-type plan, by whether the parameters asked are those a function built two ways
/// takes: the nearest cycle variant's function at or above it in the walk, `-1` where there is none, and whether a
/// function from it up to that one, that one included, takes a given label. The walk is per world: a world's walk is of
/// one root's tree, and the same type's function sits under different callers in two roots (one root enters a cycle at
/// the type that builds a label's reader, another at a type the reader's builder builds), so the nearest cycle function
/// and the labels taken on the way differ by root.
///
/// Each function keeps only the labels it takes itself; nothing is copied down the walk. The functions are numbered in
/// the walk's depth-first order, each with the last number beneath it, so a function is on the way from another up to
/// that one's cycle function exactly where its span holds the other's number. For each cycle function and each label,
/// the functions beneath it that take the label and are beneath no other such function are listed in that order: their
/// spans never overlap, and one of them holds a function's number exactly where some function on the way up takes the
/// label, so asking is one binary search. Building it once, before any call's arguments are found, costs the functions
/// and the labels they take; it lives as long as the world's records are made: a local of
/// `NodeRecords.init(walking:…)`, dropped when it returns.
struct ClimbsToCycleFunction {
	/// Numbers and climbs every function of a world whose walk gave each function `walkParent`, `-1` above the root.
	/// - Parameters:
	///   - isCycleFunction: Whether a function is a cycle variant's.
	///   - labelsTaken: The labels a function takes, of the parameters a function built two ways takes where the second
	///     argument is `true`, else of its cycle's parameters.
	init(walkParent: [VariantID], isCycleFunction: (VariantID) -> Bool, labelsTaken: (VariantID, Bool) -> [String]) {
		// The walk's depth-first numbers: `first` of each function, and `last`, the greatest number beneath it.
		var children = [[Int]](repeating: [], count: walkParent.count)
		var tops = [Int]()
		for function in walkParent.indices {
			if walkParent[function] >= 0 {
				children[Int(walkParent[function])].append(function)
			} else {
				tops.append(function)
			}
		}
		var first = [Int](repeating: 0, count: walkParent.count)
		var last = [Int](repeating: 0, count: walkParent.count)
		var number = 0
		var order = [Int]()
		var pending = tops.reversed().map { (function: $0, isLeaving: false) }
		while let next = pending.popLast() {
			if next.isLeaving {
				last[next.function] = number - 1
			} else {
				first[next.function] = number
				number += 1
				order.append(next.function)
				pending.append((function: next.function, isLeaving: true))
				pending += children[next.function].reversed().map { (function: $0, isLeaving: false) }
			}
		}
		GenerationWork.record(walkParent.count, by: .climbingToCycleFunctionTakingNone)
		var cycleFunctions = [[VariantID]]()
		var ownLabels = [[Set<String>]]()
		var outermostTakers = [[VariantID: [String: Takers]]]()
		for takesTwoWaysParameters in [false, true] {
			// `-2` marks a function not climbed yet.
			var cycleFunctionOf = [VariantID](repeating: -2, count: walkParent.count)
			for start in walkParent.indices where cycleFunctionOf[start] == -2 {
				var functionsBelow = [VariantID]()
				var frame = VariantID(start)
				var cycleFunction: VariantID = -1
				while frame >= 0 {
					if cycleFunctionOf[Int(frame)] != -2 {
						cycleFunction = cycleFunctionOf[Int(frame)]
						break
					} else if isCycleFunction(frame) {
						functionsBelow.append(frame)
						cycleFunction = frame
						break
					} else {
						functionsBelow.append(frame)
						frame = walkParent[Int(frame)]
					}
				}
				GenerationWork.record(functionsBelow.count, by: .climbingToCycleFunctionTakingNone)
				for function in functionsBelow {
					cycleFunctionOf[Int(function)] = cycleFunction
				}
			}
			// Only a function some cycle variant's function holds is asked for its labels, in the walk's depth-first order, so
			// that a taker beneath one already listed for its cycle function and label is beneath the last one listed.
			var ownLabelsOf = [Set<String>](repeating: [], count: walkParent.count)
			var takers = [VariantID: [String: Takers]]()
			for function in order where cycleFunctionOf[function] >= 0 {
				let labels = labelsTaken(VariantID(function), takesTwoWaysParameters)
				GenerationWork.record(labels.count, by: .climbingToCycleFunctionTakingNone)
				ownLabelsOf[function] = Set(labels)
				for label in ownLabelsOf[function] where !(takers[cycleFunctionOf[function]]?[label]?.holds(first[function]) ?? false) {
					takers[cycleFunctionOf[function], default: [:]][label, default: Takers()].append(first: first[function], last: last[function])
				}
			}
			cycleFunctions.append(cycleFunctionOf)
			ownLabels.append(ownLabelsOf)
			outermostTakers.append(takers)
		}
		self.first = first
		self.cycleFunctions = cycleFunctions
		self.ownLabels = ownLabels
		self.outermostTakers = outermostTakers
	}

	/// The nearest cycle variant's function at or above `function`, `-1` where there is none or `function` is no function
	/// of the walk.
	func cycleFunction(of function: VariantID, takesTwoWaysParameters: Bool) -> VariantID {
		let kind = takesTwoWaysParameters ? 1 : 0
		return cycleFunctions[kind].indices.contains(Int(function)) ? cycleFunctions[kind][Int(function)] : -1
	}

	/// Whether a function from `function` up to its nearest cycle variant's function, that one included, takes `label`:
	/// `false` where `function` has no such function above it.
	func isTaken(_ label: String, from function: VariantID, takesTwoWaysParameters: Bool) -> Bool {
		let kind = takesTwoWaysParameters ? 1 : 0
		let cycleFunction = cycleFunction(of: function, takesTwoWaysParameters: takesTwoWaysParameters)
		guard cycleFunction >= 0, let takers = outermostTakers[kind][cycleFunction]?[label] else { return false }
		return takers.holds(first[Int(function)])
	}

	/// Whether `function`, a function of the walk, itself takes `label`.
	func takes(_ label: String, function: VariantID, takesTwoWaysParameters: Bool) -> Bool {
		let kind = takesTwoWaysParameters ? 1 : 0
		return ownLabels[kind][Int(function)].contains(label)
	}

	/// The functions beneath one cycle function taking one label that are beneath no other of them, in the walk's
	/// depth-first order: spans that never overlap.
	private struct Takers {
		/// Lists a function after every one listed, where its span is beneath none of theirs.
		mutating func append(first: Int, last: Int) {
			firsts.append(first)
			lasts.append(last)
		}

		/// Whether one of the spans holds `number`: the last span starting at or before it, the only one that can.
		func holds(_ number: Int) -> Bool {
			// The spans starting at or before `number` come first: halve the count of those not yet known to, each step.
			var low = 0
			var count = firsts.count
			var steps = 1
			while count > 0 {
				let half = count / 2
				let startsAtOrBefore = firsts[low + half] <= number
				low = startsAtOrBefore ? low + half + 1 : low
				count = startsAtOrBefore ? count - half - 1 : half
				steps += 1
			}
			GenerationWork.record(steps, by: .climbingToCycleFunctionTakingNone)
			return low > 0 && lasts[low - 1] >= number
		}

		/// Each span's first number, ascending.
		private var firsts = [Int]()
		/// Each span's last number, in the order of `firsts`.
		private var lasts = [Int]()
	}

	/// Each function's depth-first number in the walk.
	private let first: [Int]
	/// The nearest cycle function of each function, by kind: `[0]` of its cycle's parameters, `[1]` of a function built two ways.
	private let cycleFunctions: [[VariantID]]
	/// The labels each function a cycle variant's function holds takes itself, by kind as `cycleFunctions`.
	private let ownLabels: [[Set<String>]]
	/// The outermost functions taking each label beneath each cycle function, by kind as `cycleFunctions`.
	private let outermostTakers: [[VariantID: [String: Takers]]]
}
