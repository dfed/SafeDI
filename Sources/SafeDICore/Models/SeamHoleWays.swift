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
		public init(label: String, fields: [Field], uncarriedDeclarations: [UncarriedDeclaration], cycleReentryDeclarations: [CycleReentryDeclaration], reenteringCallDeclarations: [ReenteringCallDeclaration], reenteringPlaceFields: [ReenteringPlaceField], declarationsHiddenByFields: [DeclarationHiddenByField]) {
			self.label = label
			self.fields = fields
			self.uncarriedDeclarations = uncarriedDeclarations
			self.cycleReentryDeclarations = cycleReentryDeclarations
			self.reenteringCallDeclarations = reenteringCallDeclarations
			self.reenteringPlaceFields = reenteringPlaceFields
			self.declarationsHiddenByFields = declarationsHiddenByFields
		}

		/// The facts of no declaration of `label`.
		init(label: String) {
			self.init(label: label, fields: [], uncarriedDeclarations: [], cycleReentryDeclarations: [], reenteringCallDeclarations: [], reenteringPlaceFields: [], declarationsHiddenByFields: [])
		}

		public let label: String
		public fileprivate(set) var fields: [Field]
		public fileprivate(set) var uncarriedDeclarations: [UncarriedDeclaration]
		public fileprivate(set) var cycleReentryDeclarations: [CycleReentryDeclaration]
		public fileprivate(set) var reenteringCallDeclarations: [ReenteringCallDeclaration]
		public fileprivate(set) var reenteringPlaceFields: [ReenteringPlaceField]
		public fileprivate(set) var declarationsHiddenByFields: [DeclarationHiddenByField]

		/// The facts with no sibling named that a declaration is built after.
		fileprivate var namingNoSiblingBuiltBefore: Self {
			guard uncarriedDeclarations.contains(where: { $0.builtAfter != nil }) else { return self }
			var facts = self
			facts.uncarriedDeclarations = uncarriedDeclarations.map { declaration in
				UncarriedDeclaration(
					storing: declaration.property,
					declaringType: declaration.declaringType,
					declarationLocation: declaration.declarationLocation,
					parameterTakingType: declaration.parameterTakingType,
					builtAfter: nil,
					reason: declaration.reason,
					isBoundFromCallersArgument: declaration.isBoundFromCallersArgument,
					isBuildableAboveSeam: declaration.isBuildableAboveSeam,
					labelsHeldAboveSeam: declaration.labelsHeldAboveSeam,
					placesInTree: declaration.placesInTree,
					holdsPlaceFilledElsewhere: declaration.holdsPlaceFilledElsewhere,
				)
			}
			return facts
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
		let ways = ways.flatMap(\.ways)
		guard var joined = ways.first else { return nil }
		guard ways.count > 1 else { return joined }
		let (firstLabels, firstFacts) = joined.factsByLabel()
		var known = firstFacts.mapValues { Set([$0.namingNoSiblingBuiltBefore]) }
		var factsOfOtherWays = [FactsOfOtherWay]()
		for way in ways.dropFirst() {
			let (labels, facts) = way.factsByLabel()
			for label in labels {
				guard let ofLabel = facts[label] else { continue }
				if known[label, default: [FactsOfOtherWay(label: label)]].insert(ofLabel.namingNoSiblingBuiltBefore).inserted {
					factsOfOtherWays.append(ofLabel)
				}
			}
			for label in firstLabels where facts[label] == nil {
				let ofNoDeclaration = FactsOfOtherWay(label: label)
				if known[label, default: []].insert(ofNoDeclaration).inserted {
					factsOfOtherWays.append(ofNoDeclaration)
				}
			}
		}
		joined.factsOfOtherWays = factsOfOtherWays
		return joined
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

	/// The fields the place carries on any way to it: the hole's own, then those its other ways tell differently.
	var fieldsOfEveryWay: [Field] {
		fields + factsOfOtherWays.flatMap(\.fields) + waysFromOtherRoot.flatMap(\.fieldsOfEveryWay)
	}

	/// The declarations the place leaves uncarried on any way to it, as `fieldsOfEveryWay`.
	var uncarriedDeclarationsOfEveryWay: [UncarriedDeclaration] {
		uncarriedDeclarations + factsOfOtherWays.flatMap(\.uncarriedDeclarations) + waysFromOtherRoot.flatMap(\.uncarriedDeclarationsOfEveryWay)
	}

	/// Each of the hole's own labels, in the order its lists first hold it, and what the lists hold of each.
	private func factsByLabel() -> (labels: [String], facts: [String: FactsOfOtherWay]) {
		var labels = [String]()
		var facts = [String: FactsOfOtherWay]()
		func add<Fact>(_ fact: Fact, of label: String, to list: WritableKeyPath<FactsOfOtherWay, [Fact]>) {
			if facts[label] == nil {
				labels.append(label)
			}
			facts[label, default: FactsOfOtherWay(label: label)][keyPath: list].append(fact)
		}
		for field in fields {
			add(field, of: field.property.label, to: \.fields)
		}
		for declaration in uncarriedDeclarations {
			add(declaration, of: declaration.property.label, to: \.uncarriedDeclarations)
		}
		for declaration in cycleReentryDeclarations {
			add(declaration, of: declaration.property.label, to: \.cycleReentryDeclarations)
		}
		for declaration in reenteringCallDeclarations {
			add(declaration, of: declaration.property.label, to: \.reenteringCallDeclarations)
		}
		for field in reenteringPlaceFields {
			add(field, of: field.carried.field.property.label, to: \.reenteringPlaceFields)
		}
		for declaration in declarationsHiddenByFields {
			add(declaration, of: declaration.property.label, to: \.declarationsHiddenByFields)
		}
		return (labels, facts)
	}

	/// The hole with `facts` in place of what it holds of their labels, each where the hole's lists hold the label first, or
	/// at their end.
	private func telling(_ facts: [FactsOfOtherWay]) -> Self {
		let factsByLabel = Dictionary(facts.map { ($0.label, $0) }, uniquingKeysWith: { first, _ in first })
		func told<Fact>(_ own: [Fact], _ list: KeyPath<FactsOfOtherWay, [Fact]>, label: (Fact) -> String) -> [Fact] {
			// A list that holds none of the labels, on either way, stays the hole's own, not a copy for every way.
			guard own.contains(where: { factsByLabel[label($0)] != nil }) || facts.contains(where: { !$0[keyPath: list].isEmpty }) else { return own }
			var placed = Set<String>()
			var told = [Fact]()
			for fact in own {
				if let ofLabel = factsByLabel[label(fact)] {
					if placed.insert(ofLabel.label).inserted {
						told += ofLabel[keyPath: list]
					}
				} else {
					told.append(fact)
				}
			}
			for ofLabel in facts where placed.insert(ofLabel.label).inserted {
				told += ofLabel[keyPath: list]
			}
			return told
		}
		var way = self
		way.fields = told(fields, \.fields) { $0.property.label }
		way.uncarriedDeclarations = told(uncarriedDeclarations, \.uncarriedDeclarations) { $0.property.label }
		way.cycleReentryDeclarations = told(cycleReentryDeclarations, \.cycleReentryDeclarations) { $0.property.label }
		way.reenteringCallDeclarations = told(reenteringCallDeclarations, \.reenteringCallDeclarations) { $0.property.label }
		way.reenteringPlaceFields = told(reenteringPlaceFields, \.reenteringPlaceFields) { $0.carried.field.property.label }
		way.declarationsHiddenByFields = told(declarationsHiddenByFields, \.declarationsHiddenByFields) { $0.property.label }
		return way
	}
}
