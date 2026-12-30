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
import Testing
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Apps that leave a library's only-if-available place empty while another type has the name of the place's type: one of the
/// app’s own, or of another module that the app imports. SafeDI may know nothing of that type, so the app’s code doesn't name
/// what an empty place would build. Each app is judged by what it builds, against the same types in one module, which can't
/// hold two types of one name and so calls the other one something else.
struct SafeDIToolLibraryEmptyPlaceTypeNameTests: ~Copyable {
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

	@Test(arguments: Namesake.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceEmpty_whenAppsOwnTypeHasTheNameOfThePlacesProtocol(namesake: Namesake, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithOpenPlace(namesake: namesake, named: $0) },
			reversed: reversed,
		)
	}

	/// A mock’s overrides name the place’s type, so only a protocol that refines the library’s can share its name there.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generateMock_leavesPlaceEmpty_whenAppsOwnProtocolRefinesThePlacesProtocolOfItsName(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ name in
				var app = Self.appWithOpenPlace(namesake: .refiningProtocol, rootArguments: "isRoot: true, generateMock: true", named: name)
				app.openedValues = "Root.mock()"
				return app
			},
			reversed: reversed,
		)
	}

	@Test(arguments: [("(any Badge)?", false), ("(any Badge)?", true), ("Instantiator<Tab>", false), ("SendableInstantiator<Tab>", false), ("LazilyInstantiated<Tab>", false)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceEmpty_whenAnotherModulesTypeHasTheNameOfThePlacesProtocol(place: (held: String, isBesideInstantiable: Bool), reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithOpenPlace(besidePublicTypeNamed: $0, isInstantiable: place.isBesideInstantiable, held: place.held) },
			reversed: reversed,
		)
	}

	@Test(arguments: Namesake.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceEmpty_whenAppsOwnTypeHasTheNameOfPlaceBehindFillsOfTwoOtherLibraries(namesake: Namesake, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithPlaceBehindTwoFills(namesake: namesake, named: $0) },
			reversed: reversed,
		)
	}

	/// The app lists its `Medal` for the other module’s protocol, by that module’s name. The library’s module declares the
	/// protocol of its place itself, or doesn’t depend on that other module, so the list isn’t meant for the place.
	@Test(arguments: OtherProtocol.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceEmpty_whenAppListsTypeForAnotherModulesProtocolOfTheName(other: OtherProtocol, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithTypeListed(for: other, named: $0) },
			reversed: reversed,
		)
	}

	/// A type fulfills a protocol by listing it, whatever its own name.
	@Test(arguments: [("Badge", ""), ("Medal", ""), ("Medal", "(any Badge).self")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOnlyWithListedType_whateverTheTypeIsNamed(type: (name: String, listed: String), reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithConformingType(named: type.name == "Badge" ? $0 : type.name, listing: type.listed) },
			reversed: reversed,
		)
	}

	@Test(arguments: Namesake.allCases.filter { !$0.isInstantiable }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceEmpty_whenPlaceNamesItsProtocolWithoutAny(namesake: Namesake, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithOpenPlace(namesake: namesake, held: "Badge?", named: $0) },
			reversed: reversed,
		)
	}

	/// The app’s `Medal` is meant for the place, but a list and a place meet only where they are written alike. The place stays
	/// spelled then, so that the app stops in place of losing its medal without a word.
	@Test(arguments: [false, true])
	mutating func generate_writesCodeSwiftRefuses_whenAppListsTypeForThePlaceUnderItsModulesNameBesideTypeOfTheName(reversed: Bool) async throws {
		try await expectSwiftRefusesApp(
			Self.appWithTypeListedUnderModulesName,
			message: "cannot convert value of type",
			reversed: reversed,
		)
	}

	/// The library’s module only imports the protocol of its place. Each build system tells SafeDI by other means which modules
	/// that import can lead to, and the app stops with each.
	@Test(arguments: PlacesProtocol.allCases, integrationsInBothOrders)
	mutating func generate_writesCodeSwiftRefuses_whenAppListsTypeForThePlacesProtocolBesideAnotherModulesOfTheName(origin: PlacesProtocol, run: (integration: MultiModuleIntegration, reversed: Bool)) async throws {
		try await expectSwiftRefusesApp(
			Self.appSeeingTwoProtocols(placesProtocol: origin, modulesWithoutSafeDI: run.integration == .moduleInfo ? ["Kit"] : [], listing: "Kit.Badge", otherNamed: "Badge"),
			message: "'Badge' is ambiguous for type lookup in this context",
			reversed: run.reversed,
			integration: run.integration,
		)
	}

	/// Each target lists only the modules it imports, as Bazel targets do, so the app learns what the modules beneath the
	/// library’s import from the library’s module info file alone.
	@Test(arguments: [PlacesProtocol.imported, .reExported])
	mutating func generate_writesCodeSwiftRefuses_whenAppThatListsOnlyItsImportsListsTypeForThePlacesProtocol(origin: PlacesProtocol) async throws {
		var app = Self.appSeeingTwoProtocols(placesProtocol: origin, modulesWithoutSafeDI: ["Kit"], listing: "Kit.Badge", otherNamed: "Badge")
		app.dependsOnlyOnImports = true
		try await expectSwiftRefusesApp(
			app,
			message: "'Badge' is ambiguous for type lookup in this context",
			reversed: false,
		)
	}

	/// The same apps, but the list names the other module’s protocol, which the library’s module can’t mean. No build system
	/// hands SafeDI the files of the two modules that declare the protocols.
	@Test(arguments: PlacesProtocol.allCases, integrationsInBothOrders)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceEmpty_whenAppListsTypeForAnotherModulesProtocolBesideThePlacesImportedOne(origin: PlacesProtocol, run: (integration: MultiModuleIntegration, reversed: Bool)) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appSeeingTwoProtocols(placesProtocol: $0 == "Badge" ? origin : .imported, modulesWithoutSafeDI: ["Kit", "Signs"], listing: $0 == "Badge" ? "Signs.Badge" : $0, otherNamed: $0) },
			reversed: run.reversed,
			integration: run.integration,
		)
	}

	/// The app doesn’t import the module of the place’s protocol at all.
	@Test(arguments: integrationsInBothOrders)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceEmpty_whenAppSeesOnlyTheOtherModulesProtocolOfTheName(run: (integration: MultiModuleIntegration, reversed: Bool)) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appSeeingTwoProtocols(placesProtocol: .imported, modulesWithoutSafeDI: ["Kit", "Signs"], appImportsPlacesProtocol: false, listing: $0 == "Badge" ? "Signs.Badge" : $0, otherNamed: $0) },
			reversed: run.reversed,
			integration: run.integration,
		)
	}

	@Test(arguments: Namesake.allCases.filter(\.isInstantiable), MultiModuleIntegration.allCases)
	mutating func generate_throwsUnfilledPlace_whenOnlyAnAppsTypeOfTheProtocolsNameIsThere(namesake: Namesake, integration: MultiModuleIntegration) async {
		let lineCount = namesake.declaration(named: "Badge").components(separatedBy: "\n").count
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(NormalizedFilePath(fixtures["App"]!.compilerPath(of: "App.swift")).path):\(lineCount + 5):2: error: No @Instantiable type or extension that module `App` can see fulfills `Badge`, which @Instantiated property `badge: any Badge` instantiates in chain: Root -> Page. `Page` generates its dependency tree in module `Social`, which cannot see one either, so the initializer SafeDI generated for it takes `badgeBuilder`, whose member `badge` builds `badge`, and the root `Root` must fill it. The @Instantiable type `Badge` that module `App` can see only shares the protocol’s name. Rename that type, and list the protocol `Badge` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it.
			\(NormalizedFilePath(fixtures["Social"]!.compilerPath(of: "Social.swift")).path):5:2: note: `Page` instantiates `badge: any Badge` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.appWithOpenPlace(namesake: namesake, held: "any Badge", named: "Badge").modules(reversed: false),
				integration: integration,
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	mutating func generate_throwsUnfilledPlace_whenOnlyTypeOfAnotherModuleHasTheProtocolsName() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(NormalizedFilePath(fixtures["App"]!.compilerPath(of: "App.swift")).path):6:2: error: No @Instantiable type or extension that module `App` can see fulfills `Badge`, which @Instantiated property `badge: any Badge` instantiates in chain: Root -> Page. `Page` generates its dependency tree in module `Social`, which cannot see one either, so the initializer SafeDI generated for it takes `badgeBuilder`, whose member `badge` builds `badge`, and the root `Root` must fill it. The @Instantiable type `Badge` that module `App` can see only shares the protocol’s name. Rename that type, and list the protocol `Badge` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it.
			\(NormalizedFilePath(fixtures["Social"]!.compilerPath(of: "Social.swift")).path):10:2: note: `Page` instantiates `badge: any Badge` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.appWithOpenPlace(besidePublicTypeNamed: "Badge", isInstantiable: true, held: "any Badge").modules(reversed: false),
				integration: .moduleInfo,
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// Once the app’s module lists the module of that `Badge`, the place still isn't filled, so the error doesn't say it would be.
	@Test
	mutating func generate_throwsUnfilledPlace_whenOnlyTypeOfModuleTheAppDoesNotListHasTheProtocolsName() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(NormalizedFilePath(fixtures["App"]!.compilerPath(of: "App.swift")).path):5:2: error: No @Instantiable type or extension that module `App` can see fulfills `Badge`, which @Instantiated property `badge: any Badge` instantiates in chain: Root -> Screen -> Tab -> Page. `Page` generates its dependency tree in module `Social`, which cannot see one either, so the initializer SafeDI generated for it takes `badgeBuilder`, whose member `badge` builds `badge`, and the root `Root` must fill it. A module that declares a root lists every module beneath it, and module `App` does not list `Tabs` or `Social`: for each, list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist, or list its `.safedi` file in the file you pass to `--dependent-module-info-file-path` in a custom build. Listing them lets SafeDI follow the chain, but `Badge` still needs a declaration that fulfills it. Decorate `Badge`, or an extension of it, with @Instantiable; list `Badge` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it; or, if such a declaration is in another module, make that module one SafeDI reads for this target: add its target to this target’s `dependencies` in `Package.swift`, declare that module with `safedi_swift_library` (or a `safedi_compile` rule) and list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, or give its target `SafeDI.preCompileScript` and list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Social", packageName: "Shop", swiftFileContentByFilePath: ["Social.swift": """
					public protocol Badge: Sendable {}
					@Instantiable(generateDependencyTree: true)
					public final class Page: Instantiable {
						public init(badge: any Badge) { self.badge = badge }
						@Instantiated public let badge: any Badge
					}
					"""]),
					ModuleFixture(name: "Tabs", packageName: "Shop", swiftFileContentByFilePath: ["Tabs.swift": """
					import Social
					@Instantiable(generateDependencyTree: true)
					public final class Tab: Instantiable {
						public init(page: Page) { self.page = page }
						@Instantiated public let page: Page
					}
					@Instantiable
					public final class Badge: Instantiable {
						public init() {}
					}
					"""], dependencies: ["Social"]),
					ModuleFixture(name: "Screens", packageName: "Shop", swiftFileContentByFilePath: ["Screens.swift": """
					import Tabs
					@Instantiable(generateDependencyTree: true)
					public final class Screen: Instantiable {
						public init(tab: Tab) { self.tab = tab }
						@Instantiated public let tab: Tab
					}
					"""], dependencies: ["Tabs"]),
					ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": """
					import Screens
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
						public init(screen: Screen) { self.screen = screen }
						@Instantiated public let screen: Screen
					}
					"""], dependencies: ["Screens"]),
				],
				integration: .moduleInfo,
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// The protocol of the place comes from a system module, whose files no build system hands SafeDI.
	@Test(arguments: integrationsInBothOrders)
	mutating func generate_writesCodeSwiftRefuses_whenAppListsTypeForTheSystemProtocolOfThePlaceBesideAnotherModulesOfTheName(run: (integration: MultiModuleIntegration, reversed: Bool)) async throws {
		try await expectSwiftRefusesApp(
			Self.appSeeingSystemProtocol(isPlaces: true, isListed: true, otherNamed: "NSLocking"),
			message: "'NSLocking' is ambiguous for type lookup in this context",
			reversed: run.reversed,
			integration: run.integration,
		)
	}

	/// The library’s module gets the system module’s protocol from another module’s file that holds nothing but the import, so
	/// only a run that reads that file can tell.
	@Test(arguments: [false, true])
	mutating func generate_writesCodeSwiftRefuses_whenPlacesSystemProtocolIsReExportedByFileWithoutSafeDIWithTheSwiftPackagePlugin(reversed: Bool) async throws {
		try await expectSwiftRefusesApp(
			Self.appSeeingSystemProtocol(isPlaces: true, isPlacesReExported: true, isListed: true, otherNamed: "NSLocking"),
			message: "'NSLocking' is ambiguous for type lookup in this context",
			reversed: reversed,
			integration: .swiftPackagePlugin,
		)
	}

	/// One of the place and the app’s list means the system module’s protocol, and the other one `Signs`’ of the same name.
	@Test(arguments: [true, false], integrationsInBothOrders)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceEmpty_whenOnlyOneOfPlaceAndListMeansTheSystemProtocolOfTheName(isPlaces: Bool, run: (integration: MultiModuleIntegration, reversed: Bool)) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appSeeingSystemProtocol(isPlaces: isPlaces, isListed: !isPlaces, otherNamed: $0 == "Badge" ? "NSLocking" : $0) },
			reversed: run.reversed,
			integration: run.integration,
		)
	}

	/// No build system hands SafeDI the files of `Signs`, whose protocol the app lists its type for.
	@Test(arguments: integrationsInBothOrders)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceEmpty_whenPlaceMeansTheSystemProtocolAndListThatOfModuleWithoutFilesToRead(run: (integration: MultiModuleIntegration, reversed: Bool)) async throws {
		try await expectSameValuesAsOneModule(
			{
				var app = Self.appSeeingSystemProtocol(isPlaces: true, isListed: false, otherNamed: $0 == "Badge" ? "NSLocking" : $0)
				app.moduleNamesNotRunningSafeDI = ["Signs"]
				return app
			},
			reversed: run.reversed,
			integration: run.integration,
		)
	}

	/// The SwiftPM plugin hands SafeDI the files of every module beneath, so it knows which protocol the place means.
	@Test(arguments: OtherProtocol.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceEmpty_whenAppListsTypeForAnotherModulesProtocolOfTheNameWithTheSwiftPackagePlugin(other: OtherProtocol) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithTypeListed(for: other, named: $0) },
			reversed: false,
			integration: .swiftPackagePlugin,
		)
	}

	// MARK: Private

	private static let integrationsInBothOrders = MultiModuleIntegration.allCases.flatMap { integration in
		[false, true].map { (integration: integration, reversed: $0) }
	}

	private var filesToDelete: [URL]

	/// Judges the app whose other type is called `Badge` too against one module in which it is called something else.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ app: (_ namesake: String) -> LibraryOwnTreeApp, reversed: Bool, integration: MultiModuleIntegration = .moduleInfo) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let splitApp = app("Badge")
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: splitApp.name, modules: splitApp.modules(reversed: reversed), oneModule: app("Other").oneModule(reversed: reversed), probe: splitApp.probe, integration: integration, filesToDelete: &files)
	}

	private mutating func expectSwiftRefusesApp(_ app: LibraryOwnTreeApp, message: String, reversed: Bool, integration: MultiModuleIntegration = .moduleInfo) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: app.modules(reversed: reversed),
			integration: integration,
			compileVerification: .returningOutcomeOnly,
			filesToDelete: &filesToDelete,
		)

		guard compileVerificationIsEnabled else { return }
		let failure = try #require(output.compilation?.failure)
		#expect(failure.moduleName == "App")
		#expect(failure.standardError.contains(message), "Unexpected compiler output \(failure.standardError)")
	}

	private static func app(_ name: String, _ text: String) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// What the app’s own type of the name is.
	enum Namesake: CaseIterable {
		case `class`
		case structure
		case enumeration
		case `protocol`
		/// Refines the library’s protocol.
		case refiningProtocol
		case alias
		case nestedInRoot
		case instantiable
		case instantiableStructure
		case instantiableActor
		case instantiableByExtension
		/// Conforms to the library’s protocol, but doesn't list it.
		case conformingInstantiable

		var isInstantiable: Bool {
			switch self {
			case .class, .structure, .enumeration, .protocol, .refiningProtocol, .alias, .nestedInRoot: false
			case .instantiable, .instantiableStructure, .instantiableActor, .instantiableByExtension, .conformingInstantiable: true
			}
		}

		/// The declaration at file scope. SafeDI records no plain type that no `@Instantiable` declaration mentions.
		func declaration(named name: String) -> String {
			switch self {
			case .class: "final class \(name) {}"
			case .structure: "struct \(name) {}"
			case .enumeration: "enum \(name) {}"
			case .protocol: "protocol \(name) {}"
			case .refiningProtocol: "protocol \(name): \(name == "Badge" ? "Social.Badge" : "Badge") {}"
			case .alias: "typealias \(name) = Int"
			case .nestedInRoot: ""
			case .instantiable: "@Instantiable\nfinal class \(name): Instantiable {\n\tinit() {}\n}"
			case .instantiableStructure: "@Instantiable\nstruct \(name): Instantiable {\n\tinit() {}\n}"
			case .instantiableActor: "@Instantiable\nactor \(name): Instantiable {\n\tinit() {}\n}"
			case .instantiableByExtension: "final class \(name) {}\n@Instantiable\nextension \(name): Instantiable {\n\tstatic func instantiate() -> \(name) {\n\t\t\(name)()\n\t}\n}"
			case .conformingInstantiable: "@Instantiable\nfinal class \(name): Instantiable, \(name == "Badge" ? "Social.Badge" : "Badge") {\n\tinit() {}\n}"
			}
		}
	}

	/// What the app sees beside the protocol of the library’s place, under its name.
	enum OtherProtocol: CaseIterable {
		case unrelated
		case refining
		/// A type of the app’s own has the name too.
		case besideAppsOwnType
		/// The library’s module only imports the protocol of its place, from a module that declares no `@Instantiable` type.
		case besideProtocolOfModuleBeneath
	}

	/// How the library’s module sees the protocol of its place, which the module `Kit` declares.
	enum PlacesProtocol: CaseIterable {
		case imported
		/// By an import of the protocol alone.
		case importedByItself
		/// Another module that the library’s depends on re-exports `Kit`.
		case reExported
		/// Through two modules, each of which re-exports what it imports.
		case reExportedTwice

		/// The modules between `Kit` and the library’s, each with the import of the module beneath it.
		var modulesBetween: [(name: String, importOfModuleBeneath: String)] {
			switch self {
			case .imported, .importedByItself: []
			case .reExported: [("Core", "@_exported import Kit")]
			case .reExportedTwice: [("Core", "@_exported import Kit"), ("Shared", "@_exported import Core")]
			}
		}

		var librarysImport: String {
			switch self {
			case .imported: "import Kit"
			case .importedByItself: "import protocol Kit.Badge"
			case .reExported: "import Core"
			case .reExportedTwice: "import Shared"
			}
		}
	}

	/// The app sees the protocol of the library’s place and `Signs`’ of the name `otherName`, and lists its `Medal` for one of
	/// the two. The modules without SafeDI are those that no module info tells of.
	private static func appSeeingTwoProtocols(placesProtocol: PlacesProtocol, modulesWithoutSafeDI: Set<String>, appImportsPlacesProtocol: Bool = true, listing listed: String, otherNamed otherName: String) -> LibraryOwnTreeApp {
		var app = app("two-protocols", """
		// module: Kit package: Shop
		public protocol Badge: Sendable {}
		\(placesProtocol.modulesBetween.map { """
		// module: \($0.name) package: Shop
		\($0.importOfModuleBeneath)
		@Instantiable
		public final class \($0.name)Tag: Instantiable {
			public init() {}
		}
		""" }.joined(separator: "\n"))
		// module: Social package: Shop
		\(placesProtocol.librarysImport)
		@Instantiable(generateDependencyTree: true)
		public final class Page: Instantiable {
			public init(badge: (any Badge)?) { self.badge = badge }
			@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
		}
		// module: Signs package: Shop
		public protocol \(otherName): Sendable {}
		// module: App package: Shop
		\(appImportsPlacesProtocol ? "import Kit" : "")
		import Signs
		import Social
		@Instantiable(fulfillingAdditionalTypes: [(any \(listed)).self])
		public final class Medal: Instantiable, \(listed) {
			public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(page: Page, medal: Medal) { self.page = page; self.medal = medal }
			@Instantiated public let page: Page
			@Instantiated public let medal: Medal
		}
		""")
		app.moduleNamesNotRunningSafeDI = modulesWithoutSafeDI
		return app
	}

	/// The app sees `Foundation`’s protocol `NSLocking` and `Signs`’ of the name `otherName`. `isPlaces` says whether the
	/// library’s place means `Foundation`’s, `isPlacesReExported` whether the library’s module gets it from the module `Core`
	/// alone, and `isListed` whether the app lists its `Medal` for that one.
	private static func appSeeingSystemProtocol(isPlaces: Bool, isPlacesReExported: Bool = false, isListed: Bool, otherNamed otherName: String) -> LibraryOwnTreeApp {
		let placesProtocol = isPlaces ? "NSLocking" : otherName
		let listedProtocol = isListed ? "Foundation.NSLocking" : otherName == "NSLocking" ? "Signs.NSLocking" : otherName
		// Each module depends on those before it, and the library’s module on `Signs` only where the place’s protocol is there.
		let signs = "// module: Signs package: Shop\npublic protocol \(otherName) {}"
		return app("system-protocol", """
		\(isPlaces ? "" : signs)
		\(isPlacesReExported ? "// module: Core package: Shop\n@_exported import Foundation" : "")
		// module: Social package: Shop
		import \(isPlacesReExported ? "Core" : isPlaces ? "Foundation" : "Signs")
		@Instantiable(generateDependencyTree: true)
		public final class Page: Instantiable {
			public init(place: (any \(placesProtocol))?) { self.place = place }
			@Instantiated(onlyIfAvailable: true) public let place: (any \(placesProtocol))?
		}
		\(isPlaces ? signs : "")
		// module: App package: Shop
		import Foundation
		import Signs
		import Social
		@Instantiable(fulfillingAdditionalTypes: [(any \(listedProtocol)).self])
		public final class Medal: Instantiable, \(listedProtocol) {
			public init() {}
			public func lock() {}
			public func unlock() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(page: Page, medal: Medal) { self.page = page; self.medal = medal }
			@Instantiated public let page: Page
			@Instantiated public let medal: Medal
		}
		""")
	}

	private static func appWithTypeListed(for other: OtherProtocol, named name: String) -> LibraryOwnTreeApp {
		let nameInApp = name == "Badge" ? "Signs.Badge" : name
		return app("type-listed-for-another-protocol", """
		\(other == .besideProtocolOfModuleBeneath ? "// module: Kit package: Shop\npublic protocol Badge: Sendable {}" : "")
		// module: Social package: Shop
		\(other == .besideProtocolOfModuleBeneath ? "import Kit" : "public protocol Badge: Sendable {}")
		@Instantiable(generateDependencyTree: true)
		public final class Page: Instantiable {
			public init(badge: (any Badge)?) { self.badge = badge }
			@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
		}
		// module: Signs package: Shop
		\(other == .refining ? "import Social" : "")
		public protocol \(name): \(other == .refining ? (name == "Badge" ? "Social.Badge" : "Badge") : "Sendable") {}
		@Instantiable
		public final class Sign: Instantiable {
			public init() {}
		}
		// module: App package: Shop
		import Signs
		import Social
		\(other == .besideAppsOwnType ? "struct \(name == "Badge" ? "Badge" : "Own") {}" : "")
		@Instantiable(fulfillingAdditionalTypes: [(any \(nameInApp)).self])
		public final class Medal: Instantiable, \(nameInApp) {
			public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(page: Page, medal: Medal, sign: Sign) { self.page = page; self.medal = medal; self.sign = sign }
			@Instantiated public let page: Page
			@Instantiated public let medal: Medal
			@Instantiated public let sign: Sign
		}
		""")
	}

	private static func appWithOpenPlace(namesake: Namesake, held: String = "(any Badge)?", rootArguments: String = "isRoot: true", named name: String) -> LibraryOwnTreeApp {
		let condition = held.hasSuffix("?") ? "(onlyIfAvailable: true)" : ""
		return app("open-place", """
		// module: Social package: Shop
		public protocol Badge: Sendable {}
		@Instantiable(generateDependencyTree: true)
		public final class Page: Instantiable {
			public init(badge: \(held)) { self.badge = badge }
			@Instantiated\(condition) public let badge: \(held)
		}
		// module: App package: Shop
		import Social
		\(namesake.declaration(named: name))
		@Instantiable(\(rootArguments))
		public final class Root: Instantiable {
			public init(page: Page) { self.page = page }
			@Instantiated public let page: Page
			\(namesake == .nestedInRoot ? "struct \(name) {}" : "")
		}
		""")
	}

	private static func appWithConformingType(named name: String, listing listed: String) -> LibraryOwnTreeApp {
		app("conforming-type", """
		// module: Social package: Shop
		public protocol Badge: Sendable {}
		@Instantiable
		public final class Tag: Instantiable {
			public init() {}
		}
		@Instantiable(generateDependencyTree: true)
		public final class Page: Instantiable {
			public init(badge: (any Badge)?, tag: Tag) { self.badge = badge; self.tag = tag }
			@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
			@Instantiated public let tag: Tag
		}
		// module: App package: Shop
		import Social
		@Instantiable\(listed.isEmpty ? "" : "(fulfillingAdditionalTypes: [\(listed)])")
		public final class \(name): Instantiable, \(name == "Badge" ? "Social.Badge" : "Badge") {
			public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(page: Page) { self.page = page }
			@Instantiated public let page: Page
		}
		""")
	}

	private static func appWithOpenPlace(besidePublicTypeNamed name: String, isInstantiable: Bool, held: String) -> LibraryOwnTreeApp {
		let property = held.contains("Tab") ? "@Instantiated public let tab: \(held)" : "@Instantiated\(held.hasSuffix("?") ? "(onlyIfAvailable: true)" : "") public let badge: \(held)"
		let label = held.contains("Tab") ? "tab" : "badge"
		return app("open-place-beside-public-type", """
		// module: Social package: Shop
		public protocol Badge: Sendable {}
		@Instantiable
		public final class Tab: Instantiable, Sendable {
			public init(badge: (any Badge)?) { self.badge = badge }
			@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
		}
		@Instantiable(generateDependencyTree: true)
		public final class Page: Instantiable {
			public init(\(label): \(held)) { self.\(label) = \(label) }
			\(property)
		}
		// module: Signs package: Shop
		\(isInstantiable ? "@Instantiable" : "")
		public final class \(name)\(isInstantiable ? ": Instantiable" : "") {
			public init() {}
		}
		@Instantiable
		public final class Sign: Instantiable {
			public init() {}
		}
		// module: App package: Shop
		import Signs
		import Social
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(page: Page, sign: Sign) { self.page = page; self.sign = sign }
			@Instantiated public let page: Page
			@Instantiated public let sign: Sign
		}
		""")
	}

	private static func appWithPlaceBehindTwoFills(namesake: Namesake, named name: String) -> LibraryOwnTreeApp {
		app("place-behind-two-fills", """
		// module: Lists package: Shop
		public protocol Item {}
		@Instantiable(generateDependencyTree: true)
		public final class List: Instantiable {
			public init(item: any Item) { self.item = item }
			@Instantiated public let item: any Item
		}
		// module: Rows package: Shop
		import Lists
		public protocol Label {}
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Item).self])
		public final class Row: Instantiable, Item {
			public init(label: any Label) { self.label = label }
			@Instantiated public let label: any Label
		}
		// module: Social package: Shop
		import Lists
		import Rows
		public protocol Badge {}
		@Instantiable(fulfillingAdditionalTypes: [(any Label).self])
		public final class Tab: Instantiable, Label {
			public init(badge: (any Badge)?) { self.badge = badge }
			@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
		}
		@Instantiable(generateDependencyTree: true)
		public final class Page: Instantiable {
			public init(list: List) { self.list = list }
			@Instantiated public let list: List
		}
		// module: App package: Shop
		import Lists
		import Rows
		import Social
		\(namesake.declaration(named: name))
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(page: Page) { self.page = page }
			@Instantiated public let page: Page
			\(namesake == .nestedInRoot ? "struct \(name) {}" : "")
		}
		""")
	}

	private static let appWithTypeListedUnderModulesName = app("type-listed-under-modules-name", """
	// module: Social package: Shop
	public protocol Badge {}
	@Instantiable(generateDependencyTree: true)
	public final class Page: Instantiable {
		public init(badge: (any Badge)?) { self.badge = badge }
		@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
	}
	// module: App package: Shop
	import Social
	protocol Badge {}
	@Instantiable(fulfillingAdditionalTypes: [(any Social.Badge).self])
	public final class Medal: Instantiable, Social.Badge {
		public init() {}
	}
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(page: Page) { self.page = page }
		@Instantiated public let page: Page
	}
	""")
}
