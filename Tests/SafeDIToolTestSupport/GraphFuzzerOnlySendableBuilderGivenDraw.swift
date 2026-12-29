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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a call that people write by hand and that gives a library type only the
/// `@Sendable` builder of each open place, though plain code of the library reads the place too. SafeDI 2.4.6 asked for that
/// builder alone. The library type now asks for a plain one beside it, and keeps an initializer that takes the `@Sendable` one
/// for both, which must leave no place `nil`.
///
/// `Core`'s seam `Porch` has a place that `Home`'s `Pole` fills. The pole leads, through a `Hall`, back to a `Porch`, and in plain
/// code into the loop of `Passage`, which leads back to itself through a `Room` in a `@Sendable` function. `Passage` has an open
/// place for a `Window`, and `Passage` or `Room` one for a `Lamp`, which the app fills. `Home`'s seam `Cottage` opens a `Porch`,
/// and `Home` sets `generatePlainDependencyTreeInitializers`. Every type's name starts with `H<seed>_`, so that the comparator
/// compiles many seeds' graphs into one batch.
///
/// What each probe reads: whether each place on each way into and round the loop, three rounds deep, holds the app's type: in a
/// `Cottage` made by hand, and in the one that the app's root builds.
///
/// The axes of the shape matrix the draw draws:
/// - The form of each place (an instance, required or only if available; a lazy value or a builder, plain or
///   `Sendable`): drawn, for each place. The initializer's labels follow from it.
/// - Which type of the loop holds the second place, or whether there is none: drawn.
/// - Whether `Passage` leads back to itself in plain code too: drawn.
/// - Whether a `Room` and a `Pole` hold a `Passage` or a builder of it: drawn, for each.
/// - Declaration order: drawn, the properties of `Passage`, `Room` and `Pole` as listed or reversed.
/// - Two parents: always, `Porch` beneath `Cottage` and `Hall`, and `Passage` beneath `Pole` and `Room` (seeds 2, 3 and 4), or
///   beneath itself too (seeds 0, 1 and 6).
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A lazy value or a builder only if available: the macro refuses it.
/// - A builder that forwards a value: the kept initializer takes none for a place whose two builders forward different values, so
///   there is no such call. `SafeDIToolLibraryKeptInitializerTests` holds it.
/// - A call that SafeDI 2.4.6 took with the plain builder alone, where the library now needs the `@Sendable` one: Swift refuses
///   it, since a plain builder can't stand for a `@Sendable` one.
/// - A place whose value isn't `Sendable`: Swift refuses it in a `@Sendable` function, in the library.
/// - A mock: it takes the places as its own parameters.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerOnlySendableBuilderGivenDraw {
	/// "Hand" in ASCII.
	static let randomSeedMask: UInt64 = 0x48616E64

	/// How a type of the loop holds an open place.
	enum Form: CaseIterable, Equatable {
		case value
		case valueOnlyIfAvailable
		case lazy
		case sendableLazy
		case builder
		case sendableBuilder

		/// Whether plain code reads the place, so that the library type asks for a plain builder of it.
		var isReadInPlainCode: Bool {
			switch self {
			case .value, .valueOnlyIfAvailable, .lazy, .builder:
				true
			case .sendableLazy, .sendableBuilder:
				false
			}
		}

		func member(label: String, protocolName: String) -> Member {
			switch self {
			case .value:
				Member(macro: "@Instantiated", label: label, type: "any \(protocolName)")
			case .valueOnlyIfAvailable:
				Member(macro: "@Instantiated(onlyIfAvailable: true)", label: label, type: "(any \(protocolName))?")
			case .lazy:
				Member(macro: "@Instantiated", label: label, type: "LazilyInstantiated<any \(protocolName)>")
			case .sendableLazy:
				Member(macro: "@Instantiated", label: label, type: "SendableLazilyInstantiated<any \(protocolName)>")
			case .builder:
				Member(macro: #"@Instantiated(fulfilledByType: "\#(protocolName)")"#, label: label, type: "ErasedInstantiator<(), any \(protocolName)>")
			case .sendableBuilder:
				Member(macro: #"@Instantiated(fulfilledByType: "\#(protocolName)")"#, label: label, type: "SendableErasedInstantiator<(), any \(protocolName)>")
			}
		}

		/// What follows the property in the code that reads what the place holds.
		var read: String {
			switch self {
			case .value, .valueOnlyIfAvailable:
				""
			case .lazy, .sendableLazy:
				".instance"
			case .builder, .sendableBuilder:
				".instantiate()"
			}
		}

		/// The label of the `@Sendable` builder of a place for `protocolName`.
		func sendableBuilderLabel(protocolName: String) -> String {
			protocolName.prefix(1).lowercased() + protocolName.dropFirst() + (self == .valueOnlyIfAvailable ? "OptionalSendableBuilder" : "SendableBuilder")
		}
	}

	/// The type of the loop that holds the place for a `Lamp`.
	enum LampOwner: CaseIterable, Equatable {
		case passage
		case room
	}

	struct Member {
		let macro: String
		let label: String
		let type: String
	}

	struct Lamp: Equatable {
		let owner: LampOwner
		let form: Form
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let window: Form
		let lamp: Lamp?
		let leadsPassageToItself: Bool
		let holdsRoomPassage: Bool
		let holdsPolePassage: Bool
		/// Whether `Passage`, `Room` and `Pole`, in this order, declare their properties in reverse.
		let isReversed: [Bool]
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"H\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			window: random.element(of: Form.allCases),
			lamp: random.percentChance(65) ? Lamp(owner: random.element(of: LampOwner.allCases), form: random.element(of: Form.allCases)) : nil,
			leadsPassageToItself: random.percentChance(50),
			holdsRoomPassage: random.percentChance(50),
			holdsPolePassage: random.percentChance(50),
			isReversed: (0..<3).map { _ in random.percentChance(50) },
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "only Sendable builder given seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func declaration(_ name: String, macro: String = "@Instantiable", conformance: String = "", isReversed: Bool = false, members: [Member]) -> String {
			let members = isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(name): Instantiable\(conformance), @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.macro) public let \($0.label): \($0.type)\n" }.joined())}
			"""
		}
		func builder(of type: String, isSendable: Bool = false) -> Member {
			Member(macro: "@Instantiated", label: "\(type.lowercased())Builder", type: "\(isSendable ? "SendableInstantiator" : "Instantiator")<\(prefix)\(type)>")
		}
		func passage(isHeld: Bool) -> Member {
			isHeld ? Member(macro: "@Instantiated", label: "passage", type: "\(prefix)Passage") : builder(of: "Passage")
		}
		func lampMembers(of owner: LampOwner) -> [Member] {
			guard let lamp = draw.lamp, lamp.owner == owner else { return [] }
			return [lamp.form.member(label: "lamp", protocolName: "\(prefix)Lamp")]
		}
		let library = "@Instantiable(generateDependencyTree: true)"
		let core = [
			"import SafeDI",
			"public protocol \(prefix)Post: AnyObject, Sendable {}",
			"public protocol \(prefix)Window: AnyObject, Sendable {}",
			"public protocol \(prefix)Lamp: AnyObject, Sendable {}",
			declaration("Porch", macro: library, members: [Member(macro: "@Instantiated", label: "post", type: "any \(prefix)Post")]),
		]
		let home = [
			"import Core\nimport SafeDI",
			"#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)",
			declaration(
				"Passage",
				isReversed: draw.isReversed[0],
				members: [draw.window.member(label: "window", protocolName: "\(prefix)Window"), builder(of: "Room", isSendable: true)]
					+ (draw.leadsPassageToItself ? [builder(of: "Passage")] : [])
					+ lampMembers(of: .passage),
			),
			declaration("Room", isReversed: draw.isReversed[1], members: [passage(isHeld: draw.holdsRoomPassage)] + lampMembers(of: .room)),
			declaration("Pole", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Post).self])", conformance: ", \(prefix)Post", isReversed: draw.isReversed[2], members: [builder(of: "Hall"), passage(isHeld: draw.holdsPolePassage)]),
			declaration("Hall", members: [builder(of: "Porch")]),
			declaration("Cottage", macro: library, members: [builder(of: "Porch")]),
		]
		let app = [
			"import Core\nimport Home\nimport SafeDI",
			declaration("Glass", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Window).self])", conformance: ", \(prefix)Window", members: []),
		] + (draw.lamp == nil ? [] : [
			declaration("Bulb", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Lamp).self])", conformance: ", \(prefix)Lamp", members: []),
		]) + [
			declaration("Root", macro: "@Instantiable(isRoot: true)", members: [Member(macro: "@Instantiated", label: "cottage", type: "\(prefix)Cottage")]),
		]
		return [
			ModuleFixture(name: "Core", packageName: "shop", swiftFileContent: [core.joined(separator: "\n\n")]),
			ModuleFixture(name: "Home", packageName: "shop", swiftFileContent: [home.joined(separator: "\n\n")], dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [app.joined(separator: "\n\n")], dependencies: ["Core", "Home"]),
		]
	}

	/// A probe of a `Cottage` that hand-written code makes with the `@Sendable` builders alone, and one of the root's.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		// The initializer lists its builders by their labels.
		let lampArgument = draw.lamp.map { ["\($0.form.sendableBuilderLabel(protocolName: "\(prefix)Lamp")): { \(prefix)Bulb() }"] } ?? []
		let arguments = lampArgument + ["\(draw.window.sendableBuilderLabel(protocolName: "\(prefix)Window")): { \(prefix)Glass() }"]
		func passage(isHeld: Bool) -> String {
			isHeld ? "passage" : "passageBuilder.instantiate()"
		}
		func lampRead(of owner: LampOwner) -> String {
			guard let lamp = draw.lamp, lamp.owner == owner else { return "" }
			return ", \(owner == .passage ? "passage" : "room").lamp\(lamp.form.read) is \(prefix)Bulb"
		}
		let expression = { (cottage: String) in
			"""
			{ () -> String in
			    func isFilled(_ passage: \(prefix)Passage, opens: Int) -> [Bool] {
			        let own = [passage.window\(draw.window.read) is \(prefix)Glass\(lampRead(of: .passage))]
			        guard opens > 0 else { return own }
			        let room = passage.roomBuilder.instantiate()
			        return own + [true\(lampRead(of: .room))] + isFilled(room.\(passage(isHeld: draw.holdsRoomPassage)), opens: opens - 1)\(draw.leadsPassageToItself ? " + isFilled(passage.passageBuilder.instantiate(), opens: opens - 1)" : "")
			    }
			    let pole = \(cottage).porchBuilder.instantiate().post as! \(prefix)Pole
			    let laterPole = pole.hallBuilder.instantiate().porchBuilder.instantiate().post as! \(prefix)Pole
			    return [pole, laterPole].map { isFilled($0.\(passage(isHeld: draw.holdsPolePassage)), opens: 3).allSatisfy { $0 } }.description
			}()
			"""
		}
		return [
			GraphFuzzerTemplateDraw.ProbePath(name: "cottage.madeByHand", expression: expression("\(prefix)Cottage(\(arguments.joined(separator: ", ")))"), expected: "[true, true]"),
			GraphFuzzerTemplateDraw.ProbePath(name: "root.cottage", expression: expression("\(prefix)Root().cottage"), expected: "[true, true]"),
		]
	}
}
