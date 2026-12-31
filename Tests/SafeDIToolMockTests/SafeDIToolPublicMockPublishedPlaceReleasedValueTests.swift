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

/// What a public mock that publishes a place holds: a value its module can't build, which the caller of `mock()` builds. Each
/// mock is compared with what published SafeDI 2.4.6 built from the same app, for the mock code of 2.4.7. Each app is
/// compiled in Swift 6 mode with its generated code and a program that goes through what each mock built, and the print is
/// compared with 2.4.6's, which is written in the test and is the same in both orders of each type's properties, but where a
/// test says that it differs. No test reads the generator's own text. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled
/// and every test passes without judging.
struct SafeDIToolPublicMockPublishedPlaceReleasedValueTests: ~Copyable {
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

	/// A place beneath a loop of thread-safe builders that the mocked type is part of takes what the caller builds in every round.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPlaceIsBeneathThreadSafeLoopOfMockedType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInThreadSafeLoop,
			order: order,
			printed: #"""
			Baker.mock, flour 5: Baker 1 name=baker
			  cartBuilder(): Cart 2 wheels=4
			    bakerBuilder(): Baker 3 name=baker
			      cartBuilder(): Cart 4 wheels=4
			      ovenBuilder(): Oven 5 heat=1
			        flour: Rye 6 grade=5
			  ovenBuilder(): Oven 7 heat=1
			    flour: Rye 8 grade=5
			Baker.mock, flour 6, oven 2, cart 3: Baker 1 name=baker
			  cartBuilder(): Cart 2 wheels=3
			    bakerBuilder(): Baker 3 name=baker
			      cartBuilder(): Cart 4 wheels=3
			      ovenBuilder(): Oven 5 heat=1
			        flour: Rye 6 grade=6
			  ovenBuilder(): Oven 7 heat=2
			    flour: Rye 8 grade=6
			"""#,
		)
	}

	/// Each type of a loop holds a place, and a plain and a thread-safe builder lead into it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLoopOfPlainAndThreadSafeBuildersHoldsPlaceInEachType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlacesInPlainAndThreadSafeLoop,
			order: order,
			printed: #"""
			Depot.mock, token 5, token 6 in a thread-safe builder, stamps blue: Depot 1
			  nightRouterBuilder(): Router 2 name=router
			    sorterBuilder(): Sorter 3 lanes=2
			      innerRouterBuilder(): Router 4 name=router
			        token: Coin 5 worth=6
			      stamp: Seal 6 ink=blue
			    token: Coin 7 worth=6
			  routerBuilder(): Router 8 name=router
			    sorterBuilder(): Sorter 9 lanes=2
			      innerRouterBuilder(): Router 10 name=router
			        token: Coin 11 worth=6
			      stamp: Seal 12 ink=blue
			    token: Coin 13 worth=5
			"""#,
		)
	}

	/// An ordinary mock keeps its override of a value nothing provides beside a public mock that publishes a place of it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenModulesOtherMockOverridesValueNothingProvides(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .overrideOfUnprovidedValueBesidePublishedPlace,
			order: order,
			printed: #"""
			Editor.mock: Editor 1 spelling=nil title=own
			  editorBuilder(): Editor 2 spelling=nil title=forwarded
			    editorBuilder(): Editor 3 spelling=nil title=forwarded
			      editorBuilder(): Editor 4 spelling=nil title=forwarded
			Editor.mock, spelling 5: Editor 1 title=own
			  editorBuilder(): Editor 2 spelling=nil title=forwarded
			    editorBuilder(): Editor 3 spelling=nil title=forwarded
			      editorBuilder(): Editor 4 spelling=nil title=forwarded
			  spelling: Dictionary 5 words=5
			Desk.mock: Desk 1 width=3
			  editorBuilder(): Editor 2 spelling=nil title=forwarded
			    editorBuilder(): Editor 3 spelling=nil title=forwarded
			      editorBuilder(): Editor 4 spelling=nil title=forwarded
			Desk.mock, spelling 6, width 9: Desk 1 width=9
			  editorBuilder(): Editor 2 title=forwarded
			    editorBuilder(): Editor 3 title=forwarded
			      editorBuilder(): Editor 4 title=forwarded
			        spelling: Dictionary 5 words=6
			      spelling: Dictionary 6 words=6
			    spelling: Dictionary 7 words=6
			"""#,
		)
	}

	/// A value passed to `mock()` and what the caller builds at a place of the same label reach the types they stand beside.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenItTakesValueOfThePlacesLabel(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceBesideValueOfItsLabel,
			order: order,
			printed: #"""
			Tracker.mock: Tracker 1
			  reader: Reader 2 lines=1 weather=nil
			  stationBuilder(): Station 3 weather=nil
			    stationReader: Reader 4 lines=1 weather=nil
			Tracker.mock, weather 5 at the place: Tracker 1
			  reader: Reader 2 lines=1 weather=nil
			  stationBuilder(): Station 3
			    stationReader: Reader 4 lines=1
			      weather: Rain 5 drops=5
			    weather: Rain 5 again
			Tracker.mock, weather 6 passed: Tracker 1
			  reader: Reader 2 lines=1
			    weather: Rain 3 drops=6
			  stationBuilder(): Station 4 weather=nil
			    stationReader: Reader 5 lines=1 weather=nil
			Tracker.mock, 5 at the place, 6 passed, readers 7 and 8: Tracker 1
			  reader: Reader 2 lines=8
			    weather: Rain 3 drops=6
			  stationBuilder(): Station 4
			    stationReader: Reader 5 lines=7
			      weather: Rain 6 drops=5
			    weather: Rain 6 again
			"""#,
		)
	}

	/// A type that holds a place is built twice, each time with a new value.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenTypeThatHoldsPlaceIsBuiltTwice(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInTypeBuiltTwice,
			order: order,
			printed: #"""
			Press.mock, a new shade each time: Press 1
			  cover: Page 2 margin=2
			    ink: Dye 3 shade=1
			  sheetBuilder(): Sheet 4 number=forwarded
			    cover: Page 2 again
			    front: Page 5 margin=2
			      ink: Dye 6 shade=2
			Press.mock, shade 9, cover 5, front 6: Press 1
			  cover: Page 2 margin=5
			    ink: Dye 3 shade=9
			  sheetBuilder(): Sheet 4 number=forwarded
			    cover: Page 2 again
			    front: Page 5 margin=6
			      ink: Dye 6 shade=9
			"""#,
		)
	}

	/// A loop holds a place in both of its types, beside another loop.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLoopHoldsPlaceTwiceBesideAnotherLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceTwiceInLoopBesideLoop,
			order: order,
			printed: #"""
			Lobby.mock, a new height each time: Lobby 1
			  crewBuilder(): Crew 2
			    listBuilder(): SailorList 3
			      sailorBuilder(): Sailor 4 id=forwarded
			        signaling: Flag 5 height=2
			      signaling: Flag 6 height=1
			  memosBuilder(): Memos 7
			    listBuilder(): MemoList 8
			      detailBuilder(): MemoDetail 9
			      editorBuilder(): MemoEditor 10
			the list a sailor of the list leads back to: SailorList 1
			  sailorBuilder(): Sailor 2 id=forwarded
			    backBuilder(): SailorList 3
			      sailorBuilder(): Sailor 4 id=forwarded
			        signaling: Flag 5 height=8
			      signaling: Flag 6 height=7
			    signaling: Flag 7 height=6
			  signaling: Flag 8 height=5
			"""#,
		)
	}

	/// Each round of a loop takes the value of its own round's builder, where another module's mock hands a builder per
	/// position. 2.4.6 kept the builder a sailor opened in the first round, so every later sailor took the first one's value:
	/// this print differs from 2.4.6's on purpose.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsValueOfEachRoundsBuilder_whenLoopHoldsPlaceTwice(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceTwiceInLoopWithBuilderPerRound,
			order: order,
			printed: #"""
			the list of the first round: SailorList 1
			  sailorBuilder(): Sailor 2 id=forwarded
			    backBuilder(): SailorList 3
			      sailorBuilder(): Sailor 4 id=forwarded
			        signaling: Flag 5 height=102
			      signaling: Flag 6 height=2
			    signaling: Flag 7 height=101
			  signaling: Flag 8 height=1
			the list of the third round: SailorList 1
			  sailorBuilder(): Sailor 2 id=forwarded
			    backBuilder(): SailorList 3
			      sailorBuilder(): Sailor 4 id=forwarded
			        signaling: Flag 5 height=104
			      signaling: Flag 6 height=4
			    signaling: Flag 7 height=103
			  signaling: Flag 8 height=3
			"""#,
		)
	}

	/// Another module fills a place that receives a builder of the loop, whichever of two public mocks sorts first.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases, ["Album", "Zine"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenAnotherPublicMockReachesPlaceBesideLoopClosingBuilder(order: MockLibraryTypesApplication.PropertyOrder, otherMock: String) async throws {
		try await expectPrint(
			of: .publishedPlaceBesideLoopClosingBuilder(otherMock: otherMock),
			order: order,
			printed: #"""
			Office.mock: Office 1
			  badge: Badge 2 number=1
			    innerWriterBuilder(): Writer 3 name=writer
			      lampBuilder(): Lantern 4 watts=40
			        vendingBuilder(): Badge 5 number=1
			      vendingBuilder(): Badge 6 number=1
			        innerWriterBuilder(): Writer 7 name=writer
			"""#,
		)
	}

	/// A child of the mocked type holds a place of both builders, and a loop that a thread-safe builder closes builds the child
	/// again. The mock reads the thread-safe builder in every round, as SafeDI 2.4.6’s does, so the plain one’s value reaches
	/// none. A running app of these types reads the plain one in the first round; making a mock do so is item 132 of the list
	/// of work after SafeDI 2.4.7.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsThreadSafeBuilderAlone_whenChildOfMockedTypeInItsLoopHoldsPlaceOfBoth(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceOfBothBuildersInChildOfMockedType,
			order: order,
			printed: #"""
			Garden.mock, gnome 1 in a plain builder: Garden 1
			  bench: Bench 2 gnome=nil seats=2
			    annexBuilder(): Shed 3 shelves=3
			      garden: Garden 4
			        bench: Bench 5 gnome=nil seats=2
			          annexBuilder(): Shed 6 shelves=3
			            garden: Garden 7
			              bench: Bench 8 gnome=nil seats=2
			                annexBuilder(): Shed 9 shelves=3
			                  garden: Garden 10
			                    bench: Bench 11 gnome=nil seats=2
			              shedBuilder(): Shed 12 shelves=3
			                garden: Garden 13
			                  bench: Bench 14 gnome=nil seats=2
			        shedBuilder(): Shed 15 shelves=3
			          garden: Garden 16
			            bench: Bench 17 gnome=nil seats=2
			              annexBuilder(): Shed 18 shelves=3
			                garden: Garden 19
			                  bench: Bench 20 gnome=nil seats=2
			            shedBuilder(): Shed 21 shelves=3
			              garden: Garden 22
			                bench: Bench 23 gnome=nil seats=2
			  shedBuilder(): Shed 24 shelves=3
			    garden: Garden 25
			      bench: Bench 26 gnome=nil seats=2
			        annexBuilder(): Shed 27 shelves=3
			          garden: Garden 28
			            bench: Bench 29 gnome=nil seats=2
			              annexBuilder(): Shed 30 shelves=3
			                garden: Garden 31
			                  bench: Bench 32 gnome=nil seats=2
			            shedBuilder(): Shed 33 shelves=3
			              garden: Garden 34
			                bench: Bench 35 gnome=nil seats=2
			      shedBuilder(): Shed 36 shelves=3
			        garden: Garden 37
			          bench: Bench 38 gnome=nil seats=2
			            annexBuilder(): Shed 39 shelves=3
			              garden: Garden 40
			                bench: Bench 41 gnome=nil seats=2
			          shedBuilder(): Shed 42 shelves=3
			            garden: Garden 43
			              bench: Bench 44 gnome=nil seats=2
			Garden.mock, gnome 2 in a thread-safe builder: Garden 1
			  bench: Bench 2 seats=2
			    annexBuilder(): Shed 3 shelves=3
			      garden: Garden 4
			        bench: Bench 5 seats=2
			          annexBuilder(): Shed 6 shelves=3
			            garden: Garden 7
			              bench: Bench 8 seats=2
			                annexBuilder(): Shed 9 shelves=3
			                  garden: Garden 10
			                    bench: Bench 11 seats=2
			                      gnome: Statue 12 height=2
			                gnome: Statue 13 height=2
			              shedBuilder(): Shed 14 shelves=3
			                garden: Garden 15
			                  bench: Bench 16 seats=2
			                    gnome: Statue 17 height=2
			          gnome: Statue 18 height=2
			        shedBuilder(): Shed 19 shelves=3
			          garden: Garden 20
			            bench: Bench 21 seats=2
			              annexBuilder(): Shed 22 shelves=3
			                garden: Garden 23
			                  bench: Bench 24 seats=2
			                    gnome: Statue 25 height=2
			              gnome: Statue 26 height=2
			            shedBuilder(): Shed 27 shelves=3
			              garden: Garden 28
			                bench: Bench 29 seats=2
			                  gnome: Statue 30 height=2
			    gnome: Statue 31 height=2
			  shedBuilder(): Shed 32 shelves=3
			    garden: Garden 33
			      bench: Bench 34 seats=2
			        annexBuilder(): Shed 35 shelves=3
			          garden: Garden 36
			            bench: Bench 37 seats=2
			              annexBuilder(): Shed 38 shelves=3
			                garden: Garden 39
			                  bench: Bench 40 seats=2
			                    gnome: Statue 41 height=2
			              gnome: Statue 42 height=2
			            shedBuilder(): Shed 43 shelves=3
			              garden: Garden 44
			                bench: Bench 45 seats=2
			                  gnome: Statue 46 height=2
			        gnome: Statue 47 height=2
			      shedBuilder(): Shed 48 shelves=3
			        garden: Garden 49
			          bench: Bench 50 seats=2
			            annexBuilder(): Shed 51 shelves=3
			              garden: Garden 52
			                bench: Bench 53 seats=2
			                  gnome: Statue 54 height=2
			            gnome: Statue 55 height=2
			          shedBuilder(): Shed 56 shelves=3
			            garden: Garden 57
			              bench: Bench 58 seats=2
			                gnome: Statue 59 height=2
			Garden.mock, gnome 1 in a plain builder, 2 in a thread-safe one: Garden 1
			  bench: Bench 2 seats=2
			    annexBuilder(): Shed 3 shelves=3
			      garden: Garden 4
			        bench: Bench 5 seats=2
			          annexBuilder(): Shed 6 shelves=3
			            garden: Garden 7
			              bench: Bench 8 seats=2
			                annexBuilder(): Shed 9 shelves=3
			                  garden: Garden 10
			                    bench: Bench 11 seats=2
			                      gnome: Statue 12 height=2
			                gnome: Statue 13 height=2
			              shedBuilder(): Shed 14 shelves=3
			                garden: Garden 15
			                  bench: Bench 16 seats=2
			                    gnome: Statue 17 height=2
			          gnome: Statue 18 height=2
			        shedBuilder(): Shed 19 shelves=3
			          garden: Garden 20
			            bench: Bench 21 seats=2
			              annexBuilder(): Shed 22 shelves=3
			                garden: Garden 23
			                  bench: Bench 24 seats=2
			                    gnome: Statue 25 height=2
			              gnome: Statue 26 height=2
			            shedBuilder(): Shed 27 shelves=3
			              garden: Garden 28
			                bench: Bench 29 seats=2
			                  gnome: Statue 30 height=2
			    gnome: Statue 31 height=2
			  shedBuilder(): Shed 32 shelves=3
			    garden: Garden 33
			      bench: Bench 34 seats=2
			        annexBuilder(): Shed 35 shelves=3
			          garden: Garden 36
			            bench: Bench 37 seats=2
			              annexBuilder(): Shed 38 shelves=3
			                garden: Garden 39
			                  bench: Bench 40 seats=2
			                    gnome: Statue 41 height=2
			              gnome: Statue 42 height=2
			            shedBuilder(): Shed 43 shelves=3
			              garden: Garden 44
			                bench: Bench 45 seats=2
			                  gnome: Statue 46 height=2
			        gnome: Statue 47 height=2
			      shedBuilder(): Shed 48 shelves=3
			        garden: Garden 49
			          bench: Bench 50 seats=2
			            annexBuilder(): Shed 51 shelves=3
			              garden: Garden 52
			                bench: Bench 53 seats=2
			                  gnome: Statue 54 height=2
			            gnome: Statue 55 height=2
			          shedBuilder(): Shed 56 shelves=3
			            garden: Garden 57
			              bench: Bench 58 seats=2
			                gnome: Statue 59 height=2
			"""#,
		)
	}

	/// A child of the mocked type holds a place of both builders, in a loop the mocked type itself isn't in. Where the caller
	/// hands in no plain builder, the thread-safe one builds the place outside the loop's thread-safe functions too, from
	/// the loop's second round on. The child's own place reads the plain builder alone.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_fillsPlaceWithThreadSafeBuilder_whenPlaceOfBothIsBeneathChildOfMockedType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceOfBothBuildersBeneathChildOfMockedType,
			order: order,
			printed: #"""
			Estate.mock, gnome in a thread-safe builder: Estate 1
			  garden: Garden 2 gnome=nil
			    bench: Bench 3 seats=2
			      annexBuilder(): Garden 4
			        bench: Bench 5 seats=2
			          annexBuilder(): Garden 6
			            bench: Bench 7 seats=2
			              annexBuilder(): Garden 8
			                bench: Bench 9 seats=2
			                gnome: Statue 10 height=2
			            gardenBuilder(): Garden 11
			              bench: Bench 12 seats=2
			              gnome: Statue 13 height=2
			            gnome: Statue 14 height=2
			        gardenBuilder(): Garden 15
			          bench: Bench 16 seats=2
			            annexBuilder(): Garden 17
			              bench: Bench 18 seats=2
			              gnome: Statue 19 height=2
			          gardenBuilder(): Garden 20
			            bench: Bench 21 seats=2
			            gnome: Statue 22 height=2
			          gnome: Statue 23 height=2
			        gnome: Statue 24 height=2
			    gardenBuilder(): Garden 25
			      bench: Bench 26 seats=2
			        annexBuilder(): Garden 27
			          bench: Bench 28 seats=2
			            annexBuilder(): Garden 29
			              bench: Bench 30 seats=2
			              gnome: Statue 31 height=2
			          gardenBuilder(): Garden 32
			            bench: Bench 33 seats=2
			            gnome: Statue 34 height=2
			          gnome: Statue 35 height=2
			      gardenBuilder(): Garden 36
			        bench: Bench 37 seats=2
			          annexBuilder(): Garden 38
			            bench: Bench 39 seats=2
			            gnome: Statue 40 height=2
			        gardenBuilder(): Garden 41
			          bench: Bench 42 seats=2
			          gnome: Statue 43 height=2
			        gnome: Statue 44 height=2
			      gnome: Statue 45 height=2
			"""#,
		)
	}

	/// The mocked type is in a thread-safe loop itself, and the place is beneath a child it opens with a plain builder. The
	/// mock never reads the plain builder there, as SafeDI 2.4.6’s doesn’t, so what a test sets in it alone reaches no round. A
	/// running app of these types reads it in the first round; making a mock do so is item 132 of the list of work after
	/// SafeDI 2.4.7.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsThreadSafeBuilderAlone_whenMockedTypeIsInThreadSafeLoopWithItsChild(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceBeneathChildOfMockedTypeInThreadSafeLoop,
			order: order,
			printed: """
			neither: nil, then nil, nil, nil
			plain alone: nil, then nil, nil, nil
			thread-safe alone: thread-safe, then thread-safe, thread-safe, thread-safe
			both: thread-safe, then thread-safe, thread-safe, thread-safe
			""",
		)
	}

	/// The mocked type holds a place of its own beside a loop whose types are built inside and outside a thread-safe
	/// function. A test that sets only the thread-safe builder fills the places the loop builds from that function on, while
	/// the mocked type's own place and the loop's first one read the plain builder, which the test left out.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesPlacesOutsideThreadSafeFunctionUnfilled_whenCallerHandsOnlyThreadSafeBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlacesOfMockedTypeAndOfChildInThreadSafeLoop,
			order: order,
			printed: #"""
			Estate.mock, statue 1 in a plain builder: Estate 1 acres=5
			  garden: Garden 2 beds=4
			    gnome: Statue 3 height=1
			    shedBuilder(): Shed 4 shelves=3
			      gardenBuilder(): Garden 5 beds=4 gnome=nil
			        shedBuilder(): Shed 6 shelves=3
			  mascot: Statue 7 height=1
			  shed: Shed 8 shelves=3
			    gardenBuilder(): Garden 9 beds=4 gnome=nil
			      shedBuilder(): Shed 10 shelves=3
			        gardenBuilder(): Garden 11 beds=4 gnome=nil
			Estate.mock, statue 2 in a thread-safe builder: Estate 1 acres=5 mascot=nil
			  garden: Garden 2 beds=4 gnome=nil
			    shedBuilder(): Shed 3 shelves=3
			      gardenBuilder(): Garden 4 beds=4
			        gnome: Statue 5 height=2
			        shedBuilder(): Shed 6 shelves=3
			  shed: Shed 7 shelves=3
			    gardenBuilder(): Garden 8 beds=4
			      gnome: Statue 9 height=2
			      shedBuilder(): Shed 10 shelves=3
			        gardenBuilder(): Garden 11 beds=4
			          gnome: Statue 12 height=2
			Estate.mock, statue 1 in a plain builder, 2 in a thread-safe one: Estate 1 acres=5
			  garden: Garden 2 beds=4
			    gnome: Statue 3 height=1
			    shedBuilder(): Shed 4 shelves=3
			      gardenBuilder(): Garden 5 beds=4
			        gnome: Statue 6 height=2
			        shedBuilder(): Shed 7 shelves=3
			  mascot: Statue 8 height=1
			  shed: Shed 9 shelves=3
			    gardenBuilder(): Garden 10 beds=4
			      gnome: Statue 11 height=2
			      shedBuilder(): Shed 12 shelves=3
			        gardenBuilder(): Garden 13 beds=4
			          gnome: Statue 14 height=2
			"""#,
		)
	}

	/// The mocked type receives a thread-safe builder of itself, which a type beside the place instantiates under the same
	/// label. The mock takes both builders of the place.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLoopTypeInstantiatesBuilderMockedTypeReceivesBesidePlace(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceBesideReceivedBuilderOfMockedType,
			order: order,
			printed: #"""
			Field.mock, cloud 1, 2 in a plain builder, 3 in a thread-safe one: Field 1 name=own
			  cloud: Fog 2 height=1
			  nextFieldBuilder(): Field 3 name=forwarded
			    cloud: Fog 2 again
			    nextFieldBuilder(): Field 4 name=forwarded
			      cloud: Fog 2 again
			      nextFieldBuilder(): Field 5 name=forwarded
			        cloud: Fog 2 again
			      tractorBuilder(): Tractor 6 gears=6
			        cloud: Fog 7 height=3
			    tractorBuilder(): Tractor 8 gears=6
			      cloud: Fog 9 height=3
			      nextFieldBuilder(): Field 10 name=forwarded
			        cloud: Fog 9 again
			  tractorBuilder(): Tractor 11 gears=6
			    cloud: Fog 12 height=3
			    nextFieldBuilder(): Field 13 name=forwarded
			      cloud: Fog 12 again
			      nextFieldBuilder(): Field 14 name=forwarded
			        cloud: Fog 12 again
			      tractorBuilder(): Tractor 15 gears=6
			        cloud: Fog 16 height=3
			"""#,
		)
	}

	/// A library type leaves open a value, a value beneath a thread-safe builder and a builder, in the mock of its own module
	/// and in a public mock of another.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLibraryTypeLeavesOpenPlaceInEachForm(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlacesOfLibraryTypeInEachForm,
			order: order,
			printed: #"""
			Room.mock, rug 1, lamp 2: Room 1 name=room
			  clock: Clock 2 hour=12
			  lamp: Bulb 3 watts=2
			  rugBuilder(): Mat 4 width=1
			  shelfBuilder(): Shelf 5 boards=3
			    clock: Clock 2 again
			    lamp: Bulb 6 watts=2
			Room.mock, clock 3, boards 4: Room 1 name=den
			  clock: Clock 2 hour=3
			  lamp: Bulb 3 watts=2
			  rugBuilder(): Mat 4 width=1
			  shelfBuilder(): Shelf 5 boards=4
			    clock: Clock 2 again
			    lamp: Bulb 6 watts=2
			House.mock, rug 5, lamp 6, 7 in a thread-safe builder: House 1
			  clock: Clock 2 hour=12
			  room: Room 3 name=room
			    clock: Clock 4 hour=12
			    lamp: Bulb 5 watts=6
			    rugBuilder(): Mat 6 width=5
			    shelfBuilder(): Shelf 7 boards=3
			      clock: Clock 4 again
			      lamp: Bulb 8 watts=7
			  spareRoomBuilder(): Room 9 name=room
			    clock: Clock 10 hour=12
			    lamp: Bulb 11 watts=6
			    rugBuilder(): Mat 12 width=5
			    shelfBuilder(): Shelf 13 boards=3
			      clock: Clock 10 again
			      lamp: Bulb 14 watts=7
			"""#,
		)
	}

	/// The types that fill a library type's places build it again, beside a value read only if available.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenFillsBuildLibraryTypeAgainBesidePlace(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceOfLibraryTypeItsFillsBuildAgain,
			order: order,
			printed: #"""
			Cabinet.mock: Cabinet 1 doors=1
			  shelfBuilder(): Shelf 2 ribbon=nil
			    board: Board 3 width=2
			    cover: LiveCover 4
			      shelfBuilder(): AnyShelf 5
			        value: Shelf 6 ribbon=nil
			          board: Board 7 width=2
			          cover: LiveCover 8
			            shelfBuilder(): AnyShelf 9
			              value: Shelf 10 ribbon=nil
			                board: Board 11 width=2
			                cover: LiveCover 12
			          liningBuilder(): LiveLining 13
			    liningBuilder(): LiveLining 14
			      innerShelfBuilder(): Shelf 15 ribbon=nil
			        board: Board 16 width=2
			        cover: LiveCover 17
			Cabinet.mock, ribbon 4, 5 in a thread-safe builder, doors 2: Cabinet 1 doors=2
			  shelfBuilder(): Shelf 2
			    board: Board 3 width=2
			    cover: LiveCover 4
			      shelfBuilder(): AnyShelf 5
			        value: Shelf 6
			          board: Board 7 width=2
			          cover: LiveCover 8
			            shelfBuilder(): AnyShelf 9
			              value: Shelf 10
			                board: Board 11 width=2
			                cover: LiveCover 12
			                ribbon: Silk 13 length=5
			          liningBuilder(): LiveLining 14
			          ribbon: Silk 15 length=5
			    liningBuilder(): LiveLining 16
			      innerShelfBuilder(): Shelf 17
			        board: Board 18 width=2
			        cover: LiveCover 19
			        ribbon: Silk 20 length=5
			    ribbon: Silk 21 length=4
			"""#,
		)
	}

	/// The mock builds a value its type reads only if available where the caller passes none, and hands it to the types that
	/// hold a place.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenMockBuildsValueNoCallerPasses(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceBesideValueMockBuildsWhereNonePassed,
			order: order,
			printed: #"""
			Bench.mock, glue 1: Bench 1
			  drawerBuilder(): Drawer 2
			    glue: Paste 3 grams=1
			    ruler: Ruler 4 length=30
			    tray: Tray 5 slots=5
			      glue: Paste 6 grams=1
			      ruler: Ruler 4 again
			  ruler: Ruler 4 again
			  tray: Tray 5 again
			Bench.mock, glue 2, ruler 40 passed: Bench 1
			  drawerBuilder(): Drawer 2
			    glue: Paste 3 grams=2
			    ruler: Ruler 4 length=40
			    tray: Tray 5 slots=5
			      glue: Paste 6 grams=2
			      ruler: Ruler 4 again
			  ruler: Ruler 4 again
			  tray: Tray 5 again
			"""#,
		)
	}

	/// The mock enters one loop at two of its types, and the way in at the plain builder makes the loop's plain levels too. The
	/// loop's levels are those of both ways in, whichever is declared first.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLoopThatHoldsPlaceIsEnteredAtTwoTypes(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInLoopEnteredAtTwoTypes,
			order: order,
			printed: #"""
			Garden.mock, moss 1 in a plain builder, 2 in a thread-safe one: Garden 1
			  lakeBuilder(): Pond 2
			    fernBuilder(): Fern 3
			      pondBuilder(): Pond 4
			        moss: Tuft 5 height=2
			    moss: Tuft 6 height=1
			  pathBuilder(): Path 7
			    benchBuilder(): Bench 8
			      fern: Fern 9
			        pondBuilder(): Pond 10
			          moss: Tuft 11 height=2
			Garden.mock, moss 3 from the levels a caller hands: Garden 1
			  lakeBuilder(): Pond 2 moss=nil
			    fernBuilder(): Fern 3
			      pondBuilder(): Pond 4
			        moss: Tuft 5 height=3
			  pathBuilder(): Path 6
			    benchBuilder(): Bench 7
			      fern: Fern 8
			        pondBuilder(): Pond 9
			          moss: Tuft 10 height=3
			"""#,
		)
	}

	/// A loop of plain builders holds a place, and the mocked type enters the loop through a thread-safe lazy value at each of
	/// its types. The rounds beneath those take the thread-safe builder, and those beneath a plain lazy value the plain one.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLazyValuesEnterPlainLoopThatHoldsPlace(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInPlainLoopEnteredLazily,
			order: order,
			printed: """
			thread-safe thread-safe thread-safe
			thread-safe thread-safe thread-safe
			plain plain plain
			""",
		)
	}

	/// A test may set only one of a place’s two builders: each reads it in every round, or in none.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsBuilderHandedInAloneInEveryRound_whenLoopStandsBesideThreadSafeBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInPlainLoopBesideThreadSafeBuilder,
			order: order,
			printed: """
			plain, loader: plain plain plain plain
			plain, preview: nil nil nil nil
			thread-safe, loader: nil nil nil nil
			thread-safe, preview: thread-safe thread-safe thread-safe thread-safe
			both, loader: plain plain plain plain
			both, preview: thread-safe thread-safe thread-safe thread-safe
			""",
		)
	}

	/// The values that the mocked type hands down the loop reach every round beside each of the two builders.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsBuilderHandedInAloneInEveryRound_whenLoopBesideThreadSafeBuilderReadsValuesOfMockedType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInPlainLoopBesideThreadSafeBuilderAndValues,
			order: order,
			printed: """
			plain, loader: plain plain plain plain
			plain, preview: nil nil nil nil
			thread-safe, loader: nil nil nil nil
			thread-safe, preview: thread-safe thread-safe thread-safe thread-safe
			both, loader: plain plain plain plain
			both, preview: thread-safe thread-safe thread-safe thread-safe
			""",
		)
	}

	/// A type between the mocked type and the loop changes nothing, though the place of the loop’s type is handed a value of
	/// that type where it declares its thread-safe builder first.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsBuilderHandedInAloneInEveryRound_whenTypeBeneathMockedTypeHoldsLoopBesideThreadSafeBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInPlainLoopBeneathTypeBesideThreadSafeBuilder,
			order: order,
			printed: """
			plain, loader: plain plain plain plain
			plain, preview: nil nil nil nil
			thread-safe, loader: nil nil nil nil
			thread-safe, preview: thread-safe thread-safe thread-safe thread-safe
			both, loader: plain plain plain plain
			both, preview: thread-safe thread-safe thread-safe thread-safe
			""",
		)
	}

	/// Each way into the loop reads the builder handed in alone, whichever of the loop’s two types the way opens first.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsBuilderHandedInAloneInEveryRound_whenTypeBeneathMockedTypeOpensBothTypesOfTheLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInPlainLoopEnteredAtBothTypesBeneathMockedType,
			order: order,
			printed: """
			plain, page: plain plain plain plain
			plain, loader: plain plain plain plain
			plain, preview: nil nil nil nil
			thread-safe, page: nil nil nil nil
			thread-safe, loader: nil nil nil nil
			thread-safe, preview: thread-safe thread-safe thread-safe thread-safe
			both, page: plain plain plain plain
			both, loader: plain plain plain plain
			both, preview: thread-safe thread-safe thread-safe thread-safe
			""",
		)
	}

	/// What stands beneath the loop’s thread-safe builder reads the thread-safe builder of the place, whichever property the
	/// mocked type declares first.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsThreadSafeBuilder_whenLoopEnteredByPlainBuilderClosesByThreadSafeOne(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInLoopClosedByThreadSafeBuilder,
			order: order,
			printed: """
			cover: plain thread-safe thread-safe thread-safe
			loader: thread-safe thread-safe thread-safe thread-safe
			""",
		)
	}

	/// The mocked type calls one of two public mocks that fill each other’s places itself. What the fills read there is what
	/// the mocked type builds, whichever call the module meets first.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsFillItsOwnValue_whenPublicMocksFillEachOthersPlaces(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publicMocksFillingEachOtherAroundRead(mockedTypeBuildsValue: true),
			order: order,
			printed: """
			nothing set, room: 1 1 1
			nothing set, window: 1 1 1
			set, room: 1 1 1
			set, window: 5 5 5
			""",
		)
	}

	/// Where the mocked type builds no such value, `mock()` takes it as a parameter.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesValueThatFillReads_whenPublicMocksFillEachOthersPlaces(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publicMocksFillingEachOtherAroundRead(mockedTypeBuildsValue: false),
			order: order,
			printed: """
			nothing set, room: 1 1 1
			nothing set, window: nil nil nil
			set, room: 1 1 1
			set, window: 5 5 5
			""",
		)
	}

	/// The fill calls a public mock the mocked type doesn’t call itself. The published builder still leads to its place, in
	/// every round.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsPublishedBuilderInEveryRound_whenFillCallsPublicMockThatMockedTypeDoesNotCall(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceBesideFillCallingAnotherPublicMock(hasTwoPlacesPerCall: false),
			order: order,
			printed: """
			lamp: 1 2 3
			""",
		)
	}

	/// Each call holds the filled place twice, and one function builds what fills both. A call in the fill passes that
	/// function on.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsPublishedBuilderInEveryRound_whenFillOfTwoPlacesCallsAnotherPublicMock(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceBesideFillCallingAnotherPublicMock(hasTwoPlacesPerCall: true),
			order: order,
			printed: """
			lamp: 1 2 3 4 5 6
			desk: 8 9 10 11 12 13
			""",
		)
	}

	/// The loop’s thread-safe way makes its functions thread-safe, so its plain way reads the thread-safe builder too.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsThreadSafeBuilderFromSecondRound_whenLoopHasPlainAndThreadSafeWay(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInLoopWithPlainAndThreadSafeWay,
			order: order,
			printed: """
			archive: plain thread-safe thread-safe thread-safe
			preview: thread-safe thread-safe thread-safe thread-safe
			""",
		)
	}

	/// Each round’s place is filled by its own round’s level. The drawer’s function, which is `@Sendable`, once went around the loop to
	/// the next round’s level, so that every place was told a round too many.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_fillsPlaceByItsOwnRoundsLevel_whenLoopWithSendableWayIsEnteredAtTwoTypes(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInLoopOfBoothsEnteredAtTwoTypes,
			order: order,
			printed: """
			booths: round 1, round 2, round 3, round 4
			desks: round 1, round 2, round 3, round 4
			""",
		)
	}

	/// The tour builds its crew again only if available, and its bulb’s place is told that crew. The mock’s own crew once was asked for
	/// instead, which isn’t there yet while the mock builds it, so the code handed a `nil` that Swift refuses.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEveryRound_whenTypeOfItsLoopBuildsReceivedValueAgainOnlyIfAvailable(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceBeneathValueBuiltAgainOnlyIfAvailable,
			order: order,
			printed: #"""
			Stage.mock, bulbs 5 and 6: Stage 1
			  crew: Crew 2
			    tourBuilder(): Tour 3
			      hands: Crew 4
			        tourBuilder(): Tour 5
			          hands: Crew 6
			            tourBuilder(): Tour 7
			              hands: Crew 8
			              stage: Stage 9
			                crew: Crew 8 again
			                spotlight: Spotlight 10
			                  bulb: Bulb 11 watts=6
			          stage: Stage 12
			            crew: Crew 6 again
			            crewBuilder(): Crew 13
			            spotlight: Spotlight 14
			              bulb: Bulb 15 watts=6
			      stage: Stage 16
			        crew: Crew 4 again
			        crewBuilder(): Crew 17
			          tourBuilder(): Tour 18
			            hands: Crew 19
			            stage: Stage 20
			              crew: Crew 19 again
			              spotlight: Spotlight 21
			                bulb: Bulb 22 watts=6
			        spotlight: Spotlight 23
			          bulb: Bulb 24 watts=6
			  crewBuilder(): Crew 25
			    tourBuilder(): Tour 26
			      hands: Crew 27
			        tourBuilder(): Tour 28
			          hands: Crew 29
			          stage: Stage 30
			            crew: Crew 29 again
			            spotlight: Spotlight 31
			              bulb: Bulb 32 watts=6
			      stage: Stage 33
			        crew: Crew 27 again
			        crewBuilder(): Crew 34
			        spotlight: Spotlight 35
			          bulb: Bulb 36 watts=6
			  spotlight: Spotlight 37
			    bulb: Bulb 38 watts=5
			"""#,
		)
	}

	/// The mocked type stands in its loop itself, which a plain way and a thread-safe one lead around. The plain builder fills
	/// the mocked type’s own place alone, and the thread-safe one every other, as with SafeDI 2.4.6. A running app of these
	/// types reads the plain one for the first child too; making a mock do so is item 132 of the list of work after SafeDI
	/// 2.4.7.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsPlainBuilderAtItsOwnPlaceAlone_whenMockedTypeIsInLoopWithPlainAndThreadSafeWay(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInPlainAndThreadSafeWayAroundMockedType,
			order: order,
			printed: """
			desks: plain thread-safe thread-safe thread-safe thread-safe thread-safe
			twins: plain thread-safe thread-safe thread-safe
			""",
		)
	}

	/// Two types of a loop each build the mocked type again. Each of those halls takes the builder of its own position in every
	/// round, not the one of the other hall, which is of the same type.
	@Test(arguments: ["Instantiator", "SendableInstantiator"], MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsBuilderOfItsOwnPosition_whenTwoTypesOfLoopHoldMockedType(builder: String, order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceOfMockedTypeHeldByTwoTypesOfItsLoop(builder: builder),
			order: order,
			printed: """
			mock: the mock’s
			round 1: a room’s hall’s and a nook’s hall’s
			round 2: a room’s hall’s and a nook’s hall’s
			round 3: a room’s hall’s and a nook’s hall’s
			""",
		)
	}

	/// `Hall` reaches its child `Room` by a member that takes no value in one property order and one in the other. A mock reads
	/// the thread-safe builder in both, as SafeDI 2.4.6’s does; a running app of these types reads the plain one first.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsThreadSafeBuilderAlone_whenPlaceStandsTwoTypesBeneathMockedTypeInItsLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceTwoTypesBeneathMockedTypeInThreadSafeLoop,
			order: order,
			printed: """
			neither: nil nil nil
			plain alone: nil nil nil
			thread-safe alone: thread-safe thread-safe thread-safe
			both: thread-safe thread-safe thread-safe
			""",
		)
	}

	/// `mock()` takes the place’s plain builder in either property order, as SafeDI 2.4.6’s does, though only `@Sendable` code
	/// builds the type that holds the place, which never reads it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesPlainBuilder_whenPlaceIsReachedByThreadSafeBuilderAlone(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInTypeReachedByThreadSafeBuilderAlone,
			order: order,
			printed: """
			neither: nil nil nil
			plain alone: nil nil nil
			thread-safe alone: thread-safe thread-safe thread-safe
			both: thread-safe thread-safe thread-safe
			""",
		)
	}

	/// The mocked type’s own property is no declaration of the value, so the builder of what nothing provides gets the lamp made
	/// for the room. The mock was once refused, since that lamp counted as one that may be `nil`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases, [
		(receivedType: "Instantiator<Lamp>?", readType: "Lamp?", lampRead: "lamp?.number"),
		(receivedType: "Candle?", readType: "Lamp?", lampRead: "lamp?.number"),
		(receivedType: "Instantiator<Lamp>?", readType: "LazilyInstantiated<Lamp>?", lampRead: "lamp?.instance.number"),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPlaceValueMadeForTypeBeneath_whenMockedTypeReceivesItsLabelInAnotherFormOnlyIfAvailable(order: MockLibraryTypesApplication.PropertyOrder, forms: (receivedType: String, readType: String, lampRead: String)) async throws {
		try await expectPrint(
			of: .publishedPlaceBesideLabelReceivedInTwoForms(receivedType: forms.receivedType, readType: forms.readType, lampRead: forms.lampRead),
			order: order,
			printed: """
			Porch.mock: room 7, motor 1, porch’s own nil
			Porch.mock, lamp 5: room 5, motor 1, porch’s own nil
			House.mock: room 7, motor 7, porch’s own nil
			House.mock, lamp 6: room 6, motor 6, porch’s own nil
			""",
		)
	}

	/// Each override arrives where its value is read, whether the others are set or not.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsEachOverride_whenMockedTypeReceivesItsLabelInAnotherFormOnlyIfAvailable(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceBesideLabelReceivedInTwoFormsWithEachOverride,
			order: order,
			printed: """
			Porch.mock, lamp: room 5, motor 1
			Porch.mock, room: room 8, motor 1
			Porch.mock, all: room 8, motor 1
			House.mock, lamp: room 5, motor 5
			House.mock, room: room 8, motor 7
			House.mock, motor: room 7, motor 9
			House.mock, lamp and room: room 8, motor 5
			House.mock, all: room 8, motor 9
			""",
		)
	}

	/// The place gets the value made for the type beneath for each of two labels, and an override of one label leaves the other’s
	/// value alone.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsPlaceBothValues_whenMockedTypeReceivesTwoLabelsInOtherFormsThanTypeBeneath(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceBesideTwoLabelsReceivedInTwoForms,
			order: order,
			printed: """
			Porch.mock: room [7, 8], motor [1], porch’s own nil nil
			Porch.mock, wick 5: room [7, 5], motor [1], porch’s own nil nil
			House.mock: room [7, 8], motor [7, 8], porch’s own nil nil
			House.mock, lamp 6: room [6, 8], motor [6, 8], porch’s own nil nil
			""",
		)
	}

	/// The lamp behind a lazy value that may be missing is never read by value, so a type that takes the lamp by value, only if
	/// available, gets `nil` in an app, and in the mock too. The mock was once refused where it hands the place the lazy value.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases, [
		(reader: MockLibraryTypesApplication.LampReader.mockedType, lamps: "porch nil, porch.room lamp"),
		(reader: MockLibraryTypesApplication.LampReader.typeBeneath, lamps: "porch nil, porch.room lamp, porch.nook nil"),
		(reader: MockLibraryTypesApplication.LampReader.typeBeneathBesideThreadSafeLazyValue, lamps: "porch nil, porch.room lamp, porch.nook nil"),
		(reader: MockLibraryTypesApplication.LampReader.typeBeneathBesidePlaceUnderCandle, lamps: "porch nil, porch.room lamp, porch.nook nil"),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNilAsAppDoes_whenTypeReadsInstanceOfLazyValueThatMayBeMissingBesidePlace(order: MockLibraryTypesApplication.PropertyOrder, types: (reader: MockLibraryTypesApplication.LampReader, lamps: String)) async throws {
		try await expectPrint(
			of: .publishedPlaceBesideLazyValueThatMayBeMissing(readBy: types.reader),
			order: order,
			printed: """
			mock: \(types.lamps)
			app: \(types.lamps)
			""",
		)
	}

	/// No app can build these types, and their mock hands on `nil` for the lamp’s instance all the same.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases, [
		(reader: MockLibraryTypesApplication.LampReader.typeBeneathBesideSecondLabel, lamps: "porch nil, porch.room lamp, porch.nook nil"),
		(reader: MockLibraryTypesApplication.LampReader.typeBeneathBesideBuilder, lamps: "porch nil, porch.room lamp, porch.attic lamp, porch.nook nil"),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNilForInstanceOfLazyValueThatMayBeMissing_whenAnotherTypeRequiresBuilderOfItsLabel(order: MockLibraryTypesApplication.PropertyOrder, types: (reader: MockLibraryTypesApplication.LampReader, lamps: String)) async throws {
		try await expectPrint(
			of: .publishedPlaceBesideLazyValueThatMayBeMissing(readBy: types.reader),
			order: order,
			printed: "mock: \(types.lamps)",
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A later round holds no value of the first round’s: a builder of it that a test keeps lets go of the objects that only
	/// the first round holds.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_releasesObjectOfFirstRound_whenTestKeepsBuilderOfLaterRound(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publishedPlaceInLoopBesideValueOfFirstRound,
			order: order,
			printed: """
			first round’s lantern: released
			later round’s harbor: Dock
			""",
		)
	}

	/// Expects `application`, with each type's properties in `order`, to print `expected`.
	private mutating func expectPrint(of application: MockLibraryTypesApplication, order: MockLibraryTypesApplication.PropertyOrder, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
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
