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

extension FillFindingsFromFacts {
	/// The levels of one call that lead to its places of one type, and what they hand on to the types of the app that fill those places.
	///
	/// Where a library type builds a place beneath a value of its own and another library fills that place, the app’s code makes
	/// the type’s own level there, whose members take the value (`SeamSignature.ScopeEnum.Case.Kind.fill`). So a value that a
	/// place leaves out can reach its fill all the same. A `@Sendable` function inside such a fill leads on without that level.
	///
	/// The levels are read once for each call and type of place. Each value left out then takes one look at each way of each
	/// level, whatever the number of places that leave it out.
	struct LevelsToPlaces {
		init(ofCallTaking calledBuilders: CalledBuilders, holeType: SeamSignature.HoleType) {
			// A `@Sendable` builder can lead to a place whose own library builds it in plain code, so both of a type's count.
			let rootKeys = calledBuilders.builders.map(\.enumKey).filter { $0.holeType == holeType }
			propertiesHandedByDeclaration = Self.propertiesHanded(from: rootKeys, in: calledBuilders.enumsByKey)
			var indexByKey = [Key: Int]()
			var enums = [SeamSignature.ScopeEnum]()
			var keysToVisit = rootKeys
			while let key = keysToVisit.popLast() {
				guard indexByKey[key] == nil, let level = calledBuilders.enumsByKey[key] else { continue }
				indexByKey[key] = enums.count
				enums.append(level)
				for enumCase in level.cases {
					GenerationWork.record(1, by: .findingReadsOfValuesPlacesLeaveOut)
					keysToVisit += [Self.filledKey(of: enumCase), SeamSignature.ScopeEnum.heldKey(of: enumCase)].compactMap(\.self)
				}
			}
			roots = rootKeys.compactMap { indexByKey[$0] }
			let declarations = enums.map(\.key.declaration)
			self.declarations = declarations
			var waysByLevel = [Range<Int>]()
			var ways = [Way]()
			var waysHanding = [String: [(way: Int, property: Property, isOfHeldType: Bool)]]()
			var waysHeldAt = [[Int]](repeating: [], count: enums.count)
			for (index, level) in enums.enumerated() {
				let first = ways.count
				for enumCase in level.cases {
					let fields = enumCase.values?.fields ?? []
					GenerationWork.record(1 + fields.count, by: .findingReadsOfValuesPlacesLeaveOut)
					let filledKey = Self.filledKey(of: enumCase)
					let heldKey = SeamSignature.ScopeEnum.heldKey(of: enumCase)
					let makesFilled = SeamSignature.ScopeEnum.carriedInnerKey(of: enumCase) != nil
					for field in fields {
						waysHanding[field.property.label, default: []].append((ways.count, field.property, field.declaringType == heldKey?.declaration.typeName))
					}
					let filled: Way.Filled? = filledKey.map { key in
						indexByKey[key].map { .level($0) } ?? .unseen(key.declaration)
					}
					let held = heldKey.flatMap { indexByKey[$0] }
					// A level that the call doesn’t know leads to no place that it could be asked about.
					let isEndKnown = (heldKey == nil || held != nil) && (!makesFilled || filled?.level != nil)
					let levelsLedTo = Set([makesFilled ? filled?.level : nil, held].compactMap(\.self))
					for next in levelsLedTo {
						waysHeldAt[next].append(ways.count)
					}
					ways.append(Way(level: index, filled: filled, makesFilled: makesFilled, held: held, countOfLevelsLedTo: isEndKnown ? levelsLedTo.count : nil))
				}
				waysByLevel.append(first..<ways.count)
			}
			self.waysByLevel = waysByLevel
			self.ways = ways
			self.waysHanding = waysHanding
			self.waysHeldAt = waysHeldAt
			declarationsUnseen = Set(ways.compactMap { way in
				switch way.filled {
				case let .unseen(declaration): declaration
				case .level, nil: nil
				}
			})
			levelsByDeclaration = Dictionary(grouping: declarations.indices, by: { declarations[$0] })
			declarationsByTypeName = Dictionary(grouping: levelsByDeclaration.keys, by: \.typeName)
			libraryTypes = Set(declarations.map(\.libraryType) + declarationsUnseen.map(\.libraryType))
		}

