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

/// The values of a library's loops that the levels of some round leave out. A type that binds a value hands it on in the level that
/// it opens for the next step, but some levels don't take it: a `Sendable` one takes few values, and one that leads to a place on
/// several ways takes what each of them binds. What fills a place beneath would then get the value of an earlier round, or of the
/// app, where one module's code hands it the nearest one. So the place is told, and a fill that reads the value is an error.
///
/// Each value is followed from the type that binds it through the levels opened beneath it, until one of them hands it on or a
/// nearer type binds its label anew. A step without a level of its own hands on an earlier round's, which `SeamLoopsThroughFills`
/// tells of.
struct SeamValuesLeftOutOfLevels {
	/// Which reads of a value are followed. A library type that takes an optional value itself hands it to what fills its places,
	/// but what requires the value reads its caller’s own instead.
	enum Reads: CaseIterable {
		case all
		case requiringValue
	}

	/// - Parameters:
	///   - scopeEnums: The enums of the builders that the seam takes, its called library types' among them.
	///   - declarationsOnLoops: What the seam's loops bind.
	init(scopeEnums: [SeamSignature.ScopeEnum], of seamType: TypeDescription, bindingOnLoops declarationsOnLoops: SeamLoopsThroughFills.DeclarationsOnLoops, for reads: Reads) {
		self.reads = reads
		declarations = declarationsOnLoops.declarations
		wordCount = (declarations.count + 63) / 64
		for (number, declaration) in declarations.enumerated() {
			numberByDeclaration[Declaration(label: declaration.property.label, declaringType: declaration.declaringType)] = number
			bitsByLabel[declaration.property.label, default: [:]][number / 64, default: 0] |= 1 << UInt64(number % 64)
		}
		var levels = [SeamSignature.ScopeEnum]()
		var positionByKey = [SeamSignature.ScopeEnum.Key: Int]()
		for level in scopeEnums where level.key.seamType == seamType && positionByKey[level.key] == nil {
			positionByKey[level.key] = levels.count
			levels.append(level)
		}
		stepsByLevel = Array(repeating: [], count: levels.count)
		let stepsOfPlainLevels = levels.map { level -> Set<SeamLevelsOfSteps.Step> in
			guard level.key.isSendable, let type = level.key.describedType else { return [] }
			let plainKey = SeamSignature.ScopeEnum.Key(seamType: level.key.seamType, holeType: level.key.holeType, isSendable: false, describedType: type)
			return positionByKey[plainKey].map { Set(levels[$0].cases.compactMap { Self.step(of: $0, from: type) }) } ?? []
		}
		let levelsOnlyDeclared = Self.levelsOnlyDeclared(among: levels, besidePlainOnesWith: stepsOfPlainLevels, positionByKey: positionByKey, work: &work)
		let levelsTakenAlone = Self.levelsTakenAlone(among: levels, positionByKey: positionByKey, work: &work)
		for (position, level) in levels.enumerated() where !levelsOnlyDeclared[position] {
			let type = level.key.describedType ?? seamType
			let stepsReadFromPlainLevel = levelsTakenAlone[position] ? [] : stepsOfPlainLevels[position]
			// What each step binds, but for the property that it hands to the next level.
			let changeOfType = change(by: handings(ofBinding: declarationsOnLoops.boundByType[type, default: []], handingOn: []))
			for enumCase in level.cases {
				guard let property = enumCase.property, !Self.isReadFromPlainLevel(enumCase, of: type, with: stepsReadFromPlainLevel) else { continue }
				let change = changeOfStep(handingOn: enumCase.values?.fields ?? [], from: changeOfType, builtAs: property.label)
				switch enumCase.kind {
				case .place:
					stepsByLevel[position].append(Step(target: .place(.init(holeType: level.key.holeType, ownerType: type, property: property)), change: change))
				case let .nested(held, _, _):
					if let target = positionByKey[held], !levelsOnlyDeclared[target] {
						stepsByLevel[position].append(Step(target: .level(target), change: change))
					}
				case let .fill(_, innerEnumType, held, _, _):
					guard let target = positionByKey[held], !levelsOnlyDeclared[target], let step = Self.step(of: enumCase, from: type) else { continue }
					for place in declarationsOnLoops.placesByFillStep[step.inAnyFunction, default: []] {
						stepsByLevel[position].append(Step(target: .level(target), change: change.followed(by: changeOnWays(to: place, throughLevel: innerEnumType != nil))))
					}
				case .inner:
					// The place of the called library type is told by the levels of that type.
					continue
				}
			}
		}
	}

