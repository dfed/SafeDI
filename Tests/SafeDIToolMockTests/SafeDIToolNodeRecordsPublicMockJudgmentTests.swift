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

/// A public mock root laid out from its records fails the check of node records only where its callers or its values
/// would see a change (`NodeRecordsChecks.outcomeJudgingMockText`): each test mutates the records' whole text of one
/// public mock and reads the judgment.
struct SafeDIToolNodeRecordsPublicMockJudgmentTests: ~Copyable {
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
	mutating func outcomeJudgingMockText_fails_whenPublicMockDropsAnOverride() async throws {
		let report = try await holdersWholeTextReport()
		let texts = try #require(report.comparedTexts)
		// `Grand` is built whatever `safeDIOverrides.grand` says: the text still compiles, and only the run under that
		// override tells it apart.
		let mutated = try #require(Self.droppingOverride(named: "grand", in: texts.nodeRecords))
		#expect(NodeRecordsChecks.outcomeJudgingMockText(of: report).differences.isEmpty)
		let judgment = NodeRecordsChecks.outcomeJudgingMockText(of: Self.report(report, withRecordsText: mutated))
		// The report's own line that the texts differ, then the proof's verdict.
		#expect(judgment.differences.dropLast() == report.differences[...])
		#expect(judgment.differences.last?.hasPrefix("the mock proof: DIFFERENT") == true, "Unexpected judgment \(judgment.differences)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func outcomeJudgingMockText_passes_whenPublicMockDiffersOnlyInTextNoCallerReads() async throws {
		let report = try await holdersWholeTextReport()
		let texts = try #require(report.comparedTexts)
		// The private storage declares its field `var`: no caller reads it, and every value is the same.
		let mutated = try #require(Self.storageFieldDeclaredVar(in: texts.nodeRecords))
		let mutatedReport = Self.report(report, withRecordsText: mutated)
		#expect(NodeRecordsChecks.outcomeJudgingMockText(of: mutatedReport).differences.isEmpty)
		// The same texts compared whole differ: the judgment passes them because the root is a public mock's.
		#expect(MockProgramComparison.compare(records: (mutated, []), walk: (texts.tree, [])) != .equal)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func outcomeJudgingMockText_fails_whenPublicMockChangesAFieldCallersRead() async throws {
		let report = try await holdersWholeTextReport()
		let texts = try #require(report.comparedTexts)
		// The public field `child` loses its default: a caller that leaves it out no longer compiles.
		let field = "child: __safeDI_Child_MockConfiguration = .init()"
		#expect(texts.nodeRecords.components(separatedBy: field).count == 2)
		let mutated = texts.nodeRecords.replacingOccurrences(of: field, with: "child: __safeDI_Child_MockConfiguration")
		let judgment = NodeRecordsChecks.outcomeJudgingMockText(of: Self.report(report, withRecordsText: mutated))
		#expect(judgment.differences.dropLast() == report.differences[...])
		#expect(judgment.differences.last?.hasPrefix("the mock proof: DIFFERENT: the extensions declare") == true, "Unexpected judgment \(judgment.differences)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func outcomeJudgingMockText_fails_whenPublicMockNarrowsTheTwinOtherModulesCall() async throws {
		let report = try await holdersWholeTextReport()
		let texts = try #require(report.comparedTexts)
		// The `__safeDI_mock` twin another module's generated code calls loses `public`: every value is the same, and that
		// module no longer compiles.
		let twin = "public static func __safeDI_mock("
		#expect(texts.nodeRecords.components(separatedBy: twin).count == 2)
		let mutated = texts.nodeRecords.replacingOccurrences(of: twin, with: "static func __safeDI_mock(")
		let judgment = NodeRecordsChecks.outcomeJudgingMockText(of: Self.report(report, withRecordsText: mutated))
		#expect(judgment.differences.dropLast() == report.differences[...])
		#expect(judgment.differences.last?.hasPrefix("the mock proof: DIFFERENT: the extensions declare") == true, "Unexpected judgment \(judgment.differences)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The report of the whole public mock of `Holder` laid out from its records, which hands `__safeDI_child` its
	/// configuration where the walk reads `safeDIOverrides.child` in place (numbered difference 48), so the two texts
	/// differ and are reported.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func holdersWholeTextReport() async throws -> NodeRecordsReport {
		let fixture = [
			"""
			@Instantiable(generateMock: .public)
			public struct Holder: Instantiable {
			    public init(child: Child) {
			        self.child = child
			    }

			    @Instantiated let child: Child
			}
			""",
			"""
			@Instantiable
			public struct Child: Instantiable {
			    public init(grand: Grand) {
			        self.grand = grand
			    }

			    @Instantiated let grand: Grand
			}
			""",
			"""
			@Instantiable
			public struct Grand: Instantiable {
			    public init() {}
			}
			""",
		]
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		_ = try await NodeRecordsChecks.$wholeMockTextObserver.withValue(TaskLocalFunction { report, _, _ in
			continuation.yield(report)
		}) {
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
				try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		#expect(reports.map(\.root) == ["Holder"])
		#expect(reports.map(\.isPublicMockRoot) == [true])
		return try #require(reports.first)
	}

	private static func report(_ report: NodeRecordsReport, withRecordsText recordsText: String) -> NodeRecordsReport {
		var mutated = report
		mutated.comparedTexts = report.comparedTexts.map { NodeRecordsComparedTexts(tree: $0.tree, nodeRecords: recordsText) }
		return mutated
	}

	/// `text` with its one read of `safeDIOverrides.<name>` replaced by what it builds where the override is absent, or
	/// `nil` where `text` reads it other than once.
	private static func droppingOverride(named name: String, in text: String) -> String? {
		let pattern = try! NSRegularExpression(pattern: #"if let safeDIBuilder = safeDIOverrides\."# + name + #" \{ [^{}]+ \} else \{ ([^{}]+) \}"#)
		let range = NSRange(text.startIndex..., in: text)
		guard pattern.numberOfMatches(in: text, range: range) == 1 else { return nil }
		return pattern.stringByReplacingMatches(in: text, range: range, withTemplate: "$1")
	}

	/// `text` with the field its private storage class keeps, `child`, declared `var` where it is `let`, or `nil` where
	/// `text` declares that field other than once.
	private static func storageFieldDeclaredVar(in text: String) -> String? {
		let field = "let child: __safeDI_Child_MockConfiguration\n"
		guard text.components(separatedBy: field).count == 2 else { return nil }
		return text.replacingOccurrences(of: field, with: "var child: __safeDI_Child_MockConfiguration\n")
	}
}