		/// Those of `properties`, each left out by `hole`’s place, that no level hands to the place’s fill in place of what it leaves out.
		mutating func propertiesNotHanded(among properties: Set<Property>, at hole: SeamSignature.Hole) -> Set<Property> {
			let labels = Set(properties.map(\.label))
			let declarationsOnTheWay = declarationsOnTheWay(to: hole)
			var valuesByLabel = [String: [(property: Property, isReadFromRecord: Bool, declarations: [Declaration])]]()
			GenerationWork.record(hole.uncarriedDeclarations.count, by: .findingReadsOfValuesPlacesLeaveOut)
			for value in hole.uncarriedDeclarations where labels.contains(value.property.label) {
				valuesByLabel[value.property.label, default: []].append((value.property, value.isReadFromRecord, declarations(of: value, among: declarationsOnTheWay)))
			}
			return properties.filter { property in
				// A value that gives the property's readers nothing leaves them `nil`, as in one module. Another module's file tells
				// of a value by its label alone, so what it gives them isn't known.
				let values = valuesByLabel[property.label, default: []].filter { $0.isReadFromRecord || ScopeGenerator.provides($0.property, aFormReadBy: property) }
				let isEveryValueHandedOn = values.allSatisfy { value in
					value.declarations.allSatisfy { propertiesHandedByDeclaration[$0]?.contains(value.property) == true }
				}
				guard !isEveryValueHandedOn else { return false }
				let levels = levelsWithoutProperty(property)
				return !values.allSatisfy { $0.declarations.allSatisfy { isHandedNearer(than: $0, by: levels) } }
			}
		}

		private typealias Key = SeamSignature.ScopeEnum.Key
		private typealias Declaration = SeamSignature.ScopeEnum.LevelDeclaration

		/// What a case of a level leads to on its way to a place.
		private struct Way {
			/// The library whose place a fill on the way is in.
			enum Filled {
				case level(Int)
				/// A library type whose level the call doesn’t know.
				case unseen(Declaration)

				var level: Int? {
					switch self {
					case let .level(index): index
					case .unseen: nil
					}
				}
			}

			let level: Int
			/// The level of the library type whose place a fill on the way is in.
			let filled: Filled?
			/// Whether the app makes that level (`SeamSignature.ScopeEnum.carriedInnerKey(of:)`).
			let makesFilled: Bool
			/// The level that the case holds; `nil` for a place.
			let held: Int?
			/// How many levels the app makes on the way, or `nil` where the call doesn’t know one of them.
			let countOfLevelsLedTo: Int?
		}

		/// What the levels hand on of one value.
		private struct LevelsWithoutProperty {
			/// Whether each level that a caller reaches without the value has a way to a place on which nothing hands it.
			let isWithout: [Bool]
			/// The library types whose level the call doesn’t know, and that nothing nearer hands the value to.
			let unseen: Set<Declaration>
			/// Whether the call knows of levels that it doesn’t see, and something hands the value to each of them.
			let isHandedToEveryUnseenLevel: Bool
		}

		private let roots: [Int]
		/// The type whose level each level is.
		private let declarations: [Declaration]
		private let waysByLevel: [Range<Int>]
		private let ways: [Way]
		/// The ways that hand on a value of each label, and whether it is one of the type whose level the way holds, such as one
		/// that the type is forwarded.
		private let waysHanding: [String: [(way: Int, property: Property, isOfHeldType: Bool)]]
		/// The ways on which the app makes each level.
		private let waysHeldAt: [[Int]]
		private let levelsByDeclaration: [Declaration: [Int]]
		/// The types with a level by their name, which two libraries can each give a type.
		private let declarationsByTypeName: [TypeDescription: [Declaration]]
		private let libraryTypes: Set<TypeDescription>
		/// What each type hands on at every one of its levels that lead to a place.
		private let propertiesHandedByDeclaration: [Declaration: Set<Property>]
		/// The library types whose place a fill on a way is in, and whose level the call doesn’t know.
		private let declarationsUnseen: Set<Declaration>
		private var levelsByProperty = [Property: LevelsWithoutProperty]()

		private static func filledKey(of enumCase: SeamSignature.ScopeEnum.Case) -> Key? {
			if case let .fill(innerKey, _, _, _, _) = enumCase.kind {
				innerKey
			} else {
				nil
			}
		}

		/// The types on the way to `hole`’s place, each with the library whose tree builds it: the last library type before it.
		///
		/// A module can have a plain type of its own with the name of another module’s library type, so a type whose level the
		/// last library type describes under that name, and which that library’s own module declares, is the plain one.
		private func declarationsOnTheWay(to hole: SeamSignature.Hole) -> [Declaration] {
			GenerationWork.record(hole.typesToOwner.count, by: .findingReadsOfValuesPlacesLeaveOut)
			// The way starts in the tree of the library type that the call makes, whose level each root is.
			var libraryType = roots.first.map { declarations[$0].libraryType } ?? hole.scopeSeamType
			var libraryModuleName: String?
			return hole.typesToOwner.map { type in
				let described = Declaration(libraryType: libraryType, describedType: type.type)
				let isDescribedByLibrary = (libraryModuleName == nil || type.moduleName == libraryModuleName) && levelsByDeclaration[described] != nil
				if libraryTypes.contains(type.type), !isDescribedByLibrary {
					libraryType = type.type
					libraryModuleName = type.moduleName
					return Declaration(libraryType: libraryType, describedType: nil)
				} else {
					return described
				}
			}
		}

