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
	/// - Parameter librariesBeneath: What the files of at least the libraries the record names (`librariesBeneath`), and of
	///   those they name in turn, say.
	func placesHandedToCallers(librariesBeneath: LibrariesBeneath) -> (holes: [SeamSignature.Hole], scopeEnums: [SeamSignature.ScopeEnum]) {
		var reader = LevelsRecordReader(self, librariesBeneath: librariesBeneath)
		let holes = reader.holes()
		return (holes, reader.scopeEnums(holding: holes))
	}

	/// `labels`, by the case of the place (`SeamSignature.Hole.fillCaseKey`), without those that the levels on the ways to
	/// the place, the libraries beneath and the record's own place say are out of its reach.
	func labelsNotSaid(of labels: [String: LabelsOutOfReach], librariesBeneath: LibrariesBeneath) -> [String: LabelsOutOfReach] {
		var reader = LevelsRecordReader(self, librariesBeneath: librariesBeneath)
		return reader.labelsNotSaid(of: labels)
	}

	/// The labels a place's ways declare that a fill of it cannot read: those no way hands on, and those of which a way hands
	/// another value than one module's.
	struct LabelsOutOfReach {
		var withheld = Set<String>()
		/// Those of `withheld` under which the place itself carries no value on a way that withholds them.
		var withheldWithoutField = Set<String>()
		var replaced = Set<String>()
	}
}

/// What the files of the libraries of modules beneath say of the labels out of a place's reach, which the record of a library
/// that calls them leaves out (`LevelsRecord.librariesBeneath`).
struct LibrariesBeneath: Sendable {
	/// The labels each level of a library withholds.
	private var labelsWithheldByLevel = [SeamSignature.ScopeEnum.Key: [String]]()
	/// By library, the labels its record or one beneath it lists at a place it hands on, by the case of the place.
	private var labelsListedByLibrary = [TypeDescription: [String: LevelsRecord.LabelsOutOfReach]]()
	private var recordByLibrary = [TypeDescription: LevelsRecord]()

	func holds(_ library: TypeDescription) -> Bool {
		labelsListedByLibrary[library] != nil
	}

	/// Adds what `record`, that of `library`, says. The libraries it names are held before it.
	mutating func add(_ record: LevelsRecord, of library: TypeDescription) {
		var labelsListed = [String: LevelsRecord.LabelsOutOfReach]()
		let librariesListingLabels = record.librariesBeneath.filter { labelsListedByLibrary[$0]?.isEmpty == false }
		for level in record.levels {
			if !level.labelsWithheld.isEmpty {
				GenerationWork.record(level.labelsWithheld.count, by: .readingLevelsRecords)
				labelsWithheldByLevel[level.key] = level.labelsWithheld
			}
			for member in level.members {
				guard case let .place(place?) = member.kind, !librariesListingLabels.isEmpty || !place.labelsWithheld.isEmpty || !place.labelsReplaced.isEmpty else { continue }
				let caseKey = level.fillCaseKey(of: member)
				var labels = self.labelsListed(atPlaceOf: caseKey, by: librariesListingLabels)
				labels.withheld.formUnion(place.labelsWithheld)
				labels.replaced.formUnion(place.labelsReplaced)
				GenerationWork.record(1 + labels.withheld.count + labels.replaced.count, by: .readingLevelsRecords)
				labelsListed[caseKey] = labels
			}
		}
		labelsListedByLibrary[library] = labelsListed
		recordByLibrary[library] = record
	}

	/// The labels out of reach at the places that the builder whose root level is `key` leads to, which a caller that fills
	/// them hides from its own places beneath the fills. A library whose places another fills in turn is read once, however
	/// many lead to it, for the names its own file says. Sorted.
	func labelsHidden(atPlacesOf key: SeamSignature.ScopeEnum.Key) -> [String] {
		var labels = Set<String>()
		var read: Set = [key]
		var pending = [key]
		while let key = pending.popLast() {
			guard let record = recordByLibrary[key.seamType] else { continue }
			var reader = LevelsRecordReader(record, librariesBeneath: LibrariesBeneath())
			let (ownLabels, caseKeys, filled) = reader.labelsHidden(atPlacesOf: key)
			labels.formUnion(ownLabels)
			for caseKey in caseKeys {
				labels.formUnion(labelsListed(atPlaceOf: caseKey, by: [key.seamType]).withheld)
			}
			pending += filled.filter { read.insert($0).inserted }
		}
		return labels.sorted()
	}

