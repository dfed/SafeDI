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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a mocked type that forwards an optional value which a type beneath
/// it receives only if available, the shape of a fault where the mock had lost the override of that value.
///
/// `Room` has a mock and forwards `lamp: Lamp?`. Beneath it `Desk` receives the lamp under another name, as a `Lamp`, only if
/// available, so that the mock offers `lamp_Lamp` for what the types beneath read. `Alcove` can stand between them and forward
/// a lamp of its own, and `Shelf`, beside `Desk`, can receive the lamp by its own label. Every type's name starts with
/// `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: `Room` holds the lamp it is forwarded; each reader beneath holds the override where the test sets it,
/// and the forwarded lamp, or `nil`, where it does not; and beneath `Alcove` each holds the lamp `Alcove` is forwarded.
///
/// The axes of the shape matrix the draw draws:
/// - An internal and a public mock: drawn.
/// - How `Room` holds `Desk` (by value, in each form of instantiator, or lazily): drawn.
/// - `Desk` in a loop with `Drawer`, whose later rounds read the same lamp: drawn where a builder builds `Desk`.
/// - A type between that forwards the label again: drawn.
/// - A second reader, by the value's own label, only if available or required (`Shelf`): drawn.
/// - The override set and not set, over a forwarded lamp and over `nil`: every graph has a probe of each.
/// - Declaration order: drawn, each type's properties as listed or reversed.
///
/// Cells not drawn, each with its reason:
/// - A forwarded value whose readers all use its own label: the mock offers no override of it.
/// - Two modules: a public mock's call from another module takes the lamp as a parameter, which
///   the repair’s own tests pin.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerForwardedOptionalDrawTests`), with its other tests
/// in less than 70 s of processor time in a debug build.
enum GraphFuzzerForwardedOptionalDraw {
	/// "FwdOptnl" in ASCII.
	static let randomSeedMask: UInt64 = 0x4677644F70746E6C

	/// How `Room` and `Alcove` hold `Desk`.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
		case lazy

