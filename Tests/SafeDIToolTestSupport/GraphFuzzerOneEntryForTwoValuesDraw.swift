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

/// The mocks of `Screen` in which one entry of `SafeDIOverrides` stands for two lamps: one from above that the mock doesn’t
/// build, and one that `Vault` instantiates only if available and nothing in the module builds. They are listed cell by cell
/// rather than drawn by seed.
///
/// `Reader` reads the lamp from above, and `Shelf` stands beneath `Vault` and reads `Vault`’s. Where a test sets the entry,
/// each of them and `Vault` holds the test’s lamp. Where no test does, `Vault` and `Shelf` hold `nil`, as in an app, and the
/// others hold what `Screen` was forwarded, if anything. SafeDI 2.4.6 leaves `Vault` without the test’s lamp. A public mock
/// takes a parameter for the lamp from above and a builder for `Vault`’s, so there the entry stands for the first alone.
///
/// Every type’s name starts with `E<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerTemplateOracle` judges. No corpus graph changes with this draw.
///
/// The axes, all crossed with one another:
/// - What `Screen` does with the lamp from above: nothing, receives it only if available, or is forwarded it by value or as a
///   `LazilyInstantiated`. Where it is forwarded one, `Reader` receives it under another name, without which the mock offers
///   no entry. The mock of a `Screen` that is forwarded the lazy lamp is internal or public. A public one’s `Screen` may also
///   receive the lazy lamp only if available, where `Reader` reads what that lamp makes.
/// - How `Vault` is built: by value, by a builder or lazily.
/// - Whether `Screen` builds `Vault` itself or a type between them does.
/// - Whether `Shelf` receives the lamp under its own label or another.
/// - Declaration order: as written and reversed.
///
/// Cells not listed, each with its reason:
/// - `Vault` in a `SendableInstantiator`: the function that builds it can’t capture a lamp that isn’t `Sendable`, so it gets
///   the test’s lamp only as the manual says, which `GraphFuzzerSetOptionalMockValueDraw` draws.
/// - A type beneath that forwards the label again: `SafeDIToolMockForwardedOptionalOverrideTests` holds it.
/// - Two parents: `Screen` and the type between are the two that may build `Vault`, one at a time. What a loop hands in its
///   later rounds is held by `SafeDIToolMockLoopUnprovidedReleasedValueTests`.
/// - The integrations apart, and a module boundary: the graph is one module without a library type, which both write alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerOneEntryForTwoValuesDraw {
	/// What `Screen` does with the lamp from above.
	enum Outside: CaseIterable, Equatable {
		case unread
		case received
		case forwarded
		case forwardedLazily
		case forwardedLazilyInPublicMock
		case receivedLazilyInPublicMock
	}

	/// How a type builds `Vault`.
	enum Form: CaseIterable, Equatable {
		case value
		case builder
		case lazy
	}

	struct Cell: Equatable {
		let number: Int
		let outside: Outside
		let vault: Form
		/// Whether `Hall`, which `Screen` builds, builds `Vault`.
		let isBeneathHall: Bool
		let shelfRenamesLamp: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"E\(number)_"
		}

		var isPublicMock: Bool {
			switch outside {
			case .unread, .received, .forwarded, .forwardedLazily: false
			case .forwardedLazilyInPublicMock, .receivedLazilyInPublicMock: true
			}
		}
	}

	static let cells: [Cell] = Outside.allCases.flatMap { outside in
		Form.allCases.flatMap { vault in
			[false, true].flatMap { isBeneathHall in
				[false, true].flatMap { shelfRenamesLamp in
					[false, true].map { isReversed in
						(outside: outside, vault: vault, isBeneathHall: isBeneathHall, shelfRenamesLamp: shelfRenamesLamp, isReversed: isReversed)
					}
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(number: number, outside: choices.outside, vault: choices.vault, isBeneathHall: choices.isBeneathHall, shelfRenamesLamp: choices.shelfRenamesLamp, isReversed: choices.isReversed)
	}

	private typealias Member = (attribute: String, label: String, type: String)

	/// The only module of `cell`.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func declaration(_ name: String, macro: String = "@Instantiable", _ members: [Member]) -> String {
			let members = cell.isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(name): Instantiable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let lamp = "\(prefix)Lamp"
		let renamedLamp: Member = ("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: \(lamp).self, onlyIfAvailable: true)", "ownLamp", "\(lamp)?")
		let receivedLamp: Member = ("@Received(onlyIfAvailable: true)", "lamp", "\(lamp)?")
		let vault: Member = switch cell.vault {
		case .value: ("@Instantiated", "vault", "\(prefix)Vault")
		case .builder: ("@Instantiated", "vaultBuilder", "Instantiator<\(prefix)Vault>")
		case .lazy: ("@Instantiated", "vault", "LazilyInstantiated<\(prefix)Vault>")
		}
		let screensLamp: [Member] = switch cell.outside {
		case .unread: []
		case .received: [receivedLamp]
		case .forwarded: [("@Forwarded", "lamp", "\(lamp)?")]
		case .forwardedLazily, .forwardedLazilyInPublicMock: [("@Forwarded", "lamp", "LazilyInstantiated<\(lamp)>?")]
		case .receivedLazilyInPublicMock: [("@Received(onlyIfAvailable: true)", "lamp", "LazilyInstantiated<\(lamp)>?")]
		}
		let readersLamp: Member = switch cell.outside {
		case .unread, .received: receivedLamp
		case .forwarded, .receivedLazilyInPublicMock: renamedLamp
		case .forwardedLazily, .forwardedLazilyInPublicMock: ("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: LazilyInstantiated<\(lamp)>.self, onlyIfAvailable: true)", "ownLamp", "LazilyInstantiated<\(lamp)>?")
		}
		let declarations = [
			"""
			import SafeDI

			public final class \(lamp) {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}

			""",
			declaration("Screen", macro: "@Instantiable(generateMock: \(cell.isPublicMock ? ".public" : "true"))", screensLamp + [
				("@Instantiated", "reader", "\(prefix)Reader"),
				cell.isBeneathHall ? ("@Instantiated", "hall", "\(prefix)Hall") : vault,
			]),
			declaration("Reader", [readersLamp]),
			declaration("Vault", [
				("@Instantiated(onlyIfAvailable: true)", "lamp", "\(lamp)?"),
				("@Instantiated", "shelf", "\(prefix)Shelf"),
			]),
			declaration("Shelf", [cell.shelfRenamesLamp ? renamedLamp : receivedLamp]),
		] + (cell.isBeneathHall ? [declaration("Hall", [vault])] : [])
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": declarations.joined(separator: "\n")])]
	}

	/// The lamps that `Screen`, where it holds one, `Reader`, `Vault` and `Shelf` hold, without the test’s lamp and with it.
	static func probePaths(of cell: Cell) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = cell.typePrefix
		let choices: (argument: String?, entry: String, reads: [String], unset: String, set: String) = switch cell.outside {
		case .unread: (nil, "lamp", ["screen.reader.lamp?"], "nil", "set")
		case .received: (nil, "lamp", ["screen.lamp?", "screen.reader.lamp?"], "nil nil", "set set")
		case .forwarded: ("lamp: \(prefix)Lamp(\"forwarded\")", "lamp_\(prefix)Lamp", ["screen.lamp?", "screen.reader.ownLamp?"], "forwarded forwarded", "forwarded set")
		case .forwardedLazily, .forwardedLazilyInPublicMock: ("lamp: LazilyInstantiated { \(prefix)Lamp(\"forwarded\") }", "lamp_\(prefix)Lamp", ["screen.lamp?.instance", "screen.reader.ownLamp?.instance"], "forwarded forwarded", "set set")
		case .receivedLazilyInPublicMock: (nil, "lamp", ["screen.lamp?.instance", "screen.reader.ownLamp?"], "nil nil", "set set")
		}
		let vault = switch cell.vault {
		case .value: "vault"
		case .builder: "vaultBuilder.instantiate()"
		case .lazy: "vault.instance"
		}
		let reads = (choices.reads + ["vault.lamp?", "vault.shelf.\(cell.shelfRenamesLamp ? "ownLamp" : "lamp")?"]).map { "\($0).name ?? \"nil\"" }
		return [
			(name: "no lamp set", override: nil, expected: "\(choices.unset) nil nil"),
			(name: "lamp set", override: cell.isPublicMock ? "\(choices.entry): LazilyInstantiated { \(prefix)Lamp(\"set\") }" : "safeDIOverrides: .init(\(choices.entry): \(prefix)Lamp(\"set\"))", expected: "\(choices.set) \(cell.isPublicMock ? "nil nil" : "set set")"),
		].map { name, override, expected in
			.init(
				name: name,
				expression: "{ () -> String in let screen = \(prefix)Screen.mock(\([choices.argument, override].compactMap(\.self).joined(separator: ", "))); let vault = screen\(cell.isBeneathHall ? ".hall" : "").\(vault); return [\(reads.joined(separator: ", "))].joined(separator: \" \") }()",
				expected: expected,
			)
		}
	}

	static func graph(of cell: Cell) -> GraphFuzzerTemplateOracle.Graph {
		.init(name: "one entry for two values, cell \(cell.number)", modules: modules(of: cell), integration: .moduleInfo, probePaths: probePaths(of: cell))
	}
}