	/// Whether a function that takes both levels of `type` reads `enumCase` of the `Sendable` one from the plain one, which has the
	/// same step and holds more. The `Sendable` one is read for what a `@Sendable` function builds, and for a step to another such
	/// level.
	/// - Parameter steps: What the plain level of `type` has cases for, or nothing where no such level is taken beside.
	private static func isReadFromPlainLevel(_ enumCase: SeamSignature.ScopeEnum.Case, of type: TypeDescription, with steps: Set<SeamLevelsOfSteps.Step>) -> Bool {
		let leadsToSendableLevel = switch enumCase.kind {
		case let .nested(held, _, _), let .fill(_, _, held, _, _):
			held.isSendable
		case .place, .inner:
			false
		}
		return !leadsToSendableLevel && enumCase.property?.propertyType.isSendable == false && step(of: enumCase, from: type).map(steps.contains) == true
	}

	/// Whether each of `levels` is a `Sendable` one that some function takes without the plain level beside it. A `@Sendable`
	/// function captures no plain level, so what it builds is handed the `Sendable` one alone, down to the next place of a called
	/// library type, whose fill is handed both.
	private static func levelsTakenAlone(among levels: [SeamSignature.ScopeEnum], positionByKey: [SeamSignature.ScopeEnum.Key: Int], work: inout Int) -> [Bool] {
		var isTakenAlone = [Bool](repeating: false, count: levels.count)
		var toVisit = [Int]()
		func visitLevels(openedBy level: SeamSignature.ScopeEnum, throughEveryStep: Bool) {
			for enumCase in level.cases {
				guard case let .nested(held, _, _) = enumCase.kind, held.isSendable, throughEveryStep || enumCase.property?.propertyType.isSendable == true else { continue }
				if let target = positionByKey[held], !isTakenAlone[target] {
					isTakenAlone[target] = true
					toVisit.append(target)
				}
			}
			work += level.cases.count
		}
		for level in levels where level.key.isSendable {
			visitLevels(openedBy: level, throughEveryStep: false)
		}
		while let position = toVisit.popLast() {
			visitLevels(openedBy: levels[position], throughEveryStep: true)
		}
		return isTakenAlone
	}

	/// Whether each of `levels` is a `Sendable` one that no function takes. A type’s function takes the plain level alone unless
	/// something beneath it is built in a `@Sendable` function that the plain levels have no case for, but the library declares both.
	private static func levelsOnlyDeclared(among levels: [SeamSignature.ScopeEnum], besidePlainOnesWith stepsOfPlainLevels: [Set<SeamLevelsOfSteps.Step>], positionByKey: [SeamSignature.ScopeEnum.Key: Int], work: inout Int) -> [Bool] {
		var isOnlyDeclared = [Bool](repeating: false, count: levels.count)
		// The `Sendable` levels that lead to each, and those that a `@Sendable` function captures.
		var levelsAbove = [[Int]](repeating: [], count: levels.count)
		var toVisit = [Int]()
		for (position, level) in levels.enumerated() where level.key.isSendable {
			guard let type = level.key.describedType else { continue }
			let stepsOfPlainLevel = stepsOfPlainLevels[position]
			work += 1 + level.cases.count + stepsOfPlainLevel.count
			if level.cases.compactMap({ step(of: $0, from: type) }).contains(where: { $0.property.propertyType.isSendable || !stepsOfPlainLevel.contains($0) }) {
				toVisit.append(position)
			} else {
				isOnlyDeclared[position] = true
			}
			for enumCase in level.cases {
				switch enumCase.kind {
				case let .nested(held, _, _), let .fill(_, _, held, _, _):
					if held.isSendable, let target = positionByKey[held] {
						levelsAbove[target].append(position)
					}
				case .place, .inner:
					continue
				}
			}
		}
		while let level = toVisit.popLast() {
			for above in levelsAbove[level] where isOnlyDeclared[above] {
				isOnlyDeclared[above] = false
				toVisit.append(above)
			}
			work += levelsAbove[level].count
		}
		return isOnlyDeclared
	}

	/// The step that `enumCase` stands for, whichever level it leads to.
	private static func step(of enumCase: SeamSignature.ScopeEnum.Case, from type: TypeDescription) -> SeamLevelsOfSteps.Step? {
		enumCase.property.map { property in
			let fill: SeamLevelsOfSteps.Fill? = switch enumCase.kind {
			case let .fill(innerKey, _, held, _, _):
				.init(calledType: innerKey.seamType, holeType: innerKey.holeType, isSendable: innerKey.isSendable, filledType: held.describedType ?? held.seamType)
			case .place, .nested, .inner:
				nil
			}
			return .init(type: type, property: property, fill: fill)
		}
	}

