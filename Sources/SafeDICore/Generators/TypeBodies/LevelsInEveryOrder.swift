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

/// What a library's own level leads to through members that take no values, whatever order the types along the way declare
/// their properties in.
///
/// A member takes a value of a property that is built before its own, so another order can turn a member that takes none into
/// one that does. A level leads on in every order if no property is one that all its members for the way can be built after:
/// there is no order then in which each of them takes a value.
struct LevelsInEveryOrder: Sendable {
	/// The work is the levels that `key` leads to, and the labels that their members take.
	init(from key: SeamSignature.ScopeEnum.Key, of library: TypeBody.Library, typesReadingFromAbove: inout TypesReadingFromAbove) {
		isPlaceLeftNil = library.leavesNilInLaterRounds(at: key.holeType)
		var steps = 0
		defer { GenerationWork.record(steps, by: .findingPlacesAskedForBefore) }
		var reached = [[key]]
		indexByLevels[[key]] = 0
		var next = 0
		while next < reached.count {
			let levels = reached[next]
			var labelsOfEveryStep: Set<String>?
			for enumCase in library.enumsByKey[levels[0]]?.cases ?? [] {
				steps += 1
				let isPlace = if case .place = enumCase.kind {
					true
				} else {
					false
				}
				let levelsReached = isPlace || !enumCase.levelsHeld.isEmpty ? enumCase.levelsHeld + levels.dropFirst() : []
				guard !levelsReached.isEmpty, Set(levelsReached).count == levelsReached.count else { continue }
				let target = indexByLevels[levelsReached] ?? reached.count
				if target == reached.count {
					indexByLevels[levelsReached] = target
					reached.append(levelsReached)
				}
				let labels = Self.labelsTakenInSomeOrder(by: enumCase, of: levels[0], typesReadingFromAbove: &typesReadingFromAbove)
				steps += labels.count
				stepsByTarget[target, default: []].append(Step(source: next, labels: labels))
				if labels.isEmpty {
					targetsTakingNothing[next, default: []].append(target)
				} else {
					labelsOfEveryStep = labelsOfEveryStep?.intersection(labels) ?? labels
				}
			}
			if labelsOfEveryStep?.isEmpty == true {
				isSomeStepReplaceable = true
			}
			next += 1
		}
		var toVisit = [0]
		while let index = toVisit.popLast() {
			guard reachedTakingNothing.insert(index).inserted else { continue }
			toVisit += targetsTakingNothing[index, default: []]
		}
	}

	/// Whether the signature marks a place of the levels' type as `nil` in later rounds of a loop, for the app that fills it.
	let isPlaceLeftNil: Bool

	/// Whether the level leads to `level` through members that take no values in every order. `nil` where no way leads there at
	/// all, also not through members that take some.
	///
	/// One look, but where the members of some level replace each other: then the work is the ways that lead to `level`.
	func leadsInEveryOrder(to level: TypeBody.Level) -> Bool? {
		guard let target = indexByLevels[level.keys] else { return nil }
		guard !reachedTakingNothing.contains(target), isSomeStepReplaceable else { return reachedTakingNothing.contains(target) }
		var steps = 0
		defer { GenerationWork.record(steps, by: .findingPlacesAskedForBefore) }
		var leadingOn: Set = [target]
		var toVisit = [target]
		var labelsOfEveryStep = [Int: Set<String>]()
		while let index = toVisit.popLast() {
			for step in stepsByTarget[index, default: []] where !leadingOn.contains(step.source) {
				steps += 1 + step.labels.count
				let labels = labelsOfEveryStep[step.source]?.intersection(step.labels) ?? step.labels
				labelsOfEveryStep[step.source] = labels
				if labels.isEmpty {
					leadingOn.insert(step.source)
					toVisit.append(step.source)
				}
			}
		}
		return leadingOn.contains(0)
	}

	private struct Step {
		let source: Int
		/// The labels of the values that the member takes in some order.
		let labels: Set<String>
	}

