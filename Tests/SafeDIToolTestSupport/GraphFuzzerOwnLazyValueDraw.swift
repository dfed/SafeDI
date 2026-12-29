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

/// The small apps whose library type receives its own lazy value only if available while no call has one to hand over. They are
/// listed cell by cell rather than drawn by seed. SafeDI refused them: it took the parameter for a value that is always there,
/// which a `@Sendable` function can’t capture.
///
/// `Rooms`’ library type `Room` receives `room: LazilyInstantiated<Room>?` and has the place `view`, which `App`’s `LocalView`
/// fills. `LocalView` builds a `Room` again through a builder and holds a `Reader`, which receives the same value. Every type’s
/// name starts with `W<number>_`, so that the comparator compiles many cells’ apps into one batch.
///
/// The probe reads on three rounds whether the `Room` and the `Reader` hold `nil`.
///
/// The axes of the shape matrix the draw lists:
/// - How `App`’s root holds the first `Room`: by value, lazily and through a builder, each under a label of its own.
/// - What holds the place: a `Sendable` lazy value, a plain one, and the value itself.
/// - How `LocalView` builds the next `Room`: through a `Sendable` builder, whose function can’t capture a lazy value, and through a
///   plain one.
/// - How both modules spell the place’s type: `any Viewing` and `Viewing`.
/// - Declaration order: every type’s properties as written and in reverse.
///
/// Cells not listed, each with its reason:
/// - An app that hands the value over: SafeDI refuses it as 2.4.6 does, which `SafeDIToolLibraryOwnTreeBlockerTests` tests.
/// - Several library types, calls and readers: `SafeDIToolLibraryOwnTreeGrowthTests` compiles them and counts their work.
/// - A mock: it hands a library type’s receive what the test passes.
enum GraphFuzzerOwnLazyValueDraw {
	/// How the root holds the first `Room`.
	enum RootHolder: CaseIterable, Equatable {
		case value
		case lazy
		case builder
	}

	/// What `Room` holds its place in.
	enum PlaceHolder: CaseIterable, Equatable {
		case sendableLazy
		case lazy
		case value
	}

	struct Cell: Equatable {
		let number: Int
		let rootHolder: RootHolder
		let placeHolder: PlaceHolder
		let nextBuilderIsSendable: Bool
		/// Whether the modules spell the place’s type `Viewing`, not `any Viewing`.
		let spellsProtocolAlone: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"W\(number)_"
		}
	}

	static let cells: [Cell] = RootHolder.allCases.flatMap { rootHolder in
		PlaceHolder.allCases.flatMap { placeHolder in
			[true, false].flatMap { nextBuilderIsSendable in
				[false, true].flatMap { spellsProtocolAlone in
					[false, true].map { isReversed in
						(rootHolder: rootHolder, placeHolder: placeHolder, nextBuilderIsSendable: nextBuilderIsSendable, spellsProtocolAlone: spellsProtocolAlone, isReversed: isReversed)
					}
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(
			number: number,
			rootHolder: choices.rootHolder,
			placeHolder: choices.placeHolder,
			nextBuilderIsSendable: choices.nextBuilderIsSendable,
			spellsProtocolAlone: choices.spellsProtocolAlone,
			isReversed: choices.isReversed,
		)
	}

	/// The graph of `cell` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of cell: Cell) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "own lazy value, cell \(cell.number)", modules: modules(of: cell), integration: .moduleInfo, probePaths: probePaths(of: cell))
	}

	/// The probe of `cell`’s app: what the `Room` and the `Reader` of each of three rounds hold.
	static func probePaths(of cell: Cell) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = cell.typePrefix
		let firstRoom = switch cell.rootHolder {
		case .value: "first"
		case .lazy: "first.instance"
		case .builder: "firstBuilder.instantiate()"
		}
		let view = cell.placeHolder == .value ? "view" : "view.instance"
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "the lazy values",
				expression: "{ () -> String in var room = \(prefix)Root().\(firstRoom); var read = [String](); for _ in 0..<3 { let view = room.\(view) as! \(prefix)LocalView; read += [room.room, view.reader.room].map { $0 == nil ? \"nil\" : \"a room\" }; room = view.nextBuilder.instantiate() }; return read.joined(separator: \", \") }()",
				expected: Array(repeating: "nil", count: 6).joined(separator: ", "),
			),
		]
	}

	/// The modules of `cell`: `Rooms`, and `App` above it.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, conformances: String = "", _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: cell.isReversed ? declarations.reversed() : declarations, conformances: "\(conformances), @unchecked Sendable")
		}
		let room = "@Received(onlyIfAvailable: true) public let room: LazilyInstantiated<\(prefix)Room>?"
		let viewing = "\(cell.spellsProtocolAlone ? "" : "any ")\(prefix)Viewing"
		let view = switch cell.placeHolder {
		case .sendableLazy: "SendableLazilyInstantiated<\(viewing)>"
		case .lazy: "LazilyInstantiated<\(viewing)>"
		case .value: viewing
		}
		let first = switch cell.rootHolder {
		case .value: "first: \(prefix)Room"
		case .lazy: "first: LazilyInstantiated<\(prefix)Room>"
		case .builder: "firstBuilder: Instantiator<\(prefix)Room>"
		}
		let rooms = [
			"import SafeDI",
			"public protocol \(prefix)Viewing: Sendable {}",
			type("Room", isSeam: true, [room, "@Instantiated public let view: \(view)"]),
		]
		let app = [
			"import Rooms\nimport SafeDI",
			type("Root", isRoot: true, ["@Instantiated public let \(first)"]),
			type("LocalView", conformances: ", \(prefix)Viewing", [
				"@Instantiated public let nextBuilder: \(cell.nextBuilderIsSendable ? "Sendable" : "")Instantiator<\(prefix)Room>",
				"@Instantiated public let reader: \(prefix)Reader",
			]).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(\(viewing)).self])\n"),
			type("Reader", [room]),
		]
		return [
			ModuleFixture(name: "Rooms", packageName: "Shop", swiftFileContentByFilePath: ["Rooms.swift": rooms.joined(separator: "\n\n")]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n\n")], dependencies: ["Rooms"]),
		]
	}
}
