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
		var sourcesTakingNoValue = [TypeDescription: [TypeDescription]]()
		var targetsTakingNoValue = [TypeDescription: [TypeDescription]]()
		for step in steps {
			targets[step.source, default: []].append(step.target)
			if step.takesNoValue {
				sourcesTakingNoValue[step.target, default: []].append(step.source)
				targetsTakingNoValue[step.source, default: []].append(step.target)
			}
		}
		self.sourcesTakingNoValue = sourcesTakingNoValue
		self.targetsTakingNoValue = targetsTakingNoValue
		loops = OrderedGraph(roots: steps.map(\.source)) { targets[$0, default: []] }
		GenerationWork.record(steps.count, by: .findingTypesWithLevel)
	}

	/// How far a way down from the library was searched for a type that hands on a level of one type.
	struct Search {
		fileprivate var searchedCount = 0
		fileprivate var isFound = false
	}

	/// Whether one of `types`, the start of a way down from the library, hands a level of `type` on. `search` is what a shorter
	/// start of the same way left, so that a way is read once for each `type`.
	///
	/// The types that the first of `types`, which every way starts with, hands a level are found once. Only for another `type`
	/// are those found that hand its level on, once for each `type`, in proportion to the steps between them.
	mutating func isLevel(of type: TypeDescription, handedOnBy types: ArraySlice<TypeDescription?>, continuing search: inout Search) -> Bool {
		guard !search.isFound, search.searchedCount < types.count else { return search.isFound }
		if search.searchedCount == 0, let root = types.first.flatMap(\.self), typesGivenLevel(by: root).contains(type) {
			search = Search(searchedCount: 1, isFound: true)
			return true
		}
		let handing = typesHandingLevel(of: type)
		let position = types.dropFirst(search.searchedCount).firstIndex { $0.map(handing.contains) == true }
		let searchedCount = position.map { $0 + 1 - types.startIndex } ?? types.count
		GenerationWork.record(searchedCount - search.searchedCount, by: .findingTypesWithLevel)
		search = Search(searchedCount: searchedCount, isFound: position != nil)
		return search.isFound
	}

	/// Whether the levels of `type` and `other` lead to each other, so that each round of a loop through both hands on a new one.
	func isOnLoop(_ type: TypeDescription, with other: TypeDescription) -> Bool {
		guard let index = loops.index(of: type), let otherIndex = loops.index(of: other) else { return false }
		return loops.component(of: index) == loops.component(of: otherIndex)
	}

	private mutating func typesGivenLevel(by type: TypeDescription) -> Set<TypeDescription> {
		if let known = typesGivenLevelByType[type] {
			return known
		} else {
			let given = Self.types(reachedFrom: type, along: targetsTakingNoValue)
			typesGivenLevelByType[type] = given
			return given
		}
	}

	private mutating func typesHandingLevel(of type: TypeDescription) -> Set<TypeDescription> {
		if let known = typesHandingLevelByType[type] {
			return known
		} else {
			let handing = Self.types(reachedFrom: type, along: sourcesTakingNoValue)
			typesHandingLevelByType[type] = handing
			return handing
		}
	}

	/// The types that `steps` lead to from `type`, itself included.
	private static func types(reachedFrom type: TypeDescription, along steps: [TypeDescription: [TypeDescription]]) -> Set<TypeDescription> {
		var stepCount = 0
		var reached: Set = [type]
		var toFollow = [type]
		while let source = toFollow.popLast() {
			for target in steps[source, default: []] {
				stepCount += 1
				if reached.insert(target).inserted {
					toFollow.append(target)
				}
			}
		}
		GenerationWork.record(stepCount, by: .findingTypesWithLevel)
		return reached
	}

	private let sourcesTakingNoValue: [TypeDescription: [TypeDescription]]
	private let targetsTakingNoValue: [TypeDescription: [TypeDescription]]
	/// The types, with those that their levels lead to.
	private let loops: OrderedGraph<TypeDescription>
	private var typesGivenLevelByType = [TypeDescription: Set<TypeDescription>]()
	private var typesHandingLevelByType = [TypeDescription: Set<TypeDescription>]()
}
