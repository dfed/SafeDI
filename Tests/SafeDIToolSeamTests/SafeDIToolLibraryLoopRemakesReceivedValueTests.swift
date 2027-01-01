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

/// A library type that takes a value from its caller, and that a type of the library which makes the value anew opens again. What
/// the app builds at the library type’s place then reads the value of its own round, not the app’s.
struct SafeDIToolLibraryLoopRemakesReceivedValueTests: ~Copyable {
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

	/// `Album` receives no `token` by that name, so it takes the app’s in a lazy wrapper, and that of `Page` in each later round.
	@Test(arguments: Loop.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeTheValueOfItsRound_whenLibraryTypeReceivesItUnderNoNameOfItsOwn(loop: Loop, reversed: Bool) async throws {
		let ownTree = LibraryOwnTreeApp(name: "loop-remakes-received-value", text: loop.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: ownTree.name,
			modules: ownTree.modules(reversed: reversed),
			oneModule: ownTree.oneModule(reversed: reversed),
			probe: ownTree.probe,
			filesToDelete: &files,
		)
	}

	/// `Album`’s own module makes no second `token`: the binder of another library, which opens `Album` again, makes it, or takes it
	/// from `Album` the first time and hands on that of a leaf of its own module in each later round.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeTheValueOfItsRound_whenAnotherLibraryOfTheLoopMakesIt(isMadeByLeaf: Bool, reversed: Bool) async throws {
		let ownTree = Self.appWhoseBinderRemakesTheValue(isMadeByLeaf: isMadeByLeaf, hasShelf: false)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: ownTree.name,
			modules: ownTree.modules(reversed: reversed),
			oneModule: ownTree.oneModule(reversed: reversed),
			probe: ownTree.probe,
			filesToDelete: &files,
		)
	}

	/// Of the loop, `Album`’s tree shows only the library type that it opens: the binder of the other library itself, or a shelf with a
	/// tree of its own that opens it.
	@Test(arguments: [false, true], [false, true])
	mutating func generate_tellsCallersOfAnotherValueInLaterRounds_whenAnotherLibraryOfTheLoopMakesIt(isMadeByLeaf: Bool, hasShelf: Bool) async throws {
		let ownTree = Self.appWhoseBinderRemakesTheValue(isMadeByLeaf: isMadeByLeaf, hasShelf: hasShelf)
		let output = try await executeSafeDIToolMultiModuleTest(modules: ownTree.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let signature = try #require(output.modules["Albums"]?.moduleInfoFile?.seamSignaturesReadBack.first { $0.seamType.asSource == "Album" }?.signature)
		#expect(signature.parameters.map { "\($0.property.label) \($0.isSameInLaterRounds)" } == ["token false"])
	}

	/// Folders between `Page` and `Album`, each with a place of its own, lengthen the loop. Each call from one of the
	/// library’s levels to the next is looked at twice at most, so twice the folders take twice the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsCallsBetweenLevelsInProportionToTheLoop_whenLoopThatRemakesTheValueGrows() async throws {
		let work = try await work(by: .findingLibraryLevelsReachedAgain)
		#expect(work == [60, 108, 204, 396])
	}

	/// The library’s run looks at each dependency of each type once, to find the labels that the library declares a value for.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsDeclaredLabelsInProportionToTheLoop_whenLoopThatRemakesTheValueGrows() async throws {
		let work = try await work(by: .findingLabelsDeclaredAnew)
		#expect(work == [72, 120, 216, 408])
	}

	// MARK: Apps

	struct Loop: CustomTestStringConvertible {
		var testDescription: String
		/// How the library’s tree reads the token, by the properties of `Album`.
		var readInAlbum = ["@Instantiated let stamp: Stamp"]
		var place = ["@Instantiated let printing: any Printing"]
		var tokenOfPage = "@Instantiated let token: Token"
		var builderOfAlbum = "Instantiator<Album>"
		var builderOfPage = "Instantiator<Page>"
		var readInPrinter = ["@Received let token: Token"]
		var tokenOfRoot = "Token"
		/// How many types stand between `Page` and `Album`, each with a place that the app fills.
		var folders = 0
		/// Whether `Page` has its own generated tree, so that what it makes shows in no type of `Album`’s tree.
		var isPageLibraryType = false
		/// Whether `Album` opens a library type that opens `Page`, so that it calls no type that makes the value.
		var hasShelf = false

		static let all = [
			Loop(testDescription: "a type beneath reads the value"),
			Loop(testDescription: "the library type receives the value under another name", readInAlbum: [#"@Received(fulfilledByDependencyNamed: "token", ofType: Token.self) let mark: Token"#]),
			Loop(testDescription: "the place stands beneath the library type", place: ["@Instantiated let desk: Desk"]),
			Loop(testDescription: "the place stands beneath a builder of the library type", place: ["@Instantiated let deskBuilder: Instantiator<Desk>"]),
			Loop(testDescription: "the loop forwards the value", tokenOfPage: "@Forwarded let token: Token"),
			Loop(testDescription: "the loop makes no value", tokenOfPage: ""),
			Loop(testDescription: "the loop is one of `Sendable` builders", builderOfAlbum: "SendableInstantiator<Album>", builderOfPage: "SendableInstantiator<Page>"),
			Loop(testDescription: "the app reads the value in a `Sendable` builder", readInPrinter: ["@Instantiated let inkBuilder: SendableInstantiator<Ink>"]),
			Loop(testDescription: "the app makes the value lazily", tokenOfRoot: "LazilyInstantiated<Token>"),
			Loop(testDescription: "another library type of the loop makes the value", isPageLibraryType: true),
			Loop(testDescription: "a library type behind another one makes the value", builderOfPage: "Instantiator<Shelf>", isPageLibraryType: true, hasShelf: true),
		]

		var text: String {
			"""
			// module: Albums package: shop
			public protocol Printing: Sendable {}
			\(Self.type("Token", []))
			\(Self.type("Stamp", ["@Received let token: Token"]))
			\(Self.type("Desk", ["@Instantiated let printing: any Printing"]))
			\(Self.type("Album", isLibraryType: true, readInAlbum + ["@Instantiated let pageBuilder: \(builderOfPage)"] + place))
			\(hasShelf ? Self.type("Shelf", isLibraryType: true, ["@Instantiated let pageBuilder: Instantiator<Page>"]) : "")
			\(Self.type("Page", isLibraryType: isPageLibraryType, (tokenOfPage.isEmpty ? [] : [tokenOfPage]) + ["@Instantiated let next: \(folders > 0 ? "Folder0" : builderOfAlbum)"]))
			\((0..<folders).map { Self.type("Folder\($0)", ["@Instantiated let printing: any Printing", "@Instantiated let next: \($0 + 1 < folders ? "Folder\($0 + 1)" : builderOfAlbum)"]) }.joined(separator: "\n"))
			// module: App package: shop
			import Albums
			\(Self.type("Ink", ["@Received let token: Token"]))
			\(Self.type("Printer", conformance: "Printing", readInPrinter))
			\(Self.type("Root", isRoot: true, ["@Instantiated let token: \(tokenOfRoot)", "@Instantiated let album: Album"]))
			"""
		}

		private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, _ declarations: [String]) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: conformance, fulfilling: conformance, declarations)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func appWhoseBinderRemakesTheValue(isMadeByLeaf: Bool, hasShelf: Bool) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let opening = #"@Instantiated(fulfilledByType: "Album") let albumBuilder: ErasedInstantiator<(), any Opening>"#
		return LibraryOwnTreeApp(
			name: "other-library-remakes-received-value",
			text: """
			// module: Base package: shop
			public protocol Opening: Sendable {}
			\(type.type("Token", []))
			\(type.type("Stamp", ["@Received let token: Token"]))
			// module: Binders package: shop
			import Base
			\(type.type("Binder", isLibraryType: true, isMadeByLeaf ? ["@Instantiated let stamp: Stamp", "@Instantiated let leafBuilder: Instantiator<Leaf>", opening] : ["@Instantiated let token: Token", opening]))
			\(type.type("Leaf", ["@Instantiated let token: Token", "@Instantiated let binderBuilder: Instantiator<Binder>"]))
			// module: Albums package: shop
			import Base
			import Binders
			public protocol Printing: Sendable {}
			\(type.type("Album", isLibraryType: true, conformance: "Opening", fulfilling: "Opening", ["@Instantiated let stamp: Stamp", hasShelf ? "@Instantiated let shelfBuilder: Instantiator<Shelf>" : "@Instantiated let binderBuilder: Instantiator<Binder>", "@Instantiated let printing: any Printing"]))
			\(hasShelf ? type.type("Shelf", isLibraryType: true, ["@Instantiated let binderBuilder: Instantiator<Binder>"]) : "")
			// module: App package: shop
			import Base
			import Binders
			import Albums
			\(type.type("Printer", conformance: "Printing", fulfilling: "Printing", ["@Received let token: Token"]))
			\(type.type("Root", isRoot: true, ["@Instantiated let token: Token", "@Instantiated let album: Album"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
	}

	/// The work that `step` counts in an app with 8, 16, 32 and 64 folders on its loop.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(by step: GenerationWork.Step) async throws -> [Int] {
		var counts = [Int]()
		for folders in [8, 16, 32, 64] {
			let loop = Loop(testDescription: "\(folders) folders", folders: folders)
			let ownTree = LibraryOwnTreeApp(name: "long-loop-remakes-received-value", text: loop.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: ownTree.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			counts.append(work.recorded.reduce(0) { $1.step == step ? $0 + $1.elementCount : $0 })
		}
		return counts
	}
}
