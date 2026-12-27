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

/// A draw of properties built only if available whose types no `@Instantiable` type can fulfill, since they are spelled as an
/// array, a dictionary, a tuple, a closure, a metatype or `Void`, in an app with a library type: the shape of a fault where the
/// generated code named such a property without declaring it.
///
/// `Library` declares the library type `Crate`, which holds a `Lid` and, in some, a place `panel` that only `App` can fill.
/// `App` fills it with `Sheet`, and its `Root` holds the `Crate` and a `Shelf`, which in some builds itself again. Each of these
/// types declares up to two such properties, and in some a `Hook` beneath the `Shelf` receives the first one of the `Shelf`.
/// In some the `Root` also opens a `Page`, which forwards a value under the label of that first one and holds a `Shelf`.
/// Every type’s name starts with `L<seed>_`, or with `R<seed>_` where the properties are in reverse, so that the comparator
/// compiles many seeds’ apps into one batch.
///
/// The probes read each such property, on every second `Shelf` and beneath the `Page` too, and expect `nil`, and expect the
/// value that the `Page` forwards on the `Page` alone.
///
/// The axes of the shape matrix the draw draws:
/// - The type that declares the property: the library type, a type beneath it, a root, a type beside the library type, a fill.
/// - The spelling: drawn per property, nine of them, two of which hold a type of the library.
/// - Where the property stands among its type’s: drawn, and every type’s properties in reverse.
/// - A loop: none, through an `Instantiator`, and through a `SendableInstantiator`.
/// - A type that receives the property only if available: drawn.
/// - A value of the same label and type above the property: drawn, forwarded.
/// - Two parents: in part of the graphs. `Root`, `Page` and the shelf before it build `Shelf`.
///
/// Cells not drawn, each with its reason:
/// - A property typed as a type nothing declares: the base corpus draws it (`addingDependencyInstantiatedOnlyIfAvailable`).
/// - An implicitly unwrapped property: the macro refuses it.
/// - The SwiftPM plugin’s integration and a mock: other draws run them, and a mock binds such a property in code of its own.
///
/// Cost: the ordinary suite judges 40 seeds (`SafeDIToolGraphFuzzerUnbuildableSpellingDrawTests`), with its other tests
/// in less than 60 s of processor time in a debug build.
enum GraphFuzzerUnbuildableSpellingDraw {
	/// "ArrayNil" in ASCII.
	static let randomSeedMask: UInt64 = 0x41727261794E696C

	/// A type that declares such properties.
	enum Holder: String, CaseIterable {
		case crate
		case lid
		case sheet
		case shelf
		case root
	}

	/// How a `Shelf` builds the next one.
	enum Loop: CaseIterable {
		case none
		case plain
		case sendable
	}

	/// A property, and how many of its type’s other ones it stands behind.
	struct Extra: Equatable {
		let holder: Holder
		let label: String
		/// An index of `spellings`.
		let spelling: Int
		let position: Int
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let extras: [Extra]
		let hasPlace: Bool
		let loop: Loop
		let hookReceivesFirstOfShelf: Bool
		let pageForwardsFirstOfShelf: Bool

		/// The properties of the types the app builds.
		var builtExtras: [Extra] {
			extras.filter { hasPlace || $0.holder != .sheet }
		}

		/// The property of the `Shelf` that a `Hook` receives.
		var received: Extra? {
			hookReceivesFirstOfShelf ? extras.first { $0.holder == .shelf } : nil
		}

		/// The property of the `Shelf` whose label the value has that a `Page` forwards.
		var forwarded: Extra? {
			pageForwardsFirstOfShelf ? extras.first { $0.holder == .shelf } : nil
		}
	}

