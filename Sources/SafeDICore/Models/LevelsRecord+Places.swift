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

// The places a module that calls a library fills, read from what the library's file says of its builders.

extension LevelsRecord {
	/// The places the builders reach, and the levels, as a call of the library reads them.
	///
	/// A place is listed once for each root level of its library, plain or `@Sendable`, that leads to it: with the values the
	/// members on the shortest way hand on, and beside them what other ways hand under a label (`Hole.factsOfOtherWays`). The
	/// places are in the order of their distance from the builders, equally near ones in the order of the members that lead there.
	///
	/// Work: each level's members once for each time what reaches the level changes, which each label a level is handed does
	/// at most once for each form of it, with the labels the member itself says and those in which two ways differ; and for each
	/// place the labels it is handed and the way there.
	func placesHandedToCallers() -> (holes: [SeamSignature.Hole], scopeEnums: [SeamSignature.ScopeEnum]) {
		var reader = LevelsRecordReader(self)
		let holes = reader.holes()
		return (holes, reader.scopeEnums(holding: holes))
	}

	/// Reads the ways to a record's places again after each change of what its places list. What the levels hand on to the places
	/// doesn't depend on those lists, so it's worked out once for all readings.
	///
	/// Held for as long as one mock's plan is read back.
	struct WaysReader {
		init(_ record: LevelsRecord) {
			reader = LevelsRecordReader(record)
		}

		/// The places of `placesHandedToCallers()`, or those of them that `places` holds.
		mutating func ways(to places: Set<BuiltPlace>?) -> [SeamSignature.Hole] {
			reader.holes(of: places)
		}

		/// `labels` without those that the levels on the ways to the place and the record's own place say are out of its reach.
		mutating func labelsNotSaid(of labels: [BuiltPlace: LabelsOutOfReach]) -> [BuiltPlace: LabelsOutOfReach] {
			reader.labelsNotSaid(of: labels)
		}

		/// Those of `types`, the types on the way that a mock's plan tells of first, that the shortest way to `place` doesn't go
		/// through, and that declare what a module which goes by that way alone would not find withheld there. `declarations` are
		/// those of labels that several types declare that the plan says the place is not handed.
		mutating func typesOffShortestWay(to place: BuiltPlace, declaring declarations: DeclarationsOfSharedLabels, amongTypesOnWay types: [TypeDescription]) -> [TypeDescription] {
			reader.typesOffShortestWay(to: place, declaring: declarations, amongTypesOnWay: types)
		}

		/// Reads `record` from now on, which differs from the one read until now only in what its places list.
		mutating func read(_ record: LevelsRecord) {
			reader.record = record
		}

		private var reader: LevelsRecordReader
	}

	/// A place, by its case (`SeamSignature.Hole.fillCaseKey`), as the ways of the plain or of the `@Sendable` builder lead to it.
	struct BuiltPlace: Hashable {
		let caseKey: String
		let isSendable: Bool
	}

	/// Declarations that a place isn't handed, each of a label that several types declare, as indices of the record's
	/// `declarationsNotHanded`.
	struct DeclarationsOfSharedLabels {
		/// - Parameter labelNumberByIndex: A number for the label of each of the record's `declarationsNotHanded`.
		init(labelNumberByIndex: [Int]) {
			self.labelNumberByIndex = labelNumberByIndex
		}

		let labelNumberByIndex: [Int]
		private(set) var indices = Set<Int>()
		private(set) var indicesByLabelNumber = [Int: [Int]]()

		mutating func insert(_ index: Int) {
			indices.insert(index)
			indicesByLabelNumber[labelNumberByIndex[index], default: []].append(index)
		}

		/// Whether any of the declarations has the label of the one at `index`.
		func bindsLabel(ofDeclarationAt index: Int) -> Bool {
			indicesByLabelNumber[labelNumberByIndex[index]] != nil
		}
	}

	/// The labels a place's ways declare that a fill of it cannot read: those no way hands on, and those of which a way hands
	/// another value than one module's.
	struct LabelsOutOfReach {
		var withheld: Set<String>
		/// Those of `withheld` under which the place itself carries no value on a way that withholds them, by the root level of
		/// the builder that builds the place on that way.
		let withheldWithoutField: [SeamSignature.ScopeEnum.Key: Set<String>]
		var replaced: Set<String>
		/// Those that the place lists as bound above, which a reader withholds as those of `withheld`.
		let boundAbove: Set<String>
		/// See `LevelsRecord.Place.NotHanded.wrappersHiddenByFields`.
		let wrappersHiddenByFields: Set<Property>

		var count: Int {
			withheld.count + replaced.count + wrappersHiddenByFields.count
		}
	}
}

/// Reads the places a record's levels lead to (`LevelsRecord.placesHandedToCallers()`).
private struct LevelsRecordReader {
	init(_ record: LevelsRecord) {
		self.record = record
		var indexByKey = [SeamSignature.ScopeEnum.Key: Int]()
		for (index, level) in record.levels.enumerated() where indexByKey[level.key] == nil {
			indexByKey[level.key] = index
		}
		self.indexByKey = indexByKey
		uncarriedDeclarations = record.declarationsNotHanded.map { SeamSignature.Hole.UncarriedDeclaration($0, isBoundFromCallersArgument: false) }
		declarationsByLabel = Dictionary(grouping: record.declarationsNotHanded.indices) { record.declarationsNotHanded[$0].property.label }
		labelByDeclaration = record.declarationsNotHanded.map(\.property.label)
		var declarationsOfSharedLabelsByType = [TypeDescription: [Int]]()
		// In the record's order, not the dictionary's: a reading that stops at the first that tells then counts alike in every run.
		for (index, declaration) in record.declarationsNotHanded.enumerated() where (declarationsByLabel[declaration.property.label]?.count ?? 0) > 1 {
			declarationsOfSharedLabelsByType[declaration.declaringType, default: []].append(index)
		}
		self.declarationsOfSharedLabelsByType = declarationsOfSharedLabelsByType
		levelTypesByType = Dictionary(grouping: record.levels.map { SeamSignature.Hole.PathType(type: $0.describedType, moduleName: $0.moduleName) }.uniqued(), by: \.type)
		labelsWithheldByLevel = record.levels.map { Set($0.labelsWithheld) }
		var labels = [String]()
		var numberByLabel = [String: Int]()
		func number(_ label: String) {
			if numberByLabel[label] == nil {
				numberByLabel[label] = labels.count
				labels.append(label)
			}
		}
		for level in record.levels {
			level.labelsWithheld.forEach(number)
			for member in level.members {
				member.values?.labelsBoundLater.forEach(number)
				member.values?.fields.forEach { number($0.property.label) }
			}
		}
		self.labels = labels
		self.numberByLabel = numberByLabel
		func formsHiding(_ hidden: Set<String>) -> FormsByLabel {
			GenerationWork.record(hidden.count, by: .readingLevelsRecords)
			return FormsByLabel(hidden.compactMap { label in numberByLabel[label].map { ($0, .hidden) } }, labelCount: labels.count)
		}
		formsWithheldByLevel = labelsWithheldByLevel.map(formsHiding)
		var memberCount = 0
		firstMemberNumberByLevel = record.levels.map { level in
			defer { memberCount += level.members.count }
			return memberCount
		}
		formsByMember = Array(repeating: nil, count: memberCount)
		filledPlaces = Array(repeating: nil, count: memberCount)
	}

	/// The holes of the places the builders reach.
	mutating func holes(of places: Set<LevelsRecord.BuiltPlace>? = nil) -> [SeamSignature.Hole] {
		let reached = reachedFromBuilders()
		let waysToLevels = waysToLevels(of: reached)
		var holes = [SeamSignature.Hole]()
		for index in reached.levels.indices {
			let wayToLevel = waysToLevels[index]
			let level = record.levels[reached.levels[index].opening.level]
			let formsInLevel = withholding(labelsOfLevelAt: reached.levels[index].opening.level, from: reached.levels[index].forms)
			// A called library's own builder may be `@Sendable` beneath a plain one of the record's, whose place it is all the same.
			let isSendable = record.builders[reached.levels[index].opening.builder].enumKey.isSendable
			for (position, member) in level.members.enumerated() {
				if case let .place(place?) = member.kind, places?.contains(LevelsRecord.BuiltPlace(caseKey: level.fillCaseKey(of: member), isSendable: isSendable)) != false {
					holes.append(hole(of: place, at: position, ofLevelAt: index, reachedBy: wayToLevel, handing: formsInLevel, in: reached))
				}
			}
		}
		return holes
	}

