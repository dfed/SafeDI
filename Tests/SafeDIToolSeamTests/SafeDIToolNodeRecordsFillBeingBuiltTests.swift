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

/// A record beneath a fill reads what the fill's tree reads: the fields the fill binds, then the seam's path, whose
/// properties are still being built, then the caller's scope at the call (`NodeRecords+OnlyIfAvailable.swift`).
struct SafeDIToolNodeRecordsFillBeingBuiltTests: ~Copyable {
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

	@Test(arguments: [
		(hole: "@Instantiated let part: any Gadget", receive: "@Received(onlyIfAvailable: true) let part: (any Gadget)?"),
		(hole: "@Instantiated let part: any Gadget", receive: #"@Received(fulfilledByDependencyNamed: "part", ofType: (any Gadget).self, onlyIfAvailable: true) let renamed: (any Gadget)?"#),
		(hole: "@Instantiated let part: LazilyInstantiated<any Gadget>", receive: "@Received(onlyIfAvailable: true) let part: (any Gadget)?"),
		(hole: "@Instantiated let part: LazilyInstantiated<any Gadget>", receive: "@Received(onlyIfAvailable: true) let part: LazilyInstantiated<any Gadget>?"),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFillFromNodeRecords_whenFillsTreeReceivesHolesOwnPropertyOnlyIfAvailable(hole: String, receive: String) async throws {
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget: Sendable {}",
				seamFixtureType(named: "Host", isSeam: true, declarations: [hole]),
			],
			app: [
				seamFixtureType(named: "Kid", declarations: [receive], conformances: ", @unchecked Sendable"),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Instantiated let kid: Kid"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFillFromNodeRecords_whenFillsTreeReceivesOnlyIfAvailableValueTheFillBinds() async throws {
		// `Host` builds `token` before its hole `part`, so the fill of `part` binds `token` from the place's values, and
		// `Kid`, built in the fill's tree, receives it only if available: the fill's own declaration answers the read.
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget: Sendable {}",
				seamFixtureType(named: "Token", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let token: Token", "@Instantiated let part: any Gadget"]),
			],
			app: [
				seamFixtureType(named: "Kid", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"], conformances: ", @unchecked Sendable"),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Instantiated let kid: Kid"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFillFromNodeRecords_whenFillReadsLazyWrapperItTakesOptionallyOnlyIfAvailable(rootDeclaresToken: Bool) async throws {
		// `Desk` binds `token` lazily before it builds `Model`, whose place `DefaultUserService` fills reading `token` only if
		// available, and `Office` builds `Model` beside `Desk` too: the fill takes the wrapper optionally, `Desk`’s on its
		// route and `Root`’s value wrapped, or `nil`, on the other, and reads its instance through the optional.
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol UserService {}",
				seamFixtureType(named: "Token", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Model", declarations: ["@Instantiated let userService: any UserService"]),
				seamFixtureType(named: "Desk", declarations: ["@Instantiated let token: LazilyInstantiated<Token>", "@Instantiated let model: Model"]),
				seamFixtureType(named: "Office", isSeam: true, declarations: ["@Instantiated let desk: Desk", "@Instantiated let model: Model"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultUserService", fulfilling: "UserService", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: (rootDeclaresToken ? ["@Instantiated let token: Token"] : []) + ["@Instantiated let office: Office"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersEachFillByItsOwnEdge_whenFillsOfOneNodeBindDifferentFieldsTheirTreeReadsOnlyIfAvailable() async throws {
		// `Desk` builds `token` before its hole `part` and `Owner` builds none, so the call fills `part` twice with
		// `DefaultGadget`, one node of the world, whose `Kid` receives `token` only if available: the fill beneath `Desk`
		// sees it and the fill beneath `Owner` sees none, each answering the read by its own edge. Production refuses two
		// calls that answer a label apart in a world holding a fill, so the root keeps its tree, which builds inline's values.
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget: Sendable {}",
				seamFixtureType(named: "Token", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Owner", declarations: ["@Instantiated let part: any Gadget"]),
				seamFixtureType(named: "Desk", declarations: ["@Instantiated let token: Token", "@Instantiated let part: any Gadget"]),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let owner: Owner", "@Instantiated let desk: Desk"]),
			],
			app: [
				seamFixtureType(named: "Kid", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"], conformances: ", @unchecked Sendable"),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Instantiated let kid: Kid"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [["onlyIfAvailableAnsweredApart"]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [false])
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
