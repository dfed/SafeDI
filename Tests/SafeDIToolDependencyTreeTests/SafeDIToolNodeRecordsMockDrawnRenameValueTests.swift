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

/// Mocks whose cycle place a second caller below the root's body enters, where the place's tree receives a label only if
/// available: the records check each later place against what its caller sees (`labelsPassedNilByLaterPlace`), and lay
/// the root out where the one place answers every caller as the walk does, which each cell's value oracle checks.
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
	mutating func mock_keepsPathKeysBody_whenDrawnScreensCyclePlaceIsEnteredByCallsThatMayAnswerTheRenameApart() async throws {
		// Seed 94 draws `Screen0`, whose mock builds `Screen3` beneath `Screen2`, which binds `renamedService`. Its records
		// answer each call of the cycle place as the walk does; the root keeps the path key's body only because a rename
		// there reads a cycle parameter (`TypeKeyLayout`'s rename rule), never `onlyIfAvailableAnsweredApart`.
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
		#expect(screenReports.map(\.refusal) == ["notLaidOut"])
		let generatedFiles = try #require(output.generatedFiles)
		let walkGeneratedFiles = try #require(walkOutput.generatedFiles)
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
	mutating func mock_laysOutRootFromNodeRecords_whenLaterCallerOfDrawnCyclePlaceDeclaresLabelTheFirstCallSeesStillBeingBuilt() async throws {
		// Base seed 3502 draws `S3502_T1`, whose mock first enters the cycle of its `T2` place while `anyT0Builder` is still
		// being built, and enters it again beneath a place that declares it: the place's one function takes `anyT0Builder`,
		// which the first call passes `nil` and the later call its own declaration, as the walk passes each.
		var files = [String: String]()
		for (index, content) in GraphFuzzerGenerator.fixture(forSeed: 3_502).swiftFileContent.enumerated() {
			files["F\(index).swift"] = content
		}
		let walkOutput = try await NodeRecordsObservation.$laysOutMockRoots.withValue(false) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
			}
		}
		continuation.finish()
		filesToDelete += filesMade
		var rootReports = [NodeRecordsReport]()
		for await report in stream where report.root == "S3502_T1" {
			rootReports.append(report)
		}
		#expect(rootReports.map(\.refusal) == [nil])
		let generatedFiles = try #require(output.generatedFiles)
		let walkGeneratedFiles = try #require(walkOutput.generatedFiles)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: files, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: files, generatedFiles: walkGeneratedFiles),
			probes: [DifferentialValueProbe("S3502_T1.mock()")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// `First` builds `Page` in an `Instantiator` and `Second` builds it as a constant, and `Page` builds itself again and
	/// receives `value` only if available, which nothing in the mock declares: both callers read the mock root's own
	/// override, so the one place answers both (a real adopter's shape).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootFromNodeRecords_whenCyclePlacesCallersAnswerOnlyIfAvailableLabelAlike() async throws {
		let refusals = try await rootRefusalsAndValueDifferences(of: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
				public init(firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>) { self.firstBuilder = firstBuilder; self.secondBuilder = secondBuilder }
				@Instantiated let firstBuilder: Instantiator<First>
				@Instantiated let secondBuilder: Instantiator<Second>
			}

			@Instantiable
			public final class First: Instantiable {
				public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
				@Instantiated let pageBuilder: Instantiator<Page>
			}

			@Instantiable
			public final class Second: Instantiable {
				public init(page: Page) { self.page = page }
				@Instantiated let page: Page
			}

			@Instantiable
			public final class Page: Instantiable {
				public init(pageBuilder: Instantiator<Page>, value: Value?) { self.pageBuilder = pageBuilder; self.value = value }
				@Instantiated let pageBuilder: Instantiator<Page>
				@Received(onlyIfAvailable: true) let value: Value?
			}

			@Instantiable
			public final class Value: Instantiable {
				public init() {}
			}
		""")
		#expect(refusals.refusals == [nil])
		#expect(refusals.valueDifferences == [])
	}

	/// `First` declares `value`, which `Page` receives only if available, and `Second` does not: the calls of `Page`'s cycle
	/// answer `value` apart, so the root stays on the tree.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsRootOnTree_whenCyclePlacesCallersAnswerOnlyIfAvailableLabelApart() async throws {
		let refusals = try await rootRefusalsAndValueDifferences(of: """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
				public init(first: First, second: Second) { self.first = first; self.second = second }
				@Instantiated let first: First
				@Instantiated let second: Second
			}

			@Instantiable
			public struct First: Instantiable {
				public init(value: Value, pageBuilder: Instantiator<Page>) { self.value = value; self.pageBuilder = pageBuilder }
				@Instantiated let value: Value
				@Instantiated let pageBuilder: Instantiator<Page>
			}

			@Instantiable
			public struct Second: Instantiable {
				public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
				@Instantiated let pageBuilder: Instantiator<Page>
			}

			@Instantiable
			public struct Page: Instantiable {
				public init(value: Value?, detailBuilder: Instantiator<Detail>) { self.value = value; self.detailBuilder = detailBuilder }
				@Received(onlyIfAvailable: true) let value: Value?
				@Instantiated let detailBuilder: Instantiator<Detail>
			}

			@Instantiable
			public struct Detail: Instantiable {
				public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
				@Instantiated let pageBuilder: Instantiator<Page>
			}

			@Instantiable
			public struct Value: Instantiable {
				public init() {}
			}
		""")
		#expect(refusals.refusals == ["onlyIfAvailableAnsweredApart"])
	}

	// MARK: Private

	/// The refusals reported for `Root`'s mock, and the differences between its values laid out from node records and by
	/// the walk, where compile verification is on.
	private mutating func rootRefusalsAndValueDifferences(of source: String) async throws -> (refusals: [String?], valueDifferences: [String]) {
		let files = ["F0.swift": source]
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
		var refusals = [String?]()
		for await report in stream where report.root == "Root" {
			refusals.append(report.refusal)
		}
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: files, generatedFiles: try #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: files, generatedFiles: try #require(walkOutput.generatedFiles)),
			probes: [DifferentialValueProbe("Root.mock()")],
			filesToDelete: &filesToDelete,
		)
		return (refusals, comparison.map { $0.differences.isEmpty ? [] : ["\($0.report)"] } ?? [])
	}

	private var filesToDelete: [URL]
}
