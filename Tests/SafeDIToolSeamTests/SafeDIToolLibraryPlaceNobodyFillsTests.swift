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
@testable import SafeDIToolTestSupport

/// `ProfileScreen` and `PostScreen`, screens of two modules, open each other, and a profile has a place for a `Banner`, built only if
/// available. `HomeScreen` opens a profile, and holds a `FeedScreen` that opens posts and a `ChatScreen` that opens the sender’s
/// profile. `MainScene`, a library type of the module above them all, holds the `HomeScreen`. Its own code has no way to the place in
/// a later profile, which matters only to a module that fills the place.
struct SafeDIToolLibraryPlaceNobodyFillsTests: ~Copyable {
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

	/// `nil` is right in each profile, so no module has anything to report.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsEveryProfileWithoutBanner_whenNoModuleFillsIt(isSenderSendable: Bool, reversed: Bool) async throws {
		for isSceneBeneathApp in [false, true] {
			try await compareWithOneModule(Self.app(isSenderSendable: isSenderSendable, isSceneBeneathApp: isSceneBeneathApp, fillingBannerIn: nil), reversed: reversed)
		}
	}

	/// What the error advises.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsBannerOfEveryProfile_whenModuleOfSceneFillsIt(isSenderSendable: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(isSenderSendable: isSenderSendable, isSceneBeneathApp: true, fillingBannerIn: .scenes), reversed: reversed)
	}

	/// The scene’s module can’t know what a module above it fills, so that one is told, whether it reads the scene’s module from its
	/// file or from its sources.
	@Test(arguments: MultiModuleIntegration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnreachableOpenPlaceInFillingModule_whenModuleAboveSceneFillsBanner(integration: MultiModuleIntegration, isSenderSendable: Bool) async {
		for reversed in [false, true] {
			await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
				"""
				\(Self.path(inModule: "App", in: fixtures, integration: integration)):9:1: error: SafeDI cannot hand every `ProfileScreen` in `MainScene`’s dependency tree what the caller of `MainScene` builds for `banner: (any Banner)?`: the tree builds `ProfileScreen` again in a dependency loop, where nothing on the way round hands it on. To fix this, declare an @Instantiable type that fulfills `Banner` in module `Scenes` or a module it lists among its SafeDI dependencies, so `MainScene`’s tree builds it.
				"""
			}) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.app(isSenderSendable: isSenderSendable, isSceneBeneathApp: true, fillingBannerIn: .app).modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
		}
	}

	/// Something has to build a required place, so the scene’s own module is refused whatever stands above it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnreachableOpenPlaceInModuleOfScene_whenBannerIsRequired(isSenderSendable: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Scenes", diagnostics: { fixtures in
			"""
			\(Self.path(inModule: "Scenes", in: fixtures, integration: .moduleInfo)):12:5: error: SafeDI cannot hand every `ProfileScreen` in `ProfileScreen`’s dependency tree what the caller of `ProfileScreen` builds for `banner: any Banner`: the tree builds `ProfileScreen` again beneath a type of another module, and only that module’s code can read it there. To fix this, declare an @Instantiable type that fulfills `Banner` in module `Scenes` or a module it lists among its SafeDI dependencies, so `ProfileScreen`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(isSenderSendable: isSenderSendable, isSceneBeneathApp: true, isBannerRequired: true, fillingBannerIn: .app).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A test sets the banner once, for every profile that the scene leads to.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEveryProfileTheBannerThatTestSets_whenNoModuleFillsIt(reversed: Bool) async throws {
		let app = Self.app(isSenderSendable: false, isSceneBeneathApp: false, fillingBannerIn: nil)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: "[Bool](repeating: true, count: 12)",
			splitProbe: """
			{
				let banner = TestBanner()
				let home = MainScene.mock(safeDIOverrides: .init(banner: banner)).home as! HomeScreen
				let profileOfPost = (home.feed as! FeedScreen).post.instantiate() as! PostScreen
				var profiles = [home.profile.instantiate(), (home.chat as! ChatScreen).sender.instantiate(), profileOfPost.author.instantiate()].map { $0 as! ProfileScreen }
				var isBannerSet = [Bool]()
				for _ in 1...4 {
					isBannerSet += profiles.map { $0.banner === banner }
					profiles = profiles.map { ($0.post.instantiate() as! PostScreen).author.instantiate() as! ProfileScreen }
				}
				return isBannerSet
			}()
			""",
			filesToDelete: &files,
		)
	}

	/// The app fills a place that each of many modules passes up. Its run works out the scene’s module alone, since the others write
	/// no part of the loop. A run that reads their files does so only once it has an error, which it reports after reading all anew.
	/// Before it reports one, it asks each module’s stored steps once whether a value could go wrong: two steps a module.
	@Test(arguments: [(MultiModuleIntegration.moduleInfo, [54, 62, 78]), (.swiftPackagePlugin, [27, 31, 39])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksModuleOfSceneAlone_whenManyModulesPassBannerUp(integration: MultiModuleIntegration, expectedSteps: [Int]) async throws {
		var steps = [Int]()
		for windowCount in [2, 4, 8] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			await #expect(throws: (any Error).self) {
				try await GenerationWork.$observerOfAskedModules.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: Self.app(isSenderSendable: false, isSceneBeneathApp: true, windowCount: windowCount, fillingBannerIn: .app).modules(reversed: false), integration: integration, compileVerification: .skipped, filesToDelete: &files)
				}
			}
			steps.append(work.recorded.reduce(0) { $1.step == .listingTypesBeneathLibraryTypes ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == expectedSteps)
	}

	// MARK: Apps

	private enum ModuleOfBanner {
		case scenes
		case app
	}

	/// - Parameters:
	///   - isSenderSendable: Whether `ChatScreen` opens the sender’s profile with a `Sendable` instantiator.
	///   - isSceneBeneathApp: Whether `MainScene` stands in a module of its own, beneath the app’s.
	///   - windowCount: How many modules pass the place up, each with a library type that holds the one before it.
	private static func app(isSenderSendable: Bool, isSceneBeneathApp: Bool, isBannerRequired: Bool = false, windowCount: Int = 0, fillingBannerIn moduleOfBanner: ModuleOfBanner?) -> LibraryOwnTreeApp {
		let sender = isSenderSendable ? "SendableErasedInstantiator<(), any Profile>" : "ErasedInstantiator<(), any Profile>"
		let banner = isBannerRequired ? "any Banner" : "(any Banner)?"
		let saleBanner = """
		@Instantiable(fulfillingAdditionalTypes: [(any Banner).self])
		public final class SaleBanner: Instantiable, Banner, @unchecked Sendable {
		    public init() {}
		}
		"""
		let imports = ["Base", "Chats", "Feeds", "Homes", "Posts", "Profiles"]
		func importing(_ modules: [String]) -> String {
			(modules + ["SafeDI"]).sorted().map { "import \($0)" }.joined(separator: "\n")
		}
		let windows = (0..<windowCount).map { index in
			let below = index == 0 ? "MainScene" : "Window\(index - 1)"
			return """
			// module: Windows\(index) package: shop
			\(importing(imports + ["Scenes"] + (0..<index).map { "Windows\($0)" }))
			@Instantiable(generateDependencyTree: true)
			public final class Window\(index): Instantiable, @unchecked Sendable {
			    public init(below: \(below)) { self.below = below }
			    @Instantiated public let below: \(below)
			}

			"""
		}.joined()
		let held = windowCount == 0 ? "MainScene" : "Window\(windowCount - 1)"
		var app = LibraryOwnTreeApp(name: "place-nobody-fills", text: """
		// module: Base package: shop
		import SafeDI
		public protocol Banner: AnyObject, Sendable {}
		public protocol Chat: AnyObject, Sendable {}
		public protocol Feed: AnyObject, Sendable {}
		public protocol Home: AnyObject, Sendable {}
		public protocol Post: AnyObject, Sendable {}
		public protocol Profile: AnyObject, Sendable {}
		// module: Posts package: shop
		\(importing(["Base"]))
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Post).self])
		public final class PostScreen: Instantiable, Post, @unchecked Sendable {
		    public init(author: ErasedInstantiator<(), any Profile>) { self.author = author }
		    @Instantiated(fulfilledByType: "ProfileScreen") public let author: ErasedInstantiator<(), any Profile>
		}
		// module: Profiles package: shop
		\(importing(["Base"]))
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Profile).self])
		public final class ProfileScreen: Instantiable, Profile, @unchecked Sendable {
		    public init(post: ErasedInstantiator<(), any Post>, banner: \(banner)) { self.post = post; self.banner = banner }
		    @Instantiated(fulfilledByType: "PostScreen") public let post: ErasedInstantiator<(), any Post>
		    @Instantiated\(isBannerRequired ? "" : "(onlyIfAvailable: true)") public let banner: \(banner)
		}
		// module: Feeds package: shop
		\(importing(["Base"]))
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Feed).self])
		public final class FeedScreen: Instantiable, Feed, @unchecked Sendable {
		    public init(post: ErasedInstantiator<(), any Post>) { self.post = post }
		    @Instantiated(fulfilledByType: "PostScreen") public let post: ErasedInstantiator<(), any Post>
		}
		// module: Chats package: shop
		\(importing(["Base"]))
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Chat).self])
		public final class ChatScreen: Instantiable, Chat, @unchecked Sendable {
		    public init(sender: \(sender)) { self.sender = sender }
		    @Instantiated(fulfilledByType: "ProfileScreen") public let sender: \(sender)
		}
		// module: Homes package: shop
		\(importing(["Base", "Chats", "Profiles"]))
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Home).self])
		public final class HomeScreen: Instantiable, Home, @unchecked Sendable {
		    public init(feed: any Feed, chat: any Chat, profile: ErasedInstantiator<(), any Profile>) { self.feed = feed; self.chat = chat; self.profile = profile }
		    @Instantiated public let feed: any Feed
		    @Instantiated public let chat: any Chat
		    @Instantiated(fulfilledByType: "ProfileScreen") public let profile: ErasedInstantiator<(), any Profile>
		}
		// module: \(isSceneBeneathApp ? "Scenes" : "App") package: shop
		\(importing(imports))
		\(moduleOfBanner == .scenes ? saleBanner : "")
		@Instantiable(generateDependencyTree: true, generateMock: true)
		public final class MainScene: Instantiable, @unchecked Sendable {
		    public init(home: any Home) { self.home = home }
		    @Instantiated public let home: any Home
		}
		\(isSceneBeneathApp ? "\(windows)// module: App package: shop\n\(importing(imports + ["Scenes"] + (0..<windowCount).map { "Windows\($0)" }))" : "final class TestBanner: Banner {}")
		\(moduleOfBanner == .app ? saleBanner : "")
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(scene: \(held)) { self.scene = scene }
		    @Instantiated public let scene: \(held)
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		app.dependsOnlyOnImports = true
		return app
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The path at which `integration` names the file of the module `module` in a diagnostic.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func path(inModule module: String, in fixtures: [String: FixturePaths], integration: MultiModuleIntegration) -> String {
		switch integration {
		case .moduleInfo:
			fixtures[module]!["\(module).swift"]
		case .swiftPackagePlugin:
			NormalizedFilePath(fixtures[module]!.compilerPath(of: "\(module).swift")).path
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, modulesBeneath: { $0 }, filesToDelete: &files)
	}
}