	/// See `LevelsRecord.WaysReader.typesOffShortestWay(to:declaring:amongTypesOnWay:)`.
	mutating func typesOffShortestWay(to place: LevelsRecord.BuiltPlace, declaring declarations: LevelsRecord.DeclarationsOfSharedLabels, amongTypesOnWay types: [TypeDescription]) -> [TypeDescription] {
		let reached = reachedFromBuilders()
		guard let (index, position) = firstPlaces(in: reached)[place], case let .place(ofRecord?) = record.levels[reached.levels[index].opening.level].members[position].kind else { return [] }
		let typesOnWayToLevel = typesOnWaysToLevels(of: reached)[index]
		// `types` were counted where the plan's way was read, and one look tells whether each is on the shortest way too.
		let typesOffWay = Set(types.lazy.filter { !typesOnWayToLevel.contains($0) && $0 != ofRecord.ownerType })
		guard !typesOffWay.isEmpty else { return [] }
		let fields = fieldsOnShortestWay(toMember: position, ofLevelAt: index, in: reached)
		fieldsReadOfPlace[index, default: [:]][position] = fields
		// Whether a type on the shortest way declares a label too, in a value that the place isn't handed: one look at the
		// declarations of it that the plan names, and none for a label asked of again.
		var isToldOnWayByLabelNumber = [Int: Bool]()
		func isToldOnWay(_ labelNumber: Int) -> Bool {
			if let isTold = isToldOnWayByLabelNumber[labelNumber] {
				return isTold
			} else {
				let isTold = GenerationWork.taking(declarations.indicesByLabelNumber[labelNumber] ?? [], by: .readingLevelsRecords).contains { index in
					let declaration = record.declarationsNotHanded[index]
					return (typesOnWayToLevel.contains(declaration.declaringType) || declaration.declaringType == ofRecord.ownerType)
						&& !fields.contains { $0.property == declaration.property && $0.declaringType == declaration.declaringType }
				}
				isToldOnWayByLabelNumber[labelNumber] = isTold
				return isTold
			}
		}
		return typesOffWay.filter { type in
			(declarationsOfSharedLabelsByType[type] ?? []).contains { index in
				GenerationWork.record(1, by: .readingLevelsRecords)
				return declarations.indices.contains(index) && isToldOnWay(declarations.labelNumberByIndex[index])
			}
		}.sorted()
	}

	/// See `LevelsRecord.WaysReader.labelsNotSaid(of:)`.
	mutating func labelsNotSaid(of labels: [LevelsRecord.BuiltPlace: LevelsRecord.LabelsOutOfReach]) -> [LevelsRecord.BuiltPlace: LevelsRecord.LabelsOutOfReach] {
		var remaining = labels
		let reached = reachedFromBuilders()
		for reachedLevel in reached.levels {
			let level = record.levels[reachedLevel.opening.level]
			let formsInLevel = withholding(labelsOfLevelAt: reachedLevel.opening.level, from: reachedLevel.forms)
			for member in level.members {
				guard case .place(_?) = member.kind else { continue }
				let builder = record.builders[reachedLevel.opening.builder].enumKey
				let place = LevelsRecord.BuiltPlace(caseKey: level.fillCaseKey(of: member), isSendable: builder.isSendable)
				guard var ofPlace = remaining[place] else { continue }
				// What the member itself says of a label decides alone, so it's read as two sets: a tree of its forms would hold a node
				// for each label at each place, for one look at each.
				let labelsBound = Set((member.values?.fields ?? []).map(\.property.label))
				let labelsHidden = Set(member.values?.labelsBoundLater ?? []).subtracting(labelsBound)
				GenerationWork.record(2 + ofPlace.count + labelsBound.count + labelsHidden.count, by: .readingLevelsRecords)
				/// The forms the levels above the member hand on of a label it says nothing of.
				func formsAbove(_ label: String) -> Forms? {
					numberByLabel[label].flatMap { formsInLevel[$0] }
				}
				// The levels hand on what a passing-up library's own levels bind too, which the place doesn't carry: the value is
				// there, and is not the one a fill may read. A level that the plain and the `@Sendable` builder both lead to is
				// reached once for each, and what one of them doesn't carry says nothing of the other's way.
				let withheldWithoutField = ofPlace.withheldWithoutField[builder] ?? []
				ofPlace.replaced.formUnion(withheldWithoutField.filter { label in
					guard !labelsHidden.contains(label) else { return false }
					guard !labelsBound.contains(label) else { return true }
					return formsAbove(label).map { !$0.isHidden && !$0.fields.isEmpty } == true
				})
				// Only a label withheld or bound above has its declarations read as withheld, also where a way replaces its value.
				ofPlace.withheld = ofPlace.withheld.filter { label in
					!labelsHidden.contains(label) && !(ofPlace.replaced.contains(label) && ofPlace.boundAbove.contains(label)) && (labelsBound.contains(label) || formsAbove(label)?.isHidden != true)
				}
				remaining[place] = ofPlace
			}
		}
		return remaining
	}

	/// The levels as a call reads them, each place's case with the sites of its `holes`, or, where the library's own tree fills
	/// it on every way, with the site on the shortest way from its library's root level.
	func scopeEnums(holding holes: [SeamSignature.Hole]) -> [SeamSignature.ScopeEnum] {
		var sitesByMember = [String: [SeamSignature.Hole.Site]]()
		for hole in holes {
			sitesByMember[hole.fillCaseKey, default: []].append(hole.site)
		}
		return record.levels.enumerated().map { index, level in
			var scopeEnum = SeamSignature.ScopeEnum(
				key: level.key,
				moduleNameOfSeamTypeAlias: level.moduleNameOfSeamTypeAlias,
				typeName: level.typeName,
				rootTypeName: level.rootTypeName,
				builderLabel: level.builderLabel,
				cases: level.members.enumerated().map { position, member in
					let kind: SeamSignature.ScopeEnum.Case.Kind
					switch member.kind {
					case .place:
						let sites = sitesByMember[level.fillCaseKey(of: member)]
						kind = .place(sites: sites ?? [siteOfFilledPlace(at: position, ofLevelAt: index) ?? SeamSignature.Hole.Site(seamType: level.key.seamType, path: [member.property])])
					case let .nested(key, type, isIndirect):
						kind = .nested(enumKey: key, enumType: type, isIndirect: isIndirect)
					case let .inner(key, type, isIndirect):
						kind = .inner(enumKey: key, enumType: type, isIndirect: isIndirect)
					case let .fill(innerKey, innerType, key, type, isIndirect):
						kind = .fill(innerKey: innerKey, innerEnumType: innerType, enumKey: key, enumType: type, isIndirect: isIndirect)
					}
					var enumCase = SeamSignature.ScopeEnum.Case(storing: member.name, kind: kind, values: member.values, memberValuesTypeName: member.memberValuesTypeName, fillsPlaceNeverAskedForBefore: member.fillsPlaceNeverAskedForBefore)
					enumCase.property = member.property
					enumCase.isLevelSentToActor = member.isLevelSentToActor
					enumCase.labelsOfSharedLazyValues = member.labelsOfSharedLazyValues
					return enumCase
				},
				describesActor: level.describesActor,
				takesValuesPositionally: level.takesValuesPositionally,
			)
			scopeEnum.labelsWithheld = level.labelsWithheld
			return scopeEnum
		}
	}

	fileprivate typealias Field = SeamSignature.Hole.Field

	/// A level, and whether the root level of its library that leads to it is the `@Sendable` one.
	fileprivate struct Opening {
		let level: Int
		let isSendable: Bool
		/// The builder whose root level leads here.
		let builder: Int
	}

