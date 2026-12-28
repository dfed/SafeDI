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

/// The draw of a dependency loop in a mock whose types read a value that isn’t `@Instantiable`. `Hall`
/// (`generateMock: true`) builds `Ring` in one of five wrappers, `Ring` builds `Panel` by value, lazily or by a plain builder,
/// in most graphs under a second label in another of these, and `Panel` makes `Ring` again through a plain or a thread-safe
/// builder. `Ring` also builds `Peek`, which receives `mark: Mark?` only if available, and `Clip`, whose initializer has a
/// parameter with a default value that counts how often it runs. In half the graphs `Panel` builds `Glance`, which receives
/// `mark` under another name, and in some it instantiates `mark` only if available, which it can’t build. `Source` says where
/// the types find `mark`.
///
/// The probes walk three rounds of the loop, the second through the second label where there is one, and read every value: with
/// nothing set, with `Peek` and the size of `Clip` set in the configuration of `Ring`, and, where the mock offers it, with
/// `mark` set. They end with the number of default values that ran. Each round holds what the first does, and a type that
/// instantiates `mark` only if available hides it from the types beneath.
///
/// SafeDI 2.4.6 reads the same, with four exceptions. `Glance` gets the value that `mock()` takes for `Ring` although `Panel`,
/// which stands between them, declares its own; an app gives both the same value. Where `Panel` declares `mark` and the loop is
/// thread-safe, the first `Panel` gets `nil` for the value that a test sets, though plain functions make it. Where no function is thread-safe and `Panel`
/// alone declares `mark`, `Panel` and the types beneath it get `nil` for the value that a test sets. And 2.4.6’s own code for
/// some graphs that hold a `Glance` doesn’t compile.
///
/// Every type’s name starts with `R<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - A `Panel` that instantiates `mark` only if available in a graph with a `Keeper`: SafeDI refuses it, since `Panel` hides
///   the value that the next round’s `Keeper` requires.
/// - A `Panel` that instantiates `mark` only if available in a graph with `Notes` and no thread-safe function: the mock then
///   offers an override of `mark` beside the one it makes and hands `Peek` the override alone, so `Peek` gets `nil` with
///   nothing set, where an app gives it the value made. SafeDI 2.4.6 does so too.
/// - A `Mark` that isn’t `Sendable`: a mock whose loop is thread-safe can’t capture it, in SafeDI 2.4.6 either, and
///   `GraphFuzzerSetMockValueDraw` draws one outside loops.
/// - A public mock: it takes a builder of `mark`, which `GraphFuzzerMockValueInTwoFormsDraw` draws in loops.
/// - Two parents of `Panel`: `Ring` builds it under two labels instead, so that one type has two properties in the loop.
/// - Declaration order: each type’s order is drawn as written or reversed (`isReversed`), not every permutation.
/// - The integrations apart: both write the mocks of a single module alike.
enum GraphFuzzerValueInMockLoopDraw {
	/// "LoopValu" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F7056616C75

	typealias Edge = GraphFuzzerSetMockValueDraw.Edge

	/// Where the types beneath `Hall` find `mark`.
	enum Source: CaseIterable, Equatable {
		/// No type declares it, so the mock offers it as an override alone.
		case nowhere
		/// `Hall` instantiates it only if available.
		case hall
		/// `Ring` builds `Keeper`, which needs it lazily, so the mock takes it and hands it on in two forms.
		case keeper
		/// `Ring` instantiates it, so the mock takes it, beside `Vault`, which instantiates it only if available.
		case ring
		/// `Hall` builds `Desk`, which requires it, and `Notes`, an app’s root, says what it is made of, so the mock makes one.
		case notes
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let source: Source
		/// How `Hall` builds the first `Ring`.
		let entryEdge: Edge
		/// How `Ring` builds `Panel`.
		let panelEdge: Edge
		/// How `Ring` builds a second `Panel`, or `nil` where it doesn’t.
		let sparePanelEdge: Edge?
		/// Whether `Panel` makes the next `Ring` through a thread-safe builder.
		let isLoopThreadSafe: Bool
		/// Whether `Panel` builds `Glance`, which receives `mark` under another name.
		let hasRename: Bool
		/// Whether `Panel` instantiates `mark` only if available.
		let panelDeclaresValue: Bool
		/// Whether every type’s declaration order is reversed.
		let isReversed: Bool

		/// Whether `Panel` and the types beneath it get `nil` for a value that a test sets, in every round or in all but the
		/// first (`firstPanelReadsValue`). They do where `Panel` declares the value, which it can’t build, and a thread-safe
		/// function makes `Panel`.
		var panelHidesValue: Bool {
			panelDeclaresValue && (entryEdge.isThreadSafe || isLoopThreadSafe)
		}

