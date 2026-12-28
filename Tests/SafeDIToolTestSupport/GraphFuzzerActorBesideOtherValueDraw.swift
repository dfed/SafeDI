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

import Testing

/// The small finished apps of a library type `Shop` that holds an actor, `Clerk`, which leads to an open place that the app
/// fills. They are listed cell by cell rather than drawn by seed.
///
/// Swift lets the library's code make the actor only from what it surely gives away, so each cell compiles in Swift 6 only
/// where the generated code hands the actor a level that nothing else holds. What stands beside the actor and beside the place,
/// and in which order, decides how that level is held.
///
/// Every type's name starts with `A<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerTemplateOracle` judges. No corpus graph changes with this draw.
///
/// The axes, all crossed with one another:
/// - How `Shop` holds the actor: itself, by a builder or lazily.
/// - How the place is held: by value, by a builder or lazily.
/// - Whose place it is: the actor's own, or one of `Well`, a type of another library that the actor holds.
/// - Whether `Shop` builds a `Page` too, a class that isn't `Sendable`, before or after the actor.
/// - Whether the actor builds a `Sheet` too, which isn't `Sendable` either, before or after what leads to the place.
/// - Integrations: both, in turn.
///
/// The probe reads which ledger the app's `Pin`, which fills the place, was handed: the root's.
///
/// Two parents: none. The one type with an open place stands beneath one actor; `GraphFuzzerLibraryActorDraw` draws several.
///
/// Cells not listed, each with its reason:
/// - The actor's own place, held lazily, where `Shop` builds a `Page` too (`isRefusedBySwift`): Swift refuses the library's
///   code, as it refuses SafeDI 2.4.6's.
/// - A `Page` or a `Sheet` that is `Sendable`: Swift asks less of it than of one that isn't.
/// - A ledger that isn't `Sendable`: the root would share it with the actor, so Swift must refuse the app, which
///   `SafeDIToolSeamLevelSentToActorTests` holds.
/// - An actor in a loop or beneath a forwarded value: `GraphFuzzerLibraryActorDraw` draws both.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerActorBesideOtherValueDraw {
	/// How `Shop` holds the actor, or a type its place.
	enum Form: CaseIterable, Equatable {
		case value
		case builder
		case lazy
	}

	/// Where a type builds a value that has nothing to do with the place.
	enum OtherValue: CaseIterable, Equatable {
		case absent
		case before
		case after
	}

	struct Cell: Equatable {
		let number: Int
		let clerk: Form
		let place: Form
		/// Whether the place is one of `Well`, in another library, and not the actor's own.
		let isPlaceOfWell: Bool
		let page: OtherValue
		let sheet: OtherValue

		var typePrefix: String {
			"A\(number)_"
		}

		var integration: MultiModuleIntegration {
			number.isMultiple(of: 2) ? .moduleInfo : .swiftPackagePlugin
		}
	}

	static let cells: [Cell] = Form.allCases.flatMap { clerk in
		Form.allCases.flatMap { place in
			[false, true].flatMap { isPlaceOfWell in
				OtherValue.allCases.filter { !isRefusedBySwift(place: place, isPlaceOfWell: isPlaceOfWell, page: $0) }.flatMap { page in
					OtherValue.allCases.map { sheet in
						(clerk: clerk, place: place, isPlaceOfWell: isPlaceOfWell, page: page, sheet: sheet)
					}
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(number: number, clerk: choices.clerk, place: choices.place, isPlaceOfWell: choices.isPlaceOfWell, page: choices.page, sheet: choices.sheet)
	}

	/// Whether Swift refuses the library's code, as it does SafeDI 2.4.6's, so that no cell holds the shape.
	private static func isRefusedBySwift(place: Form, isPlaceOfWell: Bool, page: OtherValue) -> Bool {
		place == .lazy && !isPlaceOfWell && page != .absent
	}

	private typealias Member = (attribute: String, label: String, type: String)

	/// The modules of `cell`: `Wells`, `Shops`, which depends on it, and `App`, which depends on both.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func declaration(_ declared: String, macro: String = "@Instantiable", kind: String = "final class", firstStatement: String? = nil, further: String? = nil, _ members: [Member]) -> String {
			"""
			\(macro)
			public \(kind) \(prefix)\(declared) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(firstStatement.map { "        \($0)\n" } ?? "")\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())\(further.map { "    \($0)\n" } ?? "")}

			"""
		}
		func placing(_ other: Member, _ position: OtherValue, beside member: Member) -> [Member] {
			switch position {
			case .absent: [member]
			case .before: [other, member]
			case .after: [member, other]
			}
		}
		let libraryMacro = "@Instantiable(generateDependencyTree: true)"
		let place: (member: Member, read: String) = switch cell.place {
		case .value: (("@Instantiated", "cover", "any \(prefix)Cover"), "cover")
		case .builder: ((#"@Instantiated(fulfilledByType: "\#(prefix)Cover")"#, "coverBuilder", "ErasedInstantiator<(), any \(prefix)Cover>"), "coverBuilder.instantiate()")
		case .lazy: (("@Instantiated", "cover", "LazilyInstantiated<any \(prefix)Cover>"), "cover.instance")
		}
		let clerk: Member = switch cell.clerk {
		case .value: ("@Instantiated", "clerk", "\(prefix)Clerk")
		case .builder: ("@Instantiated", "clerkBuilder", "Instantiator<\(prefix)Clerk>")
		case .lazy: ("@Instantiated", "clerk", "LazilyInstantiated<\(prefix)Clerk>")
		}
		let ledgerIdentifier = "public let ledgerIdentifier: ObjectIdentifier"
		let wells = """
		import SafeDI

		public protocol \(prefix)Cover {
		    var ledgerIdentifier: ObjectIdentifier { get }
		}


		""" + (cell.isPlaceOfWell ? declaration("Well: Instantiable", macro: libraryMacro, [place.member]) : "")
		let leadsToPlace: Member = cell.isPlaceOfWell ? ("@Instantiated", "well", "\(prefix)Well") : place.member
		let shops = [
			"import SafeDI\nimport Wells\n",
			declaration("Page: Instantiable", []),
			declaration("Sheet: Instantiable", []),
			declaration(
				"Clerk: Instantiable",
				kind: "actor",
				firstStatement: "ledgerIdentifier = \(cell.isPlaceOfWell ? "well." : "")\(place.read).ledgerIdentifier",
				further: "nonisolated \(ledgerIdentifier)",
				placing(("@Instantiated", "sheet", "\(prefix)Sheet"), cell.sheet, beside: leadsToPlace),
			),
			declaration("Shop: Instantiable", macro: libraryMacro, placing(("@Instantiated", "page", "\(prefix)Page"), cell.page, beside: clerk)),
		]
		let app = [
			"import SafeDI\nimport Shops\nimport Wells\n",
			declaration("Ledger: Instantiable, Sendable", []),
			declaration(
				"Pin: Instantiable, \(prefix)Cover",
				macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Cover).self])",
				firstStatement: "ledgerIdentifier = ObjectIdentifier(ledger)",
				further: ledgerIdentifier,
				[("@Received", "ledger", "\(prefix)Ledger")],
			),
			declaration("Root: Instantiable", macro: "@Instantiable(isRoot: true)", [
				("@Instantiated", "ledger", "\(prefix)Ledger"),
				("@Instantiated", "shop", "\(prefix)Shop"),
			]),
		]
		return [
			ModuleFixture(name: "Wells", packageName: "shoppkg", swiftFileContentByFilePath: ["Wells.swift": wells]),
			ModuleFixture(name: "Shops", packageName: "shoppkg", swiftFileContentByFilePath: ["Shops.swift": shops.joined(separator: "\n")], dependencies: ["Wells"]),
			ModuleFixture(name: "App", packageName: "shoppkg", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Wells", "Shops"]),
		]
	}

	static func probePaths(of cell: Cell) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let clerk = switch cell.clerk {
		case .value: "clerk"
		case .builder: "clerkBuilder.instantiate()"
		case .lazy: "clerk.instance"
		}
		return [.init(
			name: "ledger of the pin beneath the actor",
			expression: "{ () -> String in let root = \(cell.typePrefix)Root(); return root.shop.\(clerk).ledgerIdentifier == ObjectIdentifier(root.ledger) ? \"root's\" : \"other\" }()",
			expected: "root's",
		)]
	}

	static func graph(of cell: Cell) -> GraphFuzzerTemplateOracle.Graph {
		.init(name: "actor beside another value, cell \(cell.number)", modules: modules(of: cell), integration: cell.integration, probePaths: probePaths(of: cell))
	}
}
