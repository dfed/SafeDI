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
/// takes: the nearest cycle variant's function at or above it in the walk, `-1` where there is none, and the labels taken
/// by the functions from it up to that one, that one included. It is built once from the walk's parents, before any
/// call's arguments are found, and every call that asks reads it: each function is climbed once per kind, extending the
/// answer of the function above it, and a function no cycle variant's function holds asks no parameters at all.
/// It holds, for each of the two kinds, one function and one set of labels per variant of the world, and lives as long as
/// the world's records are made: a local of `NodeRecords.init(walking:…)`, dropped when it returns.
struct ClimbsToCycleFunction {
	/// Climbs every function of a world whose walk gave each function `walkParent`, `-1` above the root.
	/// - Parameters:
	///   - isCycleFunction: Whether a function is a cycle variant's.
	///   - labelsTaken: The labels a function takes, of the parameters a function built two ways takes where the second
	///     argument is `true`, else of its cycle's parameters.
	init(walkParent: [VariantID], isCycleFunction: (VariantID) -> Bool, labelsTaken: (VariantID, Bool) -> [String]) {
		var cycleFunctions = [[VariantID]]()
		var takenLabels = [[Set<String>]]()
		for takesTwoWaysParameters in [false, true] {
			// `-2` marks a function not climbed yet.
			var cycleFunctionOf = [VariantID](repeating: -2, count: walkParent.count)
			var takenLabelsOf = [Set<String>](repeating: [], count: walkParent.count)
			for start in walkParent.indices where cycleFunctionOf[start] == -2 {
				var functionsBelow = [VariantID]()
				var frame = VariantID(start)
				var climb: (cycleFunction: VariantID, takenLabels: Set<String>) = (cycleFunction: -1, takenLabels: [])
				while frame >= 0 {
					if cycleFunctionOf[Int(frame)] != -2 {
						climb = (cycleFunction: cycleFunctionOf[Int(frame)], takenLabels: takenLabelsOf[Int(frame)])
						break
					} else if isCycleFunction(frame) {
						functionsBelow.append(frame)
						climb = (cycleFunction: frame, takenLabels: [])
						break
					} else {
						functionsBelow.append(frame)
						frame = walkParent[Int(frame)]
					}
				}
				for function in functionsBelow.reversed() {
					// A function no cycle variant's function holds answers `-1`, whatever it takes.
					if climb.cycleFunction >= 0 {
						let labels = labelsTaken(function, takesTwoWaysParameters)
						GenerationWork.record(labels.count + 1, by: .climbingToCycleFunctionTakingNone)
						climb.takenLabels.formUnion(labels)
					} else {
						GenerationWork.record(1, by: .climbingToCycleFunctionTakingNone)
					}
					cycleFunctionOf[Int(function)] = climb.cycleFunction
					takenLabelsOf[Int(function)] = climb.takenLabels
				}
			}
			cycleFunctions.append(cycleFunctionOf)
			takenLabels.append(takenLabelsOf)
		}
		self.cycleFunctions = cycleFunctions
		self.takenLabels = takenLabels
	}

	/// The nearest cycle variant's function at or above `function`, `-1` where there is none or `function` is no function
	/// of the walk, and the labels the functions from `function` up to it take.
	func climb(from function: VariantID, takesTwoWaysParameters: Bool) -> (cycleFunction: VariantID, takenLabels: Set<String>) {
		let kind = takesTwoWaysParameters ? 1 : 0
		guard cycleFunctions[kind].indices.contains(Int(function)) else { return (cycleFunction: -1, takenLabels: []) }
		return (cycleFunction: cycleFunctions[kind][Int(function)], takenLabels: takenLabels[kind][Int(function)])
	}

	/// The nearest cycle function of each function, by kind: `[0]` of its cycle's parameters, `[1]` of a function built two ways.
	private let cycleFunctions: [[VariantID]]
	/// The labels taken from each function up to its nearest cycle function, by kind as `cycleFunctions`.
	private let takenLabels: [[Set<String>]]
}
