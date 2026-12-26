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

/// A draw of a library type whose place another library fills, inside a loop that the filling library’s builder closes,
/// with a place left to the app inside that fill: which builder and which value each round’s innermost fill reads.
///
/// `Houses`’ library type `House` holds a builder of `Door`, a library type of `Doors`, whose place `hall` `Passage` fills.
/// `Passage`, or `Carpet` that fills a place of a library type `Passage`, receives the builder, which closes the loop, and
/// leaves `window` to the app, whose `Pane` reads the builder too. `Door` has no level among `House`’s own, so what fills
/// its place has to hand the builder on. Every type’s name starts with `I<seed>_`, or with `V<seed>_` where the properties
/// are in reverse, so that the comparator compiles many seeds’ apps into one batch.
///
/// The judge opens four doors, each with the builder the window of the one before reads: every window has a builder, and
/// reads the lamp of its own door and the bell of its own `Passage`, where the draw has them (`probePaths(of:isReversed:)`),
/// which the template’s oracle compares (`GraphFuzzerTemplateOracle`).
///
/// The axes of the shape matrix the draw draws:
/// - Without a loop and with one: only with one.
/// - Declaration order: each type’s properties as drawn and in reverse.
/// - How the builder is held: drawn, `Instantiator` and `SendableInstantiator`, with a forwarded lamp and without.
/// - How each reader receives it: drawn, required or only if available. A `Pane` that requires it is drawn only beneath a
///   fill that requires it too, since Swift refuses the other, as in one module.
/// - Another builder of `House`: drawn, none, before the loop’s and after it, and only beside an `Instantiator`: SafeDI
///   refuses a `Pane` that receives from outside the `@Sendable` function what the place can’t hand it.
/// - Where the place stands: drawn, up to two types beneath the one that receives the builder, and in a library type of
///   `Doors` or of a library between the two.
///
/// Cells not drawn, each with its reason:
/// - A type reached under two parents, only one of which provides the lamp or the bell: a `Pane` stands in the place of a
///   `Passage` or a `Carpet` alone. `SafeDIToolSeamValueForwardedAnewTests` holds a type that two screens build.
/// - Spellings of the builder’s and the lamp’s types: the libraries hand both on under the label and the type that they
///   declare themselves.
/// - A public mock of the loop: `SafeDIToolLibraryLoopBuilderInsideFillTests` holds one.
/// - The second module integration: both write the same code for a library type.
enum GraphFuzzerPlaceInsideFillOfLoopDraw {
	/// "InFill" in ASCII.
	static let randomSeedMask: UInt64 = 0x496E46696C6C

	/// What fills the place of `Door`.
	enum Passage: CaseIterable, Equatable {
		/// A type of `Houses`.
		case type
		/// A library type of `Doors`, whose place a type of `Houses` fills.
		case libraryTypeBesideDoor
		/// A library type of a library of its own, whose place a type of `Houses` fills.
		case libraryTypeOfItsOwnModule
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let builderIsSendable: Bool
		let passage: Passage
		let fillRequiresBuilder: Bool
		let paneRequiresBuilder: Bool
		/// Whether `Door` forwards a lamp, which `Pane` reads.
		let forwardsLamp: Bool
		/// Whether what receives the builder makes a bell, which `Pane` reads.
		let makesBell: Bool
		/// How many types stand between what receives the builder and the place.
		let typesAbovePlace: Int
		/// Whether `House` builds another builder too, which `Pane` reads only if available, and whether it comes first.
		let otherBuilder: OtherBuilder
	}

