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

/// A root whose world holds a fill is drawn from its world's facts (`TypeFactsDOT`): a fill is drawn as the property it
/// fills, beneath the call, in the order the call builds it, and a call inside a fill that passes a fill of a call above it
/// on draws no edge for it, as 2.4.5's tree drew them.
struct SafeDIToolSeamFillDOTTests: ~Copyable {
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
	mutating func generate_drawsFillBeneathCall_whenCallerFillsSeamsPlace() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: SafeDIToolSeamBuilderParameterTests.modules(
				feature: [
					"public protocol Api {}",
					seamFixtureType(named: "Token", declarations: []),
					seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let token: Token"]),
				],
				app: [
					seamFixtureType(named: "Row", declarations: []),
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let row: Row"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home"]),
				],
			),
			integration: .moduleInfo,
			writesDOTTrees: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.dotTree == """
		graph SafeDI {
		    ranksep=2
		    Root -- "home: Home"
		    "home: Home" -- "api: any Api"
		    "api: any Api" -- "row: Row"
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_drawsNestedFillBeneathFill_whenFillCallsSeamCallerFillsToo() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: SafeDIToolSeamBuilderParameterTests.modules(
				feature: [
					"public protocol Api {}",
					"public protocol Gadget {}",
					seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let gadget: any Gadget"]),
					seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let api: any Api"]),
				],
				app: [
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: []),
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let panel: Panel"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home"]),
				],
			),
			integration: .moduleInfo,
			writesDOTTrees: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.dotTree == """
		graph SafeDI {
		    ranksep=2
		    Root -- "home: Home"
		    "home: Home" -- "api: any Api"
		    "api: any Api" -- "panel: Panel"
		    "panel: Panel" -- "gadget: any Gadget"
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_drawsNoEdgeForFillPassedOn_whenFillCallsSeamThatPassesEnclosingCallsPlacesUp() async throws {
		// `LiveApi`, the fill of `Inner`'s `api`, builds `Shell`, which calls `Inner` again and passes both its places up: the
		// call of `Shell` passes on both fills of the call of `Inner` above it, by name, so it draws neither.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: SafeDIToolSeamBuilderParameterTests.modules(
				feature: [
					"public protocol Api {}",
					"public protocol Gadget {}",
					seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let gadget: any Gadget"]),
					seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let innerBuilder: Instantiator<Inner>"]),
				],
				app: [
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: []),
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let shellBuilder: Instantiator<Shell>"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let inner: Inner"]),
				],
			),
			integration: .moduleInfo,
			writesDOTTrees: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.dotTree == """
		graph SafeDI {
		    ranksep=2
		    Root -- "inner: Inner"
		    "inner: Inner" -- "api: any Api"
		    "inner: Inner" -- "gadget: any Gadget"
		    "api: any Api" -- "shellBuilder: Instantiator<Shell>"
		}
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