	/// Tells each of `holes`, a type’s own places, of the values that some round leaves out, but not of a label that the place is
	/// told of already on some way.
	mutating func tell(_ holes: inout [SeamSignature.Hole]) {
		guard stepsByLevel.contains(where: { $0.contains(where: \.change.leavesOutAny) }) else {
			GenerationWork.record(work, by: .findingValuesLeftOutOfLevels)
			return
		}
		// The labels that each place is still to be told of.
		var numbersByPlace = [SeamLevelsOfSteps.DeclaredPlace: [Int]]()
		var labelsByPlace = [SeamLevelsOfSteps.DeclaredPlace: Set<String>]()
		for (place, values) in valuesLeftOutByPlace() {
			let numbers = Self.numbers(in: values).filter { declarations[$0].loop != nil }
			work += values.count + numbers.count
			numbersByPlace[place] = numbers
			labelsByPlace[place] = Set(numbers.map { declarations[$0].property.label })
		}
		// One type fills the place on every way, so a way that is told of a label speaks for the others. A place in a large type lacks
		// many values that no loop binds, so those are read only where a loop’s own errors leave a label.
		for hole in holes where hole.innerSeamType == nil {
			guard labelsByPlace[.init(hole)]?.isEmpty == false else { continue }
			var labels = [hole.property.label] + hole.cycleReentryDeclarations.map(\.property.label) + hole.reenteringCallDeclarations.map(\.property.label)
			labels += hole.factsOfOtherWays.flatMap { $0.cycleReentryDeclarations.map(\.property.label) + $0.reenteringCallDeclarations.map(\.property.label) }
			labelsByPlace[.init(hole)]?.subtract(labels)
			work += labels.count
		}
		for hole in holes where hole.innerSeamType == nil {
			guard labelsByPlace[.init(hole)]?.isEmpty == false else { continue }
			let labels = hole.uncarriedDeclarationsOfEveryWay.map(\.property.label)
			labelsByPlace[.init(hole)]?.subtract(labels)
			work += labels.count
		}
		for position in holes.indices where holes[position].innerSeamType == nil {
			let place = SeamLevelsOfSteps.DeclaredPlace(holes[position])
			guard var labels = labelsByPlace[place], !labels.isEmpty, let numbers = numbersByPlace[place] else { continue }
			work += numbers.count
			holes[position].cycleReentryDeclarations += numbers.compactMap { number in
				guard let loop = declarations[number].loop, labels.remove(declarations[number].property.label) != nil else { return nil }
				return SeamSignature.Hole.CycleReentryDeclaration(
					property: declarations[number].property,
					declaringType: declarations[number].declaringType,
					declarationLocation: declarations[number].declarationLocation,
					parameterTakingType: nil,
					closedOnProperty: loop.closedOnProperty,
					closedOnBuiltType: loop.closedOnBuiltType,
					closedOnDeclaringType: loop.closedOnDeclaringType,
					reenteringType: loop.reenteringType,
					placeIsInFurtherSendableFunction: true,
					isHandedToOptionalReads: reads == .requiringValue,
				)
			}
		}
		GenerationWork.record(work, by: .findingValuesLeftOutOfLevels)
	}

	/// The numbers whose bits are set in `words`, in rising order.
	private static func numbers(in words: [UInt64]) -> [Int] {
		var numbers = [Int]()
		for (index, word) in words.enumerated() {
			var bits = word
			while bits != 0 {
				numbers.append(index * 64 + bits.trailingZeroBitCount)
				bits &= bits - 1
			}
		}
		return numbers
	}

	/// The values that some way to each place leaves out, as one bit for each declaration. Joining two sets takes one step for each
	/// 64 declarations.
	private mutating func valuesLeftOutByPlace() -> [SeamLevelsOfSteps.DeclaredPlace: [UInt64]] {
		let levelsInOrder = levelsFromTheRootDown()
		var turnByLevel = [Int](repeating: 0, count: levelsInOrder.count)
		for (turn, level) in levelsInOrder.enumerated() {
			turnByLevel[level] = turn
		}
		var valuesByLevel = [[UInt64]](repeating: [UInt64](repeating: 0, count: wordCount), count: stepsByLevel.count)
		var valuesByPlace = [SeamLevelsOfSteps.DeclaredPlace: [UInt64]]()
		var waiting = SeamLoopsThroughFills.PartsWaiting(partCount: levelsInOrder.count)
		for turn in levelsInOrder.indices {
			waiting.insert(turn, handedBy: nil)
		}
		while let turn = waiting.popFirst() {
			let level = levelsInOrder[turn]
			for step in stepsByLevel[level] {
				work += wordCount
				let values = step.change.applied(to: valuesByLevel[level])
				switch step.target {
				case let .place(place):
					valuesByPlace[place] = valuesByPlace[place].map { zip($0, values).map(|) } ?? values
				case let .level(target):
					if zip(values, valuesByLevel[target]).contains(where: { $0 & ~$1 != 0 }) {
						valuesByLevel[target] = zip(values, valuesByLevel[target]).map(|)
						waiting.insert(turnByLevel[target], handedBy: turn)
					}
				}
			}
		}
		return valuesByPlace
	}

