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

/// Which places stay `nil` because of fills that are errors: one rule for the driver, which leaves the fills of those
/// places out, and for the facts, which then ask the caller for nothing they read.
///
/// SafeDI 2.4.6 never asked for some places, and gave them `nil`. Where a fill is an error, the place it fills stays `nil` if
/// it is one of those and built only if available. If it isn’t, SafeDI 2.4.6 built the app only where every way to the fill
/// leads through a place it gave `nil`, so the nearest such place on each way stays `nil`. Where another way leads there, the
/// fill is still judged, and reported.
///
/// No place is left `nil` in a module with a required place beneath a fulfiller’s own level, one that a library type passes up
/// from the level of another that fills a place and is filled itself, nor in a module that sees a library type of a module like
/// that, whether or not one of its trees calls it. It doesn’t matter where the required place stands: beside, beneath or around
/// the one that is an error, or filled by a library between
/// (`SeamSignature.isOfModuleWithRequiredPlaceBeneathFulfillersLevel`, `SeamCall.leavesNoPlaceNil`). No app can rely on a `nil`
/// there: SafeDI 2.4.6 gave the required place `nil` too, so the library never compiled. The same goes for a module whose fill
/// requires a value that SafeDI 2.4.6 never handed on (`ValuesNeverHandedBefore`), and for a module with a loop of library types
/// that SafeDI 2.4.6 refused (`LoopsRefusedBefore`), which marks the module's library types as such a required place does.
///
/// Deliberate gap (item 143 of the 2.4.8 list): one module builds the outer place that stays `nil` here, and can hand the
/// inner one its value.
enum PlacesLeftNil {
	/// The steps that fill the places left `nil`, each once with the refused step it stays `nil` for: the first of `refused`
	/// that a walk up from it meets the place from.
	/// - Parameters:
	///   - refused: The steps to the fills that are errors, in the order they are reported.
	///   - stepsInto: The steps that build a node, in a fixed order.
	///   - source: The node a step leads from.
	///   - canStayNil: Whether a step fills a place that can stay `nil` (`SeamSignature.SitesBefore.canStayNil(_:)`).
	static func steps(
		for refused: [Int],
		stepsInto: (_ node: Int) -> [Int],
		source: (_ step: Int) -> Int,
		canStayNil: (_ step: Int) -> Bool,
	) -> [(step: Int, refused: Int)] {
		var stepsLeftNil = [(step: Int, refused: Int)]()
		var visitedSteps = Set<Int>()
		var visitedNodes = Set<Int>()
		for refusedStep in refused {
			// Each step on a way up is visited once, and none above a place that stays `nil`.
			var pending = [refusedStep]
			while let step = pending.popLast() {
				guard visitedSteps.insert(step).inserted else { continue }
				if canStayNil(step) {
					stepsLeftNil.append((step, refusedStep))
				} else if visitedNodes.insert(source(step)).inserted {
					pending += stepsInto(source(step))
				}
			}
		}
		GenerationWork.record(visitedSteps.count, by: .findingPlacesLeftNil)
		return stepsLeftNil
	}
}

/// A place that a call of a library type gives `nil`.
struct PlaceOfCallLeftNil {
	let calledType: TypeDescription
	/// The place's case (`SeamSignature.Hole.fillCaseKey`), whose places one fill serves.
	let fillCaseKey: String
	/// The type that would fill it.
	let fulfillingType: TypeDescription
	/// The labels that the fill’s tree reads and isn’t handed, which are why it is an error. Found only where a loop of library
	/// types is settled as if every fill were made (`SeamCall.makesRefusedFills`), and `nil` where the place stays `nil` for
	/// another fill’s sake too.
	var labelsNotHanded: Set<String>?
}

/// The ways through a module's scopes to its calls of library types, which a walk up from a fill follows (`PlacesLeftNil`).
struct WaysThroughScopes {
	/// A step from a scope to one it builds: to the scope of a property, or to the fill of a place of the call it is. Or a step
	/// out of these scopes, to a place that no type here fills.
	typealias Step = (source: Int, place: (calledType: TypeDescription, hole: SeamSignature.Hole)?)

	/// - Parameter scopes: Each scope once, in a fixed order.
	init(_ scopes: [Scope]) {
		let indexByType = Dictionary(scopes.enumerated().map { ($0.element.instantiable.concreteInstantiable, $0.offset) }, uniquingKeysWith: { first, _ in first })
		func addStep(from source: Int, to target: Scope, filling place: (calledType: TypeDescription, hole: SeamSignature.Hole)?) {
			indexByType[target.instantiable.concreteInstantiable].map { stepsByTarget[$0, default: []].append(steps.count) }
			steps.append((source, place))
		}
		for (index, scope) in scopes.enumerated() {
			for builtScope in scope.propertiesToGenerate.compactMap(\.builtScope) {
				addStep(from: index, to: builtScope, filling: nil)
			}
			let type = scope.instantiable.concreteInstantiable
			for case let .fill(hole, fill) in scope.holeArguments {
				stepByPlace[type, default: [:]][hole.fillCaseKey] = steps.count
				addStep(from: index, to: fill, filling: (type, hole))
			}
		}
	}

	private(set) var steps = [Step]()
	/// The step that fills each place, by the type called and the place's case.
	private(set) var stepByPlace = [TypeDescription: [String: Int]]()
	private var stepsByTarget = [Int: [Int]]()

	/// Adds a step from the scope at `source` to nothing this holds, and returns it. `place` is what a call passes up there.
	mutating func addStep(outOf source: Int, passingUp place: (calledType: TypeDescription, hole: SeamSignature.Hole)?) -> Int {
		steps.append((source, place))
		return steps.count - 1
	}

	/// The steps that fill the places left `nil` because of `refused`, as `PlacesLeftNil.steps(for:stepsInto:source:canStayNil:)`
	/// finds them. `seamRoots` holds the signature of each type called.
	func stepsLeftNil(for refused: [Int], calling seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) -> [(step: Int, refused: Int)] {
		// What SafeDI 2.4.6 wrote at the places of each type called, found once.
		var sitesBeforeByCalledType = [TypeDescription: SeamSignature.SitesBefore]()
		return PlacesLeftNil.steps(for: refused, stepsInto: { stepsByTarget[$0] ?? [] }, source: { steps[$0].source }, canStayNil: { step in
			guard let (calledType, hole) = steps[step].place,
			      let signature = (seamRoots[calledType] ?? nil)?.signature
			else { return false }
			let sites = sitesBeforeByCalledType[calledType] ?? signature.sitesBefore()
			sitesBeforeByCalledType[calledType] = sites
			return sites.canStayNil(hole)
		})
	}
}

/// Whether SafeDI 2.4.6 could build a module at all, as far as the values of the places it fills tell.
///
/// A library type that is opened with a forwarded value can hold a place inside a `@Sendable` function of its own. SafeDI hands
/// that value on to what fills the place. SafeDI 2.4.6 never did: it wrote the name of the value where nothing declares it, so a
/// module with a fill that requires it didn’t compile, and no app relies on a place that stays `nil` beside it (`PlacesLeftNil`).
enum ValuesNeverHandedBefore {
	/// Whether the fill of a place in `scopes` requires such a value.
	/// - Parameter scopes: Each scope once.
	static func areRequired(byFillsIn scopes: [Scope]) -> Bool {
		var fills = [(call: TypeDescription, fill: TypeDescription, labels: Set<String>)]()
		for scope in scopes {
			guard let calledBuilders = scope.seamCall?.calledBuilders else { continue }
			let labelsBySite = SeamSignature.labelsNeverHandedBefore(toPlacesReachedFrom: calledBuilders.builders, enumsByKey: calledBuilders.enumsByKey)
			guard !labelsBySite.isEmpty else { continue }
			for case let .fill(hole, fill) in scope.holeArguments {
				guard let labels = labelsBySite[hole.site] else { continue }
				fills.append((scope.instantiable.concreteInstantiable, fill.instantiable.concreteInstantiable, labels))
			}
		}
		guard !fills.isEmpty else { return false }
		let reads = RequiredReads(of: scopes)
		return Set(fills.flatMap(\.labels)).contains { label in
			let typesRequiring = reads.typesRequiring(label)
			let typesInScope = reads.typesInScope(of: label)
			return fills.contains { $0.labels.contains(label) && typesRequiring.contains($0.fill) && !typesInScope.contains($0.call) }
		}
	}

