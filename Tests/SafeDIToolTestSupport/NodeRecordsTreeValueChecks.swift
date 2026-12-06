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

/// The check of a root laid out from node records whose records differ from its tree's in text alone, which no unit
/// test judges: what the two texts build is compared instead, the tree's from a run that keeps every root's tree
/// (`NodeRecordsObservation.keepsEveryTree`), and so lays the root out from it.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum NodeRecordsTreeValueChecks {
	/// Generates `fixture`, a stamp of creation added to every type it declares, once laying out every root node records
	/// accept and once from every root's tree; expects `root` to be laid out from its node records in the first; and
	/// expects what `probes` build from the two runs' code to be alike: the same values, identities and creation order.
	static func expectRecordsBuildTheTreesValues(
		of fixture: [String],
		root: String,
		probes: [DifferentialValueProbe],
		filesToDelete: inout [URL],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		try await expectRecordsBuildTheTreesValues(of: ["\(root).swift": stamped(fixture.joined(separator: "\n") + "\n")], root: root, probes: probes, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
	}

	/// As above, over fixture files already stamped, and with the comparison's `limits`.
	static func expectRecordsBuildTheTreesValues(
		of fixtureFiles: [String: String],
		root: String,
		probes: [DifferentialValueProbe],
		limits: DifferentialValueLimits = DifferentialValueLimits(),
		filesToDelete: inout [URL],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let (report, recordsOutput) = try await laidOutReportAndOutput(of: fixtureFiles, root: root, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		#expect(report.isLaidOutFromNodeRecords, "\(root) is not laid out from its node records", sourceLocation: sourceLocation)
		let recordsFiles = try #require(recordsOutput.generatedFiles, sourceLocation: sourceLocation)
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, keepsEveryTree: true)
		let treeFiles = try #require(treeOutput.generatedFiles, sourceLocation: sourceLocation)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: recordsFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: treeFiles),
			probes: probes,
			limits: limits,
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records’ code builds other values than the tree’s for \(difference)\n\(comparison.report)", sourceLocation: sourceLocation)
		}
	}

	/// The report of `root` and the run's output, where the generation of `fixtureFiles` lays out every root node records
	/// accept; expects node records to refuse `root` nothing.
	static func laidOutReportAndOutput(of fixtureFiles: [String: String], root: String, filesToDelete: inout [URL], sourceLocation: SourceLocation = #_sourceLocation) async throws -> (report: NodeRecordsReport, output: TestOutput) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let output = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.root == root && !report.isMockRoot {
			reports.append(report)
		}
		#expect(reports.map(\.refusal) == [nil], sourceLocation: sourceLocation)
		let report = try #require(reports.first, sourceLocation: sourceLocation)
		return (report, output)
	}

	/// `fixture` with a creation stamp on every type it declares, drawn from one counter.
	static func stamped(_ fixture: String) -> String {
		fixture.replacingOccurrences(of: "\n}\n", with: "\n    let differentialValueCreationStamp = Stamps.next()\n}\n") + "\n" + DifferentialValueCreationStamp.counterDeclaration(named: "Stamps") + "\n"
	}
}
