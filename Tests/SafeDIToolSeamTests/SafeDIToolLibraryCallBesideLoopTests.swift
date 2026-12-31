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

/// `Hall`, a library type, makes a lamp around a door that `OakDoor` fills, which leads round to the `Hall` by plain builders.
/// `Porch` opens the same door once by a `Sendable` builder. `House` holds a `Hall` of its own beside it, whose call the door’s
/// function serves too, though it’s on no way round the loop.
struct SafeDIToolLibraryCallBesideLoopTests: ~Copyable {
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

	/// The round that `Porch` opens has no lamp to hand on, but each `Hall` after it makes one.
	@Test(arguments: PlaceOfHall.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsHandleTheLampOfItsRound_whenCallBesideTheLoopSharesItsFunction(placeOfHall: PlaceOfHall, reversed: Bool) async throws {
		try await compareWithOneModule(app(placeOfHall: placeOfHall), reversed: reversed)
	}

	// MARK: Private

	enum PlaceOfHall: CaseIterable {
		/// `House` holds the `Hall` beside its `Porch`, a type of another library.
		case besideThePorch
		/// `Porch`, a type of `House`’s own module, holds it.
		case inThePorch
	}

	private func app(placeOfHall: PlaceOfHall) -> LibraryOwnTreeApp {
		let hall = "@Instantiated public let hall: Hall"
		let lamp = "@Instantiated public let lamp: Lamp"
		let doorBuilder = #"@Instantiated(fulfilledByType: "OakDoor") public let doorBuilder: SendableErasedInstantiator<(), any Door>"#
		let porchOfHalls = placeOfHall == .besideThePorch ? type("Porch", "generateDependencyTree: true", [doorBuilder]) : ""
		let porchOfHouses = placeOfHall == .inThePorch ? type("Porch", "generateDependencyTree: true", [doorBuilder, hall]) : ""
		return LibraryOwnTreeApp(name: "call-beside-loop", text: """
		// module: Halls package: Port
		public protocol Door: AnyObject, Sendable {}
		\(type("Lamp", "", []))
		\(type("Hall", "generateDependencyTree: true", [#"@Instantiated(fulfilledByType: "OakDoor") public let doorBuilder: ErasedInstantiator<(), any Door>"#, lamp]))
		\(porchOfHalls)
		// module: Doors package: Port
		import Halls
		public protocol Handle: AnyObject, Sendable {}
		\(type("OakDoor", "fulfillingAdditionalTypes: [(any Door).self]", conformance: "Door", [hall, #"@Instantiated(fulfilledByType: "BrassHandle") public let handleBuilder: ErasedInstantiator<(), any Handle>"#]))
		// module: Houses package: Port
		import Doors
		import Halls
		\(porchOfHouses)
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let porch: Porch"] + (placeOfHall == .besideThePorch ? [hall] : [])))
		// module: App package: Port
		import Doors
		import Halls
		import Houses
		\(type("BrassHandle", "fulfillingAdditionalTypes: [(any Handle).self]", conformance: "Handle", ["@Received public let lamp: Lamp"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House", lamp]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
	}

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}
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
