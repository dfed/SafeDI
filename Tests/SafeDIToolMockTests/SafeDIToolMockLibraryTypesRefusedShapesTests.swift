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

/// The apps of one or two modules whose mocks 2.4.6 generates and the code before 2.4.7's new mock code refuses, crashes
/// on or, in one, builds with a wrong value, one for each reason, where the mocks build library types or types of another
/// module inline. Each is judged as in `SafeDIToolMockLibraryTypesReleasedValueTests`: by the values its mocks hold with
/// published 2.4.6's code.
@Suite(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"))
struct SafeDIToolMockLibraryTypesRefusedShapesTests: ~Copyable {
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

	/// A loop through a library type of another module beneath a thread-safe builder. Refused before as `notLaidOut`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLoopThroughOtherModulesLibraryTypeStandsBeneathThreadSafeBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .loopBeneathThreadSafeBuilder,
			order: order,
			printed: #"""
			Bar.mock: Bar 1 name=bar
			  lobbyBuilder(): Lobby 2 name=lobby
			    menuBuilder(): Menu 3 name=menu
			      tableBuilder(): Table 4 name=table
			    tableBuilder(): Table 5 name=table
			      menuBuilder(): Menu 6 name=menu
			Bar.mock, lobby L, menu M, table T: Bar 1 name=bar
			  lobbyBuilder(): Lobby 2 name=L
			    menuBuilder(): Menu 3 name=M
			      tableBuilder(): Table 4 name=T
			    tableBuilder(): Table 5 name=T
			      menuBuilder(): Menu 6 name=M
			Cafe.mock, built lobby's menu B, lobby's menu A: Cafe 1 name=cafe
			  lobby: Lobby 2 name=lobby
			    menuBuilder(): Menu 3 name=A
			      tableBuilder(): Table 4 name=table
			        menuBuilder(): Menu 5 name=A
			    tableBuilder(): Table 6 name=table
			      menuBuilder(): Menu 7 name=A
			        tableBuilder(): Table 8 name=table
			  lobbyBuilder(): Lobby 9 name=lobby
			    menuBuilder(): Menu 10 name=B
			      tableBuilder(): Table 11 name=table
			    tableBuilder(): Table 12 name=table
			      menuBuilder(): Menu 13 name=B
			"""#,
		)
	}

	/// A type of another module builds itself, lazily and through a thread-safe builder. Refused before as `sendable`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenOtherModulesTypeBuildsItselfLazilyAndThreadSafe(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .otherModuleTypeThatBuildsItself,
			order: order,
			printed: #"""
			Lobby.mock: Lobby 1 name=lobby
			  cafeBuilder(): Cafe 2 name=cafe
			    cafeBuilder(): Cafe 3 name=cafe
			      cafeBuilder(): Cafe 4 name=cafe
			      dishBuilder(): Menu 5 name=menu
			    dishBuilder(): Menu 6 name=menu
			      menuBuilder(): Menu 7 name=menu
			  menu(): Menu 8 name=menu
			    menuBuilder(): Menu 9 name=menu
			      menuBuilder(): Menu 10 name=menu
			Lobby.mock, menu M, cafe C, its dish D: Lobby 1 name=L
			  cafeBuilder(): Cafe 2 name=C
			    cafeBuilder(): Cafe 3 name=C
			      cafeBuilder(): Cafe 4 name=C
			      dishBuilder(): Menu 5 name=D
			    dishBuilder(): Menu 6 name=D
			      menuBuilder(): Menu 7 name=D
			  menu(): Menu 8 name=M
			    menuBuilder(): Menu 9 name=M
			      menuBuilder(): Menu 10 name=M
			"""#,
		)
	}

	/// A library type’s public mock receives a thread-safe builder of the type itself. Refused before as `publicMockForm`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLibraryTypesPublicMockReceivesThreadSafeBuilderOfItself(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicLibraryMockReceivesBuilderOfItself,
			order: order,
			printed: #"""
			Lobby.mock: Lobby 1 name=lobby
			  lobbyBuilder(): Lobby 2 name=lobby
			    lobbyBuilder(): Lobby 3 name=lobby
			      lobbyBuilder(): Lobby 4 name=lobby
			      menuBuilder(): Menu 5 name=menu
			    menuBuilder(): Menu 6 name=menu
			      dishBuilder(): Dish 7 name=dish
			  menuBuilder(): Menu 8 name=menu
			    dishBuilder(): Dish 9 name=dish
			Lobby.mock, name L, menu M, dish D: Lobby 1 name=L
			  lobbyBuilder(): Lobby 2 name=lobby
			    lobbyBuilder(): Lobby 3 name=lobby
			      lobbyBuilder(): Lobby 4 name=lobby
			      menuBuilder(): Menu 5 name=menu
			    menuBuilder(): Menu 6 name=menu
			      dishBuilder(): Dish 7 name=dish
			  menuBuilder(): Menu 8 name=M
			    dishBuilder(): Dish 9 name=D
			lobby's builder: passed
			"""#,
		)
	}

	/// A public mock stands above a thread-safe loop of a library type. The generator crashed on it before.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenPublicMockStandsAboveThreadSafeLoopOfLibraryType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicMockAboveThreadSafeLoop,
			order: order,
			printed: #"""
			Cafe.mock: Cafe 1 name=cafe
			  lobby: Lobby 2 name=lobby
			    menuBuilder(): Menu 3 name=menu
			      tableBuilder(): Table 4 name=table
			        menuBuilder(): Menu 5 name=menu
			    tableBuilder(): Table 6 name=table
			      menuBuilder(): Menu 7 name=menu
			        tableBuilder(): Table 8 name=table
			Cafe.mock, lobby L, menu M, table T: Cafe 1 name=C
			  lobby: Lobby 2 name=L
			    menuBuilder(): Menu 3 name=M
			      tableBuilder(): Table 4 name=T
			        menuBuilder(): Menu 5 name=M
			    tableBuilder(): Table 6 name=T
			      menuBuilder(): Menu 7 name=M
			        tableBuilder(): Table 8 name=T
			Lobby.mock, menu M: Lobby 1 name=L
			  menuBuilder(): Menu 2 name=M
			    tableBuilder(): Table 3 name=table
			      menuBuilder(): Menu 4 name=M
			  tableBuilder(): Table 5 name=table
			    menuBuilder(): Menu 6 name=M
			      tableBuilder(): Table 7 name=table
			"""#,
		)
	}

	/// An actor’s mock builds a plain builder in a module that declares a library type. Refused before as `mockActor`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenMockedActorBuildsPlainBuilderInModuleWithLibraryType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .actorBuildsPlainBuilder,
			order: order,
			printed: #"""
			Lamp.mock: Lamp 1 name=lamp
			  lampBuilder(): Lamp 2 name=lamp
			    lampBuilder(): Lamp 3 name=lamp
			      lobby: Lobby 4 name=lobby
			    lobby: Lobby 5 name=lobby
			      tableBuilder(): Table 6 name=table
			    tableBuilder(): Table 7 name=table
			  lobby: Lobby 8 name=lobby
			    tableBuilder(): Table 9 name=table
			      menuBuilder(): Menu 10 name=menu
			  tableBuilder(): Table 11 name=table
			    menuBuilder(): Menu 12 name=menu
			Lamp.mock, table T, its menu M: Lamp 1 name=L
			  lampBuilder(): Lamp 2 name=lamp
			    lampBuilder(): Lamp 3 name=lamp
			      lobby: Lobby 4 name=lobby
			    lobby: Lobby 5 name=lobby
			      tableBuilder(): Table 6 name=table
			    tableBuilder(): Table 7 name=table
			  lobby: Lobby 8 name=lobby
			    tableBuilder(): Table 9 name=table
			      menuBuilder(): Menu 10 name=menu
			  tableBuilder(): Table 11 name=T
			    menuBuilder(): Menu 12 name=M
			"""#,
		)
	}

	/// A library type’s loop builds one member through a plain and through a thread-safe builder. Refused before as
	/// `cycleMemberBuiltTwoWays`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenMemberOfLibraryTypesLoopIsBuiltTwoWays(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .loopMemberBuiltTwoWays,
			order: order,
			printed: #"""
			Lamp.mock: Lamp 1 name=lamp
			  lobbyBuilder(): Lobby 2 name=lobby
			    lampMaker(): Lamp 3 name=lamp
			      lobbyBuilder(): Lobby 4 name=lobby
			      menuMaker(): Menu 5 name=menu
			  menuMaker(): Menu 6 name=menu
			    lobbyMaker(): Lobby 7 name=lobby
			      lampMaker(): Lamp 8 name=lamp
			    menuBuilder(): Menu 9 name=menu
			      lobbyMaker(): Lobby 10 name=lobby
			      menuBuilder(): Menu 11 name=menu
			      tableBuilder(): Table 12 name=table
			    tableBuilder(): Table 13 name=table
			      menuBuilder(): Menu 14 name=menu
			Lamp.mock, menu M: Lamp 1 name=L
			  lobbyBuilder(): Lobby 2 name=lobby
			    lampMaker(): Lamp 3 name=lamp
			      lobbyBuilder(): Lobby 4 name=lobby
			      menuMaker(): Menu 5 name=menu
			  menuMaker(): Menu 6 name=M
			    lobbyMaker(): Lobby 7 name=lobby
			      lampMaker(): Lamp 8 name=lamp
			    menuBuilder(): Menu 9 name=M
			      lobbyMaker(): Lobby 10 name=lobby
			      menuBuilder(): Menu 11 name=M
			      tableBuilder(): Table 12 name=table
			    tableBuilder(): Table 13 name=table
			      menuBuilder(): Menu 14 name=menu
			"""#,
		)
	}

	/// A library type receives the builder of itself, with a forwarded value and a value nobody provides. Refused before as
	/// `builderLoop`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenLibraryTypeReceivesBuilderOfItself(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .libraryTypeReceivesBuilderOfItself,
			order: order,
			printed: #"""
			Detail.mock: Detail 1 name=detail spotting=nil title=first
			  badge: Badge 2 count=1 title=first
			  detailBuilder(): Detail 3 name=detail spotting=nil title=forwarded
			    badge: Badge 4 count=1 title=forwarded
			    detailBuilder(): Detail 5 name=detail spotting=nil title=forwarded
			      badge: Badge 6 count=1 title=forwarded
			      detailBuilder(): Detail 7 name=detail spotting=nil title=forwarded
			        badge: Badge 8 count=1 title=forwarded
			Detail.mock, name D, badge 5, spot S: Detail 1 name=D title=first
			  badge: Badge 2 count=5 title=first
			  detailBuilder(): Detail 3 name=detail title=forwarded
			    badge: Badge 4 count=1 title=forwarded
			    detailBuilder(): Detail 5 name=detail title=forwarded
			      badge: Badge 6 count=1 title=forwarded
			      detailBuilder(): Detail 7 name=detail title=forwarded
			        badge: Badge 8 count=1 title=forwarded
			        spotting: Spot 9 mark=S
			      spotting: Spot 9 again
			    spotting: Spot 9 again
			  spotting: Spot 9 again
			"""#,
		)
	}

	/// A type reads a value only if available and is reached on one route that provides it and on one that does not. Refused
	/// before as `onlyIfAvailableAnsweredApart`.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_holdsReleasedValues_whenOptionalReadIsAnsweredOnOneRouteOnly(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .optionalReadAnsweredOnOneRouteOnly,
			order: order,
			printed: #"""
			Cafe.mock: Cafe 1 name=cafe
			  lobby: Lobby 2 name=lobby
			    lampBuilder(): Lamp 3 name=lamp
			      shadeBuilder(): Shade 4 name=shade
			        clipBuilder(): Clip 5 name=clip
			          chair: Chair 6 name=chair table=nil
			    lateTable(): Table 7 name=table
			      chairBuilder(): Chair 8 name=chair table=nil
			      menuBuilder(): Menu 9 name=menu
			        table: Table 10 name=table
			          chairBuilder(): Chair 11 name=chair table=nil
			          menuBuilder(): Menu 12 name=menu
			            table: Table 13 name=table
			              chairBuilder(): Chair 14 name=chair table=nil
			              menuBuilder(): Menu 15 name=menu
			                table: Table 16 name=table
			Cafe.mock, table T, its chair C, lamp L: Cafe 1 name=R
			  lobby: Lobby 2 name=lobby
			    lampBuilder(): Lamp 3 name=L
			      shadeBuilder(): Shade 4 name=shade
			        clipBuilder(): Clip 5 name=clip
			          chair: Chair 6 name=chair table=nil
			    lateTable(): Table 7 name=T
			      chairBuilder(): Chair 8 name=C table=nil
			      menuBuilder(): Menu 9 name=menu
			        table: Table 10 name=T
			          chairBuilder(): Chair 11 name=C table=nil
			          menuBuilder(): Menu 12 name=menu
			            table: Table 13 name=T
			              chairBuilder(): Chair 14 name=C table=nil
			              menuBuilder(): Menu 15 name=menu
			                table: Table 16 name=T
			"""#,
		)
	}

	/// One value `mock()` offers is read by nothing, as with 2.4.6; another reaches its reader.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsValueToItsReader_whenMockAlsoOffersValueNothingReads(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .optionalReadBesideValueNothingReads,
			order: order,
			printed: #"""
			Cafe.mock: Cafe 1 name=cafe
			  lobby: Lobby 2 name=lobby
			    lampBuilder(): Lamp 3 bulb=nil name=lamp
			      chair: Chair 4 name=chair table=nil
			    lateTable(): Table 5 name=table
			      chairBuilder(): Chair 6 name=chair table=nil
			      menuBuilder(): Menu 7 name=menu
			        table: Table 8 name=table
			Cafe.mock, bulb B: Cafe 1 name=cafe
			  lobby: Lobby 2 name=lobby
			    lampBuilder(): Lamp 3 name=lamp
			      bulb: Bulb 4 name=B
			      chair: Chair 5 name=chair table=nil
			    lateTable(): Table 6 name=table
			      chairBuilder(): Chair 7 name=chair table=nil
			      menuBuilder(): Menu 8 name=menu
			        table: Table 9 name=table
			"""#,
		)
	}

	/// A library type’s public mock is passed a builder that a type of its loop also builds, nearer to the reader. Before, the
	/// reader silently held the passed builder’s row.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsStoresOwnRow_whenLibraryTypesPublicMockIsPassedBuilderItsLoopBuildsNearer(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedPrint(
			of: .publicLibraryMockPassedBuilder,
			order: order,
			printed: #"""
			Panel.mock: Panel 1 name=panel
			  cellBuilder(): Cell 2 name=cell
			    rowBuilder(): Row 3 name=row
			      cellBuilder(): Cell 4 name=cell
			  rowBuilder(): Row 5 name=row
			    cellBuilder(): Cell 6 name=cell
			      rowBuilder(): Row 7 name=row
			  store(): Store 8 name=store
			    cellBuilder(): Cell 9 name=cell
			      rowBuilder(): Row 10 name=row
			    rowBuilder(): Row 11 name=row
			      cellBuilder(): Cell 12 name=cell
			panel's row: passed
			cell's row: passed
			store's row: own
			store's cell's row: own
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
}