		/// Whether the first `Panel`, and what it builds itself, get the value that a test sets though a later one gets `nil`:
		/// plain functions make the first. What the mock makes for a type that requires it reaches no `Panel` that declares the
		/// value.
		var firstPanelReadsValue: Bool {
			!entryEdge.isThreadSafe && source != .notes
		}

		/// Whether a thread-safe loop that a plain wrapper enters holds a value that a test sets both above `Panel` and in it.
		var threadSafeLoopReadsTwoValues: Bool {
			source == .hall && panelDeclaresValue && !entryEdge.isThreadSafe && isLoopThreadSafe
		}

		/// Whether `mock()` takes the value of a type that the thread-safe loop makes again, beside a type that can’t build it.
		var threadSafeLoopMakesOwnerOfTakenValueAgain: Bool {
			source == .ring && isLoopThreadSafe
		}

		var typePrefix: String {
			"R\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let inner = [Edge.value, .instantiator, .lazy]
		let panelEdge = random.element(of: inner)
		let source = random.element(of: Source.allCases + [.hall])
		let entryEdge = random.element(of: Edge.allCases + [.sendableLazy])
		let sparePanelEdge = random.percentChance(60) ? random.element(of: inner.filter { $0 != panelEdge }) : nil
		let isLoopThreadSafe = random.percentChance(50)
		let canPanelDeclareValue = switch source {
		case .nowhere, .hall, .ring: true
		case .keeper: false
		case .notes: entryEdge.isThreadSafe || isLoopThreadSafe
		}
		return Draw(
			seed: seed,
			source: source,
			entryEdge: entryEdge,
			panelEdge: panelEdge,
			sparePanelEdge: sparePanelEdge,
			isLoopThreadSafe: isLoopThreadSafe,
			hasRename: random.percentChance(50),
			panelDeclaresValue: canPanelDeclareValue && random.percentChance(source == .hall ? 70 : 50),
			isReversed: random.percentChance(50),
		)
	}