		/// The types that can declare `value`, which a place leaves out. Two modules can each have a type of that name on the way
		/// to the place, so each of them that the value can be of has to hand it on.
		private func declarations(of value: SeamSignature.Hole.UncarriedDeclaration, among declarationsOnTheWay: [Declaration]) -> [Declaration] {
			let named = Set(declarationsOnTheWay.filter { $0.typeName == value.declaringType })
			let withLevel = declarationsByTypeName[value.declaringType, default: []]
			GenerationWork.record(declarationsOnTheWay.count + withLevel.count, by: .findingReadsOfValuesPlacesLeaveOut)
			// A type that no way names, as the library that takes the place’s builder, is one of those with a level of its name.
			let unnamed = withLevel.filter { !named.contains($0) }
			if named.isEmpty {
				return unnamed.isEmpty ? [Declaration(libraryType: value.declaringType, describedType: nil)] : unnamed
			} else if named.count > 1, case let .boundByPassingUpSeam(reportingType, _, _) = value.reason {
				let reported = Set(declarationsReported(by: reportingType, among: declarationsOnTheWay)).intersection(named)
				return Array(reported.isEmpty ? named : reported)
			} else {
				return Array(named)
			}
		}

		/// Those of the types on the way whose values the library type `reportingType` says that a place further on leaves out:
		/// the types from it on, without those of another library whose own tree leads on to the next library type. That library
		/// says it of its own values.
		private func declarationsReported(by reportingType: TypeDescription, among declarationsOnTheWay: [Declaration]) -> [Declaration] {
			let start = declarationsOnTheWay.firstIndex(of: Declaration(libraryType: reportingType, describedType: nil)) ?? declarationsOnTheWay.startIndex
			var reported = [Declaration]()
			var ofLibrary = [Declaration]()
			for declaration in declarationsOnTheWay[start...] {
				if declaration.describedType == nil {
					if let last = ofLibrary.last, last.libraryType == reportingType || !leads(from: last, to: declaration) {
						reported += ofLibrary
					}
					ofLibrary = []
				}
				ofLibrary.append(declaration)
			}
			return ofLibrary.last?.libraryType == reportingType ? reported + ofLibrary : reported
		}

		/// Whether a level of `declaration` holds one of the library type `libraryType` that no fill builds.
		private func leads(from declaration: Declaration, to libraryType: Declaration) -> Bool {
			levelsByDeclaration[declaration, default: []].contains { level in
				GenerationWork.record(waysByLevel[level].count, by: .findingReadsOfValuesPlacesLeaveOut)
				return waysByLevel[level].contains { way in
					ways[way].filled == nil && ways[way].held.map { declarations[$0] } == libraryType
				}
			}
		}

		/// Whether every way from `declaration`, whose value a place leaves out, down to the place passes a level that hands a
		/// value of the same label. Such a level is of a type nearer to the place, as one that is forwarded a value of its own, and
		/// the fill’s types read what the nearest one hands.
		private func isHandedNearer(than declaration: Declaration, by levels: LevelsWithoutProperty) -> Bool {
			if let levelsOfType = levelsByDeclaration[declaration] {
				GenerationWork.record(levelsOfType.count, by: .findingReadsOfValuesPlacesLeaveOut)
				return !levels.unseen.contains(declaration) && !levelsOfType.contains { levels.isWithout[$0] }
			} else {
				// The app doesn’t see the levels of a filled library type that it never makes, so a type that it knows no level of
				// declares the value beneath one of those.
				return levels.isHandedToEveryUnseenLevel
			}
		}

