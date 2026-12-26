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

/// Base corpus seeds whose mocks reach one variant from callers of two types, one of which sees a label received only if
/// available only hidden by a child it builds, while the other sees the label (`OnlyIfAvailableAnswers`, the merge of a
/// call's context). Each test compares what node records lay out with what the walk writes, so every mock here is laid out
/// from them.
@Suite(.mocksFromNodeRecords)
struct SafeDIToolGraphFuzzerHiddenAtOneCallTests {
	/// Seed 21's `S21_Root0` mock reaches such a variant on a cycle: the records give each function that reads the label
	/// a parameter for it (`labelsAnsweredPerCall`), which the hiding call passes `nil` and the other call its declaration,
	/// so the records lay the mock out as the walk writes it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_laysOutFunctionsTakingLabel_whenCallersOfTwoTypesSeeLabelOnlyIfAvailableOneOnlyHidden() async throws {
		let fixture = Self.rootsMocked(GraphFuzzerGenerator.fixture(forSeed: 21))
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let files = Self.files(of: fixture)
		let walk = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (laidOut, refusals) = try await Self.withShipSet {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(refusals["S21_Root0", default: []].isEmpty, "\(refusals)")
		let mockFile = "S21_Root0+SafeDIMock.swift"
		#expect(laidOut.mockFiles[mockFile] != nil)
		#expect(laidOut.mockFiles[mockFile] == walk.mockFiles[mockFile])
	}

	/// Seed 1 draws `HiddenCallRoot`'s tree (`addingSubtreeSeeingRedeclaredLabelApart`): `HiddenCallSecond` declares
	/// `hiddenCallHolder` again, so the facts' reads of it hold none of the label, though its call hides the mock root's
	/// from the badge the holder builds. The holder's one function takes the label as a parameter, which
	/// `HiddenCallSecond`'s call passes `nil`, as the walk does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_laysOutHolderTakingLabelAsParameter_whenDrawnSubtreeSeesLabelItsCallerDeclaresAgainApart() async throws {
		let fixture = GraphFuzzerGenerator.fixture(forSeed: 1)
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let files = Self.files(of: fixture)
		let walk = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (laidOut, _) = try await Self.withShipSet {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let mockFile = "S1_HiddenCallRoot+SafeDIMock.swift"
		#expect(laidOut.mockFiles[mockFile]?.contains("__safeDI_hiddenCallHolderBuilder(hiddenCallHolder: nil, safeDIOverrides: safeDIOverrides.hiddenCallHolder)") == true)
		#expect(laidOut.mockFiles[mockFile] == walk.mockFiles[mockFile])
	}

	/// Seed 2902's `T3` mock reaches a variant on a cycle whose callee's tree reads no label one call sees hidden from
	/// above, which a place of that tree declares before any read: the callee is passed none, so where its one function is
	/// written changes nothing, and the records lay the mock out as the walk writes it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_laysOutCycleCalleeReadingNoHiddenLabel_whenOneCallerSeesLabelOnlyHidden() async throws {
		let fixture = GraphFuzzerGenerator.fixture(forSeed: 2_902)
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let files = Self.files(of: fixture)
		let walk = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (laidOut, refusals) = try await Self.withShipSet {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(refusals["S2902_T3"] == [], "\(refusals)")
		let mockFile = "S2902_T3+SafeDIMock.swift"
		#expect(laidOut.mockFiles[mockFile] != nil)
		#expect(laidOut.mockFiles[mockFile] == walk.mockFiles[mockFile])
	}

