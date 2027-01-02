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

// What a place reached over several ways holds: one hole, the first way's, and of each label whose facts another way
// tells differently, those facts alone (`SeamSignature.Hole.FactsOfOtherWay`).

extension SeamSignature.Hole {
	/// What a hole's place holds of one label on another way that leads to it, where that differs from what the hole itself
	/// holds of the label: each list as the hole's own list of the same name, and all of them empty where nothing on that way
	/// binds the label. What a fill reads of a label depends on that label's declarations alone, so the labels differ apart
	/// from one another: a hole holds as many of these as its labels have facts, whatever number of ways lead to the place.
	public struct FactsOfOtherWay: Codable, Equatable, Sendable {
		public init(label: String, fields: [Field], uncarriedDeclarations: [UncarriedDeclaration], cycleReentryDeclarations: [CycleReentryDeclaration], reenteringCallDeclarations: [ReenteringCallDeclaration], reenteringPlaceFields: [ReenteringPlaceField], declarationsHiddenByFields: [DeclarationHiddenByField], typesTakingParameters: [PathType]) {
			self.label = label
			self.fields = fields
			self.uncarriedDeclarations = uncarriedDeclarations
			self.cycleReentryDeclarations = cycleReentryDeclarations
			self.reenteringCallDeclarations = reenteringCallDeclarations
			self.reenteringPlaceFields = reenteringPlaceFields
			self.declarationsHiddenByFields = declarationsHiddenByFields
			self.typesTakingParameters = typesTakingParameters
		}

		/// The facts of no declaration of `label`.
		init(label: String) {
			self.init(label: label, fields: [], uncarriedDeclarations: [], cycleReentryDeclarations: [], reenteringCallDeclarations: [], reenteringPlaceFields: [], declarationsHiddenByFields: [], typesTakingParameters: [])
		}

		public let label: String
		public fileprivate(set) var fields: [Field]
		public var uncarriedDeclarations: [UncarriedDeclaration]
		public internal(set) var cycleReentryDeclarations: [CycleReentryDeclaration]
		public fileprivate(set) var reenteringCallDeclarations: [ReenteringCallDeclaration]
		public fileprivate(set) var reenteringPlaceFields: [ReenteringPlaceField]
		public fileprivate(set) var declarationsHiddenByFields: [DeclarationHiddenByField]
		/// The types on that way that a field's `parameterTakingType` names, each with its module: they may stand on no other
		/// way, so the hole's `typesToOwner`, which are its first way's, can lack them.
		public fileprivate(set) var typesTakingParameters: [PathType]

		/// Whether the facts are those of `other` but for the sibling a declaration is built after.
		fileprivate func tellsAlike(_ other: Self) -> Bool {
			// One expression of all comparisons takes Swift 6.2 five seconds to check, near “the compiler is unable to type-check
			// this expression in reasonable time”.
			guard fields == other.fields, uncarriedDeclarations.count == other.uncarriedDeclarations.count else { return false }
			for (declaration, otherDeclaration) in zip(uncarriedDeclarations, other.uncarriedDeclarations) {
				guard declaration.isAlikeButForSiblingBuiltBefore(otherDeclaration) else { return false }
			}
			return cycleReentryDeclarations == other.cycleReentryDeclarations
				&& reenteringCallDeclarations == other.reenteringCallDeclarations
				&& reenteringPlaceFields == other.reenteringPlaceFields
				&& declarationsHiddenByFields == other.declarationsHiddenByFields
				&& typesTakingParameters == other.typesTakingParameters
		}
	}

	/// The hole of a place whose ways hold what `ways` do: the first of them, with the facts of each label the others tell
	/// differently, each once, in the order the ways and their lists give them. One look at each way's lists. Each of `ways`
	/// may stand for several ways itself.
	///
	/// Two ways that differ only in the sibling a declaration is built after (`UncarriedDeclaration.builtAfter`), which one
	/// remedy of an error names, tell it alike, and the first way's sibling stands for both. Ways through each property of
	/// one type tell a label in three forms at most then: built before the way's property, built after it, or on the way.
	static func joining(_ ways: [Self]) -> Self? {
		joining(telling: ways.flatMap(\.waysToldAnew))
	}

	/// The hole of a place each of whose ways is a hole of its own (`joining(_:)`), with the labels each tells of: a way
	/// tells every label it does not name as one before it does. The first way tells of every label.
	static func joining(telling ways: [(hole: Self, labelsTold: Set<String>?)]) -> Self? {
		guard var joined = ways.first?.hole else { return nil }
		guard ways.count > 1 else { return joined }
		var listsOfLabels = ListsOfLabels()
		let (firstFacts, firstIndexByLabel) = joined.factsByLabel(sharing: &listsOfLabels)
		var known = Dictionary(firstFacts.map { ($0.label, KnownFacts(first: $0)) }, uniquingKeysWith: { first, _ in first })
		var factsOfOtherWays = [FactsOfOtherWay]()
		for (way, labelsTold) in ways.dropFirst() {
			let (factsOfWay, indexByLabelOfWay) = way.factsByLabel(ofLabels: labelsTold, sharing: &listsOfLabels)
			GenerationWork.record(factsOfWay.count, by: .comparingFormsOfSeamWays)
			for facts in factsOfWay where known[facts.label, default: KnownFacts(first: FactsOfOtherWay(label: facts.label))].insert(facts) {
				factsOfOtherWays.append(facts)
			}
			let labelsOfNoDeclaration = if let labelsTold {
				labelsTold.lazy.filter { indexByLabelOfWay[$0] == nil }.compactMap { firstIndexByLabel[$0] }.sorted().map { firstFacts[$0].label }
			} else {
				firstFacts.map(\.label).filter { indexByLabelOfWay[$0] == nil }
			}
			for label in labelsOfNoDeclaration {
				let ofNoDeclaration = FactsOfOtherWay(label: label)
				if known[label]?.insert(ofNoDeclaration) == true {
					factsOfOtherWays.append(ofNoDeclaration)
				}
			}
		}
		joined.factsOfOtherWays = factsOfOtherWays
		if ways.contains(where: \.hole.hidesWayWithoutValue) {
			joined.hidesWayWithoutValue = true
		}
		return joined
	}

	/// What the ways looked at so far tell of one label, each form once. A few forms are compared one by one, the first and
	/// the last new one before the others, since most ways tell a label as one of those did.
	private struct KnownFacts {
		init(first: FactsOfOtherWay) {
			self.first = first
		}

		/// Whether `facts` tell the label in a form no facts did, which they then are the last to do.
		mutating func insert(_ facts: FactsOfOtherWay) -> Bool {
			// Most ways of a loop tell a label with the very declarations that an earlier way told it with.
			if let identity = IdentityOfFacts(facts) {
				if let firstIdentityCompared {
					guard identity != firstIdentityCompared, identitiesCompared.insert(identity) else { return false }
				} else {
					firstIdentityCompared = identity
				}
			}
			guard !facts.tellsAlike(first) else { return false }
			// Compared in place: taken out of the list, the facts are copied.
			if let last = others.indices.last {
				guard !facts.tellsAlike(others[last]) else { return false }
			}
			if others.count < Self.mostFormsComparedOneByOne {
				guard !others.dropLast().contains(where: facts.tellsAlike) else { return false }
			} else {
				if hashedForms.isEmpty {
					hashedForms = Set(others.map(HashedForm.init(facts:)))
				}
				guard hashedForms.insert(HashedForm(facts: facts)).inserted else { return false }
			}
			others.append(facts)
			return true
		}

		private static let mostFormsComparedOneByOne = 8

		private let first: FactsOfOtherWay
		/// The forms other than the first.
		private var others = [FactsOfOtherWay]()
		/// `others`, once there are more than are compared one by one.
		private var hashedForms = Set<HashedForm>()
		/// The first identity is held apart, since most places are led to in two ways, of which only the second is compared.
		private var firstIdentityCompared: IdentityOfFacts?
		private var identitiesCompared = TableByKey<IdentityOfFacts, Void>()
	}