	/// The levels, each before those that it leads to, but for the step that closes a loop.
	private func levelsFromTheRootDown() -> [Int] {
		var order = [Int]()
		var isEntered = [Bool](repeating: false, count: stepsByLevel.count)
		for start in stepsByLevel.indices where !isEntered[start] {
			isEntered[start] = true
			var way = [(level: start, next: 0)]
			while let (level, next) = way.last {
				if next < stepsByLevel[level].count {
					way[way.count - 1].next += 1
					if case let .level(target) = stepsByLevel[level][next].target, !isEntered[target] {
						isEntered[target] = true
						way.append((target, 0))
					}
				} else {
					order.append(level)
					way.removeLast()
				}
			}
		}
		return order.reversed()
	}

	/// What the called library type’s ways to `place` change in the values left out so far. A label that some way neither binds nor
	/// hands on keeps the value left out before it. Without a level of the called type (`throughLevel`), nothing that it hands its
	/// place reaches the fill’s.
	private mutating func changeOnWays(to place: SeamSignature.Hole, throughLevel: Bool) -> Change {
		var change = change(by: handings(ofWay: place.fields, notHandedOn(place.uncarriedDeclarations, to: place, with: place.fields), place.cycleReentryDeclarations, throughLevel: throughLevel))
		// Each further way is told for one label alone, wherever it differs.
		var labelsKept = Set<String>()
		var labelsLeftToCaller = Set<String>()
		for facts in place.factsOfOtherWays {
			switch handings(ofWay: facts.fields, notHandedOn(facts.uncarriedDeclarations, to: place, with: facts.fields), facts.cycleReentryDeclarations, throughLevel: throughLevel)[facts.label] {
			case .handedOn?:
				continue
			case let .leftOut(declaringTypes)?:
				leaveOut(facts.label, of: declaringTypes, in: &change)
			case .leftToCaller?:
				labelsLeftToCaller.insert(facts.label)
			case nil:
				labelsKept.insert(facts.label)
			}
		}
		for (word, bits) in labelsLeftToCaller.lazy.flatMap({ [bitsByLabel] in bitsByLabel[$0, default: [:]] }) {
			change.leftOut[word] |= bits
			work += 1
		}
		for (word, bits) in labelsKept.lazy.flatMap({ [bitsByLabel] in bitsByLabel[$0, default: [:]] }) {
			change.settled[word] &= ~bits
			work += 1
		}
		return change
	}

	/// Those of `declarations` that `place`, with `fields` of its own, misses. What a library type between binds for its call of the
	/// type that has the place reaches the place as that type’s own value, where it takes one. What can only be built after the
	/// place exists nowhere yet, in one module’s code neither.
	private func notHandedOn(_ declarations: [SeamSignature.Hole.UncarriedDeclaration], to place: SeamSignature.Hole, with fields: [SeamSignature.Hole.Field]) -> [SeamSignature.Hole.UncarriedDeclaration] {
		let labelsOfFields = Set(fields.map(\.property.label))
		return declarations.filter { declaration in
			switch declaration.reason {
			case let .boundByPassingUpSeam(_, _, presented):
				!labelsOfFields.contains(declaration.property.label) || !presented.isPresentation(of: place)
			case .other:
				declaration.builtAfter == nil
			case .receivesPathScopeOnlyIfAvailable, .requiresOtherCarrier, .instantiatorBuildingSite, .boundOutsideSendableFunction:
				true
			}
		}
	}

	private mutating func handings(ofWay fields: [SeamSignature.Hole.Field], _ uncarriedDeclarations: [SeamSignature.Hole.UncarriedDeclaration], _ cycleReentryDeclarations: [SeamSignature.Hole.CycleReentryDeclaration], throughLevel: Bool) -> [String: Handing] {
		let leftOut = uncarriedDeclarations.map { (label: $0.property.label, declaringType: $0.declaringType) } + cycleReentryDeclarations.map { (label: $0.property.label, declaringType: $0.declaringType) }
		return handings(
			ofBinding: fields.filter { !$0.isSeamParameter }.map { ($0.property.label, $0.declaringType) } + leftOut,
			handingOn: throughLevel ? fields : [],
			without: Set(leftOut.map(\.label)),
		)
	}