	/// The labels `level` withholds, as its own library's file says.
	func labelsWithheld(by level: SeamSignature.ScopeEnum.Key) -> [String] {
		labelsWithheldByLevel[level] ?? []
	}

	/// The labels one of `libraries` lists at the place whose case is `caseKey`.
	func labelsListed(atPlaceOf caseKey: String, by libraries: [TypeDescription]) -> LevelsRecord.LabelsOutOfReach {
		libraries.reduce(into: LevelsRecord.LabelsOutOfReach()) { labels, library in
			if let listed = labelsListedByLibrary[library]?[caseKey] {
				labels.withheld.formUnion(listed.withheld)
				labels.replaced.formUnion(listed.replaced)
			}
		}
	}
}

/// Reads the places a record's levels lead to (`LevelsRecord.placesHandedToCallers()`).
private struct LevelsRecordReader {
	init(_ record: LevelsRecord, librariesBeneath: LibrariesBeneath) {
		self.record = record
		self.librariesBeneath = librariesBeneath
		var indexByKey = [SeamSignature.ScopeEnum.Key: Int]()
		for (index, level) in record.levels.enumerated() where indexByKey[level.key] == nil {
			indexByKey[level.key] = index
		}
		self.indexByKey = indexByKey
		labelsWithheldByLevel = record.levels.map { $0.labelsWithheld + librariesBeneath.labelsWithheld(by: $0.key) }
		var labelsHiddenByFill = [SeamSignature.ScopeEnum.Key: [String]]()
		for level in record.levels {
			for member in level.members {
				if case let .fill(innerKey, _, _, _, _) = member.kind, indexByKey[innerKey] == nil, labelsHiddenByFill[innerKey] == nil {
					labelsHiddenByFill[innerKey] = librariesBeneath.labelsHidden(atPlacesOf: innerKey)
				}
			}
		}
		self.labelsHiddenByFill = labelsHiddenByFill
		var labels = [String]()
		var numberByLabel = [String: Int]()
		func number(_ label: String) {
			if numberByLabel[label] == nil {
				numberByLabel[label] = labels.count
				labels.append(label)
			}
		}
		for (index, level) in record.levels.enumerated() {
			labelsWithheldByLevel[index].forEach(number)
			for member in level.members {
				member.values?.labelsBoundLater.forEach(number)
				member.values?.fields.forEach { number($0.property.label) }
				if case let .fill(innerKey, _, _, _, _) = member.kind {
					labelsHiddenByFill[innerKey]?.forEach(number)
				}
			}
		}
		self.labels = labels
		self.numberByLabel = numberByLabel
	}

	/// The holes of the places the builders reach.
	mutating func holes() -> [SeamSignature.Hole] {
		let reached = reachedFromBuilders()
		var holes = [SeamSignature.Hole]()
		for index in reached.levels.indices {
			let level = record.levels[reached.levels[index].opening.level]
			for (position, member) in level.members.enumerated() {
				if case let .place(place?) = member.kind {
					holes.append(hole(of: place, at: position, ofLevelAt: index, in: reached))
				}
			}
		}
		return holes
	}