		/// Whether the wrapper is a builder, beneath which a loop can close.
		var isBuilder: Bool {
			switch self {
			case .instantiator, .sendableInstantiator:
				true
			case .value, .lazy:
				false
			}
		}
	}

	/// The reader beside `Desk` that receives the lamp by its own label.
	enum Shelf: CaseIterable, Equatable {
		case absent
		case onlyIfAvailable
		case required
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let mockIsPublic: Bool
		let deskWrapper: Wrapper
		let isInLoop: Bool
		let alcoveForwardsAgain: Bool
		let shelf: Shelf
		let propertiesAreReversed: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let deskWrapper = random.element(of: Wrapper.allCases)
		return Draw(
			seed: seed,
			mockIsPublic: random.percentChance(50),
			deskWrapper: deskWrapper,
			isInLoop: random.percentChance(50) && deskWrapper.isBuilder,
			alcoveForwardsAgain: random.percentChance(50),
			shelf: random.element(of: Shelf.allCases),
			propertiesAreReversed: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "forwarded optional seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	/// The one module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let lamp = "\(prefix)Lamp"
		func desk() -> Member {
			switch draw.deskWrapper {
			case .value:
				Member(attribute: "@Instantiated", label: "desk", type: "\(prefix)Desk")
			case .instantiator:
				Member(attribute: "@Instantiated", label: "deskBuilder", type: "Instantiator<\(prefix)Desk>")
			case .sendableInstantiator:
				Member(attribute: "@Instantiated", label: "deskBuilder", type: "SendableInstantiator<\(prefix)Desk>")
			case .lazy:
				Member(attribute: "@Instantiated", label: "lazyDesk", type: "LazilyInstantiated<\(prefix)Desk>")
			}
		}
		let forwardedLamp = Member(attribute: "@Forwarded", label: "lamp", type: "\(lamp)?")
		let shelf = draw.shelf == .absent ? [] : [Member(attribute: "@Instantiated", label: "shelf", type: "\(prefix)Shelf")]
		func declaration(of type: String, macro: String = "@Instantiable", _ members: [Member]) -> String {
			self.declaration(of: type, macro: macro, members: members, in: draw)
		}
		var files = [
			"import SafeDI\n",
			"""
			public final class \(lamp): Sendable {
			    public init(_ name: String) {
			        self.name = name
			    }

			    public let name: String
			}

			""",
			declaration(
				of: "Room",
				macro: "@Instantiable(generateMock: \(draw.mockIsPublic ? ".public" : "true"))",
				[forwardedLamp, desk()] + shelf + (draw.alcoveForwardsAgain ? [Member(attribute: "@Instantiated", label: "alcoveBuilder", type: "Instantiator<\(prefix)Alcove>")] : []),
			),
			declaration(
				of: "Desk",
				[Member(attribute: "@Received(fulfilledByDependencyNamed: \"lamp\", ofType: \(lamp).self, onlyIfAvailable: true)", label: "readingLamp", type: "\(lamp)?")]
					+ (draw.isInLoop ? [Member(attribute: "@Instantiated", label: "drawerBuilder", type: "\(draw.deskWrapper == .sendableInstantiator ? "Sendable" : "")Instantiator<\(prefix)Drawer>")] : []),
			),
		]
		if draw.isInLoop {
			files.append(declaration(of: "Drawer", [desk()]))
		}
		if draw.alcoveForwardsAgain {
			files.append(declaration(of: "Alcove", [forwardedLamp, desk()] + shelf))
		}
		switch draw.shelf {
		case .absent:
			break
		case .onlyIfAvailable:
			files.append(declaration(of: "Shelf", [Member(attribute: "@Received(onlyIfAvailable: true)", label: "lamp", type: "\(lamp)?")]))
		case .required:
			files.append(declaration(of: "Shelf", [Member(attribute: "@Received", label: "lamp", type: "\(lamp)?")]))
		}
		return [ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": files.joined(separator: "\n")])]
	}

	/// The probes of `draw`'s graph: the lamp each reader holds, for each way to call the mock.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let deskStep = switch draw.deskWrapper {
		case .value:
			".desk"
		case .instantiator, .sendableInstantiator:
			".deskBuilder.instantiate()"
		case .lazy:
			".lazyDesk.instance"
		}
		/// The readers beneath `holder`: `Desk`, `Desk` a round later, and `Shelf`.
		func readers(beneath holder: String) -> [String] {
			["\(holder)\(deskStep).readingLamp"]
				+ (draw.isInLoop ? ["\(holder)\(deskStep).drawerBuilder.instantiate()\(deskStep).readingLamp"] : [])
				+ (draw.shelf == .absent ? [] : ["\(holder).shelf.lamp"])
		}
		let overrideIsRequired = draw.shelf == .required
		return [false, true].flatMap { isForwarded in
			(overrideIsRequired ? [true] : [false, true]).map { isOverridden in
				let forwarded = isForwarded ? "\(prefix)Lamp(\"forwarded\")" : "nil"
				let override = "\(prefix)Lamp(\"override\")"
				let arguments = if !isOverridden {
					"lamp: \(forwarded)"
				} else if draw.mockIsPublic || overrideIsRequired {
					"lamp: \(forwarded), lamp_\(prefix)Lamp: \(override)"
				} else {
					"lamp: \(forwarded), safeDIOverrides: .init(lamp_\(prefix)Lamp: \(override))"
				}
				let forwardedName = isForwarded ? "forwarded" : "nil"
				let beneathRoom = readers(beneath: "room")
				let beneathAlcove = draw.alcoveForwardsAgain ? readers(beneath: "alcove") : []
				let beneathEmptyAlcove = draw.alcoveForwardsAgain ? readers(beneath: "emptyAlcove") : []
				return GraphFuzzerTemplateDraw.ProbePath(
					name: "\(isForwarded ? "a lamp" : "no lamp") forwarded, override \(isOverridden ? "set" : "not set")",
					expression: "{ () -> String in let room = \(prefix)Room.mock(\(arguments)); \(draw.alcoveForwardsAgain ? "let alcove = room.alcoveBuilder.instantiate(\(prefix)Lamp(\"alcove\")); let emptyAlcove = room.alcoveBuilder.instantiate(nil); " : "")return [\((["room.lamp"] + beneathRoom + beneathAlcove + beneathEmptyAlcove).joined(separator: ", "))].map { (lamp: \(prefix)Lamp?) in lamp?.name ?? \"nil\" }.joined(separator: \" \") }()",
					expected: ([forwardedName] + beneathRoom.map { _ in isOverridden ? "override" : forwardedName } + beneathAlcove.map { _ in "alcove" } + beneathEmptyAlcove.map { _ in "nil" }).joined(separator: " "),
				)
			}
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, members: [Member], in draw: Draw) -> String {
		let members = draw.propertiesAreReversed ? members.reversed() : members
		return """
		\(macro)
		public final class \(draw.typePrefix)\(type): Instantiable, @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