	/// What becomes of each label that is bound in `bound` or handed on in `fields`, where none of `labelsLeftOut` is handed on.
	private mutating func handings(ofBinding bound: [(label: String, declaringType: TypeDescription)], handingOn fields: [SeamSignature.Hole.Field], without labelsLeftOut: Set<String> = []) -> [String: Handing] {
		work += bound.count + fields.count
		var handings = Dictionary(grouping: bound, by: \.label).mapValues { Handing.leftOut($0.map(\.declaringType)) }
		for field in fields where !labelsLeftOut.contains(field.property.label) {
			let isLeftToCaller = reads == .requiringValue && field.isSeamParameter && field.property.typeDescription.isOptional
			handings[field.property.label] = isLeftToCaller ? .leftToCaller : .handedOn
		}
		return handings
	}

	/// What a step that hands `fields` on changes, where its type changes `changeOfType` and the step builds the value of `label`.
	private mutating func changeOfStep(handingOn fields: [SeamSignature.Hole.Field], from changeOfType: Change, builtAs label: String) -> Change {
		var change = changeOfType
		for (word, bits) in bitsByLabel[label, default: [:]] {
			change.settled[word] &= ~bits
			change.leftOut[word] &= ~bits
		}
		let changeOfFields = self.change(by: handings(ofBinding: [], handingOn: fields))
		change.leftOut = changeOfFields.applied(to: change.leftOut)
		change.settled = zip(change.settled, changeOfFields.settled).map(|)
		return change
	}

	/// What `handings` change in the values left out so far.
	private mutating func change(by handings: [String: Handing]) -> Change {
		var change = Change(settled: [UInt64](repeating: 0, count: wordCount), leftOut: [UInt64](repeating: 0, count: wordCount))
		work += wordCount
		for (label, handing) in handings {
			let bitsByWord = bitsByLabel[label, default: [:]]
			work += bitsByWord.count
			for (word, bits) in bitsByWord {
				change.settled[word] |= bits
			}
			switch handing {
			case .handedOn:
				break
			case let .leftOut(declaringTypes):
				leaveOut(label, of: declaringTypes, in: &change)
			case .leftToCaller:
				for (word, bits) in bitsByWord {
					change.leftOut[word] |= bits
				}
			}
		}
		return change
	}

	/// Leaves out the values of `label` that `declaringTypes` declare.
	private mutating func leaveOut(_ label: String, of declaringTypes: [TypeDescription], in change: inout Change) {
		for number in declaringTypes.compactMap({ numberByDeclaration[Declaration(label: label, declaringType: $0)] }) {
			change.leftOut[number / 64] |= 1 << UInt64(number % 64)
		}
		work += declaringTypes.count
	}

	/// What becomes of the values of a label on a step.
	private enum Handing {
		case handedOn
		/// These types declare it anew, and the step doesn’t hand it on.
		case leftOut([TypeDescription])
		/// Whatever a round has made by then, the reads that are followed find what the caller has.
		case leftToCaller
	}

	private struct Declaration: Hashable {
		let label: String
		let declaringType: TypeDescription
	}

	/// What a step does to the values that the levels before it left out.
	private struct Change {
		/// The declarations whose label the step binds or hands on, as one bit for each.
		var settled: [UInt64]
		/// Those of `settled` that the step binds and doesn’t hand on.
		var leftOut: [UInt64]

		var leavesOutAny: Bool {
			leftOut.contains { $0 != 0 }
		}

		func applied(to values: [UInt64]) -> [UInt64] {
			values.indices.map { values[$0] & ~settled[$0] | leftOut[$0] }
		}

		func followed(by next: Change) -> Change {
			var change = next
			change.leftOut = next.applied(to: leftOut)
			change.settled = zip(settled, next.settled).map(|)
			return change
		}
	}

	private struct Step {
		enum Target {
			case level(Int)
			case place(SeamLevelsOfSteps.DeclaredPlace)
		}

		let target: Target
		let change: Change
	}

	private let declarations: [SeamLoopsThroughFills.DeclarationsOnLoops.Declaration]
	private let reads: Reads
	private let wordCount: Int
	private var numberByDeclaration = [Declaration: Int]()
	/// The bits of each label’s declarations, by the word that holds them.
	private var bitsByLabel = [String: [Int: UInt64]]()
	private var stepsByLevel: [[Step]]
	private var work = 0
}
