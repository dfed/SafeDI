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
import SwiftParser
import SwiftSyntax
import Testing
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The order a type builds its dependencies in where a library call's fill reads one of them: the generated code, the graph
/// drawing and `query graph` give the same one, in both orders of the type's properties.
struct SafeDIToolSeamCallOrderTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	/// `Fill`, which `Root` hands `Screen`, requires `helper`, and `Helper` receives `screen` only if available: `Root` builds
	/// `helper` first, and hands it no screen.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatFillReadsBeforeTheCall_whenCalledTypeIsReadOnlyIfAvailable(reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.screenReadByHelper(helperReceives: []).modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(try Self.constructions(inRootOf: #require(output.modules["App"]?.generatedFiles["App.swift"])) == ["helper = Helper(screen: nil)", "screen: Screen = __safeDI_screen()"])
	}

	/// The graphs release 2.4.6 draws.
	@Test(arguments: drawnApps, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_drawsDependenciesInTheOrderTheCodeBuildsThem_whenFillsReadThem(drawn: DrawnApp, reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: drawn.app.modules(reversed: reversed), integration: .moduleInfo, writesDOTTrees: true, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.dotTree == "graph SafeDI {\n    ranksep=2\n\((reversed ? drawn.reversedEdges : drawn.edges).map { "    \($0)\n" }.joined())}")
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func graph_handsWhatTheCodeHands_whenCalledTypeIsReadOnlyIfAvailable(reversed: Bool) async throws {
		let sources = try await valueSources(in: Self.screenReadByHelper(helperReceives: []), reversed: reversed)
		#expect(sources == [
			"App.Fill.helper": ["App.Root.helper"],
			"App.Helper.screen": ["nil: providerNotYetBuilt"],
		])
	}

	/// Nothing provides the `store` that `Helper` requires, so `generate` fails, and the query still reports the other values.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func graph_reportsEveryOtherValue_whenReceiveBesideLibraryCallIsUnfulfilled(reversed: Bool) async throws {
		let sources = try await valueSources(in: Self.screenReadByHelper(helperReceives: ["@Received let store: Store"]), reversed: reversed)
		#expect(sources == [
			"App.Fill.helper": ["App.Root.helper"],
			"App.Helper.screen": ["nil: providerNotYetBuilt"],
			"App.Helper.store": ["unfulfilled"],
		])
	}

	/// `One` declares its place of `first` before its place of `second`, and the carriers’ levels share the names `one` and
	/// `two`: the carrier of the place declared first has the plain names, whichever protocol’s name sorts first.
	@Test(arguments: [("Alpha", "Zeta"), ("Zeta", "Alpha")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesFunctionsInTheOrderTheLibraryDeclaresItsPlaces_whenEitherPlacesTypeSortsFirst(first: String, second: String) async throws {
		let places = ["@Instantiated let first: any \(first)", "@Instantiated let second: any \(second)"]
		let app = LibraryApp(
			name: "two levels of one name in two carriers",
			protocols: [first, second],
			library: [
				LibraryAppType("One", .plain, places),
				LibraryAppType("Two", .plain, places),
				LibraryAppType("Home", .seam, ["@Instantiated let one: One", "@Instantiated let two: Two"]),
			],
			app: [
				LibraryAppType("LiveFirst", .fulfilling(first)),
				LibraryAppType("LiveSecond", .fulfilling(second)),
				LibraryAppType("Root", .root, ["@Instantiated let home: Home"]),
			],
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(try Self.functions(inRootOf: #require(output.modules["App"]?.generatedFiles["App.swift"])) == [
			"__safeDI_\(first.lowercased())Builder() -> __safeDI_Lib_Home.__safeDI_\(first)Carrier<__safeDI_Lib_Home.__safeDI_\(first)Built>",
			"__safeDI_one() -> __safeDI_Lib_Home.__safeDI_\(first)Carrier_One<__safeDI_Lib_Home.__safeDI_\(first)Built>",
			"__safeDI_two() -> __safeDI_Lib_Home.__safeDI_\(first)Carrier_Two<__safeDI_Lib_Home.__safeDI_\(first)Built>",
			"__safeDI_\(second.lowercased())Builder() -> __safeDI_Lib_Home.__safeDI_\(second)Carrier<__safeDI_Lib_Home.__safeDI_\(second)Built>",
			"__safeDI_one_() -> __safeDI_Lib_Home.__safeDI_\(second)Carrier_One<__safeDI_Lib_Home.__safeDI_\(second)Built>",
			"__safeDI_two_() -> __safeDI_Lib_Home.__safeDI_\(second)Carrier_Two<__safeDI_Lib_Home.__safeDI_\(second)Built>",
			"__safeDI_home() -> Home",
		])
	}

	/// `Home` builds `Alcove`, whose fill opens `Relay`, and `Balcony`, and both `Balcony` and `Relay` hold the place that
	/// `LiveSecond` fills. The function for what `LiveSecond` builds is named after the relay’s place, whichever protocol’s name
	/// sorts first and whichever of the two `Home` declares first.
	@Test(arguments: [("Alpha", "Zeta"), ("Zeta", "Alpha")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesFunctionAfterThePlaceOfTheRelay_whenTwoFilledPlacesOfOneCallLeadToIt(places: (first: String, second: String), reversesHome: Bool) async throws {
		let (first, second) = places
		let functions = try await functions(inRootOf: Self.appWithRelay(first: first, second: second, reversesHome: reversesHome))
		#expect(functions == [
			"__safeDI_gadgetBuilder() -> __safeDI_Lib_Host.SafeDIScope_Gadget.__safeDI_Builder<any Gadget>",
			"__safeDI_home_\(first.lowercased())Builder() -> __safeDI_Lib_Host.SafeDIScope_Gadget.LiveFirst_Scope.__safeDI_Builder<any Gadget>",
			"__safeDI_relayBuilder_\(second.lowercased())Builder() -> __safeDI_Lib_Host.SafeDIScope_Gadget.LiveSecond_Scope.__safeDI_Builder<any Gadget>",
			"__safeDI_host() -> Host",
		])
	}

	/// `Host` builds `Home` itself and through `Cellar`, and the library’s file lists each place on the route through `Cellar`
	/// alone. The functions are named alike whichever protocol’s name sorts first.
	@Test(arguments: [("Alpha", "Zeta"), ("Zeta", "Alpha")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesFunctionsByTheOrderOfDeclaration_whenPlacesAreListedOnRouteThroughAnotherCall(first: String, second: String) async throws {
		let app = Self.appWithCellar(first: first, second: second, cellarDeclarations: ["@Instantiated let home: Home"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(try Self.functions(inRootOf: #require(output.modules["App"]?.generatedFiles["App.swift"])) == [
			"__safeDI_gadgetBuilder() -> __safeDI_Lib_Host.SafeDIScope_Gadget.__safeDI_Builder<any Gadget>",
			"__safeDI_cellar() -> __safeDI_Lib_Host.SafeDIScope_Gadget.Cellar_Scope.__safeDI_Builder<any Gadget>",
			"__safeDI_home_\(first.lowercased())Builder() -> __safeDI_Lib_Host.SafeDIScope_Gadget.LiveFirst_Scope.__safeDI_Builder<any Gadget>",
			"__safeDI_relayBuilder_\(second.lowercased())Builder() -> __safeDI_Lib_Host.SafeDIScope_Gadget.LiveSecond_Scope.__safeDI_Builder<any Gadget>",
			"__safeDI_host() -> Host",
		])
	}

	/// `Cellar` builds the types that fill the places of `Home` itself, so no fill stands on a route the library’s file lists.
	@Test(arguments: [("Alpha", "Zeta"), ("Zeta", "Alpha")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesFunctionsByTheOrderOfDeclaration_whenPlacesAreListedOnRouteWithoutCall(first: String, second: String) async throws {
		let app = Self.appWithCellar(first: first, second: second, cellarDeclarations: ["@Instantiated let second: LiveSecond", "@Instantiated let first: LiveFirst"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(try Self.functions(inRootOf: #require(output.modules["App"]?.generatedFiles["App.swift"])) == [
			"__safeDI_gadgetBuilder() -> __safeDI_Lib_Host.SafeDIScope_Gadget.__safeDI_Builder<any Gadget>",
			"__safeDI_cellar() -> __safeDI_Lib_Host.SafeDIScope_Gadget.Cellar_Scope.__safeDI_Builder<any Gadget>",
			"__safeDI_second() -> __safeDI_Lib_Host.SafeDIScope_Gadget.LiveSecond_Scope.__safeDI_Builder<any Gadget>",
			"__safeDI_first() -> __safeDI_Lib_Host.SafeDIScope_Gadget.LiveFirst_Scope.__safeDI_Builder<any Gadget>",
			"__safeDI_host() -> Host",
		])
	}

	/// `Live` fills both places of `Home`, so the library’s file lists the place that `Live` holds on the route through one of
	/// them alone. The function for what `Live` builds is named after the place that `Home` declares first, whichever protocol’s
	/// name sorts first.
	@Test(arguments: [("Alpha", "Zeta"), ("Zeta", "Alpha")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesFunctionAfterThePlaceDeclaredFirst_whenOneTypeFillsTwoPlacesOfOneCall(places: (first: String, second: String), declaresSecondFirst: Bool) async throws {
		let (first, second) = places
		let calls = ["@Instantiated public let alcove: Alcove", "@Instantiated public let balcony: Balcony"]
		let modules = [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: [
				"import SafeDI\n\npublic protocol \(first) {}\npublic protocol \(second) {}",
				"import SafeDI\n\n\(seamFixtureType(named: "Alcove", declarations: ["@Instantiated public let first: any \(first)"]))",
				"import SafeDI\n\n\(seamFixtureType(named: "Balcony", declarations: ["@Instantiated public let second: any \(second)"]))",
				"import SafeDI\n\n\(seamFixtureType(named: "Home", isSeam: true, declarations: declaresSecondFirst ? calls.reversed() : calls))",
			]),
			ModuleFixture(name: "Session", packageName: "Shop", swiftFileContent: [
				"public protocol Gadget {}",
				"""
				import Core
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [\(first).self, \(second).self])
				public final class Live: Instantiable, \(first), \(second) {
					public init(gadget: any Gadget) {
						self.gadget = gadget
					}

					@Instantiated public let gadget: any Gadget
				}
				""",
				"import Core\nimport SafeDI\n\n\(seamFixtureType(named: "Host", isSeam: true, declarations: ["@Instantiated public let home: Home"]))",
			], dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"import Session\nimport SafeDI\n\n@Instantiable(fulfillingAdditionalTypes: [Gadget.self])\npublic final class LiveGadget: Instantiable, Gadget {\n\tpublic init() {}\n}",
				"import Session\nimport SafeDI\n\n\(seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let host: Host"]))",
			], dependencies: ["Core", "Session"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(try Self.functions(inRootOf: #require(output.modules["App"]?.generatedFiles["App.swift"])) == [
			"__safeDI_gadgetBuilder() -> __safeDI_Session_Host.SafeDIScope_Gadget.__safeDI_Builder<__safeDI_Session_Host.__safeDI_GadgetBuilt>",
			"__safeDI_home_\((declaresSecondFirst ? second : first).lowercased())Builder() -> __safeDI_Session_Host.SafeDIScope_Gadget.Live_Scope.__safeDI_Builder<__safeDI_Session_Host.__safeDI_GadgetBuilt>",
			"__safeDI_host() -> Host",
		])
	}

	// MARK: Apps

	/// `Home` builds `Alcove`, whose fill `LiveFirst` opens `Relay`, and `Balcony`, which `Relay` builds too. `reversesHome` says
	/// whether `Home` declares `Balcony` first.
	private static func appWithRelay(first: String, second: String, reversesHome: Bool) -> LibraryApp {
		let calls = ["@Instantiated let alcove: Alcove", "@Instantiated let balcony: Balcony"]
		return LibraryApp(
			name: "a fill that opens a library holding the other place",
			protocols: [first, second, "Gadget"],
			lowerLibrary: [
				LibraryAppType("Alcove", .seam, ["@Instantiated let first: any \(first)"]),
				LibraryAppType("Balcony", .seam, ["@Instantiated let second: any \(second)"]),
				LibraryAppType("Relay", .seam, ["@Instantiated let balcony: Balcony"]),
				LibraryAppType("Home", .seam, reversesHome ? calls.reversed() : calls),
			],
			library: [
				LibraryAppType("LiveFirst", .fulfilling(first), ["@Instantiated let relayBuilder: Instantiator<Relay>"]),
				LibraryAppType("LiveSecond", .fulfilling(second), ["@Instantiated let gadget: any Gadget"]),
				LibraryAppType("Host", .seam, ["@Instantiated let home: Home"]),
			],
			app: [
				LibraryAppType("LiveGadget", .fulfilling("Gadget")),
				LibraryAppType("Root", .root, ["@Instantiated let host: Host"]),
			],
		)
	}

	/// `Host` builds `Cellar`, which declares `cellarDeclarations`, then `Home`, whose two places `LiveFirst` and `LiveSecond`
	/// fill. Both lead to a place the app fills.
	private static func appWithCellar(first: String, second: String, cellarDeclarations: [String]) -> LibraryApp {
		LibraryApp(
			name: "a call beside a type that leads to the same places",
			protocols: [first, second, "Gadget"],
			lowerLibrary: [
				LibraryAppType("Alcove", .seam, ["@Instantiated let first: any \(first)"]),
				LibraryAppType("Balcony", .seam, ["@Instantiated let second: any \(second)"]),
				LibraryAppType("Relay", .seam, ["@Instantiated let balcony: Balcony"]),
				LibraryAppType("Home", .seam, ["@Instantiated let alcove: Alcove", "@Instantiated let balcony: Balcony"]),
			],
			library: [
				LibraryAppType("LiveFirst", .fulfilling(first), ["@Instantiated let relayBuilder: Instantiator<Relay>"]),
				LibraryAppType("LiveSecond", .fulfilling(second), ["@Instantiated let gadget: any Gadget"]),
				LibraryAppType("Cellar", .plain, cellarDeclarations),
				LibraryAppType("Host", .seam, ["@Instantiated let cellar: Cellar", "@Instantiated let home: Home"]),
			],
			app: [
				LibraryAppType("LiveGadget", .fulfilling("Gadget")),
				LibraryAppType("Root", .root, ["@Instantiated let host: Host"]),
			],
		)
	}

	struct DrawnApp: CustomTestStringConvertible {
		let app: LibraryApp
		let edges: [String]
		var reversedEdges: [String]

		var testDescription: String {
			app.name
		}
	}

	private static let drawnApps: [DrawnApp] = {
		let screenInHelper = [
			"Root -- \"helper: Helper\"",
			"Root -- \"screen: Screen\"",
			"\"screen: Screen\" -- \"place: any Place\"",
		]
		let screenInItsFill = [
			"Root -- \"store: Store\"",
			"Root -- \"screenBuilder: Instantiator<Screen>\"",
			"\"screenBuilder: Instantiator<Screen>\" -- \"place: any Place\"",
			"\"place: any Place\" -- \"screenBuilder: Instantiator<Screen>\"",
		]
		return [
			DrawnApp(app: screenReadByHelper(helperReceives: []), edges: screenInHelper, reversedEdges: screenInHelper),
			DrawnApp(
				app: LibraryApp(name: "a fill opens the library again", protocols: ["Place"], library: [LibraryAppType("Mark"), markedScreen], app: [
					LibraryAppType("Store"),
					LibraryAppType("Fill", .fulfilling("Place"), ["@Received let store: Store", "@Instantiated let screenBuilder: Instantiator<Screen>"]),
					LibraryAppType("Root", .root, ["@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let store: Store"]),
				]),
				edges: screenInItsFill,
				reversedEdges: screenInItsFill,
			),
			DrawnApp(
				app: LibraryApp(name: "the library is opened at two places", protocols: ["Place"], library: [LibraryAppType("Mark"), markedScreen], app: [
					LibraryAppType("Store"),
					LibraryAppType("Other", .plain, ["@Instantiated let screen: Screen", "@Instantiated let store: Store"]),
					LibraryAppType("Fill", .fulfilling("Place"), ["@Received let store: Store", "@Received let mark: Mark"]),
					LibraryAppType("Root", .root, ["@Instantiated let screen: Screen", "@Instantiated let otherBuilder: Instantiator<Other>", "@Instantiated let store: Store"]),
				]),
				edges: [
					"Root -- \"store: Store\"",
					"Root -- \"screen: Screen\"",
					"Root -- \"otherBuilder: Instantiator<Other>\"",
					"\"screen: Screen\" -- \"place: any Place\"",
					"\"otherBuilder: Instantiator<Other>\" -- \"store: Store\"",
					"\"otherBuilder: Instantiator<Other>\" -- \"screen: Screen\"",
					"\"screen: Screen\" -- \"place: any Place\"",
				],
				reversedEdges: [
					"Root -- \"store: Store\"",
					"Root -- \"otherBuilder: Instantiator<Other>\"",
					"Root -- \"screen: Screen\"",
					"\"otherBuilder: Instantiator<Other>\" -- \"store: Store\"",
					"\"otherBuilder: Instantiator<Other>\" -- \"screen: Screen\"",
					"\"screen: Screen\" -- \"place: any Place\"",
					"\"screen: Screen\" -- \"place: any Place\"",
				],
			),
		]
	}()

	private static let markedScreen = LibraryAppType("Screen", .seam, ["@Instantiated let mark: Mark", "@Instantiated let place: any Place"])

	private static func screenReadByHelper(helperReceives: [String]) -> LibraryApp {
		LibraryApp(
			name: "the type a fill reads receives the library’s type only if available",
			protocols: ["Place"],
			library: [LibraryAppType("Screen", .seam, ["@Instantiated let place: any Place"])],
			app: [
				LibraryAppType("Store"),
				LibraryAppType("Helper", .plain, ["@Received(onlyIfAvailable: true) let screen: Screen?"] + helperReceives),
				LibraryAppType("Fill", .fulfilling("Place"), ["@Received let helper: Helper"]),
				LibraryAppType("Root", .root, ["@Instantiated let screen: Screen", "@Instantiated let helper: Helper"]),
			],
		)
	}

	// MARK: Private

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func functions(inRootOf app: LibraryApp) async throws -> [String] {
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		return try Self.functions(inRootOf: #require(output.modules["App"]?.generatedFiles["App.swift"]))
	}

	private var filesToDelete: [URL]

	/// What the generated initializer of `Root` binds in its own body, in order, each without its `let`: the tests that
	/// compare them ask only for that order.
	private static func constructions(inRootOf source: String) -> [String] {
		statements(inRootOf: source).compactMap { $0.item.as(VariableDeclSyntax.self)?.bindings.trimmedDescription }
	}

	/// The functions the generated initializer of `Root` declares, in order, each by its name and signature: the tests that
	/// compare them ask only which function has which name.
	private static func functions(inRootOf source: String) -> [String] {
		statements(inRootOf: source).compactMap { $0.item.as(FunctionDeclSyntax.self) }.map { "\($0.name.text)\($0.signature.trimmedDescription)" }
	}

	private static func statements(inRootOf source: String) -> [CodeBlockItemSyntax] {
		Parser.parse(source: source).statements
			.compactMap { $0.item.as(ExtensionDeclSyntax.self) }
			.filter { $0.extendedType.trimmedDescription == "Root" }
			.flatMap(\.memberBlock.members)
			.compactMap { $0.decl.as(InitializerDeclSyntax.self)?.body }
			.flatMap(\.statements)
	}

	/// What `query graph` reports each received dependency of `app` is handed.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func valueSources(in app: LibraryApp, reversed: Bool) async throws -> [String: [String]] {
		let directory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		filesToDelete.append(directory)
		var arguments = [String]()
		for module in app.modules(reversed: reversed) {
			let moduleDirectory = directory.appendingPathComponent(module.name)
			try FileManager.default.createDirectory(at: moduleDirectory, withIntermediateDirectories: true)
			_ = try createSwiftFixtureFiles(from: module.swiftFileContent, in: moduleDirectory)
			arguments += ["--include", moduleDirectory.path]
		}
		let report = try await QueryGraph.parse(arguments).graph()
		var sources = [String: [String]]()
		for declaration in report.declarations {
			for dependency in declaration.dependencies {
				guard let provenance = dependency.provenance else { continue }
				sources["\(declaration.id).\(dependency.label)"] = provenance.map { source in
					switch source {
					case let .declaration(declaredBy, label):
						"\(declaredBy).\(label)"
					case let .passedNil(reason):
						"nil: \(reason.kind.rawValue)"
					case .unfulfilled:
						"unfulfilled"
					}
				}
			}
		}
		return sources
	}
}
