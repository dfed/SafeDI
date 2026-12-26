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
/// is left `nil`, which would hide it.
///
/// Deliberate gap (item 143 of the 2.4.8 list): one module builds the outer place that stays `nil` here, and can hand the
/// inner one its value.
enum PlacesLeftNil {
	/// What SafeDI 2.4.6 wrote at a place, where that decides what an error beneath it does.
	enum Place {
		/// `nil`, for a place built only if available that it never asked for.
		case leftNil
		/// `nil` for a required place, on one way to it at least: code that doesn’t compile.
		case leftNilThoughRequired

		/// `nil` for a place that SafeDI 2.4.6 asked for, and for a required one that it never saw, because the fill around it
		/// belongs to a place that it gave `nil`.
		init?(_ hole: SeamSignature.Hole, sites: SeamSignature.SitesBefore) {
			if hole.builtType.isOptional {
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
		var stepsToErrorsThatStay = Set<Int>()
		var nodesAboveErrorsThatStay = Set<Int>()
		walkUp(from: stepsOfErrorsThatStay, visitedSteps: &stepsToErrorsThatStay, visitedNodes: &nodesAboveErrorsThatStay) { _ in true }
		GenerationWork.record(visitedSteps.count + stepsToErrorsThatStay.count, by: .findingPlacesLeftNil)
		return stepsLeftNil.filter { !stepsToErrorsThatStay.contains($0.step) }
	}
}
