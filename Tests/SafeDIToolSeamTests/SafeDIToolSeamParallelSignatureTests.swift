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

/// A module's seam signatures are settled one level of seam components at a time, the components of a level on as many
/// tasks as there are processors, each task in an ID space of its own; the results are merged in component order. Its
/// roots and seams are then written on as many tasks, and collected in their order. So what a module generates is the
/// same however many tasks there are.
struct SafeDIToolSeamParallelSignatureTests: ~Copyable {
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
	mutating func generate_generatesTheSameCodeAndModuleInfoOnEveryTaskCount_whenLevelsHoldManyIndependentSeams() async throws {
		// Twenty-five seams in three levels: eighteen that reach no seam, six that each reach three of those, and one that
		// reaches the six. Three and four tasks split the first level into runs of six and of four or five, and the second
		// into runs of two or of one and two; the third level is one component, which the module's own task settles.
		// The code of the seams and the root is written in the two runs that the module’s number of bodies gives
		// (`BoundedConcurrency.bodiesPerRootWritingTask`), so on two tasks at most.
		let serial = try await generated(taskCount: 1, verifiesCompilation: true)
		for taskCount in [2, 3, 4] {
			let parallel = try await generated(taskCount: taskCount, verifiesCompilation: false)
			#expect(parallel.files == serial.files, "\(taskCount) tasks generate other code than one task")
			#expect(parallel.seamSignatures == serial.seamSignatures, "\(taskCount) tasks store other seam signatures than one task")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_settlesEachLevelOnSeveralTasks_whenItsSeamsReachTypesOfTheirOwn() async throws {
		// Each of the eighteen inner seams reaches its own leaf, and each of the six middle seams three inner seams of its
		// own: every type a level reaches is reached by one component.
		let levels = try await Self.observedLevels {
			try await generated(taskCount: 4, verifiesCompilation: false)
		}
		#expect(levels == [
			SeamSignatureLevel(componentCount: 18, taskCount: 4),
			SeamSignatureLevel(componentCount: 6, taskCount: 4),
			SeamSignatureLevel(componentCount: 1, taskCount: 1),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_settlesEveryLevelOnSeveralTasks_whenItsSeamsReachMostlyTheSameTypes() async throws {
		// Three layers of three seams, each seam opening every seam of the layer beneath it. The bottom layer's seams each
		// reach their own leaf (six distinct types of six); the middle layer's each reach the bottom layer and its leaves
		// (nine of twenty-one), and the top layer's both layers beneath (twelve of thirty), and every layer is settled on
		// several tasks however many types its seams share.
		let leaves = (0..<3).map { seamFixtureType(named: "Leaf\($0)", declarations: []) }
		let bottom = (0..<3).map { seamFixtureType(named: "Bottom\($0)", isSeam: true, declarations: ["@Instantiated let leaf\($0): Leaf\($0)"]) }
		let middle = (0..<3).map { index in
			seamFixtureType(named: "Middle\(index)", isSeam: true, declarations: (0..<3).map { "@Instantiated let bottom\($0): Bottom\($0)" })
		}
		let top = (0..<3).map { index in
			seamFixtureType(named: "Top\(index)", isSeam: true, declarations: (0..<3).map { "@Instantiated let middle\($0): Middle\($0)" })
		}
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: (0..<3).map { "@Instantiated let top\($0): Top\($0)" })
		let levels = try await Self.observedLevels {
			try await SeamSignatureObservation.$width.withValue(4) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: [root] + top + middle + bottom + leaves,
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					moduleMembershipArguments: ["--module-name", "App"],
				)
			}
		}
		#expect(levels == [
			SeamSignatureLevel(componentCount: 3, taskCount: 3),
			SeamSignatureLevel(componentCount: 3, taskCount: 3),
			SeamSignatureLevel(componentCount: 3, taskCount: 3),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAPlaceTheLazyValueThatClosesALoop_whenOneTaskSettlesAnotherSeamFirst() async throws {
		// `Panel` declares its place before the lazily instantiated `session` that closes the loop, which starts
		// first because it closes the loop, whichever seams the task settles beside `Beta`.
		for taskCount in [1, 2] {
			let output = try await SeamSignatureObservation.$width.withValue(taskCount) {
				try await executeSafeDIToolTest(
					swiftFileContent: [
						"public protocol Badge {}",
						"public protocol Banner {}",
						seamFixtureType(named: "Clock", declarations: []),
						seamFixtureType(named: "Alpha", isSeam: true, declarations: ["@Instantiated let badge: any Badge"]),
						seamFixtureType(named: "Beta", isSeam: true, declarations: ["@Instantiated let session: Session"]),
						seamFixtureType(named: "Session", declarations: [
							"@Instantiated let panelBuilder: Instantiator<Panel>",
							"@Instantiated let sideBuilder: Instantiator<Side>",
						]),
						seamFixtureType(named: "Panel", declarations: [
							"@Instantiated let banner: any Banner",
							"@Instantiated let session: LazilyInstantiated<Session>",
							"@Instantiated let clock: Clock",
						]),
						seamFixtureType(named: "Side", declarations: ["@Instantiated let banner: any Banner"]),
					],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					moduleMembershipArguments: ["--module-name", "App"],
				)
			}
			#expect(try #require(output.generatedFiles)["Beta+SafeDI.swift"] == """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			extension Beta {
			    public typealias __safeDI_BannerBuilt = any Banner

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_BannerCarrier<__safeDI_Built> {
			        public let session: __safeDI_BannerCarrier_Session<__safeDI_Built>

			        public init(session: __safeDI_BannerCarrier_Session<__safeDI_Built>) {
			            self.session = session
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_BannerCarrier_Session<__safeDI_Built> {
			        public let panelBuilder: __safeDI_BannerCarrier_Panel<__safeDI_Built>
			        public let sideBuilder: (Instantiator<Panel>) -> __safeDI_BannerCarrier_Side<__safeDI_Built>

			        public init(panelBuilder: __safeDI_BannerCarrier_Panel<__safeDI_Built>, sideBuilder: @escaping (Instantiator<Panel>) -> __safeDI_BannerCarrier_Side<__safeDI_Built>) {
			            self.panelBuilder = panelBuilder
			            self.sideBuilder = sideBuilder
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_BannerCarrier_Panel<__safeDI_Built> {
			        public let banner: (LazilyInstantiated<Session>, Clock) -> __safeDI_Built

			        public init(banner: @escaping (LazilyInstantiated<Session>, Clock) -> __safeDI_Built) {
			            self.banner = banner
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_BannerCarrier_Side<__safeDI_Built> {
			        public let banner: () -> __safeDI_Built

			        public init(banner: @escaping () -> __safeDI_Built) {
			            self.banner = banner
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_bannerBuilder: __safeDI_BannerCarrier<__safeDI_BannerBuilt>) {
			        @inline(never) func __safeDI_session(up: __safeDI_BannerCarrier_Session<any Banner>) -> Session {
			            let up_panelBuilder = up.panelBuilder
			            let panelBuilder = Instantiator<Panel> {
			                __safeDI_panelBuilder(up: up_panelBuilder, up_above: up)
			            }
			            let up_sideBuilder = up.sideBuilder(panelBuilder)
			            let sideBuilder = Instantiator<Side> {
			                __safeDI_sideBuilder(up: up_sideBuilder)
			            }
			            return Session(panelBuilder: panelBuilder, sideBuilder: sideBuilder)
			        }
			        @inline(never) func __safeDI_panelBuilder(up: __safeDI_BannerCarrier_Panel<any Banner>, up_above: __safeDI_BannerCarrier_Session<any Banner>) -> Panel {
			            let session = LazilyInstantiated<Session> {
			                __safeDI_session(up: up_above)
			            }
			            let clock = Clock()
			            let banner: any Banner = up.banner(session, clock)
			            return Panel(banner: banner, session: session, clock: clock)
			        }
			        @inline(never) func __safeDI_sideBuilder(up: __safeDI_BannerCarrier_Side<any Banner>) -> Side {
			            let banner: any Banner = up.banner()
			            return Side(banner: banner)
			        }
			        let session: Session = __safeDI_session(up: __safeDI_bannerBuilder.session)
			        self.init(session: session)
			    }
			}

			public typealias __safeDI_App_Beta = Beta

			extension Beta {
			    public enum __safeDI_Beta_ECAC36E89623F930 {}
			}
			""", "\(taskCount) tasks")
		}
	}

	/// `App` has sixty-four roots, each over a type of its own, which is enough for the four tasks that write roots. Each calls
	/// two or fewer of eight library types of `Home`, whose places its functions make level by level: those that read nothing
	/// of a root stand in `App`’s file once, before the first root.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheSameFileOnEveryTaskCount_whenManyRootsShareFunctionsTheFileDeclaresOnce() async throws {
		let count = 8
		func fulfilling(_ name: String, _ fulfilled: String, _ declarations: [String]) -> String {
			LibraryAppType(name, .fulfilling(fulfilled), declarations).source(reversed: false, isInOneModule: false, isSendable: false)
		}
		func library(_ name: String, _ declarations: [String]) -> String {
			seamFixtureType(named: name, isSeam: true, isFinalClass: true, declarations: declarations)
		}
		let core = (0..<count).flatMap { index in
			["public protocol Page\(index) {}", library("Core\(index)", ["@Instantiated public let page\(index): any Page\(index)"])]
		}
		let feature = (0..<count).flatMap { index in
			[
				"public protocol Card\(index) {}",
				fulfilling("CardPage\(index)", "Page\(index)", ["@Instantiated public let card\(index): any Card\(index)"]),
				library("Feature\(index)", ["@Instantiated public let core\(index): Core\(index)"]),
			]
		}
		let home = (0..<count).flatMap { index in
			[
				"public protocol Badge\(index) {}",
				fulfilling("BadgeCard\(index)", "Card\(index)", ["@Instantiated public let badge\(index): any Badge\(index)"]),
				library("Home\(index)", ["@Instantiated public let core\(index): Core\(index)", "@Instantiated public let feature\(index): Feature\(index)"]),
			]
		}
		let roots = (0..<64).flatMap { index in
			let homes = Set([index % count, (index * 3 + 1) % count]).sorted().map { "@Instantiated let home\($0): Home\($0)" }
			return [
				seamFixtureType(named: "Part\(index)", declarations: []),
				seamFixtureType(named: "Root\(index)", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let part\(index): Part\(index)"] + homes),
			]
		}
		let app = (0..<count).map { fulfilling("AppBadge\($0)", "Badge\($0)", []) } + roots
		func module(_ name: String, _ sources: [String], dependencies: [String]) -> ModuleFixture {
			ModuleFixture(name: name, packageName: "Shop", swiftFileContent: sources.map { (dependencies.map { "import \($0)\n" } + ["\n", $0]).joined() }, dependencies: dependencies)
		}
		let modules = [
			module("Core", core, dependencies: []),
			module("Feature", feature, dependencies: ["Core"]),
			module("Home", home, dependencies: ["Core", "Feature"]),
			module("App", app, dependencies: ["Core", "Feature", "Home"]),
		]
		var generatedByTaskCount = [Int: [String: String]]()
		for taskCount in [1, 2, 4] {
			let output = try await SeamSignatureObservation.$width.withValue(taskCount) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: taskCount == 1 ? .recordingIssues : .skipped, filesToDelete: &filesToDelete)
			}
			generatedByTaskCount[taskCount] = output.modules["App"]?.generatedFiles
		}
		let generatedOnOneTask = try #require(generatedByTaskCount[1])
		let functionsDeclaredOnce = generatedOnOneTask.values.joined().matches(of: /\nnonisolated func (\w+)/).map { String($0.1) }
		#expect(functionsDeclaredOnce.count == 24)
		#expect(Set(functionsDeclaredOnce).count == 24)
		#expect(generatedByTaskCount[2] == generatedOnOneTask)
		#expect(generatedByTaskCount[4] == generatedOnOneTask)
	}

	/// `Deep`’s `Page` holds a place, and `App` doesn’t list `Deep` among its SafeDI dependencies. `Alone` calls `Feature`’s
	/// library type and builds nothing that fills the place, so it passes the place on. `Beside` calls it too and builds
	/// `Live`, which fills it. One task settles both, or each settles on a task of its own.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesPlaceOn_whenLibraryTypeSettledOnTheSameTaskBuildsWhatFillsIt() async throws {
		let modules = [
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: ["public protocol Place {}"], dependencies: []),
			ModuleFixture(name: "Deep", packageName: "Shop", swiftFileContent: ["import Base\n\n" + seamFixtureType(named: "Page", isFinalClass: true, declarations: ["@Instantiated public let place: any Place"])], dependencies: ["Base"]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["import Base\nimport Deep\n\n" + seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let page: Page"])], dependencies: ["Base", "Deep"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				LibraryAppType("Live", .fulfilling("Place")).source(reversed: false, isInOneModule: false, isSendable: false),
				seamFixtureType(named: "Alone", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let home: Home"]),
				seamFixtureType(named: "Beside", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let home: Home", "@Instantiated public let live: Live"]),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let alone: Alone", "@Instantiated public let beside: Beside"]),
			].map { "import Base\nimport Feature\n\n" + $0 }, dependencies: ["Base", "Feature"]),
		]
		var generated = [[String: String]?]()
		for taskCount in [1, 2] {
			let output = try await SeamSignatureObservation.$width.withValue(taskCount) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .recordingIssues, filesToDelete: &filesToDelete)
			}
			generated.append(output.modules["App"]?.generatedFiles)
		}
		let settledTogether = try #require(generated[0])
		#expect(settledTogether == generated[1])
		// `Root` fills the place `Alone` passes on.
		let builderTypes = settledTogether.values.joined().matches(of: /func (\w+)\(\) -> __safeDI_App_Alone\.(\w+)</).map { "\($0.1) \($0.2)" }
		#expect(builderTypes == ["__safeDI_placeBuilder __safeDI_PlaceCarrier"])
	}

	/// Seventy library types of one level, each over a place of its own: one task settles them in two groups
	/// (`DependencyTreeGenerator.settledTogether`), and each of four in one.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheSameFile_whenLibraryTypesOfOneLevelSettleInSeveralGroups() async throws {
		let feature = (0..<70).flatMap { index in
			[
				"public protocol Place\(index) {}",
				seamFixtureType(named: "Panel\(index)", isFinalClass: true, declarations: ["@Received public let shared: Shared", "@Instantiated public let place\(index): any Place\(index)"]),
				seamFixtureType(named: "Library\(index)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let shared: Shared", "@Instantiated public let panel\(index)Builder: Instantiator<Panel\(index)>"]),
			]
		} + [seamFixtureType(named: "Shared", isFinalClass: true, declarations: [])]
		let modules = [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature, dependencies: [])]
		var generated = [[String: String]?]()
		for taskCount in [1, 4] {
			let output = try await SeamSignatureObservation.$width.withValue(taskCount) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: taskCount == 1 ? .recordingIssues : .skipped, filesToDelete: &filesToDelete)
			}
			generated.append(output.modules["Feature"]?.generatedFiles)
		}
		let settledInTwoGroups = try #require(generated[0])
		#expect(settledInTwoGroups == generated[1])
	}

	/// Which library types one task settles together follows the number of tasks, so what one says must not reach another.
	/// Each module holds, beside its own library types, five on each of the first four levels.
	@Test(arguments: ["200102", "200116", "200605"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesTheSameCodeOnEveryTaskCount_whenLibraryTypesOfFrozenAppSettleBesideOthers(app: String, reversed: Bool) async throws {
		let modules = FrozenApp(seed: app, from: libraryOwnTreeFrozenApps.merging(libraryOwnTreeFrozenBlockers) { production, _ in production })
			.modules(reversed: reversed, addedFiles: { ["LibrariesBeside.swift": Self.librariesOnFourLevels(of: $0)] })
		var generatedByTaskCount = [Int: [String: [String: String]]]()
		for taskCount in [1, 2, 4, 10, 18] {
			let output = try await SeamSignatureObservation.$width.withValue(taskCount) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			generatedByTaskCount[taskCount] = output.modules.mapValues(\.generatedFiles)
		}
		let generatedOnOneTask = try #require(generatedByTaskCount[1])
		#expect(generatedOnOneTask.values.contains { !$0.isEmpty }, "The app generates nothing, so its comparison shows nothing.")
		for (taskCount, generated) in generatedByTaskCount.sorted(by: { $0.key < $1.key }) {
			#expect(generated == generatedOnOneTask, "The app generates other code on \(taskCount) tasks than on one.")
		}
	}

	// MARK: Private

	/// Library types of the module `moduleName` on four levels, five on each, where each builds one of the level beneath it
	/// and holds a place of its own.
	private static func librariesOnFourLevels(of moduleName: String) -> String {
		var declarations = ["import SafeDI"]
		for level in 0..<4 {
			for position in 0..<5 {
				let type = "\(moduleName)Beside\(level)x\(position)"
				var properties = ["@Instantiated let beside\(level)x\(position)Place: any \(type)Place"]
				if level > 0 {
					properties.append("@Instantiated let beside\(level - 1)x\(position)Builder: Instantiator<\(moduleName)Beside\(level - 1)x\(position)>")
				}
				declarations.append("public protocol \(type)Place {}")
				declarations.append(seamFixtureType(named: type, isSeam: true, declarations: properties))
			}
		}
		return declarations.joined(separator: "\n\n")
	}

	/// The levels of seam components the module's own signature computation settles while `body` runs, in level order.
	private static func observedLevels(_ body: () async throws -> some Any) async throws -> [SeamSignatureLevel] {
		let (stream, continuation) = AsyncStream.makeStream(of: SeamSignatureLevel.self)
		_ = try await SeamSignatureObservation.$observesLevels.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await body()
		}
		continuation.finish()
		var levels = [SeamSignatureLevel]()
		for await level in stream {
			levels.append(level)
		}
		return levels
	}

	private var filesToDelete: [URL]

	/// What a module generates: its files' code, and the seam signatures its module info file stores, as JSON whose
	/// fixture directory, which each run names anew, is spelled `FIXTURES`.
	private struct Generated {
		let files: [String: String]
		let seamSignatures: String
	}

	/// What the module of twenty-five seams generates when `taskCount` tasks settle each level of its seam components.
	private mutating func generated(taskCount: Int, verifiesCompilation: Bool) async throws -> Generated {
		let token = """
		@Instantiable
		public struct Token: Instantiable {
		    public init() {}
		}
		"""
		let innerSeams = (0..<18).flatMap { index in
			[
				seamFixtureType(named: "Leaf\(index)", declarations: ["@Received let token: Token"]),
				seamFixtureType(named: "Inner\(index)", isSeam: true, declarations: ["@Instantiated let leaf\(index): Leaf\(index)"]),
			]
		}
		let middleSeams = (0..<6).map { index in
			seamFixtureType(named: "Middle\(index)", isSeam: true, declarations: (0..<3).map { "@Instantiated let inner\(3 * index + $0): Inner\(3 * index + $0)" })
		}
		let outerSeam = seamFixtureType(named: "Outer", isSeam: true, declarations: (0..<6).map { "@Instantiated let middle\($0): Middle\($0)" })
		let root = seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let token: Token", "@Instantiated let outer: Outer"])
		let output = try await SeamSignatureObservation.$width.withValue(taskCount) {
			try await executeSafeDIToolTest(
				swiftFileContent: [token, root, outerSeam] + middleSeams + innerSeams,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: !verifiesCompilation,
				moduleMembershipArguments: ["--module-name", "App"],
			)
		}
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys]
		let seamSignatures = try #require(output.moduleInfoFile?.seamSignatures).decoded
		#expect(seamSignatures.count == 25)
		let fixtureDirectory = URL(fileURLWithPath: output.fixtures["Token.swift"]).deletingLastPathComponent().path
		return try Generated(
			files: #require(output.generatedFiles),
			seamSignatures: String(decoding: encoder.encode(seamSignatures), as: UTF8.self)
				.replacingOccurrences(of: fixtureDirectory, with: "FIXTURES"),
		)
	}
}