	/// The value the refusal keeps: an override of `t3`, which the root's own `T0` reads, never reaches the `T0` that
	/// `T1`'s `t3` builds, which sees `t3` still being built, so production passes it `nil`; on every lap of `T1`'s cycle.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_passesNilBeneathHidingChildOnEveryLap_whenOverrideSetsLabelOneCallerSeesOnlyHidden() async throws {
		let fixture = Self.rootsMocked(GraphFuzzerGenerator.fixture(forSeed: 21, storingEveryParameter: true))
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let files = Self.files(of: fixture)
		let walk = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (laidOut, _) = try await Self.withShipSet {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let laps = """
		{ () -> Any in
		    let sample = S21_T3(t3_S21_T3: S21_Leaf(), t0Builder: Instantiator<S21_T0> { S21_T0(t3: nil) }, t6BuilderAlias: nil)
		    let root = S21_Root0.mock(safeDIOverrides: .init(t3: sample))
		    let lap1 = root.t1Builder.instantiate()
		    let lap1T5 = lap1.anyT5Builder.instantiate(S21_T2(t1: lap1, t3_S21_T3: S21_Leaf(), anyT4Builder: differentialValueSample(ErasedInstantiator<(), S21_AnyT4> { fatalError() }))).value
		    let lap2 = lap1T5.t1Builder.instantiate()
		    let lap2T5 = lap2.anyT5Builder.instantiate(S21_T2(t1: lap2, t3_S21_T3: S21_Leaf(), anyT4Builder: differentialValueSample(ErasedInstantiator<(), S21_AnyT4> { fatalError() }))).value
		    let lap3 = lap2T5.t1Builder.instantiate()
		    return (sample: sample, rootT0: root.t0Builder.instantiate(), lap1: lap1, lap1T0: lap1.t3.t0Builder.instantiate(), lap1T5: lap1T5, lap2: lap2, lap2T0: lap2.t3.t0Builder.instantiate(), lap3: lap3, lap3T0: lap3.t3.t0Builder.instantiate())
		}()
		"""
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixture: fixture, generatedFiles: laidOut.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixture: fixture, generatedFiles: walk.generatedFiles ?? [:]),
			probes: [DifferentialValueProbe(name: "laps", expression: laps)],
			filesToDelete: &filesToDelete,
		)
	}

	/// Seed 3046's graph is rejected, and each remedy its error states makes a graph whose `S3046_T3`, received only if
	/// available `t5`, is built from `S3046_T0`'s mock both where the mock's override of `t5` is seen and beneath the
	/// `S3046_T5` being built, where the walk passes `nil`. `S3046_T0`, built again there, and `S3046_T3`, which it builds,
	/// each take `t5` as a parameter, which the hidden call passes `nil` and the other the mock's `t5`: the laid-out mocks
	/// build the walk's values.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_buildsWalksValues_whenFunctionReadsLabelHiddenAtOneCallOfFunctionAboveItInRemediedGraph() async throws {
		let fixture = GraphFuzzerGenerator.fixture(forSeed: 3_046, storingEveryParameter: true)
		guard case let .rejected(diagnostics) = try await GraphFuzzerOracle.toolOutcome(of: fixture) else {
			Issue.record("Seed 3046's graph is accepted, so no remedy is applied")
			return
		}
		let remedies = GraphFuzzerRemedies.remedies(of: fixture, diagnostics: diagnostics)
		#expect(remedies.map(\.kind) == [.removeReceive, .receiveOptionallyIfAvailable])
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		for remedy in remedies {
			let files = Self.files(of: remedy.fixture)
			let walk = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			let (laidOut, refusals) = try await Self.withShipSet {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
			#expect(refusals["S3046_T0", default: []].isEmpty, "\(remedy.kind): \(refusals)")
			let generatedFiles = laidOut.generatedFiles ?? [:]
			try await expectDifferentialValuesAgree(
				feature: DifferentialValuePath(fixture: remedy.fixture, generatedFiles: generatedFiles),
				knownRight: DifferentialValuePath(fixture: remedy.fixture, generatedFiles: walk.generatedFiles ?? [:]),
				probes: remedy.fixture.differentialValueProbes(generatedFiles: generatedFiles),
				filesToDelete: &filesToDelete,
			)
		}
	}

	private static func rootsMocked(_ fixture: GraphFuzzerFixture) -> GraphFuzzerFixture {
		GraphFuzzerFixture(seed: fixture.seed, swiftFileContent: fixture.swiftFileContent.map {
			$0.replacingOccurrences(of: "@Instantiable(isRoot: true)\n", with: "@Instantiable(isRoot: true, generateMock: true)\n")
		})
	}

	private static func files(of fixture: GraphFuzzerFixture) -> [String: String] {
		Dictionary(uniqueKeysWithValues: zip(fixture.fileNames, fixture.swiftFileContent))
	}

	/// `body`'s result under the switches 2.4.6 ships (mock roots laid out, mock worlds shared, homes, filled calls), with
	/// every refusal each mock root's world holds, by root.
	private static func withShipSet<Result>(_ body: () async throws -> Result) async throws -> (Result, [String: [String]]) {
		let (reportStream, reportContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let result = try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
			try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
				try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
					try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { reportContinuation.yield($0) }) {
						try await body()
					}
				}
			}
		}
		reportContinuation.finish()
		var refusals = [String: [String]]()
		for await report in reportStream where report.isMockRoot {
			refusals[report.root, default: []] += report.everyRefusal
		}
		return (result, refusals)
	}
}