	/// What the types of a module's scopes read of the scopes around them, each step from a type to one that it builds once for
	/// each label asked about.
	private struct RequiredReads {
		init(of scopes: [Scope]) {
			for scope in scopes {
				let type = scope.instantiable.concreteInstantiable
				for dependency in scope.instantiable.dependencies {
					switch dependency.source {
					case let .received(onlyIfAvailable):
						if !onlyIfAvailable {
							typesReceivingByLabel[dependency.property.label, default: []].append(type)
						}
					case let .aliased(fulfillingProperty, _, onlyIfAvailable):
						if !onlyIfAvailable {
							typesReceivingByLabel[fulfillingProperty.label, default: []].append(type)
						}
					case .instantiated, .forwarded:
						typesDeclaringByLabel[dependency.property.label, default: []].append(type)
					}
				}
				for builtScope in scope.propertiesToGenerate.compactMap(\.builtScope) + scope.fills {
					typesBuilt[type, default: []].append(builtScope.instantiable.concreteInstantiable)
					typesBuilding[builtScope.instantiable.concreteInstantiable, default: []].append(type)
				}
			}
		}

		/// The types whose tree requires a value of `label` from above it.
		func typesRequiring(_ label: String) -> Set<TypeDescription> {
			let typesDeclaring = Set(typesDeclaringByLabel[label, default: []])
			return types(from: typesReceivingByLabel[label, default: []], along: typesBuilding) { !typesDeclaring.contains($0) }
		}

		/// The types that declare `label`, and those beneath them.
		func typesInScope(of label: String) -> Set<TypeDescription> {
			types(from: typesDeclaringByLabel[label, default: []], along: typesBuilt) { _ in true }
		}

		private var typesReceivingByLabel = [String: [TypeDescription]]()
		private var typesDeclaringByLabel = [String: [TypeDescription]]()
		private var typesBuilt = [TypeDescription: [TypeDescription]]()
		private var typesBuilding = [TypeDescription: [TypeDescription]]()

		private func types(from starts: [TypeDescription], along steps: [TypeDescription: [TypeDescription]], through isPassed: (TypeDescription) -> Bool) -> Set<TypeDescription> {
			var found = Set(starts)
			var toVisit = Array(found)
			var visitedSteps = 0
			while let type = toVisit.popLast() {
				let next = steps[type, default: []]
				visitedSteps += next.count
				for type in next where isPassed(type) && found.insert(type).inserted {
					toVisit.append(type)
				}
			}
			GenerationWork.record(visitedSteps, by: .findingPlacesLeftNil)
			return found
		}
	}
}

extension Scope {
	/// The scopes that fill places of the call that this is.
	fileprivate var fills: [Scope] {
		holeArguments.compactMap { argument in
			switch argument {
			case let .fill(_, fill): fill
			case .passUp: nil
			}
		}
	}
}

/// Whether SafeDI 2.4.6 refused a module for a loop of library types, or built it with a place that it silently left `nil`
/// though one module fills it.
///
/// A module can close a loop through places it fills: a room’s place takes a hall, and the hall's place takes the room again.
/// Where the hall receives a label that the room doesn’t, the call that opens the room again hands the hall the builder of the
/// first round. SafeDI 2.4.6 reported that, whether or not the hall requires the value, and also where what reads the label
/// stands beside the loop, such as a porch at another place of the room. SafeDI hands each round its own values now, so the
/// module is built. No app relies on a place that stays `nil` beside such a loop (`PlacesLeftNil`).
///
/// Only what SafeDI 2.4.6 is sure to have refused counts: a label that a step on the way back to a type hands on, or that a type
/// on that way which isn’t a library type declares, where a loop is entered at that type, or a loop within that one is.
///
/// The same goes for a library type that a screen holds and that stands again beneath another place of that screen, below a type
/// that isn’t a library type and declares the label: SafeDI 2.4.6 made the builder once, at the screen
/// (`typeReadsLabelBetweenCallsBefore`).
///
/// Nor did SafeDI 2.4.6 build a module that fills a library type’s place with another library type that passes a place of its own
/// up, where both take a plain builder for the place and SafeDI 2.4.6 made the first type’s level without the second’s: in a
/// `@Sendable` function, where it named a builder that nothing declares, or again round a loop of the first type’s own levels,
/// where it left the builder out of the call (`LevelsMadeWithoutPlaceBefore`). It left it out as well where the way from the
/// place leads back to the first type. Such a module didn’t compile. A first type that only fills a place itself doesn’t count:
/// there SafeDI 2.4.6 gave the second type’s place `nil`, and the module compiled.
///
/// Nor did it compile a module that enters such a loop ahead of the type that carries the place, by way of another type that fills
/// the same one: the later round took the level that the other type had made for one of its own
/// (`levelIsNamedWithoutCarrierBefore`).
///
/// It refused such a loop within the called type’s own tree as well, for a value that the caller hands every round alike, where a
/// type of the loop receives it and the caller’s fill of a `Sendable` place reads it
/// (`Steps.typeReadsLabelOfWayRoundInCalledTree()`). This counts more than what SafeDI 2.4.6 refused: where that type opens the
/// next one of the loop through a `Sendable` builder, SafeDI 2.4.6 built the module and gave the place `nil` without a word. One
/// module fills the place, so it isn’t left `nil` here either: it is filled, or its fill is an error that names the way out.
///
/// Nor did it build a module with a fill inside another one of the same place, where each needs a level of its own: it made one
/// level for both (`Steps.fillTakenForOneAroundBefore()`). SafeDI knows a fill by the place it fills too, and makes no level for the
/// inner one, so a place that needs it can’t be filled.
enum LoopsRefusedBefore {
	/// Whether a tree of `roots` holds such a loop or fills such a place.
	/// - Parameters:
	///   - roots: The types whose own trees the module generates.
	///   - instantiables: The declarations that the module sees.
	///   - seamRoots: The library types that those trees call, with their signatures.
	static func areHeld(byTreesOf roots: [Instantiable], in instantiables: [TypeDescription: Instantiable], calling seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) -> Bool {
		var steps = Steps(from: roots, in: instantiables, calling: seamRoots)
		defer { GenerationWork.record(steps.visitedStepCount, by: .findingLoopsRefusedBefore) }
		guard steps.fillsByType.contains(where: { !$0.isEmpty }) else { return false }
		let loops = steps.loops(without: [])
		let isWithoutPlace = steps.fillWithoutPlaceBefore(loops: loops)
		let isTakenForAnother = !isWithoutPlace && steps.fillTakenForOneAroundBefore()
		return isWithoutPlace || isTakenForAnother || steps.levelIsNamedWithoutCarrierBefore(loops: loops) || steps.typeReadsLabelOfWayRound(loops: loops) || steps.typeReadsLabelBetweenCallsBefore() || steps.typeReadsLabelOfWayRoundInCalledTree()
	}

	/// The types that a module's trees build, with the steps between them. A library type leads only to what fills its places.
	private struct Steps {
		struct Fill {
			let hole: SeamSignature.Hole
			/// The labels that the place hands what fills it on some way.
			let labelsHandedOn: Set<String>
			let target: Int
			/// The library type whose own tree holds the place, where this one passes it up and the module’s trees lead to that one
			/// elsewhere too.
			var typeHoldingPlace: Int?
			/// Whether SafeDI 2.4.6 asked for the place. It never looked at what fills any other.
			let wasAskedForBefore: Bool

			/// Whether the place opens what fills it inside a `@Sendable` function.
			var isInSendableFunction: Bool {
				switch hole.property.propertyType {
				case .sendableInstantiator, .sendableErasedInstantiator: true
				case .constant, .instantiator, .erasedInstantiator, .lazilyInstantiated, .sendableLazilyInstantiated: false
				}
			}
		}

