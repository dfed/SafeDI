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

// MARK: - Readers of an inner seam's levels

/// What the levels of an inner seam's or public mock's enums hold on its routes, read for a place inside a fill: a place
/// inside the fill is a case of the outer enum (`SeamSignature.ScopeEnum.Case.Kind.fill`) whose route leads through the
/// inner enum's levels, and a fill the caller generates for the place reads a value those levels hold, as inline the
/// place's tree reads the nearest declaration on the path through the inner tree.
struct InnerScopeReaders: Sendable {
	/// Finds once, for the seam or public mock whose enums `enumsByKey` holds, what the levels of its inner seams hold of the
	/// labels `places`, its own, read: every place then looks its route's inner enums up. The work grows with the inner
	/// enums' cases and fields, and with the pairs of such a case and a label that it or a level beneath it holds. A label
	/// never meets an enum that no level holding it lies beneath, so inner seams that share no level add up.
	init(enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum], places: [SeamSignature.Hole]) {
		// The inner enums, each once, numbered as the walk meets them.
		var enumIndices = [SeamSignature.ScopeEnum.Key: Int]()
		var scopeEnums = [SeamSignature.ScopeEnum]()
		func enumIndex(of key: SeamSignature.ScopeEnum.Key) -> Int? {
			if let index = enumIndices[key] {
				return index
			} else {
				guard let scopeEnum = enumsByKey[key] else { return nil }
				enumIndices[key] = scopeEnums.count
				scopeEnums.append(scopeEnum)
				return scopeEnums.count - 1
			}
		}
		var labelsPlacesRead = Set<String>()
		for place in places {
			let innerKeys = place.enumPlace?.route.compactMap { $0.innerScope?.innerKey } ?? []
			guard !innerKeys.isEmpty else { continue }
			for innerKey in innerKeys {
				_ = enumIndex(of: innerKey)
			}
			labelsPlacesRead.formUnion(Self.labels(of: place.fieldsOfEveryWay))
		}
		// Each inner enum's cases once: the labels a case's own payload holds, and the enums it holds or carries.
		var cases = [(enumIndex: Int, labels: Set<String>, leadsTo: [Int])]()
		var casesLeadingTo = [Int: [Int]]()
		var visitedCount = 0
		while visitedCount < scopeEnums.count {
			for enumCase in scopeEnums[visitedCount].cases {
				let leadsTo = [SeamSignature.ScopeEnum.carriedInnerKey(of: enumCase), SeamSignature.ScopeEnum.heldKey(of: enumCase)].compactMap { $0.flatMap(enumIndex(of:)) }
				GenerationWork.record(1 + (enumCase.values?.fields.count ?? 0), by: .readingInnerRoutes)
				for innerIndex in leadsTo {
					casesLeadingTo[innerIndex, default: []].append(cases.count)
				}
				cases.append((visitedCount, Self.labels(of: enumCase.values?.fields ?? []).intersection(labelsPlacesRead), leadsTo))
			}
			visitedCount += 1
		}
		// Hands each label up from the case that holds it to the cases that lead to its enum, each case once: the enums can
		// recurse. Each pair of a case and a label counts where it is made, before one met again is dropped.
		var labelsHeld = [Set<String>](repeating: [], count: cases.count)
		var holdingCaseCounts = [[String: Int]](repeating: [:], count: scopeEnums.count)
		var pairsToHandUp = [(enumCase: Int, label: String)]()
		for (enumCase, contents) in cases.enumerated() {
			GenerationWork.record(contents.labels.count, by: .readingInnerRoutes)
			pairsToHandUp += contents.labels.map { (enumCase, $0) }
		}
		while let (enumCase, label) = pairsToHandUp.popLast() {
			guard labelsHeld[enumCase].insert(label).inserted else { continue }
			let index = cases[enumCase].enumIndex
			holdingCaseCounts[index][label, default: 0] += 1
			guard holdingCaseCounts[index][label] == 1 else { continue }
			let callers = casesLeadingTo[index, default: []]
			GenerationWork.record(callers.count, by: .readingInnerRoutes)
			pairsToHandUp += callers.map { ($0, label) }
		}
		// An enum lacks a label on some route where one of its cases holds it at no level, or where a case's payload does not
		// hold it and every enum the case leads to lacks it on some route. So only a label an enum holds is ever asked about.
		var labelsLacked = [Set<String>](repeating: [], count: scopeEnums.count)
		var lacksToHandUp = [(enumIndex: Int, label: String)]()
		for (index, countsByLabel) in holdingCaseCounts.enumerated() {
			GenerationWork.record(countsByLabel.count, by: .readingInnerRoutes)
			for (label, count) in countsByLabel where count < scopeEnums[index].cases.count {
				lacksToHandUp.append((index, label))
			}
		}
		while let (index, label) = lacksToHandUp.popLast() {
			guard labelsLacked[index].insert(label).inserted else { continue }
			let callers = casesLeadingTo[index, default: []]
			GenerationWork.record(callers.count, by: .readingInnerRoutes)
			for enumCase in callers where !cases[enumCase].labels.contains(label)
				&& cases[enumCase].leadsTo.allSatisfy({ labelsLacked[$0].contains(label) || holdingCaseCounts[$0][label] == nil })
			{
				lacksToHandUp.append((cases[enumCase].enumIndex, label))
			}
		}
		let someRouteLacksLabel = !labelsLacked.allSatisfy(\.isEmpty)
		self.enumIndices = someRouteLacksLabel ? enumIndices : [:]
		labelsSomeRouteHolds = someRouteLacksLabel ? holdingCaseCounts.map { Set($0.keys) } : []
		labelsSomeRouteLacks = someRouteLacksLabel ? labelsLacked : []
	}

	/// The labels of the fields of `place`, one of the places the readers were made for, that a level of an inner seam's enum
	/// the place's route carries holds on some route of that enum and on none of its others, where no level of the place's
	/// own seam on the route holds them either: on such a route inline reads the declaration enclosing the call, so a fill
	/// reads it from the caller's scope there.
	func labelsSomeInnerRouteLacks(of place: SeamSignature.Hole) -> Set<String> {
		guard !enumIndices.isEmpty, let enumPlace = place.enumPlace else { return [] }
		let innerIndices = enumPlace.route.compactMap { $0.innerScope.flatMap { enumIndices[$0.innerKey] } }
		GenerationWork.record(innerIndices.count * place.fieldsOfEveryWay.count, by: .readingInnerRoutes)
		let labels = Self.labels(of: place.fieldsOfEveryWay).filter { label in
			let holders = innerIndices.filter { labelsSomeRouteHolds[$0].contains(label) }
			return !holders.isEmpty && holders.allSatisfy { labelsSomeRouteLacks[$0].contains(label) }
		}
		guard !labels.isEmpty else { return [] }
		return enumPlace.route.reduce(into: labels.subtracting(Self.labels(of: enumPlace.values))) { labels, step in
			labels.subtract(Self.labels(of: step.values?.fields ?? []))
		}
	}

	// MARK: Private

	/// The number of each inner enum in the two lists below; empty where no route lacks a label another holds.
	private let enumIndices: [SeamSignature.ScopeEnum.Key: Int]
	/// The labels, of those the places read, that a level an inner enum leads to holds, by the enum's number.
	private let labelsSomeRouteHolds: [Set<String>]
	/// The labels, of those an inner enum's levels hold, that no level holds on some route of the enum, by the enum's number.
	private let labelsSomeRouteLacks: [Set<String>]

	/// The labels of `fields`, but of one bound from a deferred parameter, whose memo inline never reads where the caller's
	/// own declaration is in scope.
	private static func labels(of fields: [SeamSignature.Hole.Field]) -> Set<String> {
		Set(fields.lazy.filter { !$0.isDeferredParameter }.map(\.property.label))
	}
}
