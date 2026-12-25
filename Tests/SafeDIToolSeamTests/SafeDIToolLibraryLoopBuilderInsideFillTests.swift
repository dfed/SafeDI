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

/// The library type `House` holds `doorBuilder`, a builder of `Door`, a library type of another module, whose place
/// `Passage` of `House`’s module fills. `Passage` receives `doorBuilder`, which closes a loop of builders, and leaves its
/// `window` to the app, whose `Pane` receives `doorBuilder` too. `Door` has no level among `House`’s own, so `Passage`’s
/// hands the builder on.
struct SafeDIToolLibraryLoopBuilderInsideFillTests: ~Copyable {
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

	@Test(arguments: Loop.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceInsideFillTheLoopsBuilder_whenFillOfTheLibraryItBuildsReceivesIt(loop: Loop, reversed: Bool) async throws {
		let app = loop.app
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: loop.doorBuildersRead,
			filesToDelete: &files,
		)
	}

	// MARK: Apps

	/// One app of the loop.
	struct Loop: Sendable, CustomTestStringConvertible {
		static let all = [
			Loop(),
			Loop(isRequiredByPane: true),
			Loop(isRequiredByPassage: false),
			Loop(builder: "SendableInstantiator"),
			Loop(forwardsLamp: true),
			Loop(hasCellar: true),
			Loop(passageIsLibraryType: true),
			Loop(isRequiredByPane: true, forwardsLamp: true, hasCellar: true, passageIsLibraryType: true),
		]

		/// Whether `Pane` requires the builder, or receives it only if available.
		var isRequiredByPane = false
		/// Whether what holds the place requires the builder, or receives it only if available.
		var isRequiredByPassage = true
		var builder = "Instantiator"
		/// Whether `Door` forwards a `Lamp`, which `Pane` reads.
		var forwardsLamp = false
		/// Whether a type stands between the type that receives the builder and the place.
		var hasCellar = false
		/// Whether `Passage` is a library type too, whose own place the type that receives the builder fills.
		var passageIsLibraryType = false

		var testDescription: String {
			([
				"\(isRequiredByPane ? "required" : "only if available") by Pane",
				"\(isRequiredByPassage ? "required" : "only if available") inside the fill",
				builder,
				forwardsLamp ? "Door forwards a lamp" : nil,
				hasCellar ? "place in a type beneath" : nil,
				passageIsLibraryType ? "Passage is a library type" : nil,
			] as [String?]).compactMap(\.self).joined(separator: ", ")
		}

		/// For each of the first four doors, each built with the builder that the window of the one before reads, whether its
		/// window has a builder and reads the door’s own lamp.
		var doorBuildersRead: String {
			let lamp = forwardsLamp ? "Lamp()" : ""
			return """
			{
				var door = Root().house.doorBuilder.instantiate(\(lamp))
				var reads = [String]()
				for _ in 0..<4 {
					let pane = door.hall.view as! Pane
					reads.append(\(forwardsLamp ? #"pane.lamp === door.lamp ? "own lamp" : "another lamp""# : #""no lamp""#))
					guard let doorBuilder = Optional(pane.doorBuilder) as? \(builder)<Door> else { return reads + ["no builder"] }
					door = doorBuilder.instantiate(\(lamp))
				}
				return reads
			}()
			"""
		}

		var app: LibraryOwnTreeApp {
			let place = "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"
			let received = isRequiredByPassage ? "@Received public let doorBuilder: \(builder)<Door>" : "@Received(onlyIfAvailable: true) public let doorBuilder: \(builder)<Door>?"
			let view = "public var view: (any Window)? { \(hasCellar ? "cellar.window" : "window") }"
			let holder = [received, hasCellar ? "@Instantiated public let cellar: Cellar" : place]
			let passage = passageIsLibraryType
				? """
				\(Self.type("Passage", conformances: ", Hall", arguments: ["generateDependencyTree: true", "fulfillingAdditionalTypes: [Hall.self]"], ["@Instantiated public let floor: any Floor"], body: "public var view: (any Window)? { floor.view }"))
				// module: Houses package: Shop
				import Doors
				\(Self.type("Carpet", conformances: ", Floor", arguments: ["fulfillingAdditionalTypes: [Floor.self]"], holder, body: view))
				"""
				: """
				// module: Houses package: Shop
				import Doors
				\(Self.type("Passage", conformances: ", Hall", arguments: ["fulfillingAdditionalTypes: [Hall.self]"], holder, body: view))
				"""
			let text = """
			// module: Doors package: Shop
			public protocol Window: AnyObject {}
			public protocol Hall: AnyObject { var view: (any Window)? { get } }
			public protocol Floor: AnyObject { var view: (any Window)? { get } }
			\(Self.type("Lamp", []))
			\(Self.type("Door", arguments: ["generateDependencyTree: true"], (forwardsLamp ? ["@Forwarded public let lamp: Lamp"] : []) + ["@Instantiated public let hall: any Hall"]))
			\(passage)
			\(hasCellar ? Self.type("Cellar", [place]) : "")
			\(Self.type("House", arguments: ["generateDependencyTree: true"], ["@Instantiated public let doorBuilder: \(builder)<Door>"]))
			// module: App package: Shop
			import Doors
			import Houses
			\(Self.type("Pane", conformances: ", Window", arguments: ["fulfillingAdditionalTypes: [Window.self]"], [isRequiredByPane ? "@Received public let doorBuilder: \(builder)<Door>" : "@Received(onlyIfAvailable: true) public let doorBuilder: \(builder)<Door>?"] + (forwardsLamp ? ["@Received public let lamp: Lamp"] : [])))
			\(Self.type("Root", arguments: ["isRoot: true"], ["@Instantiated public let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "loop-builder-inside-fill", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		private static func type(_ name: String, conformances: String = "", arguments: [String] = [], _ declarations: [String], body: String = "") -> String {
			let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
			public final class \(name): Instantiable\(conformances), @unchecked Sendable {
				public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
			\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
			\(body.isEmpty ? "" : "\t\(body)")
			}
			"""
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
