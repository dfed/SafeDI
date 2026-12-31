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
		// A place is told only of a value for which the way round is known.
		declarations = declarationsOnLoops.declarations.filter { $0.loop != nil }
		for (number, declaration) in declarations.enumerated() {
			let label = declaration.property.label
			numberByDeclaration[Declaration(label: label, declaringType: declaration.declaringType)] = number
			let labelNumber = numberByLabel[label] ?? labelsOnLoops.count
			if labelNumber == labelsOnLoops.count {
				numberByLabel[label] = labelNumber
				labelsOnLoops.append(Label(firstDeclaration: number))
			}
			labelsOnLoops[labelNumber].bits[number / 64, default: 0] |= 1 << UInt64(number % 64)
			labelByDeclaration.append(labelNumber)
		}
		if reads == .requiringValue {
			for label in labelsOnLoops.indices {
				let number = Self.numberOfEarlierValue(of: label, besides: declarations.count)
				labelsOnLoops[label].bits[number / 64, default: 0] |= 1 << UInt64(number % 64)
			}
		}
		var levels = [SeamSignature.ScopeEnum]()
		var positionByKey = [SeamSignature.ScopeEnum.Key: Int]()
		for level in scopeEnums where level.key.seamType == seamType && positionByKey[level.key] == nil {
			positionByKey[level.key] = levels.count
			levels.append(level)
		}
		stepsByLevel = Array(repeating: [], count: levels.count)
		changesOfTypes = Array(repeating: Change(), count: levels.count)
		let stepsOfPlainLevels = levels.map { level -> Set<SeamLevelsOfSteps.Step> in
			guard level.key.isSendable, let type = level.key.describedType else { return [] }
			let plainKey = SeamSignature.ScopeEnum.Key(seamType: level.key.seamType, holeType: level.key.holeType, isSendable: false, describedType: type)
			return positionByKey[plainKey].map { Set(levels[$0].cases.compactMap { Self.step(of: $0, from: type) }) } ?? []
		}
		let levelsOnlyDeclared = Self.levelsOnlyDeclared(among: levels, besidePlainOnesWith: stepsOfPlainLevels, positionByKey: positionByKey, work: &work)
		let levelsTakenAlone = Self.levelsTakenAlone(among: levels, positionByKey: positionByKey, for: reads, work: &work)
		let isHandedOnAround = reads == .requiringValue ? Self.levelsHandedOnAround(among: levels, of: seamType, bindingOnLoops: declarationsOnLoops, work: &work) : []
		for (position, level) in levels.enumerated() where !levelsOnlyDeclared[position] {
			let type = level.key.describedType ?? seamType
			let stepsReadFromPlainLevel = levelsTakenAlone[position] ? [] : stepsOfPlainLevels[position]
			changesOfTypes[position] = change(by: handings(ofBinding: declarationsOnLoops.boundByType[type, default: []], handingOn: []))
			if reads == .requiringValue, isHandedOnAround[position] {
				valuesHeldByLevel[position] = labelsOnLoops.indices.reduce(into: [:]) { values, label in
					let number = Self.numberOfEarlierValue(of: label, besides: declarations.count)
					values[number / 64, default: 0] |= 1 << UInt64(number % 64)
				}
				work += labelsOnLoops.count
			}
			for enumCase in level.cases {
				guard let property = enumCase.property, !Self.isReadFromPlainLevel(enumCase, of: type, with: stepsReadFromPlainLevel) else { continue }
				let label = numberByLabel[property.label]
				let change = change(by: handings(ofBinding: [], handingOn: enumCase.values?.fields ?? []))
				switch enumCase.kind {
				case .place:
					stepsByLevel[position].append(Step(target: .place(.init(holeType: level.key.holeType, ownerType: type, property: property)), label: label, changes: [change]))
				case let .nested(held, _, _):
					if let target = positionByKey[held], !levelsOnlyDeclared[target] {
						stepsByLevel[position].append(Step(target: .level(target), label: label, changes: [change]))
					}
				case let .fill(_, innerEnumType, held, _, _):
					guard let target = positionByKey[held], !levelsOnlyDeclared[target], let step = Self.step(of: enumCase, from: type) else { continue }
					for changeOnWays in changesOnWays(toPlacesOf: FillStep(step: step, isThroughLevel: innerEnumType != nil), among: declarationsOnLoops) {
						stepsByLevel[position].append(Step(target: .level(target), label: label, changes: [change, changeOnWays]))
					}
				case .inner:
					// The place of the called library type is told by the levels of that type.
					continue
				}
			}
		}
	}

	/// Whether each of `levels` may be handed on around a loop: one that comes back to its type by a step for which some level of the
	/// type taking it has no case. A function that takes such a level holds the values of the round that opened it. Every other
	/// level is opened in the round that reads it.
	private static func levelsHandedOnAround(among levels: [SeamSignature.ScopeEnum], of seamType: TypeDescription, bindingOnLoops declarationsOnLoops: SeamLoopsThroughFills.DeclarationsOnLoops, work: inout Int) -> [Bool] {
		var stepsByTypeOfPlace = [SeamSignature.HoleType: [TypeDescription: Set<SeamLevelsOfSteps.Step>]]()
		for level in levels {
			let type = level.key.describedType ?? seamType
			let steps = Set(level.cases.compactMap { step(of: $0, from: type)?.inAnyFunction })
			let stepsOfOthers = stepsByTypeOfPlace[level.key.holeType]?[type]
			stepsByTypeOfPlace[level.key.holeType, default: [:]][type] = stepsOfOthers?.intersection(steps) ?? steps
			work += level.cases.count
		}
		return levels.map { level in
			let stepsBuildingAgain = declarationsOnLoops.stepsBuildingAgainByType[level.key.describedType ?? seamType, default: []]
			work += stepsBuildingAgain.count
			let stepsByType = stepsByTypeOfPlace[level.key.holeType, default: [:]]
			return !stepsBuildingAgain.allSatisfy { stepsByType[$0.type]?.contains($0.inAnyFunction) == true }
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
	/// library type. That place’s fill is handed both, or the `Sendable` one alone where that leads on by every step that the fill
	/// takes, so for reads of a required value a level beneath the place counts as taken alone too. Outside such a fill, a type that
	/// builds what fills a place, in no `@Sendable` function of its own, is handed both, since the function that builds it opens the
	/// plain level too.
	private static func levelsTakenAlone(among levels: [SeamSignature.ScopeEnum], positionByKey: [SeamSignature.ScopeEnum.Key: Int], for reads: Reads, work: inout Int) -> [Bool] {
		let isTakenWithPlainLevel = levelsTakenWithPlainOnes(among: levels, positionByKey: positionByKey, work: &work)
		var isTakenAlone = [Bool](repeating: false, count: levels.count)
		var isVisited = isTakenAlone
		var toVisit = [Int]()
		func visitLevels(openedBy level: SeamSignature.ScopeEnum, throughEveryStep: Bool) {
			for enumCase in level.cases {
				let opened: (held: SeamSignature.ScopeEnum.Key, isByFill: Bool)? = switch enumCase.kind {
				case let .nested(held, _, _):
					throughEveryStep || enumCase.property?.propertyType.isSendable == true ? (held, false) : nil
				case let .fill(_, _, held, _, _):
					throughEveryStep && reads == .requiringValue ? (held, true) : nil
				case .place, .inner:
					nil
				}
				guard let opened, opened.held.isSendable, let target = positionByKey[opened.held] else { continue }
				if opened.isByFill || !isTakenWithPlainLevel[target] {
					isTakenAlone[target] = true
				}
				if !isVisited[target] {
					isVisited[target] = true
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

	/// Whether the type of each of `levels` that is `Sendable` holds an open place, or builds what fills one, outside every `@Sendable`
	/// function beneath it. Its function reads the plain level for that.
	private static func levelsTakenWithPlainOnes(among levels: [SeamSignature.ScopeEnum], positionByKey: [SeamSignature.ScopeEnum.Key: Int], work: inout Int) -> [Bool] {
		func positionOfSendableLevel(besides key: SeamSignature.ScopeEnum.Key) -> Int? {
			positionByKey[.init(seamType: key.seamType, holeType: key.holeType, isSendable: true, describedType: key.describedType)]
		}
		var isTakenWithPlainLevel = [Bool](repeating: false, count: levels.count)
		var levelsAbove = [[Int]](repeating: [], count: levels.count)
		var toVisit = [Int]()
		for level in levels {
			work += 1 + level.cases.count
			guard let position = positionOfSendableLevel(besides: level.key) else { continue }
			for enumCase in level.cases where enumCase.property?.propertyType.isSendable == false {
				let readsPlainLevel = switch enumCase.kind {
				case .place:
					true
				case let .fill(innerKey, _, _, _, _):
					!innerKey.isSendable
				case let .nested(held, _, _):
					positionOfSendableLevel(besides: held).map { isTakenWithPlainLevel[$0] } ?? false
				case .inner:
					false
				}
				if readsPlainLevel {
					if !isTakenWithPlainLevel[position] {
						isTakenWithPlainLevel[position] = true
						toVisit.append(position)
					}
				} else if case let .nested(held, _, _) = enumCase.kind, let target = positionOfSendableLevel(besides: held) {
					levelsAbove[target].append(position)
				}
			}
		}
		while let level = toVisit.popLast() {
			for above in levelsAbove[level] where !isTakenWithPlainLevel[above] {
				isTakenWithPlainLevel[above] = true
				toVisit.append(above)
			}
			work += levelsAbove[level].count
		}
		return isTakenWithPlainLevel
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
		guard changesOfTypes.contains(where: \.leavesOutAny) || stepsByLevel.contains(where: { $0.contains { $0.changes.contains(where: \.leavesOutAny) } }) else {
			GenerationWork.record(work, by: .findingValuesLeftOutOfLevels)
			GenerationWork.record(labelsSettled, by: .settlingLabelsOfLevels)
			return
		}
		// The labels that each place is still to be told of.
		var numbersByPlace = [SeamLevelsOfSteps.DeclaredPlace: [Int]]()
		var labelsByPlace = [SeamLevelsOfSteps.DeclaredPlace: Set<String>]()
		for (place, values) in valuesLeftOutByPlace() {
			let numbers = Self.numbers(in: values).filter { $0 < declarations.count }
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
		GenerationWork.record(labelsSettled, by: .settlingLabelsOfLevels)
	}

	/// The numbers whose bits are set in `words`, in rising order.
	private static func numbers(in words: [Int: UInt64]) -> [Int] {
		var numbers = [Int]()
		for (index, word) in words.sorted(by: { $0.key < $1.key }) {
			var bits = word
			while bits != 0 {
				numbers.append(index * 64 + bits.trailingZeroBitCount)
				bits &= bits - 1
			}
		}
		return numbers
	}

	/// The values that some way to each place leaves out, as one bit for each declaration, in those words of 64 that hold any.
	private mutating func valuesLeftOutByPlace() -> [SeamLevelsOfSteps.DeclaredPlace: [Int: UInt64]] {
		let levelsInOrder = levelsFromTheRootDown()
		var turnByLevel = [Int](repeating: 0, count: levelsInOrder.count)
		for (turn, level) in levelsInOrder.enumerated() {
			turnByLevel[level] = turn
		}
		var valuesByLevel = [[Int: UInt64]](repeating: [:], count: stepsByLevel.count)
		var valuesByPlace = [SeamLevelsOfSteps.DeclaredPlace: [Int: UInt64]]()
		var waiting = SeamLoopsThroughFills.PartsWaiting(partCount: levelsInOrder.count)
		for turn in levelsInOrder.indices {
			waiting.insert(turn, handedBy: nil)
		}
		while let turn = waiting.popFirst() {
			let level = levelsInOrder[turn]
			let valuesAbove = valuesByLevel[level].merging(valuesHeldByLevel[level, default: [:]], uniquingKeysWith: |)
			let valuesOfType = apply(changesOfTypes[level], to: valuesAbove)
			work += 1 + stepsByLevel[level].count
			for step in stepsByLevel[level] {
				var values = valuesOfType
				if let label = step.label {
					// The type binds the property that the step builds only once the step is done.
					restore(label, from: valuesAbove, in: &values)
				}
				for change in step.changes {
					values = apply(change, to: values)
				}
				switch step.target {
				case let .place(place):
					valuesByPlace[place, default: [:]].merge(values, uniquingKeysWith: |)
				case let .level(target):
					if values.contains(where: { word, bits in bits & ~valuesByLevel[target][word, default: 0] != 0 }) {
						valuesByLevel[target].merge(values, uniquingKeysWith: |)
						waiting.insert(turnByLevel[target], handedBy: turn)
					}
				}
			}
		}
		return valuesByPlace
	}

	/// What `change` leaves of `values`. Each word of them is held against the labels that the change settles, or against those of
	/// its own values where these are fewer.
	private mutating func apply(_ change: Change, to values: [Int: UInt64]) -> [Int: UInt64] {
		var changed = change.leftOut
		work += changed.count + change.leftToCaller.count
		for label in change.leftToCaller {
			let number = Self.numberOfEarlierValue(of: label, besides: declarations.count)
			if values[number / 64, default: 0] & (1 << UInt64(number % 64)) != 0 {
				let firstDeclaration = labelsOnLoops[label].firstDeclaration
				changed[firstDeclaration / 64, default: 0] |= 1 << UInt64(firstDeclaration % 64)
			}
		}
		for (word, bits) in values {
			var bitsLeft = bits
			if change.settled.count <= bits.nonzeroBitCount {
				for label in change.settled {
					bitsLeft &= ~labelsOnLoops[label].bits[word, default: 0]
				}
				work += 1
				labelsSettled += change.settled.count
			} else {
				for number in Self.numbers(in: [word: bits]) where change.settled.contains(label(ofValue: number)) {
					bitsLeft &= ~(1 << UInt64(number % 64))
				}
				work += 1
				labelsSettled += bits.nonzeroBitCount
			}
			if bitsLeft != 0 {
				changed[word, default: 0] |= bitsLeft
			}
		}
		return changed
	}

	/// Gives the values of `label` in `values` back what they are in `valuesBefore`.
	private mutating func restore(_ label: Int, from valuesBefore: [Int: UInt64], in values: inout [Int: UInt64]) {
		for (word, bits) in values where bits & labelsOnLoops[label].bits[word, default: 0] != 0 {
			let bitsLeft = bits & ~labelsOnLoops[label].bits[word, default: 0]
			values[word] = bitsLeft == 0 ? nil : bitsLeft
		}
		for (word, bits) in valuesBefore {
			let bitsBefore = bits & labelsOnLoops[label].bits[word, default: 0]
			if bitsBefore != 0 {
				values[word, default: 0] |= bitsBefore
			}
		}
		work += values.count + valuesBefore.count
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

	/// What the called library type’s ways to each place that `step` fills change, found once for all levels that have the step.
	private mutating func changesOnWays(toPlacesOf step: FillStep, among declarationsOnLoops: SeamLoopsThroughFills.DeclarationsOnLoops) -> [Change] {
		if let known = changesOnWaysByFillStep[step] {
			return known
		} else {
			var changes = [Change]()
			for place in places(ofFillStep: step.step, among: declarationsOnLoops) {
				changes.append(changeOnWays(to: place, throughLevel: step.isThroughLevel))
			}
			changesOnWaysByFillStep[step] = changes
			return changes
		}
	}

	/// The places of the called library type that `step` fills. A type that opens one kind of place both in a `@Sendable` function and
	/// outside each has a level of its own for either, which leads to the places of that function alone, and to those of a further
	/// library type that the called type hands both kinds of level.
	private func places(ofFillStep step: SeamLevelsOfSteps.Step, among declarationsOnLoops: SeamLoopsThroughFills.DeclarationsOnLoops) -> [SeamSignature.Hole] {
		let places = declarationsOnLoops.placesByFillStep[step.inAnyFunction, default: []]
		let placesOfFunction = places.filter { place in
			place.isOnSendableLevelToo || SeamSignature.ScopeEnum.rootKey(of: place.hole).isSendable == step.fill?.isSendable
		}
		return (placesOfFunction.isEmpty ? places : placesOfFunction).map(\.hole)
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
		for label in labelsLeftToCaller.compactMap({ [numberByLabel] in numberByLabel[$0] }) {
			change.leftToCaller.insert(label)
			change.settled.remove(label)
		}
		for label in labelsKept.compactMap({ [numberByLabel] in numberByLabel[$0] }) {
			change.settled.remove(label)
		}
		labelsSettled += labelsLeftToCaller.count + labelsKept.count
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
			case .receivesPathScopeOnlyIfAvailable, .requiresOtherCarrier, .instantiatorBuildingSite, .boundOutsideSendableFunction, .handedByLevelsAlone:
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
			let isOptionalParameter = field.isSeamParameter && field.property.typeDescription.isOptional
			handsOnOptionalParameter = handsOnOptionalParameter || isOptionalParameter
			handings[field.property.label] = isOptionalParameter && reads == .requiringValue ? .leftToCaller : .handedOn
		}
		return handings
	}

	/// What `handings` change in the values left out so far.
	private mutating func change(by handings: [String: Handing]) -> Change {
		var change = Change()
		labelsSettled += handings.count
		for (label, handing) in handings {
			guard let labelNumber = numberByLabel[label] else { continue }
			switch handing {
			case .handedOn:
				change.settled.insert(labelNumber)
			case let .leftOut(declaringTypes):
				change.settled.insert(labelNumber)
				leaveOut(label, of: declaringTypes, in: &change)
			case .leftToCaller:
				change.leftToCaller.insert(labelNumber)
			}
		}
		return change
	}

	/// Leaves out the values of `label` that `declaringTypes` declare.
	private mutating func leaveOut(_ label: String, of declaringTypes: [TypeDescription], in change: inout Change) {
		for number in declaringTypes.compactMap({ numberByDeclaration[Declaration(label: label, declaringType: $0)] }) {
			change.leaveOut(number)
		}
		work += declaringTypes.count
	}

	/// The number that stands for an earlier round’s value of `label` in a caller’s function. These numbers begin a word of their own
	/// after those of the `declarationCount` declarations, so that each set of values takes as many words for any number of declarations
	/// in one word.
	private static func numberOfEarlierValue(of label: Int, besides declarationCount: Int) -> Int {
		(declarationCount + 63) / 64 * 64 + label
	}

	/// The label of the value that `number` stands for.
	private func label(ofValue number: Int) -> Int {
		number < declarations.count ? labelByDeclaration[number] : number - Self.numberOfEarlierValue(of: 0, besides: declarations.count)
	}

	/// What becomes of the values of a label on a step.
	private enum Handing {
		case handedOn
		/// These types declare it anew, and the step doesn’t hand it on.
		case leftOut([TypeDescription])
		/// The reads that are followed find what the caller’s function for the level above holds: the nearest value, unless that level
		/// was opened in an earlier round.
		case leftToCaller
	}

	private struct Declaration: Hashable {
		let label: String
		let declaringType: TypeDescription
	}

	/// What a type or a step does to the values that the levels before it left out.
	private struct Change {
		/// The labels that it binds or hands on.
		var settled = Set<Int>()
		/// The labels that it leaves to the caller’s function for the level above. A place is told of the first declaration of such a
		/// label where that function holds an earlier round’s value.
		var leftToCaller = Set<Int>()
		/// The values that it binds and doesn’t hand on, as one bit for each declaration, by the word that holds it.
		private(set) var leftOut = [Int: UInt64]()

		var leavesOutAny: Bool {
			!leftOut.isEmpty || !leftToCaller.isEmpty
		}

		mutating func leaveOut(_ number: Int) {
			leftOut[number / 64, default: 0] |= 1 << UInt64(number % 64)
		}
	}

	private struct FillStep: Hashable {
		let step: SeamLevelsOfSteps.Step
		let isThroughLevel: Bool
	}

	/// A label that some loop binds.
	private struct Label {
		let firstDeclaration: Int
		/// The bits of its declarations, by the word that holds them.
		var bits = [Int: UInt64]()
	}

	private struct Step {
		enum Target {
			case level(Int)
			case place(SeamLevelsOfSteps.DeclaredPlace)
		}

		let target: Target
		/// The label of the property that the step builds, where some loop binds it.
		let label: Int?
		/// What the step changes after its type did, one after the other.
		let changes: [Change]
	}

	private let declarations: [SeamLoopsThroughFills.DeclarationsOnLoops.Declaration]
	private let reads: Reads
	/// Whether some step hands on a value that a library type takes only as an optional one. Where none does, what requires a value is
	/// handed the same as every other read.
	private(set) var handsOnOptionalParameter = false
	private var numberByDeclaration = [Declaration: Int]()
	private var labelByDeclaration = [Int]()
	private var numberByLabel = [String: Int]()
	private var labelsOnLoops = [Label]()
	/// What the type of each level binds.
	private var changesOfTypes: [Change]
	private var stepsByLevel: [[Step]]
	/// Of each level that is handed on around a loop, a bit for each label: what the caller’s function for it holds is an earlier value.
	private var valuesHeldByLevel = [Int: [Int: UInt64]]()
	private var changesOnWaysByFillStep = [FillStep: [Change]]()
	private var work = 0
	private var labelsSettled = 0
}
