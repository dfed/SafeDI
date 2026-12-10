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

/// A fill of another module’s public mock call whose tree builds a type a body outside the fill builds too, as `Root`’s
/// `Dial` beside `LiveNavigator`’s: each cell lays the mock root out from node records and compares its values with the
/// walk’s, which builds what 2.4.5 builds.
struct SafeDIToolNodeRecordsFillSharedNodeTests: ~Copyable {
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
	mutating func mock_buildsTheWalksValues_whenFillOfPublicMockCallBuildsTypeWhoseChildReadsValueBoundOtherwiseOutsideFill() async throws {
		// `LiveNavigator`, `Hub`’s fill, builds `Dial`, which `Root` builds too; `Dial`’s `Meter` receives `stage`, which `Panel`
		// binds inside the fill and `Root` outside it, so each `Meter` reads its own `stage`.
		let (comparison, laidOut) = try await comparison(
			feed: """
			import SafeDI

			@Instantiable
			public final class Stage: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(stage: Stage, hub: Hub) { self.stage = stage; self.hub = hub }
			    @Instantiated public let stage: Stage
			    @Instantiated public let hub: Hub
			}

			public protocol Navigator: AnyObject {}

			@Instantiable
			public final class Hub: Instantiable {
			    init(navigator: any Navigator) { self.navigator = navigator }
			    @Instantiated public let navigator: any Navigator
			}
			""",
			app: """
			@Instantiable
			final class Dial: Instantiable {
			    init(meter: Meter) { self.meter = meter }
			    @Instantiated let meter: Meter
			}

			@Instantiable
			final class Meter: Instantiable {
			    init(stage: Stage) { self.stage = stage }
			    @Received let stage: Stage
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])
			final class LiveNavigator: Navigator, Instantiable {
			    init(dial: Dial) { self.dial = dial }
			    @Instantiated let dial: Dial
			}

			@Instantiable
			final class Router: Instantiable {
			    init(panel: Panel) { self.panel = panel }
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			final class Root: Instantiable {
			    init(stage: Stage, router: Router, dial: Dial) { self.stage = stage; self.router = router; self.dial = dial }
			    @Instantiated let stage: Stage
			    @Instantiated let router: Router
			    @Instantiated let dial: Dial
			}
			""",
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "the fill’s Dial reads Panel’s stage", expression: "{ let root = Root.mock(); return (root.router.panel.hub.navigator as! LiveNavigator).dial.meter.stage === root.router.panel.stage }()"),
			],
		)
		#expect(laidOut == [true])
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenFillOfPublicMockCallBuildsTypeWhoseChildReadsValueOnlyIfAvailableThatOnlyFillBinds() async throws {
		// As above, but `Meter` receives `stage` only if available: `Panel` binds it inside the fill, and nothing binds it outside.
		let (comparison, laidOut) = try await comparison(
			feed: """
			import SafeDI

			@Instantiable
			public final class Stage: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(stage: Stage, hub: Hub) { self.stage = stage; self.hub = hub }
			    @Instantiated public let stage: Stage
			    @Instantiated public let hub: Hub
			}

			public protocol Navigator: AnyObject {}

			@Instantiable
			public final class Hub: Instantiable {
			    init(navigator: any Navigator) { self.navigator = navigator }
			    @Instantiated public let navigator: any Navigator
			}
			""",
			app: """
			@Instantiable
			final class Dial: Instantiable {
			    init(meter: Meter) { self.meter = meter }
			    @Instantiated let meter: Meter
			}

			@Instantiable
			final class Meter: Instantiable {
			    init(stage: Stage?) { self.stage = stage }
			    @Received(onlyIfAvailable: true) let stage: Stage?
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])
			final class LiveNavigator: Navigator, Instantiable {
			    init(dial: Dial) { self.dial = dial }
			    @Instantiated let dial: Dial
			}

			@Instantiable
			final class Router: Instantiable {
			    init(panel: Panel) { self.panel = panel }
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			final class Root: Instantiable {
			    init(router: Router, dial: Dial) { self.router = router; self.dial = dial }
			    @Instantiated let router: Router
			    @Instantiated let dial: Dial
			}
			""",
			probes: [
				DifferentialValueProbe("Root.mock()"),
			],
		)
		#expect(laidOut == [true])
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenFillOfPublicMockCallBuildsTypeTwiceThatRootBuildsToo() async throws {
		// `LiveNavigator` builds `Dial` and `Knob`, which builds `Dial` again, and `Root` builds `Dial` too: three `Dial`s, two
		// inside the fill.
		let (comparison, laidOut) = try await comparison(
			feed: """
			import SafeDI

			@Instantiable
			public final class Stage: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(stage: Stage, hub: Hub) { self.stage = stage; self.hub = hub }
			    @Instantiated public let stage: Stage
			    @Instantiated public let hub: Hub
			}

			public protocol Navigator: AnyObject {}

			@Instantiable
			public final class Hub: Instantiable {
			    init(navigator: any Navigator) { self.navigator = navigator }
			    @Instantiated public let navigator: any Navigator
			}
			""",
			app: """
			@Instantiable
			final class Dial: Instantiable {
			    init(meter: Meter) { self.meter = meter }
			    @Instantiated let meter: Meter
			}

			@Instantiable
			final class Meter: Instantiable {
			    init() {  }

			}

			@Instantiable
			final class Knob: Instantiable {
			    init(dial: Dial) { self.dial = dial }
			    @Instantiated let dial: Dial
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])
			final class LiveNavigator: Navigator, Instantiable {
			    init(dial: Dial, knob: Knob) { self.dial = dial; self.knob = knob }
			    @Instantiated let dial: Dial
			    @Instantiated let knob: Knob
			}

			@Instantiable
			final class Router: Instantiable {
			    init(panel: Panel) { self.panel = panel }
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			final class Root: Instantiable {
			    init(router: Router, dial: Dial) { self.router = router; self.dial = dial }
			    @Instantiated let router: Router
			    @Instantiated let dial: Dial
			}
			""",
			probes: [
				DifferentialValueProbe("Root.mock()"),
			],
		)
		#expect(laidOut == [true])
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenFillOfPublicMockCallBuildsMemberOfLoopOfBuildersThatRootBuildsToo() async throws {
		// `Dial`, which the fill and `Root` both build, holds `meterBuilder`, and `Meter` receives it back: a loop of builders
		// beneath the fill, whose member `Dial` a body outside the fill builds too.
		let (comparison, laidOut) = try await comparison(
			feed: """
			import SafeDI

			@Instantiable
			public final class Stage: Instantiable {
			    public init() {}
			}

			@Instantiable(generateMock: .public)
			public final class Panel: Instantiable {
			    init(stage: Stage, hub: Hub) { self.stage = stage; self.hub = hub }
			    @Instantiated public let stage: Stage
			    @Instantiated public let hub: Hub
			}

			public protocol Navigator: AnyObject {}

			@Instantiable
			public final class Hub: Instantiable {
			    init(navigator: any Navigator) { self.navigator = navigator }
			    @Instantiated public let navigator: any Navigator
			}
			""",
			app: """
			@Instantiable
			final class Dial: Instantiable {
			    init(meterBuilder: Instantiator<Meter>) { self.meterBuilder = meterBuilder }
			    @Instantiated let meterBuilder: Instantiator<Meter>
			}

			@Instantiable
			final class Meter: Instantiable {
			    init(meterBuilder: Instantiator<Meter>) { self.meterBuilder = meterBuilder }
			    @Received let meterBuilder: Instantiator<Meter>
			}

			@Instantiable(fulfillingAdditionalTypes: [(any Navigator).self])
			final class LiveNavigator: Navigator, Instantiable {
			    init(dial: Dial) { self.dial = dial }
			    @Instantiated let dial: Dial
			}

			@Instantiable
			final class Router: Instantiable {
			    init(panel: Panel) { self.panel = panel }
			    @Instantiated let panel: Panel
			}

			@Instantiable(generateMock: true)
			final class Root: Instantiable {
			    init(router: Router, dial: Dial) { self.router = router; self.dial = dial }
			    @Instantiated let router: Router
			    @Instantiated let dial: Dial
			}
			""",
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("(Root.mock().router.panel.hub.navigator as! LiveNavigator).dial.meterBuilder.instantiate().meterBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().dial.meterBuilder.instantiate().meterBuilder.instantiate()"),
			],
		)
		#expect(laidOut == [true])
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The values of `probes` of `Root`’s mock laid out from node records, compared with the walk’s, and whether each
	/// report of `Root` says node records laid it out.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func comparison(feed: String, app: String, probes: [DifferentialValueProbe]) async throws -> (DifferentialValueComparison?, [Bool]) {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Screen.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": "import Feed\nimport SafeDI\n\n" + app], dependencies: ["Feed"]),
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete) }
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var laidOut = [Bool]()
		for await report in stream where report.isMockRoot && report.root == "Root" {
			laidOut.append(report.isLaidOutFromNodeRecords)
		}
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: walkOutput, modules: modules),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
		return (comparison, laidOut)
	}
}
