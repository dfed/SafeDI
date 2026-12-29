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
@testable import SafeDIToolTestSupport

/// A type that a library builds in a `@Sendable` function receives a value there and hands it on, so what fills a place beneath it
/// reads the value of its own round, though the library makes the values outside such a function.
struct SafeDIToolLibraryValueHandedInsideFunctionTests: ~Copyable {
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

	/// `Porch` opens `Cellar` with a thread-safe builder. `Cellar` takes the note, so every way from there to the attic of the next
	/// `Porch` hands on a note.
	@Test(arguments: ["Note", "Note?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheNoteOfItsRound_whenTypeInsideSendableFunctionReceivesIt(noteType: String, reversed: Bool) async throws {
		let app = Self.app(cellar: [Self.received("Note")], noteType: noteType)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	/// `Porch` takes the note itself, as the error below says to, and hands its attic the note of the `Hall` that opened it, though
	/// the thread-safe builder of `Cellar` stands between the two.
	@Test(arguments: ["Note", "Note?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheNoteOfItsRound_whenTypeThatOpensTheAtticReceivesIt(noteType: String, reversed: Bool) async throws {
		let app = Self.app(porch: [Self.received("Note")], noteType: noteType)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	/// `Cellar` takes no note, so nothing inside the thread-safe function has the one of the `Hall` that opened its `Porch`.
	@Test(arguments: [("Note", "@Received let note: Note"), ("Note?", "@Received(onlyIfAvailable: true) let note: Note?")])
	mutating func generate_throwsUnfulfillable_whenNoTypeInsideSendableFunctionReceivesTheValue(noteType: String, remedy: String) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):5:2: error: `Pane` receives `note: \(noteType)`, which `Hall` declares between where `House` instantiates `porchBuilder: Instantiator<Porch>` and where `Hall` instantiates it again. Inline, the `Porch` built again receives `Hall`’s `note`, but SafeDI hands the builder for `Attic`’s `window: any Window` (`window` of `windowSendableBuilder`) the same values at every level of that cycle. Declare `\(remedy)` on `Porch`, so each `Porch` receives the `note` of its own level and hands it on, or declare an @Instantiable type that fulfills `Window` in module `Home` or a module it lists among its SafeDI dependencies.
			\(fixtures["Home"]!["Home.swift"]):26:2: note: `Hall` declares `note: Note` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(noteType: noteType).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func received(_ noteType: String) -> String {
		noteType == "Note" ? "@Received public let note: Note" : "@Received(onlyIfAvailable: true) public let note: Note?"
	}

	/// `House` opens a loop of `Porch`, `Cellar`, `Stairs` and `Hall` at two types, and an `Attic` with a thread-safe builder. `Hall`
	/// makes a note, `Cellar` declares `cellar` too and `Porch` declares `porch` too, and `Pane` reads a `noteType` wherever an
	/// `Attic` is built.
	private static func app(cellar: [String] = [], porch porchReceives: [String] = [], noteType: String) -> LibraryOwnTreeApp {
		let porch = "@Instantiated public let porchBuilder: Instantiator<Porch>"
		let hall = "@Instantiated public let hallBuilder: Instantiator<Hall>"
		let note = "@Instantiated public let note: Note"
		return LibraryOwnTreeApp(name: "handed-inside-function", text: """
		// module: Home package: Port
		public protocol Window: AnyObject, Sendable {}
		\(type("Note", []))
		\(type("Attic", ["@Instantiated public let window: any Window"]))
		\(type("Cellar", ["@Instantiated public let stairsBuilder: Instantiator<Stairs>"] + cellar))
		\(type("Stairs", [hall]))
		\(type("Hall", [porch, note]))
		\(type("Porch", ["@Instantiated public let cellarBuilder: SendableInstantiator<Cellar>", "@Instantiated public let atticBuilder: Instantiator<Attic>"] + porchReceives))
		\(type("House", arguments: "generateDependencyTree: true", [porch, hall, "@Instantiated public let atticBuilder: SendableInstantiator<Attic>"]))
		// module: App package: Port
		import Home
		\(type("Pane", arguments: "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", [received(noteType)]))
		\(type("Root", arguments: "isRoot: true", ["@Instantiated public let house: House", note]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}
}

/// The declaration of a class whose initializer takes `declarations`.
private func type(_ name: String, arguments: String = "", conformance: String? = nil, _ declarations: [String]) -> String {
	let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
	return """
	@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
	public final class \(name): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
	\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
	}
	"""
}
