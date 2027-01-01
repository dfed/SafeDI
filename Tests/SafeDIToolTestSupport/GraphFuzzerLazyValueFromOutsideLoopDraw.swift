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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a loop of builders that reads a lazy value which the loop’s code doesn’t
/// create: the app’s own, which the app forwards, or one that a library hands to what the app puts in its place. SafeDI can’t
/// guard such a value for threads that read it at once, so where a `Sendable` builder of the loop would take it along, SafeDI has
/// to report an error. It once took the value for one of its own, and the Swift 5 language mode only warned.
///
/// Where the app hands the value in (`Way.forwarded`), `Root` opens `Front`, which has a `leaf` and opens `Page`; `Page`, or a
/// `Reader` that it holds, receives the `leaf` and opens `Detail`, which opens the next `Page`. Where a library does
/// (`Way.place`), `Houses`’ seam `House` holds or opens `Hall`, which makes a `leaf` and has the place `window`; the app’s `Pane`
/// fills it and opens the next `House`, which receives the `leaf` only if available. Every type’s name starts with `S<seed>_`, so
/// that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: for two openings of the loop, whether the reader of each of three rounds has the leaf that the value’s
/// owner has, and how many leaves there are. What SafeDI refuses has no probe; the test reads its error (`isRefused`).
///
/// The axes of the shape matrix the draw draws:
/// - Who hands the value to the loop: drawn (`Way`).
/// - What the value is: a plain wrapper, or what the error says to declare instead (`Value`), drawn. Each of those has to build.
/// - Which of the loop’s two builders is `Sendable`, both or neither: drawn. With neither, the plain wrapper builds too.
/// - Whether the page or a type beneath it receives the leaf, and whether only if available, under another label or as its wrapper:
///   drawn.
/// - Whether a type stands between the two builders: drawn.
/// - How `House` holds `Hall`: drawn (`Hold`).
/// - Whether a library declares every type but `Root` where the app hands the value in: drawn.
/// - Declaration order of every type’s properties: drawn.
/// - Integrations: both are drawn.
/// - Two parents: always, as the loop is opened from outside and from itself.
///
/// Cells not drawn, each with its reason:
/// - A value that SafeDI creates above the loop: `GraphFuzzerLazyValueReadBesideSendableLoopDraw` draws it.
/// - A `Leaf` that isn’t `Sendable`: with a `Sendable` builder SafeDI refuses it in every form.
/// - A mock: `SafeDIToolSharedLazyValueTests` checks the same error in a mock.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerLazyValueFromOutsideLoopDraw {
	/// "LazyOuts" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C617A794F757473

	/// Who hands the value to the loop.
	enum Way: CaseIterable {
		case forwarded
		case place
	}

	/// What the value is.
	enum Value: CaseIterable {
		/// A `LazilyInstantiated` that no code of the loop creates.
		case plainWrapper
		/// The same as a `SendableLazilyInstantiated`.
		case sendableWrapper
		/// The `Leaf` itself.
		case instance
		/// A `LazilyInstantiated` that `Front` creates. Only where the app hands the value in, in place of its own.
		case ownWrapper
	}

	/// How the reader receives the leaf.
	enum Receipt: CaseIterable {
		case instance
		case instanceIfAvailable
		case instanceUnderAnotherLabel
		case wrapper
	}

	/// How a type holds another that it builds.
	enum Hold: CaseIterable {
		case value
		case lazy
		case instantiator
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let way: Way
		let value: Value
		let receipt: Receipt
		let hasReader: Bool
		/// Whether the builder that leaves the reader’s type, `Page` or `Pane`, is `Sendable`.
		let isFirstBuilderSendable: Bool
		/// Whether the builder that leads back is `Sendable`.
		let isSecondBuilderSendable: Bool
		let hasStep: Bool
		let hall: Hold
		let isInLibrary: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether SafeDI has to refuse the graph: a `Sendable` builder would take along a wrapper that isn’t `Sendable`.
		var isRefused: Bool {
			value == .plainWrapper && (isFirstBuilderSendable || isSecondBuilderSendable)
		}

		/// The type of the property that holds the value.
		var valueType: String {
			switch value {
			case .plainWrapper, .ownWrapper: "LazilyInstantiated<\(typePrefix)Leaf>"
			case .sendableWrapper: "SendableLazilyInstantiated<\(typePrefix)Leaf>"
			case .instance: "\(typePrefix)Leaf"
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let way: Way = random.percentChance(65) ? .forwarded : .place
		let value: Value = random.percentChance(50) ? .plainWrapper : random.element(of: way == .forwarded ? [.sendableWrapper, .instance, .ownWrapper] : [.sendableWrapper, .instance])
		let sendableBuilders = random.element(of: [(true, false), (true, false), (false, true), (true, true), (false, false)])
		let receipt: Receipt = random.element(of: Receipt.allCases)
		return Draw(
			seed: seed,
			way: way,
			value: value,
			// The reader of a place’s loop stands in the library, where nothing outside the loop provides the leaf.
			receipt: way == .place ? .instanceIfAvailable : value == .instance && receipt == .wrapper || value == .ownWrapper && receipt == .wrapper ? .instance : receipt,
			hasReader: random.percentChance(40),
			isFirstBuilderSendable: sendableBuilders.0,
			isSecondBuilderSendable: sendableBuilders.1,
			hasStep: random.percentChance(40),
			hall: random.element(of: Hold.allCases),
			isInLibrary: random.percentChance(50),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "lazy value from outside loop seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: draw.isRefused ? [] : probePaths(of: draw))
	}

	/// The modules of `draw`: `Houses`, which holds the loop’s types or none, and `App` above it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let (library, app) = switch draw.way {
		case .forwarded: typesWhereTheAppForwards(draw)
		case .place: typesWhereALibraryHands(draw)
		}
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return [module("Houses", library, dependencies: []), module("App", app, dependencies: ["Houses"])]
	}

	/// The probe of `draw`’s graph.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let back = draw.hasStep ? "step." : ""
		let owned = switch draw.value {
		case .plainWrapper, .sendableWrapper, .ownWrapper: ".instance"
		case .instance: ""
		}
		let statements: [String]
		let expected: String
		switch draw.way {
		case .forwarded:
			let argument: String? = switch draw.value {
			case .plainWrapper, .sendableWrapper: "\(draw.valueType) { \(prefix)Leaf() }"
			case .instance: "\(prefix)Leaf()"
			case .ownWrapper: nil
			}
			let read = "page\(draw.hasReader ? ".reader" : "").\(draw.receipt == .instanceUnderAnotherLabel ? "twig" : "leaf")\(draw.receipt == .wrapper ? ".instance" : "")"
			statements = [
				"let root = \(prefix)Root()",
				"var leaves = [\(prefix)Leaf]()",
				"var same = [Bool]()",
				"for _ in 0..<2 { let front = root.frontBuilder.instantiate(\(argument ?? "")); let leaf = front.leaf\(owned); leaves.append(leaf); var page = front.pageBuilder.instantiate(); for _ in 0..<3 { same.append(\(read) === leaf); page = page.detailBuilder.instantiate().\(back)pageBuilder.instantiate() } }",
			]
			expected = "6 the same, 2 leaves"
		case .place:
			let hall = switch draw.hall {
			case .value: "hall"
			case .lazy: "hall.instance"
			case .instantiator: "hall.instantiate()"
			}
			statements = [
				"let root = \(prefix)Root()",
				"var leaves = [\(prefix)Leaf]()",
				"var same = [Bool]()",
				"for _ in 0..<2 { var house = root.houseBuilder.instantiate(); same.append(house\(draw.hasReader ? ".reader" : "").leaf == nil); for _ in 0..<2 { let hall = house.\(hall); let leaf = hall.leaf\(owned); leaves.append(leaf); house = (hall.window as! \(prefix)Pane).detailBuilder.instantiate().\(back)houseBuilder.instantiate(); same.append(house\(draw.hasReader ? ".reader" : "").leaf === leaf) } }",
			]
			expected = "6 the same, 4 leaves"
		}
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "leaves",
				expression: "{ () -> String in \((statements + ["return \"\\(same.count { $0 }) the same, \\(Set(leaves.map(ObjectIdentifier.init)).count) leaves\""]).joined(separator: "; ")) }()",
				expected: expected,
			),
		]
	}

	/// The types of a graph whose `Front` is handed the leaf by the app, those of the library first.
	private static func typesWhereTheAppForwards(_ draw: Draw) -> (library: [String], app: [String]) {
		let prefix = draw.typePrefix
		let leaf = Member(attribute: draw.value == .ownWrapper ? "@Instantiated" : "@Forwarded", label: "leaf", type: draw.valueType)
		let received = switch draw.receipt {
		case .instance: Member(attribute: "@Received", label: "leaf", type: "\(prefix)Leaf")
		case .instanceIfAvailable: Member(attribute: "@Received(onlyIfAvailable: true)", label: "leaf", type: "\(prefix)Leaf?")
		case .instanceUnderAnotherLabel: Member(attribute: "@Received(fulfilledByDependencyNamed: \"leaf\", ofType: \(prefix)Leaf.self)", label: "twig", type: "\(prefix)Leaf")
		case .wrapper: Member(attribute: "@Received", label: "leaf", type: draw.valueType)
		}
		let types = [
			type("Leaf", in: draw),
			type("Front", in: draw, [leaf, builder("page", "Page", isSendable: false, in: draw)]),
			type("Page", in: draw, [draw.hasReader ? held("reader", "Reader", in: draw) : received, builder("detail", "Detail", isSendable: draw.isFirstBuilderSendable, in: draw)]),
		]
			+ (draw.hasReader ? [type("Reader", in: draw, [received])] : [])
			+ typesBetween(draw, leadingBackTo: builder("page", "Page", isSendable: draw.isSecondBuilderSendable, in: draw))
		let root = type("Root", in: draw, attribute: "@Instantiable(isRoot: true)", [builder("front", "Front", isSendable: false, in: draw)])
		return draw.isInLibrary ? (types, [root]) : ([], types + [root])
	}

	/// The types of a graph whose library hands the leaf to what fills its place, those of the library first.
	private static func typesWhereALibraryHands(_ draw: Draw) -> (library: [String], app: [String]) {
		let prefix = draw.typePrefix
		let received = Member(attribute: "@Received(onlyIfAvailable: true)", label: "leaf", type: "\(prefix)Leaf?")
		let hallType = switch draw.hall {
		case .value: "\(prefix)Hall"
		case .lazy: "LazilyInstantiated<\(prefix)Hall>"
		case .instantiator: "Instantiator<\(prefix)Hall>"
		}
		return (
			library: [
				"public protocol \(prefix)Window: AnyObject, Sendable {}\n",
				type("Leaf", in: draw),
				type("Hall", in: draw, [Member(attribute: "@Instantiated", label: "leaf", type: draw.valueType), Member(attribute: "@Instantiated", label: "window", type: "any \(prefix)Window")]),
				type("House", in: draw, attribute: "@Instantiable(generateDependencyTree: true)", [draw.hasReader ? held("reader", "Reader", in: draw) : received, Member(attribute: "@Instantiated", label: "hall", type: hallType)]),
			] + (draw.hasReader ? [type("Reader", in: draw, [received])] : []),
			app: [
				type("Pane", in: draw, attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Window).self])", fulfilling: "Window", [builder("detail", "Detail", isSendable: draw.isFirstBuilderSendable, in: draw)]),
				type("Root", in: draw, attribute: "@Instantiable(isRoot: true)", [builder("house", "House", isSendable: false, in: draw)]),
			] + typesBetween(draw, leadingBackTo: builder("house", "House", isSendable: draw.isSecondBuilderSendable, in: draw)),
		)
	}

	/// `Detail`, and the `Step` that it may hold, of which one leads back.
	private static func typesBetween(_ draw: Draw, leadingBackTo back: Member) -> [String] {
		draw.hasStep
			? [type("Detail", in: draw, [held("step", "Step", in: draw)]), type("Step", in: draw, [back])]
			: [type("Detail", in: draw, [back])]
	}

	private static func held(_ label: String, _ type: String, in draw: Draw) -> Member {
		Member(attribute: "@Instantiated", label: label, type: "\(draw.typePrefix)\(type)")
	}

	private static func builder(_ label: String, _ type: String, isSendable: Bool, in draw: Draw) -> Member {
		Member(attribute: "@Instantiated", label: "\(label)Builder", type: "\(isSendable ? "Sendable" : "")Instantiator<\(draw.typePrefix)\(type)>")
	}

	private static func type(_ name: String, in draw: Draw, attribute: String = "@Instantiable", fulfilling place: String? = nil, _ members: [Member] = []) -> String {
		let prefix = draw.typePrefix
		let members = draw.isReversed ? members.reversed() : members
		return """
		\(attribute)
		public final class \(prefix)\(name): Instantiable\(place.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