	enum OtherBuilder: CaseIterable, Equatable {
		case none
		case first
		case last
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let fillRequiresBuilder = random.percentChance(70)
		let builderIsSendable = random.percentChance(30)
		return Draw(
			seed: seed,
			builderIsSendable: builderIsSendable,
			passage: random.element(of: Passage.allCases),
			fillRequiresBuilder: fillRequiresBuilder,
			paneRequiresBuilder: random.percentChance(50) && fillRequiresBuilder,
			forwardsLamp: random.percentChance(50),
			makesBell: random.percentChance(40),
			typesAbovePlace: random.element(of: [0, 0, 1, 2]),
			otherBuilder: builderIsSendable ? .none : random.element(of: OtherBuilder.allCases),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place inside a fill of a loop seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probe of `draw`’s app: what the window of each of four doors reads.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let lamp = draw.forwardsLamp ? "\(prefix)Lamp()" : ""
		let reads = [
			draw.forwardsLamp ? "pane.lamp === door.lamp" : nil,
			draw.makesBell ? "pane.bell === door.hall.madeBell" : nil,
		].compactMap(\.self)
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: "windows of four doors",
			expression: "{ () -> [String] in var door = \(prefix)Root().house.doorBuilder.instantiate(\(lamp)); var windows = [String](); for _ in 0..<4 { guard let pane = door.hall.view as? \(prefix)Pane else { return windows + [\"no pane\"] }; windows.append(\(reads.isEmpty ? "\"right\"" : "\(reads.joined(separator: " && ")) ? \"right\" : \"another round’s value\"")); guard let doorBuilder = Optional(pane.doorBuilder) as? \(builderType(of: draw))<\(prefix)Door> else { return windows + [\"no builder\"] }; door = doorBuilder.instantiate(\(lamp)) }; return windows }().joined(separator: \", \")",
			expected: "right, right, right, right",
		)]
	}

	/// The modules of `draw`, each type’s properties in reverse where `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		func type(_ name: String, macro: String = "@Instantiable", conformances: String = "", body: String? = nil, _ members: [Member]) -> String {
			let members = isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(name): Instantiable\(conformances), @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())\(body.map { "    \($0)\n" } ?? "")}

			"""
		}
		func fulfilling(_ name: String, isLibraryType: Bool = false) -> String {
			"@Instantiable(\(isLibraryType ? "generateDependencyTree: true, " : "")fulfillingAdditionalTypes: [(any \(prefix)\(name)).self])"
		}
		func received(_ label: String, _ type: String, isRequired: Bool) -> Member {
			isRequired
				? Member(attribute: "@Received", label: label, type: type)
				: Member(attribute: "@Received(onlyIfAvailable: true)", label: label, type: "\(type)?")
		}
		let library = "@Instantiable(generateDependencyTree: true)"
		let views = "{ var view: (any \(prefix)Window)? { get }; var madeBell: \(prefix)Bell? { get } }"
		let doorBuilder = "\(builderType(of: draw))<\(prefix)Door>"
		let place = Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")
		// What receives the builder holds the place itself, or a chain of types whose last one does.
		let chain = (0..<draw.typesAbovePlace).map { "Cellar\($0)" }
		func holding(_ depth: Int) -> Member {
			depth < chain.count ? Member(attribute: "@Instantiated", label: "cellar", type: "\(prefix)\(chain[depth])") : place
		}
		let viewOfHolder = "public var view: (any \(prefix)Window)? { \(String(repeating: "cellar.", count: chain.count))window }"
		let receiverMembers = [received("doorBuilder", doorBuilder, isRequired: draw.fillRequiresBuilder)]
			+ (draw.makesBell ? [Member(attribute: "@Instantiated", label: "bell", type: "\(prefix)Bell")] : [])
			+ [holding(0)]
		let receiverBody = "\(viewOfHolder)\n    public var madeBell: \(prefix)Bell? { \(draw.makesBell ? "bell" : "nil") }"
		let libraryPassage = type("Passage", macro: fulfilling("Hall", isLibraryType: true), conformances: ", \(prefix)Hall", body: "public var view: (any \(prefix)Window)? { floor.view }\n    public var madeBell: \(prefix)Bell? { floor.madeBell }", [Member(attribute: "@Instantiated", label: "floor", type: "any \(prefix)Floor")])
		let receiver = switch draw.passage {
		case .type:
			type("Passage", macro: fulfilling("Hall"), conformances: ", \(prefix)Hall", body: receiverBody, receiverMembers)
		case .libraryTypeBesideDoor, .libraryTypeOfItsOwnModule:
			type("Carpet", macro: fulfilling("Floor"), conformances: ", \(prefix)Floor", body: receiverBody, receiverMembers)
		}
		let doorBuilderOfHouse = Member(attribute: "@Instantiated", label: "doorBuilder", type: doorBuilder)
		let gateBuilderOfHouse = Member(attribute: "@Instantiated", label: "gateBuilder", type: "Instantiator<\(prefix)Gate>")
		let buildersOfHouse = switch draw.otherBuilder {
		case .none:
			[doorBuilderOfHouse]
		case .first:
			[gateBuilderOfHouse, doorBuilderOfHouse]
		case .last:
			[doorBuilderOfHouse, gateBuilderOfHouse]
		}
		let doors = [
			"import SafeDI\n",
			"public protocol \(prefix)Window: AnyObject {}\n",
			"public protocol \(prefix)Hall: AnyObject \(views)\n",
			"public protocol \(prefix)Floor: AnyObject \(views)\n",
			type("Lamp", []),
			type("Bell", []),
			type("Gate", []),
			type("Door", macro: library, (draw.forwardsLamp ? [Member(attribute: "@Forwarded", label: "lamp", type: "\(prefix)Lamp")] : []) + [Member(attribute: "@Instantiated", label: "hall", type: "any \(prefix)Hall")]),
			draw.passage == .libraryTypeBesideDoor ? libraryPassage : "",
		]
		let hasPassages = draw.passage == .libraryTypeOfItsOwnModule
		let houses = ["import Doors\n\(hasPassages ? "import Passages\n" : "")import SafeDI\n", receiver]
			+ chain.enumerated().map { type($1, [holding($0 + 1)]) }
			+ [type("House", macro: library, buildersOfHouse)]
		let paneMembers = [received("doorBuilder", doorBuilder, isRequired: draw.paneRequiresBuilder)]
			+ (draw.forwardsLamp ? [received("lamp", "\(prefix)Lamp", isRequired: true)] : [])
			+ (draw.makesBell ? [received("bell", "\(prefix)Bell", isRequired: true)] : [])
			+ (draw.otherBuilder == .none ? [] : [received("gateBuilder", "Instantiator<\(prefix)Gate>", isRequired: false)])
		let app = [
			"import Doors\nimport Houses\n\(hasPassages ? "import Passages\n" : "")import SafeDI\n",
			type("Pane", macro: fulfilling("Window"), conformances: ", \(prefix)Window", paneMembers),
			type("Root", macro: "@Instantiable(isRoot: true)", [Member(attribute: "@Instantiated", label: "house", type: "\(prefix)House")]),
		]
		func module(_ name: String, _ source: [String], dependencies: [String]) -> ModuleFixture {
			ModuleFixture(name: name, packageName: "Shop", swiftFileContentByFilePath: ["\(name).swift": source.joined(separator: "\n")], dependencies: dependencies)
		}
		let passages = hasPassages ? ["Passages"] : []
		return [module("Doors", doors, dependencies: [])]
			+ (hasPassages ? [module("Passages", ["import Doors\nimport SafeDI\n", libraryPassage], dependencies: ["Doors"])] : [])
			+ [
				module("Houses", houses, dependencies: ["Doors"] + passages),
				module("App", app, dependencies: ["Doors"] + passages + ["Houses"]),
			]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func builderType(of draw: Draw) -> String {
		draw.builderIsSendable ? "SendableInstantiator" : "Instantiator"
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "V" : "I")\(draw.seed)_"
	}
}