	/// The labels that the levels beneath the root level of `key` hide from a place on some way, in the order of their
	/// numbers, the cases of the places, and the root levels of the libraries whose places those levels fill without a level
	/// of theirs in the record.
	mutating func labelsHidden(atPlacesOf key: SeamSignature.ScopeEnum.Key) -> (labels: [String], caseKeys: [String], filled: [SeamSignature.ScopeEnum.Key]) {
		guard let through = throughCalledLibrary(of: key) else { return ([], [], []) }
		var caseKeys = [String]()
		var filled = [SeamSignature.ScopeEnum.Key]()
		for reachedLevel in through.reached.levels {
			let level = record.levels[reachedLevel.opening.level]
			for member in level.members {
				switch member.kind {
				case .place:
					caseKeys.append(level.fillCaseKey(of: member))
				case let .fill(innerKey, _, _, _, _):
					if indexByKey[innerKey] == nil {
						filled.append(innerKey)
					}
				case .nested, .inner:
					continue
				}
			}
		}
		return (through.forms.all.filter(\.forms.isHidden).map { labels[$0.number] }, caseKeys, filled)
	}

	/// See `LevelsRecord.labelsNotSaid(of:librariesBeneath:)`.
	mutating func labelsNotSaid(of labels: [String: LevelsRecord.LabelsOutOfReach]) -> [String: LevelsRecord.LabelsOutOfReach] {
		var remaining = labels
		let reached = reachedFromBuilders()
		for reachedLevel in reached.levels {
			let level = record.levels[reachedLevel.opening.level]
			for (position, member) in level.members.enumerated() {
				guard case .place(_?) = member.kind else { continue }
				let caseKey = level.fillCaseKey(of: member)
				guard var ofPlace = remaining[caseKey] else { continue }
				GenerationWork.record(1 + ofPlace.withheld.count + ofPlace.replaced.count, by: .readingLevelsRecords)
				let forms = adding(position, ofLevelAt: reachedLevel.opening.level, to: reachedLevel.forms)
				let listed = librariesBeneath.labelsListed(atPlaceOf: caseKey, by: record.librariesBeneath)
				// The levels hand on what a passing-up library's own levels bind too, which the place doesn't carry: the value is
				// there, and is not the one a fill may read.
				ofPlace.replaced.formUnion(ofPlace.withheldWithoutField.filter { label in
					guard let ofLabel = numberByLabel[label].flatMap({ forms[$0] }) else { return false }
					return !ofLabel.isHidden && !ofLabel.fields.isEmpty
				})
				ofPlace.replaced.subtract(listed.replaced)
				ofPlace.withheld = ofPlace.withheld.filter { !listed.withheld.contains($0) && !ofPlace.replaced.contains($0) && numberByLabel[$0].flatMap { forms[$0] }?.isHidden != true }
				remaining[caseKey] = ofPlace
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
			SeamSignature.ScopeEnum(
				key: level.key,
				typeName: level.typeName,
				rootTypeName: level.rootTypeName,
				builderLabel: level.builderLabel,
				cases: level.members.enumerated().map { position, member in
					let kind: SeamSignature.ScopeEnum.Case.Kind
					switch member.kind {
					case .place:
						let sites = sitesByMember[level.fillCaseKey(of: member)]
						kind = .place(sites: sites ?? [siteOfFilledPlace(MemberOfLevel(level: index, member: position)) ?? SeamSignature.Hole.Site(seamType: level.key.seamType, path: [member.property])])
					case let .nested(key, type, isIndirect):
						kind = .nested(enumKey: key, enumType: type, isIndirect: isIndirect)
					case let .inner(key, type, isIndirect):
						kind = .inner(enumKey: key, enumType: type, isIndirect: isIndirect)
					case let .fill(innerKey, innerType, key, type, isIndirect):
						kind = .fill(innerKey: innerKey, innerEnumType: innerType, enumKey: key, enumType: type, isIndirect: isIndirect)
					}
					var enumCase = SeamSignature.ScopeEnum.Case(storing: member.name, kind: kind, values: member.values, memberValuesTypeName: member.memberValuesTypeName)
					enumCase.property = member.property
					return enumCase
				},
				takesValuesPositionally: level.takesValuesPositionally,
			)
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
		/// Whether the shortest way leads through a fill, whose type may be forwarded a value that it hands up with a place.
		let isBeneathFill: Bool
		/// The forms of each label some way hands on.
		var forms: FormsByLabel
		/// Those above the root level of the library the level is one of, which the values it takes as parameters come from.
		var formsAboveLibrary: FormsByLabel

		/// Adds what another way hands on, and says whether it adds any.
		mutating func formUnion(_ forms: FormsByLabel, aboveLibrary formsAboveLibrary: FormsByLabel) -> Bool {
			let addsForms = self.forms.formUnion(forms)
			return self.formsAboveLibrary.formUnion(formsAboveLibrary) || addsForms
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
			}

			let forms: Forms?
			let even: Node?
			let odd: Node?
			/// Whether a label beneath has a field.
			let holdsFields: Bool
		}

		/// No forms, for labels numbered below `labelCount`.
		init(labelCount: Int) {
			depth = Int.bitWidth - max(labelCount - 1, 0).leadingZeroBitCount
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

		/// Adds the forms of another way, and says whether it adds any.
		mutating func formUnion(_ other: Self) -> Bool {
			let differing = labelsDiffering(from: other)
			GenerationWork.record(differing.count, by: .readingLevelsRecords)
			var isChanged = false
			for number in differing {
				var forms = self[number] ?? .passed
				if forms.formUnion(other[number] ?? .passed) {
					self[number] = forms
					isChanged = true
				}
			}
			return isChanged
		}

		/// The labels whose forms the two don't share, though they may be alike.
		private func labelsDiffering(from other: Self) -> [Int] {
			var differing = [Int]()
			var pending = [(node: root, other: other.root, number: 0, bit: 0)]
			while let (node, other, number, bit) = pending.popLast() {
				guard node !== other else { continue }
				if bit == depth {
					differing.append(number)
				} else {
					pending.append((node?.odd, other?.odd, number | 1 << bit, bit + 1))
					pending.append((node?.even, other?.even, number, bit + 1))
				}
			}
			return differing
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
	}

	fileprivate struct MemberOfLevel: Hashable {
		let level: Int
		let member: Int
	}

	private let record: LevelsRecord
	private let librariesBeneath: LibrariesBeneath
	private let indexByKey: [SeamSignature.ScopeEnum.Key: Int]
	/// By the level's index: what its own record says, or that of the library beneath whose level it is.
	private var labelsWithheldByLevel: [[String]]
	/// By the root level of a library whose places a level fills, where the record holds no level of that library: what its
	/// own file and those beneath it hide there (`LibrariesBeneath.labelsHidden(atPlacesOf:)`).
	private let labelsHiddenByFill: [SeamSignature.ScopeEnum.Key: [String]]
	/// The labels a level or member says something of, and the number of each.
	private let labels: [String]
	private let numberByLabel: [String: Int]
	private var throughCalledLibraryByKey = [SeamSignature.ScopeEnum.Key: ThroughCalledLibrary]()
	/// Where a walk of a called library's levels meets each of their places first.
	private var filledPlaces = [MemberOfLevel: (key: SeamSignature.ScopeEnum.Key, index: Int)]()

	private mutating func reachedFromBuilders() -> ReachedLevels {
		levelsReached(from: record.builders.enumerated().compactMap { builder, taken in
			indexByKey[taken.enumKey].map { Opening(level: $0, isSendable: taken.enumKey.isSendable, builder: builder) }
		})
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
			for (position, member) in record.levels[opening.level].members.enumerated() {
				guard let key = member.kind.levelHeld, let level = indexByKey[key] else { continue }
				var forms = adding(position, ofLevelAt: opening.level, to: reached.levels[index].forms)
				if case let .fill(innerKey, innerType, _, _, _) = member.kind {
					if let through = throughCalledLibrary(of: innerKey) {
						forms = Self.adding(through.forms, passingValues: innerType != nil, to: forms)
					} else if let labelsHidden = labelsHiddenByFill[innerKey] {
						GenerationWork.record(labelsHidden.count, by: .readingLevelsRecords)
						for number in labelsHidden.compactMap({ numberByLabel[$0] }) {
							forms[number] = .hidden
						}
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
					if reached.levels[known].parent != nil, reached.levels[known].formUnion(forms, aboveLibrary: formsAboveLibrary), !isPending[known] {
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
			throughCalledLibraryByKey[key] = ThroughCalledLibrary(reached: ReachedLevels(), place: nil, fieldsOnShortestWay: [], forms: FormsByLabel(labelCount: labels.count))
			let reached = levelsReached(from: [Opening(level: level, isSendable: key.isSendable, builder: 0)])
			var nearest: (index: Int, member: Int)?
			var forms: FormsByLabel?
			for (index, reachedLevel) in reached.levels.enumerated() {
				for (position, member) in record.levels[reachedLevel.opening.level].members.enumerated() {
					guard case .place = member.kind else { continue }
					let formsOfPlace = adding(position, ofLevelAt: reachedLevel.opening.level, to: reachedLevel.forms)
					nearest = nearest ?? (index, position)
					if forms?.formUnion(formsOfPlace) == nil {
						forms = formsOfPlace
					}
					let memberOfLevel = MemberOfLevel(level: reachedLevel.opening.level, member: position)
					if filledPlaces[memberOfLevel] == nil {
						filledPlaces[memberOfLevel] = (key, index)
					}
				}
			}
			// A fill binds a value of the called library's parameter from that library's level: the value is no parameter of the
			// library whose tree fills the place.
			var formsForFills = FormsByLabel(labelCount: labels.count)
			for (number, var ofLabel) in forms?.all ?? [] {
				ofLabel.fields = ofLabel.fields.map { $0.boundFromParameter(false) }
				formsForFills[number] = ofLabel
			}
			let through = ThroughCalledLibrary(
				reached: reached,
				place: nearest,
				fieldsOnShortestWay: nearest.map { fieldsOnShortestWay(toMember: $0.member, ofLevelAt: $0.index, in: reached) }?.map { $0.boundFromParameter(false) } ?? [],
				forms: formsForFills,
			)
			throughCalledLibraryByKey[key] = through
			return through
		} else {
			return nil
		}
	}

	/// `forms` beneath the member at `position` of the level at `index` of the record.
	private func adding(_ position: Int, ofLevelAt index: Int, to forms: FormsByLabel) -> FormsByLabel {
		var forms = forms
		let values = record.levels[index].members[position].values
		func set(_ label: String, to ofLabel: Forms) {
			if let number = numberByLabel[label] {
				forms[number] = ofLabel
			}
		}
		for label in labelsWithheldByLevel[index] {
			set(label, to: .hidden)
		}
		for label in values?.labelsBoundLater ?? [] {
			set(label, to: .hidden)
		}
		for field in values?.fields ?? [] {
			set(field.property.label, to: Forms(fields: [field.boundFromParameter(field.seamParameterOrigin != nil)]))
		}
		GenerationWork.record(1 + labelsWithheldByLevel[index].count + (values?.labelsBoundLater.count ?? 0) + (values?.fields.count ?? 0), by: .readingLevelsRecords)
		return forms
	}

	/// `forms` beneath a fill of a place to which a called library's levels hand `added`. A fill that isn't handed that
	/// library's level reads none of its values, and none of what it hides.
	private static func adding(_ added: FormsByLabel, passingValues: Bool, to forms: FormsByLabel) -> FormsByLabel {
		var beneath = forms
		let added = added.all
		GenerationWork.record(added.count, by: .readingLevelsRecords)
		for (number, var ofLabel) in added {
			if passingValues {
				if ofLabel.isPassed {
					ofLabel.isPassed = false
					_ = ofLabel.formUnion(forms[number] ?? .passed)
				}
				beneath[number] = ofLabel
			} else if ofLabel.isHidden {
				if ofLabel.fields.isEmpty {
					beneath[number] = .hidden
				} else {
					var above = forms[number] ?? Forms()
					above.isHidden = true
					beneath[number] = above
				}
			}
		}
		return beneath
	}

	/// The labels `forms` holds forms of.
	private func forms(in forms: FormsByLabel) -> [String: Forms] {
		forms.all.reduce(into: [:]) { $0[labels[$1.number]] = $1.forms }
	}

	/// What a type at the member at `position` of the level at `index` of `reached` reads of each label on the shortest way:
	/// the nearest declaration of each, the outermost first.
	private func fieldsOnShortestWay(toMember position: Int, ofLevelAt index: Int, in reached: ReachedLevels) -> [Field] {
		var boundNearer = Set<String>()
		var groups = [[Field]]()
		var step: (index: Int, member: Int)? = (index, position)
		while let (index, position) = step {
			let level = reached.levels[index].opening.level
			let member = record.levels[level].members[position]
			guard !reached.levels[index].handsUpPlaces(ofCallBy: member) else { break }
			if case let .fill(innerKey, innerType, _, _, _) = member.kind {
				let through = throughCalledLibraryByKey[innerKey]
				if innerType != nil, let through {
					groups.append(through.fieldsOnShortestWay.filter { !boundNearer.contains($0.property.label) })
					boundNearer.formUnion(through.fieldsOnShortestWay.map(\.property.label))
				} else {
					boundNearer.formUnion(labelsHiddenByFill[innerKey] ?? [])
					boundNearer.formUnion((through?.forms.all ?? []).filter { $0.forms.isHidden && $0.forms.fields.isEmpty }.map { labels[$0.number] })
				}
			}
			let fields = member.values?.fields ?? []
			groups.append(fields.filter { !boundNearer.contains($0.property.label) }.map { $0.boundFromParameter($0.seamParameterOrigin != nil) })
			boundNearer.formUnion(fields.map(\.property.label))
			boundNearer.formUnion(member.values?.labelsBoundLater ?? [])
			boundNearer.formUnion(labelsWithheldByLevel[level])
			GenerationWork.record(1 + fields.count, by: .readingLevelsRecords)
			step = reached.levels[index].parent
		}
		return groups.reversed().flatMap(\.self)
	}

	/// The site of a place that the library's own tree fills on every way, on the shortest way from the root level of the
	/// library that holds it.
	private func siteOfFilledPlace(_ place: MemberOfLevel) -> SeamSignature.Hole.Site? {
		guard let (key, index) = filledPlaces[place], let through = throughCalledLibraryByKey[key] else { return nil }
		return SeamSignature.Hole.Site(
			seamType: record.levels[place.level].key.seamType,
			path: way(toMember: place.member, ofLevelAt: index, in: through.reached).declaredPath.map(\.property),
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
		var way = Way()
		for (index, position) in steps.reversed() {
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
		}
		return way
	}

	/// The hole of `place`, the member at `position` of the level at `index` of `reached`.
	private func hole(of place: LevelsRecord.Place, at position: Int, ofLevelAt index: Int, in reached: ReachedLevels) -> SeamSignature.Hole {
		let reachedLevel = reached.levels[index]
		let level = record.levels[reachedLevel.opening.level]
		let member = level.members[position]
		let builder = record.builders[reachedLevel.opening.builder]
		let way = way(toMember: position, ofLevelAt: index, in: reached)
		let caseKey = level.fillCaseKey(of: member)
		let fields = fieldsOnShortestWay(toMember: position, ofLevelAt: index, in: reached)
		let forms = forms(in: adding(position, ofLevelAt: reachedLevel.opening.level, to: reachedLevel.forms))
		let labelsListed = librariesBeneath.labelsListed(atPlaceOf: caseKey, by: record.librariesBeneath)
		let labelsReplaced = labelsListed.replaced.union(place.labelsReplaced).sorted()
		GenerationWork.record(1 + forms.count + way.passedUpRoute.count + way.declaredPath.count, by: .readingLevelsRecords)
		let stack = way.stack.reversed().flatMap { entry in
			(entry.property.asLazilyInstantiatedInstanceProperty.map { [(property: $0, concreteType: entry.concreteType)] } ?? []) + [entry]
		}
		let labelsNotHanded = labelsListed.withheld.union(place.labelsWithheld).union(forms.filter(\.value.isHidden).keys)
		return SeamSignature.Hole(
			storing: place.ownerType,
			declaringModuleNames: place.declaringModuleNames,
			property: place.property,
			instantiatedType: place.instantiatedType,
			declarationLocation: place.declarationLocation,
			erasedToConcreteExistential: place.erasedToConcreteExistential,
			sitePath: way.declaredPath.map(\.property),
			declaredSitePath: way.declaredPath.dropLast() + [SeamSignature.Hole.DeclaredProperty(property: place.property, declaringType: place.ownerType, declarationLocation: place.declarationLocation)],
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
			uncarriedDeclarations: labelsNotHanded.sorted().map { SeamSignature.Hole.UncarriedDeclaration(ofLabel: $0, at: place) },
			cycleReentryDeclarations: labelsReplaced.map { SeamSignature.Hole.CycleReentryDeclaration(ofLabel: $0, at: place) },
			reenteringCallDeclarations: [],
			reenteringPlaceFields: [],
			declarationsHiddenByFields: [],
			factsOfOtherWays: Self.factsOfOtherWays(among: forms, besides: fields, labelsNotHanded: labelsNotHanded, labelsReplaced: Set(labelsReplaced), at: place),
			innerSeamType: way.firstLibrary,
			passedUpRoute: way.passedUpRoute,
			isSendable: builder.enumKey.isSendable,
		)
	}

	/// What `forms` hold of each label that the shortest way, which hands `fields`, doesn't, the labels in their order: a
	/// dictionary has none. Each of these tells of its label whether it is one of `labelsReplaced`, or, where the way hands
	/// nothing under it, one of `labelsNotHanded`, as the place's hole does.
	private static func factsOfOtherWays(among forms: [String: Forms], besides fields: [Field], labelsNotHanded: Set<String>, labelsReplaced: Set<String>, at place: LevelsRecord.Place) -> [SeamSignature.Hole.FactsOfOtherWay] {
		let fieldByLabel = Dictionary(fields.map { ($0.property.label, $0) }, uniquingKeysWith: { _, last in last })
		return forms.sorted { $0.key < $1.key }.flatMap { label, ofLabel in
			let onShortestWay = fieldByLabel[label]
			let otherFields = ofLabel.fields.filter { $0 != onShortestWay }.map(Optional.some) + (onShortestWay != nil && (ofLabel.isHidden || ofLabel.isPassed) ? [nil] : [])
			return otherFields.map { field in
				SeamSignature.Hole.FactsOfOtherWay(
					label: label,
					fields: field.map { [$0] } ?? [],
					uncarriedDeclarations: field == nil && labelsNotHanded.contains(label) ? [SeamSignature.Hole.UncarriedDeclaration(ofLabel: label, at: place)] : [],
					cycleReentryDeclarations: labelsReplaced.contains(label) ? [SeamSignature.Hole.CycleReentryDeclaration(ofLabel: label, at: place)] : [],
					reenteringCallDeclarations: [],
					reenteringPlaceFields: [],
					declarationsHiddenByFields: [],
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
	/// A declaration of `label` that some way to `place` does not hand on, of which the record holds the label alone. The run
	/// that reads it reports no finding about it: it runs again and computes the library's signature, which says which it is.
	fileprivate init(ofLabel label: String, at place: LevelsRecord.Place) {
		self.init(property: Property(label: label, typeDescription: .void(.tuple)), declaringType: place.ownerType, declarationLocation: nil, builtAfter: nil, reason: .other)
	}
}

extension SeamSignature.Hole.CycleReentryDeclaration {
	/// A declaration of `label` whose value at `place` is another than one module's, of which the record holds the label
	/// alone, as `UncarriedDeclaration.init(ofLabel:at:)`.
	fileprivate init(ofLabel label: String, at place: LevelsRecord.Place) {
		self.init(property: Property(label: label, typeDescription: .void(.tuple)), declaringType: place.ownerType, declarationLocation: nil, parameterTakingType: nil, closedOnProperty: place.property, closedOnBuiltType: place.instantiatedType, closedOnDeclaringType: place.ownerType, reenteringType: place.ownerType)
	}
}
