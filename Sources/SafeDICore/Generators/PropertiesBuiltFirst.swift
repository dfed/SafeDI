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

/// The properties that types of a library build before their siblings, whatever the order they are declared in, so that a loop
/// can build the owner of a place again with the place filled.
///
/// Where a loop builds a type again inside a `@Sendable` function, the function can make the type’s own level anew only from the
/// levels it holds. A level on the way hands on what its type built before the property that leads on (`SeamSignature.ScopeEnum.Values`),
/// and those values are not at hand inside the function. So the way is open only where the property is the first that its type
/// builds. Where a declared order closed it, the place stayed `nil` and an app that fills it was refused
/// (`SeamSignature.Hole.declarationLeavingNil`), though the same app with its properties in another order builds.
struct PropertiesBuiltFirst: Sendable {
	private var propertiesByType = [TypeDescription: Set<Property>]()

	/// No property: every type builds its properties in the usual order.
	init() {}

	/// The properties with which the library types of `seamRoots` may leave fewer places `nil`, found from the levels they
	/// settled to.
	///
	/// For each place that a loop leaves `nil`, this looks for the ways from the library type’s own `Sendable` levels to the plain
	/// level the place needs that have the fewest properties to build first, and takes the properties of all of them: which of
	/// them is taken alone could only follow a name or a declared order. For the same reason a property counts where it is the
	/// first already. Each level is read once for each library type.
	init(leavingFewerPlacesNilIn seamRoots: [(TypeDescription, ScopeGenerator.SeamRoot?)], instantiables: [TypeDescription: Instantiable]) {
		var siblings = SiblingsBuilt(instantiables: instantiables)
		for case let (seamType, seamRoot?) in seamRoots {
			let levelsAskedFor = GenerationWork.taking(seamRoot.signature.holes, by: .findingPlacesLeftNil).compactMap { hole in
				hole.declarationLeavingNil.map { declaration in
					SeamSignature.ScopeEnum.Key(seamType: seamType, holeType: hole.holeType, isSendable: false, describedType: declaration.closedOnBuiltType == seamType ? nil : declaration.closedOnBuiltType)
				}
			}
			guard !levelsAskedFor.isEmpty else { continue }
			for (type, property) in Ways(from: seamType, in: seamRoot.signature, siblings: &siblings).propertiesBuiltFirst(onWaysTo: levelsAskedFor) {
				propertiesByType[type, default: []].insert(property)
			}
		}
	}

	var isEmpty: Bool {
		propertiesByType.isEmpty
	}

	func contains(_ property: Property?, of instantiable: Instantiable) -> Bool {
		property.map { propertiesByType[instantiable.concreteInstantiable, default: []].contains($0) } ?? false
	}

	/// How many places of `seamRoots` a loop leaves `nil`.
	static func countOfPlacesLeftNil(in seamRoots: [(TypeDescription, ScopeGenerator.SeamRoot?)]) -> Int {
		seamRoots.reduce(0) { count, seamRoot in
			count + (seamRoot.1.map { GenerationWork.taking($0.signature.holes, by: .findingPlacesLeftNil).count { $0.declarationLeavingNil != nil } } ?? 0)
		}
	}

	/// Whether `seamRoots`, settled with some properties built first, leave fewer places `nil` than `seamRootsBefore`, settled
	/// without them, and every app that built with those still builds.
	///
	/// Such an app fills places of types that no `nil` place of the library has, since what fills one place fills all of its type.
	/// So each of those still has to be filled, and has to hand its fill the values it did: a value that a type now builds after
	/// the property leading to the place is no longer at hand there.
	static func leavesFewerPlacesNil(_ seamRoots: [(TypeDescription, ScopeGenerator.SeamRoot?)], than seamRootsBefore: [(TypeDescription, ScopeGenerator.SeamRoot?)]) -> Bool {
		guard countOfPlacesLeftNil(in: seamRoots) < countOfPlacesLeftNil(in: seamRootsBefore) else { return false }
		let holesByPlace = Dictionary(grouping: seamRoots.flatMap { seamType, seamRoot in
			(seamRoot?.signature.holes ?? []).map { (place: Place(hole: $0, seamType: seamType), hole: $0) }
		}, by: \.place)
		return seamRootsBefore.allSatisfy { seamType, seamRoot in
			let holesBefore = seamRoot?.signature.holes ?? []
			let typesNoAppFills = Set(holesBefore.lazy.filter { $0.declarationLeavingNil != nil }.map(\.holeType.instantiatedType))
			return holesBefore.allSatisfy { holeBefore in
				typesNoAppFills.contains(holeBefore.holeType.instantiatedType) || holesByPlace[Place(hole: holeBefore, seamType: seamType)].map { holes in
					holes.allSatisfy { $0.hole.declarationLeavingNil == nil && hands($0.hole, whatIsHandedBy: holeBefore) }
				} ?? false
			}
		}
	}

