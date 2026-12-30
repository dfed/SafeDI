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

/// What a library's own level leads to through members that take no values, whatever order the types along the way declare
/// their properties in.
///
/// A member takes a value of a property that is built before its own, so another order can turn a member that takes none into
/// one that does. A level leads on in every order if no property is one that all its members for the way can be built after:
/// there is no order then in which each of them takes a value.
///
/// A way ends at a list of levels, the one in hand first (`TypeBody.Library.WaysThroughFills`). A chain of libraries that each
/// fill two places has twice as many of these lists with every library, so none is listed here.
struct LevelsInEveryOrder: Sendable {
	/// The work is the levels that `key` leads to, their members and the labels that these take, each read once, or twice where a
	/// level is reached both within `library` and behind a fill, and the search for the ways that take nothing
	/// (`TypeBody.Library.WaysThroughFills`).
	init(from key: SeamSignature.ScopeEnum.Key, of library: TypeBody.Library, typesReadingFromAbove: inout TypesReadingFromAbove) {
		start = key
		var steps = 0
		var membersOfLevel = [SeamSignature.ScopeEnum.Key: [Member]]()
		var levelsBehindFill = Set<SeamSignature.ScopeEnum.Key>()
		var toVisit = [(level: key, isBehindFill: false)]
		while let (level, isBehindFill) = toVisit.popLast() {
			guard membersOfLevel[level] == nil || (isBehindFill && !levelsBehindFill.contains(level)) else { continue }
			if isBehindFill {
				levelsBehindFill.insert(level)
			}
			var members = [Member]()
			for (position, enumCase) in (library.enumsByKey[level]?.cases ?? []).enumerated() {
				let leadsOn = if case .place = enumCase.kind {
					// A place takes a way out of a called library only: in the library's own levels no fill goes on behind it.
					isBehindFill
				} else {
					!enumCase.levelsHeld.isEmpty
				}
				guard leadsOn else { continue }
				let labels = Self.labelsTakenInSomeOrder(by: enumCase, of: level, typesReadingFromAbove: &typesReadingFromAbove)
				steps += 1 + labels.count
				members.append(Member(level: level, position: position, levelsHeld: enumCase.levelsHeld, labels: labels))
				if let held = enumCase.levelsHeld.last {
					toVisit.append((held, isBehindFill))
					if enumCase.levelsHeld.count > 1 {
						toVisit.append((enumCase.levelsHeld[0], true))
					}
				}
			}
			steps += 1
			membersOfLevel[level] = members
		}
		GenerationWork.record(steps, by: .findingPlacesAskedForBefore)
		self.membersOfLevel = membersOfLevel
		waysTakingNothing = TypeBody.Library.WaysThroughFills(from: key, countedAs: .findingPlacesAskedForBefore) { level in
			membersOfLevel[level, default: []].filter(\.labels.isEmpty).map { ($0.position, $0.levelsHeld) }
		}
	}

	/// Whether the level leads to `level` through members that take no values in every order. `nil` where no way leads there at
	/// all, also not through members that take some.
	///
	/// The work is what `WaysThroughFills.reaches(_:)` takes. The first level that no way without values leads to adds the search
	/// for the ways that take some. Where the members of some level replace each other, each such level adds the members of the
	/// levels that lead to it, for each level that it lists.
	mutating func leadsInEveryOrder(to level: TypeBody.Level) -> Bool? {
		guard !waysTakingNothing.reaches(level) else { return true }
		let search = allMembers ?? AllMembers(from: start, membersOfLevel: membersOfLevel)
		allMembers = search
		guard search.ways.reaches(level) else { return nil }
		return search.replacingEachOther?.lead(from: start, to: level.keys) == true
	}