	/// The lists of a label's declarations by the values they share, not by what these tell: facts of one identity are equal, and
	/// equal facts can have two. Good only while the ways they are read from are held.
	private enum IdentityOfFacts: Hashable {
		/// Most ways tell a label with one declaration that they leave uncarried, and nothing else.
		case oneUncarriedDeclaration(ObjectIdentifier)
		case lists(IdentityOfLists)

		/// `nil` where the facts hold what isn't shared.
		init?(_ facts: FactsOfOtherWay) {
			guard facts.reenteringCallDeclarations.isEmpty, facts.declarationsHiddenByFields.isEmpty, facts.typesTakingParameters.isEmpty else { return nil }
			self = if facts.uncarriedDeclarations.count == 1, facts.fields.isEmpty, facts.cycleReentryDeclarations.isEmpty, facts.reenteringPlaceFields.isEmpty {
				.oneUncarriedDeclaration(facts.uncarriedDeclarations[0].identity)
			} else {
				.lists(IdentityOfLists(
					fields: facts.fields.map(\.identity),
					uncarriedDeclarations: facts.uncarriedDeclarations.map(\.identity),
					cycleReentryDeclarations: facts.cycleReentryDeclarations.map(\.identity),
					reenteringPlaceFields: facts.reenteringPlaceFields.addressOfElements,
				))
			}
		}
	}

	private struct IdentityOfLists: Hashable {
		let fields: [ObjectIdentifier]
		let uncarriedDeclarations: [ObjectIdentifier]
		let cycleReentryDeclarations: [ObjectIdentifier]
		let reenteringPlaceFields: UnsafeRawPointer?
	}

	/// The lists that the facts of many ways hold of one label, each made once.
	private struct ListsOfLabels {
		/// The list of `declaration` alone.
		mutating func list(ofOnly declaration: UncarriedDeclaration) -> [UncarriedDeclaration] {
			if let known = listsOfOne[declaration.identity] {
				return known
			} else {
				let list = [declaration]
				listsOfOne[declaration.identity] = list
				return list
			}
		}

		/// `fields` by label, in the order in which they first name one. Many ways share one list of them, and most of those that
		/// don't tell a label alike.
		mutating func byLabel(_ fields: [ReenteringPlaceField]) -> [(label: String, fields: [ReenteringPlaceField])] {
			guard let address = fields.addressOfElements else { return [] }
			if let known = placeFieldsByLabel[address] {
				return known
			} else {
				var indexByLabel = [String: Int]()
				var fieldsByLabel = [(label: String, fields: [ReenteringPlaceField])]()
				for field in fields {
					let label = field.carried.field.property.label
					if let index = indexByLabel[label] {
						fieldsByLabel[index].fields.append(field)
					} else {
						indexByLabel[label] = fieldsByLabel.count
						fieldsByLabel.append((label, [field]))
					}
				}
				for index in fieldsByLabel.indices {
					let identities = fieldsByLabel[index].fields.map(\.storageIdentity)
					if let known = placeFieldsByIdentities[identities] {
						fieldsByLabel[index].fields = known
					} else {
						placeFieldsByIdentities[identities] = fieldsByLabel[index].fields
					}
				}
				placeFieldsByLabel[address] = fieldsByLabel
				return fieldsByLabel
			}
		}

		private var listsOfOne = [ObjectIdentifier: [UncarriedDeclaration]]()
		private var placeFieldsByLabel = [UnsafeRawPointer: [(label: String, fields: [ReenteringPlaceField])]]()
		/// The fields of one label, by the values that they share. Holding them keeps their identities their own.
		private var placeFieldsByIdentities = [[ObjectIdentifier]: [ReenteringPlaceField]]()
	}

	/// The facts one way tells of a label, equal to those that tell it alike (`FactsOfOtherWay.tellsAlike(_:)`).
	private struct HashedForm: Hashable {
		init(facts: FactsOfOtherWay) {
			self.facts = facts
			// A declaration can name every place of the tree it builds, each with its path, and the set hashes a form again
			// whenever it grows. So a form is hashed once, by what tells forms apart, and only equal hashes compare the rest.
			var hasher = Hasher()
			for field in facts.fields {
				hasher.combine(field.property)
				hasher.combine(field.declaringType)
				hasher.combine(field.declarationLocation)
			}
			for declaration in facts.uncarriedDeclarations {
				// The forms are all of one label, so the declaring type says which property it is, and where it's declared.
				hasher.combine(declaration.declaringType)
				hasher.combine(declaration.reason)
				hasher.combine(declaration.placesInTree.count)
				// Ways through many types to one place tell of its own declaration alike but for the way itself. Its length and a
				// few properties at each end are hashed, never all of it: a way round a loop is as long as the loop, and as many
				// ways as the loop’s square can lead round it.
				let firstPath = declaration.placesInTree.first?.path ?? []
				hasher.combine(firstPath.count)
				for property in firstPath.prefix(Self.mostPropertiesHashedAtEachEnd) {
					hasher.combine(property)
				}
				for property in firstPath.suffix(Self.mostPropertiesHashedAtEachEnd) {
					hasher.combine(property)
				}
			}
			for declaration in facts.cycleReentryDeclarations {
				hasher.combine(declaration.declaringType)
				hasher.combine(declaration.closedOnBuiltType)
				// Where many types open one type again, the ways through them differ in nothing else.
				hasher.combine(declaration.closedOnDeclaringType)
				hasher.combine(declaration.reenteringType)
			}
			hasher.combine(facts.reenteringCallDeclarations.count)
			for field in facts.reenteringPlaceFields {
				field.hashPlaces(into: &hasher)
			}
			hasher.combine(facts.declarationsHiddenByFields.count)
			hashOfContents = hasher.finalize()
			GenerationWork.record(facts.fields.count + facts.uncarriedDeclarations.count + facts.cycleReentryDeclarations.count, by: .hashingFormsOfSeamWays)
		}

		static func == (left: Self, right: Self) -> Bool {
			// The set asks this of forms of other hashes too, where they stand side by side.
			guard left.hashOfContents == right.hashOfContents else { return false }
			let tellAlike = left.facts.tellsAlike(right.facts)
			GenerationWork.record(tellAlike ? 0 : 1, by: .hashingFormsOfSeamWays)
			return tellAlike
		}

		func hash(into hasher: inout Hasher) {
			hasher.combine(hashOfContents)
		}

		private static let mostPropertiesHashedAtEachEnd = 4

		private let facts: FactsOfOtherWay
		private let hashOfContents: Int
	}

	/// The hole as ways to its place hold it, together every fact the hole holds of each label: the hole's own way first,
	/// then as many as the label told in the most forms needs. A reader that judges what a fill reads label by label reads
	/// these as it would read the hole of every way; two labels' facts beside one another say nothing of one real way, and
	/// facts told already may stand in a further way for a label it says nothing new of.
	/// Those from the seam's other root enum come last, told of the hole that holds them.
	var ways: [Self] {
		guard !factsOfOtherWays.isEmpty || !waysFromOtherRoot.isEmpty else { return [self] }
		let first = firstWay
		let factsByWay = factsByWay()
		let furtherFactsByWay = factsByWay.dropFirst()
		let labels = LabelsOfLists(of: first)
		var otherWays = factsByWay.prefix(1).map { first.telling($0, labelsOfLists: labels) }
		if !furtherFactsByWay.isEmpty {
			let ofFewestFacts = first.telling(fewestFacts(), labelsOfLists: labels)
			let labels = LabelsOfLists(of: ofFewestFacts)
			otherWays += furtherFactsByWay.map { ofFewestFacts.telling($0, labelsOfLists: labels) }
		}
		GenerationWork.record(otherWays.count + factsOfOtherWays.count, by: .findingSeamWays)
		GenerationWork.record(otherWays.reduce(0) { $0 + $1.fields.count }, by: .holdingFieldsOfSeamWays)
		return [first] + otherWays + waysFromOtherRoot.flatMap(\.ways)
	}

