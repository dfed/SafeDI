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

/// Where a library’s signature says that a value is lost behind a `@Sendable` function on some way round a loop, SafeDI follows every
/// value of the app before it reports that (`DependencyTreeGenerator.followValues(ofRoots:refusedRoots:hasOtherErrors:in:of:foreignSeamRoots:)`).
struct SafeDIToolLibraryLoopValuesFollowedTests: ~Copyable {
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

	@Test(arguments: [filesThatSyncLinkedLibraries, playerWhoseEveryWayRoundMakesQueue, notesWhoseLinksOpenNotebook, filesBesideScreensThatOpenEachOther, libraryWhoseSharedFolderIsSearched, albumsThatGuestsShare(onlyIfAvailable: false), albumsThatGuestsShare(onlyIfAvailable: true), shopWithSimilarProducts(onlyIfAvailable: false), shopWithSimilarProducts(onlyIfAvailable: true)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEveryRoundNearestValue_whenNoWayRoundLosesIt(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			// Deliberate gap: a builder of a notebook holds the root's author, though each notebook makes its own.
			judgesRetention: app.name != Self.notesWhoseLinksOpenNotebook.name,
			filesToDelete: &files,
		)
	}

	/// `Keypad` is built for a place of `Floor`, a library type that fills a place of `Building`, another one. Its key is the one that `Building`
	/// is forwarded, which the function for the keypad is handed before the lamp of `Floor`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesValueForwardedToOuterLibraryType_whenPlaceIsInLibraryTypeThatFillsPlaceOfIt(reversed: Bool) async throws {
		let app = Self.buildingWhoseKeypadsReadKey
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			let street = Root().street
			return [Key(), Key()].map { key in
				let building = street.town.homeBuilder.instantiate(key) as! Building
				let floor = building.levelBuilder.instantiate(Lamp()) as! Floor
				return (floor.padBuilder.instantiate() as! Keypad).key === key
			}
		}()
		"""
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: probe,
			splitProbe: probe,
			filesToDelete: &files,
		)
	}

	/// The same apps, except that the app's module keeps its tree in a library type of its own, which its root builds. The one after the shops
	/// takes its folder from the root, as every type does that would otherwise find none. The last one may take a lock from the root, which its
	/// code hands a `@Sendable` function too.
	@Test(arguments: [filesThatSyncLinkedLibraries, filesBesideScreensThatOpenEachOther, shopWithSimilarProducts(onlyIfAvailable: false), shopWithSimilarProducts(onlyIfAvailable: true)].map { keepingTreeInLibraryType($0) } + [filesWhoseLibraryTypeTakesFolder, shopWhoseShadeMayTakeLock], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEveryRoundNearestValue_whenLibraryTypeOfAppsModuleHoldsTheLoop(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			judgesRetention: true,
			filesToDelete: &files,
		)
	}

	/// `ProfileBadge` would find no profile either where the tree is in a library type of the app's module. Where the root makes a profile
	/// too, the badge would be handed that one, or none, instead of the guest's.
	@Test(arguments: [nil, "profile: Profile"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenWayRoundLosesValueInLibraryTypeOfAppsModule(valueOfRoot: String?) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: `ProfileBadge` receives `profile: Profile?`, which `GuestTab` declares outside the `@Sendable` function that builds `postActions: any PostActions`, and SafeDI hands the builder for `CommentActions`’s `authorBadge: any AuthorBadge` (`authorBadge` of `authorBadgeSendableBuilder`) only what that function binds. Move `ProfileBadge` to module `Social` or a module that `Social` lists among its SafeDI dependencies.
			\(fixtures["Feed"]!["Feed.swift"]):15:2: note: `GuestTab` declares `profile: Profile` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.keepingTreeInLibraryType(Self.feedWhoseGuestTabLosesProfile, besideValueOfRoot: valueOfRoot).modules(reversed: true), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The app follows its values through what the files of the three libraries say that their types do. Where one library's file holds that cut
	/// short, or not at all, the run reads the library's declarations instead.
	@Test(arguments: ["Sync", "Links", "Files"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesSameCodeAsFromIntactFile_whenFileOfCalledLibraryLacksSteps(library: String, isCutShort: Bool) async throws {
		let modules = Self.filesThatSyncLinkedLibraries.modules(reversed: false)
		let libraries = try await executeSafeDIToolMultiModuleTest(modules: modules.dropLast(), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let app = try #require(modules.last)
		let paths = try modules.dropLast().map { try #require(libraries.modules[$0.name]?.moduleInfoOutputPath) }
		let intact = try await Self.generatedCode(of: app, readingLibrariesAt: paths, filesToDelete: &filesToDelete)
		#expect(intact?.isEmpty == false)

		let file = try #require(libraries.modules[library]?.moduleInfoFile)
		let steps = try #require(file.bodySteps)
		#expect(!steps.encoding.isEmpty)
		try ModuleInfoFile(
			moduleName: file.moduleName,
			ownEntryChecksum: file.ownEntryChecksum,
			packageName: file.packageName,
			dependencyModuleNames: file.dependencyModuleNames,
			imports: file.imports,
			mockImports: file.mockImports,
			instantiables: file.instantiables,
			configurations: file.configurations,
			filesWithUnexpectedNodes: file.filesWithUnexpectedNodes,
			conditionalCompilationDecisions: file.conditionalCompilationDecisions,
			instantiableTypeNamesInAnyClause: file.instantiableTypeNamesInAnyClause,
			plainTypeDeclarations: file.plainTypeDeclarations,
			seamSignatures: file.seamSignatures,
			publicMockPlans: file.publicMockPlans,
			bodySteps: isCutShort ? ModuleBodySteps(encoding: steps.encoding.dropLast()) : nil,
			typesOfCalledSeamsTakingABuilder: file.typesOfCalledSeamsTakingABuilder,
			activeCompilationConditions: file.activeCompilationConditions,
			view: file.view,
		).moduleInfoData.write(to: URL(fileURLWithPath: #require(libraries.modules[library]?.moduleInfoOutputPath)))

		// The run tells of the steps that threw, which shows that it read those of this library.
		let (failedBlocks, failedBlocksContinuation) = AsyncStream<StoredBlockDecodeObservation.Block>.makeStream()
		let code = try await StoredBlockDecodeObservation.$failureObserver.withValue(TaskLocalFunction { failedBlocksContinuation.yield($0) }) {
			try await Self.generatedCode(of: app, readingLibrariesAt: paths, filesToDelete: &filesToDelete)
		}
		failedBlocksContinuation.finish()
		var blocksThatThrew = [StoredBlockDecodeObservation.Block]()
		for await block in failedBlocks {
			blocksThatThrew.append(block)
		}
		#expect(blocksThatThrew == (isCutShort ? [.bodySteps] : []))
		#expect(code == intact)
	}

	/// Each page's menu leads back to the start page of a tour that the app opens through two more libraries. The app's module may list its top
	/// library alone, as a Tuist project does, whose file then holds a copy of what the code of the libraries beneath it does. The run follows
	/// the app's values through all of them either way. Without the steps in the copies it read every file twice, and computed the code of all
	/// the libraries again.
	@Test(arguments: [["Shop"], ["Frames", "Tours", "Shop"]])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsValuesThroughEveryLibraryAndReadsEachFileOnce_whenAppListsSomeLibraries(librariesListed: [String]) async throws {
		let libraries = try await executeSafeDIToolMultiModuleTest(modules: Self.librariesOfTourWhoseMenuLeadsBack, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let app = ModuleFixture(name: "App", packageName: "shop", swiftFileContent: ["""
		import Frames
		import SafeDI
		import Shop
		\(seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let shop: Shop"]))
		@Instantiable(fulfillingAdditionalTypes: [(any Banner).self])
		public final class SaleBanner: Instantiable, Banner {
		    public init() {}
		}
		"""], dependencies: librariesListed)
		let work = GenerationWorkTotals()
		let code = try await GenerationWork.$observer.withValue(work.observer) {
			try await Self.generatedCode(of: app, readingLibrariesAt: librariesListed.map { try #require(libraries.modules[$0]?.moduleInfoOutputPath) }, filesToDelete: &filesToDelete)
		}
		#expect(code?.isEmpty == false)
		#expect(!work.recorded.contains { $0.step == .generatingAgainWithoutStoredBlocks })
		#expect(work.recorded.filter { $0.step == .followingValuesThroughLoops }.map(\.elementCount) == [157])
	}

	/// A library’s file says what its types do where one of them leads to a place, so that an app’s values can be followed there.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesWhatLibraryTypesDoIntoFileOfLibrary_whenOneOfThemLeadsToPlace() async throws {
		let app = Self.app("a clock with a hand that the app fills, and a calendar without a place", """
		// module: Clocks package: shop
		public protocol Hand: Sendable {}
		\(Self.type("Dial", ["@Instantiated let hand: any Hand"]))
		\(Self.type("Clock", isLibraryType: true, ["@Instantiated let dial: Dial"]))
		// module: Calendars package: shop
		\(Self.type("Day", []))
		\(Self.type("Calendar", isLibraryType: true, ["@Instantiated let day: Day"]))
		// module: App package: shop
		import Calendars
		import Clocks
		\(Self.type("GoldHand", conformance: "Hand", fulfilling: "(any Hand)", []))
		\(Self.type("Root", isRoot: true, ["@Instantiated let clock: Clock", "@Instantiated let calendar: Calendar"]))
		""")
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		let steps = try #require(try output.modules["Clocks"]?.moduleInfoFile?.bodyStepsReadBack)
		#expect(steps.names.sorted() == ["Clock", "Clock Hand Hand plain", "Clock Hand Hand plain Dial", "Dial", "Hand", "__safeDI_handBuilder", "dial", "hand"])
		#expect(try output.modules["Calendars"]?.moduleInfoFile?.bodyStepsReadBack == StoredBodySteps.none)
	}

	/// `GuestTab` makes a profile for `PostList`, and the badge of the comments finds none once `FriendsScreen` opens the feed through its
	/// `Sendable` builder.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenWayRoundLosesValue() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: `ProfileBadge` receives `profile: Profile?`, which `GuestTab` declares outside the `@Sendable` function that builds `postActions: any PostActions`, and SafeDI hands the builder for `CommentActions`’s `authorBadge: any AuthorBadge` (`authorBadge` of `authorBadgeSendableBuilder`) only what that function binds. Move `ProfileBadge` to module `Social` or a module that `Social` lists among its SafeDI dependencies.
			\(fixtures["Feed"]!["Feed.swift"]):15:2: note: `GuestTab` declares `profile: Profile` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.feedWhoseGuestTabLosesProfile.modules(reversed: true), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// In this order `CommentScreen` makes its profile before it makes the builder for the friends, which hands the profile on. With the builder
	/// first the badge would find none.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenValueIsNearestInOnePropertyOrderAlone() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: `ProfileBadge` receives `profile: Profile?`, which `GuestTab` declares outside the `@Sendable` function that builds `postActions: any PostActions`, and SafeDI hands the builder for `CommentActions`’s `authorBadge: any AuthorBadge` (`authorBadge` of `authorBadgeSendableBuilder`) only what that function binds. Move `ProfileBadge` to module `Social` or a module that `Social` lists among its SafeDI dependencies.
			\(fixtures["Feed"]!["Feed.swift"]):15:2: note: `GuestTab` declares `profile: Profile` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.feedWhoseCommentsMakeProfile.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Every badge gets the nearest theme, but the root’s code also hands `nil` on a way that nothing opens, where `Badge` requires a theme.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenCodeWouldHandNilForRequiredValue(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Badge` receives `theme: Theme`, which `SharedReader` declares outside the `@Sendable` function that builds `articleAction: any ArticleAction`, and SafeDI hands the builder for `ShareAction`’s `shareBadge: any ShareBadge` (`shareBadge` of `shareBadgeSendableBuilder`) only what that function binds. Move `Badge` to module `Sharing` or a module that `Sharing` lists among its SafeDI dependencies.
			\(fixtures["Sharing"]!["Sharing.swift"]):\(reversed ? 12 : 13):2: note: `SharedReader` declares `theme: Theme` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.readerSharedInsideReader.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `SharingFeature` leads into the loop at `Reader` and at `SharePreview`. Which of the two comes first in its properties decides whether the
	/// badge is handed the theme: as written it is, and reversed it isn't.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenPropertyOrderDecidesWhichLevelIsTaken(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Badge` receives `theme: Theme?`, which `ShareSheet` declares outside the `@Sendable` function that builds `pageAction: any PageAction`, and SafeDI hands the builder for `ShareAction`’s `shareBadge: any ShareBadge` (`shareBadge` of `shareBadgeSendableBuilder`) only what that function binds. Move `Badge` to module `Sharing` or a module that `Sharing` lists among its SafeDI dependencies.
			\(fixtures["Sharing"]!["Sharing.swift"]):\(reversed ? 19 : 18):2: note: `ShareSheet` declares `theme: Theme` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.pageSharedFromPreview.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// As written, `Foyer` is bound before the yard beside it, which hands its rooms the window that `Foyer` was handed. Reversed, the yard
	/// makes a window of its own, whose panes lose the mat of later rounds.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenLevelOfSiblingIsTakenInOnePropertyOrderAlone(foyerIsInCellar: Bool, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `mat: Mat?`, which `Foyer` declares between where `Foyer` instantiates `yard: Yard` and where `Foyer` instantiates it again. Inline, the `Yard` built again receives `Foyer`’s `mat`, but SafeDI can hand the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the `mat` of an earlier level of that cycle. Move `Pane` to module `Homes` or a module that `Homes` lists among its SafeDI dependencies.
			\(fixtures["Homes"]!["Homes.swift"]):\(reversed ? 17 : 18):2: note: `Foyer` declares `mat: Mat` here.
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `mat: Mat?`, which `Foyer` declares between where `House` instantiates `yard: Yard` and where `Foyer` instantiates it again. Inline, the `Yard` built again receives `Foyer`’s `mat`, but SafeDI can hand the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the `mat` of an earlier level of that cycle. Move `Pane` to module `Homes` or a module that `Homes` lists among its SafeDI dependencies.
			\(fixtures["Homes"]!["Homes.swift"]):\(reversed ? 17 : 18):2: note: `Foyer` declares `mat: Mat` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.houseWithYardBesideFoyer(inCellar: foyerIsInCellar).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Each way round `Table` hands one of its cards on under another name or makes it anew, so the cards stand in more ways than are
	/// followed, though every type gets the right ones.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenFollowingValuesTakesTooManySteps() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: `FolderSyncLog` receives `folder: Folder`, which `LinkImport` declares outside the `@Sendable` function that builds `linkAction: any LinkAction`, and SafeDI hands the builder for `SyncLinkedLibrary`’s `syncLog: any SyncLog` (`syncLog` of `syncLogSendableBuilder`) only what that function binds. Move `FolderSyncLog` to module `Files` or a module that `Files` lists among its SafeDI dependencies.
			\(fixtures["Files"]!["Files.swift"]):12:2: note: `LinkImport` declares `folder: Folder` here.
			\(fixtures["App"]!["App.swift"]):7:2: error: `FolderSyncLog` receives `folder: Folder`, which `SharedFolderLinks` declares outside the `@Sendable` function that builds `linkAction: any LinkAction`, and SafeDI hands the builder for `SyncLinkedLibrary`’s `syncLog: any SyncLog` (`syncLog` of `syncLogSendableBuilder`) only what that function binds. Move `FolderSyncLog` to module `Files` or a module that `Files` lists among its SafeDI dependencies.
			\(fixtures["Links"]!["Links.swift"]):11:2: note: `SharedFolderLinks` declares `folder: Folder` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.filesBesideTable(holding: ["ace", "king", "queen", "jack", "ten", "nine", "eight", "seven"]).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The same app with fewer cards is generated.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsValuesToTheEnd_whenTheyStandInFewerWays() async throws {
		let stepCount = try await stepsFollowed(in: Self.filesBesideTable(holding: ["ace", "king", "queen"]))
		#expect(stepCount == 3_222)
	}

	/// Each module that `Root` opens holds a loop of its own.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsValuesInProportionToNumberOfLoops_whenAppHoldsManyLoops() async throws {
		var totals = [Int]()
		for count in [1, 2, 4] {
			try await totals.append(stepsFollowed(in: Self.manyLoops(count)))
		}
		#expect(totals == [1_216, 2_431, 4_861])
	}

	/// Under SwiftPM's plugin, the app's run settles each library's signatures itself, and the bodies that the values are followed through are
	/// made from those.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_settlesSignaturesOfEachLibraryOnce_whenPluginsRunFollowsValues() async throws {
		let (stream, continuation) = AsyncStream.makeStream(of: String.self)
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationLayerObservation.$observer.withValue(TaskLocalFunction { runModuleName, layer in
			if runModuleName == "App", case let .seamSignatures(moduleName, inCallersView: false) = layer {
				continuation.yield(moduleName ?? "nil")
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.filesThatSyncLinkedLibraries.modules(reversed: false), integration: .swiftPackagePlugin, compileVerification: .skipped, filesToDelete: &files)
		}
		continuation.finish()
		var moduleNames = [String]()
		for await moduleName in stream {
			moduleNames.append(moduleName)
		}
		#expect(moduleNames.sorted() == ["App", "Files", "Links", "Sync"])
	}

	// MARK: Apps

	static let filesThatSyncLinkedLibraries = app("a link of a synced document leads to another library, which is synced too", """
	// module: Sync package: shop
	public protocol DocumentFollowUp: Sendable {}
	\(type("Folder", []))
	\(type("DocumentSync", ["@Instantiated let followUp: any DocumentFollowUp"]))
	\(type("LibrarySync", isLibraryType: true, ["@Instantiated let documentSyncBuilder: Instantiator<DocumentSync>"]))
	// module: Links package: shop
	import Sync
	public protocol LinkAction: Sendable {}
	\(type("WebLinks", ["@Instantiated let linkAction: any LinkAction"]))
	\(type("SharedFolderLinks", ["@Instantiated let folder: Folder", "@Instantiated let linkAction: any LinkAction"]))
	\(type("LinkResolver", isLibraryType: true, ["@Instantiated let webLinksBuilder: Instantiator<WebLinks>", "@Instantiated let sharedFolderLinksBuilder: SendableInstantiator<SharedFolderLinks>"]))
	// module: Files package: shop
	import Links
	import Sync
	public protocol SyncLog: Sendable {}
	\(type("LinkFollower", conformance: "DocumentFollowUp", fulfilling: "(any DocumentFollowUp)", ["@Instantiated let linkImportBuilder: Instantiator<LinkImport>"]))
	\(type("LinkImport", ["@Instantiated let folder: Folder", "@Instantiated let linkResolverBuilder: Instantiator<LinkResolver>"]))
	\(type("SyncLinkedLibrary", conformance: "LinkAction", fulfilling: "(any LinkAction)", ["@Instantiated let librarySyncBuilder: Instantiator<LibrarySync>", "@Instantiated let syncLog: any SyncLog"]))
	\(type("FilesService", isLibraryType: true, ["@Instantiated let librarySyncBuilder: Instantiator<LibrarySync>"]))
	// module: App package: shop
	import Files
	import Links
	import Sync
	\(type("FolderSyncLog", conformance: "SyncLog", fulfilling: "(any SyncLog)", ["@Received let folder: Folder"]))
	\(type("Root", isRoot: true, ["@Instantiated let folder: Folder", "@Instantiated let files: FilesService"]))
	""")

	/// The library type of the app's module makes no folder, so it needs one of its caller.
	private static var filesWhoseLibraryTypeTakesFolder: LibraryOwnTreeApp {
		let text = filesThatSyncLinkedLibraries.text.components(separatedBy: "@Instantiable(isRoot: true)")[0]
		return keepingTreeInLibraryType(app(filesThatSyncLinkedLibraries.name, """
		\(text)\(type("Root", isRoot: true, ["@Instantiated let files: FilesService"]))
		"""), besideValueOfRoot: "folder: Folder")
	}

	/// The builder of `Tag` hands `Page`, which it leads to, the builder itself.
	private static var filesBesideScreensThatOpenEachOther: LibraryOwnTreeApp {
		let appWithoutRoot = filesThatSyncLinkedLibraries.text.components(separatedBy: "@Instantiable(isRoot: true)")[0]
		return app("two screens open each other beside files", """
		\(appWithoutRoot)\(type("Page", ["@Received let tagBuilder: Instantiator<Tag>"]))
		\(type("Tag", ["@Instantiated let pageBuilder: Instantiator<Page>"]))
		\(type("Root", isRoot: true, ["@Instantiated let folder: Folder", "@Instantiated let files: FilesService", "@Instantiated let tagBuilder: Instantiator<Tag>", "@Instantiated let pageBuilder: Instantiator<Page>"]))
		""")
	}

	static let playerWhoseEveryWayRoundMakesQueue = app("every tab that leads round the player makes a queue", """
	// module: Music package: shop
	public protocol SongActions: Sendable {}
	\(type("Queue", []))
	\(type("SongList", ["@Instantiated let songActions: any SongActions"]))
	\(type("PartyTab", ["@Instantiated let songList: SongList", "@Instantiated let queue: Queue"]))
	\(type("SongsTab", ["@Instantiated let songList: SongList"]))
	\(type("MusicScreen", isLibraryType: true, ["@Instantiated let songsTab: SongsTab", "@Instantiated let partyTab: PartyTab"]))
	// module: Radio package: shop
	import Music
	public protocol StationActions: Sendable {}
	\(type("LiveTab", ["@Instantiated let stationActions: any StationActions", "@Instantiated let queue: Queue"]))
	\(type("StationsTab", ["@Instantiated let stationActions: any StationActions"]))
	\(type("RadioScreen", isLibraryType: true, ["@Instantiated let stationsTabBuilder: Instantiator<StationsTab>", "@Instantiated let liveTabBuilder: SendableInstantiator<LiveTab>"]))
	// module: Listening package: shop
	import Music
	import Radio
	public protocol UpNext: Sendable {}
	\(type("PlayActions", conformance: "SongActions", fulfilling: "(any SongActions)", ["@Instantiated let playerScreenBuilder: Instantiator<PlayerScreen>"]))
	\(type("PlayerScreen", ["@Instantiated let radioScreenBuilder: Instantiator<RadioScreen>", "@Instantiated let queue: Queue"]))
	\(type("TuneActions", conformance: "StationActions", fulfilling: "(any StationActions)", ["@Instantiated let musicScreen: MusicScreen", "@Instantiated let upNext: any UpNext"]))
	\(type("MusicFeature", isLibraryType: true, ["@Instantiated let musicScreen: MusicScreen"]))
	// module: App package: shop
	import Music
	import Radio
	import Listening
	\(type("QueueLine", conformance: "UpNext", fulfilling: "(any UpNext)", ["@Received let queue: Queue"]))
	\(type("Root", isRoot: true, ["@Instantiated let musicFeature: MusicFeature"]))
	""")

	private static let notesWhoseLinksOpenNotebook = app("a link in a note opens the notebook again", """
	// module: Notes package: shop
	public protocol NoteLinks: Sendable {}
	\(type("Author", []))
	\(type("Note", ["@Instantiated let noteLinks: any NoteLinks"]))
	\(type("Archive", ["@Instantiated let noteBuilder: Instantiator<Note>"]))
	\(type("NotesScreen", isLibraryType: true, ["@Instantiated let noteBuilder: Instantiator<Note>", "@Instantiated let archiveBuilder: Instantiator<Archive>"]))
	// module: Notebooks package: shop
	import Notes
	public protocol Byline: Sendable {}
	\(type("Notebook", ["@Instantiated let notesScreenBuilder: Instantiator<NotesScreen>", "@Instantiated let author: Author"]))
	\(type("OpenNotebook", conformance: "NoteLinks", fulfilling: "(any NoteLinks)", ["@Instantiated let notebookBuilder: SendableInstantiator<Notebook>", "@Instantiated let byline: any Byline"]))
	\(type("NotebooksFeature", isLibraryType: true, ["@Instantiated let notebookBuilder: Instantiator<Notebook>"]))
	// module: App package: shop
	import Notes
	import Notebooks
	\(type("AuthorName", conformance: "Byline", fulfilling: "(any Byline)", ["@Received(onlyIfAvailable: true) let author: Author?"]))
	\(type("Root", isRoot: true, ["@Instantiated let author: Author", "@Instantiated let notebooksFeature: NotebooksFeature"]))
	""")

	static let libraryWhoseSharedFolderIsSearched = app("a search inside a shared folder opens the library again", """
	// module: Library package: shop
	public protocol DocumentActions: Sendable {}
	\(type("Folder", []))
	\(type("DocumentList", ["@Instantiated let documentActions: any DocumentActions"]))
	\(type("DocumentsTab", ["@Instantiated let documentList: DocumentList"]))
	\(type("SharedFolderTab", ["@Instantiated let folder: Folder", "@Instantiated let documentList: DocumentList"]))
	\(type("LibraryScreen", isLibraryType: true, ["@Instantiated let documentsTabBuilder: Instantiator<DocumentsTab>", "@Instantiated let sharedFolderTabBuilder: Instantiator<SharedFolderTab>"]))
	// module: Search package: shop
	import Library
	public protocol ResultActions: Sendable {}
	\(type("ResultsTab", ["@Instantiated let resultActions: any ResultActions"]))
	\(type("ArchiveTab", ["@Instantiated let folder: Folder", "@Instantiated let resultActions: any ResultActions"]))
	\(type("SearchScreen", isLibraryType: true, ["@Instantiated let resultsTabBuilder: Instantiator<ResultsTab>", "@Instantiated let archiveTabBuilder: SendableInstantiator<ArchiveTab>"]))
	// module: Files package: shop
	import Library
	import Search
	public protocol Breadcrumb: Sendable {}
	\(type("MoveActions", conformance: "DocumentActions", fulfilling: "(any DocumentActions)", ["@Instantiated let searchScreenBuilder: Instantiator<SearchScreen>"]))
	\(type("OpenActions", conformance: "ResultActions", fulfilling: "(any ResultActions)", ["@Instantiated let libraryScreenBuilder: Instantiator<LibraryScreen>", "@Instantiated let breadcrumb: any Breadcrumb"]))
	\(type("FilesFeature", isLibraryType: true, ["@Instantiated let libraryScreenBuilder: Instantiator<LibraryScreen>"]))
	// module: App package: shop
	import Library
	import Search
	import Files
	\(type("FolderBreadcrumb", conformance: "Breadcrumb", fulfilling: "(any Breadcrumb)", ["@Received(onlyIfAvailable: true) let folder: Folder?"]))
	\(type("Root", isRoot: true, ["@Instantiated let filesFeature: FilesFeature"]))
	""")

	/// `PlayerFeature` makes an account above `BrowseTab`, whose place for the share button it passes up, and `GuestAlbum` one on every later
	/// way to that place. The screens hand on the nearest, so nothing asks the caller of `PlayerFeature` for its account.
	static func albumsThatGuestsShare(onlyIfAvailable: Bool) -> LibraryOwnTreeApp {
		app("a related album opens the album screen again for a guest\(onlyIfAvailable ? ", whose account a link may lack" : "")", """
		// module: Albums package: shop
		public protocol TrackMenu: Sendable {}
		public protocol RelatedAlbum: Sendable {}
		\(type("Account", []))
		\(type("TrackList", ["@Instantiated let trackMenu: LazilyInstantiated<any TrackMenu>", "@Received let account: Account"]))
		\(type("AlbumScreen", isLibraryType: true, ["@Instantiated let trackListBuilder: Instantiator<TrackList>", "@Instantiated(fulfilledByType: \"GuestAlbum\") let relatedAlbumBuilder: ErasedInstantiator<(), any RelatedAlbum>"]))
		// module: Browsing package: shop
		import Albums
		public protocol ShareButton: Sendable {}
		\(type("GuestAlbum", conformance: "RelatedAlbum", fulfilling: "(any RelatedAlbum)", ["@Instantiated let albumScreenBuilder: Instantiator<AlbumScreen>", "@Instantiated let account: Account"]))
		\(type("TrackActions", conformance: "TrackMenu", fulfilling: "(any TrackMenu)", ["@Instantiated let shareButton: any ShareButton"]))
		\(type("BrowseTab", isLibraryType: true, ["@Instantiated let albumScreenBuilder: SendableInstantiator<AlbumScreen>"]))
		// module: Player package: shop
		import Albums
		import Browsing
		\(type("PlayerFeature", isLibraryType: true, ["@Instantiated let browseTabBuilder: Instantiator<BrowseTab>", "@Instantiated let account: Account"]))
		// module: App package: shop
		import Albums
		import Browsing
		import Player
		\(type("ShareLink", conformance: "ShareButton", fulfilling: "(any ShareButton)", [onlyIfAvailable ? "@Received(onlyIfAvailable: true) let account: Account?" : "@Received let account: Account"]))
		\(type("Root", isRoot: true, ["@Instantiated let playerFeature: PlayerFeature"]))
		""")
	}

	/// A product opens the list of similar products again, whose every round makes the selection that the app's save button takes.
	static func shopWithSimilarProducts(onlyIfAvailable: Bool) -> LibraryOwnTreeApp {
		app("a product opens the product list again\(onlyIfAvailable ? ", whose selection a save button may lack" : "")", """
		// module: Catalog package: shop
		public protocol ProductPage: Sendable {}
		\(type("Selection", []))
		\(type("ProductList", isLibraryType: true, ["@Instantiated(fulfilledByType: \"ProductDetail\") let productPageBuilder: ErasedInstantiator<(), any ProductPage>", "@Instantiated let selection: Selection"]))
		\(type("ShopTab", isLibraryType: true, ["@Instantiated(fulfilledByType: \"ProductDetail\") let productPageBuilder: ErasedInstantiator<(), any ProductPage>", "@Instantiated let productListBuilder: SendableInstantiator<ProductList>"]))
		// module: Product package: shop
		import Catalog
		public protocol FavoriteButton: Sendable {}
		\(type("ProductDetail", conformance: "ProductPage", fulfilling: "(any ProductPage)", ["@Instantiated let similarProductsBuilder: SendableInstantiator<ProductList>", "@Instantiated(fulfilledByType: \"SaveButton\") let favoriteButtonBuilder: ErasedInstantiator<(), any FavoriteButton>"]))
		// module: Shop package: shop
		import Catalog
		import Product
		\(type("ShopScreen", isLibraryType: true, ["@Instantiated let shopTab: ShopTab", "@Instantiated let selection: Selection"]))
		// module: App package: shop
		import Catalog
		import Product
		import Shop
		\(type("SaveButton", conformance: "FavoriteButton", fulfilling: "(any FavoriteButton)", [onlyIfAvailable ? "@Received(onlyIfAvailable: true) let selection: Selection?" : "@Received let selection: Selection"]))
		\(type("Root", isRoot: true, ["@Instantiated let shopScreen: ShopScreen", "@Instantiated let selection: Selection"]))
		""")
	}

	static let feedWhoseGuestTabLosesProfile = app("the feed’s guest tab makes a profile outside the loop", """
	// module: Feed package: shop
	public protocol PostActions: Sendable {}
	\(type("Profile", []))
	\(type("PostList", ["@Instantiated let postActions: any PostActions"]))
	\(type("GuestTab", ["@Instantiated let postList: PostList", "@Instantiated let profile: Profile"]))
	\(type("PostsTab", ["@Instantiated let postList: PostList"]))
	\(type("FeedScreen", isLibraryType: true, ["@Instantiated let postsTab: PostsTab", "@Instantiated let guestTab: GuestTab"]))
	// module: Friends package: shop
	import Feed
	public protocol FriendActions: Sendable {}
	\(type("SwitchTab", ["@Instantiated let friendActions: any FriendActions"]))
	\(type("FriendsTab", ["@Instantiated let friendActions: any FriendActions"]))
	\(type("FriendsScreen", isLibraryType: true, ["@Instantiated let friendsTabBuilder: SendableInstantiator<FriendsTab>", "@Instantiated let switchTab: SwitchTab"]))
	// module: Social package: shop
	import Feed
	import Friends
	public protocol AuthorBadge: Sendable {}
	\(type("CommentActions", conformance: "PostActions", fulfilling: "(any PostActions)", ["@Instantiated let commentScreenBuilder: Instantiator<CommentScreen>", "@Instantiated let authorBadge: any AuthorBadge"]))
	\(type("CommentScreen", ["@Instantiated let friendsScreen: FriendsScreen"]))
	\(type("VisitActions", conformance: "FriendActions", fulfilling: "(any FriendActions)", ["@Instantiated let feedScreenBuilder: Instantiator<FeedScreen>"]))
	\(type("SocialFeature", isLibraryType: true, ["@Instantiated let feedScreenBuilder: Instantiator<FeedScreen>"]))
	// module: App package: shop
	import Feed
	import Friends
	import Social
	\(type("ProfileBadge", conformance: "AuthorBadge", fulfilling: "(any AuthorBadge)", ["@Received(onlyIfAvailable: true) let profile: Profile?"]))
	\(type("Root", isRoot: true, ["@Instantiated let socialFeature: SocialFeature"]))
	""")

	private static let feedWhoseCommentsMakeProfile = app("the comments make a profile beside the builder that leads round", """
	// module: Feed package: shop
	public protocol PostActions: Sendable {}
	\(type("Profile", []))
	\(type("PostList", ["@Instantiated let postActions: any PostActions"]))
	\(type("GuestTab", ["@Instantiated let profile: Profile", "@Instantiated let postList: PostList"]))
	\(type("PostsTab", ["@Instantiated let postList: PostList"]))
	\(type("FeedScreen", isLibraryType: true, ["@Instantiated let guestTabBuilder: Instantiator<GuestTab>", "@Instantiated let postsTab: PostsTab"]))
	// module: Friends package: shop
	import Feed
	public protocol FriendActions: Sendable {}
	\(type("SwitchTab", ["@Instantiated let friendActions: any FriendActions"]))
	\(type("FriendsTab", ["@Instantiated let friendActions: any FriendActions"]))
	\(type("FriendsScreen", isLibraryType: true, ["@Instantiated let switchTabBuilder: SendableInstantiator<SwitchTab>", "@Instantiated let friendsTabBuilder: Instantiator<FriendsTab>"]))
	// module: Social package: shop
	import Feed
	import Friends
	public protocol AuthorBadge: Sendable {}
	\(type("CommentActions", conformance: "PostActions", fulfilling: "(any PostActions)", ["@Instantiated let authorBadge: any AuthorBadge", "@Instantiated let commentScreenBuilder: Instantiator<CommentScreen>"]))
	\(type("CommentScreen", ["@Instantiated let profile: Profile", "@Instantiated let friendsScreenBuilder: Instantiator<FriendsScreen>"]))
	\(type("VisitActions", conformance: "FriendActions", fulfilling: "(any FriendActions)", ["@Instantiated let feedScreenBuilder: Instantiator<FeedScreen>"]))
	\(type("SocialFeature", isLibraryType: true, ["@Instantiated let feedScreenBuilder: Instantiator<FeedScreen>"]))
	// module: App package: shop
	import Feed
	import Friends
	import Social
	\(type("ProfileBadge", conformance: "AuthorBadge", fulfilling: "(any AuthorBadge)", ["@Received(onlyIfAvailable: true) let profile: Profile?"]))
	\(type("Root", isRoot: true, ["@Instantiated let socialFeature: SocialFeature"]))
	""")

	private static let readerSharedInsideReader = app("an article is shared to a reader that opens the next article", """
	// module: Reading package: shop
	public protocol ArticleAction: Sendable {}
	\(type("Theme", []))
	\(type("ArticlePage", ["@Instantiated let articleAction: any ArticleAction"]))
	\(type("NightPage", ["@Instantiated let theme: Theme", "@Instantiated let articlePage: ArticlePage"]))
	\(type("Reader", isLibraryType: true, ["@Instantiated let nightPageBuilder: SendableInstantiator<NightPage>", "@Instantiated let articlePageBuilder: SendableInstantiator<ArticlePage>"]))
	// module: Sharing package: shop
	import Reading
	public protocol ShareBadge: Sendable {}
	\(type("ShareAction", conformance: "ArticleAction", fulfilling: "(any ArticleAction)", ["@Instantiated let shareBadge: any ShareBadge", "@Instantiated let sharedReaderBuilder: Instantiator<SharedReader>"]))
	\(type("SharedReader", ["@Instantiated let reader: Reader", "@Instantiated let theme: Theme"]))
	\(type("SharingFeature", isLibraryType: true, ["@Instantiated let sharedReader: SharedReader"]))
	// module: App package: shop
	import Reading
	import Sharing
	\(type("Badge", conformance: "ShareBadge", fulfilling: "(any ShareBadge)", ["@Received let theme: Theme"]))
	\(type("Root", isRoot: true, ["@Instantiated let sharingFeature: SharingFeature"]))
	""")

	private static let pageSharedFromPreview = app("a page is shared from a preview, which opens the reader again", """
	// module: Reading package: shop
	public protocol PageAction: Sendable {}
	\(type("Theme", []))
	\(type("Page", ["@Instantiated let pageAction: any PageAction"]))
	\(type("Reader", isLibraryType: true, ["@Instantiated let pageBuilder: SendableInstantiator<Page>"]))
	// module: Sharing package: shop
	import Reading
	public protocol ShareBadge: Sendable {}
	\(type("ShareAction", conformance: "PageAction", fulfilling: "(any PageAction)", ["@Instantiated let shareBadge: any ShareBadge", "@Instantiated let shareSheetBuilder: Instantiator<ShareSheet>", "@Instantiated let sharePreviewBuilder: SendableInstantiator<SharePreview>"]))
	\(type("SharePreview", ["@Instantiated let shareSheetBuilder: Instantiator<ShareSheet>"]))
	\(type("ShareSheet", ["@Instantiated let theme: Theme", "@Instantiated let readerBuilder: Instantiator<Reader>"]))
	\(type("SharingFeature", isLibraryType: true, ["@Instantiated let readerBuilder: SendableInstantiator<Reader>", "@Instantiated let sharePreviewBuilder: SendableInstantiator<SharePreview>"]))
	// module: App package: shop
	import Reading
	import Sharing
	\(type("Badge", conformance: "ShareBadge", fulfilling: "(any ShareBadge)", ["@Received(onlyIfAvailable: true) let theme: Theme?"]))
	\(type("Root", isRoot: true, ["@Instantiated let sharingFeature: SharingFeature"]))
	""")

	/// Nothing builds the `Shed`, whose place could stay empty: an app that has such a place has its values followed.
	private static let buildingWhoseKeypadsReadKey = app("a building forwards its key to the keypads of its floors", """
	// module: Town package: shop
	public protocol Home: Sendable {}
	public protocol Level: Sendable {}
	public protocol Pad: Sendable {}
	\(type("Key", []))
	\(type("Lamp", []))
	\(type("Shed", ["@Instantiated(onlyIfAvailable: true) let pad: (any Pad)?"]))
	\(type("Town", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Building\") let homeBuilder: ErasedInstantiator<Key, any Home>"]))
	// module: Buildings package: shop
	import Town
	\(type("Building", isLibraryType: true, conformance: "Home", fulfilling: "(any Home)", ["@Forwarded let key: Key", "@Instantiated(fulfilledByType: \"Floor\") let levelBuilder: ErasedInstantiator<Lamp, any Level>"]))
	// module: Floors package: shop
	import Town
	\(type("Floor", isLibraryType: true, conformance: "Level", fulfilling: "(any Level)", ["@Forwarded let lamp: Lamp", "@Instantiated(fulfilledByType: \"Keypad\") let padBuilder: SendableErasedInstantiator<(), any Pad>"]))
	// module: Streets package: shop
	import Town
	import Buildings
	import Floors
	\(type("Street", isLibraryType: true, ["@Instantiated let town: Town"]))
	// module: App package: shop
	import Town
	import Buildings
	import Floors
	import Streets
	\(type("Keypad", conformance: "Pad", fulfilling: "(any Pad)", ["@Received let key: Key"]))
	\(type("Root", isRoot: true, ["@Instantiated let street: Street"]))
	""")

	/// `FrontFrame` holds the lock that its callers may hand it in a plain wrapper, and hands it to the `@Sendable` builder of a shade.
	private static let shopWhoseShadeMayTakeLock = app("a shade in a library type of the app’s module may take a lock of its callers", """
	// module: Kit package: shop
	public protocol Light: AnyObject, Sendable {}
	public protocol Glow: AnyObject, Sendable {}
	\(type("Lock", []))
	\(type("Shelf", ["@Instantiated let light: any Light"]))
	\(type("Attic", ["@Instantiated let lock: Lock", "@Instantiated let shelf: Shelf"]))
	\(type("Cellar", ["@Instantiated let shelf: Shelf"]))
	\(type("House", isLibraryType: true, ["@Instantiated let attic: Attic", "@Instantiated let cellarBuilder: Instantiator<Cellar>"]))
	\(type("Nook", ["@Received(onlyIfAvailable: true) let lock: Lock?", "@Instantiated(fulfilledByType: \"Glower\") let glowBuilder: ErasedInstantiator<(), any Glow>"]))
	\(type("Porch", ["@Instantiated(fulfilledByType: \"Glower\") let glowBuilder: ErasedInstantiator<(), any Glow>"]))
	\(type("Barn", isLibraryType: true, ["@Instantiated let nook: Nook", "@Instantiated let porch: Porch"]))
	// module: Feature package: shop
	import Kit
	public protocol Shading: AnyObject, Sendable {}
	\(type("Lamp", conformance: "Light", fulfilling: "(any Light)", ["@Instantiated let hallBuilder: Instantiator<Hall>", "@Instantiated(fulfilledByType: \"Shade\") let shadeBuilder: ErasedInstantiator<(), any Shading>"]))
	\(type("Hall", ["@Instantiated let lock: Lock", "@Instantiated let barnBuilder: SendableInstantiator<Barn>"]))
	\(type("Glower", conformance: "Glow", fulfilling: "(any Glow)", ["@Instantiated let houseBuilder: Instantiator<House>"]))
	\(type("Shop", isLibraryType: true, ["@Instantiated let house: House", "@Received(onlyIfAvailable: true) let lock: Lock?"]))
	// module: App package: shop
	import Kit
	import Feature
	\(type("Shade", conformance: "Shading", fulfilling: "(any Shading)", ["@Received(onlyIfAvailable: true) let lock: Lock?"]))
	\(type("FrontFrame", isLibraryType: true, ["@Instantiated let shop: Shop"]))
	\(type("Root", isRoot: true, ["@Instantiated let frontFrame: FrontFrame"]))
	""")

	private static func houseWithYardBesideFoyer(inCellar: Bool) -> LibraryOwnTreeApp {
		app("a door of the yard leads back to the foyer", """
		// module: Doors package: shop
		public protocol Hall {}
		\(type("Door", isLibraryType: true, ["@Instantiated let hall: any Hall"]))
		// module: Homes package: shop
		import Doors
		public protocol Window {}
		\(type("Mat", []))
		\(type("Passage", ["@Instantiated let doorBuilder: Instantiator<Door>", "@Instantiated let window: any Window"]))
		\(type("Foyer", conformance: "Hall", fulfilling: "(any Hall)", ["@Instantiated let yard: Yard", "@Instantiated let mat: Mat"]))
		\(type("Yard", ["@Instantiated let passageBuilder: Instantiator<Passage>"]))
		\(type("Cellar", ["@Instantiated let foyerBuilder: Instantiator<Foyer>"]))
		\(type("House", isLibraryType: true, [inCellar ? "@Instantiated let cellar: Cellar" : "@Instantiated let foyer: Foyer", "@Instantiated let yard: Yard"]))
		// module: App package: shop
		import Doors
		import Homes
		\(type("Pane", conformance: "Window", fulfilling: "(any Window)", ["@Received(onlyIfAvailable: true) let mat: Mat?"]))
		\(type("Root", isRoot: true, ["@Instantiated let house: House"]))
		""")
	}

	/// `filesThatSyncLinkedLibraries` as often as `count`, each with types of its own, beneath one root.
	private static func manyLoops(_ count: Int) -> LibraryOwnTreeApp {
		let sections = filesThatSyncLinkedLibraries.text.components(separatedBy: "// module: ").dropFirst()
		let names = ["DocumentFollowUp", "DocumentSync", "LibrarySync", "LinkAction", "WebLinks", "SharedFolderLinks", "LinkResolver", "SyncLog", "LinkFollower", "LinkImport", "SyncLinkedLibrary", "FilesService", "FolderSyncLog", "Folder"]
		let moduleNames = ["Sync", "Links", "Files"]
		func numbered(_ text: String, _ number: Int) -> String {
			(names + moduleNames).reduce(text) { $0.replacing(try! Regex("\\b\($1)\\b"), with: "\($1)\(number)") }
		}
		let libraries = (0..<count).map { number in sections.dropLast().map { "// module: \(numbered($0, number))" }.joined() }.joined()
		return app("\(count) loops", """
		\(libraries)// module: App package: shop
		\((0..<count).flatMap { number in moduleNames.map { "import \($0)\(number)" } }.joined(separator: "\n"))
		\((0..<count).map { numbered(type("FolderSyncLog", conformance: "SyncLog", fulfilling: "(any SyncLog)", ["@Received let folder: Folder"]), $0) }.joined(separator: "\n"))
		\(type("Root", isRoot: true, (0..<count).flatMap { ["@Instantiated let folder\($0): Folder\($0)", "@Instantiated let files\($0): FilesService\($0)"] }))
		""")
	}

	/// `filesThatSyncLinkedLibraries` beside a loop in which each of `cards` is made anew or handed on under the name of the one before.
	private static func filesBesideTable(holding cards: [String]) -> LibraryOwnTreeApp {
		let appWithoutRoot = filesThatSyncLinkedLibraries.text.components(separatedBy: "@Instantiable(isRoot: true)")[0]
		return app("cards beside files", """
		\(appWithoutRoot)\(table(holding: cards))
		\(type("Root", isRoot: true, ["@Instantiated let folder: Folder", "@Instantiated let files: FilesService"] + cards.map { "@Instantiated let \($0): Card" } + ["@Instantiated let table: Table"]))
		""")
	}

	/// A loop in which `cards` stand in as many ways as there are orders to hand them on in, each right.
	static func table(holding cards: [String]) -> String {
		let nextCards = cards.dropFirst() + cards.prefix(1)
		return """
		\(type("Card", []))
		\(type("Table", cards.map { "@Received let \($0): Card" } + cards.flatMap { ["@Instantiated let new\($0)Builder: Instantiator<New\($0)>", "@Instantiated let copy\($0)Builder: Instantiator<Copy\($0)>"] }))
		\(zip(cards, nextCards).map { card, next in
			"""
			\(type("New\(card)", ["@Instantiated let \(card): Card", "@Instantiated let tableBuilder: Instantiator<Table>"]))
			\(type("Copy\(card)", ["@Received(fulfilledByDependencyNamed: \"\(next)\", ofType: Card.self) let \(card): Card", "@Instantiated let tableBuilder: Instantiator<Table>"]))
			"""
		}.joined(separator: "\n"))
		"""
	}

	/// Every type above `CartPriceTag` that leads round the shop makes a cart, but the search makes its own outside the `@Sendable` function that
	/// opens the offers, and that function makes another before the price tag reads one.
	private static let shopWhoseOffersLeadRound = app("the shop’s offers and its search both make a cart on the way round", """
	// module: Catalog package: shop
	public protocol ProductTile: Sendable {}
	public protocol OfferTile: Sendable {}
	\(type("Cart", []))
	\(type("ProductPage", ["@Instantiated let tile: any ProductTile"]))
	\(type("ProductSearch", ["@Instantiated let tile: any ProductTile", "@Instantiated let cart: Cart"]))
	\(type("ProductScreens", isLibraryType: true, ["@Instantiated let productPage: ProductPage", "@Instantiated let productSearchBuilder: SendableInstantiator<ProductSearch>"]))
	\(type("OfferList", ["@Instantiated let cart: Cart", "@Instantiated let tile: any OfferTile"]))
	\(type("OfferScreens", isLibraryType: true, ["@Instantiated let offerList: OfferList"]))
	// module: Shop package: shop
	import Catalog
	public protocol PriceTag: Sendable {}
	\(type("ShopTile", conformance: "ProductTile", fulfilling: "(any ProductTile)", ["@Instantiated let offersBuilder: SendableInstantiator<Offers>", "@Instantiated let priceTag: any PriceTag"]))
	\(type("Offers", ["@Instantiated let offerScreens: OfferScreens"]))
	\(type("OfferPreview", conformance: "OfferTile", fulfilling: "(any OfferTile)", ["@Instantiated let productScreens: ProductScreens"]))
	\(type("ShopScreens", isLibraryType: true, ["@Instantiated let offers: Offers"]))
	// module: App package: shop
	import Catalog
	import Shop
	\(type("CartPriceTag", conformance: "PriceTag", fulfilling: "(any PriceTag)", ["@Received let cart: Cart"]))
	\(type("Root", isRoot: true, ["@Instantiated let shopScreens: ShopScreens"]))
	""")

	/// `app`, where what its root builds is in the tree of a library type of the same module, which the root builds instead.
	private static func keepingTreeInLibraryType(_ app: LibraryOwnTreeApp, besideValueOfRoot valueOfRoot: String? = nil) -> LibraryOwnTreeApp {
		let text = app.text
			.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(generateDependencyTree: true)")
			.replacingOccurrences(of: "class Root:", with: "class RootFeature:")
		return self.app("\(app.name), in a library type of the app’s module\(valueOfRoot.map { ", beside `\($0)` of the root" } ?? "")", """
		\(text)
		\(type("Root", isRoot: true, (valueOfRoot.map { ["@Instantiated let \($0)"] } ?? []) + ["@Instantiated let rootFeature: RootFeature"]))
		""")
	}

	private static func app(_ name: String, _ text: String) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, fulfilling: String? = nil, _ declarations: [String]) -> String {
		SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: conformance, fulfilling: fulfilling, declarations)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let librariesOfTourWhoseMenuLeadsBack = [
		ModuleFixture(name: "Frames", packageName: "shop", swiftFileContent: ["""
		import SafeDI
		public protocol Banner: AnyObject {}
		\(seamFixtureType(named: "Frame", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let banner: any Banner"]))
		"""]),
		ModuleFixture(name: "Tours", packageName: "shop", swiftFileContent: ["""
		import Frames
		import SafeDI
		\(seamFixtureType(named: "Tour", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let startBuilder: Instantiator<Start>"]))
		\(seamFixtureType(named: "Start", isFinalClass: true, declarations: ["@Instantiated public let banner: any Banner", "@Instantiated public let pageBuilder: Instantiator<Page>"]))
		\(seamFixtureType(named: "Page", isFinalClass: true, declarations: ["@Instantiated public let frame: Frame", "@Instantiated public let startBuilder: Instantiator<Start>"]))
		"""], dependencies: ["Frames"]),
		ModuleFixture(name: "Shop", packageName: "shop", swiftFileContent: ["""
		import Frames
		import SafeDI
		import Tours
		\(seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let banner: any Banner", "@Instantiated public let tour: Tour"]))
		"""], dependencies: ["Frames", "Tours"]),
	]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func generatedCode(of app: ModuleFixture, readingLibrariesAt paths: [String], filesToDelete: inout [URL]) async throws -> [String: String]? {
		try await executeSafeDIToolTest(
			swiftFileContent: app.swiftFileContent,
			swiftFileContentByFilePath: app.swiftFileContentByFilePath,
			dependentModuleInfoPaths: paths,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			skipCompileVerification: true,
			moduleMembershipArguments: ["--module-name", app.name, "--package-name", app.packageName],
		).dependencyTreeFiles
	}

	/// How many steps the generator takes to follow the values of `app`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsFollowed(in app: LibraryOwnTreeApp) async throws -> Int {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(0) { $1.step == .followingValuesThroughLoops ? $0 + $1.elementCount : $0 }
	}
}