	/// The only module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", parameter: String? = nil, _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			let assigned = properties.map(\.label) + (parameter == nil ? [] : ["size"])
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable {
			    public init(\((properties.map { "\($0.label): \($0.type)" } + [parameter].compactMap(\.self)).joined(separator: ", "))) {
			\(assigned.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
			    }

			\((properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" } + (parameter == nil ? [] : ["    public let size: Int"])).joined(separator: "\n"))
			}

			"""
		}
		func built(_ name: String, _ edge: Edge, label: String? = nil) -> (attribute: String, label: String, type: String) {
			("@Instantiated", label ?? name.lowercased(), edge.spelling(of: prefix + name))
		}
		let value = "\(prefix)Mark?"
		let declarations = [
			"""
			public final class \(prefix)Mark: Sendable {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}

			public enum \(prefix)Defaults {
			    public nonisolated(unsafe) static var count = 0
			    public static func next() -> Int { count += 1; return 1 }
			}

			""",
			type("Hall", attribute: "@Instantiable(generateMock: true)", (draw.source == .hall ? [("@Instantiated(onlyIfAvailable: true)", "mark", value)] : []) + [built("Ring", draw.entryEdge)] + (draw.source == .notes ? [built("Desk", .value)] : [])),
			type("Ring", [built("Peek", .value), built("Clip", .value), built("Panel", draw.panelEdge)] + (draw.sparePanelEdge.map { [built("Panel", $0, label: "spare")] } ?? []) + (draw.source == .keeper ? [built("Keeper", .value)] : []) + (draw.source == .ring ? [("@Instantiated", "mark", "\(prefix)Mark"), built("Vault", .value)] : [])),
			type("Panel", (draw.panelDeclaresValue ? [("@Instantiated(onlyIfAvailable: true)", "mark", value)] : []) + [built("Ring", draw.isLoopThreadSafe ? .sendableInstantiator : .instantiator, label: "again")] + (draw.hasRename ? [built("Glance", .value)] : [])),
			type("Peek", [("@Received(onlyIfAvailable: true)", "mark", value)]),
			type("Clip", parameter: "size: Int = \(prefix)Defaults.next()", []),
		] + (draw.hasRename ? [type("Glance", [("@Received(fulfilledByDependencyNamed: \"mark\", ofType: \(prefix)Mark.self, onlyIfAvailable: true)", "seen", value)])] : [])
			+ (draw.source == .ring ? [type("Vault", [("@Instantiated(onlyIfAvailable: true)", "mark", value)])] : [])
			+ (draw.source == .keeper ? [type("Keeper", [("@Received", "mark", "SendableLazilyInstantiated<\(prefix)Mark>")])] : [])
			+ (draw.source == .notes ? [
				type("Desk", [("@Received", "mark", "\(prefix)Mark")]),
				type("Bulb", []),
				"""
				extension \(prefix)Mark {
				    public convenience init(_: \(prefix)Bulb) { self.init("made") }
				}

				""",
				type("Notes", attribute: "@Instantiable(isRoot: true)", [("@Instantiated(fulfilledByType: \"\(prefix)Bulb\", erasedToConcreteExistential: true)", "mark", "\(prefix)Mark"), built("Hall", .value)]),
			] : [])
		return [
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + declarations.joined(separator: "\n")]),
		]
	}

	/// The probes of `draw`’s graph: three rounds of its loop with nothing set, with `Peek` and `Clip` set, and with `mark` set
	/// where the mock offers it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let isTaken = switch draw.source {
		case .nowhere, .hall, .notes: false
		case .keeper, .ring: true
		}
		/// `value` is what the types above `Panel` read, `inFirstPanel` what the first `Panel` and the types it builds itself do,
		/// and `beneathPanel` what every other type does.
		func probe(_ name: String, overrides: [String], value: String, inFirstPanel: String? = nil, beneathPanel: String, isTypeSet: Bool) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let takenLabel = draw.source == .ring && draw.panelDeclaresValue ? "mark_\(prefix)Mark" : "mark"
			let arguments = (isTaken ? ["\(takenLabel): \(prefix)Mark(\"given\")"] : []) + (overrides.isEmpty ? [] : ["safeDIOverrides: .init(\(overrides.joined(separator: ", ")))"])
			var statements = [
				"\(prefix)Defaults.count = 0",
				"var words = [String]()",
				"let hall = \(prefix)Hall.mock(\(arguments.joined(separator: ", ")))",
			]
			var expected = [String]()
			func read(_ word: String, expecting expectedWord: String) {
				statements.append("words.append(\(word))")
				expected.append(expectedWord)
			}
			func readValue(_ optionalValue: String, expecting expectedWord: String) {
				read("\(optionalValue)?.name ?? \"nil\"", expecting: expectedWord)
			}
			if draw.source == .hall {
				readValue("hall.mark", expecting: value)
			}
			for round in 0..<3 {
				let ring = "ring\(round)"
				let panel = "panel\(round)"
				statements.append("let \(ring) = \(round == 0 ? "hall.ring\(draw.entryEdge.step)" : "panel\(round - 1).again.instantiate()")")
				let valueInRing = round > 0 && !isTaken ? beneathPanel : value
				readValue("\(ring).peek.mark", expecting: isTypeSet ? "made" : valueInRing)
				read("String(\(ring).clip.size)", expecting: isTypeSet ? "7" : "1")
				switch draw.source {
				case .nowhere, .hall, .notes:
					break
				case .keeper:
					read("\(ring).keeper.mark.instance.name", expecting: "given")
				case .ring:
					read("\(ring).mark.name", expecting: "given")
					readValue("\(ring).vault.mark", expecting: "nil")
				}
				if let sparePanelEdge = draw.sparePanelEdge, round == 1 {
					statements.append("let \(panel) = \(ring).spare\(sparePanelEdge.step)")
				} else {
					statements.append("let \(panel) = \(ring).panel\(draw.panelEdge.step)")
				}
				let valueInPanel = round == 0 ? inFirstPanel ?? beneathPanel : beneathPanel
				if draw.panelDeclaresValue {
					readValue("\(panel).mark", expecting: valueInPanel)
				}
				if draw.hasRename {
					readValue("\(panel).glance.seen", expecting: valueInPanel)
				}
			}
			// A thread-safe function reads the default value each time it builds a `Clip`. A mock without one reads it once.
			let defaultValueCount = isTypeSet ? 0 : draw.entryEdge.isThreadSafe || draw.isLoopThreadSafe ? 3 : 1
			read("String(\(prefix)Defaults.count)", expecting: "\(defaultValueCount)")
			return .init(
				name: name,
				expression: "{ () -> String in \(statements.joined(separator: "; ")); return words.joined(separator: \" \") }()",
				expected: expected.joined(separator: " "),
			)
		}
		let unset = isTaken ? "given" : draw.source == .notes ? "made" : "nil"
		let unsetBeneathPanel = draw.panelDeclaresValue ? "nil" : unset
		let typeOverrides = ["peek: .init { _ in \(prefix)Peek(mark: \(prefix)Mark(\"made\")) }", "clip: .init(size: 7)"]
		return [
			probe("nothing set", overrides: [], value: unset, beneathPanel: unsetBeneathPanel, isTypeSet: false),
			probe("types set", overrides: ["ring: .init(\((draw.isReversed ? typeOverrides.reversed() : typeOverrides).joined(separator: ", ")))"], value: unset, beneathPanel: unsetBeneathPanel, isTypeSet: true),
		] + (isTaken ? [] : [probe("value set", overrides: [draw.source == .notes ? "mark: { \(prefix)Mark(\"set\") }" : "mark: \(prefix)Mark(\"set\")"], value: "set", inFirstPanel: draw.firstPanelReadsValue ? "set" : nil, beneathPanel: draw.panelHidesValue ? "nil" : "set", isTypeSet: false)])
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "value in a mock’s loop, seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
