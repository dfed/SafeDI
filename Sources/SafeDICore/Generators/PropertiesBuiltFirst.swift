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
	private var propertyByType = [TypeDescription: Property]()

	/// No property: every type builds its properties in the usual order.
	init() {}

	/// The properties with which the library types of `seamRoots` leave fewer places `nil`, found from the levels they settled to.
	///
	/// For each place that a loop leaves `nil`, this looks for the way from the library type’s own `Sendable` levels to the plain
	/// level the place needs that has the fewest properties to build first. Each level is read once for each library type, and of
	/// two ways with as many the one whose types and labels sort first is taken, so that no declared order decides. A type that
	/// would have to build two properties first builds none first.
	init(leavingFewerPlacesNilIn seamRoots: [(TypeDescription, ScopeGenerator.SeamRoot?)], instantiables: [TypeDescription: Instantiable]) {
		var propertiesByType = [TypeDescription: Set<Property>]()
		for case let (seamType, seamRoot?) in seamRoots {
			let levelsAskedFor = seamRoot.signature.holes.compactMap { hole in
				hole.declarationLeavingNil.map { declaration in
					SeamSignature.ScopeEnum.Key(seamType: seamType, holeType: hole.holeType, isSendable: false, describedType: declaration.closedOnBuiltType == seamType ? nil : declaration.closedOnBuiltType)
				}
			}
			guard !levelsAskedFor.isEmpty else { continue }
			let ways = Ways(from: seamType, in: seamRoot.signature, instantiables: instantiables)
			var stepsTaken = Set<Int>()
			for key in levelsAskedFor {
				var next = ways.stepByLevel[key]
				while let index = next, stepsTaken.insert(index).inserted {
					let step = ways.steps[index]
					propertiesByType[step.type, default: []].insert(step.property)
					next = step.previous
				}
			}
		}
		propertyByType = propertiesByType.compactMapValues { $0.count == 1 ? $0.first : nil }
	}

	var isEmpty: Bool {
		propertyByType.isEmpty
	}

	func contains(_ property: Property?, of instantiable: Instantiable) -> Bool {
		property != nil && propertyByType[instantiable.concreteInstantiable] == property
	}

	/// How many places of `seamRoots` a loop leaves `nil`.
	static func countOfPlacesLeftNil(in seamRoots: [(TypeDescription, ScopeGenerator.SeamRoot?)]) -> Int {
		seamRoots.reduce(0) { count, seamRoot in
			count + (seamRoot.1?.signature.holes.count { $0.declarationLeavingNil != nil } ?? 0)
		}
	}

	/// The ways from a library type’s own `Sendable` levels to every other level, each with the fewest properties to build first.
	private struct Ways {
		/// A property that a way needs built first.
		struct Step {
			/// The type that declares `property`.
			let type: TypeDescription
			let property: Property
			/// The step before it on the way, or `nil` for the first.
			let previous: Int?
		}

		private(set) var steps = [Step]()
		/// The last step on the way to each level that needs one.
		private(set) var stepByLevel = [SeamSignature.ScopeEnum.Key: Int]()

		init(from seamType: TypeDescription, in signature: SeamSignature, instantiables: [TypeDescription: Instantiable]) {
			let levels = Dictionary(signature.scopeEnums.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
			var levelsReached = Set(levels.keys.filter { $0.seamType == seamType && $0.isSendable && $0.describedType == nil })
			// The levels reached with as many steps as one another, with the last step to each group of them.
			var levelsByLastStep: [(step: Int?, levels: [SeamSignature.ScopeEnum.Key])] = [(nil, Array(levelsReached))]
			while !levelsByLastStep.isEmpty {
				var stepsFound = [(step: Step, levels: [SeamSignature.ScopeEnum.Key])]()
				for (lastStep, levelsOfStep) in levelsByLastStep {
					var levelsToRead = levelsOfStep
					while let key = levelsToRead.popLast() {
						stepByLevel[key] = lastStep
						let cases = levels[key]?.cases ?? []
						GenerationWork.record(1 + cases.count, by: .findingPlacesLeftNil)
						for enumCase in cases {
							let fields = enumCase.values?.fields ?? []
							let levelsHeld = [SeamSignature.ScopeEnum.heldKey(of: enumCase), SeamSignature.ScopeEnum.carriedInnerKey(of: enumCase)].compactMap(\.self)
							if fields.isEmpty {
								levelsToRead += levelsHeld.filter { levelsReached.insert($0).inserted }
							} else if key.seamType == seamType, let property = enumCase.property,
							          Self.buildsNothingFirst(for: property, of: key.describedType ?? seamType, beforeWhich: fields, instantiables: instantiables)
							{
								stepsFound.append((Step(type: key.describedType ?? seamType, property: property, previous: lastStep), levelsHeld))
							}
						}
					}
				}
				levelsByLastStep = []
				// Every level's cases are met in the order of a set or of a declaration, neither of which may choose a way.
				for (step, levelsHeld) in stepsFound.sorted(by: { ($0.step.type.asSource, $0.step.property.label, $0.step.previous ?? -1) < ($1.step.type.asSource, $1.step.property.label, $1.step.previous ?? -1) }) {
					let levelsFound = levelsHeld.filter { levelsReached.insert($0).inserted }
					guard !levelsFound.isEmpty else { continue }
					levelsByLastStep.append((steps.count, levelsFound))
					steps.append(step)
				}
			}
		}

		/// Whether `type` can build `property` before each of `fields`, which it binds before it now: each is a sibling that
		/// the type builds, and none is one that what the property builds receives.
		private static func buildsNothingFirst(for property: Property, of type: TypeDescription, beforeWhich fields: [SeamSignature.Hole.Field], instantiables: [TypeDescription: Instantiable]) -> Bool {
			var labelsBuilt = Set<String>()
			var labelsReceived = Set<String>()
			for dependency in instantiables[type]?.dependencies ?? [] {
				guard case .instantiated = dependency.source else { continue }
				labelsBuilt.insert(dependency.property.label)
				if dependency.property == property {
					let child = DependencyTreeGenerator.productionInstantiable(fulfilling: dependency.asInstantiatedType, in: instantiables)
					labelsReceived.formUnion(child?.dependencies.compactMap {
						if case .received = $0.source {
							$0.property.label
						} else {
							nil
						}
					} ?? [])
				}
			}
			return fields.allSatisfy { labelsBuilt.contains($0.property.label) && !labelsReceived.contains($0.property.label) }
		}
	}
}
