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

/// The draw of a value that a test sets in `mock()`: which of the mock’s types get it. An app declares a label above the
/// mocked type once, in one form, so the types that only take what an app hands them in another form get `nil`.
///
/// One graph holds three mocks, which share no type:
/// - `Screen` builds `Speaker`, which requires `signal` as a `Player`, and `Knob`, which receives a `Lamp?` under that label
///   only if available, beside `Speaker`, beneath it or around it (`Draw.place`). No app hands the `Knob` of `Screen` a
///   `Lamp`. `Screen` may receive `Dimmer` too, which receives the `Lamp?` as well: an app builds it elsewhere, so the mock
///   offers a `Lamp` for it alone.
/// - `Home` builds `Hall`, which makes `paint: Oil` for itself, and beneath it `Frame` receives `paint: Water?` only if
///   available: it gets `nil` in every app. A `Frame` that `Home` builds itself gets the `Water` that a test sets.
/// - `Account` makes `user: User` for itself and receives `Card`, which receives `user: User?`. The mock makes that one apart,
///   and what a test sets for it reaches `Card`.
///
/// Every type’s name starts with `V<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own, so no corpus graph changes with it.
///
/// Cells not drawn, each with its reason:
/// - Two types that require the label in two forms: the tool refuses the mock as it refuses the app, which the unit tests
///   hold.
/// - The mock of an app’s root: it offers no such value, so there is nothing to set.
/// - A value that no declaration makes, instantiated only if available: `GraphFuzzerSetOptionalMockValueDraw` draws it.
/// - A loop: the several forms of one label in it are `GraphFuzzerSeveralFormsInLoopDraw`’s.
/// - An `Account` that makes its own `user` lazily: the mock hands that one’s instance to `Card` too, as it does where both ask
///   for one form, and offers one entry.
/// - Another module’s public mock, whose type requires the label in another form: the unit tests hold it.
/// - The integrations apart: the graph is one module without a library type, which both write alike.
enum GraphFuzzerMockValueNoAppGivesDraw {
	/// "NoAppGiv" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E6F417070476976

	/// Where `Knob` stands beside the type that requires the label in another form.
	enum Place: String, CaseIterable, Equatable {
		case besideSpeaker
		case beneathSpeaker
		case aroundSpeaker
	}

