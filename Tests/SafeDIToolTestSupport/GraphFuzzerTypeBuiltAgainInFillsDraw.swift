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

/// The draw of a public mock that builds a type again inside what fills other public mocks’ places. `House` (module `Feature`,
/// `generateMock: .public`) holds a `Room`, which makes a `Back` and a `Front` (module `Kit`, `generateMock: .public`) through
/// builders. `Feature`’s `Porch` fills the place of `Back` and its `Hallway` the place of `Front`. Each holds a `Room` again, and the
/// `Porch`, in half the graphs the `Hallway` too, has an open place for a `Window`.
///
/// Which builders of a `Window` the mock takes depends on whether a `Porch` or `Hallway` is built outside every `@Sendable` function,
/// in one, or both. The new mocks once refused such a graph in one order of the properties and built it in the other.
///
/// The probe hands over each builder that `Draw.takesPlainBuilder` and `takesSendableBuilder` name, so a lost one doesn’t compile, and
/// reads that every window of three rounds is one that they made. SafeDI 2.4.6 takes the same builders in all 576 graphs that the
/// axes allow, and its code for some of them doesn’t compile.
///
/// Every type’s name starts with `B<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - Which of two builders makes a given window: `SafeDIToolPublicMockTypeBuiltInFillsTests` holds it for three rounds.
/// - A lazy `Room`: its `Porch` is built in a function of the same kind as a `Room` held by value.
/// - Declaration order: each type’s order is drawn as written or reversed (`isReversed`), not every permutation.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerTypeBuiltAgainInFillsDraw {
	/// "BuiltAgn" in ASCII.
	static let randomSeedMask: UInt64 = 0x4275696C7441676E

	/// How a type holds a `Room`.
	enum Form: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How `House` holds its `Room`: by value or by a plain builder.
		let houseForm: Form
		let porchForm: Form
		let hallwayForm: Form
		let backBuilderIsSendable: Bool
		let frontBuilderIsSendable: Bool
		let hallwayHasWindow: Bool
		let windowIsOptional: Bool
		let isReversed: Bool

		var typePrefix: String {
			"B\(seed)_"
		}

		var takesSendableBuilder: Bool {
			backBuilderIsSendable || frontBuilderIsSendable || porchForm == .sendableInstantiator || hallwayForm == .sendableInstantiator
		}

		/// Whether the mock takes a plain builder, for a window built outside every `@Sendable` function. Beside a `Sendable` one it
		/// does where a plain call builds the type with the window and a fill holds a `Room` in the form in which `House` does.
		var takesPlainBuilder: Bool {
			!takesSendableBuilder
				|| ([porchForm, hallwayForm].contains(houseForm) && (!backBuilderIsSendable || (hallwayHasWindow && !frontBuilderIsSendable)))
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			houseForm: random.element(of: [.value, .instantiator]),
			porchForm: random.element(of: Form.allCases),
			hallwayForm: random.element(of: Form.allCases),
			backBuilderIsSendable: random.percentChance(30),
			frontBuilderIsSendable: random.percentChance(50),
			hallwayHasWindow: random.percentChance(50),
			windowIsOptional: random.percentChance(50),
			isReversed: random.percentChance(50),
		)
	}

	/// The modules of `draw`: `Kit`, and `Feature` above it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", conformances: String = "", initializerAccess: String = "public ", _ properties: [(declaration: String, label: String, type: String)]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable\(conformances) {
			    \(initializerAccess)init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.declaration) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func room(as form: Form) -> (declaration: String, label: String, type: String) {
			let type = switch form {
			case .value: "\(prefix)Room"
			case .instantiator: "Instantiator<\(prefix)Room>"
			case .sendableInstantiator: "SendableInstantiator<\(prefix)Room>"
			}
			return ("@Instantiated", "room", type)
		}
		let window = draw.windowIsOptional
			? (declaration: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")
			: (declaration: "@Instantiated", label: "window", type: "any \(prefix)Window")
		let publicMock = "@Instantiable(generateDependencyTree: true, generateMock: .public)"
		let kit = [
			"import SafeDI\n",
			"public protocol \(prefix)Hall: AnyObject {}\n",
			"public protocol \(prefix)Yard: AnyObject {}\n",
			// A mock builds a type whose initializer it can call itself, so these keep theirs to their module.
			type("Front", attribute: publicMock, initializerAccess: "", [("@Instantiated", "hall", "any \(prefix)Hall")]),
			type("Back", attribute: publicMock, initializerAccess: "", [("@Instantiated", "yard", "any \(prefix)Yard")]),
		]
		let feature = [
			"import Kit\nimport SafeDI\n",
			"public protocol \(prefix)Window: AnyObject {}\n",
			type(
				"Hallway",
				attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Hall).self])",
				conformances: ", \(prefix)Hall",
				(draw.hallwayHasWindow ? [window] : []) + [room(as: draw.hallwayForm)],
			),
			type("Porch", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Yard).self])", conformances: ", \(prefix)Yard", [window, room(as: draw.porchForm)]),
			type("Room", [
				("@Instantiated", "back", "\(draw.backBuilderIsSendable ? "Sendable" : "")Instantiator<\(prefix)Back>"),
				("@Instantiated", "front", "\(draw.frontBuilderIsSendable ? "Sendable" : "")Instantiator<\(prefix)Front>"),
			]),
			type("House", attribute: publicMock, [room(as: draw.houseForm)]),
		]
		return [
			ModuleFixture(name: "Kit", packageName: "kitpackage", swiftFileContentByFilePath: ["Kit.swift": kit.joined(separator: "\n")]),
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")], dependencies: ["Kit"]),
		]
	}

	/// The probe of `draw`’s graph: how many of the windows of three rounds a passed builder made, and how many it didn’t.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		func opened(_ form: Form) -> String {
			form == .value ? "room" : "room.instantiate()"
		}
		// A builder’s label follows the name of its type.
		let label = "\(prefix.lowercased())\(draw.windowIsOptional ? "WindowOptional" : "Window")"
		let arguments = [draw.takesPlainBuilder ? "\(label)Builder" : nil, draw.takesSendableBuilder ? "\(label)SendableBuilder" : nil]
			.compactMap(\.self)
			.map { "\($0): { TestWindow() }" }
		let statements = [
			"final class TestWindow: \(prefix)Window {}",
			"func isSet(_ window: (any \(prefix)Window)?) -> Bool { window is TestWindow }",
			"func windows(of room: \(prefix)Room, rounds: Int) -> [Bool] { guard rounds > 0 else { return [] }; let porch = room.back.instantiate().yard as! \(prefix)Porch; let hallway = room.front.instantiate().hall as! \(prefix)Hallway; return [isSet(porch.window)]\(draw.hallwayHasWindow ? " + [isSet(hallway.window)]" : "") + windows(of: porch.\(opened(draw.porchForm)), rounds: rounds - 1) + windows(of: hallway.\(opened(draw.hallwayForm)), rounds: rounds - 1) }",
			"let set = windows(of: \(prefix)House.mock(\(arguments.joined(separator: ", "))).\(opened(draw.houseForm)), rounds: 3)",
			"return \"\\(set.count { $0 }) set, \\(set.count { !$0 }) not\"",
		]
		return [
			.init(
				name: "windows",
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: "\(draw.hallwayHasWindow ? 14 : 7) set, 0 not",
			),
		]
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "type built again in fills, seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
