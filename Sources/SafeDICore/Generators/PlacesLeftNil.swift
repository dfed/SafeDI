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
/// requires a value that SafeDI 2.4.6 never handed on (`ValuesNeverHandedBefore`).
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
			if scope.seamCall?.leavesNoPlaceNil == true {
				callsLeavingNoPlaceNil.insert(index)
			}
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
	/// The scopes that are calls which leave no place `nil` (`SeamCall.leavesNoPlaceNil`).
	private var callsLeavingNoPlaceNil = Set<Int>()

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
			guard !callsLeavingNoPlaceNil.contains(steps[step].source),
			      let (calledType, hole) = steps[step].place,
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
