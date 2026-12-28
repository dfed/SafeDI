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
/// from the level of another that fills a place and is filled itself, nor where a module calls a library type of a module like
/// that. What its library types call decides for them, and what only its roots call for the roots alone. It doesn’t matter
/// where the required place stands: beside, beneath or around the one that is an error, or filled by a library between
/// (`SeamSignature.isOfModuleWithRequiredPlaceBeneathFulfillersLevel`, `SeamCall.leavesNoPlaceNil`). No app can rely on a
/// `nil` there, since the required place could never be given one.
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
