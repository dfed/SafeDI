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

/// The mocks of `Screen` in which one type requires a lamp as an optional `LazilyInstantiated`, so that the mock makes one, and
/// another reads the lamp itself only if available. They are listed cell by cell rather than drawn by seed.
///
/// An app gives `Reader` `nil`: an optional wrapper gives no instance. So does the mock, until a test sets how the lamp is
/// built. In a public mock, and in any other beside a `Shed`, `Reader` then holds the lamp of that wrapper, the same object that
/// `Holder` reads from it. In an ordinary mock without a `Shed` it still gets `nil`, as on SafeDI 2.4.6.
///
/// Every type’s name starts with `L<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerTemplateOracle` judges. No corpus graph changes with this draw.
///
/// The axes, all crossed with one another:
/// - How `Reader` is built: by value, by a builder or lazily.
/// - Whether `Screen` builds `Reader` itself or a type between them does.
/// - Whether `Reader` receives the lamp under its own label or another.
/// - Whether the lamp builds a bulb. A test then sets the lamp in its configuration, whole or by its bulb alone.
/// - Whether a type beside `Reader` instantiates a lamp of its own and builds a `Reader` with it, which holds that one always.
/// - Declaration order: as written and reversed.
/// - Whether the mock is a public one, which also takes the lamp as a parameter.
///
/// Cells not listed, each with its reason:
/// - `Reader` in a `SendableInstantiator` or beneath an `actor`: it gets `nil`, since the lamp may not be `Sendable`, which
///   `SafeDIToolMockSetLazyValueTests` holds with one that isn’t.
/// - Two parents beside each other and a loop: `GraphFuzzerSetLazyMockValueInLoopDraw` lists the ways into one.
/// - A lamp whose bulb is configured too, or that has a default-valued parameter: `SafeDIToolMockSetLazyValueTests` holds one
///   with both.
/// - A public mock passed the lamp’s wrapper: its `Reader` gets `nil`, as in an app that forwards one, which
///   `SafeDIToolMockSetLazyValueTests` holds.
/// - The integrations apart, and a module boundary: the graph is one module without a library type, which both write alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerSetLazyMockValueDraw {
	/// How a type builds `Reader`.
	enum Form: CaseIterable, Equatable {
		case value
		case builder
		case lazy
	}

	struct Cell: Equatable {
		let number: Int
		let reader: Form
		/// Whether `Hall`, which `Screen` builds, builds `Reader`.
		let isBeneathHall: Bool
		let readerRenamesLamp: Bool
		let lampBuildsBulb: Bool
		/// Whether `Screen` builds `Shed`, which instantiates a lamp and builds `Reader` too.
		let hasShed: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool
		let isPublic: Bool

		var typePrefix: String {
			"L\(number)_"
		}

		var handsSetLamp: Bool {
			isPublic || hasShed
		}
	}

	static let cells: [Cell] = Form.allCases.enumerated().flatMap { index, reader in
		(0..<64).map { choices -> Cell in
			Cell(
				number: 64 * index + choices,
				reader: reader,
				isBeneathHall: choices & 1 != 0,
				readerRenamesLamp: choices & 2 != 0,
				lampBuildsBulb: choices & 4 != 0,
				hasShed: choices & 8 != 0,
				isReversed: choices & 16 != 0,
				isPublic: choices & 32 != 0,
			)
		}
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
		let readersLamp: Member = cell.readerRenamesLamp
			? ("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: \(lamp).self, onlyIfAvailable: true)", "ownLamp", "\(lamp)?")
			: ("@Received(onlyIfAvailable: true)", "lamp", "\(lamp)?")
		let reader: Member = switch cell.reader {
		case .value: ("@Instantiated", "reader", "\(prefix)Reader")
		case .builder: ("@Instantiated", "readerBuilder", "Instantiator<\(prefix)Reader>")
		case .lazy: ("@Instantiated", "reader", "LazilyInstantiated<\(prefix)Reader>")
		}
		let screens: [Member] = [
			("@Instantiated", "holder", "\(prefix)Holder"),
			cell.isBeneathHall ? ("@Instantiated", "hall", "\(prefix)Hall") : reader,
		]
		let shed: [Member] = cell.hasShed ? [("@Instantiated", "shed", "\(prefix)Shed")] : []
		var declarations = [
			"import SafeDI\n",
			declaration("Lamp", cell.lampBuildsBulb ? [("@Instantiated", "bulb", "\(prefix)Bulb")] : []),
			declaration("Holder", [("@Received", "lamp", "LazilyInstantiated<\(lamp)>?")]),
			declaration("Reader", [readersLamp]),
			declaration("Screen", macro: "@Instantiable(generateMock: \(cell.isPublic ? ".public" : "true"))", screens + shed),
		]
		if cell.lampBuildsBulb {
			declarations.append(declaration("Bulb", []))
		}
		if cell.isBeneathHall {
			declarations.append(declaration("Hall", [reader]))
		}
		if cell.hasShed {
			declarations.append(declaration("Shed", [("@Instantiated", "lamp", lamp), ("@Instantiated", "reader", "\(prefix)Reader")]))
		}
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": declarations.joined(separator: "\n")])]
	}

	/// Whether `Reader` holds a lamp, whether it is the one that `Holder` reads, and whether what the test set is in it, without
	/// the test’s lamp and with it; and, where there is a `Shed`, whether its reader holds the lamp of `Shed`.
	static func probePaths(of cell: Cell) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = cell.typePrefix
		let reader = switch cell.reader {
		case .value: "reader"
		case .builder: "readerBuilder.instantiate()"
		case .lazy: "reader.instance"
		}
		let label = cell.readerRenamesLamp ? "ownLamp" : "lamp"
		let shed = cell.hasShed ? ", screen.shed.reader.\(label) === screen.shed.lamp" : ""
		let screen = "screen\(cell.isBeneathHall ? ".hall" : "")"
		func probe(_ name: String, make: String, argument: String, isSet: String, expected: String) -> GraphFuzzerTemplateDraw.ProbePath {
			.init(
				name: name,
				expression: "{ () -> String in \(make)let screen = \(prefix)Screen.mock(\(argument)); let lamp = \(screen).\(reader).\(label); return [lamp != nil, lamp === screen.holder.lamp?.instance, \(isSet)\(shed)].map { \"\\($0)\" }.joined(separator: \" \") }()",
				expected: expected + (cell.hasShed ? " true" : ""),
			)
		}
		let unset = probe("no lamp set", make: "", argument: "", isSet: "false", expected: "false false false")
		let handed = cell.handsSetLamp ? "true true true" : "false false false"
		guard cell.lampBuildsBulb else {
			return [
				unset,
				probe("lamp set", make: "let mine = \(prefix)Lamp(); ", argument: "safeDIOverrides: .init(lamp: { mine })", isSet: "lamp === mine", expected: handed),
			]
		}
		return [
			unset,
			probe("lamp set", make: "let mine = \(prefix)Lamp(bulb: \(prefix)Bulb()); ", argument: "safeDIOverrides: .init(lamp: .init({ _ in mine }))", isSet: "lamp === mine", expected: handed),
			probe("bulb set", make: "let mine = \(prefix)Bulb(); ", argument: "safeDIOverrides: .init(lamp: .init(bulb: { mine }))", isSet: "lamp?.bulb === mine", expected: handed),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerTemplateOracle.Graph {
		.init(name: "a set lazy value, cell \(cell.number)", modules: modules(of: cell), integration: .moduleInfo, probePaths: probePaths(of: cell))
	}
}