	/// The hole's ways, as `ways` gives them, with the labels each tells of (`joining(telling:)`): the hole's own way tells of
	/// every label, and each further way holds those labels alone that it tells otherwise than a way before it. So what the
	/// ways hold together is what the hole holds, however many labels a place on many ways lacks.
	var waysToldAnew: [(hole: Self, labelsTold: Set<String>?)] {
		guard !factsOfOtherWays.isEmpty || !waysFromOtherRoot.isEmpty else { return [(self, nil)] }
		let first = firstWay
		GenerationWork.record(factsOfOtherWays.count, by: .findingSeamWays)
		return [(first, nil)] + factsByWay().map { facts in
			var way = first
			way.typesTakingParametersOnThisWay = (typesTakingParametersOnThisWay + facts.flatMap(\.typesTakingParameters)).uniqued()
			way.fields = facts.flatMap(\.fields)
			way.uncarriedDeclarations = facts.flatMap(\.uncarriedDeclarations)
			way.cycleReentryDeclarations = facts.flatMap(\.cycleReentryDeclarations)
			way.reenteringCallDeclarations = facts.flatMap(\.reenteringCallDeclarations)
			way.reenteringPlaceFields = facts.flatMap(\.reenteringPlaceFields)
			way.declarationsHiddenByFields = facts.flatMap(\.declarationsHiddenByFields)
			return (way, Set(facts.map(\.label)))
		} + waysFromOtherRoot.flatMap(\.waysToldAnew)
	}

	/// The labels the ways to a place hold a field, a declaration its cycles rebind or an uncarried declaration of. What one way
	/// holds says nothing of a way that holds none of the label.
	struct LabelsTold {
		/// Those that every way tells of.
		var onEveryWay: Set<String>
		/// Those that some way tells of.
		var onSomeWay: Set<String>
		/// Those that some way holds a field of.
		var ofFields: Set<String>

		/// Those that some way to the place holds a field of and another tells nothing of.
		var ofFieldsSomeWayLacks: Set<String> {
			ofFields.subtracting(onEveryWay)
		}

		/// Whether some way lacks one of `labels` and nothing here says so: a fill of the place then reads the value as one that
		/// each way hands it, or as one that no way has.
		func hidesWay(without labels: Set<String>) -> Bool {
			labels.contains { label in
				!onSomeWay.contains(label) || ofFields.contains(label) && onEveryWay.contains(label)
			}
		}

		/// Those that some way to the place tells of and another doesn’t.
		var onSomeWaysOnly: Set<String> {
			onSomeWay.subtracting(onEveryWay)
		}

		fileprivate mutating func join(_ other: Self) {
			onEveryWay.formIntersection(other.onEveryWay)
			onSomeWay.formUnion(other.onSomeWay)
			ofFields.formUnion(other.ofFields)
		}
	}

	/// The labels that the ways to the place tell of, with those to the other places of its case, which the same fill fills.
	var labelsTold: LabelsTold {
		labelsToldByPlacesOfCase ?? labelsToldOnOwnWays
	}

	/// `holes`, a seam’s places, each that a fill fills told what the other places of its case tell of
	/// (`labelsToldByPlacesOfCase`), which only the judge of a fill reads. One look at the labels of each such place that shares
	/// its case.
	/// - Parameter isFilled: Whether the caller fills the place at an index, which it does for each place of a case or for none.
	static func tellingLabelsOfTheirCases(_ holes: [Self], isFilled: (Int) -> Bool) -> [Self] {
		let indicesByCase = Dictionary(grouping: holes.indices) { holes[$0].fillCaseKey }
		guard indicesByCase.count < holes.count else { return holes }
		var holesTold = holes
		for indices in indicesByCase.values where indices.count > 1 && isFilled(indices[0]) {
			var labelsTold = holes[indices[0]].labelsToldOnOwnWays
			for index in indices.dropFirst() {
				labelsTold.join(holes[index].labelsToldOnOwnWays)
			}
			GenerationWork.record(indices.count, by: .findingSeamWays)
			for index in indices {
				holesTold[index] = holes[index].ofCase(whosePlacesTell: labelsTold)
			}
		}
		return holesTold
	}

	/// The labels of the values that every way to the place, with those to the other places of its case, hands it and the library
	/// makes itself: a call of the library makes them anew and hands the place its own, whatever the caller holds.
	var labelsMadeOnEveryWay: Set<String> {
		let labelsTold = labelsTold
		var labels = labelsTold.ofFields.intersection(labelsTold.onEveryWay)
		labels.subtract(uncarriedDeclarationsOfEveryWay.map(\.property.label))
		labels.subtract(labelsReboundByCyclesOfEveryWay)
		labels.subtract(fieldsOfEveryWay.lazy.filter(\.isSeamParameter).map(\.property.label))
		return labels
	}

	private var labelsToldOnOwnWays: LabelsTold {
		var onEveryWay: Set<String>?
		var onSomeWay = Set<String>()
		var ofFields = Set<String>()
		for (way, labelsTold) in waysToldAnew {
			let labelsOfFields = Set(way.fields.map(\.property.label))
			let labelsOfWay = labelsOfFields
				.union(way.declarationsReboundByCycles.map(\.property.label))
				.union(way.uncarriedDeclarations.map(\.property.label))
			ofFields.formUnion(labelsOfFields)
			onSomeWay.formUnion(labelsOfWay)
			if let labelsTold {
				onEveryWay?.subtract(labelsTold.subtracting(labelsOfWay))
			} else {
				onEveryWay = onEveryWay?.intersection(labelsOfWay) ?? labelsOfWay
			}
		}
		return LabelsTold(onEveryWay: onEveryWay ?? [], onSomeWay: onSomeWay, ofFields: ofFields)
	}

	/// The hole as its own way to the place holds it.
	private var firstWay: Self {
		var first = self
		first.factsOfOtherWays = []
		first.waysFromOtherRoot = []
		return first
	}

	/// The facts of the hole's other ways, dealt out to as few ways as tell each label once.
	private func factsByWay() -> [[FactsOfOtherWay]] {
		var factsByWay = [[FactsOfOtherWay]]()
		var countByLabel = [String: Int]()
		for facts in factsOfOtherWays {
			let way = countByLabel[facts.label, default: 0]
			countByLabel[facts.label] = way + 1
			if way == factsByWay.count {
				factsByWay.append([facts])
			} else {
				factsByWay[way].append(facts)
			}
		}
		return factsByWay
	}

	/// Of each label another way tells differently, the facts that hold the fewest declarations, carried or not, where the
	/// hole's own hold more, and of as many the ones that leave fewer uncarried. Every way after the second repeats some facts
	/// of each label it says nothing new of, and what each way holds of labels is the largest thing a hole holds: with the
	/// hole's own repeated, a place that many siblings lead to held each sibling's declaration once more for every one of them.
	///
	/// The label alone is the key: a place holds one value for a label, and whether its type and form fit a fill’s read is asked of
	/// the place’s field.
	private func fewestFacts() -> [FactsOfOtherWay] {
		var countsByLabel = [String: (declarations: Int, uncarried: Int)]()
		for field in fields {
			countsByLabel[field.property.label, default: (0, 0)].declarations += 1
		}
		for declaration in uncarriedDeclarations {
			countsByLabel[declaration.property.label, default: (0, 0)].declarations += 1
			countsByLabel[declaration.property.label, default: (0, 0)].uncarried += 1
		}
		var labels = [String]()
		var factsByLabel = [String: FactsOfOtherWay]()
		for facts in factsOfOtherWays {
			let counts = (declarations: facts.fields.count + facts.uncarriedDeclarations.count, uncarried: facts.uncarriedDeclarations.count)
			if counts < countsByLabel[facts.label, default: (0, 0)] {
				if factsByLabel.updateValue(facts, forKey: facts.label) == nil {
					labels.append(facts.label)
				}
				countsByLabel[facts.label] = counts
			}
		}
		return labels.compactMap { factsByLabel[$0] }
	}

