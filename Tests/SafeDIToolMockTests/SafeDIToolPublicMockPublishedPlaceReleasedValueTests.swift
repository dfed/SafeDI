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
/// compared with 2.4.6's, which is written in the test and is the same in both orders of each type's properties. No test
/// reads the generator's own text. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and every test passes without
/// judging.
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
		try await expectReleasedPrint(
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
		try await expectReleasedPrint(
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
		try await expectReleasedPrint(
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
		try await expectReleasedPrint(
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
		try await expectReleasedPrint(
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

	/// A loop holds a place in both of its types, beside another loop. A later round keeps the builder the first round opened.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLoopHoldsPlaceTwiceBesideAnotherLoop(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		// The generator refuses this mock until modules with places are generated from type bodies.
		try await withKnownIssue {
			try await expectReleasedPrint(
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
				three rounds open 4 builders of a list and 1 of a sailor
				"""#,
			)
		}
	}

	/// Another module fills a place that receives a builder of the loop, whichever of two public mocks sorts first.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases, ["Album", "Zine"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenAnotherPublicMockReachesPlaceBesideLoopClosingBuilder(order: MockLibraryTypesApplication.PropertyOrder, otherMock: String) async throws {
		try await expectReleasedPrint(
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

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `application`, with each type's properties in `order`, to print `expected`.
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
