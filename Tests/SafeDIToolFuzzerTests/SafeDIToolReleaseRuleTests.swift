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

/// Release acceptance’s rules (`GraphFuzzerReleaseRule`).
struct SafeDIToolReleaseRuleTests {
	// MARK: Tests

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdicts_reportNoBreakAndNameTheRule_whenOnlyTheOlderMockDiffersFromTheFinishedApp() async throws {
		let verdict = try await Self.verdict(olderEdit: Self.handingEveryRoundTheFirstValue)
		#expect(verdict.verdictClass == .valuesAgree)
		#expect(verdict.annotations == [.mockMatchesFinishedApp])
		#expect(verdict.details == "")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: Fault.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdicts_reportABreak_whenThisTreesMockDiffersFromTheFinishedApp(fault: Fault) async throws {
		let verdict = try await Self.verdict(
			olderEdit: fault.olderEdit,
			currentEdit: fault.currentEdit,
			currentEditIsForReversedPropertiesAlone: fault == .inOnePropertyOrderAlone,
		)
		#expect(verdict.verdictClass == .valuesDiffer)
		#expect(verdict.annotations == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func fixture_makesTypesNothingBuildsInstantiable_whenAPropertyInstantiatesThem() {
		let fixture = GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		@Instantiable
		public final class S1_A: Instantiable {
			@Instantiated let b: S1_B
			@Instantiated let c: S1_C
			@Instantiated let d: S1_D
			@Received let e: S1_E
		}

		public final class S1_B {}

		public final class S1_C: Sendable {
			let stamp = 1
		}

		public final class S1_D {
			public init(stamp: Int) {}
		}

		public final class S1_E {}
		"""])
		#expect(GraphFuzzerReleaseRule.fixture(completing: fixture) == GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		@Instantiable
		public final class S1_A: Instantiable {
			@Instantiated let b: S1_B
			@Instantiated let c: S1_C
			@Instantiated let d: S1_D
			@Received let e: S1_E
		}

		@Instantiable
		public final class S1_B: Instantiable {
			public init() {}
		}

		@Instantiable
		public final class S1_C: Instantiable, Sendable {
			public init() {}
			let stamp = 1
		}

		public final class S1_D {
			public init(stamp: Int) {}
		}

		public final class S1_E {}
		"""]))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func fixture_reversesEachTypesPropertiesAlone_whenATypeHasSeveral() {
		let fixture = GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		@Instantiable
		public final class S1_A: Instantiable {
			public init(b: S1_B, c: S1_C) {
				self.b = b
				self.c = c
			}

			@Instantiated public let b: S1_B
			@Received(onlyIfAvailable: true) public let c: S1_C?

			let stamp = 1
		}

		@Instantiable
		public final class S1_B: Instantiable {
			@Forwarded let id: Int
			@Instantiated let c: S1_C
		}
		"""])
		#expect(GraphFuzzerReleaseRule.fixture(reversingPropertiesOf: fixture) == GraphFuzzerFixture(seed: 1, swiftFileContent: ["""
		@Instantiable
		public final class S1_A: Instantiable {
			public init(b: S1_B, c: S1_C) {
				self.b = b
				self.c = c
			}

			@Received(onlyIfAvailable: true) public let c: S1_C?
			@Instantiated public let b: S1_B

			let stamp = 1
		}

		@Instantiable
		public final class S1_B: Instantiable {
			@Instantiated let c: S1_C
			@Forwarded let id: Int
		}
		"""]))
	}

	// MARK: Planted faults

	/// What this tree’s mock does wrong where the older release’s mock, too, may differ from the finished app.
	enum Fault: CaseIterable {
		/// The older release’s mock is the finished app’s, and this tree’s isn’t.
		case beyondTheOlderRelease
		/// Neither release’s mock is the finished app’s, and they differ.
		case unlikeBoth
		/// The older release’s mock hands on a wrong value, and this tree’s leaves it out.
		case leavingAValueOut
		/// The older release’s mock is wrong in both orders of the properties, this tree’s in the reversed one.
		case inOnePropertyOrderAlone

		var olderEdit: String? {
			switch self {
			case .beyondTheOlderRelease:
				nil
			case .unlikeBoth, .leavingAValueOut, .inOnePropertyOrderAlone:
				SafeDIToolReleaseRuleTests.handingEveryRoundTheFirstValue
			}
		}

		var currentEdit: String {
			switch self {
			case .beyondTheOlderRelease:
				SafeDIToolReleaseRuleTests.handingEveryRoundTheFirstValue
			case .unlikeBoth, .inOnePropertyOrderAlone:
				SafeDIToolReleaseRuleTests.handingOneValueForAnother
			case .leavingAValueOut:
				"s/t2: t2, t1: t1) }/t2: t2, t1: nil) }/"
			}
		}
	}

	/// The mock of seed 836’s `T7` builds `T8`, which builds `T7` again. `T7` makes a new `t1` each time, which the `T8` it opens
	/// receives. With this edit every `T8` gets the first `T7`’s.
	private static let handingEveryRoundTheFirstValue = "s/t2: t2, t1: t1) }/t2: t2, t1: t1_S836_Unbuildable1) }/"

	/// With this edit each later `T7` holds its `t1` in place of the `t2` it receives, a value of the same type.
	private static let handingOneValueForAnother = "s/t1: t1, t0: t0, t2: t2)/t1: t1, t0: t0, t2: t1)/"

	/// The verdict on seed 836 of the base corpus where each release is this tree’s tool, whose mock of `T7` a `sed` command
	/// then edits.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func verdict(olderEdit: String?, currentEdit: String? = nil, currentEditIsForReversedPropertiesAlone: Bool = false) async throws -> GraphFuzzerReleaseVerdict {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let tool = try GraphFuzzerBaseComparison.builtTool()
		func release(_ name: String, editingWith edit: String?, forReversedPropertiesAlone: Bool = false) throws -> GraphFuzzerRelease {
			guard let edit else { return GraphFuzzerRelease(name: name, tool: .executable(tool), runtimeSource: nil) }
			let script = try SafeDIToolBaseComparisonTests.script("""
			"\(tool.path)" "$@" || exit $?
			[ "$1" = generate ] || exit 0
			directory=$(dirname "$2")
			mock="$directory/Output/S836_T7+SafeDIMock.swift"
			# The finished app's graph has a mock of the type too, which takes no parameter of that name.
			grep -q "t1_S836_Unbuildable1:" "$mock" || exit 0
			if \(forReversedPropertiesAlone) && ! grep -h -A 99 "final class S836_T8:" "$directory/\(GraphFuzzerReleaseCompilation.fixtureDirectoryName)"/*.swift | grep -m 1 "	@" | grep -q "let t1:"; then exit 0; fi
			sed "\(edit)" "$mock" > "$mock.edited"
			mv "$mock.edited" "$mock"
			""", filesToDelete: &filesToDelete)
			return GraphFuzzerRelease(name: name, tool: .executable(script), runtimeSource: nil)
		}
		let verdicts = try await GraphFuzzerReleaseAcceptance.verdicts(
			forSeeds: [836],
			older: release("older", editingWith: olderEdit),
			current: release("current", editingWith: currentEdit, forReversedPropertiesAlone: currentEditIsForReversedPropertiesAlone),
		)
		return try #require(verdicts.first).verdict
	}
}