	/// How a type builds another.
	enum Edge: String, CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
		case lazy

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			case .lazy:
				"LazilyInstantiated<\(type)>"
			}
		}

		/// The step a probe takes across this edge, after the property’s label.
		var step: String {
			switch self {
			case .value:
				""
			case .instantiator, .sendableInstantiator:
				".instantiate()"
			case .lazy:
				".instance"
			}
		}

		func label(_ label: String) -> String {
			switch self {
			case .value, .lazy:
				label
			case .instantiator, .sendableInstantiator:
				"\(label)Builder"
			}
		}
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let place: Place
		let knobEdge: Edge
		/// Whether `Screen` receives `Dimmer`, for which the mock offers the `Lamp`.
		let hasDimmer: Bool
		/// How `Hall` builds `Frame`.
		let frameEdge: Edge
		/// Whether `Home` builds a `Frame` beside `Hall`.
		let hasFrameOutsideHall: Bool
		let isReversed: Bool

		var typePrefix: String {
			"V\(seed)_"
		}
	}

	struct Property {
		let attribute: String
		let label: String
		let type: String
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			place: random.element(of: Place.allCases),
			knobEdge: random.element(of: Edge.allCases),
			hasDimmer: random.percentChance(60),
			frameEdge: random.element(of: Edge.allCases),
			hasFrameOutsideHall: random.percentChance(60),
			isReversed: random.percentChance(50),
		)
	}

	/// `App`, the one module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let content = "import SafeDI\n\n" + (screenDeclarations(of: draw) + homeDeclarations(of: draw) + accountDeclarations(of: draw)).joined(separator: "\n")
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": content])]
	}

	/// The probes of `draw`’s graph, each reading which types hold the value set.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		func read(_ values: [String]) -> String {
			"return [\(values.joined(separator: ", "))].map { $0 == nil ? \"nil\" : $0 === set ? \"set\" : \"another\" }.joined(separator: \" \")"
		}
		let knobStep = "\(draw.knobEdge.label("knob"))\(draw.knobEdge.step)"
		let knob = switch draw.place {
		case .besideSpeaker, .aroundSpeaker:
			"screen.\(knobStep)"
		case .beneathSpeaker:
			"screen.speaker.\(knobStep)"
		}
		let screen = draw.hasDimmer
			? "\(prefix)Screen.mock(signal_\(prefix)Player: \(prefix)Player(), safeDIOverrides: .init(signal: set))"
			: "\(prefix)Screen.mock(signal: \(prefix)Player())"
		let hallFrame = "home.hall.\(draw.frameEdge.label("frame"))\(draw.frameEdge.step).paint"
		return [
			.init(
				name: "screen",
				expression: "{ () -> String in let set = \(prefix)Lamp(); let screen = \(screen); \(read(["\(knob).signal"] + (draw.hasDimmer ? ["screen.dimmer.signal"] : []))) }()",
				expected: draw.hasDimmer ? "nil set" : "nil",
			),
			.init(
				name: "home",
				expression: "{ () -> String in let set = \(prefix)Water(); let home = \(prefix)Home.mock(\(draw.hasFrameOutsideHall ? "safeDIOverrides: .init(paint: set)" : "")); \(read([hallFrame] + (draw.hasFrameOutsideHall ? ["home.frame.paint"] : []))) }()",
				expected: draw.hasFrameOutsideHall ? "nil set" : "nil",
			),
			.init(
				name: "account",
				expression: "{ () -> String in let set = \(prefix)User(); let account = \(prefix)Account.mock(safeDIOverrides: .init(user_\(prefix)User_Optional: { set })); \(read(["account.card.user", "account.user as \(prefix)User?"])) }()",
				expected: "set another",
			),
		]
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "mock value no app gives seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	// MARK: Private

	private static func screenDeclarations(of draw: Draw) -> [String] {
		let prefix = draw.typePrefix
		let speaker = Property(attribute: "@Instantiated", label: "speaker", type: "\(prefix)Speaker")
		let knob = Property(attribute: "@Instantiated", label: draw.knobEdge.label("knob"), type: draw.knobEdge.spelling(of: "\(prefix)Knob"))
		let player = Property(attribute: "@Received", label: "signal", type: "\(prefix)Player")
		let lamp = Property(attribute: "@Received(onlyIfAvailable: true)", label: "signal", type: "\(prefix)Lamp?")
		let (builtByScreen, builtBySpeaker, builtByKnob): ([Property], [Property], [Property]) = switch draw.place {
		case .besideSpeaker:
			([speaker, knob], [], [])
		case .beneathSpeaker:
			([speaker], [knob], [])
		case .aroundSpeaker:
			([knob], [], [speaker])
		}
		return [
			"public final class \(prefix)Player: Sendable { public init() {} }\n",
			"public final class \(prefix)Lamp: Sendable { public init() {} }\n",
			declaration(of: "Screen", isMocked: true, in: draw, builtByScreen + (draw.hasDimmer ? [Property(attribute: "@Received", label: "dimmer", type: "\(prefix)Dimmer")] : [])),
			declaration(of: "Speaker", in: draw, [player] + builtBySpeaker),
			declaration(of: "Knob", in: draw, [lamp] + builtByKnob),
		] + (draw.hasDimmer ? [declaration(of: "Dimmer", in: draw, [lamp])] : [])
	}

	private static func homeDeclarations(of draw: Draw) -> [String] {
		let prefix = draw.typePrefix
		return [
			"public final class \(prefix)Water: Sendable { public init() {} }\n",
			declaration(of: "Oil", in: draw, []),
			declaration(of: "Home", isMocked: true, in: draw, [Property(attribute: "@Instantiated", label: "hall", type: "\(prefix)Hall")] + (draw.hasFrameOutsideHall ? [Property(attribute: "@Instantiated", label: "frame", type: "\(prefix)Frame")] : [])),
			declaration(of: "Hall", in: draw, [
				Property(attribute: "@Instantiated", label: "paint", type: "\(prefix)Oil"),
				Property(attribute: "@Instantiated", label: draw.frameEdge.label("frame"), type: draw.frameEdge.spelling(of: "\(prefix)Frame")),
			]),
			declaration(of: "Frame", in: draw, [Property(attribute: "@Received(onlyIfAvailable: true)", label: "paint", type: "\(prefix)Water?")]),
		]
	}

	private static func accountDeclarations(of draw: Draw) -> [String] {
		let prefix = draw.typePrefix
		return [
			declaration(of: "User", in: draw, []),
			declaration(of: "Account", isMocked: true, in: draw, [
				Property(attribute: "@Instantiated", label: "user", type: "\(prefix)User"),
				Property(attribute: "@Received", label: "card", type: "\(prefix)Card"),
			]),
			declaration(of: "Card", in: draw, [Property(attribute: "@Received", label: "user", type: "\(prefix)User?")]),
		]
	}

	private static func declaration(of name: String, isMocked: Bool = false, in draw: Draw, _ properties: [Property]) -> String {
		let properties = draw.isReversed ? properties.reversed() : properties
		return """
		@Instantiable\(isMocked ? "(generateMock: true)" : "")
		public final class \(draw.typePrefix)\(name): Instantiable, @unchecked Sendable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}

		"""
	}
}
