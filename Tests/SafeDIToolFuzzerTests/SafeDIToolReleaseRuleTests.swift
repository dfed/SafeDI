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

/// Release acceptance's rules (`GraphFuzzerReleaseRule`) over a listed graph whose two releases are scripts that write the
/// root's file by hand, so that a planted fault goes the way a release's code goes: compiled, called by the probes and
/// compared by value.
struct SafeDIToolReleaseRuleTests {
	// MARK: Tests

	@Test
	func inForce_holdsNoRule_untilTheMaintainerHasConfirmedThem() {
		#expect(GraphFuzzerReleaseRule.inForce == [])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdicts_reportABreakAndNameTheRule_whenItIsNotInForce() async throws {
		let verdict = try await Self.verdictWhereOlderMockLeavesAValueOut(rules: [], judgingByEveryRule: true)
		#expect(verdict.verdictClass == .valuesDiffer)
		#expect(verdict.descriptionOfRulesNotInForce == "app-has-the-same-values-in-one-module only-this-tree-is-right")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdicts_reportNoBreakAndNameTheRule_whenItIsInForce() async throws {
		let verdict = try await Self.verdictWhereOlderMockLeavesAValueOut(rules: [.appHasTheSameValuesInOneModule], judgingByEveryRule: false)
		#expect(verdict.verdictClass == .valuesAgree)
		#expect(verdict.annotations == [.appHasTheSameValuesInOneModule])
	}

	/// Planted faults in which the generated code reaches a builder that a caller supplied for another place, with the rule in
	/// force.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: Fault.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdicts_reportABreak_whenAnotherBuilderIsCalled(fault: Fault) async throws {
		let verdict = try await Self.verdict(older: RootCode(), current: fault.current, rules: [.appHasTheSameValuesInOneModule])
		#expect(verdict.verdictClass == .valuesDiffer)
		#expect(verdict.annotations == [])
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

	// MARK: Planted code

	enum Fault: CaseIterable {
		/// Generated code reaches the builder of another property, which builds an equal value.
		case builderOfAnotherProperty
		/// It reaches the right builder at the first place of the loop and another property’s at the second.
		case builderOfAnotherPropertyInTheSecondRound
		/// The initializer that a person calls reaches the builder of another parameter.
		case personsInitializerCallsAnotherBuilder

		var current: RootCode {
			switch self {
			case .builderOfAnotherProperty:
				RootCode(first: "other", second: "other")
			case .builderOfAnotherPropertyInTheSecondRound:
				RootCode(second: "other")
			case .personsInitializerCallsAnotherBuilder:
				RootCode(personsFirst: "spareBuilder")
			}
		}
	}

	/// The file a release writes for the root of the listed graph `seed`, whose `Root` builds an `A` and a `Mid`, which holds
	/// an `A` of the same property, the second round, and one of another.
	struct RootCode {
		/// The builder that makes the `A` of the root, and the one that makes the `A` of `Mid`.
		var first = "leaf"
		var second = "leaf"
		/// The builder that the initializer a person calls makes the root's `A` with.
		var personsFirst = "leafBuilder"

		var text: String {
			"""
			extension S378_Root {
				public enum SafeDIScope_Row {
					public struct __safeDI_Builder<__safeDI_Built> {
						public init(leaf: @escaping () -> __safeDI_Built, other: @escaping () -> __safeDI_Built, spare: @escaping () -> __safeDI_Built) {
							self.leaf = leaf
							self.other = other
							self.spare = spare
						}

						public let leaf: () -> __safeDI_Built
						public let other: () -> __safeDI_Built
						public let spare: () -> __safeDI_Built
					}
				}
				public convenience init(leafBuilder: @escaping () -> S378_A, spareBuilder: @escaping () -> S378_A) {
					self.init(midBuilder: Self.__safeDI_mid(leaf: leafBuilder, spare: spareBuilder), leaf: \(personsFirst)())
				}

				public convenience init(__safeDI_leaf row: SafeDIScope_Row.__safeDI_Builder<S378_A>) {
					self.init(midBuilder: Self.__safeDI_mid(leaf: { row.\(second)() }, spare: { row.spare() }), leaf: row.\(first)())
				}

				private static func __safeDI_mid(leaf: @escaping () -> S378_A, spare: @escaping () -> S378_A) -> Instantiator<S378_Mid> {
					Instantiator<S378_Mid> {
						S378_Mid(leaf: leaf(), a: LazilyInstantiated<S378_A> { spare() })
					}
				}
			}
			"""
		}
	}

	private static let seed: UInt64 = 378

	/// The verdict on the listed graph where `older` and `current` are what the releases write for its root.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func verdict(older: RootCode, current: RootCode, rules: Set<GraphFuzzerReleaseRule>) async throws -> GraphFuzzerReleaseVerdict {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		func release(_ name: String, writing code: RootCode) throws -> GraphFuzzerRelease {
			let script = try SafeDIToolBaseComparisonTests.script("""
			[ "$1" = generate ] || exit 0
			directory=$(dirname "$2")
			output="$directory/Output/S\(seed)_Root+SafeDI.swift"
			cat > "$output" <<'END'
			\(code.text)
			END
			""", filesToDelete: &filesToDelete)
			return GraphFuzzerRelease(name: name, tool: .executable(script), runtimeSource: nil)
		}
		return try await verdict(older: release("older", writing: older), current: release("current", writing: current), rules: rules)
	}

	/// The verdict on the listed graph where the older release is this tree’s tool, but leaves a value out of the root’s mock.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func verdictWhereOlderMockLeavesAValueOut(rules: Set<GraphFuzzerReleaseRule>, judgingByEveryRule: Bool) async throws -> GraphFuzzerReleaseVerdict {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let tool = try GraphFuzzerBaseComparison.builtTool()
		let older = try SafeDIToolBaseComparisonTests.script("""
		"\(tool.path)" "$@" || exit $?
		[ "$1" = generate ] || exit 0
		for file in "$(dirname "$2")/Output/"*.swift; do
		sed -e 's/^        return S\(seed)_Root(midBuilder: midBuilder, leaf: leaf)/        return S\(seed)_Root(midBuilder: midBuilder, leaf: nil)/' -e 's/else { S\(seed)_Root(midBuilder: midBuilder, leaf: leaf) }/else { S\(seed)_Root(midBuilder: midBuilder, leaf: nil) }/' "$file" > "$file.edited" && mv "$file.edited" "$file"
		done
		""", filesToDelete: &filesToDelete)
		return try await verdict(older: GraphFuzzerRelease(name: "older", tool: .executable(older), runtimeSource: nil), current: GraphFuzzerRelease(name: "current", tool: .executable(tool), runtimeSource: nil), rules: rules, judgingByEveryRule: judgingByEveryRule)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func verdict(older: GraphFuzzerRelease, current: GraphFuzzerRelease, rules: Set<GraphFuzzerReleaseRule>, judgingByEveryRule: Bool = false) async throws -> GraphFuzzerReleaseVerdict {
		let verdicts = try await GraphFuzzerReleaseAcceptance.verdicts(
			forSeeds: [seed],
			of: .loopMatrix,
			older: older,
			current: current,
			rules: rules,
			seedsJudgedByEveryRule: { _ in judgingByEveryRule },
		)
		return try #require(verdicts.first).verdict
	}
}