	private var indexByLevels = [[SeamSignature.ScopeEnum.Key]: Int]()
	private var stepsByTarget = [Int: [Step]]()
	private var targetsTakingNothing = [Int: [Int]]()
	private var reachedTakingNothing = Set<Int>()
	/// Whether the members of some level that take values have no label in common, so that each order leaves one that takes none.
	private var isSomeStepReplaceable = false

	/// The labels of the values that the member of `enumCase` takes in some order of its type’s properties: those it takes, and
	/// each property that is built later though it could be built before.
	private static func labelsTakenInSomeOrder(by enumCase: SeamSignature.ScopeEnum.Case, of key: SeamSignature.ScopeEnum.Key, typesReadingFromAbove: inout TypesReadingFromAbove) -> Set<String> {
		guard let values = enumCase.values else { return [] }
		let labels = Set(values.fields.map(\.property.label))
		// An enum read from a file names the case for its property, but where two cases of it share a label.
		let label = enumCase.property?.label ?? enumCase.name
		guard !key.isSendable, values.labelsBoundLater.contains(label), values.labelsBoundLater.count > 1,
		      let labelsAfter = typesReadingFromAbove.labelsBuiltAfter(label, in: key.describedType ?? key.seamType)
		else { return labels }
		return labels.union(values.labelsBoundLater.subtracting(labelsAfter))
	}
}

/// Which types read a label from above, themselves or through what they build. A module's types are read once for all labels.
struct TypesReadingFromAbove: Sendable {
	init(in instantiables: [TypeDescription: Instantiable]) {
		self.instantiables = instantiables
		var steps = 0
		defer { GenerationWork.record(steps, by: .findingPlacesAskedForBefore) }
		for (type, instantiable) in instantiables where type == instantiable.concreteInstantiable {
			for dependency in instantiable.dependencies {
				steps += 1
				switch dependency.source {
				case .received:
					readersByLabel[dependency.property.label, default: []].insert(type)
				case let .aliased(fulfillingProperty, _, _):
					readersByLabel[fulfillingProperty.label, default: []].insert(type)
				case .instantiated:
					if let builtType = instantiables[dependency.asInstantiatedType]?.concreteInstantiable {
						buildersByType[builtType, default: []].insert(type)
					}
				case .forwarded:
					break
				}
			}
		}
	}

	/// The labels of the properties of `type` that can only be built after its property `label`, since what they build reads it
	/// or another of them, `label` among them; `nil` where the module doesn’t see the type’s declaration.
	///
	/// The work is once for each label the types whose trees read it from above.
	mutating func labelsBuiltAfter(_ label: String, in type: TypeDescription) -> Set<String>? {
		guard let dependencies = instantiables[type]?.dependencies else { return nil }
		var labels = Set<String>()
		var toVisit = [label]
		while let label = toVisit.popLast() {
			guard labels.insert(label).inserted else { continue }
			let readers = readers(of: label)
			guard !readers.isEmpty else { continue }
			toVisit += dependencies.filter { dependency in
				dependency.source.isInstantiated && instantiables[dependency.asInstantiatedType].map { readers.contains($0.concreteInstantiable) } == true
			}.map(\.property.label)
		}
		return labels
	}

	/// The types that receive `label`, and those that build one of them and declare no property of that label.
	private mutating func readers(of label: String) -> Set<TypeDescription> {
		guard readersOnAnyWayByLabel[label] == nil else { return readersOnAnyWayByLabel[label, default: []] }
		var readers = Set<TypeDescription>()
		var toVisit = Array(readersByLabel[label, default: []])
		while let type = toVisit.popLast() {
			guard readers.insert(type).inserted else { continue }
			toVisit += buildersByType[type, default: []].filter { builder in
				instantiables[builder]?.dependencies.contains { $0.property.label == label } != true
			}
		}
		GenerationWork.record(readers.count, by: .findingPlacesAskedForBefore)
		readersOnAnyWayByLabel[label] = readers
		return readers
	}

	private let instantiables: [TypeDescription: Instantiable]
	/// The answers of `readers(of:)`.
	private var readersOnAnyWayByLabel = [String: Set<TypeDescription>]()
	/// The types that receive each label.
	private var readersByLabel = [String: Set<TypeDescription>]()
	private var buildersByType = [TypeDescription: Set<TypeDescription>]()
}