		/// The levels from which a way leads to a place on which nothing hands `property`.
		private mutating func levelsWithoutProperty(_ property: Property) -> LevelsWithoutProperty {
			if let known = levelsByProperty[property] {
				return known
			} else {
				let handing = waysHanding[property.label, default: []]
				GenerationWork.record(handing.count + 2 * ways.count, by: .findingReadsOfValuesPlacesLeaveOut)
				var handsProperty = [Bool](repeating: false, count: ways.count)
				var handsValueOfHeldType = handsProperty
				for field in handing where field.property.provides(property) {
					handsProperty[field.way] = true
					handsValueOfHeldType[field.way] = handsValueOfHeldType[field.way] || field.isOfHeldType
				}
				// Found from the places up: a way lacks the value where each level that it leads to does.
				var lacksProperty = [Bool](repeating: false, count: declarations.count)
				var countsLeft = ways.map(\.countOfLevelsLedTo)
				var levelsToMark = ways.indices.filter { !handsProperty[$0] && countsLeft[$0] == 0 }.map { ways[$0].level }
				while let level = levelsToMark.popLast() {
					guard !lacksProperty[level] else { continue }
					lacksProperty[level] = true
					for way in waysHeldAt[level] {
						countsLeft[way] = countsLeft[way].map { $0 - 1 }
						if countsLeft[way] == 0, !handsProperty[way] {
							levelsToMark.append(ways[way].level)
						}
					}
				}
				// What a fill's own levels hand is nearer than anything that the library type whose place it is in declares.
				var isWithout = [Bool](repeating: false, count: declarations.count)
				var unseen = Set<Declaration>()
				var levelsNeverMade = [Way.Filled]()
				var isVisited = isWithout
				var levelsToRead = roots
				while let level = levelsToRead.popLast() {
					guard !isVisited[level] else { continue }
					isVisited[level] = true
					isWithout[level] = isWithout[level] || lacksProperty[level]
					for way in waysByLevel[level] {
						guard let held = ways[way].held else { continue }
						levelsToRead.append(held)
						guard let filled = ways[way].filled, !handsValueOfHeldType[way], lacksProperty[held] else { continue }
						if ways[way].makesFilled {
							filled.level.map { levelsToRead.append($0) }
						} else {
							levelsNeverMade.append(filled)
						}
					}
				}
				var isVisitedNeverMade = [Bool](repeating: false, count: declarations.count)
				while let filled = levelsNeverMade.popLast() {
					switch filled {
					case let .unseen(declaration):
						unseen.insert(declaration)
					case let .level(level):
						guard !isVisitedNeverMade[level] else { continue }
						isVisitedNeverMade[level] = true
						isWithout[level] = true
						for way in waysByLevel[level] {
							levelsNeverMade += [ways[way].filled, ways[way].held.map { .level($0) }].compactMap(\.self)
						}
					}
				}
				let withoutProperty = unseen.union(declarations.indices.filter { isWithout[$0] }.map { declarations[$0] })
				let levels = LevelsWithoutProperty(
					isWithout: isWithout,
					unseen: unseen,
					isHandedToEveryUnseenLevel: !declarationsUnseen.isEmpty && declarationsUnseen.isDisjoint(with: withoutProperty),
				)
				levelsByProperty[property] = levels
				return levels
			}
		}

		/// What each type hands on at every one of its levels that `rootKeys` lead to.
		private static func propertiesHanded(from rootKeys: [Key], in enumsByKey: [Key: SeamSignature.ScopeEnum]) -> [Declaration: Set<Property>] {
			var handed = [Declaration: Set<Property>]()
			var visitedKeys = Set<Key>()
			var keysToVisit = rootKeys
			var keysLeftOut = [Key]()
			while let key = keysToVisit.popLast() {
				guard visitedKeys.insert(key).inserted, let level = enumsByKey[key] else { continue }
				for enumCase in level.cases {
					let fields = enumCase.values?.fields ?? []
					GenerationWork.record(1 + fields.count, by: .findingReadsOfValuesPlacesLeaveOut)
					let carriedKey = SeamSignature.ScopeEnum.carriedInnerKey(of: enumCase)
					keysToVisit += [SeamSignature.ScopeEnum.heldKey(of: enumCase), carriedKey].compactMap(\.self)
					if carriedKey == nil, let filledKey = filledKey(of: enumCase) {
						keysLeftOut.append(filledKey)
					}
					// The level that the case carries of the type itself tells what the type hands on.
					guard carriedKey?.declaration != key.declaration else { continue }
					let handedByCase = Set(fields.lazy.map(\.property))
					handed[key.declaration] = handed[key.declaration]?.intersection(handedByCase) ?? handedByCase
				}
			}
			var visitedKeysLeftOut = Set<Key>()
			while let key = keysLeftOut.popLast() {
				guard visitedKeysLeftOut.insert(key).inserted, let level = enumsByKey[key] else { continue }
				handed[key.declaration] = []
				GenerationWork.record(level.cases.count, by: .findingReadsOfValuesPlacesLeaveOut)
				keysLeftOut += level.cases.flatMap(\.levelsHeld)
			}
			return handed
		}
	}
}
