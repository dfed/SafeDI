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

/// A draw of a library with two dependency cycles that share one place, where one cycle is reached by a plain property and
/// the other through a `SendableInstantiator`: the shape of a fault where the library’s code named a struct of plain builders
/// that it declared nowhere, so the library didn’t compile.
///
/// `Library`’s library type `Shop` builds `Shelf` and `Hall`. `Hall` and `Stage` build one another, with a `Stair` between
/// them in some. `Shelf` opens the cycle of `Desk` and `Lamp` through a `Sendable` builder, with a `Room` before the cycle and a
/// `Drawer` inside it in some. `Lamp`, `Stage` and, in most, `Shelf` hold a `shade`, a place that `App` fills with `LiveShade`.
/// Every type’s name starts with `L<seed>_`, or with `R<seed>_` where the properties are in reverse, so that the comparator
/// compiles many seeds’ apps into one batch.
///
/// The probes read, for `Shelf` and for the first three rounds of each cycle, that each `shade` is the app’s, and that no two
/// are one instance.
///
/// The axes of the shape matrix the draw draws:
/// - The builder that closes each cycle: drawn, `Sendable` in most and plain in the rest.
/// - How the plain way leads to its cycle: drawn, by value and through an `Instantiator`.
/// - The types on the way: drawn, `Room` before the second cycle or not, and two or three types in each cycle.
/// - The place: drawn, required and only if available, and held by `Shelf` or not.
/// - Declaration order: every type’s properties as drawn and in reverse, which also turns the order of the two cycles.
///
/// Cells not drawn, each with its reason:
/// - A fill that receives a value of the library: a `SendableInstantiator`’s function binds no value declared outside it, and
///   `GraphFuzzerPlaceBeneathLoopDraw` draws which value a fill reads.
/// - Both cycles entered in several ways: `GraphFuzzerLibraryCycleEntriesDraw` draws that for one cycle.
/// - The SwiftPM plugin’s integration and a mock: other draws run them, and neither decides which structs a library declares.
enum GraphFuzzerTwoLoopsOnePlaceDraw {
	/// "TwoLoops" in ASCII.
	static let randomSeedMask: UInt64 = 0x54776F4C6F6F7073

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `Stage`’s builder of `Hall` is a `SendableInstantiator`.
		let hallClosesSendably: Bool
		/// Whether `Lamp`’s builder of `Desk` is a `SendableInstantiator`.
		let deskClosesSendably: Bool
		/// Whether `Shop` holds `Hall` through an `Instantiator`, not by value.
		let hallIsInInstantiator: Bool
		let hasStair: Bool
		let hasRoom: Bool
		let hasDrawer: Bool
		let shelfHoldsShade: Bool
		let shadeIsOnlyIfAvailable: Bool
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			hallClosesSendably: random.percentChance(80),
			deskClosesSendably: random.percentChance(80),
			hallIsInInstantiator: random.percentChance(40),
			hasStair: random.percentChance(40),
			hasRoom: random.percentChance(60),
			hasDrawer: random.percentChance(40),
			shelfHoldsShade: random.percentChance(75),
			shadeIsOnlyIfAvailable: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "two loops, one place seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probe of `draw`’s app: each `shade` in turn, `Shelf`’s first.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		var statements = [
			"let shop = \(prefix)Root().shop",
			"var shades = [(name: String, shade: (any \(prefix)Shading)?)]()",
		]
		if draw.shelfHoldsShade {
			statements.append("shades.append((\"the shelf\", shop.shelf.shade))")
		}
		statements += [
			"var desk = shop.shelf.\(draw.hasRoom ? "roomBuilder.instantiate().desk" : "deskBuilder.instantiate()")",
			"for round in 1...3 { let lamp = desk\(draw.hasDrawer ? ".drawer" : "").lamp; shades.append((\"the lamp of round \\(round)\", lamp.shade)); desk = lamp.deskBuilder.instantiate() }",
			"var hall = shop.\(draw.hallIsInInstantiator ? "hallBuilder.instantiate()" : "hall")",
			"for round in 1...3 { let stage = hall\(draw.hasStair ? ".stair" : "").stage; shades.append((\"the stage of round \\(round)\", stage.shade)); hall = stage.hallBuilder.instantiate() }",
			"for (index, entry) in shades.enumerated() { guard let shade = entry.shade as? \(prefix)LiveShade else { return \"no shade at \\(entry.name)\" }; if shades[..<index].contains(where: { $0.shade === shade }) { return \"another’s shade at \\(entry.name)\" } }",
			"return \"a shade of its own at all \\(shades.count)\"",
		]
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: "every shade",
			expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
			expected: "a shade of its own at all \(draw.shelfHoldsShade ? 7 : 6)",
		)]
	}

	/// The modules of `draw`: `Library`, and `App` above it, with every type’s properties in reverse where `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, conformances: String = "", _ declarations: [String]) -> String {
			seamFixtureType(named: "\(prefix)\(name)", isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: conformances)
		}
		func built(_ label: String, _ type: String) -> String {
			"@Instantiated public let \(label): \(prefix)\(type)"
		}
		func builder(_ label: String, of type: String, isSendable: Bool) -> String {
			"@Instantiated public let \(label): \(isSendable ? "Sendable" : "")Instantiator<\(prefix)\(type)>"
		}
		let shade = draw.shadeIsOnlyIfAvailable
			? "@Instantiated(onlyIfAvailable: true) public let shade: (any \(prefix)Shading)?"
			: "@Instantiated public let shade: any \(prefix)Shading"
		let library = [
			"import SafeDI",
			"public protocol \(prefix)Shading: AnyObject {}",
			type("Shop", isSeam: true, [
				built("shelf", "Shelf"),
				draw.hallIsInInstantiator ? builder("hallBuilder", of: "Hall", isSendable: false) : built("hall", "Hall"),
			]),
			type("Hall", [draw.hasStair ? built("stair", "Stair") : built("stage", "Stage")]),
			type("Stage", [shade, builder("hallBuilder", of: "Hall", isSendable: draw.hallClosesSendably)]),
			type("Shelf", [draw.hasRoom ? builder("roomBuilder", of: "Room", isSendable: true) : builder("deskBuilder", of: "Desk", isSendable: true)] + (draw.shelfHoldsShade ? [shade] : [])),
			type("Desk", [draw.hasDrawer ? built("drawer", "Drawer") : built("lamp", "Lamp")]),
			type("Lamp", [builder("deskBuilder", of: "Desk", isSendable: draw.deskClosesSendably), shade]),
		]
			+ (draw.hasStair ? [type("Stair", [built("stage", "Stage")])] : [])
			+ (draw.hasRoom ? [type("Room", [built("desk", "Desk")])] : [])
			+ (draw.hasDrawer ? [type("Drawer", [built("lamp", "Lamp")])] : [])
		let app = [
			"import Library\nimport SafeDI",
			type("LiveShade", conformances: ", \(prefix)Shading", [])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Shading).self])\n"),
			type("Root", isRoot: true, [built("shop", "Shop")]),
		]
		return [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n\n")]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n\n")], dependencies: ["Library"]),
		]
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "R" : "L")\(draw.seed)_"
	}
}
