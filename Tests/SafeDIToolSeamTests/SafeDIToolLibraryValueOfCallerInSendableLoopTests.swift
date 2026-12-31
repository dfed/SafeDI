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

/// `Room`, a type of the library `Hall`, reads a lamp only if available and opens a shade that another module fills. `Hall` opens a
/// `Room` itself, which gets the lamp of whoever calls `Hall`, and one by way of a `Porch`, which makes a lamp of its own. The shade
/// leads round to the `Hall` by a `Sendable` builder.
struct SafeDIToolLibraryValueOfCallerInSendableLoopTests: ~Copyable {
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

	/// `House` takes the lamp for its `Hall` in a wrapper, which the builder of the next `Hall` captures. The order in which `Hall`
	/// declares its two ways to the shade doesn’t decide whether that wrapper is `Sendable`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundTheLampOfOneModule_whenOnlyOneWayToThePlaceMakesItAnew(reversed: Bool) async throws {
		try await compareWithOneModule(LibraryOwnTreeApp(name: "value-of-caller", text: """
		// module: Halls package: Port
		public protocol Shade: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		\(type("Lamp", "", []))
		\(type("Room", "", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?", "@Instantiated public let shade: any Shade"]))
		\(type("Porch", "", ["@Instantiated public let lamp: Lamp", "@Instantiated public let roomBuilder: Instantiator<Room>"]))
		\(type("Hall", "generateDependencyTree: true", ["@Instantiated public let roomBuilder: Instantiator<Room>", "@Instantiated public let porchBuilder: Instantiator<Porch>"]))
		// module: Houses package: Port
		import Halls
		\(type("PaperShade", "fulfillingAdditionalTypes: [(any Shade).self]", conformance: "Shade", ["@Instantiated public let nookBuilder: Instantiator<Nook>"]))
		\(type("Nook", "", ["@Instantiated public let window: any Window", "@Instantiated public let hallBuilder: SendableInstantiator<Hall>"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let hallBuilder: Instantiator<Hall>"]))
		// module: App package: Port
		import Halls
		import Houses
		\(type("GlassWindow", "fulfillingAdditionalTypes: [(any Window).self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let lamp: Lamp", "@Instantiated public let house: House"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true), reversed: reversed)
	}

	/// `Study` makes a lamp for the next `Hall`, and only one of the hall’s two ways to the shade makes another. The window beneath the
	/// shade reads the lamp of the way that led to it, so SafeDI follows the lamp to the `Porch` and, past it, to the `Study`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundTheLampOfOneModule_whenTheWayThatMakesNoneTakesTheOneOfTheRoundBefore(reversed: Bool) async throws {
		try await compareWithOneModule(LibraryOwnTreeApp(name: "lamp-of-study", text: """
		// module: Halls package: Port
		public protocol Shade: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		\(type("Lamp", "", []))
		\(type("Room", "", ["@Instantiated public let shade: any Shade"]))
		\(type("Porch", "", ["@Instantiated public let lamp: Lamp", "@Instantiated public let roomBuilder: Instantiator<Room>"]))
		\(type("Hall", "generateDependencyTree: true", ["@Instantiated public let porchBuilder: Instantiator<Porch>", "@Instantiated public let roomBuilder: Instantiator<Room>"]))
		// module: Houses package: Port
		import Halls
		\(type("PaperShade", "fulfillingAdditionalTypes: [(any Shade).self]", conformance: "Shade", ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?", "@Instantiated public let nook: Nook"]))
		\(type("Nook", "", ["@Instantiated public let studyBuilder: Instantiator<Study>", "@Received public let lamp: Lamp"]))
		\(type("Study", "", ["@Instantiated public let hallBuilder: Instantiator<Hall>", "@Instantiated public let lamp: Lamp"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let nookBuilder: Instantiator<Nook>"]))
		// module: App package: Port
		import Halls
		import Houses
		\(type("GlassWindow", "fulfillingAdditionalTypes: [(any Window).self]", conformance: "Window", ["@Received public let lamp: Lamp"]))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House", "@Instantiated public let lamp: Lamp"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true), reversed: reversed)
	}

	// MARK: Private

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
