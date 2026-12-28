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

/// Which types of a library can have a level that leads to one kind of place, read off the steps that its levels list
/// (`SeamLevelsOfSteps`). A type only hands on a new level for a step if it has a level to read it from, and it has none where
/// nothing on the way to it handed it one.
///
/// Made once for a library type and a kind of place, from the steps that lead there.
struct SeamTypesWithLevel {
	/// A type whose level leads to that of `target`.
	struct Step {
		let source: TypeDescription
		let target: TypeDescription
		/// Whether the level hands on that of `target` without a value, so that code which has a level of `source` has one of
		/// `target` too, whatever is built between them.
		let takesNoValue: Bool
	}

	init(steps: [Step]) {
		var targets = [TypeDescription: [TypeDescription]]()
		var targetsTakingNoValue = [TypeDescription: [TypeDescription]]()
		for step in steps {
			targets[step.source, default: []].append(step.target)
			if step.takesNoValue {
				targetsTakingNoValue[step.source, default: []].append(step.target)
			}
		}
		self.targetsTakingNoValue = targetsTakingNoValue
		loops = OrderedGraph(roots: steps.map(\.source)) { targets[$0, default: []] }
		GenerationWork.record(steps.count, by: .findingTypesWithLevel)
	}

	/// The types that `type`, the library type, hands a level through steps that take no value, itself included. Found once for
	/// each such `type`, in proportion to the steps between them.
	mutating func typesGivenLevel(by type: TypeDescription) -> Set<TypeDescription> {
		if let known = typesGivenLevelByType[type] {
			return known
		} else {
			var given = Set<TypeDescription>()
			add(typesGivenLevelBy: type, to: &given, leavingOut: [])
			typesGivenLevelByType[type] = given
			return given
		}
	}

	/// Adds `type` and the types that it hands a level through steps that take no value to `given`, but not those of `others`,
	/// which holds each type that one of its own leads to so. Each step is followed once for one `given`.
	func add(typesGivenLevelBy type: TypeDescription, to given: inout Set<TypeDescription>, leavingOut others: Set<TypeDescription>) {
		guard !others.contains(type), given.insert(type).inserted else { return }
		var stepCount = 0
		var toFollow = [type]
		while let source = toFollow.popLast() {
			for target in targetsTakingNoValue[source, default: []] {
				stepCount += 1
				if !others.contains(target), given.insert(target).inserted {
					toFollow.append(target)
				}
			}
		}
		GenerationWork.record(stepCount, by: .findingTypesWithLevel)
	}

	/// Whether the levels of `type` and `other` lead to each other, so that each round of a loop through both hands on a new one.
	func isOnLoop(_ type: TypeDescription, with other: TypeDescription) -> Bool {
		guard let index = loops.index(of: type), let otherIndex = loops.index(of: other) else { return false }
		return loops.component(of: index) == loops.component(of: otherIndex)
	}

	private let targetsTakingNoValue: [TypeDescription: [TypeDescription]]
	/// The types, with those that their levels lead to.
	private let loops: OrderedGraph<TypeDescription>
	private var typesGivenLevelByType = [TypeDescription: Set<TypeDescription>]()
}
