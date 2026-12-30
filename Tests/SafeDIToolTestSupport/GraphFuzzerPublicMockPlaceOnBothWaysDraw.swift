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

/// The small finished apps in which a mock calls another module's public mock, and a plain and a `Sendable` way of the called
/// mock's loop lead to one open place. They are listed cell by cell rather than drawn by seed.
///
/// `Kit`'s `Reader` holds a lamp that nothing builds and builds `Screen` through an `Instantiator`; `Screen` holds a `Reader`
/// and builds itself through a `SendableInstantiator`. So `Screen`'s public mock takes a plain and a `Sendable` builder for the
/// one lamp of `Reader`. `App`'s `Window` can't build a `Screen` or an `Outer` itself, so its mock calls their public mock.
///
/// The rule the probes follow (`GraphFuzzerPublicMockBuildersInLoopDraw` states it): every lamp of the loop comes from the
/// `Sendable` builder, and `Outer`'s own lamp, which stands outside the loop, from the plain one. Each probe passes exactly the
/// builders that `Window.mock(…)` takes under that rule. All but an optional lamp's are required, so one more or one fewer doesn't
/// compile. Where the calling mock takes the plain builder in place of the `Sendable` one, none of the 20 cells
/// without an `Outer` compiles; SafeDI 2.4.6 fails 12 of them, those with a required lamp.
///
/// Every type's name starts with `C<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: every type's properties as written, and in reverse in the cells of odd number.
/// - Two parents: `Screen` beneath itself and `Reader`, and beneath `Outer` too in cells 4, 5 and 6, where `Lamp` stands beneath
///   `Outer` and `Reader`.
/// - Type spelling: `Lamp` as a class, and as a protocol, `any Lamp`, in cells 36 to 51.
/// - Integrations: both, by the bits of the cell's number, the SwiftPM plugin's in cells 4, 7 and 8 and the module-info one in
///   cells 5, 6 and 9. The 20 cells without an `Outer` are judged in both or in the plugin's alone.
///
/// Cells not drawn, each with its reason:
/// - A calling mock that is public itself: it hands every place it doesn't fill up in enums of its own and takes both builders,
///   which `GraphFuzzerPublicMockBuildersInLoopDraw` judges where a test calls it.
/// - `App` filling the lamp: `GraphFuzzerPublicMockPlaceInLoopDraw` draws it.
/// - The lamp in a `SendableInstantiator`: its place is a `Sendable` one on every way, so no plain builder reaches it.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPublicMockPlaceOnBothWaysDraw {
	/// How a type holds a lamp.
	enum LampForm: String, CaseIterable, Equatable {
		case value
		case onlyIfAvailable
		case instantiator
	}

	struct Cell: Equatable {
		let number: Int
		/// How `Reader`, a member of the loop, holds its lamp.
		let readerForm: LampForm
		/// How `Outer`, which holds the `Screen` that `App` reads, holds a lamp of its own; `nil` for no `Outer`.
		let outerForm: LampForm?
		/// Whether `Screen` also builds, through a `SendableInstantiator`, a `Panel` that holds a lamp by value. The `Sendable`
		/// builder then reaches places of two forms, and the plain one a place of `Reader`'s form alone.
		let hasPanel: Bool
		/// Whether `Lamp` is a protocol, so that every place is spelled `any Lamp`.
		let lampIsProtocol: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"C\(number)_"
		}
	}

	static let cells: [Cell] = classCells + classCells.filter { $0.readerForm != .instantiator && $0.outerForm != .instantiator }.enumerated().map { offset, cell in
		Cell(number: classCells.count + offset, readerForm: cell.readerForm, outerForm: cell.outerForm, hasPanel: cell.hasPanel, lampIsProtocol: true, isReversed: cell.isReversed)
	}

	/// The cells whose `Reader` holds a builder of lamps and that have no `Outer`. Their app doesn't compile when the SwiftPM plugin
	/// runs SafeDI: `Window`'s mock then holds functions that nothing calls, one of which returns `nil` for the builder. SafeDI
	/// 2.4.6's mock of these cells doesn't compile either.
	static let cellsWithAFaultUnderThePlugin = cells.filter(hasAFaultUnderThePlugin)

	/// The cells whose `Lamp` is a class.
	private static let classCells: [Cell] = LampForm.allCases.flatMap { readerForm in
		[nil, .value, .instantiator].flatMap { (outerForm: LampForm?) in
			[false, true].flatMap { hasPanel in
				[false, true].map { isReversed in
					(readerForm: readerForm, outerForm: outerForm, hasPanel: hasPanel, isReversed: isReversed)
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(number: number, readerForm: choices.readerForm, outerForm: choices.outerForm, hasPanel: choices.hasPanel, lampIsProtocol: false, isReversed: choices.isReversed)
	}

	/// The modules of `cell`: `Kit`, and `App`, which depends on it, each in a package of its own.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable(generateMock: .public)", initializer: String = "init", _ properties: [(label: String, type: String)]) -> String {
			let properties = cell.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable {
			    \(initializer)(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.type.hasSuffix("?") ? "@Instantiated(onlyIfAvailable: true)" : "@Instantiated") public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		func lamp(_ form: LampForm) -> (label: String, type: String) {
			let type = switch form {
			case .value: cell.lampIsProtocol ? "any \(prefix)Lamp" : "\(prefix)Lamp"
			case .onlyIfAvailable: cell.lampIsProtocol ? "(any \(prefix)Lamp)?" : "\(prefix)Lamp?"
			case .instantiator: "Instantiator<\(prefix)Lamp>"
			}
			return ("lamp", type)
		}
		// `Lamp` conforms by hand, so an `Instantiator` can build it and no module knows how.
		let kit = [cell.lampIsProtocol ? """
		public protocol \(prefix)Lamp: Sendable {
		    var name: String { get }
		}

		public final class \(prefix)PassedLamp: \(prefix)Lamp {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}

		""" : """
		public final class \(prefix)Lamp: Instantiable, Sendable {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}

		"""]
			+ (cell.hasPanel ? [type("Panel", [lamp(.value)])] : [])
			+ [
				type("Reader", [lamp(cell.readerForm), ("screenBuilder", "Instantiator<\(prefix)Screen>")]),
				type("Screen", [("reader", "\(prefix)Reader"), ("ownBuilder", "SendableInstantiator<\(prefix)Screen>")] + (cell.hasPanel ? [("panelBuilder", "SendableInstantiator<\(prefix)Panel>")] : [])),
			]
			+ (cell.outerForm.map { [type("Outer", [lamp($0), ("screen", "\(prefix)Screen")])] } ?? [])
		let window = type("Window", attribute: "@Instantiable(generateMock: true)", initializer: "public init", [
			cell.outerForm == nil ? ("screen", "\(prefix)Screen") : ("outer", "\(prefix)Outer"),
		])
		return [
			ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": "import SafeDI\n\n" + kit.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import Kit\nimport SafeDI\n\n" + window], dependencies: ["Kit"]),
		]
	}

	/// Reads the name of `Outer`'s lamp and of every lamp two ways into the loop.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		func name(of holder: String, _ form: LampForm) -> String {
			switch form {
			case .value: "\(holder).lamp.name"
			case .onlyIfAvailable: "\(holder).lamp?.name ?? \"nil\""
			case .instantiator: "\(holder).lamp.instantiate().name"
			}
		}
		let sendableLabel = cell.readerForm == .onlyIfAvailable ? "c\(cell.number)_LampOptionalSendableBuilder" : "c\(cell.number)_LampSendableBuilder"
		var builders = [(label: sendableLabel, name: "sendable")]
		if cell.readerForm == .onlyIfAvailable, cell.hasPanel {
			// The panel's lamp is required, so it has a builder of its own.
			builders.append(("c\(cell.number)_LampSendableBuilder", "sendable"))
		}
		if cell.outerForm != nil {
			builders.append(("c\(cell.number)_LampBuilder", "plain"))
		}
		let arguments = builders.sorted { $0.label < $1.label }.map { "\($0.label): { \(prefix)\(cell.lampIsProtocol ? "PassedLamp" : "Lamp")(\"\($0.name)\") }" }
		let window = "\(prefix)Window.mock(\(arguments.joined(separator: ", ")))"
		let screen = cell.outerForm == nil ? "window.screen" : "window.outer.screen"
		// The mocked round, and the rounds that the plain, the `Sendable` and both builders lead to.
		let screens = ["", ".reader.screenBuilder.instantiate()", ".ownBuilder.instantiate()", ".ownBuilder.instantiate().reader.screenBuilder.instantiate()", ".reader.screenBuilder.instantiate().ownBuilder.instantiate()"].map { screen + $0 }
		let reads = (cell.outerForm.map { [name(of: "window.outer", $0)] } ?? [])
			+ screens.flatMap { screen in
				[name(of: "\(screen).reader", cell.readerForm)] + (cell.hasPanel ? ["\(screen).panelBuilder.instantiate().lamp.name"] : [])
			}
		// Each name is a typed constant of its own: many `??` in one array literal take the compiler seconds to check.
		let statements = ["let window = \(window)"]
			+ reads.enumerated().map { "let name\($0.offset): String = \($0.element)" }
			+ ["return [\(reads.indices.map { "name\($0)" }.joined(separator: ", "))].joined(separator: \" \")"]
		return [
			.init(
				name: "builders",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: ((cell.outerForm == nil ? [] : ["plain"]) + screens.flatMap { _ in cell.hasPanel ? ["sendable", "sendable"] : ["sendable"] }).joined(separator: " "),
			),
		]
	}

	private static func hasAFaultUnderThePlugin(_ cell: Cell) -> Bool {
		cell.outerForm == nil && cell.readerForm == .instantiator
	}

	/// The integration `cells` judges `cell` in: the module-info one for each cell of `cellsWithAFaultUnderThePlugin`.
	private static func integration(of cell: Cell) -> MultiModuleIntegration {
		hasAFaultUnderThePlugin(cell) || cell.number.nonzeroBitCount.isMultiple(of: 2) ? .moduleInfo : .swiftPackagePlugin
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		graph(of: cell, integration: integration(of: cell))
	}

	/// The graph of a cell as the SwiftPM plugin runs SafeDI, whichever integration `cells` judges it in.
	static func graphUnderThePlugin(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		graph(of: cell, integration: .swiftPackagePlugin)
	}

	private static func graph(of cell: Cell, integration: MultiModuleIntegration) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "called mock's place on a plain and a Sendable way, cell \(cell.number)", modules: modules(of: cell), integration: integration, probePaths: probePaths(of: cell))
	}
}
