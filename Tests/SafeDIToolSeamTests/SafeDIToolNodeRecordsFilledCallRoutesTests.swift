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

/// A filled seam call the world reaches on more than one route is laid out from node records on each, every route's records
/// made with the calls whose fills enclose it on that route (`FilledCallRecordsMemo.records(of:variant:in:)`).
struct SafeDIToolNodeRecordsFilledCallRoutesTests: ~Copyable {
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
	mutating func generate_laysOutFilledCallFromNodeRecords_whenTypeMakingCallIsBuiltUnderTwoParents() async throws {
		// `Root` builds `Screen` beneath `First`, which declares `token` by value, and beneath `Second`, which declares it
		// lazily, and each `Screen` calls `Host`, whose place `DefaultGadget` fills and which receives `token`: one call of
		// the world, reached as two variants, one handed the value and one the wrapper's instance.
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Token", declarations: []),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Received let token: Token", "@Instantiated let gadget: any Gadget"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: []),
				seamFixtureType(named: "Screen", declarations: ["@Instantiated let host: Host"]),
				seamFixtureType(named: "First", declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
				seamFixtureType(named: "Second", declarations: ["@Instantiated let token: LazilyInstantiated<Token>", "@Instantiated let screen: Screen"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFilledCallFromNodeRecords_whenTypeMakingCallInSendableFunctionIsBuiltUnderTwoParents() async throws {
		// As above, but `Screen` builds `Host` in a `@Sendable` function (`SendableInstantiator`), and `Second` declares
		// `token` as a `SendableLazilyInstantiated`, which that function can capture: the two `Screen`s share a shape whose
		// body holds the call inside the `@Sendable` function.
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Token", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Received let token: Token", "@Instantiated let gadget: any Gadget"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: []),
				seamFixtureType(named: "Screen", declarations: ["@Instantiated let host: SendableInstantiator<Host>"]),
				seamFixtureType(named: "First", declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
				seamFixtureType(named: "Second", declarations: ["@Instantiated let token: SendableLazilyInstantiated<Token>", "@Instantiated let screen: Screen"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFilledCallFromNodeRecords_whenOneRouteToCallIsInsideFillOfAnotherCallAndOneIsNot() async throws {
		// `Root` builds `Holder`, which declares `token` by value and builds `Screen`, beside `Host`, whose place
		// `DefaultGadget` fills; `DefaultGadget` declares `token` lazily and builds `Screen` too. So `Screen`'s call of
		// `Panel`, which receives `token`, is reached as two variants: inside the fill of `Root`'s call of `Host`, and
		// outside every fill.
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				"public protocol Widget {}",
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let gadget: any Gadget"]),
				seamFixtureType(named: "Token", declarations: []),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Received let token: Token", "@Instantiated let widget: any Widget"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Instantiated let token: LazilyInstantiated<Token>", "@Instantiated let innerScreen: Screen"]),
				seamFixtureType(named: "Holder", declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: []),
				seamFixtureType(named: "Screen", declarations: ["@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host", "@Instantiated let holder: Holder"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The node records reports of `modules`' roots, with records of filled calls on.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func reports(of modules: [ModuleFixture]) async throws -> [NodeRecordsReport] {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		_ = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return reports
	}
}
