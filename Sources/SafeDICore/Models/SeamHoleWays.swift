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

		/// The facts of `label` where `field` alone is handed under it, or nothing where there is none.
		init(label: String, field: Field?) {
			self.init(label: label)
			fields = field.map { [$0] } ?? []
		}

		public let label: String
		public fileprivate(set) var fields: [Field]
		public fileprivate(set) var uncarriedDeclarations: [UncarriedDeclaration]
		public fileprivate(set) var cycleReentryDeclarations: [CycleReentryDeclaration]
		public fileprivate(set) var reenteringCallDeclarations: [ReenteringCallDeclaration]
		public fileprivate(set) var reenteringPlaceFields: [ReenteringPlaceField]
		public fileprivate(set) var declarationsHiddenByFields: [DeclarationHiddenByField]
	}

	/// The hole of a place whose ways hold what `ways` do: the first of them, with the facts of each label the others tell
	/// differently, each once, in the order the ways and their lists give them. One look at each way's lists. Each of `ways`
	/// may stand for several ways itself.
	static func joining(_ ways: [Self]) -> Self? {
		let ways = ways.flatMap(\.ways)
		guard var joined = ways.first else { return nil }
		guard ways.count > 1 else { return joined }
		let (firstLabels, firstFacts) = joined.factsByLabel()
		var known = firstFacts.mapValues { Set([$0]) }
		var factsOfOtherWays = [FactsOfOtherWay]()
		for way in ways.dropFirst() {
			let (labels, facts) = way.factsByLabel()
			for label in labels {
				guard let ofLabel = facts[label] else { continue }
				if known[label, default: [FactsOfOtherWay(label: label)]].insert(ofLabel).inserted {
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
	/// these as it would read the hole of every way; two labels' facts beside one another say nothing of one real way.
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
		GenerationWork.record(factsByWay.count, by: .findingSeamWays)
		return [first] + factsByWay.map(first.telling) + waysFromOtherRoot.flatMap(\.ways)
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
