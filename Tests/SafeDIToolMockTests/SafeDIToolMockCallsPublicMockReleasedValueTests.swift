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

/// What a mock holds that calls another module’s public mock (`generateMock: .public`), compared with what published SafeDI
/// 2.4.6 built from the same app, for the mock code of 2.4.7. Each app is compiled in Swift 6 mode with its generated code
/// and a program that goes through what each mock built, and the print is compared with 2.4.6’s, which is written in the
/// test and is the same in both orders of each type’s properties. No test reads the generator’s own text. Under
/// `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and the values aren’t compared.
struct SafeDIToolMockCallsPublicMockReleasedValueTests: ~Copyable {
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

	/// An override of a type reaches the instance its owner builds and what that builds through the loop, and nothing beneath the place of a called public mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachPlaceItsOverrides_whenTypeOfLoopIsBuiltForItselfAndForPlaceOfCalledPublicMock(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockBuildsTypeItAlsoFillsPlaceWith,
			order: order,
			printed: #"""
			Home.mock: Home 1 name=home
			  gardenBuilder(): Garden 2 name=garden
			    shelf: Shelf 3 width=1
			      label: Tag 4 text=tag
			        gardenBuilder(): Garden 5 name=garden
			          shelf: Shelf 6 width=1
			            label: Tag 7 text=tag
			              ink: Ink 8 color=black
			          tag: Tag 9 text=tag
			            ink: Ink 10 color=black
			        ink: Ink 11 color=black
			    tag: Tag 12 text=tag
			      gardenBuilder(): Garden 13 name=garden
			        shelf: Shelf 14 width=1
			          label: Tag 15 text=tag
			            ink: Ink 16 color=black
			        tag: Tag 17 text=tag
			          ink: Ink 18 color=black
			      ink: Ink 19 color=black
			Home.mock, garden G, tag T, its ink red, shelf 5: Home 1 name=home
			  gardenBuilder(): Garden 2 name=G
			    shelf: Shelf 3 width=5
			      label: Tag 4 text=tag
			        gardenBuilder(): Garden 5 name=garden
			          shelf: Shelf 6 width=1
			            label: Tag 7 text=tag
			              ink: Ink 8 color=black
			          tag: Tag 9 text=tag
			            ink: Ink 10 color=black
			        ink: Ink 11 color=black
			    tag: Tag 12 text=T
			      gardenBuilder(): Garden 13 name=G
			        shelf: Shelf 14 width=5
			          label: Tag 15 text=tag
			            ink: Ink 16 color=black
			        tag: Tag 17 text=T
			          ink: Ink 18 color=red
			      ink: Ink 19 color=red
			Home.mock, custom tag: Home 1 name=home
			  gardenBuilder(): Garden 2 name=garden
			    shelf: Shelf 3 width=1
			      label: Tag 4 text=tag
			        gardenBuilder(): Garden 5 name=garden
			          shelf: Shelf 6 width=1
			            label: Tag 7 text=tag
			              ink: Ink 8 color=black
			          tag: Tag 9 text=tag
			            ink: Ink 10 color=black
			        ink: Ink 11 color=black
			    tag: Tag 12 text=tag custom
			      gardenBuilder(): Garden 13 name=garden
			        shelf: Shelf 14 width=1
			          label: Tag 15 text=tag
			            ink: Ink 16 color=black
			        tag: Tag 17 text=tag custom
			          ink: Ink 18 color=black
			      ink: Ink 19 color=black
			"""#,
		)
	}

	/// A value nothing provides keeps its entry in `SafeDIOverrides` where only a called public mock reads it, and an engine that a type builds itself wins over it beneath that type.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersOverrideOfValue_whenOnlyCalledPublicMockReadsIt(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .onlyCalledPublicMockReadsValueNobodyProvides,
			order: order,
			printed: #"""
			Office.mock: Office 1
			  panel: Panel 2
			    engine(): Engine 3 power=1
			    readerBuilder(): Reader 4 name=reader
			      ledgerBuilder(): Ledger 5 title=ledger
			        engine(): Engine 3 again
			        page: Page 6 number=1
			  plannerBuilder(): Planner 7
			    ledger: Ledger 8 engine=nil title=ledger
			      page: Page 9 number=1
			    plannerBuilder(): Planner 10
			      ledger: Ledger 11 engine=nil title=ledger
			        page: Page 12 number=1
			      plannerBuilder(): Planner 13
			        ledger: Ledger 14 engine=nil title=ledger
			          page: Page 15 number=1
			      readerBuilder(): Reader 16 name=reader
			    readerBuilder(): Reader 17 name=reader
			      ledgerBuilder(): Ledger 18 engine=nil title=ledger
			        page: Page 19 number=1
			Office.mock, engine 8: Office 1
			  panel: Panel 2
			    engine(): Engine 3 power=1
			    readerBuilder(): Reader 4 name=reader
			      ledgerBuilder(): Ledger 5 title=ledger
			        engine(): Engine 3 again
			        page: Page 6 number=1
			  plannerBuilder(): Planner 7
			    ledger: Ledger 8 title=ledger
			      engine(): Engine 9 power=8
			      page: Page 10 number=1
			    plannerBuilder(): Planner 11
			      ledger: Ledger 12 title=ledger
			        engine(): Engine 9 again
			        page: Page 13 number=1
			      plannerBuilder(): Planner 14
			        ledger: Ledger 15 title=ledger
			          page: Page 16 number=1
			      readerBuilder(): Reader 17 name=reader
			    readerBuilder(): Reader 18 name=reader
			      ledgerBuilder(): Ledger 19 title=ledger
			        page: Page 20 number=1
			Office.mock, planner’s page 7: Office 1
			  panel: Panel 2
			    engine(): Engine 3 power=1
			    readerBuilder(): Reader 4 name=reader
			      ledgerBuilder(): Ledger 5 title=ledger
			        engine(): Engine 3 again
			        page: Page 6 number=1
			  plannerBuilder(): Planner 7
			    ledger: Ledger 8 engine=nil title=ledger
			      page: Page 9 number=7
			    plannerBuilder(): Planner 10
			      ledger: Ledger 11 engine=nil title=ledger
			        page: Page 12 number=7
			      plannerBuilder(): Planner 13
			        ledger: Ledger 14 engine=nil title=ledger
			          page: Page 15 number=7
			      readerBuilder(): Reader 16 name=reader
			    readerBuilder(): Reader 17 name=reader
			      ledgerBuilder(): Ledger 18 engine=nil title=ledger
			        page: Page 19 number=1
			Office.mock, panel’s engine 9, reader R, its page 6: Office 1
			  panel: Panel 2
			    engine(): Engine 3 power=9
			    readerBuilder(): Reader 4 name=R
			      ledgerBuilder(): Ledger 5 title=ledger
			        engine(): Engine 3 again
			        page: Page 6 number=6
			  plannerBuilder(): Planner 7
			    ledger: Ledger 8 engine=nil title=ledger
			      page: Page 9 number=1
			    plannerBuilder(): Planner 10
			      ledger: Ledger 11 engine=nil title=ledger
			        page: Page 12 number=1
			      plannerBuilder(): Planner 13
			        ledger: Ledger 14 engine=nil title=ledger
			          page: Page 15 number=1
			      readerBuilder(): Reader 16 name=reader
			    readerBuilder(): Reader 17 name=reader
			      ledgerBuilder(): Ledger 18 engine=nil title=ledger
			        page: Page 19 number=1
			"""#,
		)
	}

	/// A builder passed to a public mock fills the place of the public mock it calls, alone and beside overrides.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_usesPassedBuilder_whenItStandsInPlaceOfWhatMockWouldBuild(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockTakesBuilderInPlaceOfFill,
			order: order,
			printed: #"""
			Lobby.mock: Lobby 1
			  lamp: Lamp 2 watts=40
			  screen: Screen 3
			    frame: Frame 4 size=1
			    lamp: Lamp 2 again
			    writerBuilder(): Quill 5 tip=fine
			      quillBuilder(): Quill 6 tip=fine
			        quillBuilder(): Quill 7 tip=fine
			Lobby.mock, pencil passed: Lobby 1
			  lamp: Lamp 2 watts=40
			  screen: Screen 3
			    frame: Frame 4 size=1
			    lamp: Lamp 2 again
			    writerBuilder(): Pencil 5
			Lobby.mock, pencil passed, frame 7, lamp 60: Lobby 1
			  lamp: Lamp 2 watts=60
			  screen: Screen 3
			    frame: Frame 4 size=7
			    lamp: Lamp 2 again
			    writerBuilder(): Pencil 5
			"""#,
		)
	}

	/// A builder passed to a public mock reaches the place of the public mock it calls beneath two types, in both rounds of the loop.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_handsBuilderOn_whenCalledPublicMockHoldsPlaceItCannotFill(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockHandsOnPlaceOfCalledPublicMock,
			order: order,
			printed: #"""
			Station.mock: station track take ["left 5 nil", "right 5 nil"]
			Station.mock, tone passed: station track take ["left 5 Tone", "right 5 Tone"]
			Station.mock, tone passed, track T, note N: S T N ["left 5 Tone", "right 5 Tone"]
			"""#,
		)
	}

	/// A called public mock keeps its entry in `SafeDIOverrides` where a loop comes back to it, and the entry holds in the first round alone.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersOverrideOfCalledPublicMock_whenItStandsInLoopThroughTwoModules(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockBuildsPublicMockThatStandsInLoop,
			order: order,
			printed: #"""
			Desk.mock: Desk 1
			  mark: Mark 2 color=blue
			  noteBuilder(): Note 3 text=note
			    binder: Ring 4
			      clipBuilder(): Clip 5 size=1
			        pageBuilder(): Page 6 number=1
			          printer: Press 7 speed=1
			            noteBuilder(): Note 8 text=note
			              binder: Ring 9
			                clipBuilder(): Clip 10 size=1
			Desk.mock, mark red, note N: Desk 1
			  mark: Mark 2 color=red
			  noteBuilder(): Note 3 text=N
			    binder: Ring 4
			      clipBuilder(): Clip 5 size=1
			        pageBuilder(): Page 6 number=1
			          printer: Press 7 speed=1
			            noteBuilder(): Note 8 text=note
			              binder: Ring 9
			                clipBuilder(): Clip 10 size=1
			"""#,
		)
	}

	/// A closure that a public mock’s fill keeps is an escaping parameter of the mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsClosureToFill_whenOnlyFillOfCalledPublicMockReadsIt(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillReadsClosure,
			order: order,
			printed: #"""
			House.mock, refreshes: 1
			"""#,
		)
	}

	/// The same in a loop, under another name.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsClosureToFill_whenFillInLoopReadsItUnderAnotherName(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillReadsRenamedClosureInLoop,
			order: order,
			printed: #"""
			House.mock, taps: 2
			"""#,
		)
	}

	/// A mock takes a builder for each place of the public mocks it calls that nothing fills, a `@Sendable` one where a `@Sendable` builder calls it, and hands it to a closure in place of the call too.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsBuilderItTakesToCalledPublicMock_whenNothingFillsPlace(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockTakesBuilderOfCalledPublicMocksPlaces,
			order: order,
			printed: #"""
			Garden.mock: Garden 1 name=garden
			  shelf: Shelf 2 polish=nil width=1
			    label: Tag 3 text=a
			Garden.mock, polished: Garden 1 name=garden
			  shelf: Shelf 2 width=1
			    label: Tag 3 text=a
			    polish: Tag 4 text=p
			Home.mock: Home 1 name=home
			  garden: Garden 2 name=garden
			    shelf: Shelf 3 polish=nil width=1
			      label: Tag 4 text=a
			  rackBuilder(): Rack 5
			    polish: Tag 6 text=s
			Home.mock, custom: Home 1 name=home
			  garden: Garden 2 name=garden
			    shelf: Shelf 3 polish=nil width=9
			      label: Tag 4 text=a
			  rackBuilder(): Rack 5
			    polish: Tag 6 text=s2
			"""#,
		)
	}

	/// A value that one type needs is a required parameter of the mock, though a fill of a called public mock reads it only if it is available.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_requiresValue_whenFillReadsOnlyIfAvailableWhatAnotherTypeRequires(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillReadsOnlyIfAvailableWhatAnotherTypeRequires,
			order: order,
			printed: #"""
			Home.mock, ink red: Home 1
			  card: Card 2
			    ink: Ink 3 color=red
			  shelf: Shelf 4
			    label: Tag 5 text=tag
			      ink: Ink 6 color=red
			"""#,
		)
	}

	/// A value that a fill of a called public mock requires under another name is a required parameter of the mock, though every other type receives it only if it is available.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_requiresValue_whenOnlyFillRequiresItUnderAnotherName(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillRequiresUnderAnotherNameWhatOthersReadOnlyIfAvailable,
			order: order,
			printed: #"""
			Home.mock, no ink: Home 1 ink=nil
			  card: Card 2 ink=nil
			  shelf: Shelf 3
			    label: Tag 4 color=nil text=tag
			Home.mock, ink red: Home 1
			  card: Card 2
			    ink: Ink 3 color=red
			  ink: Ink 4 color=red
			  shelf: Shelf 5
			    label: Tag 6 text=tag
			      color: Ink 7 color=red
			"""#,
		)
	}

	/// A fill of a called public mock gets the value passed for the form it reads, though a type beside it requires another form of the label.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_offersFormFillReads_whenTypeBesideItRequiresAnotherForm(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillReadsOnlyIfAvailableBesideOneThatRequiresAnotherForm,
			order: order,
			printed: #"""
			Home.mock, ink red: Home 1 ink=nil
			  card: Card 2
			    ink: Ink 3 color=red
			  shelf: Shelf 4
			    label: Tag 5 ink=nil text=tag
			Home.mock, ink red and gloss: Home 1 ink=nil
			  card: Card 2
			    ink: Ink 3 color=red
			  shelf: Shelf 4
			    label: Tag 5 text=tag
			      ink: Gloss 6 shine=high
			"""#,
		)
	}

	/// The override of a called public mock takes a closure that captures what is not `Sendable`, though an actor takes what the mock builds.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOverrideThatIsNotSendable_whenActorTakesWhatCalledPublicMockBuilds(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .actorTakesWhatPublicMockBuilds,
			order: order,
			printed: #"""
			Home.mock, shelf: Home 1
			  shelf: Shelf 2
			    label: Tag 3 text=shelf 1
			"""#,
		)
	}

	/// A builder passed to `mock()` builds the places of a public mock that is built inline, and of the types beneath it, and nothing else.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsPlacesOfPublicMockWithPassedBuilder_whenItBuildsPublicMockInlineBesideCall(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockBuildsPublicMockInlineBesideCall,
			order: order,
			printed: #"""
			Home.mock: Home 1
			  crate: Crate 2
			    label: Tag 3 text=tag
			    labelBuilder(): Tag 4 text=tag
			    lid: Lid 5
			      label: Tag 6 text=tag
			  lid: Lid 7
			    label: Tag 8 text=tag
			  shelf: Shelf 9
			    label: Tag 10 text=tag
			    labelBuilder(): Tag 11 text=tag
			Home.mock, builder: Home 1
			  crate: Crate 2
			    label: Tag 3 text=passed
			    labelBuilder(): Tag 4 text=erased
			    lid: Lid 5
			      label: Tag 6 text=passed
			  lid: Lid 7
			    label: Tag 8 text=tag
			  shelf: Shelf 9
			    label: Tag 10 text=passed
			    labelBuilder(): Tag 11 text=erased
			Home.mock, builder and override: Home 1
			  crate: Crate 2
			    label: Tag 3 text=passed
			    labelBuilder(): Tag 4 text=erased
			    lid: Lid 5
			      label: Tag 6 text=passed
			  lid: Lid 7
			    label: Tag 8 text=tag
			  shelf: Shelf 9
			    label: Tag 10 text=passed
			    labelBuilder(): Tag 11 text=erased
			"""#,
		)
	}

	/// In a public mock, a passed builder builds the values of a public mock built inline as well as what its wrappers make,
	/// as in a mock that isn’t public. 2.4.6 built a value there itself where the value’s type has a configuration.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_buildsPlacesOfPublicMockWithPassedBuilder_whenItBuildsPublicMockInlineBesideCall(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockBuildsPublicMockInlineBesideCall,
			order: order,
			printed: #"""
			Yard.mock: Yard 1
			  crate: Crate 2
			    ink: Ink 3
			    label: Tag 4 text=tag
			      ink: Ink 3 again
			    labelBuilder(): Tag 5 text=tag
			      ink: Ink 3 again
			    lid: Lid 6
			      label: Tag 7 text=tag
			        ink: Ink 3 again
			  lid: Lid 8
			    label: Tag 9 ink=nil text=tag
			  shelf: Shelf 10
			    label: Tag 11 ink=nil text=tag
			    labelBuilder(): Tag 12 ink=nil text=tag
			Yard.mock, builder: Yard 1
			  crate: Crate 2
			    ink: Ink 3
			    label: Tag 4 ink=nil text=passed
			    labelBuilder(): Tag 5 ink=nil text=erased
			    lid: Lid 6
			      label: Tag 7 ink=nil text=passed
			  lid: Lid 8
			    label: Tag 9 ink=nil text=tag
			  shelf: Shelf 10
			    label: Tag 11 ink=nil text=passed
			    labelBuilder(): Tag 12 ink=nil text=erased
			Yard.mock, builder and override: Yard 1
			  crate: Crate 2
			    ink: Ink 3
			    label: Tag 4 ink=nil text=passed
			    labelBuilder(): Tag 5 ink=nil text=erased
			    lid: Lid 6
			      label: Tag 7 ink=nil text=passed
			  lid: Lid 8
			    label: Tag 9 ink=nil text=tag
			  shelf: Shelf 10
			    label: Tag 11 ink=nil text=passed
			    labelBuilder(): Tag 12 ink=nil text=erased
			"""#,
		)
	}

	/// The function that builds a value labeled `isBeneathPublicMock` is named apart from the parameter that tells a function
	/// whether a public mock stands above what it builds.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_buildsValue_whenItsLabelIsSpelledLikeTheParameterOfItsFunctions(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockBuildsPublicMockInlineBesideCall.relabeling("label", as: "isBeneathPublicMock"),
			order: order,
			printed: #"""
			Yard.mock: Yard 1
			  crate: Crate 2
			    ink: Ink 3
			    isBeneathPublicMock: Tag 4 text=tag
			      ink: Ink 3 again
			    labelBuilder(): Tag 5 text=tag
			      ink: Ink 3 again
			    lid: Lid 6
			      isBeneathPublicMock: Tag 7 text=tag
			        ink: Ink 3 again
			  lid: Lid 8
			    isBeneathPublicMock: Tag 9 ink=nil text=tag
			  shelf: Shelf 10
			    isBeneathPublicMock: Tag 11 ink=nil text=tag
			    labelBuilder(): Tag 12 ink=nil text=tag
			Yard.mock, builder: Yard 1
			  crate: Crate 2
			    ink: Ink 3
			    isBeneathPublicMock: Tag 4 ink=nil text=passed
			    labelBuilder(): Tag 5 ink=nil text=erased
			    lid: Lid 6
			      isBeneathPublicMock: Tag 7 ink=nil text=passed
			  lid: Lid 8
			    isBeneathPublicMock: Tag 9 ink=nil text=tag
			  shelf: Shelf 10
			    isBeneathPublicMock: Tag 11 ink=nil text=passed
			    labelBuilder(): Tag 12 ink=nil text=erased
			Yard.mock, builder and override: Yard 1
			  crate: Crate 2
			    ink: Ink 3
			    isBeneathPublicMock: Tag 4 ink=nil text=passed
			    labelBuilder(): Tag 5 ink=nil text=erased
			    lid: Lid 6
			      isBeneathPublicMock: Tag 7 ink=nil text=passed
			  lid: Lid 8
			    isBeneathPublicMock: Tag 9 ink=nil text=tag
			  shelf: Shelf 10
			    isBeneathPublicMock: Tag 11 ink=nil text=passed
			    labelBuilder(): Tag 12 ink=nil text=erased
			"""#,
		)
	}

	/// A type that fills a place of a called public mock gets what nothing fulfills from the builders the mock takes.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsPlacesInsideFillWithItsBuilders_whenNothingFulfillsThem(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillInstantiatesWhatNothingFulfills,
			order: order,
			printed: #"""
			Home.mock: Home 1
			  shelf: Shelf 2
			    labelBuilder(): Tag 3 text=tag
			      ink: Ink 4
			        glossBuilder(): Wax 5 text=g
			        polish: Wax 6 text=w
			        shelfBuilder(): Shelf 7
			        wax(): Wax 8 text=w
			"""#,
		)
	}

	/// An override of a called public mock’s own builder counts there, and where a test sets none, the called mock gets the sibling’s builder with its owner’s override. 2.4.6 followed only one of the two, by the order of the properties, so the print is not 2.4.6’s where the two differ.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsSiblingBuilderToCalledPublicMockUnlessItsEntryIsSet_whenBothAreInLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .siblingBuilderReachesPublicMockInLoop,
			order: order,
			printed: #"""
			Cache.mock: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5 name=sorter
			    sorterBuilder(): Sorter 6 name=sorter
			      feedBuilder(): Feed 7
			  sorterBuilder(): Sorter 8 name=sorter
			    feedBuilder(): Feed 9
			      feedBuilder(): Feed 10
			      sorterBuilder(): Sorter 11 name=sorter
			Cache.mock, entry of Cache: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5 name=cache
			    sorterBuilder(): Sorter 6 name=cache
			      feedBuilder(): Feed 7
			  sorterBuilder(): Sorter 8 name=cache
			    feedBuilder(): Feed 9
			      feedBuilder(): Feed 10
			      sorterBuilder(): Sorter 11 name=cache
			Cache.mock, entry of Feed: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5 name=feed
			    sorterBuilder(): Sorter 6 name=feed
			      feedBuilder(): Feed 7
			  sorterBuilder(): Sorter 8 name=sorter
			    feedBuilder(): Feed 9
			      feedBuilder(): Feed 10
			      sorterBuilder(): Sorter 11 name=feed
			Cache.mock, both entries: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5 name=feed
			    sorterBuilder(): Sorter 6 name=feed
			      feedBuilder(): Feed 7
			  sorterBuilder(): Sorter 8 name=cache
			    feedBuilder(): Feed 9
			      feedBuilder(): Feed 10
			      sorterBuilder(): Sorter 11 name=feed
			"""#,
		)
	}

	/// As above, where the siblings are other modules’ public mocks too, so that one entry is the `SafeDIOverrides` of such a mock and
	/// one a closure in place of its call. A builder passed to `mock()` itself comes before the entry of its name.
	/// 2.4.6 handed on no entry of `Screen` there, and took the first of the two passed builders only in the second round.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsSiblingBuilderToCalledPublicMockUnlessItsEntryIsSet_whenSiblingsArePublicMocksOfAnotherModule(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .siblingsHandedToPublicMockHavePublicMocksOfTheirOwn,
			order: order,
			printed: #"""
			Screen.mock: draft label; draft label, draft label
			Screen.mock, entries of Feed: draft label; feed feed, feed feed
			Screen.mock, entries of Screen: screen screen; screen screen, screen screen
			Feed.mock, entries: feed feed, feed feed
			Feed.mock, passed, entries: passed passed, passed passed
			"""#,
		)
	}

	/// The two loops hold the same types, and no call of one closes on the other: the walk of the inner loop once ran on where a
	/// type of the outer one stopped it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_handsPassedBuilderToEveryLoop_whenFillOfAnotherMockBuildsLoopAgain(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillOfCalledPublicMockBuildsLoopOfPublicMockAgain,
			order: order,
			printed: #"""
			start: passed passed
			fill: passed passed
			menu in fill: passed
			"""#,
		)
	}

	/// A builder that a test passes to a public mock comes before the entry it also sets, in every round of the loop, although an entry comes before the builder that another mock passes.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_readsPassedBuilderBeforeItsEntry_whenTestSetsBoth(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockIsPassedBuildersItHasEntriesOf,
			order: order,
			printed: #"""
			Feed.mock: draft sorter, draft sorter
			Feed.mock, passed: passed passed, passed passed
			Feed.mock, entries: entry entry, entry entry
			Feed.mock, sorter passed, entries: entry passed, entry passed
			Feed.mock, passed, entries: passed passed, passed passed
			"""#,
		)
	}

	/// A builder that a test passes to a public mock reaches every reader in its loop, where the mocked type is what it builds, and comes before the entries for it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_handsPassedBuilderToEveryReader_whenItBuildsTheMockedTypeErased(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockIsPassedErasedBuilderOfItsOwnType,
			order: order,
			printed: #"""
			Parser.mock: store(parser store store), store(parser store store), store(parser store store), store(parser store store), store(parser store store), store(parser store store)
			Parser.mock, passed: store(passed), store(passed), store(passed), store(passed), store(passed), store(passed)
			Parser.mock, entries: c(own a b), d(own a b), c(own a b), c(own a b), d(own a b), d(own a b)
			Parser.mock, passed, entries: c(passed), d(passed), c(passed), c(passed), d(passed), d(passed)
			"""#,
		)
	}

	/// A builder that a test passes to a public mock stops where a type beneath declares its label again.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_stopsPassedBuilderAtTypeThatDeclaresItAgain_whenTypeStandsBeneathAnotherOfItsBuilders(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockIsPassedBuilderDeclaredAgainBeneathSibling,
			order: order,
			printed: #"""
			Index.mock: index, index(index), index(index)
			Index.mock, passed: passed, index(index), index(index)
			Index.mock, entries: own, beneath(beneath), beneath(beneath)
			Index.mock, passed, entries: passed, beneath(beneath), beneath(beneath)
			"""#,
		)
	}

	/// A type that fills a place of a called public mock is built with its hand-written mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsFillWithHandWrittenMock_whenTypeOfFillHasOne(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillHasHandWrittenMock,
			order: order,
			printed: #"""
			Town.mock: Town 1
			  screen: Screen 2
			    port: Harbor 3 hint=custom
			      pier: Pier 4 length=3
			    widget: Widget 5
			      port: Harbor 6 hint=custom
			        pier: Pier 7 length=3
			"""#,
		)
	}

	/// The entry that stands in for a called public mock stays in a public mock that takes a builder for a place of its own.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_offersClosureInPlaceOfCall_whenItAlsoTakesBuilderOfPlace(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockWithPlaceCallsMockItFills,
			order: order,
			printed: #"""
			Tag.mock: Tag 1
			  badgeBuilder(): Badge 2
			    gemBuilder(): Wax 3 text=wax
			  crateBuilder(): Crate 4 width=1
			    tag(): Tag 5
			      badgeBuilder(): Badge 6
			      crateBuilder(): Crate 7 width=1
			Tag.mock, custom crate: Tag 1
			  badgeBuilder(): Badge 2
			    gemBuilder(): Wax 3 text=wax
			  crateBuilder(): Crate 4 width=1
			    tag(): Note 5 text=custom
			"""#,
		)
	}

	/// What a type inside a fill calls gets the builder the mock takes for a place nothing fulfills, in a mock and in a public mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsItsBuilderToCallInsideFill_whenNothingFulfillsPlaceOfCall(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .callInsideFillPassesPlaceUp,
			order: order,
			printed: #"""
			Home.mock: Home 1
			  shelf: Shelf 2 width=1
			    label: Tag 3 text=tag
			      crate: Crate 4
			        gem: Wax 5 text=wax
			        lid: Lid 6 color=black
			Yard.mock: Yard 1
			  shelfBuilder(): Shelf 2 width=1
			    label: Tag 3 text=tag
			      crate: Crate 4
			        gem: Wax 5 text=wax
			        lid: Lid 6 color=black
			"""#,
		)
	}

	/// In a loop through a called public mock, each way round builds an open place with the builder the mock takes for it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_buildsOpenPlaceOnEachWayRoundLoop_whenItIsBuiltOnlyIfAvailable(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .loopThroughCalledMockHoldsOpenPlace,
			order: order,
			printed: #"""
			Home.mock: Home 1
			  tag: Tag 2
			    badge: Badge 3 gem=nil size=1
			    shelfBuilder(): Shelf 4
			      badge: Badge 5 gem=nil size=1
			      labelBuilder(): Tag 6
			        badge: Badge 7 gem=nil size=1
			        shelfBuilder(): Shelf 8
			          badge: Badge 9 gem=nil size=1
			          labelBuilder(): Tag 10
			            badge: Badge 11 gem=nil size=1
			Home.mock, gem: Home 1
			  tag: Tag 2
			    badge: Badge 3 size=1
			      gem: Wax 4 text=wax
			    shelfBuilder(): Shelf 5
			      badge: Badge 6 size=1
			        gem: Wax 7 text=wax
			      labelBuilder(): Tag 8
			        badge: Badge 9 size=1
			          gem: Wax 10 text=wax
			        shelfBuilder(): Shelf 11
			          badge: Badge 12 size=1
			            gem: Wax 13 text=wax
			          labelBuilder(): Tag 14
			            badge: Badge 15 size=1
			              gem: Wax 16 text=wax
			"""#,
		)
	}

	/// A loop that a lazy value closes hands what the mock takes for an open place to each way round, as one that a builder
	/// closes does.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_buildsOpenPlaceOnEachWayRoundLoop_whenLazyValueClosesLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .lazyLoopThroughCalledMockHoldsOpenPlace,
			order: order,
			printed: #"""
			Home.mock: Home 1
			  tag: Tag 2
			    lid(): Lid 3 gem=nil
			      shelfBuilder(): Shelf 4
			        labelBuilder(): Tag 5
			          lid(): Lid 6 gem=nil
			Home.mock, gem: Home 1
			  tag: Tag 2
			    lid(): Lid 3
			      gem: Wax 4 text=wax
			      shelfBuilder(): Shelf 5
			        labelBuilder(): Tag 6
			          lid(): Lid 7
			            gem: Wax 8 text=wax
			"""#,
		)
	}

	/// A call inside a fill takes the `Sendable` builder a test passes, also where it is not made in a `@Sendable` function.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsSendableBuilderToEveryCallInsideFill_whenItTakesPlainOneToo(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillCallsPublicMockPlainlyAndSendably,
			order: order,
			printed: #"""
			Shelf.mock: Shelf 1
			  crate: Crate 2 width=1
			    tag(): Tag 3
			      crateBuilder(): Crate 4 width=1
			        tag(): Tag 5
			      remoteCrateBuilder(): Crate 6 width=1
			        tag(): Tag 7
			Shelf.mock, plain tag: Shelf 1
			  crate: Crate 2 width=1
			    tag(): Note 3 text=plain
			Shelf.mock, sendable tag: Shelf 1
			  crate: Crate 2 width=1
			    tag(): Tag 3
			      crateBuilder(): Crate 4 width=1
			        tag(): Note 5 text=sendable
			      remoteCrateBuilder(): Crate 6 width=1
			        tag(): Note 7 text=sendable
			Shelf.mock, both tags: Shelf 1
			  crate: Crate 2 width=1
			    tag(): Note 3 text=plain
			"""#,
		)
	}

	/// A call that a type of a loop makes takes the `Sendable` builder a test passes in every round, also where no `@Sendable`
	/// function started the round, and the plain one first where a test passes both. 2.4.6 read one of the two there, by the
	/// way the round came: the lamp beneath `entryHallBuilder` ignored the plain one, and the lamp of `entryRoom` the other.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEitherBuilderToEveryCallInLoop_whenOnlyOneWayAroundIsSendable(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .loopWithSendableWayCallsPublicMock,
			order: order,
			printed: #"""
			House.mock: House 1
			  entryHallBuilder(): Hall 2
			    roomBuilder(): Room 3
			      hallBuilder(): Hall 4
			      lampBuilder(): Lamp 5
			        shade: Shade 6
			  entryRoom: Room 7
			    hallBuilder(): Hall 8
			      roomBuilder(): Room 9
			        hallBuilder(): Hall 10
			        lampBuilder(): Lamp 11
			          shade: Shade 12
			    lampBuilder(): Lamp 13
			      shade: Shade 14
			        againRoomBuilder(): Room 15
			          hallBuilder(): Hall 16
			          lampBuilder(): Lamp 17
			            shade: Shade 18
			House.mock, plain shade: House 1
			  entryHallBuilder(): Hall 2
			    roomBuilder(): Room 3
			      hallBuilder(): Hall 4
			      lampBuilder(): Lamp 5
			        shade: Note 6 text=plain
			  entryRoom: Room 7
			    hallBuilder(): Hall 8
			      roomBuilder(): Room 9
			        hallBuilder(): Hall 10
			        lampBuilder(): Lamp 11
			          shade: Shade 12
			    lampBuilder(): Lamp 13
			      shade: Note 14 text=plain
			House.mock, sendable shade: House 1
			  entryHallBuilder(): Hall 2
			    roomBuilder(): Room 3
			      hallBuilder(): Hall 4
			      lampBuilder(): Lamp 5
			        shade: Note 6 text=sendable
			  entryRoom: Room 7
			    hallBuilder(): Hall 8
			      roomBuilder(): Room 9
			        hallBuilder(): Hall 10
			        lampBuilder(): Lamp 11
			          shade: Note 12 text=sendable
			    lampBuilder(): Lamp 13
			      shade: Note 14 text=sendable
			House.mock, both shades: House 1
			  entryHallBuilder(): Hall 2
			    roomBuilder(): Room 3
			      hallBuilder(): Hall 4
			      lampBuilder(): Lamp 5
			        shade: Note 6 text=plain
			  entryRoom: Room 7
			    hallBuilder(): Hall 8
			      roomBuilder(): Room 9
			        hallBuilder(): Hall 10
			        lampBuilder(): Lamp 11
			          shade: Note 12 text=sendable
			    lampBuilder(): Lamp 13
			      shade: Note 14 text=plain
			House.mock, sendable shade and an entry for the lamp: House 1
			  entryHallBuilder(): Hall 2
			    roomBuilder(): Room 3
			      hallBuilder(): Hall 4
			      lampBuilder(): Lamp 5
			        shade: Note 6 text=sendable
			  entryRoom: Room 7
			    hallBuilder(): Hall 8
			      roomBuilder(): Room 9
			        hallBuilder(): Hall 10
			        lampBuilder(): Lamp 11
			          shade: Note 12 text=sendable
			    lampBuilder(): Lamp 13
			      shade: Note 14 text=sendable
			"""#,
		)
	}

	/// A type beside a loop that only the loop's types build is written once too, for rounds of either kind, so its call takes
	/// the builder a test passes in every round. 2.4.6 read one of the two there, by the way the round came: the lamp beneath
	/// `entryHallBuilder` ignored the plain one, and the lamp of `entryRoom` the other.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEitherBuilderToCallBeneathLoop_whenOnlyOneWayAroundIsSendable(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .typeBeneathLoopWithSendableWayCallsPublicMock,
			order: order,
			printed: #"""
			House.mock, plain shade: House 1
			  entryHallBuilder(): Hall 2
			    roomBuilder(): Room 3
			      bracket: Bracket 4
			        lampBuilder(): Lamp 5
			          shade: Note 6 text=plain
			      hallBuilder(): Hall 7
			  entryRoom: Room 8
			    bracket: Bracket 9
			      lampBuilder(): Lamp 10
			        shade: Note 11 text=plain
			    hallBuilder(): Hall 12
			      roomBuilder(): Room 13
			        bracket: Bracket 14
			          lampBuilder(): Lamp 15
			            shade: Shade 16
			        hallBuilder(): Hall 17
			House.mock, sendable shade: House 1
			  entryHallBuilder(): Hall 2
			    roomBuilder(): Room 3
			      bracket: Bracket 4
			        lampBuilder(): Lamp 5
			          shade: Note 6 text=sendable
			      hallBuilder(): Hall 7
			  entryRoom: Room 8
			    bracket: Bracket 9
			      lampBuilder(): Lamp 10
			        shade: Note 11 text=sendable
			    hallBuilder(): Hall 12
			      roomBuilder(): Room 13
			        bracket: Bracket 14
			          lampBuilder(): Lamp 15
			            shade: Note 16 text=sendable
			        hallBuilder(): Hall 17
			"""#,
		)
	}

	/// The same where only a fill closes the loop. 2.4.6 ignored the plain builder for the lamp beneath the bracket.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEitherBuilderToCallBeneathLoopThroughFill_whenLoopIsSendable(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .typeBeneathFillsLoopWithSendableWayCallsPublicMock,
			order: order,
			printed: #"""
			House.mock, plain shade: House 1
			  lamp: Lamp 2
			    shade: Note 3 text=plain
			  wall: Wall 4
			    paint: Coat 5
			      bracket: Bracket 6
			        lampBuilder(): Lamp 7
			          shade: Note 8 text=plain
			      wallBuilder(): Wall 9
			        paint: Coat 10
			          bracket: Bracket 11
			            lampBuilder(): Lamp 12
			              shade: Shade 13
			          wallBuilder(): Wall 14
			            paint: Coat 15
			              bracket: Bracket 16
			                lampBuilder(): Lamp 17
			                  shade: Shade 18
			              wallBuilder(): Wall 19
			                paint: Coat 20
			                  bracket: Bracket 21
			House.mock, sendable shade: House 1
			  lamp: Lamp 2
			    shade: Shade 3
			  wall: Wall 4
			    paint: Coat 5
			      bracket: Bracket 6
			        lampBuilder(): Lamp 7
			          shade: Note 8 text=sendable
			      wallBuilder(): Wall 9
			        paint: Coat 10
			          bracket: Bracket 11
			            lampBuilder(): Lamp 12
			              shade: Note 13 text=sendable
			          wallBuilder(): Wall 14
			            paint: Coat 15
			              bracket: Bracket 16
			                lampBuilder(): Lamp 17
			                  shade: Note 18 text=sendable
			              wallBuilder(): Wall 19
			                paint: Coat 20
			                  bracket: Bracket 21
			"""#,
		)
	}

	/// A fill that only plain rounds reach takes the plain builder alone, as in 2.4.6: a test that passes the `Sendable` one
	/// replaces the lamp's shade beneath `remoteLampBuilder` and keeps the real shades beneath `lamp`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsSendableBuilderToNoCallInsideFill_whenOnlyPlainCallsReachIt(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillOfPlainCallCallsPublicMockBesideSendableOne,
			order: order,
			printed: #"""
			House.mock, plain shade: House 1
			  lamp: Lamp 2
			    shade: Note 3 text=plain
			  remoteLampBuilder(): Lamp 4
			    shade: Shade 5
			      spareLampBuilder(): Lamp 6
			        shade: Shade 7
			          spareLampBuilder(): Lamp 8
			            shade: Shade 9
			House.mock, sendable shade: House 1
			  lamp: Lamp 2
			    shade: Shade 3
			      spareLampBuilder(): Lamp 4
			        shade: Shade 5
			          spareLampBuilder(): Lamp 6
			            shade: Shade 7
			              spareLampBuilder(): Lamp 8
			                shade: Shade 9
			  remoteLampBuilder(): Lamp 10
			    shade: Note 11 text=sendable
			"""#,
		)
	}

	/// The same where one call of a public mock holds both the plain place and the `Sendable` one: each fill has a function of
	/// its own, as in 2.4.6.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachFillTheBuilderOfItsOwnPlace_whenOneCallHoldsPlainAndSendablePlace(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillsOfOneCallCallPublicMockPlainlyAndSendably,
			order: order,
			printed: #"""
			House.mock, plain shade: House 1
			  wall: Wall 2
			    paint: Coat 3
			      lamp: Lamp 4
			        shade: Note 5 text=plain
			    sparePaintBuilder(): Coat 6
			      lamp: Lamp 7
			        shade: Shade 8
			House.mock, sendable shade: House 1
			  wall: Wall 2
			    paint: Coat 3
			      lamp: Lamp 4
			        shade: Shade 5
			    sparePaintBuilder(): Coat 6
			      lamp: Lamp 7
			        shade: Note 8 text=sendable
			"""#,
		)
	}

	/// A place is its declaring type’s: two types beneath one public mock hold a place of one label and type, and the call
	/// inside the plain place’s fill takes no `Sendable` builder, as in 2.4.6.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsSendableBuilderToNoCallInsidePlainPlacesFill_whenAnotherTypeHoldsSendablePlaceOfItsLabel(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillsOfTwoTypesPlacesOfOneLabelCallPublicMock,
			order: order,
			printed: #"""
			House.mock, plain shade: House 1
			  wall: Wall 2
			    frame: Frame 3
			      paint: Coat 4
			        lamp: Lamp 5
			          shade: Note 6 text=plain
			    globeBuilder(): Globe 7
			      paint: Coat 8
			        lamp: Lamp 9
			          shade: Shade 10
			House.mock, sendable shade: House 1
			  wall: Wall 2
			    frame: Frame 3
			      paint: Coat 4
			        lamp: Lamp 5
			          shade: Shade 6
			    globeBuilder(): Globe 7
			      paint: Coat 8
			        lamp: Lamp 9
			          shade: Note 10 text=sendable
			"""#,
		)
	}

	/// The same where the two types have one name and stand beneath public mocks of two modules.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsSendableBuilderToNoCallInsidePlainPlacesFill_whenAnotherMockHoldsSendablePlaceOfTypeOfItsName(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillsOfPlacesOfTwoMocksCallPublicMock,
			order: order,
			printed: #"""
			House.mock, plain shade: House 1
			  wall: Wall 2
			    frame: Frame 3
			      paint: Coat 4
			        lamp: Lamp 5
			          shade: Note 6 text=plain
			    stand: Stand 7
			      frameBuilder(): Frame 8
			        paint: Coat 9
			          lamp: Lamp 10
			            shade: Shade 11
			House.mock, sendable shade: House 1
			  wall: Wall 2
			    frame: Frame 3
			      paint: Coat 4
			        lamp: Lamp 5
			          shade: Shade 6
			    stand: Stand 7
			      frameBuilder(): Frame 8
			        paint: Coat 9
			          lamp: Lamp 10
			            shade: Note 11 text=sendable
			"""#,
		)
	}

	/// The same where the two public mocks build one type.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsSendableBuilderToNoCallInsidePlainPlacesFill_whenAnotherMockBuildsItsTypeInSendableFunction(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillsOfOnePlaceOfTwoMocksCallPublicMock,
			order: order,
			printed: #"""
			House.mock, plain shade: House 1
			  wall: Wall 2
			    frame: Frame 3
			      paint: Coat 4
			        lamp: Lamp 5
			          shade: Note 6 text=plain
			    stand: Stand 7
			      frameBuilder(): Frame 8
			        paint: Coat 9
			          lamp: Lamp 10
			            shade: Shade 11
			House.mock, sendable shade: House 1
			  wall: Wall 2
			    frame: Frame 3
			      paint: Coat 4
			        lamp: Lamp 5
			          shade: Shade 6
			    stand: Stand 7
			      frameBuilder(): Frame 8
			        paint: Coat 9
			          lamp: Lamp 10
			            shade: Note 11 text=sendable
			"""#,
		)
	}

	/// Where the called mock’s own loop builds the place in a `@Sendable` function too, the call inside the place’s plain fill
	/// takes the `Sendable` builder a test passes, as in 2.4.6: the lamp beneath `spareLampBuilder` holds the test’s shade.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsSendableBuilderToCallInsideFill_whenCalledMockBuildsPlaceInSendableLoopToo(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillCallsPublicMockWithSendableLoopOfItsOwn,
			order: order,
			printed: #"""
			House.mock, plain shade: House 1
			  lamp: Lamp 2
			    nightLampBuilder(): Lamp 3
			      nightLampBuilder(): Lamp 4
			        shade: Shade 5
			      shade: Shade 6
			        spareLampBuilder(): Lamp 7
			          shade: Shade 8
			    shade: Note 9 text=plain
			House.mock, sendable shade: House 1
			  lamp: Lamp 2
			    nightLampBuilder(): Lamp 3
			      nightLampBuilder(): Lamp 4
			        shade: Note 5 text=sendable
			      shade: Note 6 text=sendable
			    shade: Shade 7
			      spareLampBuilder(): Lamp 8
			        nightLampBuilder(): Lamp 9
			          shade: Note 10 text=sendable
			        shade: Note 11 text=sendable
			"""#,
		)
	}

	/// The only `Sendable` way round a loop of fills is a builder that the called mock holds, not the calling module. A call of
	/// that loop takes the `Sendable` builder a test passes, as in 2.4.6. There it takes it one round later: ours builds one
	/// place more from the test’s shade, since one function writes the call for every round.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsSendableBuilderToCallInLoopOfFills_whenOnlyCalledMocksOwnBuilderIsSendable(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillsLoopThroughSendableBuilderOfCalledMock,
			order: order,
			printed: #"""
			House.mock, plain shade: House 1
			  bulb: Bulb 2
			    tint: Note 3 text=plain
			House.mock, sendable shade: House 1
			  bulb: Bulb 2
			    tint: Shade 3
			      spareLampBuilder(): Lamp 4
			        bulbBuilder(): Bulb 5
			          tint: Note 6 text=sendable
			        shade: Note 7 text=sendable
			"""#,
		)
	}

	/// In a loop that a `SendableInstantiator` is part of, a test’s `Sendable` builder also builds the shade of the first round,
	/// outside every `@Sendable` function, where 2.4.6 built the real one. A test that passes the plain builder too gets that one
	/// there, and the plain builder alone never reaches a `@Sendable` function, both as in 2.4.6.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsFirstRoundWithSendableBuilder_unlessPlainOneIsPassedToo_whenPageOpensItselfThroughSendableBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .pageOpensItselfThroughSendableBuilder,
			order: order,
			printed: #"""
			House.mock, sendable shade: House 1
			  page: Page 2
			    lamp: Lamp 3
			      shade: Note 4 text=sendable
			    nextPageBuilder(): Page 5
			      lamp: Lamp 6
			        shade: Note 7 text=sendable
			      nextPageBuilder(): Page 8
			        lamp: Lamp 9
			          shade: Note 10 text=sendable
			House.mock, plain shade: House 1
			  page: Page 2
			    lamp: Lamp 3
			      shade: Note 4 text=plain
			    nextPageBuilder(): Page 5
			      lamp: Lamp 6
			        shade: Shade 7
			      nextPageBuilder(): Page 8
			        lamp: Lamp 9
			          shade: Shade 10
			House.mock, both: House 1
			  page: Page 2
			    lamp: Lamp 3
			      shade: Note 4 text=plain
			    nextPageBuilder(): Page 5
			      lamp: Lamp 6
			        shade: Note 7 text=sendable
			      nextPageBuilder(): Page 8
			        lamp: Lamp 9
			          shade: Note 10 text=sendable
			"""#,
		)
	}

	/// The entry of a called public mock’s own builder also counts there where the called type receives its own builder only if available. 2.4.6 followed only one of the two entries there too, by the order of the properties.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsEntryOfCalledPublicMock_whenItsTypeReceivesItselfOnlyIfAvailable(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .siblingBuilderReachesPublicMockThatReceivesItselfIfAvailable,
			order: order,
			printed: #"""
			Cache.mock: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5 name=sorter
			    sorterBuilder(): Sorter 6 name=sorter
			      innerFeedBuilder(): Feed 7
			  sorterBuilder(): Sorter 8 name=sorter
			    innerFeedBuilder(): Feed 9
			      feedBuilder(): Feed 10
			      sorterBuilder(): Sorter 11 name=sorter
			Cache.mock, entry of Cache: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5 name=cache
			    sorterBuilder(): Sorter 6 name=cache
			      innerFeedBuilder(): Feed 7
			  sorterBuilder(): Sorter 8 name=cache
			    innerFeedBuilder(): Feed 9
			      feedBuilder(): Feed 10
			      sorterBuilder(): Sorter 11 name=cache
			Cache.mock, entry of Feed: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5 name=feed
			    sorterBuilder(): Sorter 6 name=feed
			      innerFeedBuilder(): Feed 7
			  sorterBuilder(): Sorter 8 name=sorter
			    innerFeedBuilder(): Feed 9
			      feedBuilder(): Feed 10
			      sorterBuilder(): Sorter 11 name=sorter
			Cache.mock, both entries: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5 name=feed
			    sorterBuilder(): Sorter 6 name=feed
			      innerFeedBuilder(): Feed 7
			  sorterBuilder(): Sorter 8 name=cache
			    innerFeedBuilder(): Feed 9
			      feedBuilder(): Feed 10
			      sorterBuilder(): Sorter 11 name=cache
			"""#,
		)
	}

	/// The builder a mock takes for a place of a called public mock also builds that place beneath a sibling’s builder that the called mock is handed. 2.4.6 let the called mock build its own sibling, or handed it this one without the builder, by the order of the properties.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsPlaceBeneathBuilderHandedToPublicMockWithItsOwnBuilder_whenBothAreInLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .siblingHandedToPublicMockHoldsPlace,
			order: order,
			printed: #"""
			Cache.mock: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5
			    sorterBuilder(): Sorter 6
			      feedBuilder(): Feed 7
			      tag(): Tag 8 name=tag
			  sorterBuilder(): Sorter 9
			    feedBuilder(): Feed 10
			      feedBuilder(): Feed 11
			      sorterBuilder(): Sorter 12
			    tag(): Tag 13 name=tag
			Cache.mock, tag: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5
			    sorterBuilder(): Sorter 6
			      feedBuilder(): Feed 7
			      tag(): Note 8 text=note
			  sorterBuilder(): Sorter 9
			    feedBuilder(): Feed 10
			      feedBuilder(): Feed 11
			      sorterBuilder(): Sorter 12
			    tag(): Note 13 text=note
			Cache.mock, entry: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5
			    sorterBuilder(): Sorter 6
			      feedBuilder(): Feed 7
			      tag(): Tag 8 name=entry
			  sorterBuilder(): Sorter 9
			    feedBuilder(): Feed 10
			      feedBuilder(): Feed 11
			      sorterBuilder(): Sorter 12
			    tag(): Tag 13 name=entry
			"""#,
		)
	}

	/// A public mock built inline inside a fill gets the builder the mock takes for a value it holds, in a public mock as in an ordinary one.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsItsBuilderToPublicMockBuiltInlineInsideFill_whenThatHoldsValueOfPlace(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillBuildsPublicMockInline,
			order: order,
			printed: #"""
			Yard.mock: Yard 1
			  shelf: Shelf 2
			    badge: Pin 3
			      crate: Crate 4
			        ink: Ink 5
			        label: Tag 6
			          ink: Ink 5 again
			    label: Tag 7 ink=nil
			Yard.mock, label: Yard 1
			  shelf: Shelf 2
			    badge: Pin 3
			      crate: Crate 4
			        ink: Ink 5
			        label: Note 6 text=note
			    label: Note 7 text=note
			Lane.mock, label: Lane 1
			  shelf: Shelf 2
			    badge: Pin 3
			      crate: Crate 4
			        ink: Ink 5
			        label: Note 6 text=note
			    label: Note 7 text=note
			"""#,
		)
	}

	/// A public mock does the same for a place that holds the value itself, which it otherwise hands no builder. 2.4.6 gave the value of its own sibling builder no builder, and followed the order of the properties for the rest.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_buildsValueOfPlaceBeneathBuilderHandedToPublicMockWithItsOwnBuilder_whenBothAreInLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .siblingHandedToPublicMockHoldsValueOfPlace,
			order: order,
			printed: #"""
			Cache.mock: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5
			        tag: Tag 6 name=tag
			    sorterBuilder(): Sorter 7
			      feedBuilder(): Feed 8
			      tag: Tag 9 name=tag
			  sorterBuilder(): Sorter 10
			    feedBuilder(): Feed 11
			      feedBuilder(): Feed 12
			      sorterBuilder(): Sorter 13
			        tag: Tag 14 name=tag
			    tag: Tag 15 name=tag
			Cache.mock, tag: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5
			        tag: Note 6 text=note
			    sorterBuilder(): Sorter 7
			      feedBuilder(): Feed 8
			      tag: Note 9 text=note
			  sorterBuilder(): Sorter 10
			    feedBuilder(): Feed 11
			      feedBuilder(): Feed 12
			      sorterBuilder(): Sorter 13
			        tag: Note 14 text=note
			    tag: Note 15 text=note
			Cache.mock, entry: Cache 1
			  feedBuilder(): Feed 2
			    feedBuilder(): Feed 3
			      feedBuilder(): Feed 4
			      sorterBuilder(): Sorter 5
			        tag: Tag 6 name=entry
			    sorterBuilder(): Sorter 7
			      feedBuilder(): Feed 8
			      tag: Tag 9 name=entry
			  sorterBuilder(): Sorter 10
			    feedBuilder(): Feed 11
			      feedBuilder(): Feed 12
			      sorterBuilder(): Sorter 13
			        tag: Tag 14 name=entry
			    tag: Tag 15 name=entry
			"""#,
		)
	}

	/// A fill whose tree calls another public mock twice, once lazily, fills that mock’s places too, and both calls find the functions they name.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_fillsPlacesOfBothCallsInsideFill_whenFillLeadsBackToItself(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillHoldsTwoCallsThatItFills,
			order: order,
			printed: #"""
			Cache.mock: Cache 1
			  boardBuilder(): Board 2
			    boardAgainBuilder(): Board 3
			      boardAgainBuilder(): Board 4
			        lid: Lid 5
			          label: Tag 6
			      lid: Lid 7
			        label: Tag 8
			          caseBuilder(): Case 9
			            secondRack: Rack 10
			              hook: Hook 11
			                label: Tag 12
			    lid: Lid 13
			      label: Tag 14
			        caseBuilder(): Case 15
			          lazyRack(): Rack 16
			            hook: Hook 17
			              label: Tag 18
			          secondRack: Rack 19
			            hook: Hook 20
			              label: Tag 21
			                caseBuilder(): Case 22
			                  secondRack: Rack 23
			                    hook: Hook 24
			                      label: Tag 25
			Cache.mock, label: Cache 1
			  boardBuilder(): Board 2
			    boardAgainBuilder(): Board 3
			      boardAgainBuilder(): Board 4
			        lid: Lid 5
			          label: Note 6 text=note
			      lid: Lid 7
			        label: Note 8 text=note
			    lid: Lid 9
			      label: Note 10 text=note
			"""#,
		)
	}

	/// A fill beneath a `Sendable` builder captures no builder that isn’t `Sendable`, where the called mock builds the place beneath a plain builder too.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_handsSendableFillItsSendableBuilder_whenFillCallsPublicMockAgain(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillCallsPublicMockThatBuildsPlacePlainlyAndSendably,
			order: order,
			printed: #"""
			Cache.mock: Cache 1
			  homeBuilder(): Home 2
			    gridBuilder(): Grid 3
			      label: Tag 4
			        homeAgainBuilder(): Home 5
			    listBuilder(): List 6
			      label: Tag 7
			        homeAgainBuilder(): Home 8
			Cache.mock, plain label: Cache 1
			  homeBuilder(): Home 2
			    gridBuilder(): Grid 3
			      label: Note 4 text=note
			    listBuilder(): List 5
			      label: Tag 6
			        homeAgainBuilder(): Home 7
			Cache.mock, Sendable label: Cache 1
			  homeBuilder(): Home 2
			    gridBuilder(): Grid 3
			      label: Tag 4
			        homeAgainBuilder(): Home 5
			    listBuilder(): List 6
			      label: Note 7 text=note
			"""#,
		)
	}

	/// A call inside a fill omits a value whose type the calling module can’t name, and the value of its label that another type receives keeps the label as its name.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesOutOmittedValue_whenCallInsideFillOmitsItBesideAnotherOfItsLabel(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillHoldsCallThatOmitsValueBesideItsLabel,
			order: order,
			printed: #"""
			Home.mock: Home 1
			  shelf: Shelf 2
			    label: Tag 3
			      knob: Knob 4 name=knob volume=nil
			      player: Player 5 name=player volume=nil
			Home.mock, volume: Home 1
			  shelf: Shelf 2
			    label: Tag 3
			      knob: Knob 4 name=knob
			        volume: Double 5
			      player: Player 6 name=player volume=nil
			"""#,
		)
	}

	/// A call inside a fill omits a value whose type the calling module can’t name, and another type receives the calling
	/// module’s own type of that name under another label, so the mock still takes an override of it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToRename_whenCallInsideFillOmitsValueOfSameNameAndLabel(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillHoldsCallThatOmitsValueBesideRename,
			order: order,
			printed: #"""
			Home.mock: Home 1
			  shelf: Shelf 2
			    label: Tag 3
			      knob: Knob 4 loudness=nil name=knob
			      player: Player 5 name=player volume=nil
			Home.mock, volume: Home 1
			  shelf: Shelf 2
			    label: Tag 3
			      knob: Knob 4 name=knob
			        loudness: Volume 5
			          level: Double 6
			      player: Player 7 name=player volume=nil
			"""#,
		)
	}

	/// A public mock that publishes a place of a type in a loop, and fills the place of the public mock it calls in that loop,
	/// builds each type as often as the loop comes to it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_fillsPlaceOfEachCall_whenTypeOfItsLoopFillsPlaceAndMockPublishesPlaceOfItsOwn(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockPublishesPlaceOfTypeThatFillsPlaceOfCallInLoop,
			order: order,
			printed: #"""
			Monitor.mock: Monitor 1
			  router: Router 2
			    cacheBuilder(): Cache 3 name=cache
			      detecting: Beacon 4
			    engineBuilder(): Engine 5 name=engine
			      vendingBuilder(): Router 6
			    spareEngineBuilder(): Engine 7 name=engine
			      vendingBuilder(): Router 8
			"""#,
		)
	}

	/// A type of another module’s public mock receives `leaf` as a `LazilyInstantiated`, beside the place or above it, and no type
	/// declares the label. So no value is nearer to what fills the place, which reads `leaf` as a `Badge`, than the one a test
	/// sets.
	@Test(arguments: ["Header", "Panel"], MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToFill_whenTypeOfPublicMockOnlyReceivesItsLabelInAnotherForm(receiver: String, order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .typeOfPublicMockReceivesLabelFillReadsInAnotherForm(receiver: receiver),
			order: order,
			printed: #"""
			Home.mock: nil
			Home.mock, leaf set: SetBadge
			"""#,
		)
	}

	/// `Kiosk` reads `leaf` only to hand it to its open place, so that `Shelf`, which it builds, requires the label in another
	/// form hides nothing from the place, in the round that `mock()` builds and in those of the loop alike.
	@Test(arguments: ["Instantiator", "SendableInstantiator"], MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToFillInEveryRound_whenTypeBesidePlaceRequiresItsLabelInAnotherForm(builder: String, order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockInLoopHandsPlaceValueTypeBeneathRequiresInAnotherForm(builder: builder, kioskReadsLeaf: false),
			order: order,
			printed: Self.printOfPublicMockWithPlaceInLoop,
		)
	}

	/// `Kiosk` reads `leaf` itself too. `Shelf` hides the label from `Kiosk`’s own read, which gets `nil` in every round, and not
	/// from what fills its place.
	@Test(arguments: ["Instantiator", "SendableInstantiator"], MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToFillAndNotToMockedType_whenTypeBesidePlaceRequiresItsLabelInAnotherForm(builder: String, order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockInLoopHandsPlaceValueTypeBeneathRequiresInAnotherForm(builder: builder, kioskReadsLeaf: true),
			order: order,
			printed: Self.printOfPublicMockWithPlaceInLoop,
		)
	}

	/// `Panel`, a type of another module’s public mock, is forwarded `leaf` as a `LazilyInstantiated`, and what fills the place
	/// beneath it reads `leaf` as a `Leaf` only if available. `Panel` is nearer to the fill than the `Leaf` a test sets.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoOverrideToFill_whenLibraryTypeAboveIsForwardedItsLabelInAnotherForm(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .libraryTypeIsForwardedLabelFillReadsInAnotherForm,
			order: order,
			printed: #"""
			Home.mock: shelf nil, row nil, cell forwarded
			Home.mock, leaf set: shelf set, row nil, cell forwarded
			"""#,
		)
	}

	/// `Panel` is forwarded `leaf` as a `LazilyInstantiated`, and what fills its places and those of `Middle`, which it builds,
	/// reads `leaf` as a `Leaf` only if available. The running app is the measure here, not SafeDI 2.4.6's mock: an app of the
	/// same types gives `nil` at every place, in both property orders. 2.4.6's mock gave the forwarded value beneath
	/// `Middle` alone.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNothingToFill_whenLibraryTypeAboveItOrAboveItsBuilderIsForwardedItsLabelInAnotherForm(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .libraryTypeAndTypeItBuildsLeavePlacesOpenBeneathForwardedLabel,
			order: order,
			printed: #"""
			Home.mock: shelf nil
			  Panel: row nil
			  Panel, only if available: row nil
			  Middle: row nil
			  Middle, only if available: row nil
			  built Middle: row nil
			  built Middle, only if available: row nil
			Home.mock, leaf set: shelf set
			  Panel: row nil
			  Panel, only if available: row nil
			  Middle: row nil
			  Middle, only if available: row nil
			  built Middle: row nil
			  built Middle, only if available: row nil
			"""#,
		)
	}

	/// `Home` receives `brand` as a `String`, and what fills the place of the public mock it calls reads `brand` as a `Brand`
	/// only if available: the `Brand` a test sets arrives there, and `Cellar` hands on its own.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToFill_whenMockedTypeReceivesItsLabelInAnotherForm(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockedTypeReceivesLabelFillReadsInAnotherForm,
			order: order,
			printed: #"""
			Home.mock: Home 1 brand=home
			  cellar: Cellar 2
			    brand: Brand 3 name=own
			    shelf: Shelf 4
			      label: Tag 5
			        brand: Brand 3 again
			        ink: Ink 6
			          brand: Brand 3 again
			  shelf: Shelf 7
			    label: Tag 8 brand=nil
			      ink: Ink 9 brand=nil
			Home.mock, brand set: Home 1 brand=home
			  cellar: Cellar 2
			    brand: Brand 3 name=own
			    shelf: Shelf 4
			      label: Tag 5
			        brand: Brand 3 again
			        ink: Ink 6
			          brand: Brand 3 again
			  shelf: Shelf 7
			    label: Tag 8
			      brand: Brand 9 name=set
			      ink: Ink 10
			        brand: Brand 9 again
			"""#,
		)
	}

	/// `Zinc.mock` takes only a plain builder for the place of `ripple`: the first `Dune` reads it, and no later one reads
	/// the place.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_takesPlainBuilderAlone_whenFillOpensMockedTypeAgainAboveReaderOfPlace(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillOpensMockedTypeAgainAboveReaderOfPlace,
			order: order,
			printed: #"""
			Zinc.mock: Zinc 1
			  vesperBuilder(): Vesper 2
			    dune(): Dune 3 ripple=nil
			    vault: Vault 4
			      indigoBuilder(): Zinc 5
			        vesperBuilder(): Vesper 6
			          dune(): Dune 7 ripple=nil
			          vault: Vault 8
			            indigoBuilder(): Zinc 9
			              vesperBuilder(): Vesper 10
			                vault: Vault 11
			Zinc.mock, plain builder: Zinc 1
			  vesperBuilder(): Vesper 2
			    dune(): Dune 3
			      ripple: Named 4 name=plain
			    vault: Vault 5
			      indigoBuilder(): Zinc 6
			        vesperBuilder(): Vesper 7
			          dune(): Dune 8 ripple=nil
			          vault: Vault 9
			            indigoBuilder(): Zinc 10
			              vesperBuilder(): Vesper 11
			                vault: Vault 12
			"""#,
		)
	}

	/// The first `Dune` and the first `Drift` read the plain builder, and those of each later round the `@Sendable` one.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_handsPlainBuilderToFirstRoundAlone_whenLaterRoundOfMockedTypeReadsPlaceToo(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .laterRoundOfMockedTypeReadsPlaceToo,
			order: order,
			printed: #"""
			Zinc.mock, both builders: Zinc 1
			  drift: Drift 2
			    ripple: Named 3 name=plain
			  vesperBuilder(): Vesper 4
			    dune(): Dune 5
			      ripple: Named 6 name=plain
			    vault: Vault 7
			      indigoBuilder(): Zinc 8
			        drift: Drift 9
			          ripple: Named 10 name=sendable
			        vesperBuilder(): Vesper 11
			          dune(): Dune 12
			            ripple: Named 13 name=sendable
			          vault: Vault 14
			            indigoBuilder(): Zinc 15
			              drift: Drift 16
			                ripple: Named 17 name=sendable
			              vesperBuilder(): Vesper 18
			                vault: Vault 19
			"""#,
		)
	}

	/// `Top.mock` takes only a plain builder, which its `Drift` and the first `Dune` read.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_takesPlainBuilderAlone_whenMockedTypeOutsideLoopReadsPlaceBesideIt(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockedTypeOutsideLoopReadsPlaceBesideIt,
			order: order,
			printed: #"""
			Top.mock, plain builder: Top 1
			  drift: Drift 2
			    ripple: Named 3 name=plain
			  zinc: Zinc 4
			    vesperBuilder(): Vesper 5
			      dune(): Dune 6
			        ripple: Named 7 name=plain
			      vault: Vault 8
			        indigoBuilder(): Zinc 9
			          vesperBuilder(): Vesper 10
			            dune(): Dune 11 ripple=nil
			            vault: Vault 12
			              indigoBuilder(): Zinc 13
			                vesperBuilder(): Vesper 14
			                  vault: Vault 15
			"""#,
		)
	}

	/// `Home.mock` takes a plain builder and a `Sendable` one for the place of `engraving`: the first shelf reads the plain one,
	/// and the shelves a `Sendable` builder makes read the other.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_takesPlainBuilderToo_whenFillOpensTypeAboveCallAgainInSendableFunction(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillOpensTypeAboveCallAgainInSendableFunction,
			order: order,
			printed: #"""
			Home.mock: Home 1
			  colored: Ink 2
			  hall: Hall 3
			    roomBuilder(): AnyShown 4
			      value: Room 5
			        shelfBuilder(): Shelf 6 engraving=nil
			          stampBuilder(): Tag 7
			            colored: Ink 8
			            lamp: Lamp 9
			            roomBuilder(): Room 10
			              shelfBuilder(): Shelf 11 engraving=nil
			  ink: Ink 12
			Home.mock, plain builder: Home 1
			  colored: Ink 2
			  hall: Hall 3
			    roomBuilder(): AnyShown 4
			      value: Room 5
			        shelfBuilder(): Shelf 6
			          engraving: Named 7 name=plain
			          stampBuilder(): Tag 8
			            colored: Ink 9
			            lamp: Lamp 10
			            roomBuilder(): Room 11
			              shelfBuilder(): Shelf 12 engraving=nil
			  ink: Ink 13
			Home.mock, Sendable builder: Home 1
			  colored: Ink 2
			  hall: Hall 3
			    roomBuilder(): AnyShown 4
			      value: Room 5
			        shelfBuilder(): Shelf 6 engraving=nil
			          stampBuilder(): Tag 7
			            colored: Ink 8
			            lamp: Lamp 9
			            roomBuilder(): Room 10
			              shelfBuilder(): Shelf 11
			                engraving: Named 12 name=sendable
			  ink: Ink 13
			Home.mock, both: Home 1
			  colored: Ink 2
			  hall: Hall 3
			    roomBuilder(): AnyShown 4
			      value: Room 5
			        shelfBuilder(): Shelf 6
			          engraving: Named 7 name=plain
			          stampBuilder(): Tag 8
			            colored: Ink 9
			            lamp: Lamp 10
			            roomBuilder(): Room 11
			              shelfBuilder(): Shelf 12
			                engraving: Named 13 name=sendable
			  ink: Ink 14
			"""#,
		)
	}

	/// A closure set in place of a called public mock is used, though what fills that mock’s place has a place of its own that the
	/// calling public mock publishes.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_usesClosureInPlaceOfCall_whenSendableFillHoldsPlaceTheMockPublishes(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillOfCallTakesPlaceTheMockPublishes,
			order: order,
			printed: #"""
			Player.mock: song in the test’s cover
			Player.mock, engine set: the test’s store
			"""#,
		)
	}

	/// The builder a test sets for a value that only a called public mock reads arrives where the loop comes to the call past the
	/// type that declares it, and that type’s own arrives beneath it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToCalledPublicMock_whenLoopReachesCallWithoutTypeThatDeclaresValue(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .loopHandsValueNobodyProvidesToCallOfPublicMock,
			order: order,
			printed: #"""
			Page.mock: nil, own, nil, own
			Page.mock, mixer set: set, own, set, own
			"""#,
		)
	}

	/// `mock()` takes the `@Sendable` builder of a place that a type filling the called public mock comes back to in a
	/// `@Sendable` function, also where a public mock of the module passes that place up. 2.4.6's code for this app compiles
	/// in Swift 5 mode alone.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesSendableBuilder_whenFillCallsPublicMockAgainAndPublicMockOfModulePassesPlaceUp(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .sendableFillCallsPublicMockAgainBesidePublicMockThatPassesUpItsPlace,
			order: order,
			printed: #"""
			Loader.mock: the test’s cover, the test’s cover, the test’s cover
			"""#,
		)
	}

	/// A closure in place of the call would be handed a function over the fill, which takes the name of each round’s caller. 2.4.6 offers none there.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersNoClosureInPlaceOfCall_whenFillBuildsCallerAgainAndReadsItsValue(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillBuildsCallerOfPublicMockAgain,
			order: order,
			printed: #"""
			House.mock: House 1
			  roomBuilder(): Room 2 color=white name=forwarded
			    lamp: Lamp 3
			      shade: Shade 4 name=forwarded
			        roomBuilder(): Room 5 color=white name=forwarded
			          lamp: Lamp 6
			            shade: Shade 7 name=forwarded
			House.mock, green room: House 1
			  roomBuilder(): Room 2 color=green name=forwarded
			    lamp: Lamp 3
			      shade: Shade 4 name=forwarded
			        roomBuilder(): Room 5 color=white name=forwarded
			          lamp: Lamp 6
			            shade: Shade 7 name=forwarded
			"""#,
		)
	}

	/// The closure stays where only another public mock that the fill calls reads the caller's name: no type of the fill takes it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_usesClosureInPlaceOfCall_whenOnlyPublicMockReadsCallersValueInFillThatBuildsItAgain(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .onlyPublicMockReadsNameInFillThatBuildsItsCallerAgain,
			order: order,
			printed: #"""
			House.mock: House 1
			  roomBuilder(): Room 2 name=forwarded
			    lamp: Lamp 3
			      shade: Shade 4
			        roomBuilder(): Room 5 name=forwarded
			          lamp: Lamp 6
			            shade: Shade 7
			        switchBuilder(): Switch 8 name=forwarded
			House.mock, lamp of the test: House 1
			  roomBuilder(): Room 2 name=forwarded
			    lamp: Lamp 3
			      shade: Fixed 4
			"""#,
		)
	}

	/// A builder that `mock()` takes builds a place beneath the sibling handed to a called public mock, as it does beneath that
	/// mock (2.4.6 left the sibling of `mock()` the module's own type), and leaves alone the same type held elsewhere.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsPlaceWithItsBuilderBeneathHandedSiblingAlone_whenAnotherTypeHoldsTypeOfPlaceToo(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .siblingHandedToPublicMockSharesTypeOfPlaceWithAnotherType,
			order: order,
			printed: #"""
			Screen.mock: Screen 1
			  header: Header 2
			    shared: Shared 3
			      shade: Shade 4
			  panelBuilder(): Panel 5
			    secret: Secret 6
			    shared: Shared 7
			      shade: Fixed 8
			  sorterBuilder(): Sorter 9
			    shared: Shared 10
			      shade: Fixed 11
			"""#,
		)
	}

	/// A builder that `mock()` takes builds a place beneath each public mock whose own module can't fill it, and beneath no other.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesPlaceThatModuleOfNearestPublicMockFills_whenAnotherPublicMockCannotFillIt(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .typeWithPlaceStandsBeneathPublicMocksOfModuleThatSeesFillAndOfOneThatDoesNot,
			order: order,
			printed: #"""
			Screen.mock: Screen 1
			  header: Header 2
			    shared: Shared 3
			      shade: Shade 4
			      tint: Tint 5
			  plaid: Plaid 6
			    shared: Shared 7
			      shade: Fixed 8
			      tint: Fixed 9
			  quilt: Quilt 10
			    shared: Shared 11
			      shade: Shade 12
			      tint: Fixed 13
			  rug: Rug 14
			    secret: Secret 15
			    shade: Fixed 16
			    tint: Fixed 17
			"""#,
		)
	}

	/// None either where the fill calls the public mock again itself, in a `@Sendable` function, with a builder that the mock takes.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersNoClosureInPlaceOfCall_whenFillCallsPublicMockAgainWithBuilderOfItsOtherPlace(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillCallsPublicMockAgainWithBuilderOfItsOtherPlace,
			order: order,
			printed: #"""
			House.mock, green room: House 1
			  room: Room 2 color=green
			    lamp: Lamp 3
			      shade: Shade 4
			        lampBuilder(): Lamp 5
			          shade: Shade 6
			            lampBuilder(): Lamp 7
			              shade: Shade 8
			              tint: Tint 9 text=red
			          tint: Tint 10 text=red
			      tint: Tint 11 text=red
			"""#,
		)
	}

	/// A builder for a place that the mock publishes is the same in each round, so the closure in place of the call stays. 2.4.6 offers it too, though its code for these types doesn’t compile.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_usesClosureInPlaceOfCall_whenFillLeadsBackToCallAndReadsPlaceTheMockPublishes() async throws {
		try await expectReleasedPrint(
			of: .fillLeadsBackToCallAndReadsPublishedPlace,
			order: .declared,
			printed: #"""
			Menu.mock: false
			Menu.mock, custom showcase: true
			"""#,
		)
	}

	/// A fill that calls the public mock again beneath a loop of thread-safe builders is built once more in each round.
	///
	/// No time limit, though a walk over the fill’s calls never ended here once; see
	/// `mock_generatesWithinTimeLimit_whenReceivedDependenciesFormDeepChainOfDiamonds`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsCalledPublicMockAgainInEachRound_whenItsFillCallsItBeneathThreadSafeLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillCallsPublicMockAgainBeneathThreadSafeLoop,
			order: order,
			printed: #"""
			House.mock: House 1 name=house
			  roomBuilder(): Room 2 color=white
			    lamp(): Lamp 3
			      shade: Shade 4
			        tint: Paint 5 ink=red
			          lampBuilder(): Lamp 6
			            shade: Shade 7
			              tint: Paint 8 ink=red
			    nextRoomBuilder(): Room 9 color=white
			      lamp(): Lamp 10
			        shade: Shade 11
			          tint: Paint 12 ink=red
			      nextRoomBuilder(): Room 13 color=white
			House.mock, blue dye, green rooms: House 1 name=house
			  roomBuilder(): Room 2 color=green
			    lamp(): Lamp 3
			      shade: Shade 4
			        tint: Dye 5 ink=blue
			    nextRoomBuilder(): Room 6 color=green
			      lamp(): Lamp 7
			        shade: Shade 8
			          tint: Dye 9 ink=blue in a thread-safe builder
			      nextRoomBuilder(): Room 10 color=green
			House.mock, blue dye alone: House 1 name=house
			  roomBuilder(): Room 2 color=white
			    lamp(): Lamp 3
			      shade: Shade 4
			        tint: Dye 5 ink=blue
			    nextRoomBuilder(): Room 6 color=white
			      lamp(): Lamp 7
			        shade: Shade 8
			          tint: Paint 9 ink=red
			      nextRoomBuilder(): Room 10 color=white
			"""#,
		)
	}

	/// The function that takes a called public mock’s place is handed a closure that builds the mock’s place, also beneath a
	/// `Sendable` builder and where the closure captures a value that isn’t `Sendable`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsPlaceThatTakesValue_whenSendableBuilderCallsPublicMockAndFillReadsValueThatIsNotSendable(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .sendableBuilderCallsPublicMockWithPlaceThatTakesValue,
			order: order,
			printed: #"""
			Camp.mock: candle 3, the tent’s fuse
			Camp.mock, custom lantern: candle 13, the tent’s fuse
			Camp.mock, bulb: bulb 3, no fuse
			Camp.mock, bulb, custom lantern: bulb 13, no fuse
			"""#,
		)
	}

	/// What fills a library’s place gets the builder beside the place that leads back into the library’s cycle, in whichever
	/// order the library’s type declares the two.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsBuilderThatLeadsBackToPlace_whenPublicMockBuildsBoth(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockBuildsPlaceBesideBuilderThatLeadsBack,
			order: order,
			printed: #"""
			Desk.mock: Desk 1
			  hall: Hall 2
			    bookBuilder(): Book 3
			      readingBuilder(): Page 4
			        firstShelfBuilder(): Shelf 5
			          bookBuilder(): Book 6
			            readingBuilder(): Page 7
			              marking: Ribbon 8
			        marking: Ribbon 9
			          shelfBuilder(): Shelf 10
			            bookBuilder(): Book 11
			              readingBuilder(): Page 12
			                marking: Ribbon 13
			        shelfBuilder(): Shelf 14
			          bookBuilder(): Book 15
			            readingBuilder(): Page 16
			              marking: Ribbon 17
			    firstShelfBuilder(): Shelf 18
			      bookBuilder(): Book 19
			        readingBuilder(): Page 20
			          firstShelfBuilder(): Shelf 21
			            bookBuilder(): Book 22
			          marking: Ribbon 23
			            shelfBuilder(): Shelf 24
			              bookBuilder(): Book 25
			          shelfBuilder(): Shelf 26
			            bookBuilder(): Book 27
			"""#,
		)
	}

	/// The builders of a cycle that each lead to an open place are published with the same values as by 2.4.6, so the program,
	/// which reads a field of every such pair, still compiles.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_publishesValuesOfReleasedVersion_whenBuildersOfCycleStandBesidePlace(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockPublishesPlaceBesideBuildersOfCycle,
			order: order,
			printed: #"""
			Kiosk.mock: Kiosk 1
			  boothBuilder(): Booth 2
			    clerkBuilder(): Clerk 3
			      ledger: Ledger 4 title=passed
			    drawerBuilder(): Drawer 5
			  drawerBuilder(): Drawer 6
			    boothBuilder(): Booth 7
			  ledger: Ledger 8 title=passed
			"""#,
		)
	}

	/// A place is published with the builder beside it that is built before it, though a lazy value of the same type leads back
	/// into the cycle the type is in.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPlaceWhatIsBuiltBeforeIt_whenLazyValueBesideItLeadsBackIntoCycle(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockBuildsPlaceBesideLazyValueThatLeadsBack,
			order: order,
			printed: #"""
			Desk.mock: Desk 1
			  page: Page 2
			    shelf(): Shelf 3
			      bookBuilder(): Book 4
			        ink: Ink 5
			      renamed(): AnyShelf 6
			        shelf: Shelf 7
			    shelfBuilder(): AnyShelf 8
			      shelf: Shelf 9
			        bookBuilder(): Book 10
			          ink: Ink 11
			        renamed(): AnyShelf 12
			          shelf: Shelf 13
			  shelf: Shelf 14
			    bookBuilder(): Book 15
			      ink: Ink 16
			      noteBuilder(): Note 17
			      pageBuilder(): Page 18
			      shelf(): Shelf 19
			    renamed(): AnyShelf 20
			      shelf: Shelf 21
			        bookBuilder(): Book 22
			          ink: Ink 23
			        renamed(): AnyShelf 24
			          shelf: Shelf 25
			"""#,
		)
	}

	/// The mocked type makes the lazy value that enters the loop. The plain builder of `mock()` fills the mocked type’s own place
	/// alone, and the `Sendable` one what the lazy value holds and every later round, as with SafeDI 2.4.6. A running app of
	/// these types reads the plain one in what the lazy value holds; making a mock do so is item 132 of the list of work after
	/// SafeDI 2.4.7.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsPlainBuilderAtItsOwnPlaceAlone_whenLazyValueEntersLoopWithSendableWay(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockEntersLoopWithSendableWayAtLazyValue,
			order: order,
			printed: #"""
			Station.mock: Station 1
			  crewBuilder(): Crew 2
			    stationBuilder(): Station 3
			      lamp: Lamp 4 title=sendable
			  dock(): Dock 5
			    crewBuilder(): Crew 6
			    stationBuilder(): Station 7
			      lamp: Lamp 8 title=sendable
			  gate(): Gate 9
			    lamp: Lamp 10 title=sendable
			    stationBuilder(): Station 11
			      lamp: Lamp 12 title=sendable
			  lamp: Lamp 13 title=plain
			"""#,
		)
	}

	/// Which builders `mock()` takes follows from the fills alone, in either property order. The program names every parameter
	/// of `mock()`, so it doesn’t compile where there is one more or one fewer.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesSendableBuilderAlone_whenLoopOfFillsIsEnteredAtTwoMocks(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockTakesBuildersInEitherPropertyOrder,
			order: order,
			printed: #"""
			Fair.mock: Fair 1
			  booth: Booth 2
			    menu: Pantry 3
			      kiosk: Kiosk 4
			        stock: Sample 5
			  kioskBuilder(): Kiosk 6
			    stock: Sample 7
			"""#,
		)
	}

	/// A loop of fills is entered at both of its public mocks, and each round’s lamp comes from the `Sendable` builder, the only
	/// one `mock()` takes.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesSendableBuilderOfUnfilledValueAlone_whenLoopOfFillsIsEnteredAtTwoMocks(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockTakesSendableBuilderInLoopOfFills,
			order: order,
			printed: #"""
			Fair.mock: Fair 1
			  booth: Booth 2
			    menu: Pantry 3
			      kiosk: Kiosk 4
			        stock: Depot 5
			          boothBuilder(): Booth 6
			            menu: Pantry 7
			              kiosk: Kiosk 8
			                stock: Depot 9
			                  boothBuilder(): Booth 10
			                    menu: Pantry 11
			                      kiosk: Kiosk 12
			                        stock: Depot 13
			                          lamp: Lamp 14 title=sendable
			                      lamp: Lamp 15 title=sendable
			                  lamp: Lamp 16 title=sendable
			              lamp: Lamp 17 title=sendable
			          lamp: Lamp 18 title=sendable
			      lamp: Lamp 19 title=sendable
			  kioskBuilder(): Kiosk 20
			    stock: Depot 21
			      boothBuilder(): Booth 22
			        menu: Pantry 23
			          kiosk: Kiosk 24
			            stock: Depot 25
			              lamp: Lamp 26 title=sendable
			          lamp: Lamp 27 title=sendable
			      lamp: Lamp 28 title=sendable
			"""#,
		)
	}

	/// A loop of fills is entered where the loop itself builds a type in the same function, and each round’s lamp still comes from
	/// the `Sendable` builder, the only one `mock()` takes.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesSendableBuilderOfUnfilledValueAlone_whenLoopOfFillsIsEnteredWhereItBuildsAlike(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockEntersLoopOfFillsWhereLoopBuildsAlike,
			order: order,
			printed: #"""
			Fair.mock: Fair 1
			  booth: Booth 2
			    menu: Pantry 3
			      kioskBuilder(): Kiosk 4
			        stock: Depot 5
			          booth: Booth 6
			            menu: Pantry 7
			              kioskBuilder(): Kiosk 8
			                stock: Depot 9
			                  booth: Booth 10
			                    menu: Pantry 11
			                      lamp: Lamp 12 title=sendable
			                  lamp: Lamp 13 title=sendable
			              lamp: Lamp 14 title=sendable
			          lamp: Lamp 15 title=sendable
			      lamp: Lamp 16 title=sendable
			  kiosk: Kiosk 17
			    stock: Depot 18
			      booth: Booth 19
			        menu: Pantry 20
			          kioskBuilder(): Kiosk 21
			            stock: Depot 22
			              booth: Booth 23
			                menu: Pantry 24
			                  kioskBuilder(): Kiosk 25
			                    stock: Depot 26
			                      booth: Booth 27
			                        menu: Pantry 28
			                          lamp: Lamp 29 title=sendable
			                      lamp: Lamp 30 title=sendable
			                  lamp: Lamp 31 title=sendable
			              lamp: Lamp 32 title=sendable
			          lamp: Lamp 33 title=sendable
			      lamp: Lamp 34 title=sendable
			"""#,
		)
	}

	/// A public mock called beneath its own `Sendable` builder is handed the `Sendable` builder of a value its fill builds, also
	/// where another call fills the place that leads back to it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOnSendableBuilder_whenCallsOwnFillClosesLoopThroughAnotherCallsFill(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillOfOtherPublicMocksPlaceClosesLoop,
			order: order,
			printed: #"""
			Port.mock: Port 1
			  ferry(): Ferry 2
			    cargo: Crate 3
			    crew: Team 4
			      pierBuilder(): Pier 5
			        chart: Sketch 6 ink=plain
			        ferryBuilder(): Ferry 7
			          cargo: Crate 8
			          crew: Team 9
			            pierBuilder(): Pier 10
			              chart: Sketch 11 ink=sendable
			"""#,
		)
	}

	/// Every house’s lamp has the owner that this house was forwarded, as in the finished app, though two public mocks stand
	/// between the mock that fills the place and `Panel`. The code of SafeDI 2.4.6 gives each lamp the `owner` that the test passes for
	/// all of them.
	@Test(arguments: ["ErasedInstantiator", "SendableErasedInstantiator"], MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFillValueOfHouseItStandsIn_whenPublicMockBetweenIsForwardedIt(builder: String, order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillReadsValueForwardedBetweenTwoCalledMocks(builder: builder),
			order: order,
			printed: #"""
			Main.mock: Main 1
			  street: Street 2
			    houseBuilder(): House 3 owner=forwarded
			      panelBuilder(): Panel 4 mark=forwarded
			        lightingBuilder(): Lamp 5 owner=forwarded
			"""#,
		)
	}

	/// Each lamp comes from the `Sendable` builder, the only one `mock()` takes, though the called mock takes the lamp of its first
	/// round from its plain builder too. With a required lamp, the code of SafeDI 2.4.6 takes the same builder and doesn’t compile,
	/// since it hands the called mock no plain one.
	@Test(arguments: [false, true], MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesSendableBuilderAlone_whenCalledMockTakesOnePlaceFromBothItsBuilders(isRequired: Bool, order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .calledMockTakesOnePlaceFromBothBuilders(isRequired: isRequired),
			order: order,
			printed: #"""
			Window.mock: Window 1
			  screen: Screen 2
			    ownBuilder(): Screen 3
			      ownBuilder(): Screen 4
			        reader: Reader 5
			          lamp: Lamp 6 title=sendable
			      reader: Reader 7
			        lamp: Lamp 8 title=sendable
			        screenBuilder(): Screen 9
			          reader: Reader 10
			            lamp: Lamp 11 title=sendable
			    reader: Reader 12
			      lamp: Lamp 13 title=sendable
			      screenBuilder(): Screen 14
			        ownBuilder(): Screen 15
			          reader: Reader 16
			            lamp: Lamp 17 title=sendable
			        reader: Reader 18
			          lamp: Lamp 19 title=sendable
			          screenBuilder(): Screen 20
			            reader: Reader 21
			              lamp: Lamp 22 title=sendable
			"""#,
		)
	}

	/// The fill of a public mock’s place reads the `Log` its call is forwarded, never the root’s, so a root can build its own
	/// after the call. 2.4.6 does where the root builds a call with a `Sendable` place, in a `@Sendable` function, or whose
	/// fill holds a loop or a `Sendable` builder, and builds the `Log` first otherwise. The entries of `SafeDIOverrides`
	/// follow that order, and a test that sets two of them compiles in no other.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOverridesInReleasedOrder_whenFillReadsWhatItsCallIsForwarded(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillsReadWhatCallIsForwarded,
			order: order,
			printed: #"""
			LoopedRoot true
			PairRoot true
			PlainRoot true
			SendableRoot true
			SentRoot true
			StartingRoot true
			"""#,
		)
	}

	/// The fill reads the instance of the lazy `Log` its call is forwarded, never the root’s, so the order is the same as for
	/// a `Log` that is forwarded itself.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOverridesInReleasedOrder_whenFillReadsInstanceOfLazyValueItsCallIsForwarded(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillsReadInstanceOfLazyValueCallIsForwarded,
			order: order,
			printed: #"""
			LoopedRoot true true
			PlainRoot true true
			SendableRoot true true
			SendableLazyRoot true true
			StartedRoot true true
			SentRoot true true
			"""#,
		)
	}

	/// A called mock on a loop with the mocked type is built anew where `mock()` is passed none, though no override of it
	/// exists. The code of SafeDI 2.4.6 for `House`’s mock doesn’t compile.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsCalledMockInEveryRound_whenItIsPassedNoneAndTheCalledMocksPlaceIsUnfilled(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockBuildsPassedTypeOnLoopWithPlaceNothingFills,
			order: order,
			printed: #"""
			House.mock: House 1
			  kioskBuilder(): Kiosk 2 door=nil
			    motorBuilder(): Engine 3
			      houseBuilder(): House 4
			        kioskBuilder(): Kiosk 5 door=nil
			          motorBuilder(): Engine 6
			Street.mock: Street 1
			  houseBuilder(): House 2
			    kioskBuilder(): Kiosk 3 door=nil
			      motorBuilder(): Engine 4
			        houseBuilder(): House 5
			          kioskBuilder(): Kiosk 6 door=nil
			  kioskBuilder(): Kiosk 7 door=nil
			    motorBuilder(): Engine 8
			      houseBuilder(): House 9
			        kioskBuilder(): Kiosk 10 door=nil
			          motorBuilder(): Engine 11
			House.mock(hingedOptionalBuilder:): House 1
			  kioskBuilder(): Kiosk 2
			    door: TestDoor 3
			    motorBuilder(): Engine 4
			      houseBuilder(): House 5
			        kioskBuilder(): Kiosk 6
			          door: TestDoor 7
			          motorBuilder(): Engine 8
			"""#,
		)
	}

	/// The fill gets the `Log` its call is forwarded, never the root’s, so its read moves no entry.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOverridesInReleasedOrder_whenFillReadsForwardedValueOnlyIfAvailable(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillsReadForwardedValueOnlyIfAvailable,
			order: order,
			printed: #"""
			Root true true
			LazyRoot true true
			"""#,
		)
	}

	/// With one builder passed, every place it stands for is built by it, on both ways into the loop.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEveryPlaceWithItsBuilder_whenTwoPublicMocksLeadToEachOtherBeneathSendableLazyValue(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .twoPublicMocksLeadToEachOtherBeneathSendableLazyValue,
			order: order,
			printed: #"""
			Home.mock: Screen 1
			  panelBuilder(): Panel 2
			    content(): Desk 3
			      bookBuilder(): Book 4
			        cover: Page 5
			          marginBuilder(): Margin 6
			            line(): Notes 7
			              screenBuilder(): Screen 8
			                panelBuilder(): Panel 9
			        pageBuilder(): Page 10
			          marginBuilder(): Margin 11
			            line(): Notes 12
			              screenBuilder(): Screen 13
			Home.mock(paneledSendableBuilder:): Screen 1
			  panelBuilder(): Panel 2
			    content(): TestPanel 3
			Home.mock(linedSendableBuilder:): Screen 1
			  panelBuilder(): Panel 2
			    content(): Desk 3
			      bookBuilder(): Book 4
			        cover: Page 5
			          marginBuilder(): Margin 6
			            line(): TestLine 7
			        pageBuilder(): Page 8
			          marginBuilder(): Margin 9
			            line(): TestLine 10
			"""#,
		)
	}

	/// No configuration reaches what a fill builds, so its own function’s default is what it gets, though its hand-written mock
	/// declares another.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTypeInFillWithItsOwnDefaults_whenItsHandWrittenMockReturnsAnotherType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillsBuildTypeWhoseMockReturnsAnotherType,
			order: order,
			printed: #"""
			Home.mock: Home 1
			  cabinet: Cabinet 2
			    label: Tag 3 name=tag
			  label: Tag 4 name=mocked tag
			  shelf: Shelf 5
			    label: Tag 6 name=tag
			    sign: Sign 7
			      label: Tag 8 name=tag
			"""#,
		)
	}

	/// A value a mock can’t name shares its spelling with one that another type receives, which `mock()` takes under its label.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesValueUnderItsLabel_whenCalledMockOmitsValueOfTypeOfItsName(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .mockOmitsValueOfTypeNamedAsAnotherReadersType,
			order: order,
			printed: #"""
			Home.mock: Home 1
			  lamp: Lamp 2 level=nil
			  reader: Reader 3
			    level: Level 4
			"""#,
		)
	}

	/// The builder `mock()` takes for a place nothing fills also builds that place inside a fill.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsUnfilledPlaceInsideFillWithItsBuilder_whenFillBuildsPublicMocksType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillBuildsPublicMockTypeWhosePlaceNothingFills,
			order: order,
			printed: #"""
			Home.mock: Home 1
			  shelf: Shelf 2
			    label: Tag 3
			      rack: Rack 4
			        door: TestDoor 5
			    rack: Rack 6
			      door: TestDoor 7
			"""#,
		)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsMocksOwnLazyValueToEachRound_whenCalledTypeIsBuiltAgainBeneathTheCall(reversed: Bool) async throws {
		// `api` is a place of the called type itself, which is built again beneath the call.
		let properties = ["@Instantiated let log: LazilyInstantiated<Log>", "@Instantiated let feed: Feed"]
		let parameters = ["log: LazilyInstantiated<Log>", "feed: Feed"]
		try await expectReleasedValues(
			of: [
				ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: [
					"""
					public protocol Api: AnyObject {}
					public protocol Spare: AnyObject {}
					@Instantiable
					public final class Archive: Instantiable {
					    public init(feedBuilder: Instantiator<Feed>) { self.feedBuilder = feedBuilder }
					    @Instantiated public let feedBuilder: Instantiator<Feed>
					}
					@Instantiable(generateMock: .public)
					public final class Feed: Instantiable {
					    init(api: any Api, spare: any Spare, archive: Archive) { self.api = api; self.spare = spare; self.archive = archive }
					    @Instantiated public let api: any Api
					    @Instantiated public let spare: any Spare
					    @Instantiated public let archive: Archive
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
					"""
					import Kit
					@Instantiable
					public final class Log: Instantiable { public init() {} }
					@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
					public final class LiveApi: Api, Instantiable {
					    public init(log: Log) { self.log = log }
					    @Received public let log: Log
					}
					@Instantiable(fulfillingAdditionalTypes: [(any Spare).self])
					public final class LiveSpare: Spare, Instantiable {
					    public init() {}
					}
					@Instantiable(generateMock: true)
					public final class Home: Instantiable {
					    public init(\((reversed ? parameters.reversed() : parameters).joined(separator: ", "))) { self.log = log; self.feed = feed }
					    \((reversed ? properties.reversed() : properties).joined(separator: "\n    "))
					}
					""",
				], dependencies: ["Kit"]),
			],
			showing: """
			let home = Home.mock()
			let log = home.log.instance
			@MainActor func show(_ way: String, _ feed: Feed) { print("\\(way): \\((feed.api as! LiveApi).log === log)") }
			let archived = home.feed.archive.feedBuilder.instantiate()
			show("feed", home.feed)
			show("archive", archived)
			show("archive, archive", archived.archive.feedBuilder.instantiate())
			""",
			printed: """
			feed: true
			archive: true
			archive, archive: true
			""",
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Motor`, which fills the place, requires the label as `Shelf` does. The place holds the label in the form that `Gauge` reads,
	/// which gives `Motor` nothing, so `Home`’s mock builds the `Oak` before it calls the mock of `Kiosk`.
	@Test(arguments: ["Instantiator", "SendableInstantiator"], MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsValueBeforeCall_whenFillRequiresLabelItsPlaceHoldsInAnotherForm(builder: String, order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockInLoopHandsPlaceValueTypeBeneathRequiresInAnotherForm(builder: builder, kioskReadsLeaf: false, motorRequiresLeaf: true),
			order: order,
			printed: Self.printOfPublicMockWithFillThatRequiresLeaf(kiosk: "nil"),
		)
	}

	/// `Desk` declares a value that nothing provides, and a type beneath it reads that value. The fill of the `Queue`’s place
	/// builds `Desk` again and is handed nothing of it, so a closure can still take the place of the call.
	@Test(arguments: ["Instantiator", "SendableInstantiator"], MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersClosureInPlaceOfCall_whenFillBuildsTypeAgainThatDeclaresValueNothingProvides(builder: String, order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .fillBuildsTypeAgainThatDeclaresValueNothingProvides(builder: builder),
			order: order,
			printed: """
			Harbor.mock: Harbor 1
			  desk: Desk 2 window=nil
			    peek: Peek 3 window=nil
			    queueBuilder(): Queue 4 name=queue
			      beacon: Harbor 5
			        desk: Desk 6 window=nil
			          peek: Peek 7 window=nil
			          queueBuilder(): Queue 8 name=queue
			            beacon: Harbor 9
			              desk: Desk 10 window=nil
			                peek: Peek 11 window=nil
			                queueBuilder(): Queue 12 name=queue
			                  beacon: Harbor 13
			                    desk: Desk 14 window=nil
			                      peek: Peek 15 window=nil
			Harbor.mock, queue T: Harbor 1
			  desk: Desk 2 window=nil
			    peek: Peek 3 window=nil
			    queueBuilder(): Queue 4 name=T
			      beacon: Harbor 5
			        desk: Desk 6 window=nil
			          peek: Peek 7 window=nil
			          queueBuilder(): Queue 8 name=queue
			            beacon: Harbor 9
			              desk: Desk 10 window=nil
			                peek: Peek 11 window=nil
			                queueBuilder(): Queue 12 name=queue
			                  beacon: Harbor 13
			                    desk: Desk 14 window=nil
			                      peek: Peek 15 window=nil
			""",
		)
	}

	/// What `Motor` requires hides nothing from `Gauge`, which `Kiosk` builds beside the place, nor from `Kiosk` itself: both hold
	/// the `Label` that a test sets, in every round. Only a `Shelf` that `Kiosk` builds hides it from `Kiosk`.
	@Test(arguments: [(false, false), (true, false), (true, true)], MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypesOfPublicMock_whenFillRequiresItsLabelInAnotherForm(kiosk: (readsLeaf: Bool, hasShelf: Bool), order: MockLibraryTypesApplication.PropertyOrder) async throws {
		for builder in ["Instantiator", "SendableInstantiator"] {
			try await expectReleasedPrint(
				of: .publicMockInLoopHandsPlaceValueTypeBeneathRequiresInAnotherForm(builder: builder, kioskReadsLeaf: kiosk.readsLeaf, motorRequiresLeaf: true, hasShelf: kiosk.hasShelf),
				order: order,
				printed: Self.printOfPublicMockWithFillThatRequiresLeaf(kiosk: kiosk.readsLeaf && !kiosk.hasShelf ? "SetLabel" : "nil"),
			)
		}
	}

	private static func printOfPublicMockWithFillThatRequiresLeaf(kiosk: String) -> String {
		(1...3).map { "Home.mock, round \($0): engine Oak, gauge nil, kiosk nil\n" }.joined()
			+ (1...3).map { "Home.mock, leaf set, round \($0): engine Oak, gauge SetLabel, kiosk \(kiosk)" }.joined(separator: "\n")
	}

	private static let printOfPublicMockWithPlaceInLoop = #"""
	Home.mock, round 1: engine nil, gauge nil, kiosk nil
	Home.mock, round 2: engine nil, gauge nil, kiosk nil
	Home.mock, round 3: engine nil, gauge nil, kiosk nil
	Home.mock, leaf set, round 1: engine SetLabel, gauge SetLabel, kiosk nil
	Home.mock, leaf set, round 2: engine SetLabel, gauge SetLabel, kiosk nil
	Home.mock, leaf set, round 3: engine SetLabel, gauge SetLabel, kiosk nil
	"""#

	/// Expects `application`, with each type’s properties in `order`, to print `expected`.
	private mutating func expectReleasedPrint(of application: MockLibraryTypesApplication, order: MockLibraryTypesApplication.PropertyOrder, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let modules = application.moduleFixtures(order: order)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: application.program(order: order),
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == expected + "\n", sourceLocation: sourceLocation)
	}
}