	/// A level reached, by the shortest way, and what every way to it hands on.
	fileprivate struct ReachedLevel {
		let opening: Opening
		/// The level the shortest way comes from, and its member that leads here; `nil` for a level a walk starts at.
		let parent: (index: Int, member: Int)?
		/// Whether another way than the shortest leads here too.
		var hasOtherWay = false
		/// Whether the shortest way leads through a fill, whose type may be forwarded a value that it hands up with a place.
		let isBeneathFill: Bool
		/// The forms of each label some way hands on.
		var forms: FormsByLabel
		/// Those above the root level of the library the level is one of, which the values it takes as parameters come from.
		var formsAboveLibrary: FormsByLabel

		/// Adds what the way through `way` hands on, and says whether it adds any. A way read again hands on what it did and
		/// more, so where no other leads here its forms are taken as they are, with none compared.
		mutating func add(_ forms: FormsByLabel, aboveLibrary formsAboveLibrary: FormsByLabel, from way: (index: Int, member: Int)) -> Bool {
			hasOtherWay = hasOtherWay || parent.map { $0 != way } != false
			if hasOtherWay {
				let addsForms = self.forms.formUnion(forms)
				return self.formsAboveLibrary.formUnion(formsAboveLibrary) || addsForms
			} else {
				let isChanged = !self.forms.isShared(with: forms) || !self.formsAboveLibrary.isShared(with: formsAboveLibrary)
				self.forms = forms
				self.formsAboveLibrary = formsAboveLibrary
				return isChanged
			}
		}

		/// Whether `member`, one of the level's, is a call by which a library hands up the places of the library it calls, with
		/// none of its own values.
		func handsUpPlaces(ofCallBy member: LevelsRecord.Member) -> Bool {
			switch member.kind {
			case .inner: !isBeneathFill
			case .place, .nested, .fill: false
			}
		}
	}

	/// What ways to a level hand on of one label.
	fileprivate struct Forms {
		var fields = [Field]()
		/// Whether some way hands nothing under the label, and hides what is declared above it.
		var isHidden = false
		/// Whether some way leaves the label to what is above the level the walk starts at.
		var isPassed = false

		/// Adds `other`'s forms, and says whether there was one to add.
		mutating func formUnion(_ other: Self) -> Bool {
			let added = other.fields.filter { !fields.contains($0) }
			fields += added
			let isChanged = !added.isEmpty || other.isHidden && !isHidden || other.isPassed && !isPassed
			isHidden = isHidden || other.isHidden
			isPassed = isPassed || other.isPassed
			return isChanged
		}

		static let passed: Self = {
			var forms = Self()
			forms.isPassed = true
			return forms
		}()

		static let hidden: Self = {
			var forms = Self()
			forms.isHidden = true
			return forms
		}()
	}

	/// The forms of labels by their number, in a tree that levels share: a level adds only what its member changes, and
	/// joining two ways looks only at the labels in which they differ. A label without forms is left to what is above the
	/// level the walk starts at.
	fileprivate struct FormsByLabel {
		/// A tree over the numbers' bits, the lowest first: a leaf below the last bit holds the forms of one label.
		private final class Node: Sendable {
			init(forms: Forms? = nil, even: Node? = nil, odd: Node? = nil) {
				self.forms = forms
				self.even = even
				self.odd = odd
				holdsFields = forms?.fields.isEmpty == false || even?.holdsFields == true || odd?.holdsFields == true
				leavesEachLabel = forms?.isPassed != false && even?.leavesEachLabel != false && odd?.leavesEachLabel != false
				bindsEachLabel = forms.map { !$0.isPassed } ?? (even?.bindsEachLabel == true && odd?.bindsEachLabel == true)
			}

			/// The leaf of every label that is hidden and nothing more, of which a place can have one for each value around it.
			static let hiddenLabel = Node(forms: .hidden)

			let forms: Forms?
			let even: Node?
			let odd: Node?
			/// Whether a label beneath has a field.
			let holdsFields: Bool
			/// Whether some way leaves each label beneath to what is above, so that a way that says nothing of them adds nothing.
			let leavesEachLabel: Bool
			/// Whether no way leaves a label beneath to what is above, so that what is above adds nothing to them.
			let bindsEachLabel: Bool
		}

		/// No forms, for labels numbered below `labelCount`.
		init(labelCount: Int) {
			depth = Int.bitWidth - max(labelCount - 1, 0).leadingZeroBitCount
		}

		/// The forms of `labels`, of which the last with a number counts.
		init(_ labels: [(number: Int, forms: Forms)], labelCount: Int) {
			self.init(labelCount: labelCount)
			var indices = Array(labels.indices)
			root = Self.node(of: labels, at: &indices, in: labels.indices, bit: 0, depth: depth)
		}

		/// The tree over the labels at `indices[range]` of `labels`, which share the bits below `bit` of their numbers. Orders
		/// that range of `indices` by the next bits, so that no list of labels is copied on the way down.
		private static func node(of labels: [(number: Int, forms: Forms)], at indices: inout [Int], in range: Range<Int>, bit: Int, depth: Int) -> Node? {
			guard !range.isEmpty else { return nil }
			if bit == depth {
				return indices[range].max().map { last in
					let forms = labels[last].forms
					return forms.isHidden && !forms.isPassed && forms.fields.isEmpty ? .hiddenLabel : Node(forms: forms)
				}
			} else {
				var firstOdd = range.lowerBound
				for position in range where labels[indices[position]].number >> bit & 1 == 0 {
					indices.swapAt(position, firstOdd)
					firstOdd += 1
				}
				return Node(
					even: node(of: labels, at: &indices, in: range.lowerBound..<firstOdd, bit: bit + 1, depth: depth),
					odd: node(of: labels, at: &indices, in: firstOdd..<range.upperBound, bit: bit + 1, depth: depth),
				)
			}
		}

		private let depth: Int
		private var root: Node?

		subscript(number: Int) -> Forms? {
			get {
				var node = root
				for bit in 0..<depth {
					node = number >> bit & 1 == 0 ? node?.even : node?.odd
				}
				return node?.forms
			}
			set {
				var above = [Node?]()
				var node = root
				for bit in 0..<depth {
					above.append(node)
					node = number >> bit & 1 == 0 ? node?.even : node?.odd
				}
				var changed = Node(forms: newValue)
				for (bit, node) in above.enumerated().reversed() {
					changed = number >> bit & 1 == 0 ? Node(even: changed, odd: node?.odd) : Node(even: node?.even, odd: changed)
				}
				root = changed
			}
		}

		/// The labels that have forms, by number, in no order that anything may depend on but the numbers'.
		var all: [(number: Int, forms: Forms)] {
			found(where: { _ in true })
		}

		/// The forms beneath a call by which a library hands up the place of the library it calls. The place carries only what
		/// its own library hands it: what the calling library's levels bind is out of its reach, and a parameter of the calling
		/// library is what `formsAboveLibrary`, those above its root level, hand on.
		func handingUpPlaces(formsAboveLibrary: Self) -> Self {
			var beneath = self
			for (number, var ofLabel) in found(where: \.holdsFields) where !ofLabel.fields.isEmpty {
				GenerationWork.record(1, by: .readingLevelsRecords)
				let fields = ofLabel.fields
				ofLabel.fields = []
				ofLabel.isHidden = ofLabel.isHidden || fields.contains { !$0.isSeamParameter }
				if fields.contains(where: \.isSeamParameter) {
					_ = ofLabel.formUnion(formsAboveLibrary[number] ?? .passed)
				}
				beneath[number] = ofLabel
			}
			return beneath
		}

		/// The labels that have forms, by number, of the nodes that `isEntered` admits.
		private func found(where isEntered: (Node) -> Bool) -> [(number: Int, forms: Forms)] {
			var found = [(number: Int, forms: Forms)]()
			var pending = [(node: root, number: 0, bit: 0)]
			while let (node, number, bit) = pending.popLast() {
				guard let node, isEntered(node) else { continue }
				if let forms = node.forms {
					found.append((number, forms))
				} else {
					pending.append((node.odd, number | 1 << bit, bit + 1))
					pending.append((node.even, number, bit + 1))
				}
			}
			return found
		}

		/// Whether the two hold the same tree. Trees that differ may still say the same.
		func isShared(with other: Self) -> Bool {
			root === other.root
		}

		/// Adds the forms of another way, and says whether it adds any. Only labels whose forms the two don't share are looked
		/// at, and of those not the ones `other` says nothing of and some way here leaves too: many ways that each hide labels
		/// of their own are joined in one look at each such label.
		mutating func formUnion(_ other: Self) -> Bool {
			var count = 0
			let joined = Self.joined(root, other.root, bitsLeft: depth, count: &count)
			GenerationWork.record(count, by: .readingLevelsRecords)
			defer { root = joined }
			return joined !== root
		}

		/// These forms for what stands beneath what hands on `nearer`: a label some way of `nearer` leaves has the forms here
		/// too. The labels `nearer` binds as a whole branch of its tree are shared with it, with none looked at.
		func beneath(_ nearer: Self) -> Self {
			var count = 0
			var beneath = self
			beneath.root = Self.beneath(nearer.root, root, bitsLeft: depth, count: &count)
			GenerationWork.record(count, by: .readingLevelsRecords)
			return beneath
		}

		private static func joined(_ node: Node?, _ other: Node?, bitsLeft: Int, count: inout Int) -> Node? {
			guard node !== other, other != nil || node?.leavesEachLabel == false else { return node }
			if bitsLeft == 0 {
				count += 1
				var forms = node?.forms ?? .passed
				let hasFields = !forms.fields.isEmpty
				let otherForms = other?.forms ?? .passed
				guard forms.formUnion(otherForms) else { return node }
				let isAsOther = !hasFields && forms.isHidden == otherForms.isHidden && forms.isPassed == otherForms.isPassed
				return isAsOther ? other : Node(forms: forms)
			} else {
				let even = joined(node?.even, other?.even, bitsLeft: bitsLeft - 1, count: &count)
				let odd = joined(node?.odd, other?.odd, bitsLeft: bitsLeft - 1, count: &count)
				return sharing(even: even, odd: odd, with: node, or: other)
			}
		}

		private static func beneath(_ nearer: Node?, _ node: Node?, bitsLeft: Int, count: inout Int) -> Node? {
			guard let nearer else { return node }
			guard let node, !nearer.bindsEachLabel else { return nearer }
			if bitsLeft == 0 {
				count += 1
				var forms = nearer.forms ?? .passed
				forms.isPassed = false
				_ = forms.formUnion(node.forms ?? .passed)
				return Node(forms: forms)
			} else {
				let even = beneath(nearer.even, node.even, bitsLeft: bitsLeft - 1, count: &count)
				let odd = beneath(nearer.odd, node.odd, bitsLeft: bitsLeft - 1, count: &count)
				return sharing(even: even, odd: odd, with: node, or: nearer)
			}
		}

		/// The node over `even` and `odd`: one of the two joined where it holds the same.
		private static func sharing(even: Node?, odd: Node?, with node: Node?, or other: Node?) -> Node? {
			if let node, node.even === even, node.odd === odd {
				node
			} else if let other, other.even === even, other.odd === odd {
				other
			} else {
				Node(even: even, odd: odd)
			}
		}
	}

