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

/// How the work of generating a seam grows with the paths to its places. Each step `GenerationWork` counts once did work
/// that grew with the square of a seam's places, so that a seam reached along thousands of paths took minutes to
/// generate; the work is counted, not timed, so that the check is the same on every machine and every run. Each step
/// counts its work where a scope, fill, builder or name takes what it consults, so a step that builds or scans a
/// collection again for each of them counts that work, whatever the step's own code reports.
struct Old412SafeDIToolSeamGenerationWorkTests: ~Copyable {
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsRootFunctionsInWorkLinearInDepth_whenFillsNestDeep() async throws {
		// Seams `Home0` to `Home{depth - 1}` each hold a place `App`'s `Fill{index}` fills, and each fill but the last calls
		// the next seam, so the call to each seam is nested in every fill before it. Each call's place lists the root
		// functions its plan reaches, and that search read the plan of every call nested in it, so it read the calls nested
		// k deep k times: work that grew with the square of the depth, 1,279, 4,691 and 17,851 at depths 8, 16 and 32.
		var work = [Int]()
		for depth in [8, 16, 32] {
			var feature = [String]()
			var app = [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home0: Home0"]), unrelatedLibraryType]
			for index in 0..<depth {
				feature.append("public protocol Held\(index) {}")
				feature.append(seamFixtureType(named: "Home\(index)", isSeam: true, declarations: ["@Instantiated let held\(index): any Held\(index)"]))
				let declarations = index + 1 < depth ? ["@Instantiated let home\(index + 1): Home\(index + 1)"] : []
				app.append(SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Fill\(index)", fulfilling: "Held\(index)", declarations: declarations))
			}
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(
					modules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app),
					integration: .moduleInfo,
					compileVerification: depth == 8 ? .recordingIssues : .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			var count = 0
			for generationWork in workTotals.recorded where generationWork.step == .findingRootFunctions {
				count += generationWork.elementCount
			}
			work.append(count)
		}
		// A call's place lists the root functions of the calls nested in it, which a call holding it takes as listed: each
		// level adds what its own call and fill hold, and the root's hoisting reads every level once. The last fill builds one
		// constant in line, which is spelled without a layout and read for none (`TypeKeyBody.statementBuiltInLineReadingNothing(_:)`).
		#expect(work == [436, 924, 1_900])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsRootFunctionsInWorkLinearInDepth_whenRecordsLayOutFillsThatNestDeep() async throws {
		// The shape above, laid out from node records. A filled call's record lists the root functions its statements hold,
		// and the record of a fill the root declares lists those of its code, so a fill around the call reads the lists, not
		// the calls nested in it again: each level adds the same work.
		var work = [Int]()
		for depth in [32, 64, 128] {
			var feature = [String]()
			var app = [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home0: Home0"]), unrelatedLibraryType]
			for index in 0..<depth {
				feature.append("public protocol Held\(index) {}")
				feature.append(seamFixtureType(named: "Home\(index)", isSeam: true, declarations: ["@Instantiated let held\(index): any Held\(index)"]))
				let declarations = index + 1 < depth ? ["@Instantiated let home\(index + 1): Home\(index + 1)"] : []
				app.append(SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "Fill\(index)", fulfilling: "Held\(index)", declarations: declarations))
			}
			let workTotals = GenerationWorkTotals()
			let (reports, reportsContinuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
					try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { reportsContinuation.yield($0) }) {
						try await GenerationWork.$observer.withValue(workTotals.observer) {
							_ = try await executeSafeDIToolMultiModuleTest(
								modules: SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app),
								integration: .moduleInfo,
								compileVerification: .skipped,
								filesToDelete: &filesToDelete,
							)
						}
					}
				}
			}
			reportsContinuation.finish()
			var count = 0
			for generationWork in workTotals.recorded where generationWork.step == .findingRootFunctions {
				count += generationWork.elementCount
			}
			work.append(count)
			var rootReports = [NodeRecordsReport]()
			for await report in reports where report.root == "Root" {
				rootReports.append(report)
			}
			#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		}
		// As above, the last fill's one constant built in line is read for none.
		#expect(work == [1_900, 3_852, 7_756])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsSendableCapturesFlatPerSeam_whenSeamsWhoseHoleFillReadsLazyCycleLabelDouble() async throws {
		// One, two and then four copies in one module of a seam whose hole's fill reads a lazy cycle's label
		// (`SafeDIToolSeamLazyCycleTests`' `FeatureSeam`). Each seam's own layout finds what its `@Sendable` calls capture in
		// the visits of its own call sites, and so does its mock's, with the same work: two layouts of four visits per seam.
		var countsBySeams = [[Int]]()
		for seamCount in [1, 2, 4] {
			let workLog = GenerationWorkLog(of: [.findingSendableCaptures])
			_ = try await GenerationWork.$observer.withValue(workLog.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: (0..<seamCount).map(Self.seamWhoseHoleFillReadsLazyCycleLabel(index:)),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
					moduleMembershipArguments: ["--module-name", "Feature"],
				)
			}
			var counts = [Int]()
			for work in workLog.recorded where work.step == .findingSendableCaptures {
				counts.append(work.elementCount)
			}
			countsBySeams.append(counts)
		}
		#expect(countsBySeams == [[4, 4], [4, 4, 4, 4], [4, 4, 4, 4, 4, 4, 4, 4]])
	}

	@Test(arguments: [
		(growing: "seams", counts: [1, 2, 4, 8].map { (seams: $0, roots: 1) }, expectedWork: [11, 14, 20, 32]),
		(growing: "roots", counts: [1, 2, 4, 8].map { (seams: 1, roots: $0) }, expectedWork: [11, 21, 41, 81]),
	])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksWhichLabelsEachCallAnswersNilOnce_whenSeamsOrRootsDouble(growth: (growing: String, counts: [(seams: Int, roots: Int)], expectedWork: [Int])) async throws {
		// Each seam declares `tag` as a value and a hole, whose fill, one type for every seam, builds a loop that receives `tag` as a
		// lazy wrapper only if available. Each root builds every seam.
		var workByCount = [Int]()
		for counts in growth.counts {
			let workLog = GenerationWorkLog(of: [.askingWhichLabelsACallAnswersNil])
			_ = try await GenerationWork.$observer.withValue(workLog.observer) {
				try await executeSafeDIToolMultiModuleTest(
					modules: Self.seamsWhoseFillBuildsLoop(seamCount: counts.seams, rootCount: counts.roots),
					integration: .moduleInfo,
					compileVerification: .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			var work = 0
			for counted in workLog.recorded where counted.step == .askingWhichLabelsACallAnswersNil {
				work += counted.elementCount
			}
			workByCount.append(work)
		}
		// Linear in the seams and in the roots: the fill's own calls are asked about once a root, and each seam adds its two calls, one
		// in its own module.
		#expect(workByCount == growth.expectedWork)
	}

	// MARK: Private

	/// How much work `generate`'s runs over `modules` did in `step`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private static func work(in step: GenerationWork.Step = .findingEscapingTypeNames, ofModules modules: [ModuleFixture], under integration: MultiModuleIntegration) async throws -> Int {
		let workTotals = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
			var filesMade = [URL]()
			defer {
				for file in filesMade {
					try? FileManager.default.removeItem(at: file)
				}
			}
			return try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, compileVerification: .skipped, filesToDelete: &filesMade)
		}
		return workTotals.recorded.filter { $0.step == step }.map(\.elementCount).reduce(0, +)
	}

	/// A seam `Outer` whose fill of a place of the seam it calls, `Inner`, holds `count` places that `App` fills, each with a type
	/// that reads `onRefresh`, which the first of `count` pages holds above one route to `Inner`'s place and none above the
	/// other. Where `eachPageHoldsLabel`, each page holds a label of its own, and each place's type reads another of them.
	private static func placesReadingInnerRoutes(count: Int, eachPageHoldsLabel: Bool = false) -> [ModuleFixture] {
		let labels = eachPageHoldsLabel ? (0..<count).map { "onRefresh\($0)" } : ["onRefresh"]
		let pages = (0..<count).map { page in
			let next = page == count - 1 ? "modelBuilder: Instantiator<Model>" : "page\(page + 1)Builder: Instantiator<Page\(page + 1)>"
			let held = page < labels.count ? ["@Forwarded public let \(labels[page]): Refresh"] : []
			return seamFixtureType(named: "Page\(page)", declarations: held + ["@Instantiated public let \(next)"])
		}
		let gadgets = (0..<count).map { "public protocol Gadget\($0) {}" }
		let core = ["public final class Refresh: Sendable {}", "public protocol Service {}"] + gadgets + pages + [
			seamFixtureType(named: "Model", declarations: ["@Instantiated public let service: any Service"]),
			seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let page0Builder: Instantiator<Page0>", "@Instantiated public let modelBuilder: Instantiator<Model>"]),
		]
		let session = [
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalService", fulfilling: "Service", declarations: (0..<count).map { "@Instantiated public let gadget\($0): any Gadget\($0)" }),
			seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"]),
		]
		let localGadgets = (0..<count).map { SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalGadget\($0)", fulfilling: "Gadget\($0)", declarations: ["@Received public let \(labels[$0 % labels.count]): Refresh"]) }
		let app = localGadgets + [
			seamFixtureType(named: "Feed", declarations: labels.map { "@Forwarded public let \($0): Refresh" } + ["@Instantiated public let outer: Outer"]),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let feedBuilder: Instantiator<Feed>"]),
		]
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core.map { "import SafeDI\n\n\($0)" }),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: session.map { "import Core\nimport SafeDI\n\n\($0)" }, dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app.map { "import Core\nimport SafeDI\nimport Session\n\n\($0)" }, dependencies: ["Core", "Session"]),
		]
	}

	/// The places beneath the fill of `Inner`’s second place in `fillsBesideReenteringFill(hiddenLabelCount:placeCount:places:)`.
	private enum PlacesInsideFill {
		/// The fill declares them, so they are `Outer`’s own.
		case ofFillItself
		/// `Deep` declares them, which `count` pages beside one another in the fill each call. No page, and the fill calls it.
		case ofLibraryTypeCalledByPages(count: Int)
	}

	/// A seam `Outer` that calls `Inner`, whose first place it fills with a type that declares `hiddenLabelCount` labels and
	/// builds `Inner` again, and whose second it fills with a type beneath which `placeCount` places stand that `App` fills.
	private static func fillsBesideReenteringFill(hiddenLabelCount: Int, placeCount: Int, places: PlacesInsideFill) -> [ModuleFixture] {
		let gadgets = (0..<placeCount).map { "@Instantiated public let gadget\($0): any Gadget\($0)" }
		let (secondDeclarations, pages) = switch places {
		case .ofFillItself:
			(gadgets, [String]())
		case let .ofLibraryTypeCalledByPages(count):
			if count == 0 {
				(["@Instantiated public let deep: Deep"], [])
			} else {
				((0..<count).map { "@Instantiated public let page\($0): Page\($0)" }, (0..<count).map { seamFixtureType(named: "Page\($0)", declarations: ["@Instantiated public let deep: Deep"]) })
			}
		}
		let core = ["public protocol First {}", "public protocol Second {}"] + (0..<placeCount).map { "public protocol Gadget\($0) {}" } + [
			seamFixtureType(named: "Inner", isSeam: true, declarations: [
				#"@Instantiated(fulfilledByType: "LocalFirst") public let firstBuilder: ErasedInstantiator<(), any First>"#,
				"@Instantiated public let second: any Second",
			]),
			seamFixtureType(named: "Deep", isSeam: true, declarations: gadgets),
		]
		let session = pages + [
			seamFixtureType(named: "Label", declarations: []),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalFirst", fulfilling: "First", declarations: (0..<hiddenLabelCount).map { "@Instantiated public let label\($0): Label" } + ["@Instantiated public let innerBuilder: Instantiator<Inner>"]),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalSecond", fulfilling: "Second", declarations: secondDeclarations),
			seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"]),
		]
		return modulesFillingPlacesOfOuter(core: core, session: session, placeCount: placeCount)
	}

	/// A seam `Outer` that builds `pageCount` pages, each of which calls `Deep`, whose `placeCount` places `App` fills.
	private static func pagesCallingLibraryType(pageCount: Int, placeCount: Int) -> [ModuleFixture] {
		let core = (0..<placeCount).map { "public protocol Gadget\($0) {}" } + [
			seamFixtureType(named: "Deep", isSeam: true, declarations: (0..<placeCount).map { "@Instantiated public let gadget\($0): any Gadget\($0)" }),
		]
		let session = (0..<pageCount).map { seamFixtureType(named: "Page\($0)", declarations: ["@Instantiated public let deep: Deep"]) } + [
			seamFixtureType(named: "Outer", isSeam: true, declarations: (0..<pageCount).map { "@Instantiated public let page\($0): Page\($0)" }),
		]
		return modulesFillingPlacesOfOuter(core: core, session: session, placeCount: placeCount)
	}

	/// The modules `Core`, `Session`, which declares a seam `Outer`, and `App`, whose root builds `Outer` and fills the places
	/// of `placeCount` protocols `Gadget0` and on.
	private static func modulesFillingPlacesOfOuter(core: [String], session: [String], placeCount: Int) -> [ModuleFixture] {
		let app = (0..<placeCount).map { SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalGadget\($0)", fulfilling: "Gadget\($0)", declarations: []) } + [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
		]
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core.map { "import SafeDI\n\n\($0)" }),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: session.map { "import Core\nimport SafeDI\n\n\($0)" }, dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app.map { "import Core\nimport SafeDI\nimport Session\n\n\($0)" }, dependencies: ["Core", "Session"]),
		]
	}

	/// A type `Outer` whose public mock builds `count` values and calls the public mock of `Core`'s `Inner`, which receives them
	/// and leaves a place open that it builds inside a `@Sendable` function. `Inner`'s initializer is internal, so `Session`
	/// builds it by its public mock alone. `App`'s mock calls `Outer`'s and fills the place.
	private static func publicMockCallReceivingValues(count: Int) -> [ModuleFixture] {
		func declaringPublicMock(_ type: String) -> String {
			type.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
		}
		let values = (0..<count).map { "@Instantiable\npublic struct Value\($0): Instantiable, Sendable {\n    public init() {}\n}" }
		let core = ["public protocol Gadget: Sendable {}"] + values + [
			seamFixtureType(named: "Page", declarations: ["@Instantiated public let gadget: any Gadget"]),
			declaringPublicMock(seamFixtureType(named: "Inner", declarations: (0..<count).map { "@Received public let value\($0): Value\($0)" } + ["@Instantiated public let pageBuilder: SendableInstantiator<Page>"])).replacingOccurrences(of: "public init(", with: "init("),
		]
		let session = [
			declaringPublicMock(seamFixtureType(named: "Outer", declarations: (0..<count).map { "@Instantiated public let value\($0): Value\($0)" } + ["@Instantiated public let inner: Inner"])),
		]
		let app = [
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalGadget", fulfilling: "Gadget", declarations: []),
			seamFixtureType(named: "Screen", declarations: ["@Instantiated public let outer: Outer"]).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n"),
		]
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core.map { "import SafeDI\n\n\($0)" }),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: session.map { "import Core\nimport SafeDI\n\n\($0)" }, dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app.map { "import Core\nimport SafeDI\nimport Session\n\n\($0)" }, dependencies: ["Core", "Session"]),
		]
	}

	/// A seam `Outer` over a tree of types whose leaves each build one of `count` seams of `Core`, `Inner0` and on. Each of them
	/// has one place, beneath a page that holds a label of the seam's own and beside that page, whose fill builds a type of
	/// `App` that reads the label.
	private static func innerSeamsWithALabelEach(count: Int) -> [ModuleFixture] {
		let core = (0..<count).flatMap { seam in
			[
				"public final class Event\(seam): Sendable {}",
				"public protocol Service\(seam) {}",
				"public protocol Gadget\(seam) {}",
				seamFixtureType(named: "Page\(seam)", declarations: ["@Forwarded public let onEvent\(seam): Event\(seam)", "@Instantiated public let model\(seam)Builder: Instantiator<Model\(seam)>"]),
				seamFixtureType(named: "Model\(seam)", declarations: ["@Instantiated public let service\(seam): any Service\(seam)"]),
				seamFixtureType(named: "Inner\(seam)", isSeam: true, declarations: ["@Instantiated public let page\(seam)Builder: Instantiator<Page\(seam)>", "@Instantiated public let model\(seam)Builder: Instantiator<Model\(seam)>"]),
			]
		}
		let nodes = (0..<2 * count - 1).map { node in
			let children = node >= count - 1 ? ["inner\(node - count + 1): Inner\(node - count + 1)"] : ["node\(2 * node + 1): Node\(2 * node + 1)", "node\(2 * node + 2): Node\(2 * node + 2)"]
			return seamFixtureType(named: "Node\(node)", declarations: children.map { "@Instantiated public let \($0)" })
		}
		let localServices = (0..<count).map { SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalService\($0)", fulfilling: "Service\($0)", declarations: ["@Instantiated public let gadget\($0): any Gadget\($0)"]) }
		let session = localServices + nodes + [seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let node0: Node0"])]
		let localGadgets = (0..<count).map { SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LocalGadget\($0)", fulfilling: "Gadget\($0)", declarations: ["@Received public let onEvent\($0): Event\($0)"]) }
		let app = localGadgets + [
			seamFixtureType(named: "Feed", declarations: (0..<count).map { "@Forwarded public let onEvent\($0): Event\($0)" } + ["@Instantiated public let outer: Outer"]),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let feedBuilder: Instantiator<Feed>"]),
		]
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: core.map { "import SafeDI\n\n\($0)" }),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: session.map { "import Core\nimport SafeDI\n\n\($0)" }, dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: app.map { "import Core\nimport SafeDI\nimport Session\n\n\($0)" }, dependencies: ["Core", "Session"]),
		]
	}

	/// `type` with each closure its initializer takes declared `@escaping`: `seamFixtureType` sees no typealias.
	private static func declaringEventsEscaping(_ type: String) -> String {
		type.split(separator: "\n", omittingEmptySubsequences: false).map { line in
			line.contains("init(") ? line.replacingOccurrences(of: ": Event", with: ": @escaping Event") : String(line)
		}.joined(separator: "\n")
	}

	/// `seamCount` seams that each declare `tag` beside a hole, in one module, and `rootCount` roots that each build every seam, in
	/// another, whose one fill of the holes builds a loop that receives `tag` as a lazy wrapper only if available.
	private static func seamsWhoseFillBuildsLoop(seamCount: Int, rootCount: Int) -> [ModuleFixture] {
		let seams = (0..<seamCount).map { seam in
			"""
			@Instantiable(generateDependencyTree: true)
			public final class Seam\(seam): Instantiable {
			    public init(tag: Tag, api: any Api) { self.tag = tag; self.api = api }
			    @Instantiated let tag: Tag
			    @Instantiated let api: any Api
			}
			"""
		}
		let roots = (0..<rootCount).map { root in
			let labels = (0..<seamCount).map { "seam\($0)" }
			return """
			import Feature

			@Instantiable(isRoot: true)
			public final class Root\(root): Instantiable {
			    public init(\(labels.map { "\($0): \($0.capitalized)" }.joined(separator: ", "))) { \(labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }
			\(labels.map { "    @Instantiated let \($0): \($0.capitalized)" }.joined(separator: "\n"))
			}
			"""
		}
		return [
			ModuleFixture(name: "Feature", packageName: "shop", swiftFileContent: [
				"""
				public protocol Api {}
				""",
				"""
				@Instantiable
				public struct Tag: Instantiable, Sendable {
				    public init() {}
				}
				""",
			] + seams),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class Live: Instantiable, Api {
				    public init(model: Model) { self.model = model }
				    @Instantiated let model: Model
				}
				""",
				"""
				import Feature

				@Instantiable
				public final class Model: Instantiable {
				    public init(tag: LazilyInstantiated<Tag>?, yBuilder: Instantiator<Y>) { self.tag = tag; self.yBuilder = yBuilder }
				    @Received(onlyIfAvailable: true) let tag: LazilyInstantiated<Tag>?
				    @Instantiated let yBuilder: Instantiator<Y>
				}
				""",
				"""
				import Feature

				@Instantiable
				public final class Y: Instantiable {
				    public init(tag: LazilyInstantiated<Tag>, model: Model) { self.tag = tag; self.model = model }
				    @Instantiated let tag: LazilyInstantiated<Tag>
				    @Instantiated let model: Model
				}
				""",
			] + roots + [unrelatedLibraryType], dependencies: ["Feature"]),
		]
	}

	/// A seam whose module fulfills no `Network`, so `Home`'s `network` is a hole whose fill reads the lazy cycle label
	/// `badge`, each type’s name starting with `S` and `index`.
	private static func seamWhoseHoleFillReadsLazyCycleLabel(index: Int) -> String {
		let prefix = "S\(index)"
		return """
		public protocol \(prefix)Network: Sendable {}
		@Instantiable
		public final class \(prefix)Badge: Instantiable, Sendable {
		    public init() {}
		}
		@Instantiable
		public final class \(prefix)BadgeReader: Instantiable, Sendable {
		    public init(badge: \(prefix)Badge?) { self.badge = badge }
		    @Received(onlyIfAvailable: true) let badge: \(prefix)Badge?
		}
		@Instantiable
		public final class \(prefix)Home: Instantiable, Sendable {
		    public init(network: any \(prefix)Network, feedBuilder: SendableInstantiator<\(prefix)Feed>) { self.network = network; self.feedBuilder = feedBuilder }
		    @Instantiated let network: any \(prefix)Network
		    @Instantiated let feedBuilder: SendableInstantiator<\(prefix)Feed>
		}
		@Instantiable
		public final class \(prefix)Feed: Instantiable, Sendable {
		    public init(badgeReader: \(prefix)BadgeReader, sheetBuilder: SendableInstantiator<\(prefix)Sheet>, home: SendableLazilyInstantiated<\(prefix)Home>) { self.badgeReader = badgeReader; self.sheetBuilder = sheetBuilder; self.home = home }
		    @Instantiated let badgeReader: \(prefix)BadgeReader
		    @Instantiated let sheetBuilder: SendableInstantiator<\(prefix)Sheet>
		    @Instantiated let home: SendableLazilyInstantiated<\(prefix)Home>
		}
		@Instantiable
		public final class \(prefix)Sheet: Instantiable, Sendable {
		    public init(badge: SendableLazilyInstantiated<\(prefix)Badge>, feedBuilder: SendableInstantiator<\(prefix)Feed>) { self.badge = badge; self.feedBuilder = feedBuilder }
		    @Instantiated let badge: SendableLazilyInstantiated<\(prefix)Badge>
		    @Instantiated let feedBuilder: SendableInstantiator<\(prefix)Feed>
		}
		@Instantiable(generateDependencyTree: true, generateMock: true)
		public final class \(prefix)FeatureSeam: Instantiable, Sendable {
		    public init(badge: SendableLazilyInstantiated<\(prefix)Badge>, home: SendableLazilyInstantiated<\(prefix)Home>) { self.badge = badge; self.home = home }
		    @Instantiated let badge: SendableLazilyInstantiated<\(prefix)Badge>
		    @Instantiated let home: SendableLazilyInstantiated<\(prefix)Home>
		}
		"""
	}

	private var filesToDelete: [URL]

	/// A shape measured: shape E, its places in the fills of an inner seam, both with every path's screens its own, and shape
	/// E built by the fill of another module's seam.
	private enum Shape: String, CaseIterable, CustomStringConvertible {
		case shapeE = "Shape E"
		case placesInFillsOfInnerSeam = "Shape E with its places in the fills of an inner seam"
		case placesInFillsOfInnerSeamAlongPathsOfTheirOwn = "Shape E with its places in the fills of an inner seam, every path opening screens of its own"
		case builtByFill = "Shape E built by the fill of a seam's hole, its places in the fills of an inner seam"

		var description: String {
			rawValue
		}

		var modulesHavePlacesInFillsOfInnerSeam: Bool {
			switch self {
			case .shapeE:
				false
			case .placesInFillsOfInnerSeam,
			     .placesInFillsOfInnerSeamAlongPathsOfTheirOwn,
			     .builtByFill:
				true
			}
		}

		var opensScreensOfItsOwn: Bool {
			switch self {
			case .shapeE,
			     .placesInFillsOfInnerSeam,
			     .builtByFill:
				false
			case .placesInFillsOfInnerSeamAlongPathsOfTheirOwn:
				true
			}
		}

		/// The modules of the shape with `screenCount` screens.
		func modules(screenCount: Int) -> [ModuleFixture] {
			switch self {
			case .shapeE,
			     .placesInFillsOfInnerSeam,
			     .placesInFillsOfInnerSeamAlongPathsOfTheirOwn:
				SafeDIToolSeamScopeByTypeTests.shapeEModules(screenCount: screenCount, placesInFillsOfInnerSeam: modulesHavePlacesInFillsOfInnerSeam, opensScreensOfItsOwn: opensScreensOfItsOwn)
			case .builtByFill:
				Old412SafeDIToolSeamGenerationWorkTests.layeredFeatureInFillModules(screenCount: screenCount)
			}
		}
	}

	/// The work of every counted step for a shape with `screenCount / 4` layers, and the paths to its places.
	private struct Measure {
		let pathCount: Int
		let layerCount: Int
		let workByStep: [GenerationWork.Step: Int]
	}

	/// The screens of each shape measured: three, four and five layers of four, whose last layers' screens are reached
	/// along 36, 108 and 324 paths.
	private static let screenCounts = [12, 16, 20]

	/// How much faster than the paths to the places a step's work may grow from one shape to the next. A step whose work
	/// grows with the places grows as fast as the paths, or slower where part of its work is the same for every shape; a
	/// step whose work grows with the square of the places grows three times as fast.
	/// The steps only a production root's type key layout does, which every seam shape counts none of: stricter than the
	/// growth gate, which they are left out of because no seam shape counts them. (Gathering the labels a layout reads as
	/// text runs in a seam's layout too, so the growth gate judges it.)
	private static let productionRootSteps: [GenerationWork.Step] = [.findingLazyWrapperPassed]

	private static let maximumWorkGrowthPerPathGrowth = 1.1

	/// The steps whose walks hand each scope a copy of what is above it, so that their work grows with the paths times the
	/// layers: 2.4.1's walks of the same trees, which the fill channel of the per-type facts removes.
	private static let stepsCopyingWhatIsAbove: Set<GenerationWork.Step> = [.readingFillTrees, .findingDeclarationsHiddenByReenteringCalls]

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func measure(screenCount: Int, shape: Shape) async throws -> Measure {
		let workTotals = GenerationWorkTotals()
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: shape.modules(screenCount: screenCount),
				integration: .moduleInfo,
				// The smallest shape is compiled, so that the work the check measures is that of code that compiles.
				compileVerification: screenCount == Self.screenCounts.first ? .recordingIssues : .skipped,
				filesToDelete: &filesToDelete,
			)
		}
		var workByStep = [GenerationWork.Step: Int]()
		for work in workTotals.recorded {
			workByStep[work.step, default: 0] += work.elementCount
		}
		// Each screen of a layer but the last opens three of the next layer's screens, and the first layer's four are `Home`'s,
		// whether the screens are shared or every path's own.
		let pathCount = 4 * Int(pow(3, Double(screenCount / 4 - 1)))
		return Measure(pathCount: pathCount, layerCount: screenCount / 4, workByStep: workByStep)
	}

	/// Shape E's layered screens built by `LiveEntry`, which `App` fills the hole `entry: any Entry` of seam `Shell`, in module
	/// `Inner`, with: the screens a fill's tree, every screen and model receiving `service` from `Root`'s scope above the call,
	/// and each model of the last layer calling seam `ApiHolder`, of `Inner` too, whose hole `client: any Client` `App`
	/// fills with `LiveClient`, a fill nested in `LiveEntry`'s. The fill's tree is built inline, so each path to the last
	/// layer is a scope of its own, and each walk that judges the fills visits every one.
	static func layeredFeatureInFillModules(screenCount: Int) -> [ModuleFixture] {
		let layerCount = screenCount / 4
		var app = [
			seamFixtureType(named: "Service", declarations: []),
			"public protocol Api {}",
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received let id: Int", "@Received let service: Service"]),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveClient", fulfilling: "Client", declarations: ["@Received let id: Int", "@Received let service: Service", "@Instantiated let api: any Api"]),
			SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveEntry", fulfilling: "Entry", declarations: (0..<4).map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" }),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let service: Service", "@Instantiated let shell: Shell"]),
		]
		for index in 0..<screenCount {
			let layer = index / 4
			let opened = layer < layerCount - 1 ? (0..<4).filter { $0 != index % 4 }.map { (layer + 1) * 4 + $0 } : []
			app.append(seamFixtureType(
				named: "Screen\(index)",
				declarations: ["@Forwarded let id: Int", "@Received let service: Service", "@Instantiated let model\(index): Model\(index)"] + opened.map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" },
			))
			app.append(seamFixtureType(
				named: "Model\(index)",
				declarations: ["@Received let id: Int", "@Received let service: Service"] + (opened.isEmpty ? ["@Instantiated let apiHolder: ApiHolder"] : []),
			))
		}
		return [
			ModuleFixture(name: "Inner", packageName: "Shop", swiftFileContent: [
				"public protocol Entry {}",
				"public protocol Client {}",
				seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated let entry: any Entry"]),
				seamFixtureType(named: "ApiHolder", isSeam: true, declarations: ["@Instantiated let client: any Client"]),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Inner\n\n" + $0 }, dependencies: ["Inner"]),
		]
	}
}
