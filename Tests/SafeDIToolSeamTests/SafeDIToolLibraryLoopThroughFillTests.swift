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

/// `Board`, a library type of another module, leaves `row` open, which `Page` of `Hall`’s module fills. `Page` builds a type
/// of `Hall`’s loop again, so the loop has a way round through the fill besides its own. `Stamp`, which only the app builds
/// for the place `mark` of a type in the loop, reads the `Title` that the loop declares again. Each app hands every round
/// what the same types in one module do.
struct SafeDIToolLibraryLoopThroughFillTests: ~Copyable {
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

	@Test(arguments: Loop.apps, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundWhatOneModuleDoes_whenLoopHasSeveralWaysRound(loop: Loop, reversed: Bool) async throws {
		try await expectWhatOneModuleBuilds(loop.app(declaringStampInHalls: false), of: loop, reversed: reversed)
	}

	/// A type that holds what `Hall`’s caller builds for `mark` is built again beneath the fill, where a type on the way has
	/// declared the `title` it reads anew.
	@Test(arguments: RefusedLoop.all)
	mutating func generate_throwsUnreachableOpenPlace_whenLoopThroughFillMakesTheTitleOfThePlaceAnew(refused: RefusedLoop) async {
		let modules = refused.loop.app(declaringStampInHalls: false).modules(reversed: refused.reversed)
		await assertThrowsMultiModuleError(inModule: "Halls", diagnostics: { fixtures in
			"""
			\(fixtures["Halls"]!["Halls.swift"]):\(refused.line):2: error: SafeDI cannot hand every `\(refused.owner)` in `Hall`’s dependency tree what the caller of `Hall` builds for `mark: any Mark`: the tree builds `\(refused.owner)` again through another library type, and what is built for it there would be handed a value from before that, instead of the one built anew on the way. To fix this, declare an @Instantiable type that fulfills `Mark` in module `Halls` or a module it lists among its SafeDI dependencies, so `Hall`’s tree builds it. If another module declares that type now, move it there instead of adding a second one.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Two of those loops have a way round that hands the place the right title where the properties are declared in reverse.
	@Test(arguments: [Loop.enteringTwiceFromPage, Loop.holdingTwoBoards])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundWhatOneModuleDoes_whenLoopThatMakesTheTitleAnewIsDeclaredInReverse(loop: Loop) async throws {
		try await expectWhatOneModuleBuilds(loop.app(declaringStampInHalls: false), of: loop, reversed: true)
	}

	/// The advice of `generate_throwsUnreachableOpenPlace_whenLoopThroughFillMakesTheTitleOfThePlaceAnew`, followed.
	@Test(arguments: Loop.appsMakingTitleAnew, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundWhatOneModuleDoes_whenTypeOfThePlaceMovesIntoTheLibrary(loop: Loop, reversed: Bool) async throws {
		try await expectWhatOneModuleBuilds(loop.app(declaringStampInHalls: true), of: loop, reversed: reversed)
	}

	// MARK: Apps

	/// One app of the loop.
	struct Loop: Sendable, CustomTestStringConvertible {
		let testDescription: String
		/// The types of `Hall`’s module, each with the declarations of its properties.
		let types: [(name: String, declarations: [String])]
		/// Whether `Board` receives the `title`, and hands it on to `Page`.
		let boardReceivesTitle: Bool
		var stampReceivesTitleOnlyIfAvailable = false
		/// The ways from `hall` to the owners of a `mark`, by each way round the loop, or none where the whole app is compared.
		var ways = [String]()

		/// `Shelf` is built by itself, by `Aisle`, and by `Floor`, which declares a `title` as `Aisle` does.
		static let declaringTitleOnTwoWays = Loop(
			testDescription: "title declared on two ways round",
			types: [
				("Shelf", ["@Instantiated public let open0: Instantiator<Shelf>", "@Instantiated public let mark: any Mark", "@Instantiated public let next: Aisle", "@Received public let title: Title"]),
				("Aisle", ["@Instantiated public let open0: Instantiator<Shelf>", "@Instantiated public let next: Instantiator<Floor>", "@Instantiated public let title: Title"]),
				("Floor", ["@Instantiated public let open2: Instantiator<Floor>", "@Instantiated public let title: Title", "@Instantiated public let next: Shelf"]),
				("Hall", ["@Instantiated public let entry0: Aisle"]),
			],
			boardReceivesTitle: false,
			ways: [
				"hall.entry0.open0.instantiate()",
				"hall.entry0.open0.instantiate().open0.instantiate()",
				"hall.entry0.open0.instantiate().next.open0.instantiate()",
				"hall.entry0.next.instantiate().next",
				"hall.entry0.next.instantiate().next.open0.instantiate()",
				"hall.entry0.next.instantiate().next.next.open0.instantiate()",
				"hall.entry0.next.instantiate().open2.instantiate().next",
				"hall.entry0.next.instantiate().open2.instantiate().next.open0.instantiate().next.next.instantiate().next",
			],
		)

		/// `Page` builds an `Aisle`, which declares a `title` and builds the `Floor` whose fill it is beneath.
		static let declaringTitleBeneathFill = Loop(
			testDescription: "title declared beneath the fill",
			types: [
				("Shelf", ["@Instantiated public let mark: any Mark", "@Received public let title: Title", "@Instantiated public let open2: Instantiator<Floor>"]),
				("Aisle", ["@Instantiated public let next: Floor", "@Instantiated public let title: Title"]),
				("Floor", ["@Instantiated public let title: Title", "@Instantiated public let next: Shelf", "@Instantiated public let board: Instantiator<Board>"]),
				("Page", ["@Instantiated public let back0: Aisle"]),
				("Hall", ["@Instantiated public let entry0: Floor"]),
			],
			boardReceivesTitle: false,
			ways: [
				"hall.entry0.next",
				"hall.entry0.next.open2.instantiate().next",
				"(hall.entry0.board.instantiate().row as! Page).back0.next.next",
				"((hall.entry0.board.instantiate().row as! Page).back0.next.board.instantiate().row as! Page).back0.next.next",
				"(hall.entry0.next.open2.instantiate().board.instantiate().row as! Page).back0.next.next.open2.instantiate().next",
			],
		)

		/// `Shelf` holds the `Board`, and the `Floor` that `Page` builds declares a `title` and leads to a `Shelf` by two builders.
		static let enteringLoopTwice = Loop(
			testDescription: "loop entered beneath the fill, by plain builders",
			types: [
				("Shelf", ["@Instantiated public let mark: any Mark", "@Received public let title: Title", "@Instantiated public let next: Instantiator<Aisle>", "@Instantiated public let board: LazilyInstantiated<Board>", "@Instantiated public let open0: Instantiator<Shelf>"]),
				("Aisle", ["@Instantiated public let next: Instantiator<Floor>", "@Received public let title: Title"]),
				("Floor", ["@Instantiated public let open2: Instantiator<Floor>", "@Instantiated public let next: Instantiator<Shelf>", "@Instantiated public let title: Title"]),
				("Page", ["@Received public let title: Title", "@Instantiated public let back0: Instantiator<Floor>"]),
				("Hall", ["@Instantiated public let title: Title", "@Instantiated public let entry0: Aisle"]),
			],
			boardReceivesTitle: true,
			ways: [
				"hall.entry0.next.instantiate().next.instantiate()",
				"hall.entry0.next.instantiate().next.instantiate().open0.instantiate()",
				"hall.entry0.next.instantiate().open2.instantiate().next.instantiate()",
				"(hall.entry0.next.instantiate().next.instantiate().board.instance.row as! Page).back0.instantiate().next.instantiate()",
				"((hall.entry0.next.instantiate().next.instantiate().board.instance.row as! Page).back0.instantiate().next.instantiate().board.instance.row as! Page).back0.instantiate().next.instantiate()",
				"(hall.entry0.next.instantiate().next.instantiate().board.instance.row as! Page).back0.instantiate().next.instantiate().next.instantiate().next.instantiate().next.instantiate()",
			],
		)

		/// `Page` builds a `Floor` again inside a `SendableInstantiator`, whose function can read no plain level.
		static let buildingLoopAgainInSendableBuilder = Loop(
			testDescription: "loop built again in a Sendable builder",
			types: [
				("Shelf", ["@Instantiated public let title: Title", "@Instantiated public let next: LazilyInstantiated<Aisle>", "@Instantiated public let board: LazilyInstantiated<Board>"]),
				("Aisle", ["@Instantiated public let mark: any Mark", "@Instantiated public let next: LazilyInstantiated<Floor>"]),
				("Floor", ["@Instantiated public let round: Instantiator<Shelf>"]),
				("Page", ["@Instantiated public let back: SendableInstantiator<Floor>"]),
				("Hall", ["@Instantiated public let ring: Floor", "@Instantiated public let title: Title"]),
			],
			boardReceivesTitle: true,
			ways: [
				"hall.ring.round.instantiate().next.instance",
				"(hall.ring.round.instantiate().board.instance.row as! Page).back.instantiate().round.instantiate().next.instance",
				"((hall.ring.round.instantiate().board.instance.row as! Page).back.instantiate().round.instantiate().board.instance.row as! Page).back.instantiate().round.instantiate().next.instance",
				"(hall.ring.round.instantiate().next.instance.next.instance.round.instantiate().board.instance.row as! Page).back.instantiate().round.instantiate().next.instance",
			],
		)

		static let buildingLoopAgainInSendableBuilderBesideTitle = Loop(
			testDescription: "loop built again in a Sendable builder, title beside the place",
			types: [
				("Shelf", ["@Instantiated public let next: LazilyInstantiated<Aisle>", "@Instantiated public let board: LazilyInstantiated<Board>"]),
				("Aisle", ["@Instantiated public let mark: any Mark", "@Instantiated public let title: Title", "@Instantiated public let next: LazilyInstantiated<Floor>"]),
				("Floor", ["@Instantiated public let round: Instantiator<Shelf>"]),
				("Page", ["@Instantiated public let back: SendableInstantiator<Floor>"]),
				("Hall", ["@Instantiated public let ring: Floor", "@Instantiated public let title: Title"]),
			],
			boardReceivesTitle: false,
		)

		static let buildingShelfAgainInSendableBuilder = Loop(
			testDescription: "loop entered again in a Sendable builder, title received if available",
			types: [
				("Shelf", ["@Instantiated public let next: Instantiator<Aisle>"]),
				("Aisle", ["@Instantiated public let mark: any Mark", "@Instantiated public let title: Title", "@Instantiated public let round: LazilyInstantiated<Shelf>", "@Instantiated public let board: Instantiator<Board>"]),
				("Page", ["@Instantiated public let back: SendableInstantiator<Shelf>"]),
				("Hall", ["@Instantiated public let ring: Shelf", "@Instantiated public let title: Title"]),
			],
			boardReceivesTitle: false,
			stampReceivesTitleOnlyIfAvailable: true,
		)

		static let holdingBoardInSendableBuilder = Loop(
			testDescription: "board held in a Sendable builder, title received if available",
			types: [
				("Shelf", ["@Received public let title: Title", "@Instantiated public let next: Instantiator<Aisle>"]),
				("Aisle", ["@Instantiated public let mark: any Mark", "@Instantiated public let title: Title", "@Instantiated public let next: Instantiator<Floor>", "@Instantiated public let board: SendableInstantiator<Board>"]),
				("Floor", ["@Received public let title: Title", "@Instantiated public let round: Shelf", "@Instantiated public let open: Aisle"]),
				("Page", ["@Received public let title: Title", "@Instantiated public let back: Instantiator<Shelf>"]),
				("Hall", ["@Instantiated public let ring: LazilyInstantiated<Shelf>", "@Instantiated public let title: Title"]),
			],
			boardReceivesTitle: true,
			stampReceivesTitleOnlyIfAvailable: true,
		)

		static let readingTitleOfBoard = Loop(
			testDescription: "the board receives the title",
			types: [
				("Shelf", ["@Instantiated public let next: LazilyInstantiated<Aisle>", "@Received public let title: Title"]),
				("Aisle", ["@Instantiated public let board: LazilyInstantiated<Board>", "@Instantiated public let next: Instantiator<Shelf>", "@Instantiated public let mark: any Mark", "@Received public let title: Title"]),
				("Page", ["@Received public let title: Title", "@Instantiated public let back0: Instantiator<Shelf>"]),
				("Hall", ["@Instantiated public let entry0: LazilyInstantiated<Shelf>", "@Instantiated public let title: Title"]),
			],
			boardReceivesTitle: true,
		)

		static let makingTitleOnPage = Loop(
			testDescription: "the page makes the title, plain boards",
			types: [
				("Shelf", ["@Instantiated public let open0: Instantiator<Shelf>", "@Received public let title: Title", "@Instantiated public let next: Instantiator<Aisle>", "@Instantiated public let mark: any Mark", "@Instantiated public let board: Board"]),
				("Aisle", ["@Instantiated public let next: LazilyInstantiated<Floor>", "@Received public let title: Title", "@Instantiated public let board: Board"]),
				("Floor", ["@Received public let title: Title", "@Instantiated public let next: LazilyInstantiated<Shelf>"]),
				("Page", ["@Instantiated public let back0: Instantiator<Aisle>", "@Instantiated public let title: Title"]),
				("Hall", ["@Instantiated public let mark: any Mark", "@Instantiated public let entry0: Instantiator<Floor>", "@Instantiated public let title: Title"]),
			],
			boardReceivesTitle: false,
		)

		static let holdingMarkOnPage = Loop(
			testDescription: "the page makes the title and holds a mark",
			types: [
				("Shelf", ["@Instantiated public let next: Instantiator<Aisle>", "@Received public let title: Title"]),
				("Aisle", ["@Instantiated public let mark: any Mark", "@Instantiated public let next: Instantiator<Floor>", "@Instantiated public let open0: Instantiator<Shelf>", "@Received public let title: Title", "@Instantiated public let board: LazilyInstantiated<Board>"]),
				("Floor", ["@Received public let title: Title", "@Instantiated public let mark: any Mark", "@Instantiated public let next: Instantiator<Shelf>"]),
				("Page", ["@Instantiated public let title: Title", "@Instantiated public let mark: any Mark", "@Instantiated public let back0: Instantiator<Aisle>"]),
				("Hall", ["@Instantiated public let title: Title", "@Instantiated public let entry0: Shelf"]),
			],
			boardReceivesTitle: false,
		)

		static let enteringTwice = Loop(
			testDescription: "the loop entered twice from the hall",
			types: [
				("Shelf", ["@Instantiated public let title: Title", "@Instantiated public let next: LazilyInstantiated<Aisle>"]),
				("Aisle", ["@Instantiated public let board: Instantiator<Board>", "@Instantiated public let mark: any Mark", "@Instantiated public let next: LazilyInstantiated<Floor>", "@Received public let title: Title"]),
				("Floor", ["@Instantiated public let next: Instantiator<Shelf>", "@Instantiated public let title: Title"]),
				("Page", ["@Received public let title: Title", "@Instantiated public let mark: any Mark", "@Instantiated public let back0: Instantiator<Shelf>"]),
				("Hall", ["@Instantiated public let entry0: Instantiator<Floor>", "@Instantiated public let mark: any Mark", "@Instantiated public let entry1: Instantiator<Shelf>", "@Instantiated public let title: Title"]),
			],
			boardReceivesTitle: true,
		)

		static let enteringTwiceFromPage = Loop(
			testDescription: "the page builds two types of the loop",
			types: [
				("Shelf", ["@Instantiated public let next: Instantiator<Aisle>", "@Received public let title: Title"]),
				("Aisle", ["@Instantiated public let next: Instantiator<Shelf>", "@Instantiated public let title: Title", "@Instantiated public let open1: Instantiator<Aisle>", "@Instantiated public let mark: any Mark", "@Instantiated public let board: Instantiator<Board>"]),
				("Page", ["@Instantiated public let back1: Instantiator<Shelf>", "@Instantiated public let title: Title", "@Instantiated public let back0: Instantiator<Aisle>"]),
				("Hall", ["@Instantiated public let mark: any Mark", "@Instantiated public let title: Title", "@Instantiated public let entry0: Instantiator<Shelf>"]),
			],
			boardReceivesTitle: false,
		)

		static let enteringAtFloor = Loop(
			testDescription: "the loop entered at the floor",
			types: [
				("Shelf", ["@Instantiated public let mark: any Mark", "@Received public let title: Title", "@Instantiated public let board: LazilyInstantiated<Board>", "@Instantiated public let next: Instantiator<Aisle>"]),
				("Aisle", ["@Instantiated public let open1: Instantiator<Aisle>", "@Received public let title: Title", "@Instantiated public let next: Instantiator<Floor>"]),
				("Floor", ["@Received public let title: Title", "@Instantiated public let next: Instantiator<Shelf>"]),
				("Page", ["@Instantiated public let mark: any Mark", "@Received public let title: Title", "@Instantiated public let back0: Instantiator<Shelf>"]),
				("Hall", ["@Instantiated public let title: Title", "@Instantiated public let entry0: Floor"]),
			],
			boardReceivesTitle: true,
		)

		static let holdingTwoBoards = Loop(
			testDescription: "two types hold a board",
			types: [
				("Shelf", ["@Instantiated public let next: Instantiator<Aisle>", "@Instantiated public let board: LazilyInstantiated<Board>", "@Instantiated public let mark: any Mark", "@Received public let title: Title"]),
				("Aisle", ["@Instantiated public let title: Title", "@Instantiated public let next: Instantiator<Floor>", "@Instantiated public let board: Board", "@Instantiated public let mark: any Mark"]),
				("Floor", ["@Instantiated public let title: Title", "@Instantiated public let next: Instantiator<Shelf>"]),
				("Page", ["@Instantiated public let back0: Instantiator<Aisle>", "@Received public let title: Title"]),
				("Hall", ["@Instantiated public let mark: any Mark", "@Instantiated public let title: Title", "@Instantiated public let entry0: Instantiator<Floor>"]),
			],
			boardReceivesTitle: true,
		)

		static let buildingFloorOnPage = Loop(
			testDescription: "the page builds the floor",
			types: [
				("Shelf", ["@Instantiated public let next: Instantiator<Aisle>", "@Received public let title: Title", "@Instantiated public let board: LazilyInstantiated<Board>"]),
				("Aisle", ["@Instantiated public let mark: any Mark", "@Received public let title: Title", "@Instantiated public let open1: Instantiator<Aisle>", "@Instantiated public let next: LazilyInstantiated<Floor>"]),
				("Floor", ["@Instantiated public let next: LazilyInstantiated<Shelf>", "@Received public let title: Title"]),
				("Page", ["@Instantiated public let back0: Instantiator<Floor>", "@Instantiated public let back1: Instantiator<Shelf>", "@Instantiated public let title: Title"]),
				("Hall", ["@Instantiated public let entry0: Instantiator<Aisle>", "@Instantiated public let title: Title"]),
			],
			boardReceivesTitle: false,
		)

		static let makingTitleBesideBoard = Loop(
			testDescription: "the aisle makes the title beside the board",
			types: [
				("Shelf", ["@Instantiated public let next: LazilyInstantiated<Aisle>", "@Received public let title: Title"]),
				("Aisle", ["@Instantiated public let title: Title", "@Instantiated public let mark: any Mark", "@Instantiated public let next: Instantiator<Floor>", "@Instantiated public let open0: Instantiator<Shelf>", "@Instantiated public let board: Board"]),
				("Floor", ["@Received public let title: Title", "@Instantiated public let next: Instantiator<Shelf>"]),
				("Page", ["@Instantiated public let back0: Instantiator<Shelf>", "@Received public let title: Title"]),
				("Hall", ["@Instantiated public let entry1: Instantiator<Shelf>", "@Instantiated public let entry0: Floor", "@Instantiated public let mark: any Mark", "@Instantiated public let title: Title"]),
			],
			boardReceivesTitle: true,
		)

		static let apps = [declaringTitleOnTwoWays, declaringTitleBeneathFill, enteringLoopTwice, buildingLoopAgainInSendableBuilder, buildingLoopAgainInSendableBuilderBesideTitle, buildingShelfAgainInSendableBuilder, holdingBoardInSendableBuilder]

		/// Loops in which a type beneath the fill makes the `title` anew that `Hall`’s caller hands the place, on a way that the
		/// level handed round doesn't show. The advice of the error makes each of them build.
		static let appsMakingTitleAnew = [readingTitleOfBoard, makingTitleOnPage, holdingMarkOnPage, enteringTwice, enteringTwiceFromPage, enteringAtFloor, holdingTwoBoards, buildingFloorOnPage, makingTitleBesideBoard]

		/// Which `Title` the `Stamp` at the end of each way reads, numbered in the order they are met.
		var titleOfEachStamp: String {
			"""
			{
				let hall = Root().hall
				var titles = [Title]()
				return [\(ways.map { "(\($0).mark as! Stamp).title" }.joined(separator: ", "))].map { title in
					if !titles.contains(where: { $0 === title }) { titles.append(title) }
					return titles.firstIndex { $0 === title }!
				}
			}()
			"""
		}

		func app(declaringStampInHalls: Bool) -> LibraryOwnTreeApp {
			let stamp = Self.type("Stamp", arguments: "fulfillingAdditionalTypes: [Mark.self]", conformances: ", Mark", [stampReceivesTitleOnlyIfAvailable ? "@Received(onlyIfAvailable: true) public let title: Title?" : "@Received public let title: Title"])
			let halls = types.map { name, declarations in
				Self.type(name, arguments: name == "Hall" ? "generateDependencyTree: true" : name == "Page" ? "fulfillingAdditionalTypes: [Row.self]" : nil, conformances: name == "Page" ? ", Row" : "", declarations)
			}
			let text = """
			// module: Boards package: Shop
			public protocol Row: Sendable {}
			\(Self.type("Title", []))
			\(Self.type("Board", arguments: "generateDependencyTree: true", (boardReceivesTitle ? ["@Received public let title: Title"] : []) + ["@Instantiated public let row: any Row"]))
			// module: Halls package: Shop
			import Boards
			public protocol Mark: Sendable {}
			\((halls + (declaringStampInHalls ? [stamp] : [])).joined(separator: "\n"))
			// module: App package: Shop
			import Boards
			import Halls
			\(declaringStampInHalls ? "" : stamp)
			\(Self.type("Root", arguments: "isRoot: true", ["@Instantiated public let hall: Hall"]))
			"""
			return LibraryOwnTreeApp(name: "loop-through-fill", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		private static func type(_ name: String, arguments: String? = nil, conformances: String = "", _ declarations: [String]) -> String {
			let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
			return """
			@Instantiable\(arguments.map { "(\($0))" } ?? "")
			public final class \(name): Instantiable\(conformances), @unchecked Sendable {
				public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
			\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
			}
			"""
		}
	}

	/// A loop the tool refuses with its properties in one order, and the place the error names.
	struct RefusedLoop: Sendable, CustomTestStringConvertible {
		let loop: Loop
		let reversed: Bool
		/// The type with the `mark` that nothing can be handed for, and the line of that type.
		let owner: String
		let line: Int

		var testDescription: String {
			"\(loop.testDescription)\(reversed ? ", reversed" : "")"
		}

		static let all = [
			RefusedLoop(loop: .readingTitleOfBoard, reversed: false, owner: "Aisle", line: 14),
			RefusedLoop(loop: .readingTitleOfBoard, reversed: true, owner: "Aisle", line: 13),
			RefusedLoop(loop: .makingTitleOnPage, reversed: false, owner: "Shelf", line: 9),
			RefusedLoop(loop: .makingTitleOnPage, reversed: true, owner: "Shelf", line: 7),
			RefusedLoop(loop: .holdingMarkOnPage, reversed: false, owner: "Aisle", line: 12),
			RefusedLoop(loop: .holdingMarkOnPage, reversed: true, owner: "Aisle", line: 16),
			RefusedLoop(loop: .enteringTwice, reversed: false, owner: "Aisle", line: 13),
			RefusedLoop(loop: .enteringTwice, reversed: true, owner: "Aisle", line: 14),
			RefusedLoop(loop: .enteringTwiceFromPage, reversed: false, owner: "Aisle", line: 15),
			RefusedLoop(loop: .enteringAtFloor, reversed: false, owner: "Shelf", line: 6),
			RefusedLoop(loop: .enteringAtFloor, reversed: true, owner: "Shelf", line: 9),
			RefusedLoop(loop: .holdingTwoBoards, reversed: false, owner: "Shelf", line: 8),
			RefusedLoop(loop: .buildingFloorOnPage, reversed: false, owner: "Aisle", line: 13),
			RefusedLoop(loop: .buildingFloorOnPage, reversed: true, owner: "Aisle", line: 16),
			RefusedLoop(loop: .makingTitleBesideBoard, reversed: false, owner: "Aisle", line: 13),
			RefusedLoop(loop: .makingTitleBesideBoard, reversed: true, owner: "Aisle", line: 15),
		]
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectWhatOneModuleBuilds(_ app: LibraryOwnTreeApp, of loop: Loop, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: loop.ways.isEmpty ? app.probe : loop.titleOfEachStamp,
			limits: loop.ways.isEmpty ? SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops : DifferentialValueLimits(),
			filesToDelete: &files,
		)
	}
}