	fileprivate struct ReachedLevels {
		/// In the order of their distance.
		var levels = [ReachedLevel]()
	}

	/// What the levels of a called library hand on from their root level to the places a fill fills, and the shortest way there.
	fileprivate struct ThroughCalledLibrary {
		let reached: ReachedLevels
		/// The level and the member of the nearest place.
		let place: (index: Int, member: Int)?
		let fieldsOnShortestWay: [Field]
		let forms: FormsByLabel
		/// The labels that every way hides or leaves, and some way hides.
		let labelsHidden: Set<String>
		/// `labelsHidden`, as forms.
		let formsHidden: FormsByLabel
		/// The numbers of the labels that some way hides and another binds.
		let numbersHiddenOnSomeWay: [Int]
	}

	fileprivate var record: LevelsRecord
	/// What `holes(of:)` found that the builders lead to, for each reading after the first (`LevelsRecord.WaysReader`).
	private var levelsReachedFromBuilders: ReachedLevels?
	/// The shortest way to each of those levels, once a reading has asked for them.
	private var waysToLevelsReached: [Way]?
	/// The types on the shortest way to each of those levels, once asked for. A set for each level, as long as its way.
	private var typesOnWaysToLevelsReached: [Set<TypeDescription>]?
	/// The fields that the shortest way hands places of those levels, by the level's and the member's index, where
	/// `typesOffShortestWay(to:declaring:amongTypesOnWay:)` read them.
	private var fieldsReadOfPlace = [Int: [Int: [Field]]]()
	/// Where those levels first hold each place, once asked for.
	private var firstPlacesReached: [LevelsRecord.BuiltPlace: (index: Int, member: Int)]?
	private let indexByKey: [SeamSignature.ScopeEnum.Key: Int]
	/// The types the levels describe, each with its module: one of each module that declares a type of that name.
	private let levelTypesByType: [TypeDescription: [SeamSignature.Hole.PathType]]
	/// The declarations of labels that some place is not handed (`LevelsRecord.declarationsNotHanded`), as a place's hole tells of
	/// them: many places are not handed one declaration, and share what tells of it.
	private let uncarriedDeclarations: [SeamSignature.Hole.UncarriedDeclaration]
	/// The indices of the declarations of each label, in their order.
	private let declarationsByLabel: [String: [Int]]
	/// The label of each of the record's declarations.
	private let labelByDeclaration: [String]
	/// The indices of the declarations of each type whose label another type declares too, in no order.
	private let declarationsOfSharedLabelsByType: [TypeDescription: [Int]]
	/// By the level's index.
	private let labelsWithheldByLevel: [Set<String>]
	/// `labelsWithheldByLevel`, as forms.
	private let formsWithheldByLevel: [FormsByLabel]
	/// The labels a level or member says something of, and the number of each.
	private let labels: [String]
	private let numberByLabel: [String: Int]
	/// By the level's index, the number of its first member, where the members of all levels are numbered in their order.
	private let firstMemberNumberByLevel: [Int]
	/// What each member binds and hides (`formsBound(byMemberAt:ofLevelAt:)`), by its number, once a walk has met it.
	private var formsByMember: [FormsByLabel?]
	private var throughCalledLibraryByKey = [SeamSignature.ScopeEnum.Key: ThroughCalledLibrary]()
	/// Where a walk of a called library's levels meets each of their places first.
	private var filledPlaces: [(key: SeamSignature.ScopeEnum.Key, index: Int)?]

	private mutating func reachedFromBuilders() -> ReachedLevels {
		if let levelsReachedFromBuilders {
			return levelsReachedFromBuilders
		} else {
			let reached = levelsReached(from: record.builders.enumerated().compactMap { builder, taken in
				indexByKey[taken.enumKey].map { Opening(level: $0, isSendable: taken.enumKey.isSendable, builder: builder) }
			})
			levelsReachedFromBuilders = reached
			return reached
		}
	}

	/// The shortest way to each of the levels `reached`, those the builders lead to.
	private mutating func waysToLevels(of reached: ReachedLevels) -> [Way] {
		if let waysToLevelsReached {
			return waysToLevelsReached
		} else {
			// A level is reached after the one that its shortest way comes from, whose way it goes on.
			var ways = [Way]()
			for level in reached.levels {
				ways.append(level.parent.map { parent in
					adding(parent.member, ofLevelAt: parent.index, in: reached, to: ways[parent.index])
				} ?? Way())
			}
			waysToLevelsReached = ways
			return ways
		}
	}

	/// The types that declare what is on the shortest way to each of the levels `reached`, those the builders lead to.
	private mutating func typesOnWaysToLevels(of reached: ReachedLevels) -> [Set<TypeDescription>] {
		if let typesOnWaysToLevelsReached {
			return typesOnWaysToLevelsReached
		} else {
			// A way goes on from its parent's, so that each level's set takes in only the types of its last steps.
			let paths = waysToLevels(of: reached).map { $0.passedUpRoute + $0.declaredPath }
			var types = [Set<TypeDescription>]()
			for (level, path) in zip(reached.levels, paths) {
				types.append(level.parent.map { parent in
					types[parent.index].union(path.dropFirst(paths[parent.index].count).lazy.compactMap(\.declaringType))
				} ?? [])
			}
			typesOnWaysToLevelsReached = types
			return types
		}
	}