	/// Whether a type can make the level `key` in every order from the levels that its own leads to
	/// (`TypeBody.Library.level(_:madeFrom:leadingOn:)`), with no member that takes a value in some order.
	///
	/// The work is the levels between and the labels that their members take.
	func leadToLevelMadeInEveryOrder(_ key: SeamSignature.ScopeEnum.Key, in library: TypeBody.Library, typesReadingFromAbove: inout TypesReadingFromAbove) -> Bool {
		var steps = 0
		defer { GenerationWork.record(steps, by: .findingPlacesAskedForBefore) }
		var keys = [key]
		var position = 0
		while position < keys.count {
			guard keys.count <= library.enumsByKey.count, let scopeEnum = library.enumsByKey[keys[position]] else { return false }
			for enumCase in scopeEnum.cases {
				let labels = Self.labelsTakenInSomeOrder(by: enumCase, of: scopeEnum.key, typesReadingFromAbove: &typesReadingFromAbove)
				steps += 1 + labels.count
				guard labels.isEmpty, case let .nested(heldKey, _, _) = enumCase.kind else { return false }
				if !waysTakingNothing.reaches(TypeBody.Level(keys: [heldKey])) {
					keys.append(heldKey)
				}
			}
			position += 1
		}
		return true
	}

	/// The search through all members, those that take values included.
	private struct AllMembers {
		init(from start: SeamSignature.ScopeEnum.Key, membersOfLevel: [SeamSignature.ScopeEnum.Key: [Member]]) {
			ways = TypeBody.Library.WaysThroughFills(from: start, countedAs: .findingPlacesAskedForBefore) { level in
				membersOfLevel[level, default: []].map { ($0.position, $0.levelsHeld) }
			}
			let isSomeMemberReplaceable = membersOfLevel.values.contains { members in
				var labelsOfEveryMember: Set<String>?
				for member in members where !member.labels.isEmpty {
					labelsOfEveryMember = labelsOfEveryMember?.intersection(member.labels) ?? member.labels
				}
				return labelsOfEveryMember?.isEmpty == true
			}
			replacingEachOther = isSomeMemberReplaceable ? MembersReplacingEachOther(membersOfLevel) : nil
		}

		let ways: TypeBody.Library.WaysThroughFills
		let replacingEachOther: MembersReplacingEachOther?
	}

	/// A member of a level that returns other levels, or a place, which returns none.
	private struct Member {
		let level: SeamSignature.ScopeEnum.Key
		let position: Int
		/// The levels that the member returns, the one in hand first.
		let levelsHeld: [SeamSignature.ScopeEnum.Key]
		/// The labels of the values that the member takes in some order.
		let labels: Set<String>
	}

	/// The members of the levels of a library where, at some level, those that take values have no label in common, so that each
	/// order leaves one that takes none.
	///
	/// What a level of a called library leads to is worked out up to the places that lead out of it again, once, whatever the
	/// fill goes on with.
	private struct MembersReplacingEachOther {
		init(_ membersOfLevel: [SeamSignature.ScopeEnum.Key: [Member]]) {
			for member in membersOfLevel.values.joined() {
				if let entry = member.levelsHeld.first, let held = member.levelsHeld.last {
					membersByLevelHeld[held, default: []].append(member)
					if member.levelsHeld.count > 1 {
						membersByEntry[entry, default: []].append(member)
					}
				} else {
					places.append(member)
				}
			}
			var steps = 0
			var labels = LabelsOfEveryMember<SeamSignature.ScopeEnum.Key>()
			var toAdd = places
			while let member = toAdd.popLast() {
				steps += 1 + member.labels.count
				if !levelsLeadingOut.contains(member.level), labels.areNone(afterAdding: member.labels, at: member.level) {
					levelsLeadingOut.insert(member.level)
					let members = membersByLevelHeld[member.level, default: []] + membersByEntry[member.level, default: []]
					steps += members.count
					toAdd += members.filter { $0.levelsHeld.allSatisfy(levelsLeadingOut.contains) }
				}
			}
			GenerationWork.record(steps, by: .findingPlacesAskedForBefore)
		}

