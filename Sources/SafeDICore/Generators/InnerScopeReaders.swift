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
	/// enums' cases and fields, and with the pairs of such an enum and such a label, never with the places times either.
	init(enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum], places: [SeamSignature.Hole]) {
		var keysToVisit = [SeamSignature.ScopeEnum.Key]()
		var labelsPlacesRead = Set<String>()
		for place in places {
			let innerKeys = place.enumPlace?.route.compactMap { $0.innerScope?.innerKey } ?? []
			guard !innerKeys.isEmpty else { continue }
			keysToVisit += innerKeys
			labelsPlacesRead.formUnion(Self.labels(of: place.fields))
		}
		// Each inner enum's cases once: the labels a case's own payload holds, and the enums it holds or carries.
		var cases = [(key: SeamSignature.ScopeEnum.Key, labels: Set<String>, leadsTo: [SeamSignature.ScopeEnum.Key])]()
		var visitedKeys = Set<SeamSignature.ScopeEnum.Key>()
		var casesLeadingTo = [SeamSignature.ScopeEnum.Key: [Int]]()
		while let key = keysToVisit.popLast() {
			guard visitedKeys.insert(key).inserted, let scopeEnum = enumsByKey[key] else { continue }
			for enumCase in scopeEnum.cases {
				let leadsTo = [SeamSignature.ScopeEnum.carriedInnerKey(of: enumCase), SeamSignature.ScopeEnum.heldKey(of: enumCase)].compactMap(\.self)
				GenerationWork.record(1 + (enumCase.values?.fields.count ?? 0), by: .readingInnerRoutes)
				for innerKey in leadsTo {
					casesLeadingTo[innerKey, default: []].append(cases.count)
				}
				cases.append((key, Self.labels(of: enumCase.values?.fields ?? []).intersection(labelsPlacesRead), leadsTo))
				keysToVisit += leadsTo
			}
		}
		// Hands each pair of an enum and a label up to the enums whose cases lead there, each once: the enums can recurse.
		func handUp(_ pairs: [LabelOfEnum], where isHandedUp: (_ enumCase: Int, _ label: String, _ found: Set<LabelOfEnum>) -> Bool) -> Set<LabelOfEnum> {
			var found = Set<LabelOfEnum>()
			var pending = pairs
			while let pair = pending.popLast() {
				guard found.insert(pair).inserted else { continue }
				let callers = casesLeadingTo[pair.key, default: []]
				GenerationWork.record(1 + callers.count, by: .readingInnerRoutes)
				for enumCase in callers where isHandedUp(enumCase, pair.label, found) {
					pending.append(LabelOfEnum(key: cases[enumCase].key, label: pair.label))
				}
			}
			return found
		}
		labelsSomeRouteHolds = handUp(cases.flatMap { enumCase in enumCase.labels.map { LabelOfEnum(key: enumCase.key, label: $0) } }) { _, _, _ in true }
		// A route ends at a case that leads to no enum, so one that does not hold a label there lacks it, and a case that leads
		// on lacks it where neither its payload nor an enum it leads to holds it on every route.
		let labelsHeld = cases.reduce(into: Set<String>()) { $0.formUnion($1.labels) }
		labelsSomeRouteLacks = handUp(cases.flatMap { enumCase in
			enumCase.leadsTo.contains { enumsByKey[$0] != nil } ? [] : labelsHeld.subtracting(enumCase.labels).map { LabelOfEnum(key: enumCase.key, label: $0) }
		}) { enumCase, label, found in
			!cases[enumCase].labels.contains(label) && cases[enumCase].leadsTo.allSatisfy { enumsByKey[$0] == nil || found.contains(LabelOfEnum(key: $0, label: label)) }
		}
	}

	/// The labels of the fields of `place`, one of the places the readers were made for, that a level of an inner seam's enum
	/// the place's route carries holds on some route of that enum and on none of its others, where no level of the place's
	/// own seam on the route holds them either: on such a route inline reads the declaration enclosing the call, so a fill
	/// reads it from the caller's scope there.
	func labelsSomeInnerRouteLacks(of place: SeamSignature.Hole) -> Set<String> {
		guard !labelsSomeRouteLacks.isEmpty, let enumPlace = place.enumPlace else { return [] }
		let innerKeys = enumPlace.route.compactMap { $0.innerScope?.innerKey }
		GenerationWork.record(innerKeys.count * place.fields.count, by: .readingInnerRoutes)
		let labels = Self.labels(of: place.fields).filter { label in
			let holders = innerKeys.map { LabelOfEnum(key: $0, label: label) }.filter(labelsSomeRouteHolds.contains)
			return !holders.isEmpty && holders.allSatisfy(labelsSomeRouteLacks.contains)
		}
		guard !labels.isEmpty else { return [] }
		return enumPlace.route.reduce(into: labels.subtracting(Self.labels(of: enumPlace.values))) { labels, step in
			labels.subtract(Self.labels(of: step.values?.fields ?? []))
		}
	}

	// MARK: Private

	private struct LabelOfEnum: Hashable {
		let key: SeamSignature.ScopeEnum.Key
		let label: String
	}

	/// The labels, of those the places read, that a level an inner enum leads to holds, by enum.
	private let labelsSomeRouteHolds: Set<LabelOfEnum>
	/// The labels, of those an inner level holds, that no level holds on some route of an inner enum, by enum.
	private let labelsSomeRouteLacks: Set<LabelOfEnum>

	/// The labels of `fields`, but of one bound from a deferred parameter, whose memo inline never reads where the caller's
	/// own declaration is in scope.
	private static func labels(of fields: [SeamSignature.Hole.Field]) -> Set<String> {
		Set(fields.lazy.filter { !$0.isDeferredParameter }.map(\.property.label))
	}
}
