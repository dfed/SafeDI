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

import Foundation
import Testing
@testable import SafeDIToolTestSupport

/// `GraphFuzzerPublicMockPlacePastNearerValueDraw`’s floors and judge. The tests of the draw template that it leaves out are
/// those that `SafeDIToolGraphFuzzerPublicMockValueInLoopDrawTests` leaves out, for the same reasons: the draw has no known
/// issue, and every seed is judged, those that SafeDI refuses by their error.
struct SafeDIToolGraphFuzzerPublicMockPlacePastNearerValueDrawTests {
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func draw_choosesEveryValue_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerPublicMockPlacePastNearerValueDraw.draw(seed:))
		for isTrue in [false, true] {
			#expect(draws.count { $0.hallIsCalled == isTrue } >= Self.floor, "hall called \(isTrue)")
			#expect(draws.count { $0.houseIsCalled == isTrue } >= Self.floor, "house called \(isTrue)")
			#expect(draws.count { $0.viewIsCalled == isTrue } >= Self.floor, "view called \(isTrue)")
			#expect(draws.count { $0.townIsCalled == isTrue } >= Self.floor, "town called \(isTrue)")
			#expect(draws.count { $0.viewBuildsLamp == isTrue } >= Self.floor, "view builds the lamp \(isTrue)")
			#expect(draws.count { $0.hallAndHouseAreLibraryTypes == isTrue } >= Self.floor, "library types \(isTrue)")
			#expect(draws.count { $0.isReversed == isTrue } >= Self.floor, "reversed \(isTrue)")
			#expect(draws.count { $0.isRefused == isTrue } >= Self.floor, "refused \(isTrue)")
		}
	}

	/// `Picture` got `Root`’s `lamp` where every type on the way is a called public mock and `House` builds the nearer one.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func draw_drawsPictureThatGotTheRootsLamp_inBothOrders() {
		let draws = Self.seeds.map(GraphFuzzerPublicMockPlacePastNearerValueDraw.draw(seed:)).filter { $0.hallIsCalled && $0.houseIsCalled && $0.viewIsCalled && $0.townIsCalled && !$0.viewBuildsLamp }
		#expect(Set(draws.map(\.isReversed)) == [false, true])
	}

	/// An accepted graph hands `Picture` the `lamp` nearest above it, and a refused one names what declares it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_handTheNearestLampOrNameWhatDeclaresIt_forEverySeed() async throws {
		let draws = Self.seeds.map(GraphFuzzerPublicMockPlacePastNearerValueDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerPublicMockPlacePastNearerValueDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			if draw.isRefused {
				let declaringType = "\(draw.typePrefix)\(draw.viewBuildsLamp ? "View" : "House")"
				guard case let .rejected(causeLine) = outcome else {
					Issue.record("Seed \(draw.seed) is not refused: \(outcome)")
					continue
				}
				#expect(causeLine.contains("`\(draw.typePrefix)Picture` receives `lamp: \(draw.typePrefix)Lamp`, which `\(declaringType)` "), "Seed \(draw.seed): \(causeLine)")
			} else {
				#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
			}
		}
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<80)

	private static let floor = 5
}
