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
/// A draw from the template (`GraphFuzzerTemplateDraw`) of library screens that open one another in a circle and hand on a
/// value that most of them never read. Where a screen’s initializer puts a new lazy value around that of the screen before,
/// each round adds a layer, and freeing the last screen runs one function inside another for every round.
///
/// `Shelf` declares `Draft`. `Screens` declares the screens of the circle, `Screen0` and up, each of which opens the next, and
/// `Reader`, which one of them opens and which reads the draft. `App` declares `Root`, which makes the draft and opens
/// `Screen0`, and in some graphs `Page`, which fills a place of the last screen and opens `Screen0` again. Every type’s name
/// starts with `H<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What the probes read, after two rounds and after 200: whether the reader’s draft is the root’s, and whether the draft is
/// freed as deep in the stack after 200 rounds as after two (`Draft` notes the address of a local of its `deinit`).
///
/// The axes of the shape matrix the draw draws:
/// - How many screens the circle has: drawn, one to three.
/// - Which of them are library types: drawn, and `Screen0` always is.
/// - Who closes the circle: drawn, a screen of the library or a type of the app in the last screen’s place.
/// - Which builder opens a screen: drawn, for all screens at once.
/// - How the reader receives the draft: drawn, required, only if available, or as either lazy wrapper.
/// - How the root holds the draft: drawn, as an instance or as either lazy wrapper, and as the wrapper where the reader
///   receives one, since SafeDI hands a type a wrapper only where its caller declares one.
/// - Whether a screen of the circle reads the draft itself: drawn, in one graph of four, in the reader’s form, since a library
///   type’s tree receives one label in one form.
/// - Whether the reader is a library type: drawn.
/// - Declaration order: drawn, for all types at once.
/// - The integration: drawn, as Bazel or as the SwiftPM plugin runs the tool.
///
/// Cells not drawn, each with its reason:
/// - A draft that nothing makes: no object is freed whose depth could be read.
///   `SafeDIToolLibraryLoopHandsUnreadValueOnTests` opens such a circle 20,000 times on a small stack.
/// - A lazy wrapper that isn’t `Sendable` behind a `SendableInstantiator`: SafeDI refuses to capture one.
/// - An actor among the screens: `GraphFuzzerLibraryActorDraw` draws them.
/// - A mock: `mock()` keeps its places as parameters of its own and has no library initializer to hand a wrapper to.
/// - One module: it writes functions in place of a library type’s initializer wherever a circle closes.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerUnreadValueInCircleDraw {
	/// "HandedOn" in ASCII.
	static let randomSeedMask: UInt64 = 0x48616E6465644F6E

	/// How a type declares the draft.
	enum Form: CaseIterable, Equatable {
		case instance
		case lazy
		case sendableLazy
	}

	/// How the reader receives the draft.
	enum Receive: CaseIterable, Equatable {
		case required
		case onlyIfAvailable
		case lazy
		case sendableLazy
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether each screen of the circle is a library type, in the order in which they open one another.
		let areLibraryTypes: [Bool]
		let isClosedByApp: Bool
		let isBuilderSendable: Bool
		let receive: Receive
		let rootForm: Form
		/// The screen that opens the reader.
		let screenOfReader: Int
		/// The screen that reads the draft itself, or `nil` where none does.
		let screenReadingDraft: Int?
		let isReaderLibraryType: Bool
		let isReversed: Bool
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"H\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let screenCount = random.integer(in: 1...3)
		let areLibraryTypes = (0..<screenCount).map { screen in
			random.percentChance(70) || screen == 0
		}
		let isBuilderSendable = random.percentChance(50)
		let receive = random.element(of: isBuilderSendable ? [.required, .onlyIfAvailable, .sendableLazy] : Receive.allCases)
		let rootForm: Form = switch receive {
		case .required, .onlyIfAvailable:
			random.element(of: isBuilderSendable ? [.instance, .sendableLazy] : Form.allCases)
		case .lazy:
			.lazy
		case .sendableLazy:
			.sendableLazy
		}
		let screenOfReader = random.integer(in: 0...(screenCount - 1))
		let readingScreen = random.integer(in: 0...(screenCount - 1))
		return Draw(
			seed: seed,
			areLibraryTypes: areLibraryTypes,
			isClosedByApp: random.percentChance(50),
			isBuilderSendable: isBuilderSendable,
			receive: receive,
			rootForm: rootForm,
			screenOfReader: screenOfReader,
			screenReadingDraft: random.percentChance(25) ? readingScreen : nil,
			isReaderLibraryType: random.percentChance(50),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "unread value in circle seed \(draw.seed)",
			modules: modules(of: draw),
			integration: draw.integration,
			probePaths: probePaths(of: draw),
		)
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let builder = draw.isBuilderSendable ? "SendableInstantiator" : "Instantiator"
		func declaration(of type: String, arguments: [String] = [], conformance: String = "", _ members: [(attribute: String, label: String, type: String)]) -> String {
			let members = draw.isReversed ? members.reversed() : members
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
			public final class \(prefix)\(type): Instantiable\(conformance), @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func opening(_ label: String, _ type: String) -> (attribute: String, label: String, type: String) {
			(attribute: "@Instantiated", label: label, type: "\(builder)<\(prefix)\(type)>")
		}
		func module(_ name: String, imports: [String], _ content: [String]) -> ModuleFixture {
			ModuleFixture(
				name: name,
				packageName: "shop",
				swiftFileContent: [((imports + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined() + "\n") + content.joined(separator: "\n")],
				dependencies: imports,
			)
		}
		let library = "generateDependencyTree: true"
		let received = switch draw.receive {
		case .required: (attribute: "@Received", label: "draft", type: "\(prefix)Draft")
		case .onlyIfAvailable: (attribute: "@Received(onlyIfAvailable: true)", label: "draft", type: "\(prefix)Draft?")
		case .lazy: (attribute: "@Received", label: "draft", type: "LazilyInstantiated<\(prefix)Draft>")
		case .sendableLazy: (attribute: "@Received", label: "draft", type: "SendableLazilyInstantiated<\(prefix)Draft>")
		}
		let screens = draw.areLibraryTypes.enumerated().map { screen, isLibraryType in
			let isLast = screen == draw.areLibraryTypes.count - 1
			let next = isLast && draw.isClosedByApp
				? (attribute: "@Instantiated(fulfilledByType: \"\(prefix)Page\")", label: "pageBuilder", type: "\(draw.isBuilderSendable ? "Sendable" : "")ErasedInstantiator<(), any \(prefix)Opened>")
				: opening("nextBuilder", "Screen\(isLast ? 0 : screen + 1)")
			return declaration(
				of: "Screen\(screen)",
				arguments: isLibraryType ? [library] : [],
				(screen == draw.screenReadingDraft ? [received] : [])
					+ [next]
					+ (screen == draw.screenOfReader ? [opening("readerBuilder", "Reader")] : []),
			)
		}
		let held = switch draw.rootForm {
		case .instance: "\(prefix)Draft"
		case .lazy: "LazilyInstantiated<\(prefix)Draft>"
		case .sendableLazy: "SendableLazilyInstantiated<\(prefix)Draft>"
		}
		return [
			module("Shelf", imports: [], ["""
			@Instantiable
			public final class \(prefix)Draft: Instantiable, @unchecked Sendable {
			    public init() {}

			    deinit {
			        var local = 0
			        Self.addressWhenFreed = withUnsafeMutablePointer(to: &local) { Int(bitPattern: $0) }
			    }

			    /// The address of a local of the last `deinit`, which says how deep in the stack it ran.
			    nonisolated(unsafe) public static var addressWhenFreed = 0
			}

			public protocol \(prefix)Opened: AnyObject, Sendable {}

			"""]),
			module("Screens", imports: ["Shelf"], [declaration(of: "Reader", arguments: draw.isReaderLibraryType ? [library] : [], [received])] + screens),
			module("App", imports: ["Screens", "Shelf"], (draw.isClosedByApp
					? [declaration(of: "Page", arguments: ["fulfillingAdditionalTypes: [(any \(prefix)Opened).self]"], conformance: ", \(prefix)Opened", [opening("nextBuilder", "Screen0")])]
					: []) + [declaration(of: "Root", arguments: ["isRoot: true"], [
				(attribute: "@Instantiated", label: "draft", type: held),
				opening("screenBuilder", "Screen0"),
			])]),
		]
	}

	/// The probes of `draw`’s graph.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		// From `Screen0` to the screen that opens the reader, and from that one on to `Screen0`.
		let toReader = String(repeating: ".nextBuilder.instantiate()", count: draw.screenOfReader)
		let lastScreen = String(repeating: ".nextBuilder.instantiate()", count: draw.areLibraryTypes.count - 1)
		let nextRound = draw.isClosedByApp
			? "(screen!\(lastScreen).pageBuilder.instantiate() as! \(prefix)Page).nextBuilder.instantiate()"
			: "screen!\(lastScreen).nextBuilder.instantiate()"
		let read = switch draw.receive {
		case .required, .onlyIfAvailable: ".draft"
		case .lazy, .sendableLazy: ".draft.instance"
		}
		let held = switch draw.rootForm {
		case .instance: ".draft"
		case .lazy, .sendableLazy: ".draft.instance"
		}
		/// A closure that opens `rounds` rounds of the circle and then runs `statements`.
		func opened(rounds: Int, then statements: String) -> String {
			"{ var root: \(prefix)Root? = \(prefix)Root(); var screen: \(prefix)Screen0? = root!.screenBuilder.instantiate(); for _ in 0..<\(rounds) { screen = \(nextRound) }; \(statements) }()"
		}
		/// Frees the root and then the last screen. Only the root reads the draft there, so that it is made: a lazy wrapper lets
		/// go of what it was made from once it is read.
		func addressWhenFreed(rounds: Int) -> String {
			opened(rounds: rounds, then: "_ = root!\(held); root = nil; screen = nil; return \(prefix)Draft.addressWhenFreed")
		}
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "the reader’s draft after 200 rounds is the root’s",
				expression: opened(rounds: 200, then: "let isDraftOfRoot = screen!\(toReader).readerBuilder.instantiate()\(read) === root!\(held); root = nil; screen = nil; return String(isDraftOfRoot)"),
				expected: "true",
			),
			GraphFuzzerTemplateDraw.ProbePath(
				name: "the draft is freed as deep in the stack after 200 rounds as after two",
				expression: "String(abs(\(addressWhenFreed(rounds: 200)) - \(addressWhenFreed(rounds: 2))) < 8_192)",
				expected: "true",
			),
		]
	}
}
