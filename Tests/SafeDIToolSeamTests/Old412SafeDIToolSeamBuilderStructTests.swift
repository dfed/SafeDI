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

/// A seam takes a builder struct for each hole type, one stored function per member, which its initializer only
/// generated code calls calls where the seam binds each level, so what a
/// level's member returns captures only what the calling module reads from it. Its readable initializer takes a closure
/// that takes nothing. The module that calls the seam writes one function per level, each returning that level's struct;
/// a seam that passes up another seam's places takes a struct whose member for that seam returns that seam's struct.
struct Old412SafeDIToolSeamBuilderStructTests: ~Copyable {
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
	mutating func generate_namesCaseOfPlaceReachedAgainThroughLoopOfBuilders_whenPlacesComeFromFacts() async throws {
		// `Hub`'s `T` and `C` each build the other, so the walk keeps `Hub`'s place in two cases, one reached again through
		// the loop, whose fill reads `C`'s `mark`, where the facts hold one. With the places from facts
		// (`NodeRecordsObservation.assemblesPlacesFromFacts`) both cases are carried with the walk's levels, so the place
		// `Shell` passes up from each names a case of `Hub`'s graph: the graph answers what the walk does
		// (`SeamPlaceLevelChecks`), and the code is the walk's.
		let modules = Self.fixtures["tangle"] ?? []
		let walked = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		// Variant for this run: the switch is gone, so the second run compiles the same code instead.
		let assembled = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(assembled.modules.mapValues(\.generatedFiles) == walked.modules.mapValues(\.generatedFiles))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesWhatTheWalkGenerates_whenPlacesComeFromFactsAndFourLayersOfThreeLeadToOnePlace() async throws {
		// `Host`, a seam, builds three `Row`s, each three `Card`s, each three `Tile`s, each three `Panel`s, each of which builds
		// a `gadget` nothing in the module fulfills: eighty-one routes to one place, whose levels beneath `Host`'s are each
		// reached along several routes. With the places from facts (`NodeRecordsObservation.assemblesPlacesFromFacts`) the
		// code is the walk's.
		func layer(named name: String, building built: String, labeled label: String) -> String {
			seamFixtureType(named: name, isSeam: name == "Host", declarations: (1...3).map { "@Instantiated let \(label)\($0): \(built)" })
		}
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Gadget {}",
				layer(named: "Host", building: "Row", labeled: "row"),
				layer(named: "Row", building: "Card", labeled: "card"),
				layer(named: "Card", building: "Tile", labeled: "tile"),
				layer(named: "Tile", building: "Panel", labeled: "panel"),
				seamFixtureType(named: "Panel", declarations: ["@Instantiated let gadget: any Gadget"]),
			]),
		]
		let walked = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		// Variant for this run: the switch is gone, so the second run compiles the same code instead.
		let assembled = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(assembled.modules.mapValues(\.generatedFiles) == walked.modules.mapValues(\.generatedFiles))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsValueACycleDeclaresAgain_whenFillOfReopenedLevelReadsValueTheRouteToItBinds() async {
		// `Step` binds `mark` before it builds another `Screen` through `next`. Inline, the `Live` that fills the second
		// screen's `monitor` reads the first step's `mark`; the level `next` reopens takes its builder from the member `Home`'s
		// first screen called, which carries no `mark`, so the fill would read `nil`.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Live.swift"]):10:5: error: `Live` receives `cache: Cache`, which `Screen` declares between where `Screen` instantiates `stepBuilder: Instantiator<Step>` and where `Screen` instantiates it again. Inline, the `Step` built again receives `Screen`’s `cache`, but SafeDI hands the builder for `Step`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let cache: Cache` on `Step`, so each `Step` receives the `cache` of its own level and hands it on, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Screen.swift"]):9:5: note: `Screen` declares `cache: Cache` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.fixtures["mark"] ?? [], integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Fixtures

	/// Each cell's modules, by the name the cell's test reads it under.
	static let fixtures: [String: [ModuleFixture]] = [
		"boundary": featureAndApp(
			feature: ["public protocol Api {}", seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let api: any Api"])],
			app: [fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: []), seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"])],
		),
		"adopter": featureAndApp(
			feature: [
				"public protocol Api: AnyObject {}",
				seamFixtureType(named: "Navigator", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Leaf", isFinalClass: true, declarations: ["@Instantiated public let api: any Api"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated public let leafBuilder: Instantiator<Leaf>"]),
				seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let navigator: Navigator", "@Instantiated public let logger: Logger", "@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			],
			app: [
				fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received public let logger: Logger"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let home: Home"]),
				"""
				func navigatorIsFreedWhileItsDetailLives() -> Bool {
				    weak var weakNavigator: Navigator?
				    var detail: Detail?
				    do {
				        let home = Root().home
				        weakNavigator = home.navigator
				        detail = home.detailBuilder.instantiate()
				    }
				    return withExtendedLifetime(detail) { weakNavigator == nil }
				}
				""",
			],
		),
		"sendable": featureAndApp(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated public let api: any Api"]),
				seamFixtureType(named: "Worker", isFinalClass: true, declarations: ["@Instantiated public let logger: Logger", "@Instantiated public let detail: Detail"]),
				seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let workerBuilder: SendableInstantiator<Worker>"]),
			],
			app: [fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received public let logger: Logger"]), seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let home: Home"])],
		),
		"twoSendable": featureAndApp(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated public let api: any Api"]),
				seamFixtureType(named: "Inner", isFinalClass: true, declarations: ["@Instantiated public let detail: Detail"]),
				seamFixtureType(named: "Outer", isFinalClass: true, declarations: ["@Instantiated public let innerBuilder: SendableInstantiator<Inner>"]),
				seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let outerBuilder: SendableInstantiator<Outer>"]),
			],
			app: [fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: []), seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let home: Home"])],
		),
		"deep": [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Service: AnyObject {}\npublic protocol Gadget: AnyObject {}",
				seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Navigator", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated public let service: any Service"]),
				seamFixtureType(named: "Innermost", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let logger: Logger", "@Instantiated public let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let navigator: Navigator", "@Instantiated public let innermost: Innermost"]),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Received public let logger: Logger"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let inner: Inner"]),
				"""
				func freedWhileOnlyDetailLives() -> [Bool] {
				    weak var weakInner: Inner?
				    weak var weakNavigator: Navigator?
				    weak var weakLogger: Logger?
				    var detail: Detail?
				    do {
				        let inner = Root().inner
				        weakInner = inner
				        weakNavigator = inner.navigator
				        weakLogger = inner.innermost.logger
				        detail = inner.innermost.detailBuilder.instantiate()
				    }
				    return withExtendedLifetime(detail) { [weakInner == nil, weakNavigator == nil, weakLogger == nil] }
				}
				""",
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		],
		"insideFill": [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Service {}\npublic protocol Gadget {}",
				seamFixtureType(named: "Screen", declarations: ["@Forwarded public let id: Int", "@Instantiated public let service: any Service"]),
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated public let screenBuilder: Instantiator<Screen>", "@Instantiated public let service: any Service"]),
			]),
			ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: [
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
				fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"]),
				seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let inner: Inner"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"""
				@Instantiable(fulfillingAdditionalTypes: [Gadget.self])
				public final class LiveGadget: Instantiable, Gadget {
				    public init(tag: Tag, id: Int?) {
				        self.tag = tag
				        self.id = id
				        LiveGadget.alive += 1
				    }

				    deinit {
				        LiveGadget.alive -= 1
				    }

				    @Received public let tag: Tag
				    @Received(onlyIfAvailable: true) public let id: Int?
				    nonisolated(unsafe) static var alive = 0
				}
				""",
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"]),
				"""
				func liveGadgetsHoldingOnlyScreen() -> Int {
				    var screen: Screen?
				    do {
				        screen = Root().outer.inner.screenBuilder.instantiate(7)
				    }
				    return withExtendedLifetime(screen) { LiveGadget.alive }
				}
				""",
			].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		],
		"tangle": [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				"""
				@Instantiable
				public final class Mark: Instantiable {
				    public init() {
				        Mark.alive += 1
				    }

				    deinit {
				        Mark.alive -= 1
				    }

				    nonisolated(unsafe) public static var alive = 0
				}
				""",
				"""
				@Instantiable
				public final class MarkReader: Instantiable {
				    public init(mark: Mark?) {
				        self.mark = mark
				        MarkReader.alive += 1
				    }

				    deinit {
				        MarkReader.alive -= 1
				    }

				    @Received(onlyIfAvailable: true) public let mark: Mark?
				    nonisolated(unsafe) public static var alive = 0
				}
				""",
				seamFixtureType(named: "T", declarations: ["@Instantiated public let reader: MarkReader", "@Instantiated public let cBuilder: Instantiator<C>", "@Instantiated public let api: any Api"]),
				seamFixtureType(named: "C", declarations: ["@Instantiated public let mark: Mark", "@Instantiated public let tBuilder: Instantiator<T>"]),
				seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let tBuilder: Instantiator<T>", "@Instantiated public let cBuilder: Instantiator<C>"]),
			]),
			ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: [
				seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated public let hub: Hub"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let shell: Shell"]),
				"""
				func liveMarksAndReaders(holdingOnlyLevelAtDepth depth: Int) -> [Int] {
				    var held: Any?
				    do {
				        var t = Root().shell.hub.tBuilder.instantiate()
				        held = t
				        var level = 1
				        while level < depth {
				            let c = t.cBuilder.instantiate()
				            level += 1
				            held = c
				            if level < depth {
				                t = c.tBuilder.instantiate()
				                level += 1
				                held = t
				            }
				        }
				    }
				    return withExtendedLifetime(held) { [Mark.alive, MarkReader.alive] }
				}
				""",
			].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		],
		"builderLabel": featureAndApp(
			feature: ["public protocol Api {}", seamFixtureType(named: "Part", declarations: ["@Instantiated public let api: any Api"]), seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let builder: Instantiator<Part>"])],
			app: [fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: []), seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"])],
		),
		"twoHoleTypes": featureAndApp(
			feature: ["public protocol Api {}\npublic protocol Panel {}", seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let api: any Api", #"@Instantiated(fulfilledByType: "LivePanel") public let panelBuilder: ErasedInstantiator<String, any Panel>"#])],
			app: [fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: []), fulfillingType(named: "LivePanel", fulfilling: "Panel", declarations: ["@Forwarded public let title: String"]), seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"])],
		),
		"lazy": featureAndApp(
			feature: ["public protocol Api {}", seamFixtureType(named: "Logger", isFinalClass: true, declarations: []), seamFixtureType(named: "Detail", declarations: ["@Instantiated public let api: any Api"]), seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let logger: LazilyInstantiated<Logger>", "@Instantiated public let detail: LazilyInstantiated<Detail>"])],
			app: [fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received public let logger: Logger"]), seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"])],
		),
		"twoRoutes": featureAndApp(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Detail", declarations: ["@Instantiated public let api: any Api"]),
				seamFixtureType(named: "A", declarations: ["@Instantiated public let logger: Logger", "@Instantiated public let tag: Tag", "@Instantiated public let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "B", declarations: ["@Instantiated public let logger: Logger", "@Instantiated public let detailBuilder: Instantiator<Detail>"]),
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let aBuilder: Instantiator<A>", "@Instantiated public let bBuilder: Instantiator<B>"]),
			],
			app: [fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received public let logger: Logger", "@Received(onlyIfAvailable: true) public let tag: Tag?"]), seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"])],
		),
		"next": featureAndApp(
			feature: [
				"public protocol Api: AnyObject {}",
				seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Forwarded public let id: Int", "@Instantiated public let api: any Api", "@Instantiated public let next: Instantiator<Screen>"]),
				seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let screenBuilder: Instantiator<Screen>"]),
			],
			app: [
				"""
				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class Live: Instantiable, Api {
				    public init(id: Int) {
				        self.id = id
				        Live.alive += 1
				    }

				    deinit {
				        Live.alive -= 1
				    }

				    @Received public let id: Int
				    nonisolated(unsafe) static var alive = 0
				}
				""",
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let home: Home"]),
				"""
				func liveCountHoldingOnlyScreen(atDepth depth: Int) -> Int {
				    var screen: Screen?
				    do {
				        var current = Root().home.screenBuilder.instantiate(1)
				        for id in 2...depth {
				            current = current.next.instantiate(id)
				        }
				        screen = current
				    }
				    return withExtendedLifetime(screen) { Live.alive }
				}
				""",
			],
		),
		"mark": featureAndApp(
			feature: markFeature,
			app: [fulfillingType(named: "Live", fulfilling: "Api", declarations: ["@Received public let cache: Cache", "@Received(onlyIfAvailable: true) public let mark: Mark?"]), seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"])],
		),
		"reentryThroughOuterSeam": featureAndApp(
			feature: [
				"public protocol HoleService {}",
				seamFixtureType(named: "HoleAnalytics", isFinalClass: true, declarations: []),
				seamFixtureType(named: "HoleOwner", declarations: ["@Received public let holeAnalytics: HoleAnalytics", "@Instantiated public let holeService: any HoleService"]),
				seamFixtureType(named: "HoleSeam", isSeam: true, declarations: ["@Instantiated public let holeAnalytics: HoleAnalytics", "@Instantiated public let holeOwnerBuilder: Instantiator<HoleOwner>"]),
				seamFixtureType(named: "HoleRelay", isSeam: true, declarations: ["@Instantiated public let holeSeamBuilder: Instantiator<HoleSeam>"]),
			],
			app: [
				fulfillingType(named: "HoleImpl", fulfilling: "HoleService", declarations: ["@Received public let holeAnalytics: HoleAnalytics", "@Instantiated public let holeRelayBuilder: Instantiator<HoleRelay>"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let holeSeam: HoleSeam"]),
			],
		),
		"markOnly": featureAndApp(
			feature: markFeature,
			app: [
				fulfillingType(named: "Live", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let home: Home"]),
				"""
				func secondMonitorsMark() -> String {
				    let step = Root().home.screenBuilder.instantiate().stepBuilder.instantiate()
				    let mark = (step.next.instantiate().monitor as? Live)?.mark
				    return mark.map { $0 === step.mark ? "the mark of the first step" : "another mark" } ?? "nil"
				}
				""",
			],
		),
		"repeatedLabel": [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Service: AnyObject {}",
				seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Y", isFinalClass: true, declarations: ["@Instantiated public let service: any Service"]),
				seamFixtureType(named: "X", isFinalClass: true, declarations: ["@Instantiated public let logger: Logger", "@Instantiated public let child: Instantiator<Y>"]),
				seamFixtureType(named: "Innermost", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let tag: Tag", "@Instantiated public let child: Instantiator<X>"]),
				seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let innermost: Innermost"]),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Received public let tag: Tag", "@Received public let logger: Logger"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let inner: Inner"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		],
		"rawLabel": [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Service: AnyObject {}",
				seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Innermost", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let logger: Logger", "@Instantiated public let `my leaf`: any Service"]),
				seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let innermost: Innermost"]),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Received public let logger: Logger"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let inner: Inner"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		],
		"tangleRawLabel": [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				seamFixtureType(named: "Mark", isFinalClass: true, declarations: []),
				seamFixtureType(named: "MarkReader", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
				seamFixtureType(named: "T", declarations: ["@Instantiated public let reader: MarkReader", "@Instantiated public let cBuilder: Instantiator<C>", "@Instantiated public let `my leaf`: any Api"]),
				seamFixtureType(named: "C", declarations: ["@Instantiated public let mark: Mark", "@Instantiated public let tBuilder: Instantiator<T>"]),
				seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated public let tBuilder: Instantiator<T>", "@Instantiated public let cBuilder: Instantiator<C>"]),
			]),
			ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: [
				seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated public let hub: Hub"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let shell: Shell"]),
			].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		],
		"tangleRawStem": [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				seamFixtureType(named: "Mark", isFinalClass: true, declarations: []),
				seamFixtureType(named: "MarkReader", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
				seamFixtureType(named: "T", declarations: ["@Instantiated public let reader: MarkReader", "@Instantiated public let cBuilder: Instantiator<C>", "@Instantiated public let api: any Api"]),
				seamFixtureType(named: "C", declarations: ["@Instantiated public let mark: Mark", "@Instantiated public let tBuilder: Instantiator<T>"]),
				seamFixtureType(named: "`My Hub`", isSeam: true, declarations: ["@Instantiated public let tBuilder: Instantiator<T>", "@Instantiated public let cBuilder: Instantiator<C>"]),
			]),
			ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: [
				seamFixtureType(named: "Shell", isSeam: true, declarations: ["@Instantiated public let hub: `My Hub`"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received(onlyIfAvailable: true) public let mark: Mark?"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let shell: Shell"]),
			].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		],
		"propertyNamedLikeLevelFunction": [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol HoleService {}",
				seamFixtureType(named: "HoleSeam", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let holeService: any HoleService"]),
				seamFixtureType(named: "Wrapper", isFinalClass: true, declarations: ["@Instantiated public let holeSeam: HoleSeam"]),
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				fulfillingType(named: "HoleImpl", fulfilling: "HoleService", declarations: ["@Instantiated public let holeServiceBuilder_HoleSeam: Instantiator<Wrapper>"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let holeSeam: HoleSeam"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		],
		"isolationInAttributes": [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"""
				@Instantiable(generateDependencyTree: true, generatedInitializerAttributes: "@MainActor")
				public final class Inner: Instantiable {
				    @MainActor public init(token: Token, leaf: Leaf) {
				        self.token = token
				        self.leaf = leaf
				    }

				    @Received let token: Token
				    @Instantiated let leaf: Leaf
				}
				""",
				seamFixtureType(named: "Leaf", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Token", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				"""
				@MainActor
				func handWritten(token: Token) -> Inner {
				    Inner(token: token)
				}
				""",
			], swiftFileContentByFilePath: plainDependencyTreeInitializersConfiguration),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"""
				@MainActor
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(token: Token, inner: Inner) {
				        self.token = token
				        self.inner = inner
				    }

				    @Instantiated public let token: Token
				    @Instantiated public let inner: Inner
				}
				""",
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		],
		"nonisolatedInitializerBuildingMainActorTree": [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"""
				@MainActor
				@Instantiable(generateDependencyTree: true)
				public final class Inner: Instantiable {
				    nonisolated public init(token: Token, leaf: Leaf) {
				        self.token = token
				        self.leaf = leaf
				    }

				    @Received let token: Token
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@MainActor
				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}
				""",
				seamFixtureType(named: "Token", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				"""
				@MainActor
				func handWritten(token: Token) -> Inner {
				    Inner(token: token)
				}
				""",
			], swiftFileContentByFilePath: plainDependencyTreeInitializersConfiguration),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"""
				@MainActor
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(token: Token, inner: Inner) {
				        self.token = token
				        self.inner = inner
				    }

				    @Instantiated public let token: Token
				    @Instantiated public let inner: Inner
				}
				""",
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		],
		"nonisolatedInAttributes": [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"""
				@MainActor
				@Instantiable(generateDependencyTree: true, generatedInitializerAttributes: "nonisolated")
				public final class Inner: Instantiable {
				    nonisolated public init(token: Token, leaf: Leaf) {
				        self.token = token
				        self.leaf = leaf
				    }

				    @Received let token: Token
				    @Instantiated let leaf: Leaf
				}
				""",
				seamFixtureType(named: "Leaf", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Token", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				"""
				func handWritten(token: Token) -> Inner {
				    Inner(token: token)
				}
				""",
			], swiftFileContentByFilePath: plainDependencyTreeInitializersConfiguration),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let token: Token", "@Instantiated public let inner: Inner"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		],
	]

	/// `Home`, a seam, builds `Screen`, which instantiates `cache`, a hole `monitor` and `Step`, which binds `mark` before it
	/// builds `Screen` again through `next`.
	private static let markFeature = [
		"public protocol Api: AnyObject {}",
		seamFixtureType(named: "Cache", declarations: []),
		seamFixtureType(named: "Mark", isFinalClass: true, declarations: []),
		seamFixtureType(named: "Step", declarations: ["@Instantiated public let api: any Api", "@Instantiated public let mark: Mark", "@Instantiated public let next: Instantiator<Screen>"]),
		seamFixtureType(named: "Screen", declarations: ["@Instantiated public let cache: Cache", "@Instantiated public let monitor: any Api", "@Instantiated public let stepBuilder: Instantiator<Step>"]),
		seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated public let screenBuilder: Instantiator<Screen>"]),
	]

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects every module of `output` to have compiled, and its generated code to have drawn no warning, where compile
	/// verification is enabled.
	private static func expectCompiles(_ output: MultiModuleTestOutput, sourceLocation: SourceLocation = #_sourceLocation) throws {
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation, sourceLocation: sourceLocation)
		for module in compilation.modules {
			#expect(module.result.exitCode == 0, "\(module.moduleName): \(module.result.stderr)", sourceLocation: sourceLocation)
			#expect(module.generatedCodeWarnings.isEmpty, "\(module.moduleName): \(module.generatedCodeWarnings)", sourceLocation: sourceLocation)
		}
	}

	/// Expects the modules to construct, for each of `probes`, the values the same graph builds with no seam, every tree
	/// built inline.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValuesEqualInlineBuild(modules: [ModuleFixture], probes: [DifferentialValueProbe], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		guard compileVerificationIsEnabled else { return }
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		// Inline, every type is in one module, where no hole is left.
		let moduleNames = Set(modules.map(\.name))
		let inlineFiles = modules.flatMap(\.swiftFileContent).map { file in
			file.components(separatedBy: "\n").filter { line in !moduleNames.contains { line == "import \($0)" } }.joined(separator: "\n")
		}
		let inlineModules = [ModuleFixture(name: "App", packageName: "Other", swiftFileContent: inlineFixture(inlineFiles))]
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// `Feature`, which declares `feature`'s types and generates readable initializers, and `App`, which declares `app`'s.
	private static func featureAndApp(feature: [String], app: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature, swiftFileContentByFilePath: plainDependencyTreeInitializersConfiguration),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// A final class `name` that fulfills `fulfilledType` and declares `declarations`.
	private static func fulfillingType(named name: String, fulfilling fulfilledType: String, declarations: [String]) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", \(fulfilledType)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}
}
