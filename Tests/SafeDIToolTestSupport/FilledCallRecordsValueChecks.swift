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

/// The check of a seam's own root laid out from node records where it holds a filled call: an approved difference such a
/// root holds is judged on its text alone (`ApprovedDifferences`), so a test compares what its code builds too, with what
/// the same types build inline, as the graph fuzzer's value oracle judges a seam (`GraphFuzzerFixture.withoutSeams`).
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum FilledCallRecordsValueChecks {
	/// Generates `modules` once with no type declared as a seam, so that every tree is built inline, and once as they are;
	/// expects `root` to be laid out from its node records with the approved differences `approvedEntries` and no other;
	/// and expects the code of the two runs to build the same values, in the same order, for `probes`. Each run's code is
	/// compiled, as every multi-module test's is.
	static func expectRecordsBuildInlineValues(
		modules: [ModuleFixture],
		root: String,
		approvedEntries: [Int],
		probes: [DifferentialValueProbe],
		filesToDelete: inout [URL],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let inlineModules = modules.map(\.withoutSeams)
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let recordsOutput = try await NodeRecordsChecks.$pinnedRecordsFilledCalls.withValue(true) {
			try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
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
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}

extension ModuleFixture {
	/// The module with no type declared as a seam, so that the trees of the modules that build its types build them inline,
	/// as `GraphFuzzerFixture.withoutSeams` makes a graph's known-right build.
	fileprivate var withoutSeams: ModuleFixture {
		func inline(_ content: String) -> String {
			content
				.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true, ", with: "@Instantiable(")
				.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)", with: "@Instantiable")
		}
		return ModuleFixture(
			name: name,
			packageName: packageName,
			swiftFileContent: swiftFileContent.map(inline),
			swiftFileContentByFilePath: swiftFileContentByFilePath.mapValues(inline),
			dependencies: dependencies,
			isCheckoutPackage: isCheckoutPackage,
			activeCompilationConditions: activeCompilationConditions,
			buildSettingArguments: buildSettingArguments,
			verificationCompilationConditions: verificationCompilationConditions,
			mockConditionalCompilation: mockConditionalCompilation,
			deletesSwiftFilesAfterRunning: deletesSwiftFilesAfterRunning,
			omitsModuleName: omitsModuleName,
			omitsPackageName: omitsPackageName,
			isReleaseConfiguration: isReleaseConfiguration,
			runsSafeDI: runsSafeDI,
			compilerSettings: compilerSettings,
		)
	}
}