	/// The spellings, each with a value of it, of a library whose types’ names start with `prefix`.
	static func spellings(prefix: String) -> [(type: String, value: String)] {
		[
			("[String]?", "[\"a\"]"),
			("[\(prefix)Lid]?", "[]"),
			("[String?]?", "[nil]"),
			("[String: Int]?", "[\"a\": 1]"),
			("(width: Int, height: Int)?", "(width: 1, height: 2)"),
			("(() -> Void)?", "{}"),
			("(@Sendable (Int) -> String)?", "{ \"\\($0)\" }"),
			("\(prefix)Lid.Type?", "\(prefix)Lid.self"),
			("Void?", "()"),
		]
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let spellingCount = spellings(prefix: "").count
		var extras = [Extra]()
		for holder in Holder.allCases {
			for index in 0..<random.integer(in: 0...2) {
				extras.append(Extra(holder: holder, label: "\(holder.rawValue)\(index == 0 ? "First" : "Second")", spelling: random.integer(in: 0...(spellingCount - 1)), position: random.integer(in: 0...2)))
			}
		}
		return Draw(
			seed: seed,
			extras: extras,
			hasPlace: random.percentChance(60),
			loop: random.element(of: Loop.allCases),
			hookReceivesFirstOfShelf: random.percentChance(50),
			pageForwardsFirstOfShelf: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "unbuildable spelling seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probes of `draw`’s app: that it is built, and each property that no declaration fulfills.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let shelves = [""] + (draw.loop == .none ? [] : [".shelfBuilder.instantiate()"])
		let page = draw.forwarded.map { "root.pageBuilder.instantiate(\(spellings(prefix: prefix)[$0.spelling].value))" }
		let shelfOwners = ["root"] + (page.map { [$0] } ?? [])
		let everyShelf = shelfOwners.flatMap { owner in shelves.map { "\(owner).shelf\($0)" } }
		let reads = draw.builtExtras.flatMap { extra in
			switch extra.holder {
			case .crate: ["root.crate.\(extra.label)"]
			case .lid: ["root.crate.lid.\(extra.label)"]
			case .sheet: ["(root.crate.panel as! \(prefix)Sheet).\(extra.label)"]
			case .shelf: everyShelf.map { "\($0).\(extra.label)" }
			case .root: ["root.\(extra.label)"]
			}
		} + (draw.received.map { received in everyShelf.map { "\($0).hook.\(received.label)" } } ?? [])
		func readPath(_ read: String, expected: String) -> GraphFuzzerTemplateDraw.ProbePath {
			GraphFuzzerTemplateDraw.ProbePath(name: read, expression: "{ () -> String in let root = \(prefix)Root(); return \(read) == nil ? \"nil\" : \"a value\" }()", expected: expected)
		}
		let forwardedValue = page.flatMap { page in draw.forwarded.map { [readPath("\(page).\($0.label)", expected: "a value")] } } ?? []
		return [GraphFuzzerTemplateDraw.ProbePath(name: "root", expression: "withExtendedLifetime(\(prefix)Root()) { \"built\" }", expected: "built")] + forwardedValue + reads.map { readPath($0, expected: "nil") }
	}

	/// The modules of `draw`: `Library`, and `App` above it, with every type’s properties in reverse where `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let spellings = spellings(prefix: prefix)
		func type(_ name: String, _ holder: Holder?, isSeam: Bool = false, isRoot: Bool = false, conformances: String = "", _ declarations: [String]) -> String {
			var declarations = declarations
			for extra in draw.extras where extra.holder == holder {
				declarations.insert("@Instantiated(onlyIfAvailable: true) public let \(extra.label): \(spellings[extra.spelling].type)", at: min(extra.position, declarations.count))
			}
			return seamFixtureType(named: "\(prefix)\(name)", isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: conformances + ", @unchecked Sendable")
		}
		let nextShelf: [String] = switch draw.loop {
		case .none: []
		case .plain: ["@Instantiated public let shelfBuilder: Instantiator<\(prefix)Shelf>"]
		case .sendable: ["@Instantiated public let shelfBuilder: SendableInstantiator<\(prefix)Shelf>"]
		}
		let library = [
			"import SafeDI",
			"public protocol \(prefix)Panel: AnyObject, Sendable {}",
			type("Lid", .lid, []),
			type("Crate", .crate, isSeam: true, ["@Instantiated public let lid: \(prefix)Lid"] + (draw.hasPlace ? ["@Instantiated public let panel: any \(prefix)Panel"] : [])),
		]
		let app = [
			"import Library\nimport SafeDI",
			type("Shelf", .shelf, nextShelf + (draw.received == nil ? [] : ["@Instantiated public let hook: \(prefix)Hook"])),
			type("Root", .root, isRoot: true, ["@Instantiated public let shelf: \(prefix)Shelf", "@Instantiated public let crate: \(prefix)Crate"] + (draw.forwarded == nil ? [] : ["@Instantiated public let pageBuilder: Instantiator<\(prefix)Page>"])),
		] + (draw.received.map { [type("Hook", nil, ["@Received(onlyIfAvailable: true) public let \($0.label): \(spellings[$0.spelling].type)"])] } ?? [])
			+ (draw.forwarded.map { [type("Page", nil, ["@Forwarded public let \($0.label): \(spellings[$0.spelling].type)", "@Instantiated public let shelf: \(prefix)Shelf"])] } ?? [])
			+ (draw.hasPlace ? [
				type("Sheet", .sheet, conformances: ", \(prefix)Panel", [])
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Panel).self])\n"),
			] : [])
		return [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n\n")]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n\n")], dependencies: ["Library"]),
		]
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "R" : "L")\(draw.seed)_"
	}
}
