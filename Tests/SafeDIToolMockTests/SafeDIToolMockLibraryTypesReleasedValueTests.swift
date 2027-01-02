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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// What a mock holds that builds library types (`generateDependencyTree: true`) or types of another module inline, compared
/// with what published SafeDI 2.4.6 built from the same app, for the mock code of 2.4.7. Each app is compiled in Swift 6
/// mode with its generated code and a program that goes through what each mock built, and the print is compared with
/// 2.4.6's, which is written in the test and is the same in both orders of each type's properties. No test reads the
/// generator's own text. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and no test runs.
@Suite(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"))
struct SafeDIToolMockLibraryTypesReleasedValueTests: ~Copyable {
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

	/// Two mocks of a module each build a plain type of another module, at a plain place and inside a thread-safe builder.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenTwoMocksBuildOtherModulesPlainTypeAtPlainPlaceAndInThreadSafeBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .plainType,
			order: order,
			printed: #"""
			Panel.mock: Panel 1 name=panel
			  gauge: Gauge 2 limit=4
			    needle: Needle 3 color=red
			Panel.mock, name P, gauge 7, needle blue: Panel 1 name=P
			  gauge: Gauge 2 limit=7
			    needle: Needle 3 color=blue
			Deck.mock: Deck 1
			  boardBuilder(): Board 2 name=board
			    gauge: Gauge 3 limit=4
			      needle: Needle 4 color=red
			  panel: Panel 5 name=panel
			    gauge: Gauge 6 limit=4
			      needle: Needle 7 color=red
			Deck.mock, board B, its gauge 8, panel's gauge 9: Deck 1
			  boardBuilder(): Board 2 name=B
			    gauge: Gauge 3 limit=8
			      needle: Needle 4 color=green
			  panel: Panel 5 name=panel
			    gauge: Gauge 6 limit=9
			      needle: Needle 7 color=red
			Deck.mock, board's gauge custom: Deck 1
			  boardBuilder(): Board 2 name=board
			    gauge: Gauge 3 limit=300
			      needle: Needle 4 color=red
			  panel: Panel 5 name=panel
			    gauge: Gauge 6 limit=4
			      needle: Needle 7 color=red
			Feed.mock: Feed 1
			  boardBuilder(): Board 2 name=board
			    gauge: Gauge 3 limit=4
			      needle: Needle 4 color=red
			  gauge: Gauge 5 limit=4
			    needle: Needle 6 color=red
			Feed.mock, board's gauge 5, gauge 6: Feed 1
			  boardBuilder(): Board 2 name=board
			    gauge: Gauge 3 limit=5
			      needle: Needle 4 color=red
			  gauge: Gauge 5 limit=6
			    needle: Needle 6 color=white
			"""#,
		)
	}

	/// A library type’s own mock takes a builder of a type its module cannot see, while a mock that builds the library type
	/// inline takes one value.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLibraryTypesOwnMockTakesBuilderOfTypeItsModuleCannotSee(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .libraryRootTakesBuilder,
			order: order,
			printed: #"""
			Deck.mock, lamp from the builder: (lamp: Lamp, mock: Deck) 1
			  lamp: Lamp 2
			  mock: Deck 3
			    light: Lamp 2 again
			Bridge.mock, lamp passed: (lamp: Lamp, mock: Bridge) 1
			  lamp: Lamp 2
			  mock: Bridge 3
			    deck: Deck 4
			      light: Lamp 2 again
			Fair.mock: Fair 1
			  panelBuilder(): Panel 2
			    knob: Knob 3
			"""#,
		)
	}

	/// Mocks of a module each build a library type of another module, at a plain place and inside a thread-safe builder.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenTwoMocksBuildOtherModulesLibraryTypeAtPlainPlaceAndInThreadSafeBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .libraryType,
			order: order,
			printed: #"""
			Museum.mock: Museum 1
			  gallery: Gallery 2 name=gallery
			    frame: Frame 3 width=2
			      theme: Theme 4 color=red
			    pictureBuilder(): Picture 5 scale=1 title=forwarded
			      frame: Frame 3 again
			      theme: Theme 4 again
			    theme: Theme 4 again
			  theme: Theme 4 again
			Museum.mock, theme blue, gallery G, frame 7, picture 3: Museum 1
			  gallery: Gallery 2 name=G
			    frame: Frame 3 width=7
			      theme: Theme 4 color=blue
			    pictureBuilder(): Picture 5 scale=3 title=forwarded
			      frame: Frame 3 again
			      theme: Theme 4 again
			    theme: Theme 4 again
			  theme: Theme 4 again
			Tour.mock: Tour 1
			  hallBuilder(): Hall 2 name=hall
			    gallery: Gallery 3 name=gallery
			      frame: Frame 4 width=2
			        theme: Theme 5 color=red
			      pictureBuilder(): Picture 6 scale=1 title=forwarded
			        frame: Frame 4 again
			        theme: Theme 5 again
			      theme: Theme 5 again
			    theme: Theme 5 again
			Tour.mock, hall H, its theme green, its gallery's frame 8: Tour 1
			  hallBuilder(): Hall 2 name=H
			    gallery: Gallery 3 name=gallery
			      frame: Frame 4 width=8
			        theme: Theme 5 color=green
			      pictureBuilder(): Picture 6 scale=1 title=forwarded
			        frame: Frame 4 again
			        theme: Theme 5 again
			      theme: Theme 5 again
			    theme: Theme 5 again
			Visit.mock: Visit 1
			  gallery: Gallery 2 name=gallery
			    frame: Frame 3 width=2
			      theme: Theme 4 color=red
			    pictureBuilder(): Picture 5 scale=1 title=forwarded
			      frame: Frame 3 again
			      theme: Theme 4 again
			    theme: Theme 4 again
			  hallBuilder(): Hall 6 name=hall
			    gallery: Gallery 7 name=gallery
			      frame: Frame 8 width=2
			        theme: Theme 9 color=red
			      pictureBuilder(): Picture 10 scale=1 title=forwarded
			        frame: Frame 8 again
			        theme: Theme 9 again
			      theme: Theme 9 again
			    theme: Theme 9 again
			  theme: Theme 4 again
			Visit.mock, theme blue, gallery's frame 5, the hall's gallery V: Visit 1
			  gallery: Gallery 2 name=gallery
			    frame: Frame 3 width=5
			      theme: Theme 4 color=blue
			    pictureBuilder(): Picture 5 scale=1 title=forwarded
			      frame: Frame 3 again
			      theme: Theme 4 again
			    theme: Theme 4 again
			  hallBuilder(): Hall 6 name=hall
			    gallery: Gallery 7 name=V
			      frame: Frame 8 width=2
			        theme: Theme 9 color=red
			      pictureBuilder(): Picture 10 scale=1 title=forwarded
			        frame: Frame 8 again
			        theme: Theme 9 again
			      theme: Theme 9 again
			    theme: Theme 9 again
			  theme: Theme 4 again
			Tour.mock, gallery custom: Tour 1
			  hallBuilder(): Hall 2 name=hall
			    gallery: Gallery 3 name=custom C
			      frame: Frame 4 width=2
			        theme: Theme 5 color=red
			      pictureBuilder(): Picture 6 scale=1 title=forwarded
			        frame: Frame 4 again
			        theme: Theme 5 again
			      theme: Theme 5 again
			    theme: Theme 5 again
			"""#,
		)
	}

	/// A library type of the module stands beneath three mocks of the module and has its own mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLibraryTypeStandsBeneathMocksAndHasItsOwnMock(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .ownLibraryType,
			order: order,
			printed: #"""
			Catalog.mock: Catalog 1 name=catalog
			  pageBuilder(): Page 2 number=1
			    shelf: Shelf 3 width=2
			      theme: Theme 4 color=red
			    theme: Theme 4 again
			  shelf: Shelf 5 width=2
			    theme: Theme 4 again
			  theme: Theme 4 again
			Catalog.mock, name C, shelf 7, page 3 with shelf 8: Catalog 1 name=C
			  pageBuilder(): Page 2 number=3
			    shelf: Shelf 3 width=8
			      theme: Theme 4 color=red
			    theme: Theme 4 again
			  shelf: Shelf 5 width=7
			    theme: Theme 4 again
			  theme: Theme 4 again
			Stand.mock, catalog K: Stand 1 name=stand
			  catalog: Catalog 2 name=K
			    pageBuilder(): Page 3 number=1
			      shelf: Shelf 4 width=2
			        theme: Theme 5 color=red
			      theme: Theme 5 again
			    shelf: Shelf 6 width=2
			      theme: Theme 5 again
			    theme: Theme 5 again
			Market.mock: Market 1
			  stand: Stand 2 name=stand
			    catalog: Catalog 3 name=catalog
			      pageBuilder(): Page 4 number=1
			        shelf: Shelf 5 width=2
			          theme: Theme 6 color=red
			        theme: Theme 6 again
			      shelf: Shelf 7 width=2
			        theme: Theme 6 again
			      theme: Theme 6 again
			  theme: Theme 6 again
			Market.mock, theme blue, catalog M, its page 4: Market 1
			  stand: Stand 2 name=S
			    catalog: Catalog 3 name=M
			      pageBuilder(): Page 4 number=4
			        shelf: Shelf 5 width=2
			          theme: Theme 6 color=blue
			        theme: Theme 6 again
			      shelf: Shelf 7 width=2
			        theme: Theme 6 again
			      theme: Theme 6 again
			  theme: Theme 6 again
			Fair.mock: Fair 1
			  stand: Stand 2 name=stand
			    catalog: Catalog 3 name=catalog
			      pageBuilder(): Page 4 number=1
			        shelf: Shelf 5 width=2
			          theme: Theme 6 color=red
			        theme: Theme 6 again
			      shelf: Shelf 7 width=2
			        theme: Theme 6 again
			      theme: Theme 6 again
			  standBuilder(): Stand 8 name=stand
			    catalog: Catalog 9 name=catalog
			      pageBuilder(): Page 10 number=1
			        shelf: Shelf 11 width=2
			          theme: Theme 6 again
			        theme: Theme 6 again
			      shelf: Shelf 12 width=2
			        theme: Theme 6 again
			      theme: Theme 6 again
			  theme: Theme 6 again
			Fair.mock, built stand's catalog B, its shelf 9, stand's catalog A: Fair 1
			  stand: Stand 2 name=stand
			    catalog: Catalog 3 name=A
			      pageBuilder(): Page 4 number=1
			        shelf: Shelf 5 width=2
			          theme: Theme 6 color=red
			        theme: Theme 6 again
			      shelf: Shelf 7 width=2
			        theme: Theme 6 again
			      theme: Theme 6 again
			  standBuilder(): Stand 8 name=stand
			    catalog: Catalog 9 name=B
			      pageBuilder(): Page 10 number=1
			        shelf: Shelf 11 width=2
			          theme: Theme 6 again
			        theme: Theme 6 again
			      shelf: Shelf 12 width=9
			        theme: Theme 6 again
			      theme: Theme 6 again
			  theme: Theme 6 again
			Fair.mock, built stand's catalog custom: Fair 1
			  stand: Stand 2 name=stand
			    catalog: Catalog 3 name=catalog
			      pageBuilder(): Page 4 number=1
			        shelf: Shelf 5 width=2
			          theme: Theme 6 color=red
			        theme: Theme 6 again
			      shelf: Shelf 7 width=2
			        theme: Theme 6 again
			      theme: Theme 6 again
			  standBuilder(): Stand 8 name=stand
			    catalog: Catalog 9 name=custom X
			      pageBuilder(): Page 10 number=1
			        shelf: Shelf 11 width=2
			          theme: Theme 6 again
			        theme: Theme 6 again
			      shelf: Shelf 12 width=2
			        theme: Theme 6 again
			      theme: Theme 6 again
			  theme: Theme 6 again
			"""#,
		)
	}

	/// The module declares a library type that the mock’s tree does not hold.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenModuleDeclaresLibraryTypeNoMockHolds(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .libraryTypeNotInTree,
			order: order,
			printed: #"""
			Screen.mock: Screen 1 name=screen
			  presenter: Presenter 2 name=presenter
			    cell: Cell 3 text=cell
			    storeBuilder(): Store 4 name=store
			      screenBuilder(): Screen 5 name=screen
			        presenter: Presenter 6 name=presenter
			          cell: Cell 7 text=cell
			          storeBuilder(): Store 8 name=store
			Screen.mock, name R, presenter P, store S, cell T: Screen 1 name=R
			  presenter: Presenter 2 name=P
			    cell: Cell 3 text=T
			    storeBuilder(): Store 4 name=S
			      screenBuilder(): Screen 5 name=screen
			        presenter: Presenter 6 name=P
			          cell: Cell 7 text=T
			          storeBuilder(): Store 8 name=S
			Presenter.mock, name R, store S: Presenter 1 name=R
			  cell: Cell 2 text=cell
			  storeBuilder(): Store 3 name=S
			    screenBuilder(): Screen 4 name=screen
			      presenter: Presenter 5 name=presenter
			        cell: Cell 6 text=cell
			        storeBuilder(): Store 7 name=S
			Store.mock, name R, screen C: Store 1 name=R
			  screenBuilder(): Screen 2 name=C
			    presenter: Presenter 3 name=presenter
			      cell: Cell 4 text=cell
			      storeBuilder(): Store 5 name=store
			        screenBuilder(): Screen 6 name=C
			          presenter: Presenter 7 name=presenter
			            cell: Cell 8 text=cell
			"""#,
		)
	}

	/// A loop through a library type of the module, entered from each of its mocks and gone round three times, with each
	/// member overridden.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLoopThroughLibraryTypeIsEnteredFromEveryMock(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .loopLibraryType,
			order: order,
			printed: Self.loopThroughLibraryTypePrint,
		)
	}

	/// The value a mock takes for a type beneath a thread-safe builder reaches that type beneath a plain builder too, where
	/// the mock of a library type takes the value as a plain builder.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsValueToBothBuildersTypes_whenLibraryTypesMockTakesItPlainly(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .valueNothingBuildsBeneathPlainAndThreadSafeBuilders,
			order: order,
			printed: #"""
			Screen.mock: Screen 1
			  leafBuilder(): Leaf 2
			    lamp: Lamp 3 name=screen
			  spareBuilder(): Leaf 4
			    lamp: Lamp 5 name=screen
			Hall.mock: Hall 1
			  leafBuilder(): Leaf 2
			    lamp: Lamp 3 name=hall
			"""#,
		)
	}

	/// `Deck`’s public mock stands beneath `Screen` and again beneath the thread-safe builder of the `Beacon` that fills its
	/// place. `Screen`’s mock takes a thread-safe builder of the wick alone, which the `Beacon` outside that builder reads too,
	/// while `Fair`’s mock takes one for each of the two.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsThreadSafeBuildersValueToTypeOutsideIt_whenMockTakesNoPlainBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockBeneathValueOnlyThreadSafeBuilderTakes,
			order: order,
			printed: #"""
			Screen.mock: Screen 1
			  deck: Deck 2
			    gear: Gear 3
			    light: Beacon 4
			      deckAgain(): Deck 5
			        gear: Gear 6
			        light: Beacon 7
			          deckAgain(): Deck 8
			            gear: Gear 9
			            light: Beacon 10
			              wick: Candle 11 name=screen
			          wick: Candle 12 name=screen
			      wick: Candle 13 name=screen
			Fair.mock: Fair 1
			  dock: Dock 2
			    gear: Gear 3
			    light: Beacon 4
			      deckAgain(): Deck 5
			        gear: Gear 6
			        light: Beacon 7
			          deckAgain(): Deck 8
			            gear: Gear 9
			            light: Beacon 10
			              wick: Candle 11 name=thread-safe
			          wick: Candle 12 name=thread-safe
			      wick: Candle 13 name=plain
			"""#,
		)
	}

	/// The same loop closed through a `SendableInstantiator`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenThreadSafeLoopThroughLibraryTypeIsEnteredFromEveryMock(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .loopLibraryTypeThreadSafe,
			order: order,
			printed: Self.loopThroughLibraryTypePrint,
		)
	}

	/// A loop through a library type of the module beneath a mock that builds it with a thread-safe builder.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLoopThroughLibraryTypeStandsBeneathThreadSafeBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .loopLibraryTypeBeneathThreadSafe,
			order: order,
			printed: #"""
			Stage.mock: Stage 1 name=stage
			  screenBuilder(): Screen 2 name=screen
			    cell: Cell 3 text=cell
			    presenter: Presenter 4 name=presenter
			      badge: Badge 5 count=1
			        cell: Cell 3 again
			      cell: Cell 3 again
			      storeBuilder(): Store 6 name=store
			        screenBuilder(): Screen 7 name=screen
			          cell: Cell 8 text=cell
			          presenter: Presenter 9 name=presenter
			            badge: Badge 10 count=1
			              cell: Cell 8 again
			            cell: Cell 8 again
			            storeBuilder(): Store 11 name=store
			              screenBuilder(): Screen 12 name=screen
			                cell: Cell 13 text=cell
			                presenter: Presenter 14 name=presenter
			                  badge: Badge 15 count=1
			                    cell: Cell 13 again
			                  cell: Cell 13 again
			                  storeBuilder(): Store 16 name=store
			Stage.mock, screen C, its cell own: Stage 1 name=R
			  screenBuilder(): Screen 2 name=C
			    cell: Cell 3 text=own
			    presenter: Presenter 4 name=presenter
			      badge: Badge 5 count=1
			        cell: Cell 3 again
			      cell: Cell 3 again
			      storeBuilder(): Store 6 name=store
			        screenBuilder(): Screen 7 name=C
			          cell: Cell 8 text=own
			          presenter: Presenter 9 name=presenter
			            badge: Badge 10 count=1
			              cell: Cell 8 again
			            cell: Cell 8 again
			            storeBuilder(): Store 11 name=store
			              screenBuilder(): Screen 12 name=C
			                cell: Cell 13 text=own
			                presenter: Presenter 14 name=presenter
			                  badge: Badge 15 count=1
			                    cell: Cell 13 again
			                  cell: Cell 13 again
			                  storeBuilder(): Store 16 name=store
			"""#,
		)
	}

	/// A loop through plain types of another module, gone round three times.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLoopRunsThroughOtherModulesPlainType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .loopOtherModulePlainType,
			order: order,
			printed: Self.loopThroughOtherModulesTypePrint,
		)
	}

	/// The same loop closed through a `SendableInstantiator`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenThreadSafeLoopRunsThroughOtherModulesPlainType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .loopOtherModulePlainTypeThreadSafe,
			order: order,
			printed: Self.loopThroughOtherModulesTypePrint,
		)
	}

	/// A loop through a library type of another module, gone round three times.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLoopRunsThroughOtherModulesLibraryType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .loopOtherModuleLibraryType,
			order: order,
			printed: Self.loopThroughOtherModulesTypePrint,
		)
	}

	/// The same loop closed through a `SendableInstantiator`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenThreadSafeLoopRunsThroughOtherModulesLibraryType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .loopOtherModuleLibraryTypeThreadSafe,
			order: order,
			printed: Self.loopThroughOtherModulesTypePrint,
		)
	}

	/// A library type that is an actor has its own mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenMockedLibraryTypeIsActor(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .libraryRootActor,
			order: order,
			printed: #"""
			Catalog.mock: Catalog 1 name=catalog
			  pageBuilder(): Page 2 number=1
			    shelf: Shelf 3 width=2
			      theme: Theme 4 color=red
			    theme: Theme 4 again
			  shelf: Shelf 5 width=2
			    theme: Theme 4 again
			  theme: Theme 4 again
			Catalog.mock, name C, shelf 7, page 3 with shelf 8: Catalog 1 name=C
			  pageBuilder(): Page 2 number=3
			    shelf: Shelf 3 width=8
			      theme: Theme 4 color=red
			    theme: Theme 4 again
			  shelf: Shelf 5 width=7
			    theme: Theme 4 again
			  theme: Theme 4 again
			Kiosk.mock: Kiosk 1
			  catalogBuilder(): Catalog 2 name=catalog
			    pageBuilder(): Page 3 number=1
			      shelf: Shelf 4 width=2
			        theme: Theme 5 color=red
			      theme: Theme 5 again
			    shelf: Shelf 6 width=2
			      theme: Theme 5 again
			    theme: Theme 5 again
			  theme: Theme 5 again
			Kiosk.mock, theme blue, catalog K, its page 4: Kiosk 1
			  catalogBuilder(): Catalog 2 name=K
			    pageBuilder(): Page 3 number=4
			      shelf: Shelf 4 width=2
			        theme: Theme 5 color=blue
			      theme: Theme 5 again
			    shelf: Shelf 6 width=2
			      theme: Theme 5 again
			    theme: Theme 5 again
			  theme: Theme 5 again
			"""#,
		)
	}

	/// A library type’s own mock hands values of its tree to a thread-safe builder.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenMockedLibraryTypesTreeIsHandedToThreadSafeBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .libraryRootThreadSafe,
			order: order,
			printed: #"""
			Catalog.mock: Catalog 1 name=catalog
			  pageBuilder(): Page 2 number=1
			    noteBuilder(): Note 3 size=6 text=forwarded
			      shelf: Shelf 4 width=2
			        theme: Theme 5 color=red
			    shelf: Shelf 4 again
			    theme: Theme 5 again
			  shelf: Shelf 6 width=2
			    theme: Theme 5 again
			  theme: Theme 5 again
			Catalog.mock, name C, shelf 7, page 3 with shelf 8, note 9: Catalog 1 name=C
			  pageBuilder(): Page 2 number=3
			    noteBuilder(): Note 3 size=9 text=forwarded
			      shelf: Shelf 4 width=8
			        theme: Theme 5 color=red
			    shelf: Shelf 4 again
			    theme: Theme 5 again
			  shelf: Shelf 6 width=7
			    theme: Theme 5 again
			  theme: Theme 5 again
			Kiosk.mock, theme blue, catalog K, its page 4: Kiosk 1
			  catalog: Catalog 2 name=K
			    pageBuilder(): Page 3 number=4
			      noteBuilder(): Note 4 size=6 text=forwarded
			        shelf: Shelf 5 width=2
			          theme: Theme 6 color=blue
			      shelf: Shelf 5 again
			      theme: Theme 6 again
			    shelf: Shelf 7 width=2
			      theme: Theme 6 again
			    theme: Theme 6 again
			  theme: Theme 6 again
			"""#,
		)
	}

	/// Two modules declare one type name, one of them out of the mock’s sight.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenTwoModulesDeclareOneTypeNameAndMockReachesOne(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .oneHiddenBeside,
			order: order,
			printed: #"""
			Screen.mock: Screen 1
			  card: Card 2 name=card
			  label: Label 3 name=label
			    badge: Badge 4 text=b
			Screen.mock, card C, label's badge T: Screen 1
			  card: Card 2 name=C
			  label: Label 3 name=label
			    badge: Badge 4 text=T
			Shelf.mock, badge T: Shelf 1
			  badge: Badge 2 text=T
			  label: Label 3 name=label
			    badge: Badge 4 text=b
			"""#,
		)
	}

	/// Types of another module beneath an inline tree are built by a hand-written mock method and by a `mockOnly` fake.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenOtherModulesTypesHaveHandWrittenMockAndMockOnlyFake(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .handWrittenMocks,
			order: order,
			printed: #"""
			Desk.mock: Desk 1
			  panel: Panel 2 name=panel
			    clock: Clock 3 name=made by mock, mock clock
			      battery: Battery 4 charge=100
			    service: FakeService 5 tag=made by mock, fake
			Desk.mock, clock N, battery 7, fake T: Desk 1
			  panel: Panel 2 name=panel
			    clock: Clock 3 name=made by mock, N
			      battery: Battery 4 charge=7
			    service: FakeService 5 tag=made by mock, T
			Room.mock: Room 1
			  clock: Clock 2 name=made by mock, mock clock
			    battery: Battery 3 charge=100
			  panelBuilder(): Panel 4 name=panel
			    clock: Clock 5 name=made by mock, mock clock
			      battery: Battery 6 charge=100
			    service: FakeService 7 tag=made by mock, fake
			Room.mock, panel's clock N, clock K: Room 1
			  clock: Clock 2 name=made by mock, K
			    battery: Battery 3 charge=100
			  panelBuilder(): Panel 4 name=panel
			    clock: Clock 5 name=made by mock, N
			      battery: Battery 6 charge=100
			    service: FakeService 7 tag=made by mock, fake
			"""#,
		)
	}

	/// A type reads a plain lazy value with no thread-safe wrapper between its declaration and the reader. That the loop is also
	/// entered through a thread-safe builder elsewhere is no reason for an error.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLoopWithPlainLazyValueIsAlsoEnteredThroughThreadSafeBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .buildsLoopEnteredThreadSafeElsewhere,
			order: order,
			printed: Self.lazyValueInLoopPrint,
		)
	}

	/// The same loop in another module than the mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenOtherModulesLoopWithPlainLazyValueIsAlsoEnteredThroughThreadSafeBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .buildsLoopOtherModule,
			order: order,
			printed: Self.lazyValueInLoopPrint,
		)
	}

	/// Two types each instantiate a type no module in sight declares, which the mock takes as one parameter, and one of the two is
	/// built twice: all hold the value passed.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenTwoTypesBuildTypeTheirModuleCannotSee(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .typeOutOfSightBuiltTwice,
			order: order,
			printed: #"""
			Bridge.mock: Bridge 1 name=bridge
			  deckBuilder(): Deck 2 name=deck
			    gaugeBuilder(): Gauge 3 name=gauge
			      light: Flare 4 name=F
			    light: Flare 4 again
			  gauge: Gauge 5 name=gauge
			    light: Flare 4 again
			Bridge.mock, deck D, its gauge G, gauge H: Bridge 1 name=R
			  deckBuilder(): Deck 2 name=D
			    gaugeBuilder(): Gauge 3 name=G
			      light: Flare 4 name=F
			    light: Flare 4 again
			  gauge: Gauge 5 name=H
			    light: Flare 4 again
			"""#,
		)
	}

	/// The same types in another module than the mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenOtherModulesTypesBuildTypeNoModuleInSightDeclares(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .typeOutOfSightOtherModule,
			order: order,
			printed: #"""
			Bridge.mock: Bridge 1 name=bridge
			  deckBuilder(): Deck 2 name=deck
			    gaugeBuilder(): Gauge 3 name=gauge
			      light: Flare 4 name=F
			    light: Flare 4 again
			  gauge: Gauge 5 name=gauge
			    light: Flare 4 again
			Bridge.mock, deck D, its gauge G, gauge H: Bridge 1 name=R
			  deckBuilder(): Deck 2 name=D
			    gaugeBuilder(): Gauge 3 name=G
			      light: Flare 4 name=F
			    light: Flare 4 again
			  gauge: Gauge 5 name=H
			    light: Flare 4 again
			"""#,
		)
	}

	/// The same declarations beneath a library type. Its own mock takes a builder and calls it for each instance, and the mock
	/// that builds the library type inline takes one value.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenMockedLibraryTypeBuildsTypeItsModuleCannotSee(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .typeOutOfSightLibraryRoot,
			order: order,
			printed: #"""
			Bridge.mock: Bridge 1 name=bridge
			  deck: Deck 2 name=deck
			    gauge: Gauge 3 name=gauge
			      light: Flare 4 name=F
			    gaugeBuilder(): Gauge 5 name=gauge
			      light: Flare 4 again
			    light: Flare 4 again
			Bridge.mock, deck D, its gauge G, built gauge H: Bridge 1 name=R
			  deck: Deck 2 name=D
			    gauge: Gauge 3 name=G
			      light: Flare 4 name=F
			    gaugeBuilder(): Gauge 5 name=H
			      light: Flare 4 again
			    light: Flare 4 again
			Deck.mock: Deck 1 name=deck
			  gauge: Gauge 2 name=gauge
			    light: Flare 3 name=F
			  gaugeBuilder(): Gauge 4 name=gauge
			    light: Flare 5 name=F
			  light: Flare 6 name=F
			"""#,
		)
	}

	/// A library type’s place that takes a builder nobody provides makes the mock take it as a parameter.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenMockTakesBuilderOfPlaceNobodyFills(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .placeNobodyFills,
			order: order,
			printed: #"""
			Tour.mock: Tour 1
			  deck: Deck 2
			    lampBuilder(): Torch 3
			    panelBuilder(): Panel 4
			      knob: Knob 5
			Tour.mock, panel's knob passed: (knob: Knob, mock: Tour) 1
			  knob: Knob 2
			  mock: Tour 3
			    deck: Deck 4
			      lampBuilder(): Torch 5
			      panelBuilder(): Panel 6
			        knob: Knob 2 again
			Fair.mock, panel's knob passed: (knob: Knob, mock: Fair) 1
			  knob: Knob 2
			  mock: Fair 3
			    panelBuilder(): Panel 4
			      knob: Knob 2 again
			"""#,
		)
	}

	/// A mock builds another module’s type that has a public mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenMockBuildsOtherModulesTypeWithPublicMock(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockCall,
			order: order,
			printed: #"""
			Tour.mock: Tour 1
			  deck: Deck 2
			    panelBuilder(): Panel 3
			      knob: Knob 4
			Tour.mock, panel's knob passed: (knob: Knob, mock: Tour) 1
			  knob: Knob 2
			  mock: Tour 3
			    deck: Deck 4
			      panelBuilder(): Panel 5
			        knob: Knob 2 again
			Fair.mock, panel's knob passed: (knob: Knob, mock: Fair) 1
			  knob: Knob 2
			  mock: Fair 3
			    panelBuilder(): Panel 4
			      knob: Knob 2 again
			"""#,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Compiles `application` with its generated code and its program, and expects the program to print what it printed
	/// with 2.4.6's code.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectReleasedPrint(of application: MockLibraryTypesApplication, order: MockLibraryTypesApplication.PropertyOrder, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let modules = application.moduleFixtures(order: order)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: application.program(order: order),
			filesToDelete: &filesToDelete,
		)
		#expect(printed == expected + "\n", sourceLocation: sourceLocation)
	}

	private static let loopThroughLibraryTypePrint = #"""
	Screen.mock: Screen 1 name=screen
	  cell: Cell 2 text=cell
	  presenter: Presenter 3 name=presenter
	    badge: Badge 4 count=1
	      cell: Cell 2 again
	    cell: Cell 2 again
	    storeBuilder(): Store 5 name=store
	      screenBuilder(): Screen 6 name=screen
	        cell: Cell 7 text=cell
	        presenter: Presenter 8 name=presenter
	          badge: Badge 9 count=1
	            cell: Cell 7 again
	          cell: Cell 7 again
	          storeBuilder(): Store 10 name=store
	            screenBuilder(): Screen 11 name=screen
	              cell: Cell 12 text=cell
	              presenter: Presenter 13 name=presenter
	                badge: Badge 14 count=1
	                  cell: Cell 12 again
	                cell: Cell 12 again
	                storeBuilder(): Store 15 name=store
	                  screenBuilder(): Screen 16 name=screen
	                    cell: Cell 17 text=cell
	                    presenter: Presenter 18 name=presenter
	                      badge: Badge 19 count=1
	                        cell: Cell 17 again
	                      cell: Cell 17 again
	Screen.mock, presenter P: Screen 1 name=screen
	  cell: Cell 2 text=cell
	  presenter: Presenter 3 name=P
	    badge: Badge 4 count=1
	      cell: Cell 2 again
	    cell: Cell 2 again
	    storeBuilder(): Store 5 name=store
	      screenBuilder(): Screen 6 name=screen
	        cell: Cell 7 text=cell
	        presenter: Presenter 8 name=P
	          badge: Badge 9 count=1
	            cell: Cell 7 again
	          cell: Cell 7 again
	          storeBuilder(): Store 10 name=store
	            screenBuilder(): Screen 11 name=screen
	              cell: Cell 12 text=cell
	              presenter: Presenter 13 name=P
	                badge: Badge 14 count=1
	                  cell: Cell 12 again
	                cell: Cell 12 again
	                storeBuilder(): Store 15 name=store
	                  screenBuilder(): Screen 16 name=screen
	                    cell: Cell 17 text=cell
	                    presenter: Presenter 18 name=P
	                      badge: Badge 19 count=1
	                        cell: Cell 17 again
	                      cell: Cell 17 again
	Screen.mock, store S, badge 5, cell T: Screen 1 name=R
	  cell: Cell 2 text=T
	  presenter: Presenter 3 name=presenter
	    badge: Badge 4 count=5
	      cell: Cell 2 again
	    cell: Cell 2 again
	    storeBuilder(): Store 5 name=S
	      screenBuilder(): Screen 6 name=screen
	        cell: Cell 7 text=cell
	        presenter: Presenter 8 name=presenter
	          badge: Badge 9 count=5
	            cell: Cell 7 again
	          cell: Cell 7 again
	          storeBuilder(): Store 10 name=S
	            screenBuilder(): Screen 11 name=screen
	              cell: Cell 12 text=cell
	              presenter: Presenter 13 name=presenter
	                badge: Badge 14 count=5
	                  cell: Cell 12 again
	                cell: Cell 12 again
	                storeBuilder(): Store 15 name=S
	                  screenBuilder(): Screen 16 name=screen
	                    cell: Cell 17 text=cell
	                    presenter: Presenter 18 name=presenter
	                      badge: Badge 19 count=5
	                        cell: Cell 17 again
	                      cell: Cell 17 again
	Presenter.mock, name R: Presenter 1 name=R
	  badge: Badge 2 count=1
	    cell: Cell 3 text=cell
	  cell: Cell 3 again
	  storeBuilder(): Store 4 name=store
	    screenBuilder(): Screen 5 name=screen
	      cell: Cell 6 text=cell
	      presenter: Presenter 7 name=presenter
	        badge: Badge 8 count=1
	          cell: Cell 6 again
	        cell: Cell 6 again
	        storeBuilder(): Store 9 name=store
	          screenBuilder(): Screen 10 name=screen
	            cell: Cell 11 text=cell
	            presenter: Presenter 12 name=presenter
	              badge: Badge 13 count=1
	                cell: Cell 11 again
	              cell: Cell 11 again
	              storeBuilder(): Store 14 name=store
	                screenBuilder(): Screen 15 name=screen
	                  cell: Cell 16 text=cell
	                  presenter: Presenter 17 name=presenter
	                    badge: Badge 18 count=1
	                      cell: Cell 16 again
	                    cell: Cell 16 again
	Presenter.mock, store S, its screen C, badge 5: Presenter 1 name=R
	  badge: Badge 2 count=5
	    cell: Cell 3 text=cell
	  cell: Cell 3 again
	  storeBuilder(): Store 4 name=S
	    screenBuilder(): Screen 5 name=C
	      cell: Cell 6 text=cell
	      presenter: Presenter 7 name=presenter
	        badge: Badge 8 count=1
	          cell: Cell 6 again
	        cell: Cell 6 again
	        storeBuilder(): Store 9 name=S
	          screenBuilder(): Screen 10 name=C
	            cell: Cell 11 text=cell
	            presenter: Presenter 12 name=presenter
	              badge: Badge 13 count=1
	                cell: Cell 11 again
	              cell: Cell 11 again
	              storeBuilder(): Store 14 name=S
	                screenBuilder(): Screen 15 name=C
	                  cell: Cell 16 text=cell
	                  presenter: Presenter 17 name=presenter
	                    badge: Badge 18 count=1
	                      cell: Cell 16 again
	                    cell: Cell 16 again
	Store.mock, name R, screen C, its cell T: Store 1 name=R
	  screenBuilder(): Screen 2 name=C
	    cell: Cell 3 text=T
	    presenter: Presenter 4 name=presenter
	      badge: Badge 5 count=1
	        cell: Cell 3 again
	      cell: Cell 3 again
	      storeBuilder(): Store 6 name=store
	        screenBuilder(): Screen 7 name=C
	          cell: Cell 8 text=T
	          presenter: Presenter 9 name=presenter
	            badge: Badge 10 count=1
	              cell: Cell 8 again
	            cell: Cell 8 again
	            storeBuilder(): Store 11 name=store
	              screenBuilder(): Screen 12 name=C
	                cell: Cell 13 text=T
	                presenter: Presenter 14 name=presenter
	                  badge: Badge 15 count=1
	                    cell: Cell 13 again
	                  cell: Cell 13 again
	                  storeBuilder(): Store 16 name=store
	Screen.mock, presenter custom: Screen 1 name=screen
	  cell: Cell 2 text=cell
	  presenter: Presenter 3 name=custom P
	    badge: Badge 4 count=1
	      cell: Cell 2 again
	    cell: Cell 2 again
	    storeBuilder(): Store 5 name=store
	      screenBuilder(): Screen 6 name=screen
	        cell: Cell 7 text=cell
	        presenter: Presenter 8 name=custom P
	          badge: Badge 9 count=1
	            cell: Cell 7 again
	          cell: Cell 7 again
	          storeBuilder(): Store 10 name=store
	            screenBuilder(): Screen 11 name=screen
	              cell: Cell 12 text=cell
	              presenter: Presenter 13 name=custom P
	                badge: Badge 14 count=1
	                  cell: Cell 12 again
	                cell: Cell 12 again
	                storeBuilder(): Store 15 name=store
	                  screenBuilder(): Screen 16 name=screen
	                    cell: Cell 17 text=cell
	                    presenter: Presenter 18 name=custom P
	                      badge: Badge 19 count=1
	                        cell: Cell 17 again
	                      cell: Cell 17 again
	"""#

	private static let loopThroughOtherModulesTypePrint = #"""
	Screen.mock: Screen 1 name=screen
	  presenter: Presenter 2 name=presenter
	    badge: Badge 3 count=1
	    storeBuilder(): Store 4 name=store
	      screenBuilder(): Screen 5 name=screen
	        presenter: Presenter 6 name=presenter
	          badge: Badge 7 count=1
	          storeBuilder(): Store 8 name=store
	            screenBuilder(): Screen 9 name=screen
	              presenter: Presenter 10 name=presenter
	                badge: Badge 11 count=1
	                storeBuilder(): Store 12 name=store
	                  screenBuilder(): Screen 13 name=screen
	                    presenter: Presenter 14 name=presenter
	                      badge: Badge 15 count=1
	Screen.mock, presenter P, store S, badge 5: Screen 1 name=R
	  presenter: Presenter 2 name=P
	    badge: Badge 3 count=5
	    storeBuilder(): Store 4 name=S
	      screenBuilder(): Screen 5 name=screen
	        presenter: Presenter 6 name=P
	          badge: Badge 7 count=5
	          storeBuilder(): Store 8 name=S
	            screenBuilder(): Screen 9 name=screen
	              presenter: Presenter 10 name=P
	                badge: Badge 11 count=5
	                storeBuilder(): Store 12 name=S
	                  screenBuilder(): Screen 13 name=screen
	                    presenter: Presenter 14 name=P
	                      badge: Badge 15 count=5
	Store.mock: Store 1 name=store
	  screenBuilder(): Screen 2 name=screen
	    presenter: Presenter 3 name=presenter
	      badge: Badge 4 count=1
	      storeBuilder(): Store 5 name=store
	        screenBuilder(): Screen 6 name=screen
	          presenter: Presenter 7 name=presenter
	            badge: Badge 8 count=1
	            storeBuilder(): Store 9 name=store
	              screenBuilder(): Screen 10 name=screen
	                presenter: Presenter 11 name=presenter
	                  badge: Badge 12 count=1
	                  storeBuilder(): Store 13 name=store
	Store.mock, name R, screen C: Store 1 name=R
	  screenBuilder(): Screen 2 name=C
	    presenter: Presenter 3 name=presenter
	      badge: Badge 4 count=1
	      storeBuilder(): Store 5 name=store
	        screenBuilder(): Screen 6 name=C
	          presenter: Presenter 7 name=presenter
	            badge: Badge 8 count=1
	            storeBuilder(): Store 9 name=store
	              screenBuilder(): Screen 10 name=C
	                presenter: Presenter 11 name=presenter
	                  badge: Badge 12 count=1
	                  storeBuilder(): Store 13 name=store
	Screen.mock, presenter custom: Screen 1 name=screen
	  presenter: Presenter 2 name=custom P
	    badge: Badge 3 count=1
	    storeBuilder(): Store 4 name=store
	      screenBuilder(): Screen 5 name=screen
	        presenter: Presenter 6 name=custom P
	          badge: Badge 7 count=1
	          storeBuilder(): Store 8 name=store
	            screenBuilder(): Screen 9 name=screen
	              presenter: Presenter 10 name=custom P
	                badge: Badge 11 count=1
	                storeBuilder(): Store 12 name=store
	                  screenBuilder(): Screen 13 name=screen
	                    presenter: Presenter 14 name=custom P
	                      badge: Badge 15 count=1
	"""#

	private static let lazyValueInLoopPrint = #"""
	Stage.mock: Stage 1 name=stage
	  dock: Dock 2 name=dock
	    clock: SendableLazilyInstantiated<Clock> 3
	      state: () 4
	    rowBuilder(): Row 5 name=row
	      clock: Clock 6 name=clock
	      dockBuilder(): Dock 7 name=dock
	        clock: SendableLazilyInstantiated<Clock> 8
	          state: () 9
	        screen: Screen 10 name=screen
	          row: Row 11 name=row
	            clock: Clock 12 name=clock
	    screen: Screen 13 name=screen
	      clock(): Clock 14 name=clock
	      row: Row 15 name=row
	        clock: Clock 14 again
	        dockBuilder(): Dock 16 name=dock
	          clock: SendableLazilyInstantiated<Clock> 17
	            state: () 18
	          rowBuilder(): Row 19 name=row
	            clock: Clock 20 name=clock
	          screen: Screen 21 name=screen
	            clock(): Clock 22 name=clock
	            row: Row 23 name=row
	              clock: Clock 22 again
	              dockBuilder(): Dock 24 name=dock
	                clock: SendableLazilyInstantiated<Clock> 25
	                  state: () 26
	                screen: Screen 27 name=screen
	                  row: Row 28 name=row
	                    clock: Clock 29 name=clock
	Stage.mock, dock's clock D: Stage 1 name=R
	  dock: Dock 2 name=dock
	    clock: SendableLazilyInstantiated<Clock> 3
	      state: () 4
	    rowBuilder(): Row 5 name=row
	      clock: Clock 6 name=D
	      dockBuilder(): Dock 7 name=dock
	        clock: SendableLazilyInstantiated<Clock> 8
	          state: () 9
	        screen: Screen 10 name=screen
	          row: Row 11 name=row
	            clock: Clock 12 name=clock
	    screen: Screen 13 name=screen
	      clock(): Clock 14 name=clock
	      row: Row 15 name=row
	        clock: Clock 14 again
	        dockBuilder(): Dock 16 name=dock
	          clock: SendableLazilyInstantiated<Clock> 17
	            state: () 18
	          rowBuilder(): Row 19 name=row
	            clock: Clock 20 name=D
	          screen: Screen 21 name=screen
	            clock(): Clock 22 name=clock
	            row: Row 23 name=row
	              clock: Clock 22 again
	              dockBuilder(): Dock 24 name=dock
	                clock: SendableLazilyInstantiated<Clock> 25
	                  state: () 26
	                screen: Screen 27 name=screen
	                  row: Row 28 name=row
	                    clock: Clock 29 name=clock
	"""#
}
