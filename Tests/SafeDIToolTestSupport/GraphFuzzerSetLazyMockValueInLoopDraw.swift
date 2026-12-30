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

/// The mocks of `Porch` in which `Room` requires a lamp as an optional `LazilyInstantiated`, so that the mock makes one, and a
/// type on a dependency loop reads the lamp itself only if available. They are listed cell by cell rather than drawn by seed.
///
/// `Hall` builds `Desk` through `deskBuilder`, `Desk` builds `Shed` through `shed`, and `Shed` builds `Hall` again through
/// `hallBuilder`. `Porch` enters the loop through one to three properties. An app gives the reader `nil`: an optional wrapper
/// gives no instance. So does the mock, until a test sets how the lamp is built. A public mock then hands it to the first reader
/// that each property leads to. Any other mock does so in fewer of these cells, which `handedLamps` lists: those where SafeDI
/// 2.4.6 does in either order of the properties. In loops that aren’t listed here the two can differ.
///
/// Every type’s name starts with `N<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerTemplateOracle` judges. No corpus graph changes with this draw.
///
/// The axes, all crossed with one another:
/// - Through which properties `Porch` enters the loop: every one to three of `Entry.allCases`, leaving out a second `Hall` or
///   `Desk` without the first, which is the same mock with another name.
/// - Whether `Desk` reads the lamp itself or builds `Nook`, outside the loop, which does.
/// - Whether `Shed` makes a lamp of its own lazily, at once or not at all.
/// - Whether the mock is a public one, and for the others the declaration order: as written and reversed.
///
/// Cells not listed, each with its reason:
/// - A loop that two types read the lamp on: 2.4.6 answers a few of them otherwise, by the names of the properties.
/// - A type between `Porch` and the loop: `SafeDIToolMockSetLazyValueTests` holds those.
/// - Later rounds: `SafeDIToolMockSetLazyValueTests` holds one, and `Shed`’s own lamp reaches them where it makes one.
/// - The integrations apart, and a module boundary: the graph is one module without a library type, which both write alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerSetLazyMockValueInLoopDraw {
	/// A property through which `Porch` enters the loop. `hallBuilder`, `deskBuilder` and `shed` are declared as the loop itself
	/// declares them.
	enum Entry: Equatable {
		case hall
		case otherHall
		case desk
		case otherDesk
		case shed
		case hallBuilder
		case deskBuilder
	}

	/// How `Shed` makes a lamp of its own.
	enum LampOfShed: CaseIterable, Equatable {
		case lazily
		case atOnce
		case none
	}

	/// Which type reads the lamp, and what `Shed` makes.
	enum Situation: Hashable {
		case deskBesideLazyLamp
		case deskBesideNoLamp
		case nookBesideLazyLamp
		case nookBesideNoLamp
	}

	struct Cell: Equatable {
		let number: Int
		let entries: [Entry]
		/// Whether the first reader behind each entry gets what a test sets, unless `Shed` made a lamp on the way to it.
		let handsLamp: Bool
		let isReadByNook: Bool
		let lampOfShed: LampOfShed
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool
		let isPublic: Bool

		var typePrefix: String {
			"N\(number)_"
		}
	}

	/// The ways into the loop, each with the situations in which 2.4.6’s ordinary mock hands the readers what a test sets, in the
	/// order written, reversed or both. Where `Shed` makes its lamp at once, 2.4.6 hands it on through each of them.
	static let handedLamps: [(entries: [Entry], situations: Set<Situation>)] = [
		([.hall], [.deskBesideNoLamp, .nookBesideNoLamp]),
		([.desk], [.deskBesideLazyLamp]),
		([.shed], []),
		([.hallBuilder], []),
		([.deskBuilder], []),
		([.hall, .otherHall], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideLazyLamp, .nookBesideNoLamp]),
		([.hall, .desk], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideLazyLamp, .nookBesideNoLamp]),
		([.hall, .shed], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideLazyLamp, .nookBesideNoLamp]),
		([.hall, .hallBuilder], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideLazyLamp, .nookBesideNoLamp]),
		([.hall, .deskBuilder], [.deskBesideNoLamp, .nookBesideNoLamp]),
		([.desk, .otherDesk], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideNoLamp]),
		([.desk, .shed], [.deskBesideLazyLamp]),
		([.desk, .hallBuilder], []),
		([.desk, .deskBuilder], []),
		([.shed, .hallBuilder], []),
		([.shed, .deskBuilder], []),
		([.hallBuilder, .deskBuilder], []),
		([.hall, .otherHall, .desk], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideLazyLamp, .nookBesideNoLamp]),
		([.hall, .otherHall, .shed], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideLazyLamp, .nookBesideNoLamp]),
		([.hall, .otherHall, .hallBuilder], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideLazyLamp, .nookBesideNoLamp]),
		([.hall, .otherHall, .deskBuilder], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideLazyLamp, .nookBesideNoLamp]),
		([.hall, .desk, .otherDesk], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideLazyLamp, .nookBesideNoLamp]),
		([.hall, .desk, .shed], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideLazyLamp, .nookBesideNoLamp]),
		([.hall, .desk, .hallBuilder], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideLazyLamp, .nookBesideNoLamp]),
		([.hall, .desk, .deskBuilder], []),
		([.hall, .shed, .hallBuilder], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideLazyLamp, .nookBesideNoLamp]),
		([.hall, .shed, .deskBuilder], []),
		([.hall, .hallBuilder, .deskBuilder], []),
		([.desk, .otherDesk, .shed], [.deskBesideLazyLamp, .deskBesideNoLamp, .nookBesideNoLamp]),
		([.desk, .otherDesk, .hallBuilder], [.deskBesideNoLamp, .nookBesideNoLamp]),
		([.desk, .otherDesk, .deskBuilder], [.deskBesideNoLamp, .nookBesideNoLamp]),
		([.desk, .shed, .hallBuilder], []),
		([.desk, .shed, .deskBuilder], []),
		([.desk, .hallBuilder, .deskBuilder], []),
		([.shed, .hallBuilder, .deskBuilder], []),
	]

	static let cells: [Cell] = handedLamps.flatMap { entries, situations in
		[false, true].flatMap { isReadByNook in
			LampOfShed.allCases.flatMap { lampOfShed in
				[(isReversed: false, isPublic: false), (isReversed: true, isPublic: false), (isReversed: false, isPublic: true)].map { variant in
					let handsLamp = switch lampOfShed {
					case .lazily: situations.contains(isReadByNook ? .nookBesideLazyLamp : .deskBesideLazyLamp)
					case .atOnce: true
					case .none: situations.contains(isReadByNook ? .nookBesideNoLamp : .deskBesideNoLamp)
					}
					return (entries: entries, handsLamp: handsLamp || variant.isPublic, isReadByNook: isReadByNook, lampOfShed: lampOfShed, variant: variant)
				}
			}
		}
	}.enumerated().map { number, choice in
		Cell(
			number: number,
			entries: choice.entries,
			handsLamp: choice.handsLamp,
			isReadByNook: choice.isReadByNook,
			lampOfShed: choice.lampOfShed,
			isReversed: choice.variant.isReversed,
			isPublic: choice.variant.isPublic,
		)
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
		let deskBuilder: Member = ("@Instantiated", "deskBuilder", "Instantiator<\(prefix)Desk>")
		let hallBuilder: Member = ("@Instantiated", "hallBuilder", "Instantiator<\(prefix)Hall>")
		let shed: Member = ("@Instantiated", "shed", "\(prefix)Shed")
		let readLamp: Member = ("@Received(onlyIfAvailable: true)", "lamp", "\(lamp)?")
		let entries = cell.entries.map { entry -> Member in
			switch entry {
			case .hall: ("@Instantiated", "hall", "\(prefix)Hall")
			case .otherHall: ("@Instantiated", "otherHall", "\(prefix)Hall")
			case .desk: ("@Instantiated", "desk", "\(prefix)Desk")
			case .otherDesk: ("@Instantiated", "otherDesk", "\(prefix)Desk")
			case .shed: shed
			case .hallBuilder: hallBuilder
			case .deskBuilder: deskBuilder
			}
		}
		let lampOfShed: [Member] = switch cell.lampOfShed {
		case .lazily: [("@Instantiated", "lamp", "LazilyInstantiated<\(lamp)>")]
		case .atOnce: [("@Instantiated", "lamp", lamp)]
		case .none: []
		}
		var declarations = [
			"import SafeDI\n",
			declaration("Lamp", []),
			declaration("Room", [("@Received", "lamp", "LazilyInstantiated<\(lamp)>?")]),
			declaration("Porch", macro: "@Instantiable(generateMock: \(cell.isPublic ? ".public" : "true"))", [("@Instantiated", "room", "\(prefix)Room")] + entries),
			declaration("Hall", [deskBuilder]),
			declaration("Desk", [cell.isReadByNook ? ("@Instantiated", "nook", "\(prefix)Nook") : readLamp, shed]),
			declaration("Shed", lampOfShed + [hallBuilder]),
		]
		if cell.isReadByNook {
			declarations.append(declaration("Nook", [readLamp]))
		}
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": declarations.joined(separator: "\n")])]
	}

	/// The lamp of the first reader behind each entry, without the test’s lamp and with it.
	static func probePaths(of cell: Cell) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = cell.typePrefix
		let desks = cell.entries.map { entry in
			switch entry {
			case .hall: "porch.hall.deskBuilder.instantiate()"
			case .otherHall: "porch.otherHall.deskBuilder.instantiate()"
			case .desk: "porch.desk"
			case .otherDesk: "porch.otherDesk"
			case .shed: "porch.shed.hallBuilder.instantiate().deskBuilder.instantiate()"
			case .hallBuilder: "porch.hallBuilder.instantiate().deskBuilder.instantiate()"
			case .deskBuilder: "porch.deskBuilder.instantiate()"
			}
		}
		func probe(_ name: String, argument: String, isSet: Bool) -> GraphFuzzerTemplateDraw.ProbePath {
			.init(
				name: name,
				expression: "{ () -> String in let mine = \(prefix)Lamp(); let porch = \(prefix)Porch.mock(\(argument)); let lamps: [\(prefix)Lamp?] = [\(desks.map { "\($0)\(cell.isReadByNook ? ".nook" : "").lamp" }.joined(separator: ", "))]; return lamps.map { $0 == nil ? \"nil\" : $0 === mine ? \"the test’s\" : \"another\" }.joined(separator: \", \") }()",
				expected: cell.entries.map { entry in
					if entry == .shed, cell.lampOfShed != .none {
						"another"
					} else {
						isSet && cell.handsLamp ? "the test’s" : "nil"
					}
				}.joined(separator: ", "),
			)
		}
		return [
			probe("no lamp set", argument: "", isSet: false),
			probe("lamp set", argument: "safeDIOverrides: .init(lamp: { mine })", isSet: true),
		]
	}

	static func graph(of cell: Cell) -> GraphFuzzerTemplateOracle.Graph {
		.init(name: "a set lazy value in a loop, cell \(cell.number)", modules: modules(of: cell), integration: .moduleInfo, probePaths: probePaths(of: cell))
	}
}
