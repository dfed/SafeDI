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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of an app’s class that has the name of the library’s protocol it conforms
/// to, or of the library’s class it inherits from: `den: Den` is then two types, and one object is both.
///
/// `Plans` declares `Den` and `Screen`, a library type that reads the `den` or opens a `Door` that reads it. `App` declares its own
/// `Den`, `Lamp`, which receives that class, and `Hall`, which holds `Screen` and `Lamp` and makes no `den`. `Root` makes the only
/// one. Every type’s name starts with `T<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What the probe reads: whether the library’s reader and the lamp each hold the root’s `den`.
///
/// The axes of the shape matrix the draw draws:
/// - What the library’s type is, and how the library spells it: drawn, a protocol without `any`, a protocol with it, or a class.
///   Only without `any` is the library’s property written like the app’s.
/// - Declaration order: drawn for `Hall`, whose first reader decides which of the two types its own `den` has, and for `Root`.
/// - Whether `Hall` has a tree of its own: drawn.
/// - How `Hall` holds `Screen` and `Lamp`: drawn, each as an instance, lazily or by a builder.
/// - Who reads the `den` in the library: drawn, `Screen` or a type that it opens.
/// - Whether each reader takes the `den` only if available: drawn.
/// - Whether the library makes a `den` of its own above its reader: drawn. The app’s class isn’t that one, so each reader keeps
///   its own.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - An app’s type of the name that isn’t the library’s: Swift refuses the app, as it refuses SafeDI 2.4.6’s.
/// - One module: it cannot declare two types of one name.
/// - A mock: `Hall` and `Screen` take the `den` as their own parameter there.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerAppClassOfLibraryTypeNameDraw {
	/// "OwnClass" in ASCII.
	static let randomSeedMask: UInt64 = 0x4F776E436C617373

	/// What the library’s type is, and how the library spells it.
	enum LibraryType: CaseIterable, Equatable {
		case protocolWithoutAny
		case protocolWithAny
		case baseClass
	}

	/// How `Hall` holds a type.
	enum Holding: CaseIterable, Equatable {
		case value
		case lazy
		case builder

		/// The property that holds `type`, whose label starts with `label`.
		func member(_ label: String, _ type: String) -> Member {
			switch self {
			case .value: Member(attribute: "@Instantiated", label: label, type: type)
			case .lazy: Member(attribute: "@Instantiated", label: "\(label)Later", type: "LazilyInstantiated<\(type)>")
			case .builder: Member(attribute: "@Instantiated", label: "\(label)Builder", type: "Instantiator<\(type)>")
			}
		}

		/// The step from the holder to the instance.
		func step(to label: String) -> String {
			switch self {
			case .value: label
			case .lazy: "\(label)Later.instance"
			case .builder: "\(label)Builder.instantiate()"
			}
		}
	}

	/// Whether SafeDI knows that the app’s class is the library’s type too, here and where the library hands the value back to the
	/// app (`GraphFuzzerAppClassHandedBackByLibraryDraw`). Where it’s `false`, the seeds of both draws that `isRefused` says stop with
	/// SafeDI’s error, although they’re right.
	static let takesAppClass = false

	struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	/// How each module declares and spells the `den`’s type.
	struct Spelling {
		init(of libraryType: LibraryType, typePrefix: String) {
			self.libraryType = libraryType
			self.typePrefix = typePrefix
		}

		let libraryType: LibraryType
		let typePrefix: String

		/// The library’s type, as a property of the library names it.
		var libraryDen: String {
			switch libraryType {
			case .protocolWithoutAny, .baseClass: "\(typePrefix)Den"
			case .protocolWithAny: "any \(typePrefix)Den"
			}
		}

		var libraryDeclaration: String {
			switch libraryType {
			case .protocolWithoutAny, .protocolWithAny: "public protocol \(typePrefix)Den {}\n"
			case .baseClass: "open class \(typePrefix)Den {\n    public init() {}\n}\n"
			}
		}

		/// The app’s class of that name.
		var appDeclaration: String {
			fulfillingClass(named: "Den", of: "Plans.\(typePrefix)Den")
		}

		/// A class of the library that is its `Den`.
		func libraryClass(named name: String) -> String {
			fulfillingClass(named: name, of: "\(typePrefix)Den")
		}

		func receivedByLibrary(onlyIfAvailable: Bool) -> Member {
			received(libraryDen, optionalType: libraryType == .protocolWithAny ? "(\(libraryDen))?" : "\(libraryDen)?", onlyIfAvailable: onlyIfAvailable)
		}

		func receivedByApp(onlyIfAvailable: Bool) -> Member {
			received("\(typePrefix)Den", optionalType: "\(typePrefix)Den?", onlyIfAvailable: onlyIfAvailable)
		}

		private func received(_ type: String, optionalType: String, onlyIfAvailable: Bool) -> Member {
			onlyIfAvailable
				? Member(attribute: "@Received(onlyIfAvailable: true)", label: "den", type: optionalType)
				: Member(attribute: "@Received", label: "den", type: type)
		}

		private func fulfillingClass(named name: String, of libraryDen: String) -> String {
			let (inheritance, initializer) = switch libraryType {
			case .protocolWithoutAny, .protocolWithAny: ("Instantiable, \(libraryDen)", "public init() {}")
			case .baseClass: ("\(libraryDen), Instantiable", "override public init() {}")
			}
			return "@Instantiable\npublic final class \(typePrefix)\(name): \(inheritance) {\n    \(initializer)\n}\n"
		}
	}

	/// The source of a class that holds `members`.
	static func declaration(of name: String, macro: String = "@Instantiable", conformance: String = "", _ members: [Member]) -> String {
		"""
		\(macro)
		public final class \(name): Instantiable\(conformance) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let libraryType: LibraryType
		let hallDeclaresScreenFirst: Bool
		let rootDeclaresDenFirst: Bool
		let hallHasOwnTree: Bool
		let screenHolding: Holding
		let lampHolding: Holding
		/// Whether a type that `Screen` opens reads the `den`, and not `Screen` itself.
		let isReadBeneathScreen: Bool
		let libraryReadsOnlyIfAvailable: Bool
		let lampReadsOnlyIfAvailable: Bool
		/// Whether `Screen` makes a `den` of the library’s own for the type that it opens.
		let screenMakesDen: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"T\(seed)_"
		}

		/// Whether `Hall`’s tree asks for one `den` that the library’s reader and the lamp both take, and the library writes
		/// its type as the app writes its own.
		var readersShareOneDen: Bool {
			hallHasOwnTree && !screenMakesDen && libraryType != .protocolWithAny
		}

		/// Whether the library’s property is the first that gives `Hall`’s `den` its type: the two properties are one only where
		/// both are optional or neither is, and a required one goes before an optional one.
		var libraryNamesDenFirst: Bool {
			lampReadsOnlyIfAvailable == libraryReadsOnlyIfAvailable ? hallDeclaresScreenFirst : lampReadsOnlyIfAvailable
		}

		/// Whether SafeDI stops the app, although it’s right.
		var isRefused: Bool {
			!takesAppClass && readersShareOneDen && libraryNamesDenFirst
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let isReadBeneathScreen = random.percentChance(50)
		return Draw(
			seed: seed,
			libraryType: random.element(of: LibraryType.allCases),
			hallDeclaresScreenFirst: random.percentChance(50),
			rootDeclaresDenFirst: random.percentChance(50),
			hallHasOwnTree: random.percentChance(70),
			screenHolding: random.element(of: Holding.allCases),
			lampHolding: random.element(of: Holding.allCases),
			isReadBeneathScreen: isReadBeneathScreen,
			libraryReadsOnlyIfAvailable: random.percentChance(30),
			lampReadsOnlyIfAvailable: random.percentChance(30),
			screenMakesDen: random.percentChance(25) && isReadBeneathScreen,
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "app class of library type name seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let spelling = Spelling(of: draw.libraryType, typePrefix: prefix)
		func declaration(of type: String, macro: String = "@Instantiable", _ members: [Member]) -> String {
			Self.declaration(of: "\(prefix)\(type)", macro: macro, members)
		}
		let libraryRead = spelling.receivedByLibrary(onlyIfAvailable: draw.libraryReadsOnlyIfAvailable)
		let libraryTree = "@Instantiable(generateDependencyTree: true)"
		let screenMembers = if draw.isReadBeneathScreen {
			(draw.screenMakesDen ? [Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Pit\")", label: "den", type: spelling.libraryDen)] : []) + [Holding.builder.member("door", "\(prefix)Door")]
		} else {
			[libraryRead]
		}
		let plans = ["import SafeDI\n", spelling.libraryDeclaration]
			+ (draw.screenMakesDen ? [spelling.libraryClass(named: "Pit")] : [])
			+ (draw.isReadBeneathScreen ? [declaration(of: "Door", [libraryRead])] : [])
			+ [declaration(of: "Screen", macro: libraryTree, screenMembers)]
		let hallMembers = [draw.screenHolding.member("screen", "\(prefix)Screen"), draw.lampHolding.member("lamp", "\(prefix)Lamp")]
		let rootMembers = [Member(attribute: "@Instantiated", label: "den", type: "\(prefix)Den"), Member(attribute: "@Instantiated", label: "hall", type: "\(prefix)Hall")]
		let app = [
			"import Plans\nimport SafeDI\n",
			spelling.appDeclaration,
			declaration(of: "Lamp", [spelling.receivedByApp(onlyIfAvailable: draw.lampReadsOnlyIfAvailable)]),
			declaration(of: "Hall", macro: draw.hallHasOwnTree ? libraryTree : "@Instantiable", draw.hallDeclaresScreenFirst ? hallMembers : hallMembers.reversed()),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", draw.rootDeclaresDenFirst ? rootMembers : rootMembers.reversed()),
		]
		return [
			ModuleFixture(name: "Plans", packageName: "shop", swiftFileContentByFilePath: ["Plans.swift": plans.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Plans"]),
		]
	}

	/// The probe of `draw`’s graph.
	static func probePath(of draw: Draw) -> GraphFuzzerTemplateDraw.ProbePath {
		let screen = "root.hall.\(draw.screenHolding.step(to: "screen"))"
		let libraryReader = draw.isReadBeneathScreen ? "\(screen).\(Holding.builder.step(to: "door"))" : screen
		return GraphFuzzerTemplateDraw.ProbePath(
			name: "dens",
			expression: """
			{ () -> String in
			    let root = \(draw.typePrefix)Root()
			    func holdsTheRoots(_ den: Any?) -> String { den.map { $0 as AnyObject === root.den ? "the root’s" : "another" } ?? "none" }
			    return holdsTheRoots(\(libraryReader).den) + ", " + holdsTheRoots(root.hall.\(draw.lampHolding.step(to: "lamp")).den)
			}()
			""",
			expected: "\(draw.screenMakesDen ? "another" : "the root’s"), the root’s",
		)
	}
}