		/// Whether `start` leads to the levels `keys` in every order.
		func lead(from start: SeamSignature.ScopeEnum.Key, to keys: [SeamSignature.ScopeEnum.Key]) -> Bool {
			guard let first = keys.first else { return false }
			let depths = Dictionary(keys.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
			var steps = 0
			defer { GenerationWork.record(steps, by: .findingPlacesAskedForBefore) }
			var labels = LabelsOfEveryMember<Stand>()
			var leadingOn: Set = [Stand(level: first, depth: 1)]
			var toVisit = Array(leadingOn)
			while let stand = toVisit.popLast() {
				var membersLeadingHere = [(member: Member, depth: Int)]()
				for member in membersByLevelHeld[stand.level, default: []] where member.levelsHeld.count == 1 || levelsLeadingOut.contains(member.levelsHeld[0]) {
					membersLeadingHere.append((member, stand.depth))
				}
				if stand.depth < keys.count {
					for member in membersByEntry[stand.level, default: []] where member.levelsHeld.last == keys[stand.depth] {
						membersLeadingHere.append((member, stand.depth + 1))
					}
				}
				if stand.depth > 1, keys[stand.depth - 1] == stand.level {
					membersLeadingHere += places.map { ($0, stand.depth - 1) }
				}
				for (member, depth) in membersLeadingHere {
					steps += 1 + member.labels.count
					let stand = Stand(level: member.level, depth: depth)
					// No list of levels holds one twice.
					if !leadingOn.contains(stand), depths[member.level, default: 0] < depth, labels.areNone(afterAdding: member.labels, at: stand) {
						leadingOn.insert(stand)
						toVisit.append(stand)
					}
				}
			}
			return leadingOn.contains(Stand(level: start, depth: keys.count))
		}

		/// A level in hand, and the levels to lead to from `depth` on that stand behind it.
		private struct Stand: Hashable {
			let level: SeamSignature.ScopeEnum.Key
			let depth: Int
		}

		/// The labels that all members of a level known to lead on take in some order.
		private struct LabelsOfEveryMember<Level: Hashable> {
			/// Whether no label is left that all members of `level` take, those of `labels` included.
			mutating func areNone(afterAdding labels: Set<String>, at level: Level) -> Bool {
				let labels = labelsByLevel[level]?.intersection(labels) ?? labels
				labelsByLevel[level] = labels
				return labels.isEmpty
			}

			private var labelsByLevel = [Level: Set<String>]()
		}

		private var membersByLevelHeld = [SeamSignature.ScopeEnum.Key: [Member]]()
		private var membersByEntry = [SeamSignature.ScopeEnum.Key: [Member]]()
		private var places = [Member]()
		/// The levels of called libraries, among others, that lead to a place of theirs in every order, and so back out.
		private var levelsLeadingOut = Set<SeamSignature.ScopeEnum.Key>()
	}

	private let start: SeamSignature.ScopeEnum.Key
	/// The members of each level that lead on.
	private let membersOfLevel: [SeamSignature.ScopeEnum.Key: [Member]]
	private let waysTakingNothing: TypeBody.Library.WaysThroughFills
	/// Made once a level is asked for that no way without values leads to.
	private var allMembers: AllMembers?

	/// The labels of the values that the member of `enumCase` takes in some order of its type’s properties: those it takes, and
	/// each property that is built later though it could be built before.
	private static func labelsTakenInSomeOrder(by enumCase: SeamSignature.ScopeEnum.Case, of key: SeamSignature.ScopeEnum.Key, typesReadingFromAbove: inout TypesReadingFromAbove) -> Set<String> {
		guard let values = enumCase.values else { return [] }
		let labels = Set(values.fields.map(\.property.label))
		// An enum read from a file names the case for its property, but where two cases of it share a label.
		let label = enumCase.property?.label ?? enumCase.name
		guard !key.isSendable, values.labelsBoundLater.contains(label), values.labelsBoundLater.count > 1 else { return labels }
		return labels.union(typesReadingFromAbove.labels(among: values.labelsBoundLater, notBuiltAfter: label, in: key.describedType ?? key.seamType))
	}
}

/// Which types read a label from above, themselves or through what they build. A module's types are read once for all labels.
struct TypesReadingFromAbove: Sendable {
	init(in instantiables: [TypeDescription: Instantiable]) {
		self.instantiables = instantiables
		var steps = 0
		defer { GenerationWork.record(steps, by: .findingPlacesAskedForBefore) }
		for (type, instantiable) in instantiables where type == instantiable.concreteInstantiable {
			for dependency in instantiable.dependencies {
				steps += 1
				switch dependency.source {
				case .received:
					readersByLabel[dependency.property.label, default: []].insert(type)
				case let .aliased(fulfillingProperty, _, _):
					readersByLabel[fulfillingProperty.label, default: []].insert(type)
				case .instantiated:
					if let builtType = instantiables[dependency.asInstantiatedType]?.concreteInstantiable {
						buildersByType[builtType, default: []].insert(type)
					}
				case .forwarded:
					break
				}
			}
		}
	}

