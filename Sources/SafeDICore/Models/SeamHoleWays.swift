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
	public struct FactsOfOtherWay: Codable, Hashable, Sendable {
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

		/// The facts of `label` where `field` alone is handed under it, or nothing where there is none.
		init(label: String, field: Field?) {
			self.init(label: label)
			fields = field.map { [$0] } ?? []
		}

		public let label: String
		public fileprivate(set) var fields: [Field]
		public var uncarriedDeclarations: [UncarriedDeclaration]
		public fileprivate(set) var cycleReentryDeclarations: [CycleReentryDeclaration]
		public fileprivate(set) var reenteringCallDeclarations: [ReenteringCallDeclaration]
		public fileprivate(set) var reenteringPlaceFields: [ReenteringPlaceField]
		public fileprivate(set) var declarationsHiddenByFields: [DeclarationHiddenByField]
		/// The types on that way that a field's `parameterTakingType` names, each with its module: they may stand on no other
		/// way, so the hole's `typesToOwner`, which are its first way's, can lack them.
		public fileprivate(set) var typesTakingParameters: [PathType]

		/// The facts with no sibling named that a declaration is built after.
		fileprivate var namingNoSiblingBuiltBefore: Self {
			guard uncarriedDeclarations.contains(where: { $0.builtAfter != nil }) else { return self }
			var facts = self
			facts.uncarriedDeclarations = uncarriedDeclarations.map(\.namingNoSiblingBuiltBefore)
			return facts
		}

		/// Whether the facts are those of `other` but for the sibling a declaration is built after.
		fileprivate func tellsAlike(_ other: Self) -> Bool {
			fields == other.fields
				&& uncarriedDeclarations.count == other.uncarriedDeclarations.count
				&& zip(uncarriedDeclarations, other.uncarriedDeclarations).allSatisfy { $0.declarationLocation == $1.declarationLocation && ($0 == $1 || $0.namingNoSiblingBuiltBefore == $1.namingNoSiblingBuiltBefore) }
				&& cycleReentryDeclarations == other.cycleReentryDeclarations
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
		joining(telling: ways.flatMap(\.ways).map { ($0, nil) })
	}

	/// The hole of a place each of whose ways is a hole of its own (`joining(_:)`), with the labels each tells of: a way
	/// tells every label it does not name as one before it does. The first way tells of every label.
	static func joining(telling ways: [(hole: Self, labelsTold: Set<String>?)]) -> Self? {
		guard var joined = ways.first?.hole else { return nil }
		guard ways.count > 1 else { return joined }
		let firstFacts = joined.factsByLabel()
		var known = Dictionary(firstFacts.map { ($0.label, KnownFacts(first: $0)) }, uniquingKeysWith: { first, _ in first })
		var factsOfOtherWays = [FactsOfOtherWay]()
		for (way, labelsTold) in ways.dropFirst() {
			let factsOfWay = way.factsByLabel(ofLabels: labelsTold)
			GenerationWork.record(factsOfWay.count, by: .comparingFormsOfSeamWays)
			for facts in factsOfWay where known[facts.label, default: KnownFacts(first: FactsOfOtherWay(label: facts.label))].insert(facts) {
				factsOfOtherWays.append(facts)
			}
			let labelsOfWay = Set(factsOfWay.map(\.label))
			for facts in firstFacts where !labelsOfWay.contains(facts.label) && labelsTold?.contains(facts.label) != false {
				let ofNoDeclaration = FactsOfOtherWay(label: facts.label)
				if known[facts.label]?.insert(ofNoDeclaration) == true {
					factsOfOtherWays.append(ofNoDeclaration)
				}
			}
		}
		joined.factsOfOtherWays = factsOfOtherWays
		return joined
	}

	/// What the ways looked at so far tell of one label, each form once. A few forms are compared one by one, the first and
	/// the last new one before the others, since most ways tell a label as one of those did: hashing a form costs as much as
	/// comparing it with many.
	private struct KnownFacts {
		init(first: FactsOfOtherWay) {
			self.first = first
		}

		/// Whether `facts` tell the label in a form no facts did, which they then are the last to do.
		mutating func insert(_ facts: FactsOfOtherWay) -> Bool {
			guard !facts.tellsAlike(first), !(others.last.map(facts.tellsAlike) ?? false) else { return false }
			if others.count < Self.mostFormsComparedOneByOne {
				guard !others.dropLast().contains(where: facts.tellsAlike) else { return false }
			} else {
				if hashedForms.isEmpty {
					hashedForms = Set(others.map(\.namingNoSiblingBuiltBefore))
				}
				guard hashedForms.insert(facts.namingNoSiblingBuiltBefore).inserted else { return false }
			}
			others.append(facts)
			return true
		}

		private static let mostFormsComparedOneByOne = 8

		private let first: FactsOfOtherWay
		/// The forms other than the first.
		private var others = [FactsOfOtherWay]()
		/// `others`, once there are more than are compared one by one.
		private var hashedForms = Set<FactsOfOtherWay>()
	}

	/// The hole as ways to its place hold it, together every fact the hole holds of each label: the hole's own way first,
	/// then as many as the label told in the most forms needs. A reader that judges what a fill reads label by label reads
	/// these as it would read the hole of every way; two labels' facts beside one another say nothing of one real way, and
	/// facts told already may stand in a further way for a label it says nothing new of.
	/// Those from the seam's other root enum come last, told of the hole that holds them.
	var ways: [Self] {
		guard !factsOfOtherWays.isEmpty || !waysFromOtherRoot.isEmpty else { return [self] }
		var first = self
		first.factsOfOtherWays = []
		first.waysFromOtherRoot = []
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
		let furtherFactsByWay = factsByWay.dropFirst()
		var otherWays = factsByWay.prefix(1).map(first.telling)
		if !furtherFactsByWay.isEmpty {
			otherWays += furtherFactsByWay.map(first.telling(leastUncarriedFacts()).telling)
		}
		GenerationWork.record(otherWays.reduce(0) { $0 + 1 + $1.uncarriedDeclarations.count }, by: .findingSeamWays)
		return [first] + otherWays + waysFromOtherRoot.flatMap(\.ways)
	}

	/// Of each label another way tells differently, the facts that leave the fewest declarations uncarried, where the hole's
	/// own leave more. Every way after the second repeats some facts of each label it says nothing new of, and a list of
	/// uncarried declarations is the largest thing a hole holds: with the hole's own repeated, a place that many siblings lead
	/// to held each sibling's declaration once more for every one of them.
	private func leastUncarriedFacts() -> [FactsOfOtherWay] {
		var countByLabel = [String: Int]()
		for declaration in uncarriedDeclarations {
			countByLabel[declaration.property.label, default: 0] += 1
		}
		var labels = [String]()
		var factsByLabel = [String: FactsOfOtherWay]()
		for facts in factsOfOtherWays where facts.uncarriedDeclarations.count < countByLabel[facts.label, default: 0] {
			if factsByLabel.updateValue(facts, forKey: facts.label) == nil {
				labels.append(facts.label)
			}
			countByLabel[facts.label] = facts.uncarriedDeclarations.count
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
	var fieldsOfEveryWay: [Field] {
		fields + factsOfOtherWays.flatMap(\.fields) + waysFromOtherRoot.flatMap(\.fieldsOfEveryWay)
	}

	/// The declarations the place leaves uncarried on any way to it, as `fieldsOfEveryWay`.
	var uncarriedDeclarationsOfEveryWay: [UncarriedDeclaration] {
		uncarriedDeclarations + factsOfOtherWays.flatMap(\.uncarriedDeclarations) + waysFromOtherRoot.flatMap(\.uncarriedDeclarationsOfEveryWay)
	}

	/// The types a field of any way to the place may name as the one that takes it as a parameter (`Field.parameterTakingType`):
	/// those on the hole's own way, then those its other ways' facts hold.
	var typesOfEveryWay: [PathType] {
		typesToOwner + typesTakingParametersOnThisWay + factsOfOtherWays.flatMap(\.typesTakingParameters) + waysFromOtherRoot.flatMap(\.typesOfEveryWay)
	}

	/// Whether a cycle builds the place again on any way to it (`cycleReentryDeclarations`, `reenteringCallDeclarations`,
	/// `reenteringPlaceFields`).
	var isBuiltAgainOnAnyWay: Bool {
		!cycleReentryDeclarations.isEmpty || !reenteringCallDeclarations.isEmpty || !reenteringPlaceFields.isEmpty
			|| factsOfOtherWays.contains { !$0.cycleReentryDeclarations.isEmpty || !$0.reenteringCallDeclarations.isEmpty || !$0.reenteringPlaceFields.isEmpty }
			|| waysFromOtherRoot.contains(where: \.isBuiltAgainOnAnyWay)
	}

	/// What the hole's own lists hold of each label, or of each of `labels` where some are given, in the order the lists
	/// first hold it.
	private func factsByLabel(ofLabels labels: Set<String>? = nil) -> [FactsOfOtherWay] {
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
			facts[index(of: declaration.property.label)].uncarriedDeclarations.append(declaration)
		}
		for declaration in cycleReentryDeclarations where labels?.contains(declaration.property.label) != false {
			facts[index(of: declaration.property.label)].cycleReentryDeclarations.append(declaration)
		}
		for declaration in reenteringCallDeclarations where labels?.contains(declaration.property.label) != false {
			facts[index(of: declaration.property.label)].reenteringCallDeclarations.append(declaration)
		}
		for field in reenteringPlaceFields where labels?.contains(field.carried.field.property.label) != false {
			facts[index(of: field.carried.field.property.label)].reenteringPlaceFields.append(field)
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
		return facts
	}

	/// The hole with `facts` in place of what it holds of their labels, each where the hole's lists hold the label first, or
	/// at their end.
	private func telling(_ facts: [FactsOfOtherWay]) -> Self {
		let indexByLabel = Dictionary(facts.enumerated().map { ($1.label, $0) }, uniquingKeysWith: { first, _ in first })
		func told<Fact>(_ own: [Fact], _ list: (FactsOfOtherWay) -> [Fact], label: (Fact) -> String) -> [Fact] {
			// A list that holds none of the labels, on either way, stays the hole's own, not a copy for every way.
			guard facts.contains(where: { !list($0).isEmpty }) || own.contains(where: { indexByLabel[label($0)] != nil }) else { return own }
			var isPlaced = Array(repeating: false, count: facts.count)
			var told = [Fact]()
			for fact in own {
				if let index = indexByLabel[label(fact)] {
					if !isPlaced[index] {
						isPlaced[index] = true
						told += list(facts[index])
					}
				} else {
					told.append(fact)
				}
			}
			for index in facts.indices where !isPlaced[index] {
				told += list(facts[index])
			}
			return told
		}
		var way = self
		way.typesTakingParametersOnThisWay = (typesTakingParametersOnThisWay + facts.flatMap(\.typesTakingParameters)).uniqued()
		way.fields = told(fields) {
			$0.fields
		} label: {
			$0.property.label
		}
		way.uncarriedDeclarations = told(uncarriedDeclarations) {
			$0.uncarriedDeclarations
		} label: {
			$0.property.label
		}
		way.cycleReentryDeclarations = told(cycleReentryDeclarations) {
			$0.cycleReentryDeclarations
		} label: {
			$0.property.label
		}
		way.reenteringCallDeclarations = told(reenteringCallDeclarations) {
			$0.reenteringCallDeclarations
		} label: {
			$0.property.label
		}
		way.reenteringPlaceFields = told(reenteringPlaceFields) {
			$0.reenteringPlaceFields
		} label: {
			$0.carried.field.property.label
		}
		way.declarationsHiddenByFields = told(declarationsHiddenByFields) {
			$0.declarationsHiddenByFields
		} label: {
			$0.property.label
		}
		return way
	}
}

extension SeamSignature.Hole.UncarriedDeclaration {
	/// The declaration with no sibling named that it is built after.
	fileprivate var namingNoSiblingBuiltBefore: Self {
		Self(
			storing: property,
			declaringType: declaringType,
			declarationLocation: declarationLocation,
			parameterTakingType: parameterTakingType,
			builtAfter: nil,
			reason: reason,
			isBoundFromCallersArgument: isBoundFromCallersArgument,
			isBuildableAboveSeam: isBuildableAboveSeam,
			labelsHeldAboveSeam: labelsHeldAboveSeam,
			placesInTree: placesInTree,
			holdsPlaceFilledElsewhere: holdsPlaceFilledElsewhere,
		)
	}
}