	/// The labels of the hole's own fields that some other way hands nothing under, so that a fill which decides on each way
	/// what it reads takes them of its caller there.
	var labelsSomeOtherWayLacks: Set<String> {
		guard !factsOfOtherWays.isEmpty || !waysFromOtherRoot.isEmpty else { return [] }
		return ways.dropFirst().reduce(into: Set()) { labels, way in
			labels.formUnion(Set(fields.map(\.property.label)).subtracting(way.fields.map(\.property.label)))
		}
	}

	/// The fields the place carries on any way to it: the hole's own, then those its other ways tell differently.
	/// It makes the list anew each time, so a reader that asks more than one thing of it keeps it.
	var fieldsOfEveryWay: [Field] {
		GenerationWork.taking(fields + factsOfOtherWays.flatMap(\.fields), by: .listingFieldsOfEveryWay) + waysFromOtherRoot.flatMap(\.fieldsOfEveryWay)
	}

	/// The labels of the fields that the place is handed on every way to it, those through the type’s other builder of the place
	/// included. One look at each way’s fields.
	var labelsHandedOnEveryWay: Set<String> {
		waysFromOtherRoot.reduce(labelsCarriedOnEveryWay) { $0.intersection($1.labelsHandedOnEveryWay) }
	}

	/// Those of the values the library makes itself that every way to the place hands it, and that no way to another place of its
	/// case is without: a fill reads none of them of its caller. Unlike `labelsMadeOnEveryWay`, it holds a value that a loop of
	/// the library makes again too, or one that hides another of its label further out: whether such a value is the right one is
	/// for the judge of the fill to say.
	var labelsOfOwnValuesOnEveryWay: Set<String> {
		labelsHandedOnEveryWay
			.intersection(labelsTold.onEveryWay)
			.subtracting(fieldsOfEveryWay.lazy.filter(\.isSeamParameter).map(\.property.label))
	}

	/// The labels the place carries a field of on every way to it. Asked of a place as its signature lists it, never of one joined
	/// for a call (`waysFromOtherRoot`): only what a library type publishes asks, and its calls hold every place.
	var labelsCarriedOnEveryWay: Set<String> {
		var labels = Set(fields.map(\.property.label))
		for facts in factsOfOtherWays where facts.fields.isEmpty {
			labels.remove(facts.label)
		}
		return labels
	}

	/// Takes from every way what calls that open a library type again hide of the labels for which `isLeftOut` holds.
	mutating func leaveOutReenterings(ofLabels isLeftOut: (String) -> Bool) {
		// Removing nothing would still copy a list that other ways share, and ways are told apart by the lists they share.
		if reenteringCallDeclarations.contains(where: { isLeftOut($0.property.label) }) {
			reenteringCallDeclarations.removeAll { isLeftOut($0.property.label) }
		}
		if reenteringPlaceFields.contains(where: { isLeftOut($0.carried.field.property.label) }) {
			reenteringPlaceFields.removeAll { isLeftOut($0.carried.field.property.label) }
		}
		for index in factsOfOtherWays.indices where isLeftOut(factsOfOtherWays[index].label) && !(factsOfOtherWays[index].reenteringCallDeclarations.isEmpty && factsOfOtherWays[index].reenteringPlaceFields.isEmpty) {
			factsOfOtherWays[index].reenteringCallDeclarations = []
			factsOfOtherWays[index].reenteringPlaceFields = []
		}
	}

	/// What calls that open the library type again hide of what fills the place on any way, and so of a place beneath that fill.
	var reenteringCallDeclarationsBeneathFill: [ReenteringCallDeclaration] {
		reenteringCallDeclarations + factsOfOtherWays.flatMap(\.reenteringCallDeclarations)
	}

	/// The same of the places whose fills make such calls.
	var reenteringPlaceFieldsBeneathFill: [ReenteringPlaceField] {
		reenteringPlaceFields + factsOfOtherWays.flatMap(\.reenteringPlaceFields)
	}

	/// What the ways after the hole’s own tell of each label, those from the seam’s other root enum last.
	var factsOfEveryOtherWay: [FactsOfOtherWay] {
		factsOfOtherWays + waysFromOtherRoot.flatMap(\.factsOfEveryOtherWay)
	}

	/// The declarations the place leaves uncarried on any way to it, as `fieldsOfEveryWay`.
	var uncarriedDeclarationsOfEveryWay: [UncarriedDeclaration] {
		uncarriedDeclarations + factsOfOtherWays.flatMap(\.uncarriedDeclarations) + waysFromOtherRoot.flatMap(\.uncarriedDeclarationsOfEveryWay)
	}

	/// The labels that something on some way to the place declares beyond the parameters of the libraries there, whether the place
	/// is handed the value or not, and also where only a loop or a call that opens a library again makes it. On every way, any
	/// other label is the caller’s.
	var labelsDeclaredOnSomeWay: Set<String> {
		var labels = labelsReboundByCyclesOfEveryWay
		labels.formUnion(uncarriedDeclarationsOfEveryWay.lazy.map(\.property.label))
		labels.formUnion(fieldsOfEveryWay.lazy.filter { $0.seamParameterOrigin == nil }.map(\.property.label))
		for way in [self] + waysFromOtherRoot {
			labels.formUnion(way.reenteringCallDeclarationsBeneathFill.lazy.map(\.property.label))
			labels.formUnion(way.reenteringPlaceFieldsBeneathFill.lazy.map(\.carried.field.property.label))
		}
		return labels
	}

	/// The declarations that parameters of the libraries on any way to the place hide, as `fieldsOfEveryWay`.
	var declarationsHiddenByFieldsOnEveryWay: [DeclarationHiddenByField] {
		declarationsHiddenByFields + factsOfOtherWays.flatMap(\.declarationsHiddenByFields) + waysFromOtherRoot.flatMap(\.declarationsHiddenByFieldsOnEveryWay)
	}

	/// The labels no fill of the place can be handed on some way to it, in whatever form its tree reads them: a declaration
	/// on that way binds the label, and the place carries no field of it there, or its field is another declaration's. A fill
	/// whose tree reads one is refused (`DependencyTreeGenerator.fillFindings`), unless it reads it only if available and
	/// nothing on those ways gives it one (`LabelsNotHanded.refuses(onlyIfAvailableReadOf:)`). A value a public mock binds from
	/// its caller's argument is not one: the caller's own can be the same value.
	var labelsNoFillIsHandedOnSomeWay: LabelsNotHanded {
		labelsNoFillIsHandedOnSomeWay(labelsHiddenOnWholeWays: labelsHiddenOnWholeWays)
	}

	/// The labels whose value the place hands its fill on every way to it, and never as an optional.
	var labelsHeldOnEveryWay: Set<String> {
		func isHeld(_ field: Field?) -> Bool {
			field.map { !$0.isReceivedOnlyIfAvailable && !$0.property.typeDescription.asInstantiatedType.isOptional } ?? false
		}
		GenerationWork.record(fields.count + factsOfOtherWays.count, by: .collectingValuesDeclaredInLibrary)
		return waysFromOtherRoot.reduce(
			Set(fields.lazy.filter(isHeld).map(\.property.label)).subtracting(factsOfOtherWays.lazy.filter { !isHeld($0.fields.first) }.map(\.label)),
		) { $0.intersection($1.labelsHeldOnEveryWay) }
	}

