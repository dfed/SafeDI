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

/// A sweep of how each mock root's world was built (`MockWorldSharingObservation`): where `SAFEDI_MOCK_WORLDS_BUILT_REPORT`
/// names a file, each module's sharing report is appended to it, a line per mock root and a line for the module, each
/// opening with the test's name, so that a census of node records (`NodeRecordsChecks`) can read beside each mock root's
/// row whether its world was laid out from its top graph and rows, built whole, or built twice. It records no issue: a
/// world built whole is a count to drive to zero, not a failure. Sharing must be on for any world to be laid out from its
/// top graph (`SAFEDI_NODE_RECORDS_SHARE_MOCK_WORLDS`); with it off every world is built whole for want of rows.
///
/// A mock root's line holds the test, the mocked type and one of:
/// - `top graph`: the world built its top graph and took rows (`MockWorldSharingReport.World.builtWholeReason` is `nil`);
/// - `built twice`: the pre-pass decided the world clean and named its root from its top graph, then the records of that
///   clean world refused it and it was built whole after all (`cleanRecordsRefused`);
/// - `built whole: <reason>`: any other `MockWorldSharingReport.BuiltWholeReason`.
///
/// The module's line holds the test, `(module)`, and the report's counts of clean roots laid out from their world built
/// whole after all and of clean worlds laid out again whole, which a census adds to the roots built twice.
enum MockWorldsBuiltChecks {
	static func sweeping<Result>(_ body: () async throws -> Result) async rethrows -> Result {
		guard let reportPath = ProcessInfo.processInfo.environment["SAFEDI_MOCK_WORLDS_BUILT_REPORT"] else {
			return try await body()
		}
		let testName = Test.current?.name ?? "unknown test"
		let enclosingObserver = MockWorldSharingObservation.observer
		return try await MockWorldSharingObservation.$observer.withValue(TaskLocalFunction { report in
			append(lines(of: report, testName: testName), toFileAt: reportPath)
			enclosingObserver?(report)
		}) {
			try await body()
		}
	}

	/// The report's lines, each ending in a newline.
	static func lines(of report: MockWorldSharingReport, testName: String) -> String {
		var text = ""
		for world in report.worlds {
			text += "\(testName)\t\(world.mockedType)\t\(state(of: world))\n"
		}
		text += "\(testName)\t(module)\tclean world fallbacks \(report.cleanWorldFallbackCount)\tlaid out again whole \(report.worldsLaidOutAgainWholeCount)\n"
		return text
	}

	/// How `world` was built, as its line spells it.
	static func state(of world: MockWorldSharingReport.World) -> String {
		switch world.builtWholeReason {
		case .none:
			"top graph"
		case .cleanRecordsRefused:
			"built twice"
		case let .some(reason):
			"built whole: \(reason.rawValue)"
		}
	}

	/// Appends `text` to the file at `path` in one write to a descriptor opened for appending, so that the lines of tests
	/// running at once do not interleave, as a line of a few hundred bytes reaches a local file whole.
	private static func append(_ text: String, toFileAt path: String) {
		let descriptor = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
		guard descriptor >= 0 else { return }
		defer { close(descriptor) }
		let bytes = Array(text.utf8)
		_ = bytes.withUnsafeBufferPointer { write(descriptor, $0.baseAddress, $0.count) }
	}
}
