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
/// Where SafeDI 2.4.6 gave a required place `nil`, its code didn’t compile. An error there stays one: no place on a way to it
/// is left `nil`, which would hide it. Nor is a place inside the fill of such a required one, on one way to it at least: no app
/// that SafeDI 2.4.6 built has it, so nothing speaks for a `nil` that only a comment in generated code tells of.
///
/// Deliberate gap (item 143 of the 2.4.8 list): one module builds the outer place that stays `nil` here, and can hand the
/// inner one its value.
enum PlacesLeftNil {
	/// What SafeDI 2.4.6 wrote at a place, where that decides what an error beneath it does.
	enum Place {
		/// `nil`, for a place built only if available that it never asked for.
		case leftNil
		/// `nil` for a required place, this one or one whose fill leads to it, on one way to it at least: code that doesn’t
		/// compile.
		case leftNilThoughRequired

		/// `nil` for a place that SafeDI 2.4.6 asked for, and for a required one that it never saw, because the fill around it
		/// belongs to a place that it gave `nil`.
		init?(_ hole: SeamSignature.Hole, sites: SeamSignature.SitesBefore) {
			if sites.insideRequiredPassedNil.contains(hole.site) {
				self = .leftNilThoughRequired
			} else if hole.builtType.isOptional {
				guard !sites.askedFor.contains(hole.site) else { return nil }
				self = .leftNil
			} else {
				guard sites.passedNil.contains(hole.site) else { return nil }
				self = .leftNilThoughRequired
			}
		}
	}

	/// The steps that fill the places left `nil`, each once with the refused step it stays `nil` for: the first of `refused`
	/// that a walk up from it meets the place from.
	/// - Parameters:
	///   - refused: The steps to the fills that are errors, in the order they are reported.
	///   - stepsInto: The steps that build a node, in a fixed order.
	///   - source: The node a step leads from.
	///   - place: The place a step fills, where SafeDI 2.4.6 left it `nil`; `nil` for any other step.
	static func steps(
		for refused: [Int],
		stepsInto: (_ node: Int) -> [Int],
		source: (_ step: Int) -> Int,
		place: (_ step: Int) -> Place?,
	) -> [(step: Int, refused: Int)] {
		/// Visits each step on a way up to one of `pending` once, and goes on above those that `goesOn` says it for.
		func walkUp(from pending: [Int], visitedSteps: inout Set<Int>, visitedNodes: inout Set<Int>, goesOn: (_ step: Int) -> Bool) {
			var pending = pending
			while let step = pending.popLast() {
				guard visitedSteps.insert(step).inserted else { continue }
				if goesOn(step), visitedNodes.insert(source(step)).inserted {
					pending += stepsInto(source(step))
				}
			}
		}
		var stepsLeftNil = [(step: Int, refused: Int)]()
		var stepsOfErrorsThatStay = [Int]()
		var visitedSteps = Set<Int>()
		var visitedNodes = Set<Int>()
		for refusedStep in refused {
			walkUp(from: [refusedStep], visitedSteps: &visitedSteps, visitedNodes: &visitedNodes) { step in
				switch place(step) {
				case .leftNil:
					stepsLeftNil.append((step, refusedStep))
					return false
				case .leftNilThoughRequired:
					stepsOfErrorsThatStay.append(step)
					return false
				case nil:
					return true
				}
			}
		}
		stepsOfErrorsThatStay += stepsInsideRequiredPlacesLeftNil(among: stepsLeftNil.map(\.step), stepsInto: stepsInto, source: source, place: place)
		var stepsToErrorsThatStay = Set<Int>()
		var nodesAboveErrorsThatStay = Set<Int>()
		walkUp(from: stepsOfErrorsThatStay, visitedSteps: &stepsToErrorsThatStay, visitedNodes: &nodesAboveErrorsThatStay) { _ in true }
		GenerationWork.record(visitedSteps.count + stepsToErrorsThatStay.count, by: .findingPlacesLeftNil)
		return stepsLeftNil.filter { !stepsToErrorsThatStay.contains($0.step) }
	}

	/// Those of `steps` that some way leads to through the fill of a required place that SafeDI 2.4.6 gave `nil`. Work: each
	/// step above `steps` once on the way up, and once on the way back down where one of them is such a fill.
	private static func stepsInsideRequiredPlacesLeftNil(
		among steps: [Int],
		stepsInto: (_ node: Int) -> [Int],
		source: (_ step: Int) -> Int,
		place: (_ step: Int) -> Place?,
	) -> [Int] {
		var stepsByNode = [Int: [Int]]()
		// The node each step above leads to: a step builds one node.
		var nodeByStep = [Int: Int]()
		var nodesInsideRequiredPlaces = Set<Int>()
		var pendingNodesInside = [Int]()
		var visitedSteps = Set<Int>()
		var pending = steps
		while let step = pending.popLast() {
			guard visitedSteps.insert(step).inserted else { continue }
			let node = source(step)
			if stepsByNode[node] == nil {
				for stepAbove in stepsInto(node) {
					nodeByStep[stepAbove] = node
					pending.append(stepAbove)
					if place(stepAbove) == .leftNilThoughRequired, nodesInsideRequiredPlaces.insert(node).inserted {
						pendingNodesInside.append(node)
					}
				}
			}
			stepsByNode[node, default: []].append(step)
		}
		GenerationWork.record(visitedSteps.count, by: .findingPlacesLeftNil)
		while let node = pendingNodesInside.popLast() {
			for step in stepsByNode[node, default: []] {
				GenerationWork.record(1, by: .findingPlacesLeftNil)
				if let nodeBeneath = nodeByStep[step], nodesInsideRequiredPlaces.insert(nodeBeneath).inserted {
					pendingNodesInside.append(nodeBeneath)
				}
			}
		}
		return steps.filter { nodesInsideRequiredPlaces.contains(source($0)) }
	}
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

	/// The steps that fill the places left `nil` because of `refused`, as `PlacesLeftNil.steps(for:stepsInto:source:place:)`
	/// finds them. `seamRoots` holds the signature of each type called.
	func stepsLeftNil(for refused: [Int], calling seamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) -> [(step: Int, refused: Int)] {
		// What SafeDI 2.4.6 wrote at the places of each type called, found once.
		var sitesBeforeByCalledType = [TypeDescription: SeamSignature.SitesBefore]()
		return PlacesLeftNil.steps(for: refused, stepsInto: { stepsByTarget[$0] ?? [] }, source: { steps[$0].source }, place: { step in
			guard let (calledType, hole) = steps[step].place,
			      let signature = (seamRoots[calledType] ?? nil)?.signature
			else { return nil }
			let sites = sitesBeforeByCalledType[calledType] ?? signature.sitesBefore()
			sitesBeforeByCalledType[calledType] = sites
			return PlacesLeftNil.Place(hole, sites: sites)
		})
	}
}