	/// By way that tells of every label (`waysToldAnew`, in its order), the labels that the way binds without handing them, which
	/// so hide the caller’s there, but for those bound from the caller’s own argument. One look at each such way’s declarations.
	var labelsHiddenOnWholeWays: [Set<String>] {
		[Set(uncarriedDeclarations.lazy.filter { !$0.isBoundFromCallersArgument }.map(\.property.label))] + waysFromOtherRoot.flatMap(\.labelsHiddenOnWholeWays)
	}

	/// `labelsNoFillIsHandedOnSomeWay`, for a caller that has the place’s `labelsHiddenOnWholeWays`.
	func labelsNoFillIsHandedOnSomeWay(labelsHiddenOnWholeWays: [Set<String>]) -> LabelsNotHanded {
		let labelsHidden = labelsHiddenOnWholeWays[0]
		var notHanded = LabelsNotHanded(minimumCapacity: labelsHidden.count)
		for label in labelsHidden {
			notHanded.add(label)
		}
		for field in fields where !notHanded.isEmpty {
			notHanded.remove(field.property.label)
		}
		for declaration in uncarriedDeclarations where isNearerThanFields(declaration) {
			notHanded.add(declaration.property.label)
		}
		for declaration in cycleReentryDeclarations {
			notHanded.add(declaration.property.label)
		}
		for declaration in reenteringCallDeclarations {
			notHanded.add(declaration.property.label)
		}
		if !notHanded.isEmpty {
			// Each list is read where it stands: joined into one, every value that the place is handed would be copied.
			for field in fields {
				notHanded.bind(field.property)
			}
			for declaration in uncarriedDeclarations {
				notHanded.bind(declaration.property)
			}
			for declaration in cycleReentryDeclarations {
				notHanded.bind(declaration.property)
			}
			for declaration in reenteringCallDeclarations {
				notHanded.bind(declaration.property)
			}
			for field in reenteringPlaceFields {
				notHanded.bind(field.carried.field.property)
			}
		}
		for facts in factsOfOtherWays {
			if !facts.cycleReentryDeclarations.isEmpty
				|| !facts.reenteringCallDeclarations.isEmpty
				|| facts.uncarriedDeclarations.contains(where: { facts.fields.isEmpty ? !$0.isBoundFromCallersArgument : isNearerThanFields($0) })
			{
				notHanded.add(labelOf: facts)
			}
		}
		for way in waysFromOtherRoot {
			notHanded.formUnion(way.labelsNoFillIsHandedOnSomeWay)
		}
		return notHanded
	}

	/// The labels that no fill of a place is handed on some way to it, each with what those ways bind of it.
	struct LabelsNotHanded {
		/// By label, the properties under it that a way which hands no value of it binds, carried or not.
		private var boundByLabel = [String: Set<Property>]()

		init(minimumCapacity: Int = 0) {
			boundByLabel.reserveCapacity(minimumCapacity)
		}

		var isEmpty: Bool {
			boundByLabel.isEmpty
		}

		var labels: Set<String> {
			Set(boundByLabel.keys)
		}

		/// Whether the ways that hand no value of a label are told of the same labels as `other`'s, and bind the same of each, in
		/// whatever order.
		func tellsTheSame(as other: Self) -> Bool {
			boundByLabel == other.boundByLabel
		}

		/// Whether a type that receives `property` only if available is refused: a declaration on a way that hands no value of the
		/// label would give it one. Where none would, the type is handed `nil`, as in one module: the nearest declaration of a label
		/// hides those above it whatever its type, and one above it that would give the type a value is an error of its own there
		/// (`DependencyTreeGenerator.validatePropertiesAreFulfillable`).
		func refuses(onlyIfAvailableReadOf property: Property) -> Bool {
			boundByLabel[property.label]?.contains { ScopeGenerator.provides($0, aFormReadBy: property) } == true
		}

		/// Adds `label`, which a way hands no value of. What that way binds follows (`bind(_:)`).
		fileprivate mutating func add(_ label: String) {
			boundByLabel[label, default: []].formUnion([])
		}

		/// Takes `label` out, which the one way told of so far hands a value of.
		fileprivate mutating func remove(_ label: String) {
			boundByLabel[label] = nil
		}

		/// Adds the label that `facts` tell of a way that hands no value of it, with what that way binds under it.
		fileprivate mutating func add(labelOf facts: FactsOfOtherWay) {
			add(facts.label)
			for field in facts.fields where field.property.label == facts.label {
				bind(field.property)
			}
			for declaration in facts.uncarriedDeclarations where declaration.property.label == facts.label {
				bind(declaration.property)
			}
			for declaration in facts.cycleReentryDeclarations where declaration.property.label == facts.label {
				bind(declaration.property)
			}
			for declaration in facts.reenteringCallDeclarations where declaration.property.label == facts.label {
				bind(declaration.property)
			}
			for field in facts.reenteringPlaceFields where field.carried.field.property.label == facts.label {
				bind(field.carried.field.property)
			}
		}

		mutating func formUnion(_ other: Self) {
			guard !isEmpty else {
				self = other
				return
			}
			for (label, properties) in other.boundByLabel {
				boundByLabel[label, default: []].formUnion(properties)
			}
		}

		/// Adds `property`, which a way binds, unless a value of its label is handed on every way.
		fileprivate mutating func bind(_ property: Property) {
			if let index = boundByLabel.index(forKey: property.label) {
				boundByLabel.values[index].insert(property)
			}
		}
	}

	/// What a way to the place binds, carried to the place or not.
	private static func propertiesBound(fields: [Field], uncarriedDeclarations: [UncarriedDeclaration], cycleReentryDeclarations: [CycleReentryDeclaration], reenteringCallDeclarations: [ReenteringCallDeclaration], reenteringPlaceFields: [ReenteringPlaceField]) -> [Property] {
		var properties = fields.map(\.property)
		properties += uncarriedDeclarations.lazy.map(\.property)
		properties += cycleReentryDeclarations.lazy.map(\.property)
		properties += reenteringCallDeclarations.lazy.map(\.property)
		properties += reenteringPlaceFields.lazy.map(\.carried.field.property)
		return properties
	}

	/// Whether nothing that the place's own way binds of the label of `property`, carried or not, gives a type that receives it
	/// only if available a value, so that the type is handed `nil` (`LabelsNotHanded.refuses(onlyIfAvailableReadOf:)`).
	/// - Parameter values: What the place holds of the label (`valuesByLabel(fieldsBoundByFill:)`).
	/// - Parameter calledCopyDeclarations: What calls inside the fills of the library's call leave uncarried of the label.
	func bindsNothing(forOnlyIfAvailableReadOf property: Property, among values: ValuesOfLabel, besides calledCopyDeclarations: [UncarriedDeclaration]) -> Bool {
		let uncarriedDeclarations = values.uncarriedDeclarations + calledCopyDeclarations
		var propertiesBound = Self.propertiesBound(fields: values.fields, uncarriedDeclarations: uncarriedDeclarations, cycleReentryDeclarations: values.declarationsReboundByCycles, reenteringCallDeclarations: values.reenteringCallDeclarations, reenteringPlaceFields: values.reenteringPlaceFields)
		if property.label == self.property.label {
			// The declaration that tells where the place is left `nil` (`declarationLeavingNil`) isn't among those rebound.
			propertiesBound += cycleReentryDeclarations.lazy.map(\.property).filter { $0 == self.property }
		}
		return !propertiesBound.contains { ScopeGenerator.provides($0, aFormReadBy: property) }
	}

	/// Whether `declaration`, which the place leaves uncarried, is one that a called copy of a fill on the place's path leaves
	/// uncarried: that is nearer the place than every field of its label.
	func isNearerThanFields(_ declaration: UncarriedDeclaration) -> Bool {
		guard !declaration.isBoundFromCallersArgument, case let .boundByPassingUpSeam(_, _, place) = declaration.reason else { return false }
		return !place.isPresentation(of: self)
	}

