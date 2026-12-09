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

/// A call that fills a place of a seam is held in an instantiator, whose builder function takes what the seam forwards and
/// makes the call with it, and declares the call's fills and dispatchers inside it: its records lay it out as the tree does
/// (`filledSeamCallClaim(of:in:filledCalls:)`, `filledSeamCallRecord`).
struct SafeDIToolNodeRecordsFilledCallForwardingTests: ~Copyable {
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
		(holder: "@Instantiated let hostBuilder: Instantiator<Host>", kid: "@Received let service: Service", hostForwards: true),
		(holder: "@Instantiated let hostBuilder: Instantiator<Host>", kid: "@Received let value: Int", hostForwards: true),
		(holder: "@Instantiated let hostBuilder: SendableInstantiator<Host>", kid: "@Received let service: Service", hostForwards: true),
		(holder: "@Instantiated let hostBuilder: SendableInstantiator<Host>", kid: "@Received let service: Service", hostForwards: false),
		(holder: #"@Instantiated(fulfilledByType: "Host", erasedToConcreteExistential: true) let hostBuilder: ErasedInstantiator<Int, AnyHost>"#, kid: "@Received let value: Int", hostForwards: true),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFilledCallFromNodeRecords_whenCallIsHeldInInstantiator(holder: String, kid: String, hostForwards: Bool) async throws {
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				"""
				public protocol HostProtocol {}
				public struct AnyHost: HostProtocol {
				    public init(_ host: some HostProtocol) {}
				}
				""",
				seamFixtureType(named: "Service", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Host", isSeam: true, declarations: (hostForwards ? ["@Forwarded let value: Int"] : []) + ["@Instantiated let part: any Gadget"], conformances: ", HostProtocol"),
			],
			app: [
				seamFixtureType(named: "Kid", declarations: [kid]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Instantiated let kid: Kid"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let service: Service", holder]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	/// The fill `DefaultGadget` receives the root's `service` under another label. The rename is a node of its own, bound
	/// from the label it renames where the fill's construction reads it, so the records lay the root out as the tree does
	/// (`NodeRecords.fillRenameDischarges`).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFilledCallFromNodeRecords_whenFillDeclaresRename() async throws {
		let rename = #"@Received(fulfilledByDependencyNamed: "service", ofType: Service.self) let tool: Service"#
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Service", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let part: any Gadget"]),
			],
			app: [
				seamFixtureType(named: "Kid", declarations: []),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: [rename, "@Instantiated let kid: Kid"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let service: Service", "@Instantiated let host: Host"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	/// `Host` receives `service` only if available, which the call is passed as `OnlyIfAvailableAnswers` finds it: the
	/// root's `service` where the root declares one, and `nil` where it does not, as the tree passes it.
	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFilledCallFromNodeRecords_whenSeamReceivesValueOnlyIfAvailable(rootDeclaresService: Bool) async throws {
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Service", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Received(onlyIfAvailable: true) let service: Service?", "@Instantiated let part: any Gadget"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: []),
				seamFixtureType(named: "Root", isRoot: true, declarations: (rootDeclaresService ? ["@Instantiated let service: Service"] : []) + ["@Instantiated let host: Host"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	/// `Root`'s body names the function every wrapper of `screenBuilder` hands apart from `__safeDI_screenBuilder_received`, its
	/// own child's. A call inside a fill of its seam's call refers to the fill by name too, which the records avoid as the
	/// tree's names do, from the records of the world's filled calls (`FilledCallRecordsMemo.fillAndDispatcherFunctionNames`),
	/// so the records lay the root out.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenWorldHoldingFillNamesLoopMembersReceivedFunctionApart() async throws {
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Service", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Forwarded let value: Int", "@Instantiated let part: any Gadget"]),
			],
			app: [
				seamFixtureType(named: "Kid", declarations: ["@Received let service: Service"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Instantiated let kid: Kid"]),
				seamFixtureType(named: "Session", declarations: []),
				seamFixtureType(named: "Other", declarations: []),
				seamFixtureType(named: "Screen", declarations: ["@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]),
				seamFixtureType(named: "Detail", declarations: ["@Received let screenBuilder: Instantiator<Screen>"]),
				seamFixtureType(named: "Step", declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let service: Service", "@Instantiated let hostBuilder: Instantiator<Host>", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let screenBuilder_received: Instantiator<Other>"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	/// `Step`'s body names the function every wrapper of `screenBuilder` hands apart from `__safeDI_screenBuilder_received`, the
	/// function its own child's. The call there that closes the cycle on `Screen`'s function is wrapped through a `_received`
	/// function of `Step`'s body, whose name a world that holds a fill moves past what the fills' functions take too, so the
	/// records lay the root out, as for a place of the member.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenWorldHoldingFillNamesCloserOfLoopMemberReceivedFunctionApart() async throws {
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Service", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Forwarded let value: Int", "@Instantiated let part: any Gadget"]),
			],
			app: [
				seamFixtureType(named: "Kid", declarations: ["@Received let service: Service"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Instantiated let kid: Kid"]),
				seamFixtureType(named: "Session", declarations: []),
				seamFixtureType(named: "Other", declarations: []),
				seamFixtureType(named: "Screen", declarations: ["@Received let session: Session", "@Instantiated let stepBuilder: Instantiator<Step>", "@Instantiated let detail: Detail"]),
				seamFixtureType(named: "Detail", declarations: ["@Received let screenBuilder: Instantiator<Screen>"]),
				seamFixtureType(named: "Step", declarations: ["@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let screenBuilder_received: Instantiator<Other>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let service: Service", "@Instantiated let hostBuilder: Instantiator<Host>", "@Instantiated let session: Session", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	/// The fill `DefaultGadget` receives `service` only if available, which its construction is passed as the tree passes it:
	/// the root's `service` where the root declares it before the call, and `nil` where nothing declares one.
	@Test(arguments: [
		["@Instantiated let host: Host"],
		["@Instantiated let service: Service", "@Instantiated let host: Host"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFilledCallFromNodeRecords_whenFillReceivesValueOnlyIfAvailable(rootDeclarations: [String]) async throws {
		let reports = try await reports(of: Self.fillReceivingServiceOnlyIfAvailableModules(rootDeclarations: rootDeclarations))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	/// The root declares `service` after `host`, whose fill receives it only if available: the world, as the tree, builds
	/// what a call's fills read before the call, and passes it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFilledCallFromNodeRecords_whenFillReceivesValueOnlyIfAvailableThatCallerDeclaresAfterCall() async throws {
		let reports = try await reports(of: Self.fillReceivingServiceOnlyIfAvailableModules(rootDeclarations: ["@Instantiated let host: Host", "@Instantiated let service: Service"]))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	/// The fill reads `name` above it, where the call's function takes it as the value the call is forwarded
	/// (`FillCallerSources.visibleDeclarations(facts:call:variant:)`), as a seam that passes the place up forwards it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFilledCallFromNodeRecords_whenFillReadsValueCallIsForwarded() async throws {
		let reports = try await reports(of: [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let part: any Gadget"]),
			]),
			ModuleFixture(name: "Mid", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Forwarded let name: String", "@Instantiated let service: Service"]),
			], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Received let name: String"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shellBuilder: Instantiator<Shell>"]),
			].map { "import Feature\nimport Mid\n\n" + $0 }, dependencies: ["Feature", "Mid"]),
		])
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	/// `Mid` receives `token` by value, which `Root` declares in a lazy wrapper: `Mid` binds nothing of its own and reads
	/// the wrapper's instance, so the fill of `Panel`'s place beneath it captures the wrapper and reads its instance
	/// (`FillCallerSources.visibleDeclarations(facts:call:variant:)`), as the tree does.
	@Test(arguments: ["LazilyInstantiated", "SendableLazilyInstantiated"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFilledCallFromNodeRecords_whenFillReadsValueTypeAboveReceivesFromLazyWrapper(wrapper: String) async throws {
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Token", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let gadget: any Gadget"]),
			],
			app: [
				seamFixtureType(named: "Mid", declarations: ["@Received let token: Token", "@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Received let token: Token"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let token: \(wrapper)<Token>", "@Instantiated let mid: Mid"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	/// `Screen`'s fill of `Model`'s place, `DefaultService`, receives `token`, which `Desk` binds in a
	/// `SendableLazilyInstantiated` and `Root` by value, so the fill takes the wrapper; `DefaultService` builds `Panel`, whose
	/// fill reads `token` of `DefaultService`'s fill: it captures the fill's wrapper and reads its instance, as the tree does.
	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFilledCallFromNodeRecords_whenFillInsideFillReadsValueOuterFillTakesAsSendableWrapper(deskIsBuiltFirst: Bool) async throws {
		let screenDeclarations = ["@Instantiated let desk: Desk", "@Instantiated let model: Model"]
		let reports = try await reports(of: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Service {}",
				"public protocol Gadget {}",
				seamFixtureType(named: "Token", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let gadget: any Gadget"]),
				seamFixtureType(named: "Model", declarations: ["@Instantiated let service: any Service"]),
				seamFixtureType(named: "Desk", declarations: ["@Instantiated let token: SendableLazilyInstantiated<Token>", "@Instantiated let model: Model"]),
				seamFixtureType(named: "Screen", isSeam: true, declarations: deskIsBuiltFirst ? screenDeclarations : screenDeclarations.reversed()),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Received let token: Token", "@Instantiated let panel: Panel"]),
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Received let token: Token"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
			],
		))
		#expect(reports.filter { $0.root == "Root" }.map(\.everyRefusal) == [[]])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Host`, a seam whose hole `part` `App`'s `DefaultGadget` fills, receiving `service` only if available, and `Root`,
	/// with `rootDeclarations`.
	private static func fillReceivingServiceOnlyIfAvailableModules(rootDeclarations: [String]) -> [ModuleFixture] {
		SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Gadget {}",
				seamFixtureType(named: "Service", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated let part: any Gadget"]),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) let service: Service?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: rootDeclarations),
			],
		)
	}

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
