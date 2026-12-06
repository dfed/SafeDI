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
import SafeDIToolLibrary
import Testing

/// The check of a seam's own root laid out from node records where its tree holds a filled call
/// (`NodeRecordsObservation.recordsFilledCallsInSeamTrees`): an approved difference such a root holds is judged on its
/// text alone (`ApprovedDifferences`), so a test compares what the two texts build too.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum FilledCallRecordsValueChecks {
	/// Generates `modules` once from their trees and once laying out every root node records accept, the records of filled
	/// calls in seams' own trees included; expects `root` to be laid out from its records with the approved differences
	/// `approvedEntries` and no other; and expects the code of the two runs to build the same values, in the same order,
	/// for `probes`. Each run's code is compiled, as every multi-module test's is.
	static func expectRecordsBuildTreesValues(
		modules: [ModuleFixture],
		root: String,
		approvedEntries: [Int],
		probes: [DifferentialValueProbe],
		filesToDelete: inout [URL],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let treeOutput = try await NodeRecordsChecks.$pinnedRecordsFilledCalls.withValue(false) {
			try await NodeRecordsObservation.$recordsFilledCallsInSeamTrees.withValue(false) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let recordsOutput = try await NodeRecordsChecks.$pinnedRecordsFilledCalls.withValue(true) {
			try await NodeRecordsObservation.$recordsFilledCallsInSeamTrees.withValue(true) {
				try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
					try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
						try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
					}
				}
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		// The run of a seam's module reports its root again where it lays it out from its tree, with nothing to compare.
		for await report in stream where report.root == root && report.isLaidOutFromNodeRecords {
			reports.append(report)
		}
		#expect(reports.count == 1, sourceLocation: sourceLocation)
		for report in reports {
			let outcome = NodeRecordsChecks.outcome(of: report)
			#expect(outcome.differences == [], sourceLocation: sourceLocation)
			#expect(outcome.approvedEntries == approvedEntries, sourceLocation: sourceLocation)
		}
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: recordsOutput, modules: modules),
			knownRight: DifferentialValuePath(output: treeOutput, modules: modules),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
