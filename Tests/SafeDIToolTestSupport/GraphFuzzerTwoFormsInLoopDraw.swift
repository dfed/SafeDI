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

/// The small apps in which one type stands in two forms within one loop, as after a developer has changed only one of two
/// places to a `Sendable` form. They are listed cell by cell rather than drawn by seed.
///
/// `Browse`'s `Search` has a tree of its own. It makes an `Account`, holds `Kit`'s `Ledger` in one form and opens a `Player`,
/// which holds a `Ledger` in another form, under the same label or its own, and opens `Search` again. A `Ledger` receives the
/// account, so every one of them has to belong to the `Search` it is made under. Where a form hands over one instance, the
/// type that holds it also builds a `Row`, which receives the `Ledger` itself.
///
/// The probe walks three searches deep and reads, at each, whether both ledgers hold that search's account, whether a lazy
/// value stays one object and a builder makes a new one, and whether each `Row` got its holder's ledger. SafeDI 2.4.6 reads
/// the same in every cell.
///
/// Every type's name starts with `F<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - Both places in one form: there is no second form.
/// - A `Row` beneath a `Player` whose ledger has a label of its own: it would read `Search`'s, which the first `Row` reads.
/// - A `Ledger` that isn't `Sendable` beside a `Sendable` form: Swift refuses the app's own code.
/// - A mock: `GraphFuzzerMockValueInTwoFormsDraw` and `GraphFuzzerPlaceBesideLabelInTwoFormsDraw` list those.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerTwoFormsInLoopDraw {
	/// The form in which a type holds a `Ledger`.
	enum Form: CaseIterable, Equatable {
		case value
		case lazy
		case sendableLazy
		case builder
		case sendableBuilder

		func type(of type: String) -> String {
			switch self {
			case .value: type
			case .lazy: "LazilyInstantiated<\(type)>"
			case .sendableLazy: "SendableLazilyInstantiated<\(type)>"
			case .builder: "Instantiator<\(type)>"
			case .sendableBuilder: "SendableInstantiator<\(type)>"
			}
		}

		/// The step a probe takes from the property to a `Ledger`.
		var step: String {
			switch self {
			case .value: ""
			case .lazy, .sendableLazy: ".instance"
			case .builder, .sendableBuilder: ".instantiate()"
			}
		}

		/// Whether the form hands over one instance, which a type beneath the holder can receive.
		var holdsOneInstance: Bool {
			switch self {
			case .value, .lazy, .sendableLazy: true
			case .builder, .sendableBuilder: false
			}
		}
	}

	struct Cell: Equatable {
		let number: Int
		let searchForm: Form
		let playerForm: Form
		/// Whether `Player` holds its `Ledger` under a label of its own, and otherwise under `Search`'s.
		let playerHasOwnLabel: Bool
		/// Whether the loop's two steps are `SendableInstantiator`s.
		let stepsAreSendable: Bool
		/// Whether every type declares its properties in the opposite order.
		let isReversed: Bool
		let integration: MultiModuleIntegration

		var typePrefix: String {
			"F\(number)_"
		}

		var playerLabel: String {
			playerHasOwnLabel ? "spareLedger" : "ledger"
		}

		var searchHasRow: Bool {
			searchForm.holdsOneInstance
		}

		var playerHasRow: Bool {
			playerForm.holdsOneInstance && !playerHasOwnLabel
		}
	}

	/// Every ordered pair of two forms, with either label and either kind of step. The order of the properties and the
	/// integration change from cell to cell, so that each of them meets every form.
	static let cells: [Cell] = Form.allCases
		.flatMap { searchForm in Form.allCases.filter { $0 != searchForm }.map { (searchForm, $0) } }
		.enumerated()
		.flatMap { pair, forms in
			(0..<4).map { variant in
				Cell(
					number: pair * 4 + variant,
					searchForm: forms.0,
					playerForm: forms.1,
					playerHasOwnLabel: variant & 1 == 1,
					stepsAreSendable: variant & 2 == 2,
					isReversed: (pair + variant) & 1 == 1,
					integration: (pair + variant / 2) & 1 == 1 ? .moduleInfo : .swiftPackagePlugin,
				)
			}
		}

	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", _ properties: [(declaration: String, label: String, type: String)] = []) -> String {
			let properties = cell.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.declaration) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let step = cell.stepsAreSendable ? "SendableInstantiator" : "Instantiator"
		let row = (declaration: "@Instantiated", label: "row", type: "\(prefix)Row")
		let kit = [
			type("Account"),
			type("Ledger", [("@Received(onlyIfAvailable: true)", "account", "\(prefix)Account?")]),
		]
		let browse = [
			type("Search", attribute: "@Instantiable(generateDependencyTree: true)", [
				("@Instantiated", "account", "\(prefix)Account"),
				("@Instantiated", "ledger", cell.searchForm.type(of: "\(prefix)Ledger")),
				("@Instantiated", "playerBuilder", "\(step)<\(prefix)Player>"),
			] + (cell.searchHasRow ? [row] : [])),
			type("Player", [
				("@Received", "account", "\(prefix)Account"),
				("@Instantiated", cell.playerLabel, cell.playerForm.type(of: "\(prefix)Ledger")),
				("@Instantiated", "searchBuilder", "\(step)<\(prefix)Search>"),
			] + (cell.playerHasRow ? [row] : [])),
			// A module holds `Row` in every graph, so that one compile takes the graphs with and without it.
			type("Row", [("@Received", "ledger", "\(prefix)Ledger")]),
		]
		let app = type("Root", attribute: "@Instantiable(isRoot: true)", [("@Instantiated", "searchBuilder", "Instantiator<\(prefix)Search>")])
		return [
			ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": "import SafeDI\n\n" + kit.joined(separator: "\n")]),
			ModuleFixture(name: "Browse", packageName: "browsepkg", swiftFileContentByFilePath: ["Browse.swift": "import Kit\nimport SafeDI\n\n" + browse.joined(separator: "\n")], dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import Browse\nimport Kit\nimport SafeDI\n\n" + app], dependencies: ["Browse", "Kit"]),
		]
	}

	/// The probe of `cell`'s graph.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let searchLedger = "search.ledger\(cell.searchForm.step)"
		let playerLedger = "player.\(cell.playerLabel)\(cell.playerForm.step)"
		let reads = [
			"\(searchLedger).account === search.account",
			"\(playerLedger).account === search.account",
			"player.account === search.account",
			"\(searchLedger) === \(searchLedger)",
			"\(playerLedger) === \(playerLedger)",
			"\(searchLedger) !== \(playerLedger)",
		] + (cell.searchHasRow ? ["search.row.ledger === \(searchLedger)"] : [])
			+ (cell.playerHasRow ? ["player.row.ledger === \(playerLedger)"] : [])
		let expected = [true, true, true, cell.searchForm.holdsOneInstance, cell.playerForm.holdsOneInstance, true]
			+ (cell.searchHasRow ? [true] : [])
			+ (cell.playerHasRow ? [true] : [])
		let statements = [
			"var search = \(prefix)Root().searchBuilder.instantiate()",
			"var accounts = [ObjectIdentifier]()",
			"var kept = [AnyObject]()",
			"var reads = [[Bool]]()",
			"for _ in 0..<3 { let player = search.playerBuilder.instantiate(); reads.append([\(reads.joined(separator: ", "))]); accounts.append(ObjectIdentifier(search.account)); kept.append(search); search = player.searchBuilder.instantiate() }",
			"return \"\\(reads) accounts \\(Set(accounts).count)\"",
		]
		return [
			.init(
				name: "ledgers",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: "\([expected, expected, expected]) accounts 3",
			),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "one type in two forms in a loop, cell \(cell.number)", modules: modules(of: cell), integration: cell.integration, probePaths: probePaths(of: cell))
	}
}
