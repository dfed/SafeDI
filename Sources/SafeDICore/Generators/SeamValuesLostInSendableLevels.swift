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

/// The values that a library type hands on in its plain level and can’t in its `Sendable` one, for the places beneath the latter.
///
/// Where a call takes for its place what a call further out fills another place with, one function builds both, and a type above
/// the inner call hands it a value of its own. Its plain level says so. A loop behind a `Sendable` builder comes back through the
/// type’s `Sendable` level, which carries nothing bound outside the function: what fills a place there would read `nil` from the
/// second round on without a word. No way that the places are read along leads through that call, so the levels tell of it.
struct SeamValuesLostInSendableLevels {
	/// Each value is followed down each level once, so the work grows with the cases of the levels times the values lost.
	init(scopeEnums: [SeamSignature.ScopeEnum], instantiables: [TypeDescription: Instantiable]) {
		guard scopeEnums.contains(where: \.key.isSendable) else {
			valuesBySite = [:]
			return
		}
		let enumsByKey = Dictionary(scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		var libraryLevels = LibraryLevels(scopeEnums: scopeEnums)
		var toFollow = [(level: SeamSignature.ScopeEnum.Key, value: SeamSignature.Hole.Field)]()
		var work = 0
		var labelsReceivedByType = [TypeDescription: Set<String>]()
		let numbersByKey = Dictionary(scopeEnums.enumerated().map { ($1.key, $0) }, uniquingKeysWith: { first, _ in first })
		let loopsByNumber = ScopeGenerator.stronglyConnectedComponents(of: scopeEnums.map { scopeEnum in
			work += scopeEnum.cases.count
			return Set(scopeEnum.cases.compactMap { SeamSignature.ScopeEnum.heldKey(of: $0).flatMap { numbersByKey[$0] } })
		})
		for (position, sendableLevel) in scopeEnums.enumerated() where sendableLevel.key.isSendable {
			guard let plainLevel = enumsByKey[SeamSignature.ScopeEnum.Key(seamType: sendableLevel.key.seamType, holeType: sendableLevel.key.holeType, isSendable: false, describedType: sendableLevel.key.describedType)] else { continue }
			var valuesByLevelHeld = [HeldLevel: [SeamSignature.Hole.Field]]()
			for enumCase in plainLevel.cases {
				guard let held = HeldLevel(of: enumCase) else { continue }
				valuesByLevelHeld[held, default: []] += enumCase.values?.fields ?? []
				work += 1 + (enumCase.values?.fields.count ?? 0)
			}
			for enumCase in sendableLevel.cases {
				work += 1
				guard let held = HeldLevel(of: enumCase), let level = SeamSignature.ScopeEnum.heldKey(of: enumCase) else { continue }
				// A type on the loop itself is on the ways that the places are read along, and makes the level of each round.
				guard numbersByKey[level].map({ loopsByNumber[$0] }) != loopsByNumber[position] else { continue }
				let labelsCarried = Self.labelsCarried(by: enumCase)
				for field in valuesByLevelHeld[held] ?? [] where !labelsCarried.contains(field.property.label) && !field.isSeamParameter {
					// A value that its type only receives, under another name too, comes from the caller, from whom what fills a place
					// beneath gets the same one.
					if labelsReceivedByType[field.declaringType] == nil {
						let dependencies = instantiables[field.declaringType]?.dependencies ?? []
						work += dependencies.count
						labelsReceivedByType[field.declaringType] = Set(dependencies.compactMap { dependency in
							dependency.source.fulfillingProperty?.label ?? (SeamAssembledPlaces.isBoundByItsScope(dependency) ? nil : dependency.property.label)
						})
					}
					guard !labelsReceivedByType[field.declaringType, default: []].contains(field.property.label) else { continue }
					guard libraryLevels.reachesFill(field.property.label, through: enumCase) else { continue }
					toFollow.append((level, field))
				}
			}
		}
		var levelsByLabel = [String: Set<SeamSignature.ScopeEnum.Key>]()
		var valuesBySite = [SeamSignature.Hole.Site: [SeamSignature.Hole.Field]]()
		// First in, first out, and in the order of the levels, so that no set decides which of two values of a label is told.
		var next = 0
		while next < toFollow.count {
			let (level, value) = toFollow[next]
			next += 1
			let label = value.property.label
			guard levelsByLabel[label, default: []].insert(level).inserted else { continue }
			for enumCase in enumsByKey[level]?.cases ?? [] {
				work += 1
				guard !Self.labelsCarried(by: enumCase).contains(label) else { continue }
				if let held = SeamSignature.ScopeEnum.heldKey(of: enumCase) {
					if libraryLevels.reachesFill(label, through: enumCase) {
						toFollow.append((held, value))
					}
				} else {
					for site in enumCase.placeSites {
						valuesBySite[site, default: []].append(value)
					}
				}
			}
		}
		GenerationWork.record(work + libraryLevels.readCount, by: .findingValuesLostInSendableLevels)
		self.valuesBySite = valuesBySite
	}

	/// Tells each of `holes` of the values that a way to its place loses, but for the labels that it tells of already.
	func tell(_ holes: inout [SeamSignature.Hole]) {
		for position in holes.indices {
			guard let values = valuesBySite[holes[position].site] else { continue }
			let labelsTold = Set(GenerationWork.taking(holes[position].uncarriedDeclarationsOfEveryWay, by: .findingValuesLostInSendableLevels).map(\.property.label))
			for value in GenerationWork.taking(values, by: .findingValuesLostInSendableLevels) where !labelsTold.contains(value.property.label) {
				holes[position].uncarriedDeclarations.append(SeamSignature.Hole.UncarriedDeclaration(
					property: value.property,
					declaringType: value.declaringType,
					declarationLocation: value.declarationLocation,
					parameterTakingType: value.parameterTakingType,
					builtAfter: nil,
					reason: .boundOutsideSendableFunction(functionProperty: holes[position].site.path.dropLast().last ?? holes[position].property, function: .other, isForwarded: false, cycleParameter: nil, alias: nil),
				))
			}
		}
	}

	// MARK: Private

	/// The levels of the library types whose places a case can fill, by what they hand on.
	private struct LibraryLevels {
		init(scopeEnums: [SeamSignature.ScopeEnum]) {
			self.scopeEnums = scopeEnums
			keys = Set(scopeEnums.map(\.key))
		}

		/// How many cases of the levels were read.
		private(set) var readCount = 0

		/// Whether some way through the library type whose place `enumCase` fills reaches the fill without a nearer value of `label`,
		/// which would hide the one from further out. A case that fills no place of another library type hides none.
		mutating func reachesFill(_ label: String, through enumCase: SeamSignature.ScopeEnum.Case) -> Bool {
			if case let .fill(innerKey, _, _, _, _) = enumCase.kind, keys.contains(innerKey) {
				levelsReachingPlace(without: label).contains(innerKey)
			} else {
				true
			}
		}

		// MARK: Private

		private let scopeEnums: [SeamSignature.ScopeEnum]
		private let keys: Set<SeamSignature.ScopeEnum.Key>
		private var levelsByLabel = [String: Set<SeamSignature.ScopeEnum.Key>]()

		/// The levels from which some way leads to a place and hands on no value of `label`. Found from the places up, once a label,
		/// with each case read a fixed number of times.
		private mutating func levelsReachingPlace(without label: String) -> Set<SeamSignature.ScopeEnum.Key> {
			if let levels = levelsByLabel[label] {
				return levels
			} else {
				var levels = Set<SeamSignature.ScopeEnum.Key>()
				var toVisit = [SeamSignature.ScopeEnum.Key]()
				// Each case that leads on, with how many of the levels it leads through don’t reach a place yet.
				var casesLeadingOn = [(key: SeamSignature.ScopeEnum.Key, awaitedCount: Int)]()
				var casesByAwaitedLevel = [SeamSignature.ScopeEnum.Key: [Int]]()
				for scopeEnum in scopeEnums {
					readCount += scopeEnum.cases.count
					for enumCase in scopeEnum.cases where !SeamValuesLostInSendableLevels.labelsCarried(by: enumCase).contains(label) {
						let awaited: Set<SeamSignature.ScopeEnum.Key>
						switch enumCase.kind {
						case .place:
							awaited = []
						case let .nested(key, _, _), let .inner(key, _, _):
							awaited = [key]
						case let .fill(innerKey, _, key, _, _):
							awaited = keys.contains(innerKey) ? [innerKey, key] : [key]
						}
						if awaited.isEmpty {
							if levels.insert(scopeEnum.key).inserted {
								toVisit.append(scopeEnum.key)
							}
						} else {
							for key in awaited {
								casesByAwaitedLevel[key, default: []].append(casesLeadingOn.count)
							}
							casesLeadingOn.append((scopeEnum.key, awaited.count))
						}
					}
				}
				while let level = toVisit.popLast() {
					for index in casesByAwaitedLevel[level] ?? [] {
						casesLeadingOn[index].awaitedCount -= 1
						if casesLeadingOn[index].awaitedCount == 0, levels.insert(casesLeadingOn[index].key).inserted {
							toVisit.append(casesLeadingOn[index].key)
						}
					}
				}
				levelsByLabel[label] = levels
				return levels
			}
		}
	}

	/// What a case of a level leads to, whether the level is `Sendable` or not.
	private struct HeldLevel: Hashable {
		init?(of enumCase: SeamSignature.ScopeEnum.Case) {
			guard let key = SeamSignature.ScopeEnum.heldKey(of: enumCase) else { return nil }
			seamType = key.seamType
			holeType = key.holeType
			describedType = key.describedType
		}

		let seamType: TypeDescription
		let holeType: SeamSignature.HoleType
		let describedType: TypeDescription?
	}

	private let valuesBySite: [SeamSignature.Hole.Site: [SeamSignature.Hole.Field]]

	/// The labels of what a case hands on, or binds only after its property: a value from further out reaches nothing beneath.
	private static func labelsCarried(by enumCase: SeamSignature.ScopeEnum.Case) -> Set<String> {
		enumCase.values.map { Set($0.fields.map(\.property.label)).union($0.labelsBoundLater) } ?? []
	}
}
