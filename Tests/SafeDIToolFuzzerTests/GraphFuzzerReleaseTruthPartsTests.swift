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

/// Which of the builders a caller supplies a release calls (`GraphFuzzerCalledBuilder`), and the finished app that release
/// acceptance writes around a library’s type (`GraphFuzzerFinishedApp`).
struct GraphFuzzerReleaseTruthPartsTests {
	// MARK: Tests

	@Test
	func and_keepsTheFirstReasonThatIsNotRight_whenOnePartIsWrong() {
		#expect(GraphFuzzerReleaseTruth.right(onlyThisTree: true, onlyAsInOneModule: false).and(.thisTreeIsWrong("another value")).and(.unclear("not read")) == .thisTreeIsWrong("another value"))
	}

	@Test
	func and_keepsWhatEitherPartSays_whenBothAreRight() {
		#expect(GraphFuzzerReleaseTruth.right(onlyThisTree: false, onlyAsInOneModule: true).and(.right(onlyThisTree: true, onlyAsInOneModule: false)) == .right(onlyThisTree: true, onlyAsInOneModule: true))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isTrue_whenItsBuilderWasSuppliedForThePlace() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > row > badge", older: "badge > detail > badge"), standing: Self.badgeOfRow) == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isFalse_whenItsBuilderWasSuppliedForAnotherPlace() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > detail > badge", older: "badge > row > badge"), standing: Self.badgeOfRow) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isFalse_whenSendableCodeCallsTheBuilderForOtherCode() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badgeBuilder > badge", older: "badgeSendableBuilder > badge"), standing: GraphFuzzerCalledBuilder.Standing(levels: ["row", "badge"], isInSendableCode: true)) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isTrue_whenItsBuilderIsOfTheLastRoundBeforeThePlace() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > a > b > a > c > badge", older: "badge > a > c > badge"), standing: Self.badgeOfThirdRound) == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isFalse_whenItsBuilderIsOfAnEarlierRound() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > a > c > badge", older: "badge > a > b > a > c > badge"), standing: Self.badgeOfThirdRound) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isTrue_whenItsBuilderAloneIsForAPlaceOnTheWayToTheObject() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > b > c > badge", older: "badge > d > c > badge"), standing: Self.badgeOfThirdRound) == true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_isFalse_whenTheOlderBuilderAloneIsForAPlaceOnTheWayToTheObject() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > d > c > badge", older: "badge > b > c > badge"), standing: Self.badgeOfThirdRound) == false)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func labelsOfReceivedBuilders_holdsALabel_unlessItMeansTwoBuilders() {
		let graph = GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		@Instantiable
		public final class S1_Row: Instantiable {
			@Received(fulfilledByDependencyNamed: "aBuilder", ofType: Instantiator<S1_A>.self) public let renamed: Instantiator<S1_A>
			@Received(fulfilledByDependencyNamed: "aBuilder", ofType: Instantiator<S1_A>.self) public let other: Instantiator<S1_A>
			@Received(fulfilledByDependencyNamed: "badge", ofType: S1_Badge.self) public let value: S1_Badge
		}

		@Instantiable
		public final class S1_List: Instantiable {
			@Received(fulfilledByDependencyNamed: "bBuilder", ofType: Instantiator<S1_A>.self) public let other: Instantiator<S1_A>
		}
		"""])
		#expect(GraphFuzzerCalledBuilder.labelsOfReceivedBuilders(in: graph) == ["renamed": "aBuilder"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isOnlyRightInThisTree_saysNothing_whenNeitherBuilderWasSuppliedForThePlace() {
		#expect(GraphFuzzerCalledBuilder.isOnlyRightInThisTree(Self.difference(current: "badge > list > badge", older: "badge > detail > badge"), standing: Self.badgeOfRow) == nil)
	}

	@Test
	func inOneModule_dropsEveryNameOfAModule() {
		let app = GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		// module: FuzzFeature
		@Instantiable
		public final class S1_Badge: Instantiable {
			public init() {}
		}
		""", """
		// module: FuzzApp
		import FuzzFeature

		@Instantiable(isRoot: true)
		public final class S1_Root: Instantiable {
			public init(badge: S1_Badge) {
				self.badge = badge
			}

			@Instantiated let badge: S1_Badge
		}
		"""])
		#expect(app.inOneModule == GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		@Instantiable
		public final class S1_Badge: Instantiable {
			public init() {}
		}
		""", """

		@Instantiable(isRoot: true)
		public final class S1_Root: Instantiable {
			public init(badge: S1_Badge) {
				self.badge = badge
			}

			@Instantiated let badge: S1_Badge
		}
		"""]))
	}

	// MARK: Private

	/// A badge that stands in a row.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let badgeOfRow = GraphFuzzerCalledBuilder.Standing(levels: ["row", "badge"], isInSendableCode: false)

	/// A badge in the third round of a loop, which another way leads to than to those that a caller can supply builders for.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let badgeOfThirdRound = GraphFuzzerCalledBuilder.Standing(levels: ["a", "b", "a", "b", "c", "badge"], isInSendableCode: false)

	private static func difference(current: String, older: String) -> DifferentialValueDifference {
		DifferentialValueDifference(probe: "S1_Root()", path: ["<1> S1_Root", "row", "badge"], feature: "badge: <3> S1_Badge (sample \(current))", knownRight: "badge: <3> S1_Badge (sample \(older))")
	}
}