	/// Whether a fill of the place is refused on some way to it because its tree reads a label in a form that the place's
	/// field of that label doesn't give it. The labels no form of which it can be handed are
	/// `labelsNoFillIsHandedOnSomeWay`.
	/// - Parameter readsOfLabel: What the fill's tree reads of a label from above it, each read with whether the tree requires
	///   it and whether a memo that some route hands the fill in the field's place gives it. None of a label it doesn't read.
	func refusesFill(readsOfLabel: (_ label: String) -> [(property: Property, isRequired: Bool, isGivenByMemo: Bool)]) -> Bool {
		func refuses(fields: [Field], hidden declarationsHiddenByFields: [DeclarationHiddenByField], uncarried uncarriedDeclarations: [UncarriedDeclaration]) -> Bool {
			// Most fills read each label as its field gives it, so the lists are read again only for a label one reads otherwise.
			var otherReads = [String: [(property: Property, isRequired: Bool)]]()
			var labelsLookedAt = Set<String>()
			for field in fields {
				let label = field.property.label
				guard labelsLookedAt.insert(label).inserted else { continue }
				let reads = readsOfLabel(label).filter { !$0.isGivenByMemo && !field.provides($0.property) }
				if !reads.isEmpty {
					otherReads[label] = reads.map { ($0.property, $0.isRequired) }
				}
			}
			guard !otherReads.isEmpty else { return false }
			func byLabelReadOtherwise<Fact>(_ facts: [Fact], _ label: (Fact) -> String) -> [String: [Fact]] {
				Dictionary(grouping: facts.filter { otherReads[label($0)] != nil }, by: label)
			}
			let fieldsByLabel = byLabelReadOtherwise(fields, \.property.label)
			let hiddenByLabel = byLabelReadOtherwise(declarationsHiddenByFields, \.property.label)
			let uncarriedByLabel = byLabelReadOtherwise(uncarriedDeclarations, \.property.label)
			return otherReads.contains { label, reads in
				let fields = fieldsByLabel[label] ?? []
				return reads.contains { property, isRequired in
					guard !fields.contains(where: { $0.provides(property) }) else { return false }
					return isRequired && fields.contains { $0.holdsOnlyOptionally(property) }
						|| declarationHiddenByField(providing: property, fields: fields, hidden: hiddenByLabel[label] ?? [], uncarried: uncarriedByLabel[label] ?? []) != nil
						|| fields.first?.originOfParameter(unableToTake: property, onlyIfAvailable: !isRequired) != nil
				}
			}
		}
		return refuses(fields: fields, hidden: declarationsHiddenByFields, uncarried: uncarriedDeclarations)
			|| factsOfOtherWays.contains { refuses(fields: $0.fields, hidden: $0.declarationsHiddenByFields, uncarried: $0.uncarriedDeclarations) }
			|| waysFromOtherRoot.contains { $0.refusesFill(readsOfLabel: readsOfLabel) }
	}

	/// Whether `property`, which a type in a fill's tree receives, is the one the fill builds, or its instance.
	func builds(_ property: Property) -> Bool {
		[self.property, self.property.asLazilyInstantiatedInstanceProperty]
			.compactMap(\.self)
			.contains { $0 == property || $0 == property.asUnwrappedProperty }
	}

	/// What the hole's own lists and its fill hold of one label, each in its list's order.
	struct ValuesOfLabel {
		fileprivate(set) var fields = [Field]()
		/// The fields that the place's own case takes (`enumPlace`).
		fileprivate(set) var fieldsOfOwnCase = [Field]()
		fileprivate(set) var uncarriedDeclarations = [UncarriedDeclaration]()
		fileprivate(set) var declarationsReboundByCycles = [CycleReentryDeclaration]()
		fileprivate(set) var reenteringCallDeclarations = [ReenteringCallDeclaration]()
		fileprivate(set) var reenteringPlaceFields = [ReenteringPlaceField]()
		fileprivate(set) var declarationsHiddenByFields = [DeclarationHiddenByField]()
		/// The fields that the place's fill binds from what it is handed.
		fileprivate(set) var fieldsBoundByFill = [Field]()

		/// The declaration that the place leaves uncarried of the label of `property`, which a type receives: the first that would
		/// give the type a value, or else the first.
		func uncarriedDeclaration(for property: Property) -> UncarriedDeclaration? {
			uncarriedDeclarations.first { ScopeGenerator.provides($0.property, aFormReadBy: property) } ?? uncarriedDeclarations.first
		}
	}

	/// What the hole's own lists and its fill hold of each label.
	struct ValuesByLabel {
		fileprivate var valuesByLabel = [String: ValuesOfLabel]()

		subscript(label: String) -> ValuesOfLabel {
			valuesByLabel[label] ?? ValuesOfLabel()
		}
	}

	/// What the hole's own lists and `fieldsBoundByFill`, those of its fill, hold of each label. Each list is gone through once,
	/// so a reader that asks for many labels keeps the answer.
	func valuesByLabel(fieldsBoundByFill: [Field]) -> ValuesByLabel {
		var byLabel = ValuesByLabel()
		for field in fields {
			byLabel.valuesByLabel[field.property.label, default: .init()].fields.append(field)
		}
		for field in enumPlace?.values ?? [] {
			byLabel.valuesByLabel[field.property.label, default: .init()].fieldsOfOwnCase.append(field)
		}
		for declaration in uncarriedDeclarations {
			byLabel.valuesByLabel[declaration.property.label, default: .init()].uncarriedDeclarations.append(declaration)
		}
		for declaration in declarationsReboundByCycles {
			byLabel.valuesByLabel[declaration.property.label, default: .init()].declarationsReboundByCycles.append(declaration)
		}
		for declaration in reenteringCallDeclarations {
			byLabel.valuesByLabel[declaration.property.label, default: .init()].reenteringCallDeclarations.append(declaration)
		}
		for field in reenteringPlaceFields {
			byLabel.valuesByLabel[field.carried.field.property.label, default: .init()].reenteringPlaceFields.append(field)
		}
		for declaration in declarationsHiddenByFields {
			byLabel.valuesByLabel[declaration.property.label, default: .init()].declarationsHiddenByFields.append(declaration)
		}
		for field in fieldsBoundByFill {
			byLabel.valuesByLabel[field.property.label, default: .init()].fieldsBoundByFill.append(field)
		}
		return byLabel
	}

	/// The declaration of the wrapper `property` that a field of its label, a parameter of a seam whose struct carries it, hides
	/// on the place's path, with that field, where `property` is a `LazilyInstantiated` or `SendableLazilyInstantiated` the
	/// declaration provides: the nearest such declaration a fill's field hides (`declarationsHiddenByFields`), or the nearest a
	/// passing-up seam binds above its call that presents the place itself, which the place's own field of a parameter of its
	/// seam hides.
	func declarationHiddenByField(providing property: Property, among values: ValuesOfLabel) -> (declaration: DeclarationHiddenByField, field: Field)? {
		declarationHiddenByField(providing: property, fields: values.fields, hidden: values.declarationsHiddenByFields, uncarried: values.uncarriedDeclarations)
	}

