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

/// A loop that a library’s tree enters only through what fills another library’s place, which isn’t on the loop. `Porch` receives a
/// note and leaves its door open, which `Gate` fills. `Gate` opens a `Garden`, which makes a note of its own and leaves the same
/// door open, so another `Gate` fills it. Around `Porch` stands a library’s `Street`, whose `Sendable` level for the bell of each
/// `Gate` takes no note. The app’s `Chime` receives it.
struct SafeDIToolLibraryLoopEnteredThroughFillTests: ~Copyable {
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

	/// SafeDI 2.4.6 refuses these apps too.
	@Test(arguments: Village.allCases.filter(\.isRefused), [false, true])
	mutating func generate_throwsDeclarationBoundOnCycleReentry_whenLoopIsEnteredThroughFillAndItsLevelLeavesOutValue(village: Village, reversed: Bool) async {
		let modules = village.app().modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:2: error: `Chime` receives `note: Note`, which `Garden` declares between where `Porch` instantiates `doorBuilder: ErasedInstantiator<(), any Door>` and where `Garden` instantiates it again. Inline, the `Gate` built again receives `Garden`’s `note`, but SafeDI can hand the builder for `Gate`’s `bellBuilder: SendableErasedInstantiator<(), any Bell>` (`bellBuilder` of `chime_BellSendableBuilder`) the `note` of an earlier level of that cycle. Move `Chime` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies.
			\(fixtures["Gardens"]!["Gardens.swift"]):\(reversed ? 6 : 5):2: note: `Garden` declares `note: Note` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What the error advises.
	@Test(arguments: Village.allCases.filter(\.isRefused), [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsChimeTheNearestNote_whenTheAppFollowsTheAdvice(village: Village, reversed: Bool) async throws {
		try await compareWithOneModule(village.app(isRemedied: true), reversed: reversed)
	}

	@Test(arguments: Village.allCases.filter { !$0.isRefused }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsChimeTheNearestNote_whenLevelsOfLoopEnteredThroughFillLeaveOutNone(village: Village, reversed: Bool) async throws {
		try await compareWithOneModule(village.app(), reversed: reversed)
	}

	// MARK: Village

	enum Village: CaseIterable {
		/// `Street` holds the `Porch`.
		case loopBeneathStreet
		/// Another library’s `Town` holds the `Street`.
		case streetInsideTown
		/// `Street` holds the `Porch` through a type of its own module.
		case laneInsideStreet
		/// `Garden` makes no note, so every bell gets the app’s.
		case gardenMakesNoNote
		/// The bell is held as an object, so no `@Sendable` function stands around it.
		case bellIsHeld
		/// `Porch` holds the `Garden`’s door, but the app calls it without a library around it.
		case noStreet

		var isRefused: Bool {
			switch self {
			case .loopBeneathStreet, .streetInsideTown, .laneInsideStreet: true
			case .gardenMakesNoNote, .bellIsHeld, .noStreet: false
			}
		}

		/// - Parameter isRemedied: Whether the app follows the advice of the error.
		func app(isRemedied: Bool = false) -> LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let door = "@Instantiated(fulfilledByType: \"Gate\") let doorBuilder: ErasedInstantiator<(), any Door>"
			let bell = self == .bellIsHeld ? "@Instantiated let bell: any Bell" : "@Instantiated(fulfilledByType: \"Chime\") let bellBuilder: SendableErasedInstantiator<(), any Bell>"
			let chime = type.type("Chime", conformance: "Bell", fulfilling: "Bell", ["@Received let note: Note"])
			let porch = "@Instantiated let porch: Porch"
			let street = switch self {
			case .noStreet: ""
			case .laneInsideStreet: type.type("Lane", [porch]) + "\n" + type.type("Street", isLibraryType: true, ["@Instantiated let lane: Lane"])
			case .loopBeneathStreet, .streetInsideTown, .gardenMakesNoNote, .bellIsHeld: type.type("Street", isLibraryType: true, [porch])
			}
			let imports = "import Gardens\nimport Gates\nimport Porches"
			let hasTown = self == .streetInsideTown
			let town = hasTown ? "// module: Towns package: town\n\(imports)\nimport Streets\n\(type.type("Town", isLibraryType: true, ["@Instantiated let street: Street"]))" : ""
			let importsOfApp = (self == .noStreet ? "" : "import Streets\n") + (hasTown ? "import Towns" : "")
			let outermost = self == .noStreet ? porch : hasTown ? "@Instantiated let town: Town" : "@Instantiated let street: Street"
			let text = """
			// module: Porches package: town
			public protocol Door: Sendable {}
			\(type.type("Note", []))
			\(type.type("Porch", isLibraryType: true, ["@Received let note: Note", door]))
			// module: Gardens package: town
			import Porches
			\(type.type("Garden", isLibraryType: true, (self == .gardenMakesNoNote ? [] : ["@Instantiated let note: Note"]) + [door]))
			// module: Gates package: town
			import Gardens
			import Porches
			public protocol Bell: Sendable {}
			\(type.type("Gate", conformance: "Door", fulfilling: "Door", [bell, "@Instantiated let gardenBuilder: Instantiator<Garden>"]))
			\(self == .noStreet ? "" : "// module: Streets package: town\n\(imports)\n\(isRemedied ? chime : "")\n\(street)")
			\(town)
			// module: App package: town
			\(imports)
			\(importsOfApp)
			\(isRemedied ? "" : chime)
			\(type.type("Root", isRoot: true, [outermost, "@Instantiated let note: Note"]))
			"""
			return LibraryOwnTreeApp(name: "loop-entered-through-fill-\(self)\(isRemedied ? "-remedied" : "")", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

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
