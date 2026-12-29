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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a loop through an actor beneath a root that may be on the main
/// actor, the shape of a fault where the root declared a plain function for the value that the actor takes beside a `@Sendable`
/// one of the same text. The plain one was on the main actor, and Swift 6 let the actor take nothing it returned.
///
/// `Gate`, an actor, holds a `Pole`, which opens a `Room`, which holds a `Gate` again. One of the three may also open one of them
/// by a `SendableInstantiator`, which is what makes a `@Sendable` function of each. `Root` enters the loop at one of the three.
/// Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: how many objects three laps of the loop make, and what the `SendableInstantiator` opens, from `Root()`
/// and from `Root.mock()`, and how many of them read a wrong `Token`. Every object is new, and each reads the token of the `Room`
/// or the `Root` nearest above it, as with SafeDI 2.4.6.
///
/// The axes of the shape matrix the draw draws:
/// - `Root` on the main actor or not: drawn.
/// - What the actor takes, `Sendable` or not: drawn.
/// - How `Room` holds the actor, as a value or by an `Instantiator`: drawn.
/// - Which type the `SendableInstantiator` opens, and which holds it: drawn, with none in one seed of ten.
/// - Where `Root` enters the loop, and whether by a value, a builder or a class that stands between: drawn.
/// - How `Pole` opens the `Room`, by a plain builder or a `SendableInstantiator`: drawn. Only with the latter do the calls of the
///   plain functions never have what a `Room` makes.
/// - A `Token` read only if available, by `Gate`, `Pole` or both, which `Room` makes, and `Root` or not: drawn, or none.
/// - Whether a library declares every type but `Root`: drawn.
/// - Declaration order: drawn, each type's properties as listed or reversed.
///
/// Cells not drawn, each with its reason:
/// - No `SendableInstantiator` beneath a root on the main actor where the actor's value isn't `Sendable`: Swift refuses the app,
///   as with SafeDI 2.4.6, since every function of the loop is on the main actor.
/// - An actor that is a library type: `GraphFuzzerLibraryActorDraw` draws it (`Shelf`).
enum GraphFuzzerLoopThroughActorDraw {
	/// "LoopActr" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F7041637472

	/// A type of the loop, in the order in which the loop goes through them.
	enum Member: String, CaseIterable, Equatable {
		case gate = "Gate"
		case pole = "Pole"
		case room = "Room"
	}

	/// How `Root` enters the loop.
	enum Entry: CaseIterable, Equatable {
		case value
		case builder
		/// By a class, `House`, which holds the value.
		case house
	}

	/// The `SendableInstantiator` in the loop.
	struct SendableBuilder: Equatable {
		let holder: Member
		let opened: Member
	}

