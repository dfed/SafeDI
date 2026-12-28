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

/// The small apps in which a public mock's loop builds a place before the value that the place is handed. They are listed cell
/// by cell rather than drawn by seed.
///
/// `Page` (`generateMock: .public`) leaves `gate` open and opens `Panel`, which builds a `Token`, holds a place of its own,
/// opens `Page` again and receives a `Twin`, which reads a `Token` too. The `Token` holds a place that is handed the builder of
/// `Page`. So in every round after the first the builder of `Page` comes before the round's `Token`, and `Page`'s place takes
/// the one value of that label that is there already: the mock's own.
///
/// The mock wrote `nil` for it, which doesn't compile where `Twin` requires the `Token`, and SafeDI 2.4.6 hands the mock's own.
/// No app can read what the place gets where `Twin` reads the `Token` only if available: SafeDI refuses a fill that reads it.
/// Those cells are here for the places and the `Twin` alone, whose values are 2.4.6's in every cell.
///
/// In half of the cells where `Twin` requires its `Token`, the `Token` builds a `Badge` that reads a `Token` only if available.
/// The panel's own is still being built there, so the badge gets nothing, in later rounds too: SafeDI 2.4.6 gives it nothing, and
/// so does the same tree in an app. A rule that hands places the mock's `Token` must not hand it to such a reader.
///
/// Every type's name starts with `V<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: all six orders of what `Panel` declares.
/// - Two parents: always, `Engine` beneath `Page` and `Panel` (cells 0, 1 and 2).
/// - Type spelling: `Token` held and received as itself, and as `any Coin` in cells 72 to 95, where `Panel` opens `Page` first.
/// - Integrations: the module-info one in cell 0, the SwiftPM plugin's in cell 1, and so on by the bits of the number.
///
/// Cells not drawn, each with its reason:
/// - `Panel` held by a `LazilyInstantiated`: some of its mocks don't compile on 2.4.6 either.
/// - A second module: `Page`'s mock is the module's own code, and what a caller hands it changes nothing in it.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPlaceBeforeValueInMockLoopDraw {
	/// A property of `Panel` whose order decides what the mock has built already.
	enum Member: CaseIterable, Equatable {
		case pageBuilder
		case token
		case engine
	}

	struct Cell: Equatable {
		let number: Int
		let panelBuilderIsSendable: Bool
		let pageBuilderIsSendable: Bool
		/// Whether `Twin` receives its `Token` only if available.
		let twinReadsTokenOnlyIfAvailable: Bool
		/// Whether the `Token` builds a `Badge`, which reads a `Token` only if available.
		let tokenHoldsReader: Bool
		/// Whether `Panel` holds its `Token` as `any Coin`, which its readers then receive.
		let tokenIsErased: Bool
		/// The order in which `Panel` declares these.
		let members: [Member]

		var typePrefix: String {
			"V\(number)_"
		}

		var hasSendableBuilder: Bool {
			panelBuilderIsSendable || pageBuilderIsSendable
		}

		/// Whether `Page`'s mock has to be handed a `Token`: `Twin` requires one as `any Coin`, which the mock can't build.
		var mockRequiresToken: Bool {
			tokenIsErased && !twinReadsTokenOnlyIfAvailable
		}
	}

	static let cells: [Cell] = plainCells + plainCells.filter { $0.members.first == .pageBuilder }.enumerated().map { offset, cell in
		Cell(
			number: plainCells.count + offset,
			panelBuilderIsSendable: cell.panelBuilderIsSendable,
			pageBuilderIsSendable: cell.pageBuilderIsSendable,
			twinReadsTokenOnlyIfAvailable: cell.twinReadsTokenOnlyIfAvailable,
			tokenHoldsReader: cell.tokenHoldsReader,
			tokenIsErased: true,
			members: cell.members,
		)
	}

	/// The cells whose `Token` is received as itself.
	private static let plainCells: [Cell] = [false, true].flatMap { panelBuilderIsSendable in
		[false, true].flatMap { pageBuilderIsSendable in
			[(false, false), (true, false), (false, true)].flatMap { twinReadsTokenOnlyIfAvailable, tokenHoldsReader in
				Member.allCases.flatMap { first in
					Member.allCases.filter { $0 != first }.map { second in
						(
							panelBuilderIsSendable: panelBuilderIsSendable,
							pageBuilderIsSendable: pageBuilderIsSendable,
							twinReadsTokenOnlyIfAvailable: twinReadsTokenOnlyIfAvailable,
							tokenHoldsReader: tokenHoldsReader,
							members: [first, second] + Member.allCases.filter { $0 != first && $0 != second },
						)
					}
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(
			number: number,
			panelBuilderIsSendable: choices.panelBuilderIsSendable,
			pageBuilderIsSendable: choices.pageBuilderIsSendable,
			twinReadsTokenOnlyIfAvailable: choices.twinReadsTokenOnlyIfAvailable,
			tokenHoldsReader: choices.tokenHoldsReader,
			tokenIsErased: false,
			members: choices.members,
		)
	}

	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", conformances: String = "", _ properties: [(declaration: String, label: String, type: String)]) -> String {
			"""
			\(attribute)
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable\(conformances) {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.declaration) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		/// A type that nothing builds, so each place of it takes a builder.
		func place(_ name: String) -> String {
			"""
			public final class \(prefix)\(name): Sendable {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}

			"""
		}
		func builder(isSendable: Bool, of name: String) -> String {
			"\(isSendable ? "Sendable" : "")Instantiator<\(prefix)\(name)>"
		}
		let token = cell.tokenIsErased ? "any \(prefix)Coin" : "\(prefix)Token"
		let optionalToken = cell.tokenIsErased ? "(any \(prefix)Coin)?" : "\(prefix)Token?"
		let types = [
			"public protocol \(prefix)Coin: AnyObject, Sendable {}\n",
			place("Engine"),
			place("Gear"),
			type("Token", conformances: ", \(prefix)Coin", [("@Instantiated", "gear", "\(prefix)Gear")] + (cell.tokenHoldsReader ? [("@Instantiated", "badge", "\(prefix)Badge")] : [])),
			type("Twin", [cell.twinReadsTokenOnlyIfAvailable ? ("@Received(onlyIfAvailable: true)", "token", optionalToken) : ("@Received", "token", token)]),
			type("Page", attribute: "@Instantiable(generateMock: .public)", [
				("@Instantiated", "panelBuilder", builder(isSendable: cell.panelBuilderIsSendable, of: "Panel")),
				("@Instantiated", "gate", "\(prefix)Engine"),
			]),
			type("Panel", cell.members.map { member in
				switch member {
				case .pageBuilder: ("@Instantiated", "pageBuilder", builder(isSendable: cell.pageBuilderIsSendable, of: "Page"))
				case .token: (cell.tokenIsErased ? "@Instantiated(fulfilledByType: \"\(prefix)Token\")" : "@Instantiated", "token", token)
				case .engine: ("@Instantiated", "engine", "\(prefix)Engine")
				}
			} + [("@Received", "twin", "\(prefix)Twin")]),
		]
		let reader = cell.tokenHoldsReader ? [type("Badge", [("@Received(onlyIfAvailable: true)", "token", optionalToken)])] : []
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + (types + reader).joined(separator: "\n")])]
	}

	/// Reads, two ways into the loop, whether each place holds what the test builds and each `Twin` the `Token` it passes, and that no `Badge` holds one.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		// A place that only `@Sendable` functions build takes a `@Sendable` builder alone.
		let builders = [("Engine", "Builder")]
			+ (cell.hasSendableBuilder ? [("Engine", "SendableBuilder")] : [])
			+ (cell.hasSendableBuilder && (cell.twinReadsTokenOnlyIfAvailable || cell.mockRequiresToken) ? [] : [("Gear", "Builder")])
			+ (cell.hasSendableBuilder ? [("Gear", "SendableBuilder")] : [])
		let builderArguments = builders.map { name, suffix in "v\(cell.number)_\(name)\(suffix): { \(prefix)\(name)(\"set\") }" }
		// The mock takes what it requires before what has a default.
		let arguments = cell.mockRequiresToken ? ["token: token"] + builderArguments : builderArguments + ["token: token"]
		let statements = [
			"let token = \(prefix)Token(gear: \(prefix)Gear(\"own\")\(cell.tokenHoldsReader ? ", badge: \(prefix)Badge(token: nil)" : ""))",
			"let page = \(prefix)Page.mock(\(arguments.joined(separator: ", ")))",
			"let first = page.panelBuilder.instantiate()",
			"let secondPage = first.pageBuilder.instantiate()",
			"let second = secondPage.panelBuilder.instantiate()",
			"let thirdPage = second.pageBuilder.instantiate()",
			"let twins: [String] = [first, second].map { $0.twin.token === token ? \"passed\" : \"other\" }",
			"let tokens: [\(prefix)Token] = [first, second].map { $0.token\(cell.tokenIsErased ? " as! \(prefix)Token" : "") }",
			"let gears: [String] = tokens.map { $0.gear.name }",
			"let badges: [String] = \(cell.tokenHoldsReader ? "tokens.map { $0.badge.token == nil ? \"nothing\" : \"another\" }" : "[]")",
			"return ([page.gate.name, secondPage.gate.name, thirdPage.gate.name, first.engine.name, second.engine.name] + gears + twins + badges).joined(separator: \" \")",
		]
		return [
			.init(
				name: "builders and token",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: "set set set set set set set passed passed" + (cell.tokenHoldsReader ? " nothing nothing" : ""),
			),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "mock's place before the value it is handed, cell \(cell.number)", modules: modules(of: cell), integration: cell.number.nonzeroBitCount.isMultiple(of: 2) ? .moduleInfo : .swiftPackagePlugin, probePaths: probePaths(of: cell))
	}
}
