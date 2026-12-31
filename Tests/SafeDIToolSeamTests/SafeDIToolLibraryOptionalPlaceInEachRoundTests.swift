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
@testable import SafeDIToolTestSupport

/// `Porch`, a library type, has a place for a `Room`, which `Hall` fills, a library type of a module that doesn’t import it. The
/// `Hall` has a place for a `Door`, and the app’s `OakDoor` makes a lamp and opens the `Porch` again. The `Hall` receives the lamp
/// only if available, and its `PlainNook` has a place for a `Shade`, which may stay empty and which the app’s `PaperShade` fills.
struct SafeDIToolLibraryOptionalPlaceInEachRoundTests: ~Copyable {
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

	/// Each round has a lamp, so without the error every `PlainNook` would silently stay without its `PaperShade`.
	@Test(arguments: [false, true])
	mutating func generate_throwsFieldHeldOnlyOptionally_whenFillOfOptionalPlaceRequiresLampOfEachRound(reversed: Bool) async {
		let modules = Self.app(hallRequiresLamp: false).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `PaperShade` receives `lamp: Lamp`, which SafeDI hands the builder for `PlainNook`’s `shade: (any Shade)?` (`shade` of `shadeOptionalSendableBuilder`) only as `lamp: Lamp?`, since `Hall`’s tree receives it only if available. Declare `@Received let lamp: Lamp` on `Hall`, or receive it on `PaperShade` with `@Received(onlyIfAvailable: true) let lamp: Lamp?`.
			\(fixtures["Halls"]!["Halls.swift"]):\(reversed ? 7 : 5):2: note: `Hall` receives `lamp: Lamp?` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The error’s advice brings each round its own lamp.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsShadeTheLampOfItsRound_whenLibraryTypeRequiresIt(reversed: Bool) async throws {
		let app = Self.app(hallRequiresLamp: true)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	// MARK: Private

	private static func app(hallRequiresLamp: Bool) -> LibraryOwnTreeApp {
		let lamp = "@Instantiated public let lamp: Lamp"
		let lampOfHall = hallRequiresLamp ? "@Received public let lamp: Lamp" : "@Received(onlyIfAvailable: true) public let lamp: Lamp?"
		return LibraryOwnTreeApp(name: "optional-place-of-each-round", text: """
		// module: Base package: Port
		public protocol Door: AnyObject, Sendable {}
		public protocol Nook: AnyObject, Sendable {}
		public protocol Room: AnyObject, Sendable {}
		public protocol Shade: AnyObject, Sendable {}
		\(type("Lamp", "", []))
		// module: Porches package: Port
		import Base
		\(type("Porch", "generateDependencyTree: true", ["@Instantiated(fulfilledByType: \"Hall\") public let hallBuilder: SendableErasedInstantiator<(), any Room>"]))
		// module: Halls package: Port
		import Base
		\(type("Hall", "generateDependencyTree: true, fulfillingAdditionalTypes: [(any Room).self]", conformance: "Room", [lampOfHall, "@Instantiated public let nook: any Nook", "@Instantiated(fulfilledByType: \"OakDoor\") public let doorBuilder: SendableErasedInstantiator<(), any Door>"]))
		// module: Doors package: Port
		import Base
		import Halls
		import Porches
		\(type("PlainNook", "fulfillingAdditionalTypes: [(any Nook).self]", conformance: "Nook", ["@Instantiated(onlyIfAvailable: true) public let shade: (any Shade)?"]))
		\(type("OakDoor", "fulfillingAdditionalTypes: [(any Door).self]", conformance: "Door", [lamp, "@Instantiated public let porchBuilder: Instantiator<Porch>"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let porchBuilder: Instantiator<Porch>"]))
		// module: App package: Port
		import Base
		import Doors
		import Halls
		import Porches
		\(type("PaperShade", "fulfillingAdditionalTypes: [(any Shade).self]", conformance: "Shade", ["@Received public let lamp: Lamp"]))
		\(type("Root", "isRoot: true", [lamp, "@Instantiated public let house: House"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
	}

	private var filesToDelete: [URL]
}

/// The declaration of a class whose initializer takes `declarations`.
private func type(_ name: String, _ arguments: String = "", conformance: String? = nil, _ declarations: [String]) -> String {
	let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
	return """
	@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
	public final class \(name): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
	\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
	}
	"""
}
