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

/// Loops through a library’s place in which a type is built again beside the loop, or is reached past the type that the loop
/// comes back to: which round’s level each window of such a type reads.
struct SafeDIToolLibraryLoopBesideLoopTests: ~Copyable {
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

	/// `Pole` opens `Room` in a `@Sendable` function, where `Room` builds itself again. The step from a room to the next one hands on
	/// the level of a round above both.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsEveryRoundItsLamp_whenRoomOfSendableFunctionBuildsItselfAgain(reversed: Bool) async throws {
		try await compareWithOneModule(
			Self.app(
				room: ["@Instantiated public let lamp: Lamp", "@Instantiated public let roomBuilder: Instantiator<Room>", "@Instantiated public let porch: Instantiator<Porch>", Self.window],
				attic: nil,
				pole: ["@Instantiated public let roomBuilder: SendableInstantiator<Room>"],
				house: ["@Instantiated public let roomBuilder: Instantiator<Room>"],
			),
			reversed: reversed,
		)
	}

	/// `Room` makes the lamp and comes before `Attic` on the loop, but `House` opens `Attic` past it as well. The case of `Attic`’s
	/// window hands the lamp, which a level that no round opened doesn’t have.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsEveryRoundItsLamp_whenHouseEntersLoopPastTheTypeThatMakesIt(reversed: Bool) async throws {
		try await compareWithOneModule(
			Self.app(
				room: ["@Instantiated public let lamp: Lamp", "@Instantiated public let attic: Attic"],
				attic: ["@Instantiated public let porch: Porch", "@Instantiated public let roomBuilder: SendableInstantiator<Room>", Self.window],
				pole: [Self.lampReceived, "@Instantiated public let roomBuilder: Instantiator<Room>"],
				house: ["@Instantiated public let room: Room", "@Instantiated public let atticBuilder: Instantiator<Attic>"],
			),
			reversed: reversed,
		)
	}

	/// `Attic` builds itself again in a `@Sendable` function, and the lamp of `Pole` above it stands outside. The error names both
	/// types that open a `Room` first, with the builder that each hands its window.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenAtticBuildsItselfAgainInSendableFunction(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `Pole` declares between where `Attic` instantiates `room: Room` and where `Attic` instantiates it again. Inline, the `Room` built again receives `Pole`’s `lamp`, but SafeDI hands the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalSendableBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 25 : 24):2: note: `Pole` declares `lamp: Lamp` here.
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `Pole` declares between where `House` instantiates `roomBuilder: Instantiator<Room>` and where `Attic` instantiates it again. Inline, the `Room` built again receives `Pole`’s `lamp`, but SafeDI hands the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 25 : 24):2: note: `Pole` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.app(
					room: ["@Instantiated public let atticBuilder: Instantiator<Attic>", Self.window, "@Instantiated public let porch: Porch"],
					attic: ["@Instantiated public let atticBuilder: SendableInstantiator<Attic>", "@Instantiated public let room: Room"],
					pole: ["@Instantiated public let lamp: Lamp", "@Instantiated public let atticBuilder: Instantiator<Attic>"],
					house: ["@Instantiated public let roomBuilder: Instantiator<Room>"],
				).modules(reversed: reversed),
				integration: .moduleInfo,
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	private static let window = "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"
	private static let lampReceived = "@Received(onlyIfAvailable: true) public let lamp: Lamp?"

	private var filesToDelete: [URL]

	/// `Pole` fills `Porch`’s place in the loop of `Room` and, if there is one, `Attic`. The app’s `Pane` fills each window and reads
	/// the lamp only if available.
	private static func app(room: [String], attic: [String]?, pole: [String], house: [String]) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(
			name: "loop-beside-loop",
			text: """
			// module: Porches package: shop
			public protocol Post: Sendable {}
			\(type("Porch", arguments: "generateDependencyTree: true", ["@Instantiated public let post: any Post"]))
			// module: Houses package: shop
			import Porches
			public protocol Window: Sendable {}
			\(type("Lamp", []))
			\(type("Room", room))
			\(attic.map { type("Attic", $0) } ?? "")
			\(type("Pole", arguments: "fulfillingAdditionalTypes: [Post.self]", conformance: "Post", pole))
			\(type("House", arguments: "generateDependencyTree: true", house))
			// module: App package: shop
			import Houses
			import Porches
			\(type("Pane", arguments: "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", [lampReceived]))
			\(type("Root", arguments: "isRoot: true", ["@Instantiated public let house: House"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
	}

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
