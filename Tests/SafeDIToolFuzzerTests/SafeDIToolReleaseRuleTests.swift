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
	func verdicts_reportABreak_whenOnlyARuleNotInForceExplainsIt() async throws {
		let verdict = try await Self.verdict(older: RootCode(), current: RootCode(scope: .panelHoldingRow), rules: GraphFuzzerReleaseRule.inForce)
		#expect(verdict.verdictClass == .valuesDiffer)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: Explained.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdicts_reportNoBreakAndNameTheRules_whenTheyExplainEveryDifference(explained: Explained) async throws {
		let verdict = try await Self.verdict(older: explained.older, current: explained.current, rules: Set(GraphFuzzerReleaseRule.allCases))
		#expect(verdict == GraphFuzzerReleaseVerdict(verdictClass: .valuesAgree, annotations: explained.annotations, rootProbeCount: 2))
	}

	/// Each rule covers its own difference alone.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: [
		(Explained.anotherValue, GraphFuzzerReleaseRule.builderIsReachedThroughOtherFunctions),
		(.otherFunctions, .builderIsHandedAnotherValueToo),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdicts_reportABreak_whenOnlyTheOtherRuleIsInForce(explained: Explained, rule: GraphFuzzerReleaseRule) async throws {
		let verdict = try await Self.verdict(older: explained.older, current: explained.current, rules: [rule])
		#expect(verdict.verdictClass == .valuesDiffer)
		#expect(verdict.annotations == [])
	}

	/// The planted faults, with every rule in force.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"), arguments: Fault.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdicts_reportABreak_whenNoRuleExplainsADifference(fault: Fault) async throws {
		let verdict = try await Self.verdict(older: fault.older, current: fault.current, currentOfReversedProperties: fault.currentOfReversedProperties, rules: Set(GraphFuzzerReleaseRule.allCases))
		#expect(verdict.verdictClass == .valuesDiffer)
		#expect(verdict.annotations == [])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func verdicts_reportABreak_whenAPersonLosesAParameter() async throws {
		let verdict = try await Self.verdict(older: RootCode(personsExtraParameter: ", count: Int = 1"), current: RootCode(scope: .panelHoldingRow), rules: Set(GraphFuzzerReleaseRule.allCases))
		#expect(verdict.verdictClass == .valuesDiffer)
		#expect(verdict.annotations == [])
	}

	@Test
	func explaining_findsNoRule_whenNoProbeCallsTheTypeAsAPersonDoes() {
		let probe = DifferentialValueProbe(name: "Screen(__safeDI_badge: each place)", expression: "Screen()")
		let difference = DifferentialValueDifference(probe: probe.name, path: ["handed0", "handed0"], feature: "handed0: Int 1", knownRight: "(absent)")
		func explaining(_ probes: [DifferentialValueProbe]) -> Set<GraphFuzzerReleaseRule>? {
			GraphFuzzerReleaseRule.explaining([difference], among: Set(GraphFuzzerReleaseRule.allCases), probes: probes, older: { _, _ in nil }, current: { _, _ in nil })
		}
		#expect(explaining([probe, DifferentialValueProbe("Screen(badge: Badge())")]) == [.builderIsHandedAnotherValueToo])
		#expect(explaining([probe, DifferentialValueProbe("Other(badge: Badge())")]) == nil)
	}

	@Test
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

	enum Explained: CaseIterable {
		/// The builder takes a structure, which holds a value more.
		case anotherValue
		case otherFunctions
		/// Both, each at places of its own.
		case bothAtOnce
		/// Both, and the builder that is handed another value takes nothing on the older release.
		case bothAtOnceFromNoValue
		/// Other functions, and the value of a lazily instantiated wrapper is created later, which needs no rule.
		case otherFunctionsAndLaterLazyInstance

		var older: RootCode {
			switch self {
			case .anotherValue, .bothAtOnce:
				RootCode(spareIsHanded: ["x = 1"])
			case .otherFunctions, .bothAtOnceFromNoValue:
				RootCode()
			case .otherFunctionsAndLaterLazyInstance:
				RootCode(createsSpareFirst: true)
			}
		}

		var current: RootCode {
			switch self {
			case .anotherValue:
				RootCode(spareIsHanded: ["x = 1", "y = 2"])
			case .otherFunctions, .otherFunctionsAndLaterLazyInstance:
				RootCode(scope: .panelHoldingRow)
			case .bothAtOnce:
				RootCode(scope: .panelHoldingRow, spareIsHanded: ["x = 1", "y = 2"])
			case .bothAtOnceFromNoValue:
				RootCode(scope: .panelHoldingRow, spareIsHanded: ["x = 1"])
			}
		}

		var annotations: [GraphFuzzerReleaseAnnotation] {
			switch self {
			case .anotherValue:
				[.builderIsHandedAnotherValueToo]
			case .otherFunctions, .otherFunctionsAndLaterLazyInstance:
				[.builderIsReachedThroughOtherFunctions]
			case .bothAtOnce, .bothAtOnceFromNoValue:
				[.builderIsHandedAnotherValueToo, .builderIsReachedThroughOtherFunctions]
			}
		}
	}

	enum Fault: CaseIterable {
		/// Generated code hands the builder a structure that holds a value less.
		case valueLess
		/// It hands the builder nothing where the older release hands it a structure, beside a difference a rule explains.
		case noValue
		/// It hands the builder as many values, one of them another.
		case otherValue
		/// It reaches the builder of another property, which builds an equal value.
		case builderOfAnotherProperty
		/// It reaches the right builder at the first place of the loop and another property's at the second.
		case builderOfAnotherPropertyInTheSecondRound
		/// It reaches the first round’s builder in the second, the same property’s on the way through one `Row` less.
		case builderOfTheFirstRoundInTheSecond
		/// The same where the loop goes through the `Panel` that holds the `Row`, so that both ways pass one `Row`.
		case builderOfTheFirstRoundOfAnOuterLoopInTheSecond
		/// The initializer that a person calls reaches the builder of another parameter, beside a difference a rule explains.
		case personsInitializerCallsAnotherBuilder
		/// The value of a lazily instantiated wrapper is created earlier, beside a difference a rule explains.
		case creationOrder
		/// The declared order of the properties is right, and the reverse one reaches another property's builder.
		case reversedPropertiesReachAnotherBuilder

		var older: RootCode {
			switch self {
			case .noValue, .otherValue:
				RootCode(spareIsHanded: ["x = 1"])
			case .valueLess:
				RootCode(spareIsHanded: ["x = 1", "y = 2"])
			case .builderOfTheFirstRoundInTheSecond:
				RootCode(rowHoldsItsNextRound: true, secondRow: "row.row()")
			case .builderOfTheFirstRoundOfAnOuterLoopInTheSecond:
				RootCode(scope: .panelHoldingRow, panelHoldsItsNextRound: true, secondRow: "__safeDI_leaf.panel().row()")
			case .builderOfAnotherProperty, .builderOfAnotherPropertyInTheSecondRound, .personsInitializerCallsAnotherBuilder, .creationOrder, .reversedPropertiesReachAnotherBuilder:
				RootCode()
			}
		}

		var current: RootCode {
			switch self {
			case .valueLess:
				RootCode(spareIsHanded: ["x = 1"])
			case .noValue:
				RootCode(scope: .panelHoldingRow)
			case .otherValue:
				RootCode(spareIsHanded: ["x = 2"])
			case .builderOfAnotherProperty:
				RootCode(scope: .panelHoldingRow, first: "other", second: "other")
			case .builderOfAnotherPropertyInTheSecondRound:
				RootCode(scope: .panelHoldingRow, second: "other")
			case .builderOfTheFirstRoundInTheSecond:
				RootCode(rowHoldsItsNextRound: true)
			case .builderOfTheFirstRoundOfAnOuterLoopInTheSecond:
				RootCode(scope: .panelHoldingRow, panelHoldsItsNextRound: true)
			case .personsInitializerCallsAnotherBuilder:
				RootCode(scope: .panelHoldingRow, personsFirst: "spareBuilder")
			case .creationOrder:
				RootCode(scope: .panelHoldingRow, createsSpareFirst: true)
			case .reversedPropertiesReachAnotherBuilder:
				RootCode(scope: .panelHoldingRow)
			}
		}

		var currentOfReversedProperties: RootCode {
			switch self {
			case .valueLess, .noValue, .otherValue, .builderOfAnotherProperty, .builderOfAnotherPropertyInTheSecondRound, .builderOfTheFirstRoundInTheSecond, .builderOfTheFirstRoundOfAnOuterLoopInTheSecond, .personsInitializerCallsAnotherBuilder, .creationOrder:
				current
			case .reversedPropertiesReachAnotherBuilder:
				RootCode(scope: .panelHoldingRow, first: "other", second: "other")
			}
		}
	}

	/// The file a release writes for the root of the listed graph `seed`, whose `Root` builds an `A` and a `Mid`, which holds
	/// an `A` of the same property, the second round, and one of another.
	struct RootCode {
		/// What the initializer that only generated code calls takes: the builders of a `Row`, or a `Panel`'s that hold them.
		enum Scope {
			case row
			case panelHoldingRow
		}

		var scope = Scope.row
		/// Whether the builders of a `Row` hold those of the `Row` that a loop builds in its next round.
		var rowHoldsItsNextRound = false
		/// The same of a `Panel`.
		var panelHoldsItsNextRound = false
		/// The properties of the structure that the builder of `spare` is handed, which is handed none where there are none.
		var spareIsHanded = [String]()
		/// The builder that makes the `A` of the root, and the one that makes the `A` of `Mid`.
		var first = "leaf"
		var second = "leaf"
		/// The builders of the `Row` that the `A` of `Mid` is made with.
		var secondRow = "row"
		/// The builder that the initializer a person calls makes the root's `A` with.
		var personsFirst = "leafBuilder"
		var personsExtraParameter = ""
		var createsSpareFirst = false

		var text: String {
			let spareType = spareIsHanded.isEmpty ? "() -> __safeDI_Built" : "(SafeDIValues) -> __safeDI_Built"
			let (scopeType, row) = switch scope {
			case .row:
				("SafeDIScope_Row", "__safeDI_leaf")
			case .panelHoldingRow:
				("SafeDIScope_Panel", "__safeDI_leaf.row()")
			}
			let nextRow = "() -> SafeDIScope_Row.__safeDI_Builder<__safeDI_Built>"
			let nextPanel = "() -> SafeDIScope_Panel.__safeDI_Builder<__safeDI_Built>"
			let root = "Self.__safeDI_mid\(createsSpareFirst ? "MakingSpareFirst" : "")(leaf: \(secondRow).\(second), spare: { row.spare(\(spareIsHanded.isEmpty ? "" : "SafeDIValues()")) })"
			return """
			extension S378_Root {
				public struct SafeDIValues {
					public init() {}

					\(spareIsHanded.map { "public let \($0)" }.joined(separator: "\n\t\t"))
				}
				public enum SafeDIScope_Row {
					public struct __safeDI_Builder<__safeDI_Built> {
						public init(leaf: @escaping () -> __safeDI_Built, other: @escaping () -> __safeDI_Built, spare: @escaping \(spareType)\(rowHoldsItsNextRound ? ", row: @escaping \(nextRow)" : "")) {
							\(rowHoldsItsNextRound ? "self.row = row" : "")
							self.leaf = leaf
							self.other = other
							self.spare = spare
						}

						public let leaf: () -> __safeDI_Built
						public let other: () -> __safeDI_Built
						public let spare: \(spareType)
						\(rowHoldsItsNextRound ? "public let row: \(nextRow)" : "")
					}
				}
				public enum SafeDIScope_Panel {
					public struct __safeDI_Builder<__safeDI_Built> {
						public init(row: @escaping () -> SafeDIScope_Row.__safeDI_Builder<__safeDI_Built>\(panelHoldsItsNextRound ? ", panel: @escaping \(nextPanel)" : "")) {
							\(panelHoldsItsNextRound ? "self.panel = panel" : "")
							self.row = row
						}

						public let row: () -> SafeDIScope_Row.__safeDI_Builder<__safeDI_Built>
						\(panelHoldsItsNextRound ? "public let panel: \(nextPanel)" : "")
					}
				}

				public convenience init(leafBuilder: @escaping () -> S378_A, spareBuilder: @escaping () -> S378_A\(personsExtraParameter)) {
					self.init(midBuilder: Self.__safeDI_mid(leaf: leafBuilder, spare: spareBuilder), leaf: \(personsFirst)())
				}

				public convenience init(__safeDI_leaf: \(scopeType).__safeDI_Builder<S378_A>) {
					let row = \(row)
					self.init(midBuilder: \(root), leaf: row.\(first)())
				}

				private static func __safeDI_mid(leaf: @escaping () -> S378_A, spare: @escaping () -> S378_A) -> Instantiator<S378_Mid> {
					Instantiator<S378_Mid> {
						S378_Mid(leaf: leaf(), a: LazilyInstantiated<S378_A> { spare() })
					}
				}

				private static func __safeDI_midMakingSpareFirst(leaf: @escaping () -> S378_A, spare: @escaping () -> S378_A) -> Instantiator<S378_Mid> {
					Instantiator<S378_Mid> {
						let madeSpare = spare()
						return S378_Mid(leaf: leaf(), a: LazilyInstantiated<S378_A> { madeSpare })
					}
				}
			}
			"""
		}
	}

	private static let seed: UInt64 = 378

	/// The verdict on the listed graph where `older` and `current` are what the releases write for its root.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func verdict(older: RootCode, current: RootCode, currentOfReversedProperties: RootCode? = nil, rules: Set<GraphFuzzerReleaseRule>) async throws -> GraphFuzzerReleaseVerdict {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		func release(_ name: String, writing code: RootCode, whereReversed reversedCode: RootCode) throws -> GraphFuzzerRelease {
			let script = try SafeDIToolBaseComparisonTests.script("""
			[ "$1" = generate ] || exit 0
			directory=$(dirname "$2")
			output="$directory/Output/S\(seed)_Root+SafeDI.swift"
			if grep -m 1 "public let" "$directory/\(GraphFuzzerReleaseCompilation.fixtureDirectoryName)/S\(seed)_Mid.swift" | grep -q "public let a:"; then
			cat > "$output" <<'END'
			\(reversedCode.text)
			END
			else
			cat > "$output" <<'END'
			\(code.text)
			END
			fi
			""", filesToDelete: &filesToDelete)
			return GraphFuzzerRelease(name: name, tool: .executable(script), runtimeSource: nil)
		}
		let verdicts = try await GraphFuzzerReleaseAcceptance.verdicts(
			forSeeds: [seed],
			of: .loopMatrix,
			older: release("older", writing: older, whereReversed: older),
			current: release("current", writing: current, whereReversed: currentOfReversedProperties ?? current),
			rules: rules,
		)
		return try #require(verdicts.first).verdict
	}
}
