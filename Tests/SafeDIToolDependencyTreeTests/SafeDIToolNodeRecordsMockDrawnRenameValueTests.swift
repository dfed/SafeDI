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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A drawn graph of screens that rename `service` only if available, whose mocks node records laid out with a function
/// that takes the rename as a parameter where the walk's copy of it captures the rename its block binds (approved mock
/// difference 68). The function is a cycle place that a second caller below the root's body enters, and its tree
/// receives a label only if available, so the records refuse the world (`onlyIfAvailableAnsweredApart`) and the mock
/// keeps the walk's text: this cell lays nothing out until the entered places carry each call's answers. Its value
/// oracle stays, to catch the layout coming back wrong when they do.
struct SafeDIToolNodeRecordsMockDrawnRenameValueTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutTheWalksText_whenDrawnScreensCyclePlaceIsEnteredByCallsThatMayAnswerTheRenameApart() async throws {
		// Seed 94 draws `Screen0`, whose mock builds `Screen3` beneath `Screen2`, which binds `renamedService`.
		var files = [String: String]()
		for (index, content) in SafeDIToolReceivedPropertiesByComponentTests.screensWithOnlyIfAvailableAliases(seed: 94).enumerated() {
			files["F\(index).swift"] = content
		}
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		// Each root's report is read here rather than checked against the tree's records: a cycle's functions, which the
		// walk nests, are written in the mock root's body.
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
			}
		}
		continuation.finish()
		filesToDelete += filesMade
		var screenReports = [NodeRecordsReport]()
		for await report in stream where report.root == "Screen0" {
			screenReports.append(report)
		}
		// The cycle's shared place takes each call's answer as its parameter, so the records lay the root out with the walk's text.
		#expect(screenReports.map(\.isLaidOutFromNodeRecords) == [true])
		let generatedFiles = try #require(output.generatedFiles)
		let walkGeneratedFiles = try #require(walkOutput.generatedFiles)
		#expect(generatedFiles["F0+SafeDIMock.swift"] == walkGeneratedFiles["F0+SafeDIMock.swift"])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: files, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: files, generatedFiles: walkGeneratedFiles),
			probes: ["Screen0.mock()", "Screen2.mock()", "Entry0.mock()", "Entry1.mock()"].map { DifferentialValueProbe($0) },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutTheWalksText_whenDrawnRelayOffEveryCycleIsCalledByCallsThatAnswerTheRenameApart() async throws {
		// Seed 22 draws `Relay`, off every cycle, which renames `renamedService` only if available and is built both where
		// `Screen0`'s rename of `service` is declared and where no declaration of `renamedService` is. `Relay`'s function
		// takes the label from each call as a parameter; the mock root's pin of it, which only says whether a receive only
		// if available is passed `nil`, keys the variant and carries no value, so it does not refuse the world.
		var files = [String: String]()
		for (index, content) in SafeDIToolReceivedPropertiesByComponentTests.screensWithOnlyIfAvailableAliases(seed: 22).enumerated() {
			files["F\(index).swift"] = content
		}
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
			}
		}
		continuation.finish()
		filesToDelete += filesMade
		var screenReports = [String: [Bool]]()
		for await report in stream where report.root == "Screen0" || report.root == "Screen1" {
			screenReports[report.root, default: []].append(report.isLaidOutFromNodeRecords)
		}
		#expect(screenReports == ["Screen0": [true], "Screen1": [true]])
		let generatedFiles = try #require(output.generatedFiles)
		let walkGeneratedFiles = try #require(walkOutput.generatedFiles)
		#expect(generatedFiles["F0+SafeDIMock.swift"] == walkGeneratedFiles["F0+SafeDIMock.swift"])
		#expect(generatedFiles["F1+SafeDIMock.swift"] == walkGeneratedFiles["F1+SafeDIMock.swift"])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: files, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: files, generatedFiles: walkGeneratedFiles),
			probes: ["Screen0.mock()", "Screen1.mock()", "Entry0.mock()", "Relay.mock()"].map { DifferentialValueProbe($0) },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