	/// The first of the levels `reached`, those the builders lead to, that holds each place, and the place's position there.
	private mutating func firstPlaces(in reached: ReachedLevels) -> [LevelsRecord.BuiltPlace: (index: Int, member: Int)] {
		if let firstPlacesReached {
			return firstPlacesReached
		} else {
			var places = [LevelsRecord.BuiltPlace: (index: Int, member: Int)]()
			for index in reached.levels.indices {
				let level = record.levels[reached.levels[index].opening.level]
				let isSendable = record.builders[reached.levels[index].opening.builder].enumKey.isSendable
				for (position, member) in level.members.enumerated() {
					guard case .place(_?) = member.kind else { continue }
					let place = LevelsRecord.BuiltPlace(caseKey: level.fillCaseKey(of: member), isSendable: isSendable)
					places[place] = places[place] ?? (index, position)
				}
			}
			firstPlacesReached = places
			return places
		}
	}

	/// The levels `starts` lead to, `starts` first, each once for each root level of its library that leads there.
	private mutating func levelsReached(from starts: [Opening]) -> ReachedLevels {
		var reached = ReachedLevels()
		var indexByOpening = [Int: Int]()
		func number(of opening: Opening) -> Int {
			opening.level * 2 + (opening.isSendable ? 1 : 0)
		}
		for start in starts where indexByOpening[number(of: start)] == nil {
			indexByOpening[number(of: start)] = reached.levels.count
			let forms = FormsByLabel(labelCount: labels.count)
			reached.levels.append(ReachedLevel(opening: start, parent: nil, isBeneathFill: false, forms: forms, formsAboveLibrary: forms))
		}
		var pending = Array(reached.levels.indices)
		var isPending = [Bool](repeating: true, count: pending.count)
		var next = 0
		while next < pending.count {
			let index = pending[next]
			next += 1
			isPending[index] = false
			let opening = reached.levels[index].opening
			let formsInLevel = withholding(labelsOfLevelAt: opening.level, from: reached.levels[index].forms)
			for (position, member) in record.levels[opening.level].members.enumerated() {
				guard let key = member.kind.levelHeld, let level = indexByKey[key] else { continue }
				var forms = adding(position, ofLevelAt: opening.level, to: formsInLevel)
				if case let .fill(innerKey, innerType, _, _, _) = member.kind {
					if let through = throughCalledLibrary(of: innerKey) {
						forms = Self.beneath(through, passingValues: innerType != nil, of: forms)
					}
				}
				if reached.levels[index].handsUpPlaces(ofCallBy: member) {
					forms = forms.handingUpPlaces(formsAboveLibrary: reached.levels[index].formsAboveLibrary)
				}
				let formsAboveLibrary = if case .inner = member.kind {
					forms
				} else {
					reached.levels[index].formsAboveLibrary
				}
				let isSendable = if case .inner = member.kind {
					key.isSendable
				} else {
					opening.isSendable
				}
				let held = Opening(level: level, isSendable: isSendable, builder: opening.builder)
				if let known = indexByOpening[number(of: held)] {
					// A way back to a level the walk starts at hands on what was made on the way there. The level itself is handed
					// nothing, so its places are told of that as of any other way.
					if reached.levels[known].add(forms, aboveLibrary: formsAboveLibrary, from: (index, position)), !isPending[known] {
						isPending[known] = true
						pending.append(known)
					}
				} else {
					indexByOpening[number(of: held)] = reached.levels.count
					pending.append(reached.levels.count)
					isPending.append(true)
					reached.levels.append(ReachedLevel(opening: held, parent: (index, position), isBeneathFill: reached.levels[index].isBeneathFill || member.kind.isFill, forms: forms, formsAboveLibrary: formsAboveLibrary))
				}
			}
		}
		return reached
	}

	/// What a called library's levels hand on beneath the root level of `key` to its places.
	private mutating func throughCalledLibrary(of key: SeamSignature.ScopeEnum.Key) -> ThroughCalledLibrary? {
		if let known = throughCalledLibraryByKey[key] {
			return known
		} else if let level = indexByKey[key] {
			// A call inside a fill that opens the same library again adds nothing its first opening doesn't.
			throughCalledLibraryByKey[key] = ThroughCalledLibrary(reached: ReachedLevels(), place: nil, fieldsOnShortestWay: [], forms: FormsByLabel(labelCount: labels.count), labelsHidden: [], formsHidden: FormsByLabel(labelCount: labels.count), numbersHiddenOnSomeWay: [])
			let reached = levelsReached(from: [Opening(level: level, isSendable: key.isSendable, builder: 0)])
			var nearest: (index: Int, member: Int)?
			var forms: FormsByLabel?
			for (index, reachedLevel) in reached.levels.enumerated() {
				let formsInLevel = withholding(labelsOfLevelAt: reachedLevel.opening.level, from: reachedLevel.forms)
				for (position, member) in record.levels[reachedLevel.opening.level].members.enumerated() {
					guard case .place = member.kind else { continue }
					let formsOfPlace = adding(position, ofLevelAt: reachedLevel.opening.level, to: formsInLevel)
					nearest = nearest ?? (index, position)
					if forms?.formUnion(formsOfPlace) == nil {
						forms = formsOfPlace
					}
					let memberNumber = firstMemberNumberByLevel[reachedLevel.opening.level] + position
					filledPlaces[memberNumber] = filledPlaces[memberNumber] ?? (key, index)
				}
			}
			// A fill binds a value of the called library's parameter from that library's level: the value is no parameter of the
			// library whose tree fills the place. A public mock takes every value as it is, so no field is a deferred parameter's.
			var formsForFills = FormsByLabel(labelCount: labels.count)
			for (number, var ofLabel) in forms?.all ?? [] {
				ofLabel.fields = ofLabel.fields.map { $0.boundFromParameter(false) }
				formsForFills[number] = ofLabel
			}
			let hidden = formsForFills.all.filter(\.forms.isHidden)
			let numbersHidden = hidden.filter(\.forms.fields.isEmpty).map(\.number)
			let through = ThroughCalledLibrary(
				reached: reached,
				place: nearest,
				fieldsOnShortestWay: nearest.map { fieldsOnShortestWay(toMember: $0.member, ofLevelAt: $0.index, in: reached).map { $0.boundFromParameter(false) } } ?? [],
				forms: formsForFills,
				labelsHidden: Set(numbersHidden.map { labels[$0] }),
				formsHidden: FormsByLabel(numbersHidden.map { ($0, .hidden) }, labelCount: labels.count),
				numbersHiddenOnSomeWay: hidden.filter { !$0.forms.fields.isEmpty }.map(\.number),
			)
			throughCalledLibraryByKey[key] = through
			return through
		} else {
			return nil
		}
	}

	/// `forms` for the members of the level at `index` of the record, without the labels the level withholds.
	private func withholding(labelsOfLevelAt index: Int, from forms: FormsByLabel) -> FormsByLabel {
		forms.beneath(formsWithheldByLevel[index])
	}

	/// `forms`, those for the members of the level at `index` of the record, beneath its member at `position`.
	private mutating func adding(_ position: Int, ofLevelAt index: Int, to forms: FormsByLabel) -> FormsByLabel {
		forms.beneath(formsBound(byMemberAt: position, ofLevelAt: index))
	}

	/// What the member at `position` of the level at `index` of the record binds and hides, worked out once, so that ways
	/// which lead through it share it.
	private mutating func formsBound(byMemberAt position: Int, ofLevelAt index: Int) -> FormsByLabel {
		let member = firstMemberNumberByLevel[index] + position
		if let known = formsByMember[member] {
			return known
		} else {
			let recordedMember = record.levels[index].members[position]
			let values = recordedMember.values
			var formsOfLabels = (values?.labelsBoundLater ?? []).compactMap { label in numberByLabel[label].map { (number: $0, forms: Forms.hidden) } }
			for field in values?.fields ?? [] {
				if let number = numberByLabel[field.property.label] {
					formsOfLabels.append((number, Forms(fields: [field.boundFromParameter(recordedMember.isBoundFromParameter(field))])))
				}
			}
			GenerationWork.record(1 + formsOfLabels.count, by: .readingLevelsRecords)
			let forms = FormsByLabel(formsOfLabels, labelCount: labels.count)
			formsByMember[member] = forms
			return forms
		}
	}