	private func declarationHiddenByField(providing property: Property, fields: [Field], hidden declarationsHiddenByFields: [DeclarationHiddenByField], uncarried uncarriedDeclarations: [UncarriedDeclaration]) -> (declaration: DeclarationHiddenByField, field: Field)? {
		guard property.asLazilyInstantiatedInstanceProperty != nil else { return nil }
		func providesRead(_ declared: Property) -> Bool {
			declared == property || (property.typeDescription.isOptional && declared == property.asUnwrappedProperty)
		}
		guard let field = fields.first(where: { $0.property.label == property.label }) else { return nil }
		if let declaration = declarationsHiddenByFields.first(where: { $0.property.label == property.label && providesRead($0.property) }) {
			return (declaration, field)
		} else if field.isSeamParameter,
		          let declaration = uncarriedDeclarations.first(where: { declaration in
		          	guard declaration.property.label == property.label, providesRead(declaration.property), case let .boundByPassingUpSeam(_, _, place) = declaration.reason else { return false }
		          	return place.isPresentation(of: self)
		          }),
		          case let .boundByPassingUpSeam(_, _, place) = declaration.reason
		{
			return (DeclarationHiddenByField(property: declaration.property, declaringType: declaration.declaringType, declarationLocation: declaration.declarationLocation, calledSeam: place.seamType, receivingSeam: scopeSeamType), field)
		} else {
			return nil
		}
	}

	/// `holes`, in their order but for the cases (`fillCaseKey`) whose first way leads once more round a loop: that one changes
	/// places with the one that the fewest properties lead to. A fill of the case stands for all of them, and what its tree
	/// passes on names the whole way to the first one: were that a way round, every library in a chain would double the way of
	/// the one before it. A way that passes no property twice is no longer than the properties there are, so it stays first.
	static func shortestWayFirst(among holes: [Self]) -> [Self] {
		var ordered = holes
		var firstByCase = [String: (index: Int, leadsRound: Bool)]()
		for (index, hole) in holes.enumerated() where hole.enumPlace != nil {
			let caseKey = hole.fillCaseKey
			if let first = firstByCase[caseKey] {
				if first.leadsRound, hole.propertiesOnWay < ordered[first.index].propertiesOnWay {
					ordered.swapAt(first.index, index)
					firstByCase[caseKey]?.leadsRound = hole.leadsRound
				}
			} else {
				firstByCase[caseKey] = (index, hole.leadsRound)
			}
		}
		return ordered
	}

	/// How many properties lead to the place, the calls that pass it up included.
	private var propertiesOnWay: Int {
		passedUpRoute.count + declaredSitePath.count
	}

	/// Whether the way to the place passes a property twice.
	private var leadsRound: Bool {
		var passed = Set<DeclaredProperty>()
		return declaredSitePath.contains { !passed.insert($0).inserted } || passedUpRoute.contains { !passed.insert($0).inserted }
	}

	/// The types a field of any way to the place may name as the one that takes it as a parameter (`Field.parameterTakingType`):
	/// those on the hole's own way, then those its other ways' facts hold.
	var typesOfEveryWay: [PathType] {
		typesToOwner + typesTakingParametersOnThisWay + factsOfOtherWays.flatMap(\.typesTakingParameters) + waysFromOtherRoot.flatMap(\.typesOfEveryWay)
	}

	/// How a loop builds the owner of the place again inside a `@Sendable` function that no caller can hand the place's builder,
	/// so that the place is `nil` there, on some way to it, or `nil` where no loop does. The place itself is built only if
	/// available, so a library can leave it so, and only an app that fills it is refused
	/// (`FillFinding.Kind.leftNilOnCycleReentry`).
	///
	/// It is kept among the cycle's declarations as the one of the place's own property, which no cycle rebinds: a place's own
	/// label is no value that its builder is handed.
	var declarationLeavingNil: CycleReentryDeclaration? {
		cycleReentryDeclarations.first { $0.property == property }
			?? factsOfOtherWays.lazy.flatMap(\.cycleReentryDeclarations).first { $0.property == property }
			?? waysFromOtherRoot.lazy.compactMap(\.declarationLeavingNil).first
	}

	/// The declarations that cycles hand the place's owner anew (`cycleReentryDeclarations`), without the one that tells where the
	/// place is left `nil` (`declarationLeavingNil`).
	var declarationsReboundByCycles: [CycleReentryDeclaration] {
		cycleReentryDeclarations.filter { $0.property != property }
	}

	/// The labels that cycles hand the place's owner anew on any way to it.
	var labelsReboundByCyclesOfEveryWay: Set<String> {
		Set(declarationsReboundByCycles.map(\.property.label) + factsOfOtherWays.flatMap(\.cycleReentryDeclarations).map(\.property.label))
			.union(waysFromOtherRoot.flatMap(\.labelsReboundByCyclesOfEveryWay))
	}

	/// Whether a cycle builds the place again on any way to it (`cycleReentryDeclarations`, `reenteringCallDeclarations`,
	/// `reenteringPlaceFields`).
	var isBuiltAgainOnAnyWay: Bool {
		!cycleReentryDeclarations.isEmpty || !reenteringCallDeclarations.isEmpty || !reenteringPlaceFields.isEmpty
			|| factsOfOtherWays.contains { !$0.cycleReentryDeclarations.isEmpty || !$0.reenteringCallDeclarations.isEmpty || !$0.reenteringPlaceFields.isEmpty }
			|| waysFromOtherRoot.contains(where: \.isBuiltAgainOnAnyWay)
	}

	/// What the hole's own lists hold of each label, or of each of `labels` where some are given, in the order the lists
	/// first hold it, with the index of each label's facts. `listsOfLabels` holds the lists that ways share: nearly every
	/// declaration stands alone under its label. The caller holds the declarations as long.
	private func factsByLabel(ofLabels labels: Set<String>? = nil, sharing listsOfLabels: inout ListsOfLabels) -> (facts: [FactsOfOtherWay], indexByLabel: [String: Int]) {
		var facts = [FactsOfOtherWay]()
		facts.reserveCapacity(fields.count + uncarriedDeclarations.count)
		var indexByLabel = [String: Int](minimumCapacity: fields.count + uncarriedDeclarations.count)
		func index(of label: String) -> Int {
			if let index = indexByLabel[label] {
				return index
			} else {
				indexByLabel[label] = facts.count
				facts.append(FactsOfOtherWay(label: label))
				return facts.count - 1
			}
		}
		for field in fields where labels?.contains(field.property.label) != false {
			facts[index(of: field.property.label)].fields.append(field)
		}
		for declaration in uncarriedDeclarations where labels?.contains(declaration.property.label) != false {
			let index = index(of: declaration.property.label)
			if facts[index].uncarriedDeclarations.isEmpty {
				facts[index].uncarriedDeclarations = listsOfLabels.list(ofOnly: declaration)
			} else {
				facts[index].uncarriedDeclarations.append(declaration)
			}
		}
		for declaration in cycleReentryDeclarations where labels?.contains(declaration.property.label) != false {
			facts[index(of: declaration.property.label)].cycleReentryDeclarations.append(declaration)
		}
		// Looked through in place: a way tells of few of the many labels that the calls of a large loop bind, and each declaration
		// taken out of the list is copied.
		let reenteringCallDeclarations = reenteringCallDeclarations
		for position in reenteringCallDeclarations.indices where labels?.contains(reenteringCallDeclarations[position].property.label) != false {
			facts[index(of: reenteringCallDeclarations[position].property.label)].reenteringCallDeclarations.append(reenteringCallDeclarations[position])
		}
		for (label, fields) in listsOfLabels.byLabel(reenteringPlaceFields) where labels?.contains(label) != false {
			facts[index(of: label)].reenteringPlaceFields = fields
		}
		for declaration in declarationsHiddenByFields where labels?.contains(declaration.property.label) != false {
			facts[index(of: declaration.property.label)].declarationsHiddenByFields.append(declaration)
		}
		let namesOfTakingTypes = Set(fields.compactMap(\.parameterTakingType))
		if !namesOfTakingTypes.isEmpty {
			let takingTypes = Dictionary(grouping: (typesToOwner + typesTakingParametersOnThisWay).filter { namesOfTakingTypes.contains($0.type) }.uniqued(), by: \.type)
			for index in facts.indices {
				facts[index].typesTakingParameters = facts[index].fields.compactMap(\.parameterTakingType).uniqued().flatMap { takingTypes[$0, default: []] }
			}
		}
		return (facts, indexByLabel)
	}

