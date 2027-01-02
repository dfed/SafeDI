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
import SafeDICore
import Testing
@testable import SafeDIToolTestSupport

/// Base corpus seeds whose mocks build one type from callers of two types, one of which sees a label received only if
/// available only hidden by a child it builds, while the other sees the label. An override of the label arrives beneath
/// the caller that sees it, and `nil` beneath the other, as in production.
struct SafeDIToolGraphFuzzerHiddenAtOneCallTests {
	/// `HiddenCallSecond` builds `hiddenCallHolder` itself, so its holder's badge is built while the label is still being
	/// built, and `HiddenCallFirst`'s holder is built through an instantiator beneath the mock's own `hiddenCallHolder`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_passesOverrideOnlyWhereItIsSeen_whenSiblingBuildsTheOverriddenLabelItself() async throws {
		try await expectAllTrue(
			in: GraphFuzzerGenerator.fixture(forSeed: 1),
			"""
			{ () -> [Bool] in
			    let sample = S1_HiddenCallHolder(hiddenCallBadgeBuilder: Instantiator<S1_HiddenCallBadge> { S1_HiddenCallBadge(hiddenCallHolder: nil) })
			    let root = S1_HiddenCallRoot.mock(safeDIOverrides: .init(hiddenCallHolder: sample))
			    return [
			        root.hiddenCallFirst.hiddenCallHolderBuilder.instantiate().hiddenCallBadgeBuilder.instantiate().hiddenCallHolder === sample,
			        root.hiddenCallSecond.hiddenCallHolder.hiddenCallBadgeBuilder.instantiate().hiddenCallHolder == nil,
			    ]
			}()
			""",
			count: 2,
		)
	}

	/// An override of `t3`, which the root's own `T0` reads, never reaches the `T0` that `T1`'s `t3` builds, which sees
	/// `t3` still being built; on every lap of `T1`'s cycle.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_passesNilBeneathHidingChildOnEveryLap_whenOverrideSetsLabelOneCallerSeesOnlyHidden() async throws {
		try await expectAllTrue(
			in: Self.rootsMocked(GraphFuzzerGenerator.fixture(forSeed: 21, storingEveryParameter: true)),
			"""
			{ () -> [Bool] in
			    let sample = S21_T3(t3_S21_T3: S21_Leaf(), t0Builder: Instantiator<S21_T0> { S21_T0(t3: nil) }, t6BuilderAlias: nil)
			    let root = S21_Root0.mock(safeDIOverrides: .init(t3: sample))
			    let lap1 = root.t1Builder.instantiate()
			    let lap1T5 = lap1.anyT5Builder.instantiate(S21_T2(t1: lap1, t3_S21_T3: S21_Leaf(), anyT4Builder: ErasedInstantiator<(), S21_AnyT4> { fatalError() })).value
			    let lap2 = lap1T5.t1Builder.instantiate()
			    let lap2T5 = lap2.anyT5Builder.instantiate(S21_T2(t1: lap2, t3_S21_T3: S21_Leaf(), anyT4Builder: ErasedInstantiator<(), S21_AnyT4> { fatalError() })).value
			    let lap3 = lap2T5.t1Builder.instantiate()
			    return [
			        root.t0Builder.instantiate().t3 === sample,
			        lap1.t3.t0Builder.instantiate().t3 == nil,
			        lap2.t3.t0Builder.instantiate().t3 == nil,
			        lap3.t3.t0Builder.instantiate().t3 == nil,
			    ]
			}()
			""",
			count: 4,
		)
	}

	/// Seed 3046's graph is rejected, and each remedy its error states makes a graph whose `S3046_T3`, received only if
	/// available `t5`, is built from `S3046_T0`'s mock both where the mock's override of `t5` is seen and beneath the
	/// `t5` that `S3046_T2` is still building.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_passesOverrideOnlyWhereItIsSeen_whenMockedTypeIsBuiltAgainBeneathTheOverriddenLabelInRemediedGraph() async throws {
		let fixture = GraphFuzzerGenerator.fixture(forSeed: 3_046, storingEveryParameter: true)
		guard case let .rejected(diagnostics) = try await GraphFuzzerOracle.toolOutcome(of: fixture) else {
			Issue.record("Seed 3046's graph is accepted, so no remedy is applied")
			return
		}
		let remedies = GraphFuzzerRemedies.remedies(of: fixture, diagnostics: diagnostics)
		#expect(remedies.map(\.kind) == [.removeReceive, .receiveOptionallyIfAvailable])
		for remedy in remedies {
			try await expectAllTrue(
				in: remedy.fixture,
				"""
				{ () -> [Bool] in
				    let sample = S3046_T2.mock().t5
				    let t1 = S3046_T1(t3_S3046_T2: S3046_Leaf(), t5_S3046_T5: S3046_Leaf(), t3Builder: Instantiator<S3046_T3> { _ in fatalError() }, t4: S3046_Unbuildable0())
				    let root = S3046_T0.mock(safeDIOverrides: .init(t5: sample))
				    let rootBuiltAgain = root.t4.t2Builder.instantiate().t5.anyT0Builder.instantiate().value
				    return [
				        root.t3Builder.instantiate(t1).t5 === sample,
				        rootBuiltAgain.t3Builder.instantiate(t1).t5 == nil,
				    ]
				}()
				""",
				count: 2,
			)
		}
	}

	/// Every other value of those mocks: the tests above read the one label alone.
	@Test(arguments: [UInt64(1), 21])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_buildsRecordedValues_whenLabelIsHiddenAtOneCallOnly(seed: UInt64) async throws {
		try await expectRecordedValues(
			of: seed == 21 ? "S21_Root0.mock()" : "S1_HiddenCallRoot.mock()",
			in: Self.rootsMocked(GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true)),
			.digest(of: "\(seed)", in: ["1": "df86abd4277fe4f1", "21": "294d56d44f8003c"]),
		)
	}

	/// Seed 3046's two remedied graphs, as in the test above.
	@Test(arguments: [0, 1])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_buildsRecordedValues_whenLabelIsHiddenAtOneCallOnlyInRemediedGraph(remedy: Int) async throws {
		let fixture = GraphFuzzerGenerator.fixture(forSeed: 3_046, storingEveryParameter: true)
		guard case let .rejected(diagnostics) = try await GraphFuzzerOracle.toolOutcome(of: fixture) else {
			Issue.record("Seed 3046's graph is accepted, so no remedy is applied")
			return
		}
		let remedies = GraphFuzzerRemedies.remedies(of: fixture, diagnostics: diagnostics)
		try #require(remedies.count == 2)
		try await expectRecordedValues(of: "S3046_T0.mock()", in: remedies[remedy].fixture, .digest(of: "\(remedy)", in: ["0": "abe592c9983bced6", "1": "cffa7ba5b9291132"]))
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private func expectRecordedValues(
		of mock: String,
		in fixture: GraphFuzzerFixture,
		_ expected: RecordedMockValues,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		try await RecordedMockValues.expect(
			expected,
			ofMocksIn: Dictionary(uniqueKeysWithValues: zip(fixture.fileNames, fixture.swiftFileContent)),
			probes: [DifferentialValueProbe(mock)],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// Expects `expression`, a list of `count` checks run against `fixture`'s generated code, to hold only `true`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private func expectAllTrue(
		in fixture: GraphFuzzerFixture,
		_ expression: String,
		count: Int,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: Dictionary(uniqueKeysWithValues: zip(fixture.fileNames, fixture.swiftFileContent)),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixture: fixture, generatedFiles: output.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixture: fixture, generatedFiles: [:]),
			probes: [DifferentialValueProbe(name: "checks", expression: expression, knownRightExpression: "[Bool](repeating: true, count: \(count))")],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	private static func rootsMocked(_ fixture: GraphFuzzerFixture) -> GraphFuzzerFixture {
		GraphFuzzerFixture(seed: fixture.seed, swiftFileContent: fixture.swiftFileContent.map {
			$0.replacingOccurrences(of: "@Instantiable(isRoot: true)\n", with: "@Instantiable(isRoot: true, generateMock: true)\n")
		})
	}
}