	/// `forms` beneath a fill of a place to which a called library's levels hand what `through` says. A fill that isn't handed
	/// that library's level reads none of its values, and none of what it hides.
	private static func beneath(_ through: ThroughCalledLibrary, passingValues: Bool, of forms: FormsByLabel) -> FormsByLabel {
		if passingValues {
			return forms.beneath(through.forms)
		} else {
			var beneath = forms.beneath(through.formsHidden)
			for number in through.numbersHiddenOnSomeWay {
				GenerationWork.record(1, by: .readingLevelsRecords)
				var above = forms[number] ?? Forms()
				above.isHidden = true
				beneath[number] = above
			}
			return beneath
		}
	}

	/// The labels `forms` holds forms of, each once.
	private func forms(in forms: FormsByLabel) -> [(label: String, forms: Forms)] {
		forms.all.map { (labels[$0.number], $0.forms) }
	}

	/// What a type at the member at `position` of the level at `index` of `reached` reads of each label on the shortest way:
	/// the nearest declaration of each, the outermost first.
	private func fieldsOnShortestWay(toMember position: Int, ofLevelAt index: Int, in reached: ReachedLevels) -> [Field] {
		var boundNearer = Set<String>()
		// What the levels nearer the place hide, each level's labels as it holds them: they are asked, never joined.
		var hiddenNearer = [Set<String>]()
		func isBoundNearer(_ field: Field) -> Bool {
			boundNearer.contains(field.property.label) || hiddenNearer.contains { $0.contains(field.property.label) }
		}
		var groups = [[Field]]()
		var step: (index: Int, member: Int)? = (index, position)
		while let (index, position) = step {
			let level = reached.levels[index].opening.level
			let member = record.levels[level].members[position]
			guard !reached.levels[index].handsUpPlaces(ofCallBy: member) else { break }
			if case let .fill(innerKey, innerType, _, _, _) = member.kind {
				let through = throughCalledLibraryByKey[innerKey]
				if innerType != nil, let through {
					groups.append(through.fieldsOnShortestWay.filter { !isBoundNearer($0) })
					boundNearer.formUnion(through.fieldsOnShortestWay.map(\.property.label))
				} else {
					hiddenNearer.append(through?.labelsHidden ?? [])
				}
			}
			let fields = member.values?.fields ?? []
			groups.append(fields.filter { !isBoundNearer($0) }.map { $0.boundFromParameter(member.isBoundFromParameter($0)) })
			boundNearer.formUnion(fields.map(\.property.label))
			boundNearer.formUnion(member.values?.labelsBoundLater ?? [])
			hiddenNearer.append(labelsWithheldByLevel[level])
			GenerationWork.record(1 + fields.count, by: .readingLevelsRecords)
			step = reached.levels[index].parent
		}
		return groups.reversed().flatMap(\.self)
	}

	/// The site of a place that the library's own tree fills on every way, on the shortest way from the root level of the
	/// library that holds it.
	private func siteOfFilledPlace(at position: Int, ofLevelAt level: Int) -> SeamSignature.Hole.Site? {
		guard let (key, index) = filledPlaces[firstMemberNumberByLevel[level] + position], let through = throughCalledLibraryByKey[key] else { return nil }
		return SeamSignature.Hole.Site(
			seamType: record.levels[level].key.seamType,
			path: way(toMember: position, ofLevelAt: index, in: through.reached).declaredPath.map(\.property),
		)
	}

	// MARK: Ways

	/// The way to a member, from the level its walk starts at.
	fileprivate struct Way {
		/// The properties to the call of each library that hands the place up, outermost first.
		var passedUpRoute = [SeamSignature.Hole.DeclaredProperty]()
		/// The properties from the root level of the library that holds the place to the place.
		var declaredPath = [SeamSignature.Hole.DeclaredProperty]()
		/// The properties, and what each builds, since the last fill's place or the library's root level, the place left out.
		var stack = [(property: Property, concreteType: TypeDescription)]()
		var typesToOwner = [SeamSignature.Hole.PathType]()
		var route = [SeamSignature.Hole.RouteStep]()
		/// The first library called on the way that hands the place up.
		var firstLibrary: TypeDescription?
	}

	/// The shortest way to the member at `position` of the level at `index` of `reached`.
	private func way(toMember position: Int, ofLevelAt index: Int, in reached: ReachedLevels) -> Way {
		var steps = [(index: Int, member: Int)]()
		var step: (index: Int, member: Int)? = (index, position)
		while let current = step {
			steps.append(current)
			step = reached.levels[current.index].parent
		}
		return steps.reversed().reduce(Way()) { adding($1.member, ofLevelAt: $1.index, in: reached, to: $0) }
	}

	/// `way`, which leads to the level at `index` of `reached`, and on through that level's member at `position`.
	private func adding(_ position: Int, ofLevelAt index: Int, in reached: ReachedLevels, to way: Way) -> Way {
		var way = way
		let level = record.levels[reached.levels[index].opening.level]
		let member = level.members[position]
		let declared = SeamSignature.Hole.DeclaredProperty(property: member.property, declaringType: level.describedType, declarationLocation: nil)
		switch member.kind {
		case .place:
			way.declaredPath.append(declared)
		case let .nested(key, _, _):
			way.declaredPath.append(declared)
			way.append(level: indexByKey[key].map { record.levels[$0] }, builtBy: member.property)
			way.route.append(member.routeStep)
		case let .inner(key, _, _):
			way.passedUpRoute += way.declaredPath + [declared]
			way.declaredPath = []
			way.stack = []
			way.route = []
			way.firstLibrary = way.firstLibrary ?? key.seamType
			way.append(level: indexByKey[key].map { record.levels[$0] }, builtBy: nil)
		case let .fill(innerKey, _, key, _, _):
			way.declaredPath.append(declared)
			way.route.append(member.routeStep)
			way.append(level: indexByKey[innerKey].map { record.levels[$0] }, builtBy: nil)
			way.stack = []
			if let through = throughCalledLibraryByKey[innerKey], let place = through.place {
				let inner = self.way(toMember: place.member, ofLevelAt: place.index, in: through.reached)
				way.declaredPath += inner.passedUpRoute + inner.declaredPath
				way.typesToOwner += inner.typesToOwner
				way.stack = inner.stack
			}
			way.append(level: indexByKey[key].map { record.levels[$0] }, builtBy: way.declaredPath.last?.property)
		}
		return way
	}