	/// The `Token` in the loop, which each `Room` makes.
	struct Token: Equatable {
		let readers: [Member]
		let rootMakesOne: Bool
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let isRootOnMainActor: Bool
		let isPoleSendable: Bool
		let roomHoldsGateBuilder: Bool
		let poleHoldsSendableRoomBuilder: Bool
		let sendableBuilder: SendableBuilder?
		let token: Token?
		let entry: Entry
		let entered: Member
		let typesAreInLibrary: Bool
		let propertiesAreReversed: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether SafeDI 2.4.7's first versions wrote code for the graph that Swift 6 refuses.
		var tookValueOfMainActor: Bool {
			isRootOnMainActor && !isPoleSendable && (sendableBuilder != nil || poleHoldsSendableRoomBuilder)
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let isRootOnMainActor = random.percentChance(75)
		let sendableBuilder = SendableBuilder(holder: random.element(of: Member.allCases), opened: random.element(of: Member.allCases))
		let hasSendableBuilder = random.percentChance(90)
		let isPoleSendable = random.percentChance(25)
		let poleHoldsSendableRoomBuilder = random.percentChance(40)
		let token = Token(readers: random.element(of: [[.gate], [.pole], [.gate, .pole]]), rootMakesOne: random.percentChance(50))
		let hasToken = random.percentChance(60)
		return Draw(
			seed: seed,
			isRootOnMainActor: isRootOnMainActor,
			isPoleSendable: isPoleSendable || isRootOnMainActor && !hasSendableBuilder && !poleHoldsSendableRoomBuilder,
			roomHoldsGateBuilder: random.percentChance(50),
			poleHoldsSendableRoomBuilder: poleHoldsSendableRoomBuilder,
			sendableBuilder: hasSendableBuilder ? sendableBuilder : nil,
			token: hasToken ? token : nil,
			entry: random.element(of: Entry.allCases),
			entered: random.element(of: Member.allCases),
			typesAreInLibrary: random.percentChance(50),
			propertiesAreReversed: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "loop through actor seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `App`, and beneath it `Library` where that declares the types (`typesAreInLibrary`).
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func declaration(of type: String, as kind: String = "final class", attributes: String = "@Instantiable", conformances: String = "", _ properties: [(label: String, type: String)]) -> String {
			let properties = draw.propertiesAreReversed ? properties.reversed() : properties
			return """
			\(attributes)
			public \(kind) \(prefix)\(type): Instantiable\(conformances) {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.label == "token" && $0.type.hasSuffix("?") ? "@Received(onlyIfAvailable: true)" : "@Instantiated") public \(kind == "actor" ? "nonisolated(unsafe) " : "")let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func members(of holder: Member, _ next: (label: String, type: String)) -> [(label: String, type: String)] {
			var members = [next]
			if let builder = draw.sendableBuilder, builder.holder == holder {
				members.append((label: "other", type: "SendableInstantiator<\(prefix)\(builder.opened.rawValue)>"))
			}
			if let token = draw.token, holder == .room || token.readers.contains(holder) {
				members.append((label: "token", type: "\(prefix)Token\(holder == .room ? "" : "?")"))
			}
			return members
		}
		let entered = "\(prefix)\(draw.entered.rawValue)"
		let held = switch draw.entry {
		case .value: (label: "top", type: entered)
		case .builder: (label: "top", type: "Instantiator<\(entered)>")
		case .house: (label: "house", type: "\(prefix)House")
		}
		let root = declaration(
			of: "Root",
			attributes: draw.isRootOnMainActor
				? "@Instantiable(isRoot: true, generatedInitializerAttributes: \"@MainActor\", mockAttributes: \"@MainActor\", generateMock: true)\n@MainActor"
				: "@Instantiable(isRoot: true, generateMock: true)",
			(draw.token?.rootMakesOne == true ? [(label: "token", type: "\(prefix)Token")] : []) + [held],
		)
		var types = [
			declaration(of: "Gate", as: "actor", members(of: .gate, (label: "pole", type: "\(prefix)Pole"))),
			declaration(of: "Pole", conformances: draw.isPoleSendable ? ", @unchecked Sendable" : "", members(of: .pole, (label: "room", type: "\(draw.poleHoldsSendableRoomBuilder ? "Sendable" : "")Instantiator<\(prefix)Room>"))),
			declaration(of: "Room", members(of: .room, (label: "gate", type: draw.roomHoldsGateBuilder ? "Instantiator<\(prefix)Gate>" : "\(prefix)Gate"))),
		]
		if draw.entry == .house {
			types.append(declaration(of: "House", [(label: "top", type: entered)]))
		}
		if draw.token != nil {
			types.append(declaration(of: "Token", conformances: ", @unchecked Sendable", []))
		}
		guard draw.typesAreInLibrary else {
			return [ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": (["import SafeDI\n", root] + types).joined(separator: "\n")])]
		}
		return [
			ModuleFixture(name: "Library", packageName: "librarypackage", swiftFileContentByFilePath: ["Library.swift": (["import SafeDI\n"] + types).joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": ["import Library\nimport SafeDI\n", root].joined(separator: "\n")], dependencies: ["Library"]),
		]
	}

	/// The probes of `draw`'s graph: how many objects three laps of the loop make and how many of
	/// them read a wrong token, from the root and from its mock.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let lapCount = 3
		return ["()", ".mock()"].map { construction in
			var statements = ["let root = \(draw.typePrefix)Root\(construction)", "var made = [AnyObject]()"]
			var madeCount = 0
			if draw.token != nil {
				statements.append("var wrongTokens = 0")
			}
			var tokenAbove = draw.token?.rootMakesOne == true ? "root.token" : "nil"
			var current = switch draw.entry {
			case .value: "root.top"
			case .builder: "root.top.instantiate()"
			case .house: "root.house.top"
			}
			let order = Array(Member.allCases.drop { $0 != draw.entered } + Member.allCases.prefix { $0 != draw.entered })
			for step in 0..<lapCount * order.count {
				let member = order[step % order.count]
				statements += ["let object\(step) = \(current)", "made.append(object\(step))"]
				madeCount += 1
				if draw.sendableBuilder?.holder == member {
					statements.append("made.append(object\(step).other.instantiate())")
					madeCount += 1
				}
				if let token = draw.token {
					if member == .room {
						tokenAbove = "object\(step).token"
					} else if token.readers.contains(member) {
						statements.append("wrongTokens += object\(step).token === \(tokenAbove) ? 0 : 1")
					}
				}
				current = switch member {
				case .gate: "object\(step).pole"
				case .pole: "object\(step).room.instantiate()"
				case .room: "object\(step).gate\(draw.roomHoldsGateBuilder ? ".instantiate()" : "")"
				}
			}
			// The text is a statement of its own because Swift 6.2.3 doesn’t compile this closure in the Swift 6 language mode where a closure
			// that is handed on reads `made`: “pattern that the region based isolation checker does not understand how to check”.
			statements += [
				"let text = \"\\(Set(made.map(ObjectIdentifier.init)).count)\(draw.token == nil ? "" : " \\(wrongTokens)")\"",
				"withExtendedLifetime(root) {}",
				"return text",
			]
			let closure = "{ \(draw.isRootOnMainActor ? "@MainActor " : "")() -> String in \(statements.joined(separator: "; ")) }"
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "Root\(construction)",
				expression: draw.isRootOnMainActor ? "MainActor.assumeIsolated \(closure)" : "\(closure)()",
				expected: "\(madeCount)\(draw.token == nil ? "" : " 0")",
			)
		}
	}
}
