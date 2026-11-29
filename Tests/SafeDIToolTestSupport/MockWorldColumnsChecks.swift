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

/// A sweep of the mock worlds' columns (`MockWorldColumnsObservation`): where `SAFEDI_MOCK_WORLD_COLUMNS_REPORT` names a
/// file, each test's run lays its mock roots out from node records with the worlds' sharing on, and each module's
/// comparison of the worlds' joined answers with the worlds built whole is appended to it as a line: the test, the worlds
/// compared, the roots only the union of the worlds' twins refuses, and every difference. It records no issue, since
/// laying mocks out from node records moves no expected output only where the records accept every root; a difference is
/// a finding to report. A run that names no file compares nothing.
enum MockWorldColumnsChecks {
	static func sweeping<Result>(_ body: () async throws -> Result) async rethrows -> Result {
		guard let reportPath = ProcessInfo.processInfo.environment["SAFEDI_MOCK_WORLD_COLUMNS_REPORT"] else {
			return try await body()
		}
		let testName = Test.current?.name ?? "unknown test"
		let enclosingObserver = MockWorldColumnsObservation.comparesWorldBuiltWhole
		return try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await MockWorldColumnsObservation.$comparesWorldBuiltWhole.withValue(TaskLocalFunction { report in
					let line = "\(testName)\tworlds \(report.worldsCompared)\tunion twin refusals [\(report.unionTwinRefusals.joined(separator: ", "))]\tdifferences [\(report.differences.joined(separator: " | "))]\n"
					TreeForcerSweep.append(line, toFileAt: reportPath)
					enclosingObserver?(report)
				}) {
					try await body()
				}
			}
		}
	}
}