	/// The hole of `place`, the member at `position` of the level at `index` of `reached`, to which `wayToLevel` leads and whose
	/// members `formsInLevel` reach.
	private mutating func hole(of place: LevelsRecord.Place, at position: Int, ofLevelAt index: Int, reachedBy wayToLevel: Way, handing formsInLevel: FormsByLabel, in reached: ReachedLevels) -> SeamSignature.Hole {
		let reachedLevel = reached.levels[index]
		let level = record.levels[reachedLevel.opening.level]
		let member = level.members[position]
		let builder = record.builders[reachedLevel.opening.builder]
		let way = adding(position, ofLevelAt: index, in: reached, to: wayToLevel)
		let notHanded = builder.enumKey.isSendable ? place.notHandedBySendableBuilder : place.notHandedByPlainBuilder
		var fields = fieldsReadOfPlace[index]?[position] ?? fieldsOnShortestWay(toMember: position, ofLevelAt: index, in: reached)
		var forms = forms(in: adding(position, ofLevelAt: reachedLevel.opening.level, to: formsInLevel))
		if !notHanded.labelsNotOnWay.isEmpty {
			let labelsNotOnWay = Set(notHanded.labelsNotOnWay)
			fields.removeAll { labelsNotOnWay.contains($0.property.label) }
			forms.removeAll { labelsNotOnWay.contains($0.label) }
		}
		let labelsReplaced = notHanded.labelsReplaced
		GenerationWork.record(1 + forms.count + way.passedUpRoute.count + way.declaredPath.count, by: .readingLevelsRecords)
		let stack = way.stack.reversed().flatMap { entry in
			(entry.property.asLazilyInstantiatedInstanceProperty.map { [(property: $0, concreteType: entry.concreteType)] } ?? []) + [entry]
		}
		// A label under which several wrappers are hidden tells of one of them on each way.
		let wrappersHidden = notHanded.wrappersHiddenByFields
		let hiddenByFields = wrappersHidden.map { SeamSignature.Hole.DeclarationHiddenByField(property: $0, declaringType: place.ownerType, declarationLocation: nil, calledSeam: level.key.seamType, receivingSeam: level.key.seamType) }
		let wrapperHiddenByLabel = Dictionary(wrappersHidden.map { ($0.label, $0) }, uniquingKeysWith: { first, _ in first })
		let boundFromArgumentByLabel = Dictionary(notHanded.boundFromCallersArgument.map { ($0.label, $0) }, uniquingKeysWith: { first, _ in first })
		var labelsNotHanded = Set(notHanded.labelsWithheld)
		for (label, ofLabel) in forms where ofLabel.isHidden {
			labelsNotHanded.insert(label)
		}
		labelsNotHanded.formUnion(wrapperHiddenByLabel.keys)
		let labelsUncarried = notHanded.labelsBoundAbove.isEmpty ? labelsNotHanded : labelsNotHanded.union(notHanded.labelsBoundAbove)
		let declaredSitePath = way.declaredPath.dropLast() + [SeamSignature.Hole.DeclaredProperty(property: place.property, declaringType: place.ownerType, declarationLocation: place.declarationLocation)]
		let boundOfSharedLabels = if notHanded.bindsWhatItsWayDeclares {
			declarationsOfSharedLabels(byTypes: (way.passedUpRoute + declaredSitePath).compactMap(\.declaringType) + notHanded.typesOffItsWay, besidesThoseOf: fields)
		} else {
			// A label is in one of both lists, so neither replaces what the other says.
			indicesByLabel(notHanded.indicesBound).merging(declarationsByLabel(without: notHanded.indicesNotBound, among: [:])) { bound, _ in bound }
		}
		let declarationsBound = DeclarationsBound(
			ofSharedLabels: boundOfSharedLabels,
			withheldOfSharedLabels: notHanded.indicesNotWithheld.isEmpty ? boundOfSharedLabels : boundOfSharedLabels.merging(declarationsByLabel(without: notHanded.indicesNotWithheld, among: boundOfSharedLabels)) { $1 },
		)
		var uncarriedDeclarations = [SeamSignature.Hole.UncarriedDeclaration]()
		uncarriedDeclarations.reserveCapacity(labelsUncarried.count)
		for label in labelsUncarried.sorted() {
			appendUncarriedDeclarations(ofLabel: label, wrapperHidden: wrapperHiddenByLabel[label], boundFromCallersArgument: boundFromArgumentByLabel[label], among: declarationsBound, at: place, to: &uncarriedDeclarations)
		}
		return SeamSignature.Hole(
			storing: place.ownerType,
			declaringModuleNames: place.declaringModuleNames,
			property: place.property,
			instantiatedType: place.instantiatedType,
			declarationLocation: place.declarationLocation,
			erasedToConcreteExistential: place.erasedToConcreteExistential,
			sitePath: way.declaredPath.map(\.property),
			declaredSitePath: Array(declaredSitePath),
			fillPropertyStack: stack.map(\.property),
			fillConcreteTypeStack: stack.map(\.concreteType),
			builderLabel: builder.label,
			narrowerTierBuilderLabels: builder.narrowerTierLabels,
			internalName: builder.internalName,
			scopeSeamType: level.key.seamType,
			scopeSeamModule: place.libraryModule,
			typesToOwner: way.typesToOwner,
			scopeTypeName: level.typeName,
			enumPlace: SeamSignature.Hole.EnumPlace(
				nestedByTypeIn: level.typeName,
				levelKey: level.key,
				rootEnumTypeName: level.rootTypeName,
				caseName: member.name,
				valuesTypeName: member.values?.typeName,
				memberValuesTypeName: member.memberValuesTypeName,
				isBuiltBySendableBuilder: reachedLevel.opening.isSendable,
				route: way.route,
				values: member.values?.fields ?? [],
			),
			wrapperFunctionName: nil,
			fields: fields,
			tierAccess: place.tierAccess,
			accessCause: place.accessCause,
			uncarriedDeclarations: uncarriedDeclarations,
			cycleReentryDeclarations: labelsReplaced.flatMap { cycleReentryDeclarations(ofLabel: $0, among: declarationsBound, at: place) },
			reenteringCallDeclarations: [],
			reenteringPlaceFields: [],
			declarationsHiddenByFields: hiddenByFields,
			factsOfOtherWays: factsOfOtherWays(among: forms, besides: fields, labelsNotHanded: labelsNotHanded, labelsReplaced: Set(labelsReplaced), hiddenByFields: hiddenByFields, boundFromCallersArgument: boundFromArgumentByLabel, declarationsBound: declarationsBound, at: place),
			innerSeamType: way.firstLibrary,
			passedUpRoute: way.passedUpRoute,
			isSendable: builder.enumKey.isSendable,
		)
	}

	/// The declarations that the ways to a place bind and do not hand it, by their indices, of each label that the place lists some
	/// of. Of another label they are all that the record lists.
	private struct DeclarationsBound {
		let ofSharedLabels: [String: [Int]]
		/// Those of `ofSharedLabels` that the ways withhold.
		let withheldOfSharedLabels: [String: [Int]]
	}

	/// The indices of the declarations of each label that one of `indices` is of but for those, among those of `indicesByLabel` where
	/// it holds the label. Each label's are told apart once for a place, however many of its ways tell of the label.
	private func declarationsByLabel(without indices: [Int], among indicesByLabel: [String: [Int]]) -> [String: [Int]] {
		self.indicesByLabel(indices).reduce(into: [:]) { remaining, labelAndIndices in
			let (label, leftOut) = labelAndIndices
			var position = leftOut.startIndex
			remaining[label] = GenerationWork.taking(indicesByLabel[label] ?? declarationsByLabel[label] ?? [], by: .readingLevelsRecords).filter { index in
				while position < leftOut.endIndex, leftOut[position] < index {
					position += 1
				}
				return position == leftOut.endIndex || leftOut[position] != index
			}
		}
	}

	/// `indices` of declarations, which stand in order, by the label of each. The record holds the declarations of one label one
	/// after another. An index that a damaged file holds of none says nothing.
	private func indicesByLabel(_ indices: [Int]) -> [String: [Int]] {
		guard !indices.isEmpty else { return [:] }
		return Dictionary(grouping: GenerationWork.taking(indices, by: .readingLevelsRecords).lazy.filter { labelByDeclaration.indices.contains($0) }) { labelByDeclaration[$0] }
	}

	/// Of the declarations that `types` make, the types on the way to a place, those of labels that other types declare too, without
	/// what the place carries in `fields`. A label that one type alone declares has no other to be told from.
	private func declarationsOfSharedLabels(byTypes types: [TypeDescription], besidesThoseOf fields: [Field]) -> [String: [Int]] {
		GenerationWork.record(types.count, by: .readingLevelsRecords)
		let onWay = types.flatMap { declarationsOfSharedLabelsByType[$0] ?? [] }.sorted()
		var ofSharedLabels = [String: [Int]]()
		var previous: Int?
		for index in onWay where index != previous {
			previous = index
			let declaration = record.declarationsNotHanded[index]
			if !fields.contains(where: { $0.property == declaration.property && $0.declaringType == declaration.declaringType }) {
				ofSharedLabels[declaration.property.label, default: []].append(index)
			}
		}
		return ofSharedLabels
	}

	/// The indices of the declarations of `label` among `ofSharedLabels`, or of all of them where it holds none.
	private func declarations(of label: String, among ofSharedLabels: [String: [Int]]) -> [Int] {
		ofSharedLabels[label] ?? declarationsByLabel[label] ?? []
	}

	/// Appends the declarations of `label` that some way to `place` does not hand on, or one of no type where the record lists none.
	private func appendUncarriedDeclarations(ofLabel label: String, wrapperHidden: Property?, boundFromCallersArgument: Property?, among declarationsBound: DeclarationsBound, at place: LevelsRecord.Place, to uncarried: inout [SeamSignature.Hole.UncarriedDeclaration]) {
		let countBefore = uncarried.count
		let declarations = declarations(of: label, among: declarationsBound.ofSharedLabels)
		if let known = wrapperHidden ?? boundFromCallersArgument {
			let isBoundFromCallersArgument = wrapperHidden == nil
			for index in declarations where record.declarationsNotHanded[index].property == known {
				uncarried.append(isBoundFromCallersArgument ? SeamSignature.Hole.UncarriedDeclaration(record.declarationsNotHanded[index], isBoundFromCallersArgument: true) : uncarriedDeclarations[index])
			}
			if uncarried.count == countBefore {
				uncarried.append(SeamSignature.Hole.UncarriedDeclaration(LevelsRecord.DeclarationNotHanded(property: known, declaringType: place.ownerType), isBoundFromCallersArgument: isBoundFromCallersArgument))
			}
		} else if declarations.isEmpty {
			uncarried.append(SeamSignature.Hole.UncarriedDeclaration(LevelsRecord.DeclarationNotHanded(property: Property(label: label, typeDescription: .void(.tuple)), declaringType: place.ownerType), isBoundFromCallersArgument: false))
		} else {
			uncarried += self.declarations(of: label, among: declarationsBound.withheldOfSharedLabels).lazy.map { uncarriedDeclarations[$0] }
		}
	}

