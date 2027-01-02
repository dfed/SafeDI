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

/// A loop of a library’s plain builders leads through one `SendableInstantiator`, so SafeDI builds some of the plain types in
/// `@Sendable` functions too. Such a function can’t capture the values that the library declares around it, but it takes those that its
/// own type or anything it builds receives, and hands them to the places beneath.
struct SafeDIToolLibraryValuesTakenTests: ~Copyable {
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

	/// `Hall` makes the key, `Cellar` receives it, and the app’s `Pane`, which fills the window beneath `Cellar`, reads it.
	@Test(arguments: ["@Received let key: Key", "@Received(onlyIfAvailable: true) let key: Key?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheKeyOfTheRound_whenTypeBuiltInSendableFunctionReceivesIt(key: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopThroughCellars(cellarReceives: ["@Received let key: Key"], paneReceives: [key]), reversed: reversed)
	}

	/// `Shelf`, between `Cellar` and the window, makes a key of its own, which hides the one that `Cellar` receives.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheNearestKey_whenTypeBeneathTheReceiverMakesAnother(reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopThroughCellars(cellarReceives: ["@Received let key: Key"], shelfDeclares: ["@Instantiated let key: Key"], paneReceives: ["@Received let key: Key"]), reversed: reversed)
	}

	/// `Hall` holds its key lazily, and `Cellar` receives the lazy key.
	@Test(arguments: ["@Received let key: Key", "@Received let key: SendableLazilyInstantiated<Key>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheKeyOfTheRound_whenItsMakerHoldsItLazily(key: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopThroughCellars(hallMakes: "@Instantiated let key: SendableLazilyInstantiated<Key>", cellarReceives: ["@Received let key: SendableLazilyInstantiated<Key>"], paneReceives: [key]), reversed: reversed)
	}

	/// `Hall` holds its key in a plain `LazilyInstantiated`, which no `@Sendable` function can capture but each can take.
	@Test(arguments: ["@Received let key: Key", "@Received let key: LazilyInstantiated<Key>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheKeyOfTheRound_whenItsMakerHoldsItInPlainWrapper(key: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopThroughCellars(hallMakes: "@Instantiated let key: LazilyInstantiated<Key>", cellarReceives: ["@Received let key: LazilyInstantiated<Key>"], paneReceives: [key]), reversed: reversed)
	}

	/// `Cellar` receives the lazy key and `Shelf` the key itself, so `Shelf`’s function takes the wrapper, which gives both.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLazyKeyOfTheRound_whenTypesReceiveTheKeyInTwoForms(reversed: Bool) async throws {
		let lazyKey = "@Received let key: SendableLazilyInstantiated<Key>"
		try await compareWithOneModule(Self.loopThroughCellars(hallMakes: "@Instantiated let key: SendableLazilyInstantiated<Key>", cellarReceives: [lazyKey], shelfDeclares: ["@Received let key: Key"], paneReceives: [lazyKey]), reversed: reversed)
	}

	/// `Cellar`, between the key and the window, receives it only if available, and so does `Pane`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheKeyOfTheRound_whenTypeBuiltInSendableFunctionReceivesItOnlyIfAvailable(reversed: Bool) async throws {
		let key = "@Received(onlyIfAvailable: true) let key: Key?"
		try await compareWithOneModule(Self.loopThroughCellars(cellarReceives: [key], paneReceives: [key]), reversed: reversed)
	}

