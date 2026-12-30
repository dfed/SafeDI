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
/// There, a place that a later round of a loop would leave `nil` with no error of a fill is an error of its own
/// (`TypeBodies.levelsLacking(atRoot:leavesNoPlaceNil:)`).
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

/// Whether SafeDI 2.4.6 refused a module for a loop of library types.
///
/// A module can close a loop through places it fills: a room’s place takes a hall, and the hall's place takes the room again.
/// Where the hall receives a label that the room doesn’t, the call that opens the room again hands the hall the builder of the
/// first round. SafeDI 2.4.6 reported that, whether or not the hall requires the value, and also where what reads the label
/// stands beside the loop, such as a porch at another place of the room. SafeDI hands each round its own values now, so the
/// module is built. No app relies on a place that stays `nil` beside such a loop (`PlacesLeftNil`).
///
/// Only what SafeDI 2.4.6 is sure to have refused counts: a label that a step on the way back to a type hands on, where a
/// loop is entered at that type, or a loop within that one is.
///
/// Nor did SafeDI 2.4.6 build a module that fills a library type’s place with another library type that passes a place of its own
/// up, where both take a plain builder for the place and SafeDI 2.4.6 made the first type’s level without the second’s: in a
/// `@Sendable` function, where it named a builder that nothing declares, or again round a loop of the first type’s own levels,
/// where it left the builder out of the call (`LevelsMadeWithoutPlaceBefore`). It left it out as well where the way from the
/// place leads back to the first type. Such a module didn’t compile. A first type that only fills a place itself doesn’t count:
/// there SafeDI 2.4.6 gave the second type’s place `nil`, and the module compiled.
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
		return isWithoutPlace || steps.typeReadsLabelOfWayRound(loops: loops)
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

			/// Whether the place opens what fills it inside a `@Sendable` function.
			var isInSendableFunction: Bool {
				switch hole.property.propertyType {
				case .sendableInstantiator, .sendableErasedInstantiator: true
				case .constant, .instantiator, .erasedInstantiator, .lazilyInstantiated, .sendableLazilyInstantiated: false
				}
			}
		}

		/// A place of the tree of the library type that holds it, whichever library types pass it up.
		private struct PlaceOfTree: Hashable {
			init(of hole: SeamSignature.Hole) {
				typeHoldingPlace = hole.scopeSeamType
				holeType = hole.holeType
			}

			let typeHoldingPlace: TypeDescription
			let holeType: SeamSignature.HoleType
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
					fillsByType.append(signature.holes.compactMap { hole in
						visitedStepCount += 1
						if let fulfiller = DependencyTreeGenerator.fulfillingInstantiable(of: hole, in: instantiables) {
							return Fill(hole: hole, labelsHandedOn: Set(hole.fieldsOfEveryWay.map(\.property.label)), target: index(of: fulfiller))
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

		/// Whether what fills a place of a library type that a loop is entered at reads a label that a step on the loop’s way back to
		/// that type hands on and the place doesn’t. SafeDI 2.4.6 made the builder of the place once, before the way round, and reported
		/// the label as one declared on the path to the call that opens the library type again. It never did for a step in a
		/// `@Sendable` function.
		///
		/// A loop within the loop counts as well: one that is left without the types that the outer loop is entered at, or without
		/// one of them.
		mutating func typeReadsLabelOfWayRound(loops: [Int]) -> Bool {
			let typesMetFirst = libraryTypesMetFirst(byLoops: loops).types
			guard !typesMetFirst.isEmpty else { return false }
			var isRead = typeReadsLabelOfWayRound(leavingOut: [])
			isRead = typeReadsLabelOfWayRound(leavingOut: typesMetFirst) || isRead
			// Each such type by itself, those of separate loops at once. A loop with many isn’t asked, so that the work stays in line
			// with the types.
			let typesByLoop = Dictionary(grouping: typesMetFirst.sorted()) { loops[$0] }.values.filter { (2...4).contains($0.count) }
			for index in 0..<4 {
				let typesLeftOut = Set(typesByLoop.compactMap { $0.count > index ? $0[index] : nil })
				if !typesLeftOut.isEmpty {
					isRead = typeReadsLabelOfWayRound(leavingOut: typesLeftOut) || isRead
				}
			}
			return isRead
		}

		/// The same for the loops that are left without the types given, each of which stands above such a loop.
		private mutating func typeReadsLabelOfWayRound(leavingOut typesLeftOut: Set<Int>) -> Bool {
			let loops = loops(without: typesLeftOut)
			let (typesMetFirst, holeTypesPassedUp) = libraryTypesMetFirst(byLoops: loops)
			// The labels that the last step of a way round hands each type a loop is entered at.
			var labelsByType = [Int: Set<String>]()
			for (type, fills) in fillsByType.enumerated() {
				visitedStepCount += fills.count
				for fill in fills where !fill.isInSendableFunction && typesMetFirst.contains(fill.target) && loops[fill.target] == loops[type] {
					labelsByType[fill.target, default: []].formUnion(fill.labelsHandedOn)
				}
			}
			// Those of the steps before it, for each type of a loop with few such types.
			let typesByLoop = Dictionary(grouping: typesMetFirst.sorted()) { loops[$0] }.filter { $0.value.count <= 4 }
			for index in 0..<4 {
				let typeByLoop = typesByLoop.compactMapValues { $0.count > index ? $0[index] : nil }
				guard !typeByLoop.isEmpty else { continue }
				for (type, labels) in labelsHandedOn(onWaysBackTo: typeByLoop, loops: loops, leavingOut: typesLeftOut) {
					labelsByType[type, default: []].formUnion(labels)
				}
			}
			// A way round ends where it meets a type that stands above it.
			return placesLackLabelRead(of: labelsByType, atOnly: holeTypesPassedUp, endingAt: typesLeftOut)
		}

		/// The labels that a step hands on somewhere on a way round to the type given for its loop, not the type’s own step. One in
		/// a `@Sendable` function doesn’t count.
		///
		/// A way passes a type once, so a loop within the loop is no part of it where it’s left at the type it was entered at. A step
		/// of a loop within the loop with more than eight types isn’t asked about, so that the work stays in line with the steps.
		private mutating func labelsHandedOn(onWaysBackTo typeByLoop: [Int: Int], loops: [Int], leavingOut typesLeftOut: Set<Int>) -> [Int: Set<String>] {
			let loopsWithin = self.loops(without: typesLeftOut.union(typeByLoop.values))
			// The steps of each loop within, by the type they lead from, with the types where a way enters and leaves it.
			var stepsByLoopWithin = [Int: [Int: Set<Int>]]()
			var typesEntered = Set<Int>()
			var typesLeft = Set<Int>()
			for type in types.indices where typeByLoop[loops[type]] != nil {
				let targets = builtByType[type].union(fillsByType[type].map(\.target)).filter { loops[$0] == loops[type] }
				visitedStepCount += targets.count
				let targetsWithin = targets.filter { loopsWithin[$0] == loopsWithin[type] }
				stepsByLoopWithin[loopsWithin[type], default: [:]][type] = targetsWithin
				typesEntered.formUnion(targets.subtracting(targetsWithin))
				if targetsWithin.count < targets.count {
					typesLeft.insert(type)
				}
			}
			var labelsByType = [Int: Set<String>]()
			for (type, fills) in fillsByType.enumerated() {
				guard let lastType = typeByLoop[loops[type]], type != lastType else { continue }
				visitedStepCount += fills.count
				for fill in fills where !fill.isInSendableFunction && loops[fill.target] == loops[type] {
					guard !fill.labelsHandedOn.isSubset(of: labelsByType[lastType] ?? []) else { continue }
					if loopsWithin[fill.target] != loopsWithin[type] || isStepOnWay(from: type, to: fill.target, amongSteps: stepsByLoopWithin[loopsWithin[type]] ?? [:], enteredAt: typesEntered, leftAt: typesLeft) {
						labelsByType[lastType, default: []].formUnion(fill.labelsHandedOn)
					}
				}
			}
			return labelsByType
		}

		/// Whether a way through a loop takes the step from `type` to `target` without passing a type twice: no type of the loop
		/// stands both on every way to `type` and on every way on from `target`.
		private mutating func isStepOnWay(from type: Int, to target: Int, amongSteps targetsByType: [Int: Set<Int>], enteredAt typesEntered: Set<Int>, leftAt typesLeft: Set<Int>) -> Bool {
			guard targetsByType.count <= 8 else { return false }
			func typesLedTo(from firstTypes: Set<Int>, without typeLeftOut: Int) -> Set<Int> {
				var typesLedTo = firstTypes.subtracting([typeLeftOut])
				var typesToVisit = Array(typesLedTo)
				while let type = typesToVisit.popLast() {
					for target in targetsByType[type] ?? [] where target != typeLeftOut && typesLedTo.insert(target).inserted {
						typesToVisit.append(target)
					}
				}
				return typesLedTo
			}
			visitedStepCount += targetsByType.count
			return !targetsByType.keys.contains { typeLeftOut in
				!typesLedTo(from: typesEntered.intersection(targetsByType.keys), without: typeLeftOut).contains(type)
					&& typesLedTo(from: [target], without: typeLeftOut).isDisjoint(with: typesLeft)
			}
		}

		/// The loop of each type, where nothing leads to or from the types given.
		func loops(without typesLeftOut: Set<Int>) -> [Int] {
			ScopeGenerator.stronglyConnectedComponents(of: types.indices.map { type in
				typesLeftOut.contains(type) ? [] : builtByType[type].union(fillsByType[type].map(\.target)).subtracting(typesLeftOut)
			})
		}

		/// The library types of loops that a way from outside the loop meets first, with the places of those that every such way
		/// meets in the tree of a library type that passes them up: that one fills the others itself. A library type of the loop
		/// that passes up the same place as one outside it opens the type that holds the place again, so its place counts too.
		private mutating func libraryTypesMetFirst(byLoops loops: [Int]) -> (types: Set<Int>, holeTypesPassedUp: [Int: Set<SeamSignature.HoleType>]) {
			var typesToVisit = Array(typesBuiltByRoots)
			var holeTypesPassedUp = [Int: Set<SeamSignature.HoleType>]()
			var placesFilledFromOutside = [Int: Set<PlaceOfTree>]()
			for type in types.indices {
				visitedStepCount += builtByType[type].count + fillsByType[type].count
				typesToVisit += builtByType[type].filter { loops[$0] != loops[type] }
				for fill in fillsByType[type] where loops[fill.target] != loops[type] {
					placesFilledFromOutside[loops[fill.target], default: []].insert(PlaceOfTree(of: fill.hole))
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
				for fill in fillsByType[type] where loops[fill.target] == loops[type] && places.contains(PlaceOfTree(of: fill.hole)) {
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
			return (typesMetFirst.union(holeTypesPassedUp.keys).filter { type in fillsByType[type].contains { loops[$0.target] == loops[type] } }, holeTypesPassedUp)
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
				let labelsReceived = labelsReceivedByLibraryType[type] ?? types[type].dependencies.compactMap { dependency in
					switch dependency.source {
					case .received: dependency.property.label
					case let .aliased(fulfillingProperty, _, _): fulfillingProperty.label
					case .instantiated, .forwarded: nil
					}
				}
				isRead = isRead || labelsReceived.contains(where: labelsToVisit.contains)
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

		private var types = [Instantiable]()
		/// The labels that each type binds for what it builds.
		private var labelsBound = [Set<String>]()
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
		/// The library types with a place that they take a plain builder for and nothing here fills.
		private var typesPassingUpPlainPlace = Set<Int>()
		private(set) var visitedStepCount = 0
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
