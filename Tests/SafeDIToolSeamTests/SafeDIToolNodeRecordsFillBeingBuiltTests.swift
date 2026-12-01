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

	@Test(arguments: [
		// The place's case hands the fill the value, which it binds.
		(host: ["@Instantiated let token: Token", "@Instantiated let gadget: any Gadget"], root: [String](), receive: "@Received(onlyIfAvailable: true) let token: Token?"),
		// The fill binds a lazy wrapper, whose instance the fill reads.
		(host: ["@Instantiated let token: LazilyInstantiated<Token>", "@Instantiated let gadget: any Gadget"], root: [String](), receive: "@Received(onlyIfAvailable: true) let token: Token?"),
		// The fill binds a lazy wrapper, which the fill reads as the optional wrapper.
		(host: ["@Instantiated let token: LazilyInstantiated<Token>", "@Instantiated let gadget: any Gadget"], root: [String](), receive: "@Received(onlyIfAvailable: true) let token: LazilyInstantiated<Token>?"),
		// The caller declares the value before the call, which its root dispatcher hands the fill.
		(host: ["@Instantiated let gadget: any Gadget"], root: ["@Instantiated let token: Token"], receive: "@Received(onlyIfAvailable: true) let token: Token?"),
		// Nothing declares the value: the fill is passed `nil`.
		(host: ["@Instantiated let gadget: any Gadget"], root: [String](), receive: "@Received(onlyIfAvailable: true) let token: Token?"),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFillFromNodeRecords_whenFillReceivesValueOnlyIfAvailable(host: [String], root: [String], receive: String) async throws {
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Token", declarations: []),
				seamFixtureType(named: "Host", isSeam: true, declarations: host),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: [receive]),
				seamFixtureType(named: "Root", isRoot: true, declarations: root + ["@Instantiated let host: Host"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test(arguments: [
		// The fill binds the value, which a type in its tree reads; the caller declares none.
		(host: ["@Instantiated let token: Token", "@Instantiated let gadget: any Gadget"], root: [String]()),
		// The caller declares the value, which the fill does not bind.
		(host: ["@Instantiated let gadget: any Gadget"], root: ["@Instantiated let token: Token"]),
		// Nothing declares it.
		(host: ["@Instantiated let gadget: any Gadget"], root: [String]()),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFillFromNodeRecords_whenTypeInFillsTreeReceivesValueOnlyIfAvailable(host: [String], root: [String]) async throws {
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Token", declarations: []),
				seamFixtureType(named: "Host", isSeam: true, declarations: host),
			],
			app: [
				seamFixtureType(named: "Kid", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Instantiated let kid: Kid"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: root + ["@Instantiated let host: Host"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsRootOnItsTree_whenCallerDeclaresLabelInFormFillsReceiveOnlyIfAvailableDoesNotRead() async throws {
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Token", declarations: []),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let gadget: any Gadget"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let token: Instantiator<Token>", "@Instantiated let host: Host"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.refusal) == ["onlyIfAvailable"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsRootOnItsTree_whenFillRenamesValueOnlyIfAvailable() async throws {
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Token", declarations: []),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let token: Token", "@Instantiated let gadget: any Gadget"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let renamedToken: Token?"#]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.refusal) == ["onlyIfAvailable"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFillFromNodeRecords_whenFillReadsOnlyIfAvailableValueItsCallerDeclaresAfterTheCallButBuildsBefore() async throws {
		// `Root` declares `token` after `host`, but `DefaultApi`, which fills `Host`'s `api`, requires it, so `token` is built
		// first, and `DefaultGadget`, which reads it only if available, is handed it.
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				"public protocol Api {}",
				seamFixtureType(named: "Token", declarations: []),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let gadget: any Gadget"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultApi", fulfilling: "Api", declarations: ["@Received let token: Token"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let host: Host", "@Instantiated let token: Token"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test(arguments: [[], ["@Instantiated let token: Token"]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFilledCallFromNodeRecords_whenCalledSeamReceivesValueOnlyIfAvailable(callerDeclarations: [String]) async throws {
		// `Host` receives `token` only if available, which `Root` declares or not: the call that fills `Host`'s `gadget` is
		// passed `token` or `nil`, as a call that fills nothing is.
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Token", declarations: []),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Received(onlyIfAvailable: true) let token: Token?", "@Instantiated let gadget: any Gadget"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: []),
				seamFixtureType(named: "Root", isRoot: true, declarations: callerDeclarations + ["@Instantiated let host: Host"]),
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsRootOnItsTree_whenFillOfCaseStandsForPlaceThatBuildsValueReadOnlyIfAvailableAfterIt() async {
		// Only `Third` declares `token`, which receives `panel` and so is built after the place `panel` holds: `Second`'s fill
		// stands for `Third`'s, whose place alone leaves `token` uncarried, and the tree reports that `LiveApi`, which reads it
		// only if available, is not handed it.
		let modules = SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Token", declarations: ["@Received let panel: Panel"]),
				seamFixtureType(named: "Panel", declarations: ["@Instantiated let api: any Api"]),
				seamFixtureType(named: "First", declarations: ["@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Second", declarations: ["@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Third", declarations: ["@Instantiated let panel: Panel", "@Instantiated let token: Token"]),
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second", "@Instantiated let third: Third"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home"]),
			],
		)
		let off = await observedGeneration(of: modules, recordsFilledCalls: false)
		let on = await observedGeneration(of: modules, recordsFilledCalls: true)
		#expect(off.error != nil)
		// Each run writes its fixtures to a directory of its own.
		let diagnostics = { (error: (any Error)?) in error.map { "\($0)".replacing(#/\S*/Sources/#, with: "Sources/") } }
		#expect(diagnostics(on.error) == diagnostics(off.error))
		#expect(on.reports.filter { $0.root == "Root" && $0.isLaidOutFromNodeRecords }.isEmpty)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The node records reports of `modules`' roots, with records of filled calls on.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func reports(of modules: [ModuleFixture]) async throws -> [NodeRecordsReport] {
		let (reports, error) = await observedGeneration(of: modules)
		if let error {
			throw error
		} else {
			return reports
		}
	}

	/// The node records reports of `modules`' roots, with records of filled calls on where `recordsFilledCalls`, and the
	/// error generation threw.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func observedGeneration(of modules: [ModuleFixture], recordsFilledCalls: Bool = true) async -> (reports: [NodeRecordsReport], error: (any Error)?) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var thrownError: (any Error)?
		do {
			_ = try await NodeRecordsObservation.$recordsFilledCalls.withValue(recordsFilledCalls) {
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
				}
			}
		} catch {
			thrownError = error
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (reports, thrownError)
	}
}