	/// `Shelf` receives the key only if available, but `Cellar`, which `Shelf`’s loop builds again, requires it, as `Pane` does.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheKeyOfTheRound_whenOneTypeReceivesItOnlyIfAvailableAndAnotherRequiresIt(reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopThroughCellars(cellarReceives: ["@Received let key: Key"], shelfDeclares: ["@Received(onlyIfAvailable: true) let key: Key?"], paneReceives: ["@Received let key: Key"]), reversed: reversed)
	}

	/// Two cellars receive the key and open one `Shelf`, which doesn’t receive it, so a function of its own builds `Shelf`.
	@Test(arguments: ["@Received let key: Key", "@Received(onlyIfAvailable: true) let key: Key?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheKeyOfTheRound_whenTwoTypesThatReceiveItOpenOneThatDoesNot(key: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopThroughCellars(cellarReceives: ["@Received let key: Key"], cellarCount: 2, cellarsShareShelf: true, paneReceives: [key]), reversed: reversed)
	}

	/// `Bay` receives the key only if available, but every `Crate` that opens one makes it, so `Pane`, which the app fills the
	/// window beneath `Bay` with, gets the key though it requires it.
	@Test(arguments: ["Instantiator", "SendableInstantiator"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheKeyItRequires_whenTypeBetweenReceivesItOnlyIfAvailable(crateBuilder: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopThroughDepot(bayDeclares: [], crateBuilder: crateBuilder, paneReceives: "@Received let key: Key"), reversed: reversed)
	}

	/// The same loop, where `Bay` opens a `Crate` of its own too, whose level the library makes anew inside a `@Sendable`
	/// function and can’t hand the key. `Bay` hands `Pane` the key that it took.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheKeyOfTheRound_whenLevelMadeAnewCannotHandItOn(reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopThroughDepot(bayDeclares: ["@Instantiated let crate: Instantiator<Crate>"], crateBuilder: "SendableInstantiator", paneReceives: "@Received(onlyIfAvailable: true) let key: Key?"), reversed: reversed)
	}

	/// `Yard`’s `Fill` receives the key that a `Crate` makes, also where `Quarry`’s `Depot` opens that `Crate`: none of the types that
	/// `Yard`’s own tree lists above it there makes a key.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheKeyOfTheRound_whenLibraryThatIsCalledMakesIt(reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		try await compareWithOneModule(Self.app(name: "key-of-the-called-library", text: """
		// module: Quarry package: shop
		public protocol Contents: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Key", []))
		\(type.type("Crate", ["@Instantiated let contents: any Contents", "@Instantiated let key: Key"]))
		\(type.type("Depot", isLibraryType: true, ["@Instantiated let crate: Instantiator<Crate>"]))
		// module: Yard package: shop
		import Quarry
		\(type.type("Fill", conformance: "Contents", fulfilling: "(any Contents)", ["@Received(onlyIfAvailable: true) let key: Key?", "@Instantiated let depot: SendableInstantiator<Depot>", "@Instantiated let crate: SendableInstantiator<Crate>", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
		\(type.type("Top", isLibraryType: true, ["@Instantiated let key: Key", "@Instantiated let crate: SendableInstantiator<Crate>"]))
		// module: App package: shop
		import Quarry
		import Yard
		\(type.type("Pane", conformance: "Window", fulfilling: "(any Window)", ["@Received(onlyIfAvailable: true) let key: Key?"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let top: Top"]))
		"""), reversed: reversed)
	}

	/// The app makes the lamp and hands it to the library, whose types only receive it. `Pane` reads the app’s own lamp, though
	/// `Cellar`, which a `@Sendable` function builds, receives it too.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfTheApp_whenNoTypeOfTheLibraryMakesIt(reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		try await compareWithOneModule(Self.app(name: "lamp-of-the-app", text: """
		// module: Houses package: shop
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Lamp", []))
		\(type.type("Hall", ["@Instantiated let attic: Instantiator<Attic>"]))
		\(type.type("Attic", ["@Instantiated let cellar: SendableInstantiator<Cellar>", "@Instantiated let window: any Window", "@Instantiated let passage: Instantiator<Passage>"]))
		\(type.type("Passage", ["@Instantiated let cellar: Instantiator<Cellar>"]))
		\(type.type("Cellar", ["@Instantiated let hall: Instantiator<Hall>", "@Received let lamp: Lamp"]))
		\(type.type("House", isLibraryType: true, ["@Instantiated let cellar: Instantiator<Cellar>"]))
		// module: App package: shop
		import Houses
		\(type.type("Pane", conformance: "Window", fulfilling: "(any Window)", ["@Received let lamp: Lamp"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House", "@Instantiated let lamp: Lamp"]))
		"""), reversed: reversed)
	}

	/// `Stairs`, which `Passage` opens and which opens nothing, makes a lamp of its own. No `Pane` lies beneath it, so every one
	/// still reads the lamp that the app makes and the library’s other types only receive.
	@Test(arguments: ["@Received let lamp: Lamp", "@Received(onlyIfAvailable: true) let lamp: Lamp?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfTheApp_whenTypeBesideTheLoopMakesAnother(lamp: String, reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		try await compareWithOneModule(Self.app(name: "lamp-beside-the-loop", text: """
		// module: Houses package: shop
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Lamp", []))
		\(type.type("Hall", ["@Instantiated let passage: Instantiator<Passage>"]))
		\(type.type("Passage", [lamp, "@Instantiated let hall: SendableInstantiator<Hall>", "@Instantiated let attic: SendableInstantiator<Attic>", "@Instantiated let stairs: Instantiator<Stairs>"]))
		\(type.type("Attic", ["@Instantiated let window: any Window", "@Instantiated let passage: Instantiator<Passage>"]))
		\(type.type("Stairs", ["@Instantiated let lamp: Lamp"]))
		\(type.type("House", isLibraryType: true, ["@Instantiated let hall: Instantiator<Hall>"]))
		// module: App package: shop
		import Houses
		\(type.type("Pane", conformance: "Window", fulfilling: "(any Window)", [lamp]))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House", "@Instantiated let lamp: Lamp"]))
		"""), reversed: reversed)
	}

	/// The first `Pane` lies beneath no type of the library that makes a lamp, and reads the one the app makes. Those of the later
	/// rounds read the lamp of `Party`, which fills `Room`’s place and opens the `Room` again. `Shelf` takes the lamp only if
	/// available, while `Pane` requires it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampItRequires_whenOnlyLaterRoundsLieBeneathTypeThatMakesOne(reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		try await compareWithOneModule(Self.app(name: "lamp-of-the-party", text: """
		// module: Rooms package: shop
		public protocol Hat: AnyObject, Sendable {}
		public protocol Guest: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Lamp", []))
		\(type.type("Nook", ["@Instantiated let shelf: Instantiator<Shelf>"]))
		\(type.type("Room", isLibraryType: true, ["@Instantiated let nook: SendableInstantiator<Nook>", "@Instantiated let guest: any Guest"]))
		\(type.type("Shelf", ["@Instantiated let hat: any Hat", "@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
		// module: Houses package: shop
		import Rooms
		\(type.type("Party", conformance: "Guest", fulfilling: "(any Guest)", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let lamp: Lamp"]))
		\(type.type("TopHat", conformance: "Hat", fulfilling: "(any Hat)", ["@Instantiated let den: Instantiator<Den>", "@Instantiated let window: any Window"]))
		\(type.type("Den", ["@Instantiated let room: Room"]))
		\(type.type("House", isLibraryType: true, ["@Instantiated let room: SendableInstantiator<Room>"]))
		// module: App package: shop
		import Rooms
		import Houses
		\(type.type("Pane", conformance: "Window", fulfilling: "(any Window)", ["@Received let lamp: Lamp"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: Instantiator<House>", "@Instantiated let lamp: Lamp"]))
		"""), reversed: reversed)
	}

	/// `House` holds the session at the place that `LightFill` fills, so `BadgeFill`, built inside that place, reads it there.
	/// `LightFill` itself, and the `Shelf` beneath it, receive the session only if available or not at all.
	@Test(arguments: [
		(shelf: [String](), lightFill: "@Instantiated let badge: any Badge"),
		(shelf: [String](), lightFill: "@Instantiated(fulfilledByType: \"BadgeFill\") let badge: ErasedInstantiator<(), any Badge>"),
		(shelf: ["@Instantiated let badge: any Badge"], lightFill: "@Instantiated let shelf: Shelf"),
		(shelf: ["@Instantiated let badge: any Badge", "@Received(onlyIfAvailable: true) let session: Session?"], lightFill: "@Instantiated let shelf: Instantiator<Shelf>"),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsBadgeTheSessionItRequires_whenCalledLibraryHoldsItAboveTypeThatReceivesItOnlyIfAvailable(types: (shelf: [String], lightFill: String), reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		try await compareWithOneModule(Self.app(name: "session-at-the-light", text: """
		// module: Kit package: shop
		public protocol Light: AnyObject, Sendable {}
		\(type.type("Session", []))
		\(type.type("Pantry", ["@Instantiated let light: any Light", "@Received let session: Session"]))
		\(type.type("House", isLibraryType: true, ["@Instantiated let pantry: Pantry"]))
		// module: Feature package: shop
		import Kit
		public protocol Badge: AnyObject, Sendable {}
		\(type.type("Closet", ["@Instantiated let house: Instantiator<House>", "@Instantiated let session: Session"]))
		\(type.type("Stair", ["@Instantiated let house: SendableInstantiator<House>", "@Instantiated let session: Session"]))
		\(types.shelf.isEmpty ? "" : type.type("Shelf", types.shelf))
		\(type.type("LightFill", conformance: "Light", fulfilling: "(any Light)", ["@Instantiated let stair: Instantiator<Stair>", types.lightFill, "@Received(onlyIfAvailable: true) let session: Session?"]))
		\(type.type("Shop", isLibraryType: true, ["@Instantiated let closet: Closet"]))
		// module: App package: shop
		import Kit
		import Feature
		\(type.type("BadgeFill", conformance: "Badge", fulfilling: "(any Badge)", ["@Received let session: Session"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let shop: Shop"]))
		"""), reversed: reversed)
	}

	/// `House` holds a lock at the place beneath its `Study` and `Attic`, and none beneath its `Cellar`, where `Shade` reads the lock of
	/// the `Hall`. `Lamp` receives it only if available, and hands it on, since not every place that it fills holds one.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsShadeTheNearestLock_whenCalledLibraryHoldsOneOnSomeWaysToThePlaceOnly(reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		try await compareWithOneModule(Self.app(name: "lock-on-some-ways", text: """
		// module: Kit package: shop
		public protocol Light: AnyObject, Sendable {}
		\(type.type("Lock", []))
		\(type.type("Shelf", ["@Instantiated(onlyIfAvailable: true) let light: (any Light)?"]))
		\(type.type("Attic", ["@Instantiated let shelf: Shelf", "@Instantiated let lock: Lock"]))
		\(type.type("Cellar", ["@Instantiated let shelf: Shelf"]))
		\(type.type("Study", ["@Instantiated let shelf: Shelf", "@Instantiated let lock: Lock"]))
		\(type.type("House", isLibraryType: true, ["@Instantiated let study: SendableInstantiator<Study>", "@Instantiated let attic: Instantiator<Attic>", "@Instantiated let cellar: SendableInstantiator<Cellar>"]))
		// module: Feature package: shop
		import Kit
		public protocol Shading: AnyObject, Sendable {}
		\(type.type("Lamp", conformance: "Light", fulfilling: "(any Light)", ["@Instantiated let hall: Instantiator<Hall>", "@Received(onlyIfAvailable: true) let lock: Lock?", "@Instantiated let shade: any Shading"]))
		\(type.type("Hall", ["@Instantiated let lock: Lock", "@Instantiated let house: House"]))
		\(type.type("Shop", isLibraryType: true, ["@Instantiated let house: House"]))
		// module: App package: shop
		import Kit
		import Feature
		\(type.type("Shade", conformance: "Shading", fulfilling: "(any Shading)", ["@Received(onlyIfAvailable: true) let lock: Lock?"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let shop: Shop", "@Instantiated let lock: Lock"]))
		"""), reversed: reversed)
	}

	/// `Title`, beneath `Page`, would like the page itself. None is there on the way into the loop, nor in a later round, since `Detail`
	/// has no page before it makes one. So the function that builds a page there takes none, and hands the app’s `Ribbon`, which fills
	/// the banner, `nil`. That holds whether `Title` receives the page under its own name or another, whose type it spells
	/// without a question mark.
	@Test(arguments: [
		"@Received(fulfilledByDependencyNamed: \"page\", ofType: Page.self, onlyIfAvailable: true) let screen: Page?",
		"@Received(onlyIfAvailable: true) let page: Page?",
	], [(pageOfDetail: "Page", reversed: false), ("Page", true), ("LazilyInstantiated<Page>", false), ("LazilyInstantiated<Page>", true)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceNoPage_whenTypeBuiltInSendableFunctionWouldLikeTheTypeThatBuildsIt(titleReceives: String, form: (pageOfDetail: String, reversed: Bool)) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		try await compareWithOneModule(Self.app(name: "page-with-a-title", text: """
		// module: Screens package: shop
		public protocol Banner: AnyObject, Sendable {}
		\(type.type("Title", [titleReceives]))
		\(type.type("Page", ["@Instantiated let detail: SendableInstantiator<Detail>", "@Instantiated let title: Title", "@Instantiated let banner: any Banner"]))
		\(type.type("Detail", ["@Instantiated let page: \(form.pageOfDetail)"]))
		\(type.type("Shell", isLibraryType: true, ["@Instantiated let page: Page"]))
		// module: App package: shop
		import Screens
		\(type.type("Ribbon", conformance: "Banner", fulfilling: "(any Banner)", ["@Received(onlyIfAvailable: true) let page: Page?"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let shell: Shell"]))
		"""), reversed: form.reversed)
	}

	/// `Cellar` receives the key under another name and only if available. `Hall` makes one in every round, so `Pane` gets it, also where it
	/// requires it.
	@Test(arguments: ["@Received let key: Key", "@Received(onlyIfAvailable: true) let key: Key?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheKeyOfTheRound_whenTypeBuiltInSendableFunctionRenamesItOnlyIfAvailable(key: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopThroughCellars(cellarReceives: ["@Received(fulfilledByDependencyNamed: \"key\", ofType: Key.self, onlyIfAvailable: true) let spare: Key?"], paneReceives: [key]), reversed: reversed)
	}

	/// A public mock of `Shell` hands `Title` no page and no detail either, as the finished app does, whether `Screens` has one public
	/// mock or several, which share the functions of the loop, and whether `Shell` stands in a module of its own.
	@Test(arguments: [
		"@Received(fulfilledByDependencyNamed: \"detail\", ofType: Detail.self, onlyIfAvailable: true) let owner: Detail?",
		"@Received(fulfilledByDependencyNamed: \"page\", ofType: Page.self, onlyIfAvailable: true) let owner: Page?",
	], [(mockedTypes: ["Shell"], feature: "", reversed: false), (["Shell"], "// module: Feature package: shop\nimport Screens", true), (["Shell", "Page", "Detail"], "", true), (["Shell", "Page", "Detail"], "// module: Feature package: shop\nimport Screens", false)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTitleOfPublicMockNoScreen_whenTitleWouldLikeTheScreenThatBuildsIt(titleReceives: String, form: (mockedTypes: [String], feature: String, reversed: Bool)) async throws {
		func declaration(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, _ declarations: [String]) -> String {
			let text = SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, declarations)
			guard form.mockedTypes.contains(name) else { return text }
			return isLibraryType
				? text.replacingOccurrences(of: "generateDependencyTree: true", with: "generateDependencyTree: true, generateMock: .public")
				: text.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
		}
		let app = Self.app(name: "title-of-public-mock", text: """
		// module: Screens package: shop
		public protocol Banner: AnyObject, Sendable {}
		\(declaration("Page", ["@Instantiated let detail: Detail"]))
		\(declaration("Detail", ["@Instantiated let cart: Cart"]))
		\(declaration("Cart", ["@Instantiated let title: Title", "@Instantiated let pageBuilder: SendableInstantiator<Page>"]))
		\(declaration("Title", [titleReceives, "@Instantiated(onlyIfAvailable: true) let banner: (any Banner)?"]))
		\(form.feature)
		\(declaration("Shell", isLibraryType: true, ["@Instantiated let page: Page"]))
		// module: App package: shop
		import Screens\(form.feature.isEmpty ? "" : "\nimport Feature")
		\(declaration("Root", isRoot: true, ["@Instantiated let shell: Shell"]))
		""")
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: form.reversed),
			oneModule: app.oneModule(reversed: form.reversed),
			probe: "Root().shell",
			splitProbe: "Shell.mock()",
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &filesToDelete,
		)
	}

	/// `Home` holds its account lazily and `Settings`, which its `Detail` opens, receives it, so the function of the next `Detail` takes
	/// the account. Opening a `Detail` makes the account only where the app’s `Panel`, which fills the place beneath, receives it.
	@Test(arguments: LazyAccountMakers.allCases, [[], ["@Received(onlyIfAvailable: true) let account: Account?"]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesLazyAccountOnlyForPanelThatReceivesIt_whenDetailOpensItselfAgain(makers: LazyAccountMakers, panelReceives: [String]) async throws {
		for reversed in [false, true] {
			try await compareWithOneModule(makers.app(panelReceives: panelReceives), reversed: reversed)
		}
	}

	/// Each type more adds as much as the one before: what the types declare is collected once for the tree, and what each
	/// function takes is read where a level lists it.
	@Test(arguments: ["Key", "SendableLazilyInstantiated<Key>"])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_collectsWhatTheTypesDeclareOnce_whenMoreTypesBuiltInSendableFunctionsReceiveTheKey(key: String) async throws {
		let collected = try await collectedForMoreCellars(hallMakes: "@Instantiated let key: \(key)", cellarReceives: "@Received let key: \(key)", paneReceives: "@Received let key: Key")
		#expect(collected[0] > 0)
		#expect(collected[2] - collected[1] == collected[1] - collected[0])
	}

	/// Finding which values every call hands follows each call of the tree once. That is what a receive under another name costs beyond
	/// one under the value’s own name, and each type more adds as much of it as the one before.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsEachCallOnce_whenMoreTypesBuiltInSendableFunctionsRenameTheKeyOnlyIfAvailable() async throws {
		let paneReceives = "@Received(onlyIfAvailable: true) let key: Key?"
		let collectedUnderAnotherName = try await collectedForMoreCellars(cellarReceives: "@Received(fulfilledByDependencyNamed: \"key\", ofType: Key.self, onlyIfAvailable: true) let spare: Key?", paneReceives: paneReceives)
		let collectedUnderItsOwnName = try await collectedForMoreCellars(cellarReceives: paneReceives, paneReceives: paneReceives)
		let collected = zip(collectedUnderAnotherName, collectedUnderItsOwnName).map { $0 - $1 }
		#expect(collected[0] > 0)
		#expect(collected[2] - collected[1] == collected[1] - collected[0])
	}

	/// Which types of the library open a `Detail`, and what each makes of the account that `Settings` receives.
	enum LazyAccountMakers: CaseIterable {
		/// `Home` alone, which holds the account lazily.
		case home
		/// `Home`, beside whose lazy account `Other` makes one of its own.
		case homeBesideOther
		/// `Home` and `Side`, which makes its account at once.
		case homeAndSide
		/// The same two, with `Side` first in the file, so that the ways to `Detail` are followed from the account it makes at once.
		case sideAndHome
		/// `Home` and `Side`, which makes none.
		case homeAndSideWithoutAccount

		func app(panelReceives: [String]) -> LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let detail = "@Instantiated let detail: SendableInstantiator<Detail>"
			let (other, side): ([String], [String]?) = switch self {
			case .home: ([], nil)
			case .homeBesideOther: (["@Instantiated let other: Other"], nil)
			case .homeAndSide, .sideAndHome: ([], [detail, "@Instantiated let account: Account"])
			case .homeAndSideWithoutAccount: ([], [detail])
			}
			let makers = [
				type.type("Home", [detail, "@Instantiated let account: SendableLazilyInstantiated<Account>"] + other),
				type.type("Side", side ?? []),
			]
			return LibraryOwnTreeApp(
				name: "lazy-account-\(self)",
				text: """
				// module: Screens package: shop
				public protocol Clock: AnyObject, Sendable {}
				\(type.type("Account", []))
				\(type.type("Other", ["@Instantiated let account: Account"]))
				\(type.type("Settings", ["@Instantiated let detail: SendableInstantiator<Detail>", "@Received(onlyIfAvailable: true) let account: Account?"]))
				\(type.type("Detail", ["@Instantiated let settings: SendableInstantiator<Settings>", "@Instantiated let clock: any Clock"]))
				\((self == .sideAndHome ? makers.reversed() : makers).joined(separator: "\n"))
				\(type.type("Top", isLibraryType: true, ["@Instantiated let home: Home"] + (side == nil ? [] : ["@Instantiated let side: Side"])))
				// module: App package: shop
				import Screens
				\(type.type("Panel", conformance: "Clock", fulfilling: "(any Clock)", panelReceives))
				\(type.type("Root", isRoot: true, ["@Instantiated let top: Top"]))
				""",
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
				stampsCreation: true,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// What collecting the values that functions take counts for 4, 8 and 12 cellars.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func collectedForMoreCellars(hallMakes: String = "@Instantiated let key: Key", cellarReceives: String, paneReceives: String) async throws -> [Int] {
		var collected = [Int]()
		for count in [4, 8, 12] {
			let app = Self.loopThroughCellars(hallMakes: hallMakes, cellarReceives: [cellarReceives], cellarCount: count, paneReceives: [paneReceives])
			let work = GenerationWorkTotals()
			var files = [URL]()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			filesToDelete += files
			collected.append(work.recorded.reduce(0) { $1.step == .collectingValuesDeclaredInLibrary ? $0 + $1.elementCount : $0 })
		}
		return collected
	}

	/// `Hall` opens the loop, which leads through `Attic`’s `Sendable` builder back to it, and beside that round `Cellar`, `Shelf` and
	/// `Passage`, which all have plain builders. Each `Cellar` opens a `Shelf` of its own, or all open one, and the app fills its window.
	private static func loopThroughCellars(hallMakes: String = "@Instantiated let key: Key", cellarReceives: [String], cellarCount: Int = 1, cellarsShareShelf: Bool = false, shelfDeclares: [String] = [], paneReceives: [String]) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let cellars = (0..<cellarCount).map { "@Instantiated let cellar\($0): Instantiator<Cellar\($0)>" }
		let cellarTypes = (0..<cellarCount).map { type.type("Cellar\($0)", ["@Instantiated let shelf: Instantiator<Shelf\(cellarsShareShelf ? 0 : $0)>"] + cellarReceives) }.joined(separator: "\n")
		let shelfTypes = (0..<(cellarsShareShelf ? 1 : cellarCount)).map { type.type("Shelf\($0)", ["@Instantiated let passage: Instantiator<Passage>"] + shelfDeclares + ["@Instantiated let window: any Window"]) }.joined(separator: "\n")
		return app(name: "loop-through-cellars", text: """
		// module: Houses package: shop
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Key", []))
		\(type.type("Hall", [hallMakes, "@Instantiated let stairs: Instantiator<Stairs>", "@Instantiated let passage: Instantiator<Passage>"]))
		\(type.type("Stairs", ["@Instantiated let attic: Instantiator<Attic>"]))
		\(type.type("Passage", ["@Instantiated let attic: Instantiator<Attic>"] + cellars))
		\(type.type("Attic", ["@Instantiated let hall: SendableInstantiator<Hall>"] + cellars))
		\(cellarTypes)
		\(shelfTypes)
		\(type.type("House", isLibraryType: true, ["@Instantiated let hall: Instantiator<Hall>"]))
		// module: App package: shop
		import Houses
		\(type.type("Pane", conformance: "Window", fulfilling: "(any Window)", paneReceives))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		""")
	}

	/// The loop leads through two libraries: `Yard`’s `Bay`, which fills the place of `Quarry`’s `Crate`, opens `Quarry`’s `Depot`,
	/// which opens a `Crate` again. Each `Crate` makes a key, and the app fills the window of each `Bay`.
	private static func loopThroughDepot(bayDeclares: [String], crateBuilder: String, paneReceives: String) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		return app(name: "loop-through-depot", text: """
		// module: Quarry package: shop
		public protocol Contents: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Key", []))
		\(type.type("Crate", ["@Instantiated let contents: any Contents", "@Instantiated let key: Key"]))
		\(type.type("Depot", isLibraryType: true, ["@Instantiated let crate: \(crateBuilder)<Crate>"]))
		// module: Yard package: shop
		import Quarry
		\(type.type("Bay", conformance: "Contents", fulfilling: "(any Contents)", ["@Received(onlyIfAvailable: true) let key: Key?", "@Instantiated let depot: SendableInstantiator<Depot>"] + bayDeclares + ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
		\(type.type("Top", isLibraryType: true, ["@Instantiated let crate: Instantiator<Crate>"]))
		// module: App package: shop
		import Quarry
		import Yard
		\(type.type("Pane", conformance: "Window", fulfilling: "(any Window)", [paneReceives]))
		\(type.type("Root", isRoot: true, ["@Instantiated let top: Top"]))
		""")
	}

	private static func app(name: String, text: String) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// Compiles `app` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}
}