	/// The declarations of `label` whose value at `place` is another than one module's.
	private func cycleReentryDeclarations(ofLabel label: String, among declarationsBound: DeclarationsBound, at place: LevelsRecord.Place) -> [SeamSignature.Hole.CycleReentryDeclaration] {
		let declarations = declarations(of: label, among: declarationsBound.ofSharedLabels).map { record.declarationsNotHanded[$0] }
		return (declarations.isEmpty ? [LevelsRecord.DeclarationNotHanded(property: Property(label: label, typeDescription: .void(.tuple)), declaringType: place.ownerType)] : declarations).map {
			SeamSignature.Hole.CycleReentryDeclaration($0, at: place)
		}
	}

	/// What `forms` hold of each label that the shortest way, which hands `fields`, doesn't, sorted by label.
	/// Each of these tells of its label whether it is one of `labelsReplaced`, or, where the way hands
	/// nothing under it, one of `labelsNotHanded`, as the place's hole does.
	private func factsOfOtherWays(among forms: [(label: String, forms: Forms)], besides fields: [Field], labelsNotHanded: Set<String>, labelsReplaced: Set<String>, hiddenByFields: [SeamSignature.Hole.DeclarationHiddenByField], boundFromCallersArgument: [String: Property], declarationsBound: DeclarationsBound, at place: LevelsRecord.Place) -> [SeamSignature.Hole.FactsOfOtherWay] {
		let fieldByLabel = Dictionary(fields.map { ($0.property.label, $0) }, uniquingKeysWith: { _, last in last })
		// Most places have one way alone, whose labels have nothing to be told and so need no order.
		let otherFieldsByLabel: [(label: String, fields: [Field?])] = forms.compactMap { label, ofLabel in
			let onShortestWay = fieldByLabel[label]
			let otherFields = ofLabel.fields.filter { $0 != onShortestWay }.map(Optional.some) + (onShortestWay != nil && (ofLabel.isHidden || ofLabel.isPassed) ? [nil] : [])
			return otherFields.isEmpty ? nil : (label, otherFields)
		}
		return otherFieldsByLabel.sorted { $0.label < $1.label }.flatMap { label, otherFields in
			otherFields.map { field in
				var uncarriedDeclarations = [SeamSignature.Hole.UncarriedDeclaration]()
				if field == nil, labelsNotHanded.contains(label) {
					appendUncarriedDeclarations(ofLabel: label, wrapperHidden: nil, boundFromCallersArgument: boundFromCallersArgument[label], among: declarationsBound, at: place, to: &uncarriedDeclarations)
				}
				return SeamSignature.Hole.FactsOfOtherWay(
					label: label,
					fields: field.map { [$0] } ?? [],
					uncarriedDeclarations: uncarriedDeclarations,
					cycleReentryDeclarations: labelsReplaced.contains(label) ? cycleReentryDeclarations(ofLabel: label, among: declarationsBound, at: place) : [],
					reenteringCallDeclarations: [],
					reenteringPlaceFields: [],
					declarationsHiddenByFields: field == nil ? [] : hiddenByFields.filter { $0.property.label == label },
					typesTakingParameters: field?.parameterTakingType.flatMap { levelTypesByType[$0] } ?? [],
				)
			}
		}
	}
}

extension LevelsRecordReader.Way {
	/// Adds the type `level` describes, which the property `property` builds, or a library that is called where there is none.
	fileprivate mutating func append(level: LevelsRecord.Level?, builtBy property: Property?) {
		guard let level else { return }
		typesToOwner.append(SeamSignature.Hole.PathType(type: level.describedType, moduleName: level.moduleName))
		if let property {
			stack.append((property, level.describedType))
		}
	}
}

extension LevelsRecord.Level {
	/// The type the level describes: the library's own for a root level.
	var describedType: TypeDescription {
		key.describedType ?? key.seamType
	}

	/// The key of `member`'s case, as a place's hole spells it (`SeamSignature.Hole.fillCaseKey`).
	func fillCaseKey(of member: LevelsRecord.Member) -> String {
		"\(key.seamType.asSource) \(SeamSignature.ScopeEnum.nestedType(named: typeName, in: rootTypeName).asSource) \(member.name)"
	}
}

extension LevelsRecord.Member {
	/// The step of a way through the member. What it carries, its level's member says.
	fileprivate var routeStep: SeamSignature.Hole.RouteStep {
		SeamSignature.Hole.RouteStep(caseName: name, values: nil, leadsIntoFill: kind.isFill)
	}

	/// Whether `field`, one of the member's values, is what the caller of the member's library or public mock passes it. A call
	/// that hands up places hands on only what is forwarded (`DependencyTreeGenerator.scopeEnumsByType`), and a public mock's
	/// fields don't say so themselves (`SeamSignature.Hole.Field.seamParameterOrigin`).
	fileprivate func isBoundFromParameter(_ field: SeamSignature.Hole.Field) -> Bool {
		switch kind {
		case .inner: true
		case .place, .nested, .fill: field.seamParameterOrigin != nil
		}
	}
}

extension LevelsRecord.Kind {
	fileprivate var isFill: Bool {
		switch self {
		case .place, .nested, .inner: false
		case .fill: true
		}
	}

	/// The level the member leads to, or `nil` for a place.
	var levelHeld: SeamSignature.ScopeEnum.Key? {
		switch self {
		case .place: nil
		case let .nested(level, _, _), let .inner(level, _, _), let .fill(_, _, level, _, _): level
		}
	}
}

extension SeamSignature.Hole.Field {
	/// The field, as one bound from a parameter of the library whose tree holds the place, or as none.
	fileprivate func boundFromParameter(_ isSeamParameter: Bool) -> Self {
		if isSeamParameter == self.isSeamParameter {
			self
		} else {
			Self(property: property, access: access, accessCause: accessCause, declaringType: declaringType, declarationLocation: declarationLocation, isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable, parameterTakingType: parameterTakingType, deferral: deferral, bindsMemo: bindsMemo, isSeamParameter: isSeamParameter, isBoundByPublicMockRoot: isBoundByPublicMockRoot, seamParameterOrigin: seamParameterOrigin)
		}
	}
}

extension SeamSignature.Hole.UncarriedDeclaration {
	/// `declaration`, which some way to a place does not hand on, and of which the record doesn't say why. The run that reads it
	/// reports no finding about it: it runs again and computes the library's signature, which says that.
	/// - Parameter isBoundFromCallersArgument: Whether the mock binds it from the argument of its caller, whose own declaration a
	///   fill then reads.
	fileprivate init(_ declaration: LevelsRecord.DeclarationNotHanded, isBoundFromCallersArgument: Bool) {
		self.init(
			property: declaration.property,
			declaringType: declaration.declaringType,
			declarationLocation: nil,
			builtAfter: nil,
			reason: .other,
			isBoundFromCallersArgument: isBoundFromCallersArgument,
		)
		isReadFromRecord = true
	}
}

extension SeamSignature.Hole.CycleReentryDeclaration {
	/// `declaration`, whose value at `place` is another than one module's, as `UncarriedDeclaration.init(_:isBoundFromCallersArgument:)`.
	fileprivate init(_ declaration: LevelsRecord.DeclarationNotHanded, at place: LevelsRecord.Place) {
		self.init(property: declaration.property, declaringType: declaration.declaringType, declarationLocation: nil, parameterTakingType: nil, closedOnProperty: place.property, closedOnBuiltType: place.instantiatedType, closedOnDeclaringType: place.ownerType, reenteringType: place.ownerType)
	}
}