	/// The labels each of a hole's lists tells of.
	private struct LabelsOfLists {
		init(of hole: SeamSignature.Hole) {
			fields = Set(hole.fields.map(\.property.label))
			uncarriedDeclarations = Set(hole.uncarriedDeclarations.map(\.property.label))
			cycleReentryDeclarations = Set(hole.cycleReentryDeclarations.map(\.property.label))
			reenteringCallDeclarations = Set(hole.reenteringCallDeclarations.map(\.property.label))
			reenteringPlaceFields = Set(hole.reenteringPlaceFields.map(\.carried.field.property.label))
			declarationsHiddenByFields = Set(hole.declarationsHiddenByFields.map(\.property.label))
			GenerationWork.record(fields.count + uncarriedDeclarations.count + cycleReentryDeclarations.count, by: .findingSeamWays)
		}

		let fields: Set<String>
		let uncarriedDeclarations: Set<String>
		let cycleReentryDeclarations: Set<String>
		let reenteringCallDeclarations: Set<String>
		let reenteringPlaceFields: Set<String>
		let declarationsHiddenByFields: Set<String>
	}

	/// The hole with `facts` in place of what it holds of their labels, each where the hole's lists hold the label first, or
	/// at their end.
	private func telling(_ facts: [FactsOfOtherWay], labelsOfLists: LabelsOfLists) -> Self {
		let indexByLabel = Dictionary(facts.enumerated().map { ($1.label, $0) }, uniquingKeysWith: { first, _ in first })
		func told<Fact>(_ own: [Fact], holding labels: Set<String>, _ list: (Int) -> [Fact], label: (Fact) -> String) -> [Fact] {
			// A list that holds none of the labels, on either way, stays the hole's own, not a copy for every way. The labels of a
			// list are looked up, not looked through: a place beneath many types can lack hundreds of labels on each of its ways.
			guard facts.indices.contains(where: { !list($0).isEmpty || labels.contains(facts[$0].label) }) else { return own }
			GenerationWork.record(own.count, by: .findingSeamWays)
			var isPlaced = Array(repeating: false, count: facts.count)
			var told = [Fact]()
			for fact in own {
				if let index = indexByLabel[label(fact)] {
					if !isPlaced[index] {
						isPlaced[index] = true
						told += list(index)
					}
				} else {
					told.append(fact)
				}
			}
			for index in facts.indices where !isPlaced[index] {
				told += list(index)
			}
			return told
		}
		var way = self
		way.typesTakingParametersOnThisWay = (typesTakingParametersOnThisWay + facts.flatMap(\.typesTakingParameters)).uniqued()
		way.fields = told(fields, holding: labelsOfLists.fields) {
			facts[$0].fields
		} label: {
			$0.property.label
		}
		way.uncarriedDeclarations = told(uncarriedDeclarations, holding: labelsOfLists.uncarriedDeclarations) {
			facts[$0].uncarriedDeclarations
		} label: {
			$0.property.label
		}
		way.cycleReentryDeclarations = told(cycleReentryDeclarations, holding: labelsOfLists.cycleReentryDeclarations) {
			facts[$0].cycleReentryDeclarations
		} label: {
			$0.property.label
		}
		way.reenteringCallDeclarations = told(reenteringCallDeclarations, holding: labelsOfLists.reenteringCallDeclarations) {
			facts[$0].reenteringCallDeclarations
		} label: {
			$0.property.label
		}
		way.reenteringPlaceFields = told(reenteringPlaceFields, holding: labelsOfLists.reenteringPlaceFields) {
			facts[$0].reenteringPlaceFields
		} label: {
			$0.carried.field.property.label
		}
		way.declarationsHiddenByFields = told(declarationsHiddenByFields, holding: labelsOfLists.declarationsHiddenByFields) {
			facts[$0].declarationsHiddenByFields
		} label: {
			$0.property.label
		}
		return way
	}
}

extension SeamSignature.Hole.UncarriedDeclaration {
	/// Whether the declaration is `other` but for the sibling it is built after, and for whether a file told of it. Each way to a
	/// place asks this of every value above the place, so what most often differs is compared first, and no copy is made.
	fileprivate func isAlikeButForSiblingBuiltBefore(_ other: Self) -> Bool {
		guard identity != other.identity else { return true }
		guard declarationLocation == other.declarationLocation, isBoundFromCallersArgument == other.isBoundFromCallersArgument, isBuildableAboveSeam == other.isBuildableAboveSeam, holdsPlaceFilledElsewhere == other.holdsPlaceFilledElsewhere, isHandedOn == other.isHandedOn, property == other.property, declaringType == other.declaringType, parameterTakingType == other.parameterTakingType else { return false }
		return reason == other.reason && labelsHeldAboveSeam == other.labelsHeldAboveSeam && placesInTree == other.placesInTree
	}
}

extension Property {
	/// Whether a field that hands this property gives a receive of `property` its value: also the instance of a wrapper, and a
	/// value to a type that receives it as an optional.
	func provides(_ property: Property) -> Bool {
		self == property
			|| (property.typeDescription.isOptional && self == property.asUnwrappedProperty)
			|| asLazilyInstantiatedInstancePropertyOfDeclaredBinding.map { $0 == property || (property.typeDescription.isOptional && $0 == property.asUnwrappedProperty) } == true
	}
}

/// How a field of a place answers what a fill's tree reads of its label: one rule for the judge of the fills
/// (`DependencyTreeGenerator.fillFindings`) and for the facts, which ask the caller for nothing that a refused fill reads.
extension SeamSignature.Hole.Field {
	/// Whether the field gives a receive of `property` its value.
	func provides(_ property: Property) -> Bool {
		self.property.provides(property)
	}

	/// Whether the field holds the value of `property`, but may be `nil`.
	func holdsOnlyOptionally(_ property: Property) -> Bool {
		self.property.typeDescription.isOptional && self.property.asUnwrappedProperty == property
	}

	/// The origin of the field where it is a parameter of a seam that can't take the form of `property` too, or `nil`. A
	/// pass-through takes each form its receivers receive, so where one parameter can take the reader’s form too, the seam would
	/// take that parameter, which provides the field’s form: inline reads the caller’s declaration, which a deferred field’s fill
	/// reads too. The seam’s own property is a parameter as declared, and provides only what it provides.
	func originOfParameter(unableToTake property: Property, onlyIfAvailable: Bool) -> SeamParameterOrigin? {
		guard !isBoundByPublicMockRoot, let origin = seamParameterOrigin else { return nil }
		let read = onlyIfAvailable && !property.typeDescription.isOptional ? property.asOptionalProperty : property
		return !origin.isPassThrough || DependencyTreeGenerator.providingForm(among: [self.property, read]) == nil ? origin : nil
	}
}

extension SeamSignature.Hole.ReenteringPlaceField {
	/// Combines what tells apart the fields of one label: where a loop leads back to many places, its ways differ in nothing but
	/// the places whose fills they enter again.
	fileprivate func hashPlaces(into hasher: inout Hasher) {
		hasher.combine(carried.field.declaringType)
		hasher.combine(carried.reenteringPlace.ownerType)
		hasher.combine(carried.reenteringPlace.property.label)
		hasher.combine(carried.callProperty.label)
		hasher.combine(reenteredPlace.ownerType)
		hasher.combine(reenteredPlace.property.label)
	}
}

extension Array {
	/// Where the list's elements stand, which copies of the list share; `nil` where it has none.
	var addressOfElements: UnsafeRawPointer? {
		isEmpty ? nil : withUnsafeBufferPointer { UnsafeRawPointer($0.baseAddress) }
	}
}