	/// Whether a fill of `hole` is handed each value that a fill of `holeBefore` was, on every way to the place.
	private static func hands(_ hole: SeamSignature.Hole, whatIsHandedBy holeBefore: SeamSignature.Hole) -> Bool {
		let values = Set(hole.fieldsOfEveryWay.map(ValueHanded.init))
		return holeBefore.fieldsOfEveryWay.allSatisfy { values.contains(ValueHanded($0)) }
			&& labelsNotHandedOnSomeWay(by: hole).isSubset(of: labelsNotHandedOnSomeWay(by: holeBefore))
	}

	/// The labels that a fill of `hole` can’t read on some way to the place, or reads as another declaration’s value there.
	private static func labelsNotHandedOnSomeWay(by hole: SeamSignature.Hole) -> Set<String> {
		hole.ways.reduce(into: hole.labelsNoFillIsHandedOnSomeWay.union(hole.labelsSomeOtherWayLacks)) { labels, way in
			labels.formUnion(way.reenteringPlaceFields.map(\.carried.field.property.label))
			labels.formUnion(way.declarationsHiddenByFields.map(\.property.label))
		}
	}

	/// What names a place of the library type `seamType` in whichever order its types build their properties.
	private struct Place: Hashable {
		init(hole: SeamSignature.Hole, seamType: TypeDescription) {
			self.seamType = seamType
			ownerType = hole.ownerType
			property = hole.property
			builderLabel = hole.builderLabel
			caseName = hole.enumPlace?.caseName
		}

		let seamType: TypeDescription
		let ownerType: TypeDescription
		let property: Property
		let builderLabel: String
		let caseName: String?
	}

	/// A value that a place hands its fill, by the declaration that makes it.
	private struct ValueHanded: Hashable {
		init(_ field: SeamSignature.Hole.Field) {
			property = field.property
			declaringType = field.declaringType
		}

		let property: Property
		let declaringType: TypeDescription
	}

	/// What each type builds itself, worked out once for each type.
	private struct SiblingsBuilt {
		init(instantiables: [TypeDescription: Instantiable]) {
			self.instantiables = instantiables
		}

		/// Whether `type` can build `property` first: what the property builds receives nothing that the type builds.
		mutating func canBuildFirst(_ property: Property, of type: TypeDescription) -> Bool {
			let typeProperty = TypeProperty(type: type, property: property)
			if let canBuildFirst = canBuildFirstByProperty[typeProperty] {
				return canBuildFirst
			} else {
				let labelsBuilt = labelsBuilt(by: type)
				let child = instantiables[type]?.dependencies.first { $0.property == property }.flatMap { DependencyTreeGenerator.productionInstantiable(fulfilling: $0.asInstantiatedType, in: instantiables) }
				let canBuildFirst = labelsBuilt.contains(property.label) && GenerationWork.taking(child?.dependencies ?? [], by: .findingPlacesLeftNil).allSatisfy { dependency in
					if case .received = dependency.source {
						!labelsBuilt.contains(dependency.property.label)
					} else {
						true
					}
				}
				canBuildFirstByProperty[typeProperty] = canBuildFirst
				return canBuildFirst
			}
		}

		/// The labels of the properties that `type` builds.
		mutating func labelsBuilt(by type: TypeDescription) -> Set<String> {
			if let labels = labelsBuiltByType[type] {
				return labels
			} else {
				let labels = Set(GenerationWork.taking(instantiables[type]?.dependencies ?? [], by: .findingPlacesLeftNil).compactMap { dependency in
					if case .instantiated = dependency.source {
						dependency.property.label
					} else {
						nil
					}
				})
				labelsBuiltByType[type] = labels
				return labels
			}
		}

		private struct TypeProperty: Hashable {
			let type: TypeDescription
			let property: Property
		}