	/// Those of `labels` whose properties can be built before the property `label` of `type`: neither what they build nor what
	/// another property between the two builds reads it. All but `label` where the module doesn’t see the type’s declaration,
	/// since any of them could be.
	///
	/// The work is the properties that wait for `label`, each with those that read it, until none of `labels` is left.
	mutating func labels(among labels: Set<String>, notBuiltAfter label: String, in type: TypeDescription) -> Set<String> {
		let properties = properties(of: type)
		var labelsLeft = labels
		labelsLeft.remove(label)
		var seenLabels: Set = [label]
		var toVisit = [label]
		var steps = 0
		while !labelsLeft.isEmpty, let label = toVisit.popLast() {
			let labelsReading = labelsReading(label, among: properties, of: type)
			steps += 1 + labelsReading.count
			for reading in labelsReading where seenLabels.insert(reading).inserted {
				labelsLeft.remove(reading)
				toVisit.append(reading)
			}
		}
		GenerationWork.record(steps, by: .findingPlacesAskedForBefore)
		return labelsLeft
	}

	/// The properties that `type` instantiates, each with the type that it builds, looked up once per type.
	private mutating func properties(of type: TypeDescription) -> [InstantiatedProperty] {
		if let properties = propertiesByType[type] {
			return properties
		} else {
			let properties = (instantiables[type]?.dependencies ?? []).compactMap { dependency in
				dependency.source.isInstantiated
					? instantiables[dependency.asInstantiatedType].map { InstantiatedProperty(label: dependency.property.label, builtType: $0.concreteInstantiable) }
					: nil
			}
			propertiesByType[type] = properties
			return properties
		}
	}

	/// The labels of those of `type`’s `properties` whose trees read its property `label`, looked for once per property.
	private mutating func labelsReading(_ label: String, among properties: [InstantiatedProperty], of type: TypeDescription) -> [String] {
		let property = PropertyOfType(type: type, label: label)
		if let labels = labelsReadingByProperty[property] {
			return labels
		} else {
			let readers = readers(of: label)
			let labels = readers.isEmpty ? [] : properties.filter { readers.contains($0.builtType) }.map(\.label)
			GenerationWork.record(readers.isEmpty ? 0 : properties.count, by: .findingPlacesAskedForBefore)
			labelsReadingByProperty[property] = labels
			return labels
		}
	}

	/// The types that receive `label`, and those that build one of them and declare no property of that label.
	private mutating func readers(of label: String) -> Set<TypeDescription> {
		guard readersOnAnyWayByLabel[label] == nil else { return readersOnAnyWayByLabel[label, default: []] }
		var readers = Set<TypeDescription>()
		var toVisit = Array(readersByLabel[label, default: []])
		while let type = toVisit.popLast() {
			guard readers.insert(type).inserted else { continue }
			toVisit += buildersByType[type, default: []].filter { builder in
				instantiables[builder]?.dependencies.contains { $0.property.label == label } != true
			}
		}
		GenerationWork.record(readers.count, by: .findingPlacesAskedForBefore)
		readersOnAnyWayByLabel[label] = readers
		return readers
	}

	private struct InstantiatedProperty {
		let label: String
		let builtType: TypeDescription
	}

	private struct PropertyOfType: Hashable {
		let type: TypeDescription
		let label: String
	}

	private let instantiables: [TypeDescription: Instantiable]
	/// The answers of `properties(of:)`.
	private var propertiesByType = [TypeDescription: [InstantiatedProperty]]()
	/// The answers of `labelsReading(_:among:of:)`.
	private var labelsReadingByProperty = [PropertyOfType: [String]]()
	/// The answers of `readers(of:)`.
	private var readersOnAnyWayByLabel = [String: Set<TypeDescription>]()
	/// The types that receive each label.
	private var readersByLabel = [String: Set<TypeDescription>]()
	private var buildersByType = [TypeDescription: Set<TypeDescription>]()
}
