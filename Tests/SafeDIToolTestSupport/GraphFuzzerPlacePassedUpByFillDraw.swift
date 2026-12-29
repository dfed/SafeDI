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

/// The small apps in which a public mock leaves a place open for its caller because the public mock that fills its place leaves
/// one open. They are listed cell by cell rather than drawn by seed.
///
/// `House` (module `Core`, `generateMock: .public`) leaves `den` open. `Room` (module `Rooms`, `generateMock: .public`) fills it and
/// leaves `view` open. `Town` (module `Towns`) builds a `House` and sees no type that fulfills `view`, so its mock takes a builder
/// for it. The initializers of `House` and `Room` are internal, so `Town`’s mock can only call their mocks, one inside the fill of
/// the other. 2.4.7’s mocks once took no such builder: the code of a required place didn’t compile, and an optional place was `nil`
/// whatever the test passed.
///
/// Every type’s name starts with `T<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. No corpus graph changes with this draw.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPlacePassedUpByFillDraw {
	/// How `view` is held.
	enum PlaceKind: CaseIterable {
		case value
		case valueOnlyIfAvailable
		case builder
		case sendableBuilder
	}

	struct Cell: Equatable {
		let number: Int
		let placeKind: PlaceKind
		/// Whether a type that `Room` builds holds `view`, rather than `Room` itself.
		let isPlaceBeneathRoom: Bool
		/// Whether a type that `House` builds holds `den`, rather than `House` itself.
		let isDenBeneathHouse: Bool
		/// Whether `Town` builds its `House` through a builder.
		let isHouseBuiltByBuilder: Bool
		let isTownsMockPublic: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"T\(number)_"
		}
	}

	static let cells: [Cell] = PlaceKind.allCases.flatMap { placeKind in
		[false, true].flatMap { isPlaceBeneathRoom in
			[false, true].flatMap { isDenBeneathHouse in
				[false, true].flatMap { isHouseBuiltByBuilder in
					[false, true].flatMap { isTownsMockPublic in
						[false, true].map { isReversed in
							(placeKind: placeKind, isPlaceBeneathRoom: isPlaceBeneathRoom, isDenBeneathHouse: isDenBeneathHouse, isHouseBuiltByBuilder: isHouseBuiltByBuilder, isTownsMockPublic: isTownsMockPublic, isReversed: isReversed)
						}
					}
				}
			}
		}
	}.enumerated().map { number, choices in
		Cell(
			number: number,
			placeKind: choices.placeKind,
			isPlaceBeneathRoom: choices.isPlaceBeneathRoom,
			isDenBeneathHouse: choices.isDenBeneathHouse,
			isHouseBuiltByBuilder: choices.isHouseBuiltByBuilder,
			isTownsMockPublic: choices.isTownsMockPublic,
			isReversed: choices.isReversed,
		)
	}

	/// The modules of `cell`: `Core`, `Rooms` above it, and `Towns` above both, each in a package of its own.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", conformances: String = "", initializerAccess: String = "public ", _ properties: [(declaration: String, label: String, type: String)] = []) -> String {
			let properties = cell.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable\(conformances), @unchecked Sendable {
			    \(initializerAccess)init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.declaration) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let place = switch cell.placeKind {
		case .value:
			(declaration: "@Instantiated", label: "view", type: "any \(prefix)Viewing")
		case .valueOnlyIfAvailable:
			(declaration: "@Instantiated(onlyIfAvailable: true)", label: "view", type: "(any \(prefix)Viewing)?")
		case .builder:
			(declaration: "@Instantiated", label: "viewBuilder", type: "ErasedInstantiator<(), any \(prefix)Viewing>")
		case .sendableBuilder:
			(declaration: "@Instantiated", label: "viewBuilder", type: "SendableErasedInstantiator<(), any \(prefix)Viewing>")
		}
		let den = (declaration: "@Instantiated", label: "den", type: "any \(prefix)Resting")
		let publicMock = "@Instantiable(generateMock: .public)"
		let core = [
			"import SafeDI\n",
			"public protocol \(prefix)Viewing: AnyObject, Sendable {}\n",
			"public protocol \(prefix)Resting: AnyObject, Sendable {}\n",
			type("Lamp"),
		] + (cell.isDenBeneathHouse ? [type("Nook", initializerAccess: "", [den])] : []) + [
			type("House", attribute: publicMock, initializerAccess: "", [
				("@Instantiated", "lamp", "\(prefix)Lamp"),
				cell.isDenBeneathHouse ? ("@Instantiated", "nook", "\(prefix)Nook") : den,
			]),
		]
		let rooms = ["import Core\nimport SafeDI\n"] + (cell.isPlaceBeneathRoom ? [type("Shelf", initializerAccess: "", [place])] : []) + [
			type(
				"Room",
				attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Resting).self], generateMock: .public)",
				conformances: ", \(prefix)Resting",
				initializerAccess: "",
				[
					cell.isPlaceBeneathRoom ? ("@Instantiated", "shelf", "\(prefix)Shelf") : place,
					("@Instantiated", "lamp", "\(prefix)Lamp"),
				],
			),
		]
		let towns = [
			"import Core\nimport Rooms\nimport SafeDI\n",
			type("Town", attribute: cell.isTownsMockPublic ? publicMock : "@Instantiable(generateMock: true)", [
				("@Instantiated", "lamp", "\(prefix)Lamp"),
				cell.isHouseBuiltByBuilder ? ("@Instantiated", "houseBuilder", "Instantiator<\(prefix)House>") : ("@Instantiated", "house", "\(prefix)House"),
			]),
			"final class \(prefix)Window: \(prefix)Viewing {}\n",
		]
		return [
			ModuleFixture(name: "Core", packageName: "corepackage", swiftFileContentByFilePath: ["Core.swift": core.joined(separator: "\n")]),
			ModuleFixture(name: "Rooms", packageName: "roomspackage", swiftFileContentByFilePath: ["Rooms.swift": rooms.joined(separator: "\n")], dependencies: ["Core"]),
			ModuleFixture(name: "Towns", packageName: "townspackage", swiftFileContentByFilePath: ["Towns.swift": towns.joined(separator: "\n")], dependencies: ["Core", "Rooms"]),
		]
	}

	/// The probes of `cell`’s graph: whether `view` is what the test’s builder returns, and, where the place is optional, whether
	/// it is empty where a test passes nothing.
	static func probePaths(of cell: Cell) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = cell.typePrefix
		let builderLabel = switch cell.placeKind {
		case .value, .builder:
			"viewingBuilder"
		case .valueOnlyIfAvailable:
			"viewingOptionalBuilder"
		case .sendableBuilder:
			"viewingSendableBuilder"
		}
		let place = switch cell.placeKind {
		case .value, .valueOnlyIfAvailable:
			"view"
		case .builder, .sendableBuilder:
			"viewBuilder.instantiate()"
		}
		func probe(name: String, arguments: String, expected: String) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let statements = [
				"let window = \(prefix)Window()",
				"let town = \(prefix)Town.mock(\(arguments))",
				"let house = town.\(cell.isHouseBuiltByBuilder ? "houseBuilder.instantiate()" : "house")",
				"let room = house.\(cell.isDenBeneathHouse ? "nook." : "")den as! \(prefix)Room",
				"let view: (any \(prefix)Viewing)? = room.\(cell.isPlaceBeneathRoom ? "shelf." : "")\(place)",
				"return view.map { $0 === window ? \"the test’s\" : \"another\" } ?? \"none\"",
			]
			return .init(name: name, expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: expected)
		}
		return [probe(name: "passed view", arguments: "\(builderLabel): { window }", expected: "the test’s")]
			+ (cell.placeKind == .valueOnlyIfAvailable ? [probe(name: "view of a test that passes none", arguments: "", expected: "none")] : [])
	}

	static func graph(of cell: Cell) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "place that a fill passes up, cell \(cell.number)", modules: modules(of: cell), probePaths: probePaths(of: cell))
	}
}
