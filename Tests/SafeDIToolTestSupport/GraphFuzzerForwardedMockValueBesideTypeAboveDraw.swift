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

/// The mocks of `Screen`, which is forwarded a lamp that may be `nil`, where `Ceiling`, which an app builds above `Screen`, reads
/// the lamp too. They are listed cell by cell rather than drawn by seed.
///
/// An app can’t hand `Ceiling` what `Screen` is forwarded, so its lamp is `nil` until a test sets the entry. `Desk`, which
/// `Screen` builds, holds the forwarded lamp until then. SafeDI 2.4.6 gives `Ceiling` the same, and `Desk` nothing until a test
/// sets the entry.
///
/// Every type’s name starts with `A<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerTemplateOracle` judges. No corpus graph changes with this draw.
///
/// The axes, all crossed with one another:
/// - Whether the forwarded lamp is lazy, and whether the mock is public.
/// - Whether `Ceiling` receives the lamp under another name or its own. `Desk` always takes another name, without which the mock
///   offers no entry.
/// - How `Ceiling` is built: by value, by a builder or lazily.
/// - Whether `Screen` receives `Ceiling` itself or `Hall`, which `Screen` builds, does.
/// - Whether `Ceiling` reads the lamp itself or builds the type that does.
/// - Declaration order: as written and reversed.
///
/// Cells not listed, each with its reason:
/// - `Ceiling` renames the lamp as an optional: in a public mock it gets the forwarded lamp, as from 2.4.6 and unlike in an app.
///   `SafeDIToolMockForwardedOptionalOverrideTests` holds the other mocks.
/// - A `SendableInstantiator`: a `@Sendable` function captures the entry exactly where it did, and the lazy lamp is refused.
/// - Two parents: `Screen` and `Hall` are the two that may receive `Ceiling`, one at a time. No loop hands a value from above on.
/// - The integrations apart, and a module boundary: the graph is one module without a library type, which both write alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerForwardedMockValueBesideTypeAboveDraw {
	/// How `Ceiling` is built.
	enum Form: CaseIterable, Equatable {
		case value
		case builder
		case lazy
	}

	struct Cell: Equatable {
		let number: Int
		let ceiling: Form
		let isLampLazy: Bool
		let isPublic: Bool
		let ceilingRenamesLamp: Bool
		/// Whether `Hall`, which `Screen` builds, receives `Ceiling`.
		let isReceivedByHall: Bool
		/// Whether a type that `Ceiling` builds reads the lamp in its place.
		let isReadBeneathCeiling: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"A\(number)_"
		}
	}

	static let cells: [Cell] = (0..<Form.allCases.count * 64).map { number in
		func isSet(_ bit: Int) -> Bool {
			(number >> bit) & 1 == 1
		}
		return Cell(number: number, ceiling: Form.allCases[number / 64], isLampLazy: isSet(0), isPublic: isSet(1), ceilingRenamesLamp: isSet(2), isReceivedByHall: isSet(3), isReadBeneathCeiling: isSet(4), isReversed: isSet(5))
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
		let lamp = cell.isLampLazy ? "LazilyInstantiated<\(prefix)Lamp>" : "\(prefix)Lamp"
		let renamedLamp: Member = ("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: \(lamp).self, onlyIfAvailable: true)", "ownLamp", "\(lamp)?")
		let receivedLamp: Member = ("@Received(onlyIfAvailable: true)", "lamp", "\(lamp)?")
		let ceiling: Member = switch cell.ceiling {
		case .value: ("@Received", "ceiling", "\(prefix)Ceiling")
		case .builder: ("@Received", "ceilingBuilder", "Instantiator<\(prefix)Ceiling>")
		case .lazy: ("@Received", "ceiling", "LazilyInstantiated<\(prefix)Ceiling>")
		}
		let ceilingsLamp = cell.ceilingRenamesLamp ? renamedLamp : receivedLamp
		let declarations = [
			"""
			import SafeDI

			public final class \(prefix)Lamp {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}

			""",
			declaration("Screen", macro: "@Instantiable(generateMock: \(cell.isPublic ? ".public" : "true"))", [
				("@Forwarded", "lamp", "\(lamp)?"),
				("@Instantiated", "desk", "\(prefix)Desk"),
				cell.isReceivedByHall ? ("@Instantiated", "hall", "\(prefix)Hall") : ceiling,
			]),
			declaration("Desk", [renamedLamp]),
			declaration("Ceiling", [cell.isReadBeneathCeiling ? ("@Instantiated", "bulb", "\(prefix)Bulb") : ceilingsLamp]),
		] + (cell.isReceivedByHall ? [declaration("Hall", [ceiling])] : []) + (cell.isReadBeneathCeiling ? [declaration("Bulb", [ceilingsLamp])] : [])
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": declarations.joined(separator: "\n")])]
	}

	/// The lamps that `Screen`, `Desk` and what stands above `Screen` hold, without the test’s lamp and with it. The entry replaces a
	/// lazy lamp for `Screen` too.
	static func probePaths(of cell: Cell) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = cell.typePrefix
		func lamp(_ name: String, isLazy: Bool) -> String {
			isLazy ? "LazilyInstantiated { \(prefix)Lamp(\"\(name)\") }" : "\(prefix)Lamp(\"\(name)\")"
		}
		let ceiling = switch cell.ceiling {
		case .value: "ceiling"
		case .builder: "ceilingBuilder.instantiate()"
		case .lazy: "ceiling.instance"
		}
		let above = "screen\(cell.isReceivedByHall ? ".hall" : "").\(ceiling)\(cell.isReadBeneathCeiling ? ".bulb" : "").\(cell.ceilingRenamesLamp ? "ownLamp" : "lamp")"
		let reads = ["screen.lamp", "screen.desk.ownLamp", above].map { "\($0)?\(cell.isLampLazy ? ".instance" : "").name ?? \"nil\"" }
		let entry = "lamp_\(prefix)Lamp: \(lamp("set", isLazy: cell.isLampLazy && cell.isPublic))"
		return [
			(name: "no lamp set", override: nil, expected: "forwarded forwarded nil"),
			(name: "lamp set", override: cell.isPublic ? entry : "safeDIOverrides: .init(\(entry))", expected: "\(cell.isLampLazy ? "set" : "forwarded") set set"),
		].map { name, override, expected in
			.init(
				name: name,
				expression: "{ () -> String in let screen = \(prefix)Screen.mock(\(["lamp: \(lamp("forwarded", isLazy: cell.isLampLazy))", override].compactMap(\.self).joined(separator: ", "))); return [\(reads.joined(separator: ", "))].joined(separator: \" \") }()",
				expected: expected,
			)
		}
	}

	static func graph(of cell: Cell) -> GraphFuzzerTemplateOracle.Graph {
		.init(name: "forwarded value beside a type above, cell \(cell.number)", modules: modules(of: cell), integration: .moduleInfo, probePaths: probePaths(of: cell))
	}
}