		private let instantiables: [TypeDescription: Instantiable]
		private var labelsBuiltByType = [TypeDescription: Set<String>]()
		private var canBuildFirstByProperty = [TypeProperty: Bool]()
	}

	/// The ways from a library type’s own `Sendable` levels to every other level, each with the fewest properties to build first.
	private struct Ways {
		/// How a way reaches a level from the one before it.
		private struct Step {
			let previous: SeamSignature.ScopeEnum.Key
			/// The property that `previous`’s type has to build first for it, or `nil` for a member that takes no values.
			let property: Property?
			/// How many properties the way has to build first, this one included.
			let countOfProperties: Int
		}

		private let seamType: TypeDescription
		private var stepsByLevel = [SeamSignature.ScopeEnum.Key: [Step]]()
		/// The fewest properties to build first on a way to each level.
		private var countByLevel = [SeamSignature.ScopeEnum.Key: Int]()

		init(from seamType: TypeDescription, in signature: SeamSignature, siblings: inout SiblingsBuilt) {
			self.seamType = seamType
			let levels = Dictionary(signature.scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
			// The levels to read next, those of the ways with as many properties as one another together.
			var levelsToRead = levels.keys.filter { $0.seamType == seamType && $0.isSendable && $0.describedType == nil }
			var countOfProperties = 0
			while !levelsToRead.isEmpty {
				var levelsBehindProperties = [SeamSignature.ScopeEnum.Key]()
				while let key = levelsToRead.popLast() {
					guard countByLevel[key] == nil else { continue }
					countByLevel[key] = countOfProperties
					let cases = levels[key]?.cases ?? []
					GenerationWork.record(1 + cases.count, by: .findingPlacesLeftNil)
					for enumCase in cases {
						let fields = enumCase.values?.fields ?? []
						let levelsHeld = [SeamSignature.ScopeEnum.heldKey(of: enumCase), SeamSignature.ScopeEnum.carriedInnerKey(of: enumCase)].compactMap(\.self)
						if key.seamType == seamType, let property = enumCase.property, isBuiltFirst(property, of: key.describedType ?? seamType, insteadOf: fields, siblings: &siblings) {
							levelsBehindProperties += levelsHeld
							for levelHeld in levelsHeld {
								stepsByLevel[levelHeld, default: []].append(Step(previous: key, property: property, countOfProperties: countOfProperties + 1))
							}
						} else if fields.isEmpty {
							levelsToRead += levelsHeld
							for levelHeld in levelsHeld {
								stepsByLevel[levelHeld, default: []].append(Step(previous: key, property: nil, countOfProperties: countOfProperties))
							}
						}
					}
				}
				levelsToRead = levelsBehindProperties
				countOfProperties += 1
			}
		}

		/// Whether `property` leads on only where `type` builds it first: the type builds others too, can build this one before
		/// them, and hands on nothing but them, `fields`, where it doesn’t.
		private func isBuiltFirst(_ property: Property, of type: TypeDescription, insteadOf fields: [SeamSignature.Hole.Field], siblings: inout SiblingsBuilt) -> Bool {
			let labelsBuilt = siblings.labelsBuilt(by: type)
			GenerationWork.record(fields.count, by: .findingPlacesLeftNil)
			return labelsBuilt.count > 1 && fields.allSatisfy { labelsBuilt.contains($0.property.label) } && siblings.canBuildFirst(property, of: type)
		}

		/// The properties to build first on every way to one of `levels` that has the fewest of them, each with its type.
		func propertiesBuiltFirst(onWaysTo levels: [SeamSignature.ScopeEnum.Key]) -> [(type: TypeDescription, property: Property)] {
			var properties = [(type: TypeDescription, property: Property)]()
			var levelsToVisit = levels
			var levelsVisited = Set<SeamSignature.ScopeEnum.Key>()
			while let level = levelsToVisit.popLast() {
				guard levelsVisited.insert(level).inserted, let count = countByLevel[level] else { continue }
				for step in GenerationWork.taking(stepsByLevel[level, default: []], by: .findingPlacesLeftNil) where step.countOfProperties == count {
					if let property = step.property {
						properties.append((step.previous.describedType ?? seamType, property))
					}
					levelsToVisit.append(step.previous)
				}
			}
			return properties
		}
	}
}
