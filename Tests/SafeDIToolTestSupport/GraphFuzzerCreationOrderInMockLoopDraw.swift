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

/// The small apps in which a type in a public mock’s loop builds a property that leads back to the mocked type beside one whose
/// label a place takes. They are listed cell by cell rather than drawn by seed.
///
/// `Page` (`generateMock: .public`) opens `Panel`, which builds a `Drawer`, whose builder makes the next `Page`, a `token` and an
/// `Engine`, which no type builds, so that the mock takes a builder of it. `Panel` receives a `Twin`, which reads a `Token`, so the
/// mock hands the place of the `Engine` a `token` too. The new mocks once built `Panel`’s own `token` before the `Drawer` for that
/// place, where SafeDI 2.4.6 builds a type’s properties in the order in which it declares them.
///
/// The probe reads, for two rounds of the loop, in which order `Panel`’s properties are created: those that SafeDI builds in
/// declared order, then the `Engine`. SafeDI 2.4.6 reads the same in every cell.
///
/// Every type’s name starts with `O<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - A `Drawer` held by a lazy wrapper or a builder: nothing creates it with its `Panel`.
/// - A `Token` that needs a place itself: `GraphFuzzerPlaceBeforeValueInMockLoopDraw` lists it.
/// - A second module: `Page`’s mock is the module’s own code, and what a caller hands it changes nothing in it.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerCreationOrderInMockLoopDraw {
	/// A property of `Panel` whose creation the probe sees.
	enum Member: String, CaseIterable, Equatable {
		case drawer
		case token
		case engine
	}

	/// Which of the loop’s two builders is `Sendable`.
	enum SendableBuilder: CaseIterable, Equatable {
		case none
		case ofPanel
		case ofPage
	}

	struct Cell: Equatable {
		let number: Int
		/// The order in which `Panel` declares these.
		let members: [Member]
		/// Whether `Panel`’s `token` is a `Badge`, a type that no place takes.
		let tokenIsBadge: Bool
		/// Whether `Twin` receives its `Token` only if available.
		let twinReadsTokenOnlyIfAvailable: Bool
		let sendableBuilder: SendableBuilder

		var typePrefix: String {
			"O\(number)_"
		}

		/// Whether the new mocks created the `token` before the `Drawer`, which `Panel` declares first.
		var hasShapeOfFault: Bool {
			members.first { $0 != .engine } == .drawer
		}
	}

	static let cells: [Cell] = SendableBuilder.allCases.flatMap { sendableBuilder in
		[false, true].flatMap { tokenIsBadge in
			[false, true].flatMap { twinReadsTokenOnlyIfAvailable in
				Member.allCases.flatMap { first in
					Member.allCases.filter { $0 != first }.map { second in
						(
							members: [first, second] + Member.allCases.filter { $0 != first && $0 != second },
							tokenIsBadge: tokenIsBadge,
							twinReadsTokenOnlyIfAvailable: twinReadsTokenOnlyIfAvailable,
							sendableBuilder: sendableBuilder,
						)
					}
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(
			number: number,
			members: choices.members,
			tokenIsBadge: choices.tokenIsBadge,
			twinReadsTokenOnlyIfAvailable: choices.twinReadsTokenOnlyIfAvailable,
			sendableBuilder: choices.sendableBuilder,
		)
	}

	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", creation: Member? = nil, _ properties: [(declaration: String, label: String, type: String)] = []) -> String {
			"""
			\(attribute)
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())\(creation.map { "        \(prefix)Creations.shared.names.append(\"\($0.rawValue)\")\n" } ?? "")    }

			\(properties.map { "    \($0.declaration) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func builder(isSendable: Bool, of name: String) -> String {
			"\(isSendable ? "Sendable" : "")Instantiator<\(prefix)\(name)>"
		}
		let types = [
			"""
			public final class \(prefix)Creations: @unchecked Sendable {
			    public static let shared = \(prefix)Creations()
			    public var names = [String]()
			}

			public final class \(prefix)Engine: Sendable {
			    public init() {}
			}

			""",
			type("Token", creation: .token),
			type("Badge", creation: .token),
			type("Twin", [cell.twinReadsTokenOnlyIfAvailable ? ("@Received(onlyIfAvailable: true)", "token", "\(prefix)Token?") : ("@Received", "token", "\(prefix)Token")]),
			type("Page", attribute: "@Instantiable(generateMock: .public)", [
				("@Instantiated", "panelBuilder", builder(isSendable: cell.sendableBuilder == .ofPanel, of: "Panel")),
			]),
			type("Drawer", creation: .drawer, [
				("@Instantiated", "pageBuilder", builder(isSendable: cell.sendableBuilder == .ofPage, of: "Page")),
			]),
			type("Panel", cell.members.map { member in
				switch member {
				case .drawer: ("@Instantiated", "drawer", "\(prefix)Drawer")
				case .token: ("@Instantiated", "token", "\(prefix)\(cell.tokenIsBadge ? "Badge" : "Token")")
				case .engine: ("@Instantiated", "engine", "\(prefix)Engine")
				}
			} + [("@Received", "twin", "\(prefix)Twin")]),
		]
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + types.joined(separator: "\n")])]
	}

	/// The probe of `cell`’s graph: what each of two rounds of the loop creates, in order.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		// A place that only `@Sendable` functions build takes a `@Sendable` builder alone. Its label follows the name of its type.
		let engineLabel = "\(prefix.lowercased())\(cell.sendableBuilder == .none ? "EngineBuilder" : "EngineSendableBuilder")"
		let creations = "\(prefix)Creations.shared.names"
		let statements = [
			"let page = \(prefix)Page.mock(\(engineLabel): { \(creations).append(\"engine\"); return \(prefix)Engine() })",
			"\(creations) = []",
			"let panel = page.panelBuilder.instantiate()",
			"let first = \(creations)",
			"let secondPage = panel.drawer.pageBuilder.instantiate()",
			"\(creations) = []",
			"_ = secondPage.panelBuilder.instantiate()",
			"return (first + [\"|\"] + \(creations)).joined(separator: \" \")",
		]
		let round = (cell.members.filter { $0 != .engine } + [.engine]).map(\.rawValue).joined(separator: " ")
		return [
			.init(
				name: "creations",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: "\(round) | \(round)",
			),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "creation order in a mock’s loop, cell \(cell.number)", modules: modules(of: cell), probePaths: probePaths(of: cell))
	}
}