		init(from roots: [Instantiable], in instantiables: [TypeDescription: Instantiable], calling seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) {
			var indexByType = [TypeDescription: Int]()
			func index(of instantiable: Instantiable) -> Int {
				let type = instantiable.concreteInstantiable
				if let index = indexByType[type] {
					return index
				} else {
					indexByType[type] = types.count
					types.append(instantiable)
					return types.count - 1
				}
			}
			func typesBuilt(by instantiable: Instantiable) -> (all: Set<Int>, inSendableFunctions: Set<Int>) {
				var built = Set<Int>()
				var builtInSendableFunctions = Set<Int>()
				for dependency in instantiable.dependencies where dependency.isInstantiated {
					visitedStepCount += 1
					if let builtInstantiable = DependencyTreeGenerator.productionInstantiable(fulfilling: dependency.asInstantiatedType, in: instantiables) {
						let builtType = index(of: builtInstantiable)
						built.insert(builtType)
						switch dependency.property.propertyType {
						case .sendableInstantiator, .sendableErasedInstantiator:
							builtInSendableFunctions.insert(builtType)
						case .constant, .instantiator, .erasedInstantiator, .lazilyInstantiated, .sendableLazilyInstantiated:
							break
						}
					}
				}
				return (built, builtInSendableFunctions)
			}
			for root in roots {
				let built = typesBuilt(by: root)
				typesBuiltByRoots.formUnion(built.all)
				typesOpenedInSendableFunctionsByRoots.formUnion(built.inSendableFunctions)
				if let signature = (seamRoots[root.concreteInstantiable] ?? nil)?.signature {
					signaturesOfRoots.append(signature)
				}
			}
			var type = 0
			while type < types.count {
				let labelsBoundByType = Set(types[type].dependencies.compactMap { dependency in
					switch dependency.source {
					case .instantiated, .aliased, .forwarded: dependency.property.label
					case .received: nil
					}
				})
				labelsBound.append(labelsBoundByType)
				if let signature = (seamRoots[types[type].concreteInstantiable] ?? nil)?.signature {
					// A forwarded value is a parameter too, but each call gives it anew.
					labelsReceivedByLibraryType[type] = signature.parameters.map(\.property.label).filter { !labelsBoundByType.contains($0) }
					signatureByLibraryType[type] = signature
					let plainPlaces = Set(signature.builders.lazy.filter { !$0.enumKey.isSendable && !$0.leadsOnlyThroughFulfillersLevels }.map(\.enumKey.holeType))
					visitedStepCount += signature.builders.count
					let sitesBefore = signature.holes.contains { $0.builtType.isOptional } ? signature.sitesBefore() : nil
					fillsByType.append(signature.holes.compactMap { hole in
						visitedStepCount += 1
						if let fulfiller = DependencyTreeGenerator.fulfillingInstantiable(of: hole, in: instantiables) {
							return Fill(hole: hole, labelsHandedOn: Set(hole.fieldsOfEveryWay.map(\.property.label)), target: index(of: fulfiller), wasAskedForBefore: sitesBefore?.canStayNil(hole) != true)
						} else {
							if plainPlaces.contains(hole.holeType) {
								typesPassingUpPlainPlace.insert(type)
							}
							return nil
						}
					})
					builtByType.append([])
					openedInSendableFunctionsByType.append([])
				} else {
					let built = typesBuilt(by: types[type])
					builtByType.append(built.all)
					openedInSendableFunctionsByType.append(built.inSendableFunctions)
					fillsByType.append([])
				}
				type += 1
			}
			for type in fillsByType.indices {
				visitedStepCount += fillsByType[type].count
				for index in fillsByType[type].indices {
					let holder = indexByType[fillsByType[type][index].hole.scopeSeamType]
					fillsByType[type][index].typeHoldingPlace = holder == type ? nil : holder
				}
			}
			var typesLookedAtBefore = typesBuiltByRoots
			var typesToVisit = Array(typesBuiltByRoots)
			while let type = typesToVisit.popLast() {
				visitedStepCount += builtByType[type].count + fillsByType[type].count
				for builtType in builtByType[type].union(fillsByType[type].filter(\.wasAskedForBefore).map(\.target)) where typesLookedAtBefore.insert(builtType).inserted {
					typesToVisit.append(builtType)
				}
			}
			labelsDeclaredBefore = types.indices.map { type in
				builtByType[type].isEmpty || !typesLookedAtBefore.contains(type) ? [] : labelsBound[type]
			}
			typesNeverLookedAtBefore = Set(types.indices).subtracting(typesLookedAtBefore)
		}

		/// Whether SafeDI 2.4.6 took a fill inside another one for the other. Both fill one place of a library type: the outer one for a
		/// call of that type, the inner one for a type that passes the place up from a call of its own and stands inside a fill of the
		/// first call. SafeDI 2.4.6 made one level for both, so the module didn’t compile where the two need levels of their own: where
		/// the inner type passes the place up through a fill of its own, or where the module’s own library types pass up a place beneath
		/// what fills this one.
		mutating func fillTakenForOneAroundBefore() -> Bool {
			let typesPassingUp = types.indices.filter { type in fillsByType[type].contains { $0.typeHoldingPlace != nil } }
			guard !typesPassingUp.isEmpty else { return false }
			var placesFilledWithPlaceBeneath = Set<SeamSignature.PlaceOfLibraryType>()
			for signature in signaturesOfRoots {
				let placesOfOthers = signature.placesOfOthersBefore()
				visitedStepCount += placesOfOthers.visitedCaseCount
				placesFilledWithPlaceBeneath.formUnion(placesOfOthers.filledWithPlaceBeneath)
			}
			// The library types whose place each type passes up so.
			var typesAroundByType = [Set<Int>](repeating: [], count: types.count)
			for type in typesPassingUp {
				guard let placesOfOthers = signatureByLibraryType[type]?.placesOfOthersBefore() else { continue }
				visitedStepCount += placesOfOthers.visitedCaseCount + fillsByType[type].count
				typesAroundByType[type] = Set(fillsByType[type].compactMap { fill in
					let place = SeamSignature.PlaceOfLibraryType(of: fill.hole)
					let needsLevelOfItsOwn = placesOfOthers.passedUpThroughFills.contains(place)
						|| placesOfOthers.passedUp.contains(place) && placesFilledWithPlaceBeneath.contains(place)
					return needsLevelOfItsOwn ? fill.typeHoldingPlace : nil
				})
			}
			guard typesAroundByType.contains(where: { !$0.isEmpty }) else { return false }
			let targets = types.indices.map { type in
				visitedStepCount += 1 + builtByType[type].count + fillsByType[type].count + typesAroundByType[type].count
				return builtByType[type].union(fillsByType[type].map(\.target))
			}
			// The type leads to the one whose place it passes up, so it stands inside that one where a loop holds both.
			let loops = ScopeGenerator.stronglyConnectedComponents(of: types.indices.map { targets[$0].union(typesAroundByType[$0]) })
			// Where every way to the other type passes this one, no call of the other type stands around it.
			let outside = types.count
			let typesAbove = ImmediateDominators.find(from: outside, successors: targets.map { $0.sorted() } + [typesBuiltByRoots.sorted()], target: \.self)
			let tree = DominatorTree(immediateDominators: typesAbove, root: outside)
			return typesAroundByType.enumerated().contains { type, typesAround in
				typesAround.contains { loops[$0] == loops[type] && typesAbove[$0] != ImmediateDominators.unreached && !tree.dominates(type, $0) }
			}
		}

		/// Whether a library type that passes a plain place up fills a place whose level SafeDI 2.4.6 made without that one.
		/// - Parameter loops: The loop of each type.
		mutating func fillWithoutPlaceBefore(loops: [Int]) -> Bool {
			// The types that SafeDI 2.4.6 built at places it asked for: none beneath a library type that fills a place.
			var typesBuiltBefore = typesBuiltByRoots
			var typesOpenedInSendableFunctions = typesOpenedInSendableFunctionsByRoots
			// Those that a type which isn’t a library type builds itself.
			var typesBuiltThemselves = typesBuiltByRoots
			var typesToVisit = Array(typesBuiltByRoots)
			while let type = typesToVisit.popLast() {
				typesOpenedInSendableFunctions.formUnion(openedInSendableFunctionsByType[type])
				let libraryTypesHeld = fillsByType[type].compactMap(\.typeHoldingPlace)
				typesBuiltThemselves.formUnion(builtByType[type].union(libraryTypesHeld))
				visitedStepCount += builtByType[type].count + fillsByType[type].count
				for builtType in builtByType[type].union(libraryTypesHeld).union(fillsByType[type].map(\.target).filter { signatureByLibraryType[$0] == nil }) where typesBuiltBefore.insert(builtType).inserted {
					typesToVisit.append(builtType)
				}
			}
			var isWithoutPlace = false
			for type in typesBuiltBefore {
				let holeTypes = fillsByType[type].filter { typesPassingUpPlainPlace.contains($0.target) }.map(\.hole.holeType)
				guard !holeTypes.isEmpty, let signature = signatureByLibraryType[type] else { continue }
				let levels = LevelsMadeWithoutPlaceBefore(of: signature, isOpenedInSendableFunction: typesOpenedInSendableFunctions.contains(type), isOpenedAgain: typesBuiltThemselves.contains(type) && fillsByType[type].contains { loops[$0.target] == loops[type] })
				visitedStepCount += levels.visitedStepCount
				isWithoutPlace = isWithoutPlace || holeTypes.contains(where: levels.holeTypes.contains)
			}
			return isWithoutPlace
		}

