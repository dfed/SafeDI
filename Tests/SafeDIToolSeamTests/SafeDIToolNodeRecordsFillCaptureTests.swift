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
import Testing
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Node records of filled calls (`NodeRecordsObservation.recordsFilledCalls`) refuse a fill whose `@Sendable` function may
/// capture a wrapper the fill binds that is not `Sendable` (`FillFacts.mayCaptureBoundWrapperInSendableFunction(in:)`), so
/// the root keeps its tree, whose check reports the capture: a root laid out from records builds none.
struct SafeDIToolNodeRecordsFillCaptureTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsRootOnItsTree_whenFillsSendableFunctionCapturesWrapperTheFillBinds() async {
		// `Panel`'s `api` is a place whose field `rowBuilder` is an `Instantiator`. `LiveApi` fills it and builds `Worker` in a
		// `@Sendable` function, and `Worker` receives `rowBuilder`, which the fill binds from the place and that function
		// cannot capture.
		let modules = SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Row", declarations: []),
				seamFixtureType(named: "Panel", declarations: ["@Instantiated let api: any Api"]),
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let rowBuilder: Instantiator<Row>", "@Instantiated let panel: Panel"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let workerBuilder: SendableInstantiator<Worker>"]),
				seamFixtureType(named: "Worker", declarations: ["@Received let rowBuilder: Instantiator<Row>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home"]),
			],
		)
		var thrownError: (any Error)?
		do {
			_ = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		} catch {
			thrownError = error
		}

		// Laid out from records, the root would build no tree, and nothing would report the capture.
		#expect("\(thrownError.map { "\($0)" } ?? "")".contains("cannot be received inside a `@Sendable` function"))
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
