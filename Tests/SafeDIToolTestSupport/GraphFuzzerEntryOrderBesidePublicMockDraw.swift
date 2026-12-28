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

/// The small apps whose mock takes an entry of `SafeDIOverrides` for a value beside one for another module’s public mock that is
/// forwarded such a value. They are listed cell by cell rather than drawn by seed.
///
/// `Root` (module `Feature`) builds a `Log` and makes `House` (module `Homes`, `generateMock: .public`) through a builder, which
/// forwards it a `Log`. `House` builds `Lamp` (module `Kit`), whose place `Feature`’s `Shade` fills, which reads the `Log` that
/// `House` was forwarded.
///
/// The probe calls `Root.mock(…)` with every entry in SafeDI 2.4.6’s order, so an entry that moved doesn’t compile, and reads that
/// each `Log` that a test hands over arrives at its reader. SafeDI 2.4.6 lists the entries in the order in which `Root` declares
/// its properties, but for one case (`Cell.listsLogFirst`).
///
/// Every type’s name starts with `N<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
///
/// Cells not listed, each with its reason:
/// - A `House` whose initializer other modules can call: `Root`’s mock then builds it itself, with an entry per type.
/// - A `House` that `Root` holds by value or lazily: nothing can forward it a `Log`.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerEntryOrderBesidePublicMockDraw {
	/// What `Shade`, or the place it fills, brings beside its `Log`.
	enum Fill: CaseIterable, Equatable {
		case plain
		/// `Shade` makes a `Bulb` through a builder.
		case withBuilder
		/// The same, through a `Sendable` builder.
		case withSendableBuilder
		/// `Shade` makes a `Ring`, which makes the next.
		case withLoop
		/// The place itself takes a `Sendable` builder of the `Shade`.
		case ofSendablePlace
	}

	struct Cell: Equatable {
		let number: Int
		let fill: Fill
		/// Whether `Root`’s builder of the `House` is `Sendable`.
		let houseBuilderIsSendable: Bool
		/// Whether `Root` also builds a `Zone`, which makes a `House` through a `Sendable` builder and builds a `Log`.
		let hasZone: Bool
		/// Whether `Root` declares its `Log` before the builder of the `House`.
		let rootDeclaresLogFirst: Bool

		var typePrefix: String {
			"N\(number)_"
		}

		/// Whether the entry for the `Log` stands before the one for the `House`. It does too where `Root` declares it second, if no
		/// call of the `House` has a fill that is `Sendable`, stands in a `@Sendable` function, or makes a loop or a `Sendable` builder.
		var listsLogFirst: Bool {
			rootDeclaresLogFirst || !hasSendableOrLoopedFill
		}

		/// Whether the entries stand in another order than those of a mock that builds `Root`’s `Log` first for every fill.
		var hasShapeOfFault: Bool {
			!listsLogFirst
		}

		private var hasSendableOrLoopedFill: Bool {
			switch fill {
			case .plain, .withBuilder: houseBuilderIsSendable || hasZone
			case .withSendableBuilder, .withLoop, .ofSendablePlace: true
			}
		}
	}

	static let cells: [Cell] = Fill.allCases.flatMap { fill in
		[false, true].flatMap { houseBuilderIsSendable in
			[false, true].flatMap { hasZone in
				[false, true].map { rootDeclaresLogFirst in
					(fill: fill, houseBuilderIsSendable: houseBuilderIsSendable, hasZone: hasZone, rootDeclaresLogFirst: rootDeclaresLogFirst)
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(
			number: number,
			fill: choices.fill,
			houseBuilderIsSendable: choices.houseBuilderIsSendable,
			hasZone: choices.hasZone,
			rootDeclaresLogFirst: choices.rootDeclaresLogFirst,
		)
	}

	/// The modules of `cell`: `Kit`, `Homes` above it, and `Feature` above both, in one package.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", conformances: String = "", initializerAccess: String = "public ", _ properties: [(declaration: String, label: String, type: String)] = []) -> String {
			"""
			\(attribute)
			public final class \(prefix)\(name): Instantiable\(conformances), @unchecked Sendable {
			    \(initializerAccess)init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.declaration) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let calledMock = "@Instantiable(generateDependencyTree: true, generateMock: .public)"
		let log = (declaration: "@Instantiated", label: "log", type: "\(prefix)Log")
		let shade = cell.fill == .ofSendablePlace
			? (declaration: "@Instantiated(fulfilledByType: \"\(prefix)Shade\")", label: "shade", type: "SendableErasedInstantiator<(), any \(prefix)Shading>")
			: (declaration: "@Instantiated", label: "shade", type: "any \(prefix)Shading")
		let kit = [
			"import SafeDI\n",
			"public protocol \(prefix)Shading {}\n",
			type("Log"),
			type("Lamp", attribute: calledMock, initializerAccess: "", [shade]),
		]
		let homes = [
			"import Kit\nimport SafeDI\n",
			type("House", attribute: calledMock, initializerAccess: "", [
				("@Forwarded", "log", "\(prefix)Log"),
				("@Instantiated", "lamp", "\(prefix)Lamp"),
			]),
		]
		let besideLog: [(declaration: String, label: String, type: String)] = switch cell.fill {
		case .plain, .ofSendablePlace: []
		case .withBuilder: [("@Instantiated", "bulbBuilder", "Instantiator<\(prefix)Bulb>")]
		case .withSendableBuilder: [("@Instantiated", "bulbBuilder", "SendableInstantiator<\(prefix)Bulb>")]
		case .withLoop: [("@Instantiated", "ringBuilder", "Instantiator<\(prefix)Ring>")]
		}
		let house = (declaration: "@Instantiated", label: "houseBuilder", type: "\(cell.houseBuilderIsSendable ? "Sendable" : "")Instantiator<\(prefix)House>")
		let ofRoot = [house, log] + (cell.hasZone ? [(declaration: "@Instantiated", label: "zone", type: "\(prefix)Zone")] : [])
		let feature = [
			"import Homes\nimport Kit\nimport SafeDI\n",
			type("Shade", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Shading).self])", conformances: ", \(prefix)Shading", [("@Received", "log", "\(prefix)Log")] + besideLog),
			type("Bulb"),
			type("Ring", [("@Instantiated", "ringBuilder", "Instantiator<\(prefix)Ring>")]),
		] + (cell.hasZone ? [type("Zone", [("@Instantiated", "houseBuilder", "SendableInstantiator<\(prefix)House>"), log])] : []) + [
			type("Root", attribute: "@Instantiable(isRoot: true, generateMock: true)", cell.rootDeclaresLogFirst ? ofRoot.reversed() : ofRoot),
		]
		return [
			ModuleFixture(name: "Kit", packageName: "apppackage", swiftFileContentByFilePath: ["Kit.swift": kit.joined(separator: "\n")]),
			ModuleFixture(name: "Homes", packageName: "apppackage", swiftFileContentByFilePath: ["Homes.swift": homes.joined(separator: "\n")], dependencies: ["Kit"]),
			ModuleFixture(name: "Feature", packageName: "apppackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")], dependencies: ["Kit", "Homes"]),
		]
	}

	/// The probe of `cell`’s graph: whether `Root` holds the `Log` that a test sets, and the `Shade` the one that `House` is forwarded.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let house = "houseBuilder: \(cell.houseBuilderIsSendable ? "{ .init() }" : ".init()")"
		let entries = cell.listsLogFirst ? ["log: { log }", house] : [house, "log: { log }"]
		let zone = cell.hasZone ? ["zone: .init()"] : []
		let allEntries = cell.rootDeclaresLogFirst ? zone + entries : entries + zone
		let shade = cell.fill == .ofSendablePlace ? "house.lamp.shade.instantiate()" : "house.lamp.shade"
		let statements = [
			"let log = \(prefix)Log()",
			"let root = \(prefix)Root.mock(safeDIOverrides: .init(\(allEntries.joined(separator: ", "))))",
			"let forwarded = \(prefix)Log()",
			"let house = root.houseBuilder.instantiate(forwarded)",
			"return \"\\(root.log === log) \\((\(shade) as! \(prefix)Shade).log === forwarded)\"",
		]
		return [
			.init(
				name: "logs",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: "true true",
			),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "entry order beside a public mock, cell \(cell.number)", modules: modules(of: cell), probePaths: probePaths(of: cell))
	}
}