		/// Whether SafeDI 2.4.6 named a level of its own for one that a library type’s level carries, which no module compiled.
		///
		/// A library type that fills another one’s place, beneath which stands a place of its own caller’s, takes the level of the
		/// type that fills it inside a level of the other library type. Where a call that stands around this one had made the inner
		/// level already, for the same place on another way there, SafeDI 2.4.6 took it as it was, without the level around it.
		///
		/// Only what it is sure to have written counts: the library type opens itself again through the place, some way from the roots
		/// meets another library type with that inner level first, and no other one makes the level that carries it.
		mutating func levelIsNamedWithoutCarrierBefore(loops: [Int]) -> Bool {
			struct Carried {
				let type: Int
				let carrier: SeamSignature.ScopeEnum.Key
				let level: SeamSignature.ScopeEnum.Key
			}
			var carried = [Carried]()
			var typesByLevel = [SeamSignature.ScopeEnum.Key: Set<Int>]()
			var targetsByType = builtByType
			func visitLevels(ofType type: Int) {
				let fills = fillsByType[type]
				guard !fills.isEmpty, let signature = signatureByLibraryType[type] else { return }
				let targetByHoleType = Dictionary(fills.map { ($0.hole.holeType, $0.target) }, uniquingKeysWith: { first, _ in first })
				let levels = signature.levelsLedToBefore()
				visitedStepCount += fills.count + levels.reduce(0) { $0 + 1 + $1.levels.count }
				let levelsByKey = Dictionary(levels.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
				var levelsMade = Set<SeamSignature.ScopeEnum.Key>()
				var levelsToVisit = signature.builders.filter { !$0.leadsOnlyThroughFulfillersLevels }.map(\.enumKey)
				while let key = levelsToVisit.popLast() {
					guard let target = targetByHoleType[key.holeType], levelsMade.insert(key).inserted, let level = levelsByKey[key] else { continue }
					targetsByType[type].insert(target)
					typesByLevel[key, default: []].insert(type)
					levelsToVisit += level.levels
					if loops[target] == loops[type] {
						carried += level.carriedLevels.map { Carried(type: type, carrier: key, level: $0) }
					}
				}
			}
			// Only a type that opens itself again carries a level, so where none of those does, the others aren’t looked at: a chain of
			// libraries around no such loop costs nothing here, though each lists the levels of those beneath it.
			let isOpenedAgain = fillsByType.indices.map { type in fillsByType[type].contains { loops[$0.target] == loops[type] } }
			for type in fillsByType.indices where isOpenedAgain[type] {
				visitLevels(ofType: type)
			}
			guard !carried.isEmpty else { return false }
			for type in fillsByType.indices where !isOpenedAgain[type] {
				visitLevels(ofType: type)
			}
			let candidates = carried.filter { typesByLevel[$0.carrier]?.count == 1 && typesByLevel[$0.level, default: []].count > 1 }
			guard !candidates.isEmpty else { return false }
			let root = types.count
			visitedStepCount += targetsByType.reduce(root) { $0 + $1.count }
			let typesAbove = ImmediateDominators.find(from: root, successors: targetsByType.map { $0.sorted() } + [typesBuiltByRoots.sorted()], target: \.self)
			let tree = DominatorTree(immediateDominators: typesAbove, root: root)
			// What the types that make a level span in the tree: a type stands above all of them where it spans as much.
			let spanByLevel = Dictionary(Set(candidates.map(\.level)).map { level in
				let intervals = typesByLevel[level, default: []].map(tree.interval(of:)).filter { $0.enter >= 0 }
				visitedStepCount += intervals.count
				return (level, (enter: intervals.map(\.enter).min() ?? -1, leave: intervals.map(\.leave).max() ?? -1))
			}, uniquingKeysWith: { first, _ in first })
			return candidates.contains { candidate in
				let interval = tree.interval(of: candidate.type)
				let span = spanByLevel[candidate.level] ?? interval
				return interval.enter >= 0 && (span.enter < interval.enter || span.leave > interval.leave)
			}
		}

		/// Whether what fills a place of a library type that a loop is entered at reads a label that a step on the loop’s way back to
		/// that type hands on, or a type there that isn’t a library type declares, and the place doesn’t hand on. SafeDI 2.4.6 made the
		/// builder of the place once, before the way round, and reported the label as one declared on the path to the call that opens the
		/// library type again. It never did for a library type’s step in a `@Sendable` function.
		///
		/// A loop within the loop counts as well: one that is left without the types that the outer loop is entered at, or without
		/// those that every way into it by one step passes.
		///
		/// Each type asked takes a walk of its loop, so only those are asked that lack a label of their part of it, and the first that
		/// reads one ends the search. In a loop with no other one within it, that is the first type asked, however many it’s entered at.
		mutating func typeReadsLabelOfWayRound(loops: [Int]) -> Bool {
			let labelsLackedByType = labelsLackedAtPlaces(loops: loops)
			guard let whole = loopsToAsk(leavingOut: [], labelsLackedByType: labelsLackedByType), !whole.typesMetFirst.isEmpty else { return false }
			guard !typeReadsLabelOfLastStep(in: whole, labelsLackedByType: labelsLackedByType) else { return true }
			let withoutTypesMetFirst = loopsToAsk(leavingOut: whole.typesMetFirst, labelsLackedByType: labelsLackedByType)
			guard withoutTypesMetFirst.map({ typeReadsLabelOfWayRound(in: $0, labelsLackedByType: labelsLackedByType) }) != true else { return true }
			// The first type asked settles most loops.
			guard !typeReadsLabelOfEarlierStep(in: whole, labelsLackedByType: labelsLackedByType) else { return true }
			// Any other type of the loop, once for each step that a way from outside the loop comes to it by, without the types that
			// every such way passes. One that the whole loop is entered at has been asked, at all places but those that another type
			// passes up.
			let typesAskedWhole = whole.typesMetFirst.subtracting(whole.holeTypesPassedUp.keys)
			let typesToAskAgain = whole.typesToAsk.subtracting(typesAskedWhole).intersection(typesWithWayRoundBeneathTypesAbove(in: whole))
			var waysInByLoop = [Int: [WayIn]]()
			for type in typesToAskAgain.sorted() {
				let waysRound = waysRound(backTo: type, in: whole, labelsLackedByType: labelsLackedByType)
				if !waysRound.labelsHandedOn.isEmpty {
					waysInByLoop[loops[type], default: []] += waysIn(to: type, in: whole, notPassing: waysRound.typesOnEveryWay)
				}
			}
			// One of each loop at a time.
			return (0..<(waysInByLoop.values.map(\.count).max() ?? 0)).contains { turn in
				let typesLeftOut = waysInByLoop.values.reduce(into: Set<Int>()) { typesLeftOut, waysIn in
					if turn < waysIn.count {
						typesLeftOut.formUnion(waysIn[turn].typesOnEveryWay)
					}
				}
				return loopsToAsk(leavingOut: typesLeftOut, labelsLackedByType: labelsLackedByType).map { typeReadsLabelOfWayRound(in: $0, labelsLackedByType: labelsLackedByType) } == true
			}
		}

		/// Whether what fills a `Sendable` place of a library type reads a label that another library type receives, where the called
		/// type’s own tree opens that type and comes back to the called type through a place of it. The level that the way round reads
		/// takes no value, so the caller’s builder is handed on as it is. SafeDI 2.4.6 reported the label as one that the called
		/// type’s tree builds where it comes back to itself, or, where the receiving type opens the next one through a `Sendable`
		/// builder, left the place `nil` without a word. SafeDI knows that the value comes from above the loop (`SeamSiteWalk`),
		/// so the place is filled, or its fill is an error.
		mutating func typeReadsLabelOfWayRoundInCalledTree() -> Bool {
			var labelsByType = [Int: Set<String>]()
			var holeTypesByType = [Int: Set<SeamSignature.HoleType>]()
			for (type, fills) in fillsByType.enumerated() {
				let holeTypes = Set(fills.lazy.filter(\.isInSendableFunction).map(\.hole.holeType))
				guard !holeTypes.isEmpty, let signature = signatureByLibraryType[type] else { continue }
				visitedStepCount += signature.scopeEnums.reduce(signature.parameters.count) { $0 + 1 + $1.cases.count }
				let indexByKey = Dictionary(signature.scopeEnums.enumerated().map { ($1.key, $0) }, uniquingKeysWith: { first, _ in first })
				let fillCases = signature.scopeEnums.map { scopeEnum in
					scopeEnum.cases.compactMap { enumCase -> (typeFilled: TypeDescription, target: Int)? in
						guard case let .fill(filledKey, _, innerKey, _, _) = enumCase.kind, enumCase.values == nil else { return nil }
						return indexByKey[innerKey].map { (filledKey.seamType, $0) }
					}
				}
				let loops = ScopeGenerator.stronglyConnectedComponents(of: fillCases.map { Set($0.map(\.target)) })
				let ownLevels = holeTypes.compactMap { indexByKey[SeamSignature.ScopeEnum.Key(seamType: signature.seamType, holeType: $0, isSendable: true, describedType: nil)] }
				let loopsOfOwnLevels = Set(ownLevels.map { loops[$0] })
				let typesOnWaysRound = Set(fillCases.enumerated().flatMap { level, cases in
					cases.lazy.filter { loops[level] == loops[$0.target] && loopsOfOwnLevels.contains(loops[level]) }.map(\.typeFilled)
				})
				guard !typesOnWaysRound.isEmpty else { continue }
				labelsByType[type] = Set(signature.parameters.lazy.filter { $0.receivers.contains { typesOnWaysRound.contains($0.declaringType) } }.map(\.property.label))
				holeTypesByType[type] = holeTypes
			}
			return placesLackLabelRead(of: labelsByType, atOnly: holeTypesByType, endingAt: [])
		}

		/// Whether what fills a place of a library type reads a label that a type above that one declares, where a library type further
		/// up passes the place up from a call of its own. SafeDI 2.4.6 handed every call in what fills the other places of that one the
		/// builder that it made for the first, and reported the label as one declared on the path between the two.
		///
		/// Only what lies between two such calls is looked at.
		mutating func typeReadsLabelBetweenCallsBefore() -> Bool {
			var typesPassingUpByHolder = [Int: Set<Int>]()
			for (type, fills) in fillsByType.enumerated() where !typesNeverLookedAtBefore.contains(type) {
				visitedStepCount += fills.count
				for typeHoldingPlace in fills.compactMap(\.typeHoldingPlace) {
					typesPassingUpByHolder[typeHoldingPlace, default: []].insert(type)
				}
			}
			guard !typesPassingUpByHolder.isEmpty else { return false }
			let labelsLackedByType = labelsLackedAtPlaces(of: labelsDeclaredBefore.reduce(into: []) { $0.formUnion($1) })
			var stepsInto = [[(type: Int, typeHoldingPlace: Int?)]](repeating: [], count: types.count)
			for type in types.indices {
				visitedStepCount += builtByType[type].count + fillsByType[type].count
				for builtType in builtByType[type] {
					stepsInto[builtType].append((type, nil))
				}
				for fill in fillsByType[type] {
					stepsInto[fill.target].append((type, fill.typeHoldingPlace))
				}
			}
			// Library types whose places the same types pass up share a walk.
			let holdersByTypesPassingUp = Dictionary(grouping: typesPassingUpByHolder.keys.sorted(), by: { typesPassingUpByHolder[$0, default: []] })
			return holdersByTypesPassingUp.values.sorted { $0[0] < $1[0] }.contains { holders in
				let typesPassingUp = typesPassingUpByHolder[holders[0], default: []]
				// Up from each library type to the types that declare a label it lacks, and on from those to one that passes its place up. Only
				// a call of the library type itself doesn’t count there, so two library types tell of any others that come the same way.
				var holdersByLabelByType = [Int: [String: Set<Int>]]()
				var holdersBeneathDeclarationByType = [Int: Set<Int>]()
				var typesToVisit: [(type: Int, holder: Int, labels: Set<String>?)] = holders.map { ($0, $0, labelsLackedByType[$0]) }
				func isNew(_ holder: Int, in holders: inout Set<Int>) -> Bool {
					holders.count < 2 && holders.insert(holder).inserted
				}
				while let (type, holder, labels) = typesToVisit.popLast() {
					for step in stepsInto[type] {
						visitedStepCount += 1 + (labels?.count ?? 0)
						if typesPassingUp.contains(step.type) {
							if labels == nil, step.typeHoldingPlace != holder {
								return true
							}
						} else if let labels {
							let labelsToVisit = labels.filter { isNew(holder, in: &holdersByLabelByType[step.type, default: [:]][$0, default: []]) }
							let labelsAbove = labelsToVisit.subtracting(labelsBound[step.type])
							if !labelsAbove.isEmpty {
								typesToVisit.append((step.type, holder, labelsAbove))
							}
							if !labelsToVisit.isDisjoint(with: labelsDeclaredBefore[step.type]), isNew(holder, in: &holdersBeneathDeclarationByType[step.type, default: []]) {
								typesToVisit.append((step.type, holder, nil))
							}
						} else if isNew(holder, in: &holdersBeneathDeclarationByType[step.type, default: []]) {
							typesToVisit.append((step.type, holder, nil))
						}
					}
				}
				return false
			}
		}

		/// The ways from outside a loop to one of its types that come by the same last step.
		private struct WayIn {
			let types: [Int]
			/// The last type that every way to each of `types` passes, by the place in it, or the count of `types` for none.
			let typeBefore: [Int]
			/// The place of the type that the last step leads from.
			let source: Int

			var typesOnEveryWay: [Int] {
				var typesOnEveryWay = [Int]()
				var type = source
				while type != types.count {
					typesOnEveryWay.append(types[type])
					type = typeBefore[type]
				}
				return typesOnEveryWay
			}
		}

		/// The ways from outside its loop to `type` that pass none of the types given, for each of their last steps.
		private mutating func waysIn(to type: Int, in loopsToAsk: LoopsToAsk, notPassing typesNotPassed: Set<Int>) -> [WayIn] {
			let types = loopsToAsk.typesByLoop[loopsToAsk.loops[type], default: []].filter { !typesNotPassed.contains($0) }
			let nodeByType = Dictionary(types.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
			var sources = [Int]()
			let targets = types.enumerated().map { node, source in
				visitedStepCount += 1 + builtByType[source].count + fillsByType[source].count
				let targets = builtByType[source].union(fillsByType[source].map(\.target))
				if targets.contains(type) {
					sources.append(node)
				}
				// No way comes to the type twice.
				return source == type ? [] : targets.compactMap { nodeByType[$0] }.sorted()
			} + [types.indices.filter { loopsToAsk.typesEntered.contains(types[$0]) }]
			let typeBefore = ImmediateDominators.find(from: types.count, successors: targets, target: \.self)
			return sources.filter { types[$0] != type && typeBefore[$0] != ImmediateDominators.unreached }.map { WayIn(types: types, typeBefore: typeBefore, source: $0) }
		}

		/// The types that a way leads round to without one of the types that every way from outside the loop to them passes. Those stand
		/// above the type, and a way passes a type once.
		private mutating func typesWithWayRoundBeneathTypesAbove(in loopsToAsk: LoopsToAsk) -> Set<Int> {
			let loops = loopsToAsk.loops
			let outside = types.count
			let targets = types.indices.map { type in
				visitedStepCount += 1 + builtByType[type].count + fillsByType[type].count
				return builtByType[type].union(fillsByType[type].map(\.target)).filter { loops[$0] == loops[type] }.sorted()
			} + [loopsToAsk.typesEntered.sorted()]
			let typesAbove = ImmediateDominators.find(from: outside, successors: targets, target: \.self)
			let tree = DominatorTree(immediateDominators: typesAbove, root: outside)
			var typesBeneath = [[Int]](repeating: [], count: targets.count)
			for type in types.indices.filter({ typesAbove[$0] != ImmediateDominators.unreached }).sorted(by: { tree.interval(of: $0).enter < tree.interval(of: $1).enter }) {
				typesBeneath[typesAbove[type]].append(type)
			}
			// Each step to a type leads there from beneath a type that stands beside it, or from beneath the type itself.
			var typesWithWayRound = Set<Int>()
			var typesLedToBeside = [Set<Int>](repeating: [], count: types.count)
			for source in types.indices where typesAbove[source] != ImmediateDominators.unreached {
				for target in targets[source] where typesAbove[target] != source {
					let typesBeside = typesBeneath[typesAbove[target]]
					// The last of them that the walk of the tree enters before the source, or the source.
					var index = 0
					var end = typesBeside.count
					while index + 1 < end {
						let middle = (index + end) / 2
						if tree.interval(of: typesBeside[middle]).enter > tree.interval(of: source).enter {
							end = middle
						} else {
							index = middle
						}
					}
					let typeBeside = typesBeside[index]
					if typeBeside == target {
						typesWithWayRound.insert(target)
					} else {
						typesLedToBeside[typeBeside].insert(target)
					}
				}
			}
			let loopsBeside = ScopeGenerator.stronglyConnectedComponents(of: typesLedToBeside)
			for (type, typesLedTo) in typesLedToBeside.enumerated() {
				typesWithWayRound.formUnion(typesLedTo.filter { loopsBeside[$0] == loopsBeside[type] })
			}
			return typesWithWayRound
		}

		/// The loops of a module that are left without some types, each of which stands above such a loop.
		private struct LoopsToAsk {
			let typesLeftOut: Set<Int>
			let loops: [Int]
			let typesByLoop: [Int: [Int]]
			/// The types with a place that lacks a label which a step of the loop hands on.
			let typesToAsk: Set<Int>
			/// Every type that a way from outside its loop meets first.
			let typesEntered: Set<Int>
			/// The library types of those with a place that leads on round the loop.
			let typesMetFirst: Set<Int>
			let holeTypesPassedUp: [Int: Set<SeamSignature.HoleType>]
		}

		/// The loops that are left without the types given, or `nil` where no type of them is to be asked.
		private mutating func loopsToAsk(leavingOut typesLeftOut: Set<Int>, labelsLackedByType: [Set<String>]) -> LoopsToAsk? {
			let loops = loops(without: typesLeftOut)
			let typesToAsk = Set(typesLackingLabelOfLoop(loops: loops, labelsLackedByType: labelsLackedByType))
			guard !typesToAsk.isEmpty else { return nil }
			let (typesEntered, typesMetFirst, holeTypesPassedUp) = typesMetFirst(byLoops: loops)
			return LoopsToAsk(typesLeftOut: typesLeftOut, loops: loops, typesByLoop: Dictionary(grouping: types.indices) { loops[$0] }, typesToAsk: typesToAsk, typesEntered: typesEntered, typesMetFirst: typesMetFirst, holeTypesPassedUp: holeTypesPassedUp)
		}

		/// The labels handed on by some step of a loop that a place of each type lacks and what fills it reads.
		private mutating func labelsLackedAtPlaces(loops: [Int]) -> [Set<String>] {
			var labelsHandedOnInLoops = Set<String>()
			for type in types.indices {
				visitedStepCount += builtByType[type].count + fillsByType[type].count
				if builtByType[type].contains(where: { loops[$0] == loops[type] }) {
					labelsHandedOnInLoops.formUnion(labelsDeclaredBefore[type])
				}
				for fill in fillsByType[type] where !fill.isInSendableFunction && loops[fill.target] == loops[type] {
					labelsHandedOnInLoops.formUnion(fill.labelsHandedOn)
				}
			}
			return labelsLackedAtPlaces(of: labelsHandedOnInLoops)
		}

		/// The labels of those given that a place of each type lacks and what fills it reads.
		private mutating func labelsLackedAtPlaces(of labels: Set<String>) -> [Set<String>] {
			var typesBuilding = [[Int]](repeating: [], count: types.count)
			var fillsByTarget = [[(type: Int, fill: Fill)]](repeating: [], count: types.count)
			for type in types.indices {
				visitedStepCount += builtByType[type].count + fillsByType[type].count
				for builtType in builtByType[type] {
					typesBuilding[builtType].append(type)
				}
				for fill in fillsByType[type] {
					fillsByTarget[fill.target].append((type, fill))
				}
			}
			// The labels that the tree of each type reads from above it, each followed up to the types that bind it or hand it on.
			var labelsReadByType = types.indices.map { Set(labelsReceived(by: $0)).intersection(labels) }
			var labelsLackedByType = [Set<String>](repeating: [], count: types.count)
			var labelsToVisit = labelsReadByType.enumerated().flatMap { type, labels in labels.map { (type: type, label: $0) } }
			while let (type, label) = labelsToVisit.popLast() {
				visitedStepCount += 1 + typesBuilding[type].count + fillsByTarget[type].count
				var typesReading = typesBuilding[type]
				for (typeWithPlace, fill) in fillsByTarget[type] where !fill.labelsHandedOn.contains(label) {
					typesReading.append(typeWithPlace)
					if fill.hole.property.label != label {
						labelsLackedByType[typeWithPlace].insert(label)
					}
				}
				for typeReading in typesReading where !labelsBound[typeReading].contains(label) && labelsReadByType[typeReading].insert(label).inserted {
					labelsToVisit.append((typeReading, label))
				}
			}
			return labelsLackedByType
		}

		/// The types of loops with a place that lacks a label which another type’s step hands on in a part of the loop that holds both.
		/// No other type’s way round needs a look: a way passes a type once, so it never leaves a part that hangs on the rest of the
		/// loop by one type. Nor does a type that fulfills its own place, since its own module fills that one.
		private mutating func typesLackingLabelOfLoop(loops: [Int], labelsLackedByType: [Set<String>]) -> [Int] {
			/// What hands a label on in a part of a loop.
			enum Source: Equatable {
				case stepsOfOneType(Int)
				case stepsOfManyTypes
			}
			let parts = LoopParts(alongSteps: types.indices.map { type in
				visitedStepCount += 1 + builtByType[type].count + fillsByType[type].count
				return builtByType[type].union(fillsByType[type].map(\.target)).filter { loops[$0] == loops[type] }
			})
			visitedStepCount += parts.visitedStepCount
			var sourceByLabelByPart = [Int: [String: Source]]()
			var partsByType = [Set<Int>](repeating: [], count: types.count)
			let labelsLacked = labelsLackedByType.reduce(into: Set<String>()) { $0.formUnion($1) }
			for type in builtByType.indices {
				let partsOfSteps = Set(builtByType[type].filter { loops[$0] == loops[type] }.map { parts.part(ofStepFrom: type, to: $0) })
				guard !partsOfSteps.isEmpty else { continue }
				let labels = labelsDeclaredBefore[type].intersection(labelsLacked)
				visitedStepCount += partsOfSteps.count * labels.count
				for part in partsOfSteps {
					for label in labels {
						// It has no place of its own, so any place that lacks the label is another type’s.
						sourceByLabelByPart[part, default: [:]][label] = .stepsOfManyTypes
					}
				}
			}
			for (type, fills) in fillsByType.enumerated() {
				for fill in fills where loops[fill.target] == loops[type] {
					let part = parts.part(ofStepFrom: type, to: fill.target)
					partsByType[type].insert(part)
					partsByType[fill.target].insert(part)
					guard !fill.isInSendableFunction else { continue }
					for label in fill.labelsHandedOn {
						let source = sourceByLabelByPart[part]?[label] ?? .stepsOfOneType(type)
						sourceByLabelByPart[part, default: [:]][label] = source == .stepsOfOneType(type) ? source : .stepsOfManyTypes
					}
				}
			}
			return types.indices.filter { type in
				labelsLackedByType[type].contains { label in
					partsByType[type].contains { part in sourceByLabelByPart[part]?[label].map { $0 != .stepsOfOneType(type) } == true }
				}
			}
		}

		/// One of the types given of each loop at a time, until each has had its turn.
		private func typesByTurns(of types: Set<Int>, loops: [Int]) -> [[Int]] {
			let typesByLoop = Dictionary(grouping: types.sorted()) { loops[$0] }.values
			return (0..<(typesByLoop.map(\.count).max() ?? 0)).map { index in
				typesByLoop.compactMap { $0.count > index ? $0[index] : nil }
			}
		}

		/// The same for loops that are left without some types.
		private mutating func typeReadsLabelOfWayRound(in loopsToAsk: LoopsToAsk, labelsLackedByType: [Set<String>]) -> Bool {
			typeReadsLabelOfLastStep(in: loopsToAsk, labelsLackedByType: labelsLackedByType) || typeReadsLabelOfEarlierStep(in: loopsToAsk, labelsLackedByType: labelsLackedByType)
		}

		/// The same for the labels that the last step of a way round hands each type a loop is entered at.
		private mutating func typeReadsLabelOfLastStep(in loopsToAsk: LoopsToAsk, labelsLackedByType: [Set<String>]) -> Bool {
			let loops = loopsToAsk.loops
			var labelsByType = [Int: Set<String>]()
			for (type, fills) in fillsByType.enumerated() {
				visitedStepCount += fills.count
				for fill in fills where !fill.isInSendableFunction && loopsToAsk.typesMetFirst.contains(fill.target) && loops[fill.target] == loops[type] {
					labelsByType[fill.target, default: []].formUnion(fill.labelsHandedOn)
				}
			}
			// What a type that isn’t a library type declares, SafeDI 2.4.6 reported in a `@Sendable` function too.
			for (type, builtTypes) in builtByType.enumerated() {
				visitedStepCount += builtTypes.count
				for builtType in builtTypes where loopsToAsk.typesMetFirst.contains(builtType) && loops[builtType] == loops[type] {
					let labels = labelsDeclaredBefore[type].intersection(labelsLackedByType[builtType])
					visitedStepCount += labels.count
					labelsByType[builtType, default: []].formUnion(labels)
				}
			}
			// A way round ends where it meets a type that stands above it.
			return placesLackLabelRead(of: labelsByType, atOnly: loopsToAsk.holeTypesPassedUp, endingAt: loopsToAsk.typesLeftOut)
		}

		/// The same for the labels that the steps before the last one hand on, one type of each loop at a time.
		private mutating func typeReadsLabelOfEarlierStep(in loopsToAsk: LoopsToAsk, labelsLackedByType: [Set<String>]) -> Bool {
			typesByTurns(of: loopsToAsk.typesMetFirst.intersection(loopsToAsk.typesToAsk), loops: loopsToAsk.loops).contains { types in
				var labelsByType = [Int: Set<String>]()
				for type in types {
					let labels = waysRound(backTo: type, in: loopsToAsk, labelsLackedByType: labelsLackedByType).labelsHandedOn
					labelsByType[type] = labels.isEmpty ? nil : labels
				}
				return !labelsByType.isEmpty && placesLackLabelRead(of: labelsByType, atOnly: loopsToAsk.holeTypesPassedUp, endingAt: loopsToAsk.typesLeftOut)
			}
		}

		/// The labels that a place of the type lacks and a step hands on somewhere on a way round to it, but for the type’s own steps to
		/// others, with the types that every way round passes. A step in a `@Sendable` function doesn’t count. A way passes a type once.
		/// What a type on the way that isn’t a library type declares counts as handed on by each of its steps, `@Sendable` or not.
		private mutating func waysRound(backTo typeAsked: Int, in loopsToAsk: LoopsToAsk, labelsLackedByType: [Set<String>]) -> (labelsHandedOn: Set<String>, typesOnEveryWay: Set<Int>) {
			let types = loopsToAsk.typesByLoop[loopsToAsk.loops[typeAsked], default: []]
			let nodeByType = Dictionary(types.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
			var stepsToAsk = [(source: Int, target: Int, labels: Set<String>)]()
			let targets = types.enumerated().map { node, type in
				visitedStepCount += 1 + builtByType[type].count + fillsByType[type].count
				for fill in fillsByType[type] where !fill.isInSendableFunction && (type != typeAsked || fill.target == typeAsked) {
					let labels = fill.labelsHandedOn.intersection(labelsLackedByType[typeAsked])
					if !labels.isEmpty, let target = nodeByType[fill.target] {
						stepsToAsk.append((node, target, labels))
					}
				}
				let labelsDeclared = labelsDeclaredBefore[type].intersection(labelsLackedByType[typeAsked])
				if !labelsDeclared.isEmpty {
					stepsToAsk += builtByType[type].compactMap { nodeByType[$0] }.sorted().map { (node, $0, labelsDeclared) }
				}
				return builtByType[type].union(fillsByType[type].map(\.target)).compactMap { nodeByType[$0] }.sorted()
			}
			guard !stepsToAsk.isEmpty, let start = nodeByType[typeAsked] else { return ([], []) }
			let waysRound = WaysRound(from: start, along: targets)
			visitedStepCount += waysRound.stepCount + stepsToAsk.count
			let areTaken = waysRound.take(stepsToAsk.map { ($0.source, $0.target) })
			return (
				zip(stepsToAsk, areTaken).reduce(into: []) { labels, step in
					if step.1 {
						labels.formUnion(step.0.labels)
					}
				},
				Set(waysRound.typesOnEveryWay.map { types[$0] }),
			)
		}

		/// The loop of each type, where nothing leads to or from the types given.
		mutating func loops(without typesLeftOut: Set<Int>) -> [Int] {
			ScopeGenerator.stronglyConnectedComponents(of: types.indices.map { type in
				visitedStepCount += 1 + builtByType[type].count + fillsByType[type].count
				return typesLeftOut.contains(type) ? [] : builtByType[type].union(fillsByType[type].map(\.target)).subtracting(typesLeftOut)
			})
		}

		/// The types that a way from outside their loop meets first, and the library types of those with a place that leads on round the
		/// loop, with the places of those that every such way meets in the tree of a library type that passes them up: that one fills the
		/// others itself. A library type of the loop that passes up the same place as one outside it opens the type that holds the
		/// place again, so its place counts too.
		private mutating func typesMetFirst(byLoops loops: [Int]) -> (all: Set<Int>, libraryTypes: Set<Int>, holeTypesPassedUp: [Int: Set<SeamSignature.HoleType>]) {
			var typesToVisit = Array(typesBuiltByRoots)
			var holeTypesPassedUp = [Int: Set<SeamSignature.HoleType>]()
			var placesFilledFromOutside = [Int: Set<SeamSignature.PlaceOfLibraryType>]()
			for type in types.indices {
				visitedStepCount += builtByType[type].count + fillsByType[type].count
				typesToVisit += builtByType[type].filter { loops[$0] != loops[type] }
				for fill in fillsByType[type] where loops[fill.target] != loops[type] {
					placesFilledFromOutside[loops[fill.target], default: []].insert(SeamSignature.PlaceOfLibraryType(of: fill.hole))
					if let typeHoldingPlace = fill.typeHoldingPlace, loops[typeHoldingPlace] == loops[fill.target] {
						holeTypesPassedUp[typeHoldingPlace, default: []].insert(fill.hole.holeType)
					} else {
						typesToVisit.append(fill.target)
					}
				}
			}
			for type in types.indices {
				guard let places = placesFilledFromOutside[loops[type]] else { continue }
				visitedStepCount += fillsByType[type].count
				for fill in fillsByType[type] where loops[fill.target] == loops[type] && places.contains(SeamSignature.PlaceOfLibraryType(of: fill.hole)) {
					holeTypesPassedUp[type, default: []].insert(fill.hole.holeType)
				}
			}
			var typesMetFirst = Set(typesToVisit)
			// A type that isn’t a library type leads on to those that it builds.
			while let type = typesToVisit.popLast() {
				for builtType in builtByType[type] where typesMetFirst.insert(builtType).inserted {
					typesToVisit.append(builtType)
				}
			}
			holeTypesPassedUp = holeTypesPassedUp.filter { !typesMetFirst.contains($0.key) }
			typesMetFirst.formUnion(holeTypesPassedUp.keys)
			return (typesMetFirst, typesMetFirst.filter { type in fillsByType[type].contains { loops[$0.target] == loops[type] } }, holeTypesPassedUp)
		}

		/// Whether what fills the places of library types reads one of the labels given for the type that its place doesn’t hand on.
		/// - Parameters:
		///   - labelsByType: The labels asked about, by the library type.
		///   - holeTypesByType: The places asked about, by the library type, or all of them for one without an entry.
		///   - lastTypes: The types whose own trees aren’t followed.
		private mutating func placesLackLabelRead(of labelsByType: [Int: Set<String>], atOnly holeTypesByType: [Int: Set<SeamSignature.HoleType>], endingAt lastTypes: Set<Int>) -> Bool {
			var typesToVisit = [(type: Int, labels: Set<String>)]()
			for (type, labels) in labelsByType {
				for fill in fillsByType[type] where holeTypesByType[type]?.contains(fill.hole.holeType) != false {
					typesToVisit.append((fill.target, labels.subtracting(fill.labelsHandedOn).subtracting([fill.hole.property.label])))
				}
			}
			// A type is asked once for each label, whichever loops hand the label on.
			var labelsVisitedByType = [Int: Set<String>]()
			var isRead = false
			while let (type, labels) = typesToVisit.popLast() {
				let labelsToVisit = labels.subtracting(labelsVisitedByType[type] ?? [])
				guard !labelsToVisit.isEmpty else { continue }
				labelsVisitedByType[type, default: []].formUnion(labelsToVisit)
				visitedStepCount += labelsToVisit.count * (1 + builtByType[type].count + fillsByType[type].count)
				isRead = isRead || labelsReceived(by: type).contains(where: labelsToVisit.contains)
				guard !lastTypes.contains(type) else { continue }
				let labelsBeneath = labelsToVisit.subtracting(labelsBound[type])
				for builtType in builtByType[type] {
					typesToVisit.append((builtType, labelsBeneath))
				}
				for fill in fillsByType[type] {
					typesToVisit.append((fill.target, labelsBeneath.subtracting(fill.labelsHandedOn)))
				}
			}
			return isRead
		}

		private func labelsReceived(by type: Int) -> [String] {
			labelsReceivedByLibraryType[type] ?? types[type].dependencies.compactMap { dependency in
				switch dependency.source {
				case .received: dependency.property.label
				case let .aliased(fulfillingProperty, _, _): fulfillingProperty.label
				case .instantiated, .forwarded: nil
				}
			}
		}

		private var types = [Instantiable]()
		/// The labels that each type binds for what it builds.
		private var labelsBound = [Set<String>]()
		/// Those that a type declares for what it builds where it isn’t a library type and SafeDI 2.4.6 looked at it.
		private var labelsDeclaredBefore = [Set<String>]()
		/// The types that stand only beneath places that SafeDI 2.4.6 never asked for.
		private var typesNeverLookedAtBefore = Set<Int>()
		/// What the types without a signature build themselves, by the type.
		private var builtByType = [Set<Int>]()
		/// What fills the places of each library type.
		private(set) var fillsByType = [[Fill]]()
		private var labelsReceivedByLibraryType = [Int: [String]]()
		private var typesBuiltByRoots = Set<Int>()
		/// The types that a `Sendable` instantiator of the roots opens, and of each type without a signature.
		private var typesOpenedInSendableFunctionsByRoots = Set<Int>()
		private var openedInSendableFunctionsByType = [Set<Int>]()
		private var signatureByLibraryType = [Int: SeamSignature]()
		/// The signatures of the module’s own library types.
		private var signaturesOfRoots = [SeamSignature]()
		/// The library types with a place that they take a plain builder for and nothing here fills.
		private var typesPassingUpPlainPlace = Set<Int>()
		private(set) var visitedStepCount = 0
	}
}

/// The parts of loops that hang together by more than one type: a step belongs to one part, and a type to each part of its steps
/// (Hopcroft and Tarjan’s biconnected components, with its steps taken either way).
private struct LoopParts {
	/// - Parameter targetsByType: The types of its loop that each type leads to.
	init(alongSteps targetsByType: [Set<Int>]) {
		var neighbors = targetsByType
		for (type, targets) in targetsByType.enumerated() {
			for target in targets {
				neighbors[target].insert(type)
			}
		}
		let neighborsInOrder = neighbors.map { $0.sorted() }
		// The walk and the look back each take a step for each type and neighbor.
		visitedStepCount = 2 * neighborsInOrder.reduce(0) { $0 + 1 + $1.count }
		numbers = [Int](repeating: -1, count: neighbors.count)
		partsAbove = numbers
		var typesInOrder = [(type: Int, parent: Int)]()
		for first in neighbors.indices where numbers[first] < 0 {
			var path = [(type: first, nextNeighbor: 0)]
			numbers[first] = typesInOrder.count
			typesInOrder.append((first, first))
			while let (type, nextNeighbor) = path.last {
				guard nextNeighbor < neighborsInOrder[type].count else {
					path.removeLast()
					continue
				}
				path[path.count - 1].nextNeighbor += 1
				let neighbor = neighborsInOrder[type][nextNeighbor]
				if numbers[neighbor] < 0 {
					numbers[neighbor] = typesInOrder.count
					typesInOrder.append((neighbor, type))
					path.append((neighbor, 0))
				}
			}
		}
		// The first type that a step leads to from each type or from those the walk met behind it.
		var firstNumbers = numbers
		for (type, parent) in typesInOrder.reversed() {
			for neighbor in neighborsInOrder[type] where neighbor != parent {
				firstNumbers[type] = min(firstNumbers[type], numbers[neighbor])
			}
			firstNumbers[parent] = min(firstNumbers[parent], firstNumbers[type])
		}
		for (type, parent) in typesInOrder {
			partsAbove[type] = firstNumbers[type] >= numbers[parent] ? numbers[type] : partsAbove[parent]
		}
	}

	/// The part of a step between two types of a loop.
	func part(ofStepFrom type: Int, to target: Int) -> Int {
		partsAbove[numbers[type] > numbers[target] ? type : target]
	}

	let visitedStepCount: Int
	/// The place of each type in the order in which a walk meets them.
	private var numbers: [Int]
	/// The part of the step by which the walk came to each type.
	private var partsAbove: [Int]
}

/// The ways round a loop from one of its types back to it (`LoopsRefusedBefore`).
private struct WaysRound {
	/// - Parameters:
	///   - start: The type that the ways lead from and back to.
	///   - targets: The types that each type of the loop leads to.
	init(from start: Int, along targets: [[Int]]) {
		self.start = start
		// The type stands twice, once where the ways start and once where they end.
		let end = targets.count
		self.end = end
		let targets = targets.map { targets in targets.map { $0 == start ? end : $0 } } + [[]]
		var sources = [[Int]](repeating: [], count: targets.count)
		for (type, targets) in targets.enumerated() {
			for target in targets {
				sources[target].append(type)
			}
		}
		// Each type and step is met on the way there, on the way back and by the walk that takes the steps.
		stepCount = 3 * targets.reduce(0) { $0 + 1 + $1.count }
		typeBefore = ImmediateDominators.find(from: start, successors: targets, target: \.self)
		typesAfter = DominatorTree(immediateDominators: ImmediateDominators.find(from: end, successors: sources, target: \.self), root: end)
	}

	/// The types other than the first that every way passes.
	var typesOnEveryWay: [Int] {
		var types = [Int]()
		var type = typeBefore[end]
		while type != start, type != ImmediateDominators.unreached {
			types.append(type)
			type = typeBefore[type]
		}
		return types
	}

	/// Whether a way takes each of `steps` without passing a type twice: no type stands both on every way to the step and on every way
	/// on from it.
	///
	/// A walk of the tree of the types on every way to each type marks those above the one it stands at, each with all types whose
	/// every way on passes it. So each step reads one sum, however many types stand on its ways.
	func take(_ steps: [(source: Int, target: Int)]) -> [Bool] {
		var typesBehind = [[Int]](repeating: [], count: typeBefore.count)
		for type in typeBefore.indices where type != start && typeBefore[type] != ImmediateDominators.unreached {
			typesBehind[typeBefore[type]].append(type)
		}
		var stepsBySource = [[Int]](repeating: [], count: typeBefore.count)
		for (index, step) in steps.enumerated() {
			stepsBySource[step.source].append(index)
		}
		var marks = SumsOfRanges(count: 2 * typeBefore.count)
		var areTaken = [Bool](repeating: false, count: steps.count)
		var typesToVisit = [(type: start, isLeft: false)]
		while let (type, isLeft) = typesToVisit.popLast() {
			let typesPassingOn = typesAfter.interval(of: type)
			marks.add(isLeft ? -1 : 1, from: typesPassingOn.enter, through: typesPassingOn.leave)
			guard !isLeft else { continue }
			for index in stepsBySource[type] {
				let target = steps[index].target == start ? end : steps[index].target
				areTaken[index] = marks.sum(at: typesAfter.interval(of: target).enter) == 0
			}
			typesToVisit.append((type, true))
			typesToVisit += typesBehind[type].map { ($0, false) }
		}
		return areTaken
	}

	/// How many steps the walks of the loop take, but for those asked about.
	let stepCount: Int
	private let start: Int
	private let end: Int
	/// The last type that every way to each type passes.
	private let typeBefore: [Int]
	/// The tree of the types that every way on from each type passes.
	private let typesAfter: DominatorTree

	/// Numbers added to ranges of places, read at one place (a Fenwick tree).
	private struct SumsOfRanges {
		init(count: Int) {
			differences = [Int](repeating: 0, count: count + 2)
		}

		mutating func add(_ number: Int, from first: Int, through last: Int) {
			for (place, number) in [(first, number), (last + 1, -number)] {
				var index = place + 1
				while index < differences.count {
					differences[index] += number
					index += index & -index
				}
			}
		}

		func sum(at place: Int) -> Int {
			var index = place + 1
			var sum = 0
			while index > 0 {
				sum += differences[index]
				index -= index & -index
			}
			return sum
		}

		private var differences: [Int]
	}
}

/// The places of a library type whose levels SafeDI 2.4.6 made without the builder of the place that a library type filling them
/// passes up (`LoopsRefusedBefore`).
private struct LevelsMadeWithoutPlaceBefore {
	/// - Parameters:
	///   - signature: The signature of the library type.
	///   - isOpenedInSendableFunction: Whether the module opens the library type through a `Sendable` instantiator.
	///   - isOpenedAgain: Whether a tree that builds the library type itself leads back to it through a place.
	init(of signature: SeamSignature, isOpenedInSendableFunction: Bool, isOpenedAgain: Bool) {
		let levels = signature.levelsLedToBefore()
		var indexByKey = [SeamSignature.ScopeEnum.Key: Int]()
		for (index, level) in levels.enumerated() {
			indexByKey[level.key] = index
		}
		let steps = levels.map { level in Set(level.levels.compactMap { indexByKey[$0] }) }
		visitedStepCount = levels.reduce(0) { $0 + 1 + $1.levels.count }
		// The levels that a `@Sendable` one makes although they aren’t, with every level that leads to one that does.
		var levelsAbove = [[Int]](repeating: [], count: levels.count)
		for (index, targets) in steps.enumerated() {
			for target in targets {
				levelsAbove[target].append(index)
			}
		}
		var levelsToVisit = levels.indices.filter { levels[$0].key.isSendable && levels[$0].levels.contains { !$0.isSendable } }
		var leadsToPlainLevelInSendableFunction = Set(levelsToVisit)
		while let level = levelsToVisit.popLast() {
			for above in levelsAbove[level] where leadsToPlainLevelInSendableFunction.insert(above).inserted {
				levelsToVisit.append(above)
			}
		}
		let loops = ScopeGenerator.stronglyConnectedComponents(of: steps)
		var levelCountByLoop = [Int: Int]()
		for loop in loops {
			levelCountByLoop[loop, default: 0] += 1
		}
		holeTypes = Set(signature.builders.lazy.filter { builder in
			guard !builder.leadsOnlyThroughFulfillersLevels, let level = indexByKey[builder.enumKey] else { return false }
			return leadsToPlainLevelInSendableFunction.contains(level)
				|| (!builder.enumKey.isSendable && (isOpenedInSendableFunction || isOpenedAgain || steps[level].contains(level) || levelCountByLoop[loops[level], default: 0] > 1))
		}.map(\.enumKey.holeType))
	}

	let holeTypes: Set<SeamSignature.HoleType>
	let visitedStepCount: Int
}
