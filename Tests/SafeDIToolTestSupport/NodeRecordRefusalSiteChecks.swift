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

/// The sites at which node records refuse mock roots' worlds (`NodeRecordRefusalSiteObservation`), as a test reads them
/// and as a sweep writes them.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
public enum NodeRecordRefusalSiteChecks {
	/// Runs `body` with node records laying out mock roots, and making the records of filled calls where
	/// `recordsFilledCalls` holds (`NodeRecordsObservation.recordsFilledCalls`), and returns its output with every site
	/// that refused a mock root's world, each once, as `<root> <site id> <refusal> <file of the site>`, by root and then in the order the sites are
	/// declared. The `withValue` calls stay out of line and unoptimized, as `FulfillmentFoldChecks.comparing(_:)` says why.
	@inline(never) @_optimize(none)
	public static func layingOutMockRoots<Output>(
		recordsFilledCalls: Bool = false,
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [String]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordRefusalSiteReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(recordsFilledCalls || NodeRecordsObservation.recordsFilledCalls) {
				try await NodeRecordRefusalSiteObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await body(&filesMade)
				}
			}
		}
		continuation.finish()
		var reports = Set<NodeRecordRefusalSiteReport>()
		for await report in stream {
			reports.insert(report)
		}
		return (output, sorted(reports).map { "\($0.root) \($0.site.rawValue) \($0.site.refusalName) \($0.site.file)" })
	}

	/// Where `SAFEDI_REFUSAL_SITES_REPORT` names a file, appends to it a line for each site that refuses a mock root's world
	/// while `body` runs, the test, the root, the site's id and its file, so that a run of a suite counts the roots each
	/// site refuses. It records no issue. A run that names no file observes nothing.
	@inline(never) @_optimize(none)
	static func sweeping<Result>(_ body: () async throws -> Result) async rethrows -> Result {
		guard let reportPath = ProcessInfo.processInfo.environment["SAFEDI_REFUSAL_SITES_REPORT"] else {
			return try await body()
		}
		let testName = Test.current?.name ?? "unknown test"
		let enclosingObserver = NodeRecordRefusalSiteObservation.observer
		return try await NodeRecordRefusalSiteObservation.$observer.withValue(TaskLocalFunction { report in
			TreeForcerSweep.append("\(testName)\t\(report.root)\t\(report.site.rawValue)\t\(report.site.file)\n", toFileAt: reportPath)
			enclosingObserver?(report)
		}) {
			try await body()
		}
	}

	/// `reports` by root, then by the order the sites are declared.
	private static func sorted(_ reports: Set<NodeRecordRefusalSiteReport>) -> [NodeRecordRefusalSiteReport] {
		let siteOrder = Dictionary(uniqueKeysWithValues: NodeRecordRefusalSite.allCases.enumerated().map { ($1, $0) })
		return reports.sorted { lhs, rhs in
			if lhs.root != rhs.root {
				lhs.root < rhs.root
			} else {
				siteOrder[lhs.site, default: 0] < siteOrder[rhs.site, default: 0]
			}
		}
	}
}
