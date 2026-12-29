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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Apps in which a type of the app, or of a library beside it, has the name of a type with `generateDependencyTree: true`. The
/// app's code names that type where it hands the type's builders on, by the alias that the type's module declares. Each app is
/// judged by what it builds, against the same types in one module, which can't hold two types of one name and so calls the
/// other one something else.
struct SafeDIToolLibraryTypeAliasTests: ~Copyable {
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

	/// The other type stands in a file that no `@Instantiable` declaration mentions, so SafeDI knows nothing of it. The libraries’
	/// module is called something else, or as the type itself, which hides the module. No case
	/// declares a type named `Street`, the library type that the app’s own root names: the app would mean its own type there.
	@Test(arguments: ["Block", "House", "Room", "Home", "Den", "Window", "Plans"].flatMap { name in ["Plans", "Block"].map { (name, $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsLibrariesPlaces_whenAppsOwnTypeHasTheNameOfALibrarysType(nameBesideModule: (name: String, moduleOfBlock: String), reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithLibrariesThatFillEachOther(moduleOfBlock: nameBesideModule.moduleOfBlock, namesake: $0, ofProtocol: ["Home", "Den", "Window"].contains(nameBesideModule.name), isInLibrary: false) },
			namesake: nameBesideModule.name,
			reversed: reversed,
		)
	}

	@Test(arguments: ["Block", "House", "Room", "Home", "Den", "Window"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsLibrariesPlaces_whenAnotherLibrarysTypeHasTheNameOfALibrarysType(name: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithLibrariesThatFillEachOther(moduleOfBlock: "Plans", namesake: $0, ofProtocol: ["Home", "Den", "Window"].contains(name), isInLibrary: true) },
			namesake: name,
			reversed: reversed,
		)
	}

	@Test(arguments: ["Block", "House", "Room"].flatMap { name in [false, true].map { (name, $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeToTheLibrarysPlace_whenAnotherTypeHasTheNameOfALibrarysType(nameAndIsInLibrary: (name: String, isInLibrary: Bool), reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithLibrariesThatFillEachOther(moduleOfBlock: "Plans", namesake: $0, ofProtocol: false, isInLibrary: nameAndIsInLibrary.isInLibrary, appMakesWindow: true) },
			namesake: nameAndIsInLibrary.name,
			reversed: reversed,
		)
	}

	/// The app opens the screen through another library, so its own source never names it.
	@Test(arguments: DeclarationOfNamesake.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeToThePlace_whenAppsOwnTypeHasTheNameOfTheScreen(declaration: DeclarationOfNamesake, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithScreen(declaration: declaration, namesake: $0) },
			namesake: "Settings",
			reversed: reversed,
		)
	}

	@Test(arguments: TypesNamedAlike.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsBothPlaces_whenNamesOfTwoLibraryTypesDifferOnlyInWhereAnUnderscoreStands(types: TypesNamedAlike, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule({ _ in Self.appWithLibraryTypesNamedAlike(types) }, namesake: nil, reversed: reversed)
	}

	/// The library type stands in an extension of a type, and the type’s own declaration says who may name it. SafeDI declares no
	/// alias there.
	@Test(arguments: TypeAroundLibraryType.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenLibraryTypeIsDeclaredInExtensionOfAnotherType(typeAround: TypeAroundLibraryType, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule({ _ in Self.appWithLibraryTypeInExtension(of: typeAround) }, namesake: nil, spellingRemovedInOneModule: "@_spi(Drafts) ", reversed: reversed)
	}

	/// An alias that says less than the type about where it can be used draws an error or a warning of Swift’s own. What stands in
	/// an `#if` block SafeDI can’t repeat, and a type inside another one has the limits of both.
	@Test(arguments: LimitedType.all)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresAliasWithTheAttributesThatLimitTheType_whenLibraryTypeHasAPlace(type: LimitedType) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Social", packageName: "shop", swiftFileContentByFilePath: ["Page.swift": """
				public protocol Badge {}
				\(type.declaration("""
				@Instantiable(generateDependencyTree: true)
				public final class Page: Instantiable {
				    public init(badge: any Badge) { self.badge = badge }
				    @Instantiated public let badge: any Badge
				}
				"""))
				"""]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		let generated = try #require(output.modules["Social"]?.generatedFiles.values.first)
		#expect(generated.components(separatedBy: "\n").filter { $0.contains("typealias") } == type.aliases)
	}

	// MARK: Private

	struct LimitedType: CustomTestStringConvertible, Sendable {
		static let all = [
			LimitedType(before: "", alias: "public typealias __safeDI_Social_Page = Page"),
			LimitedType(before: "@available(macOS 13, *)\n", alias: "@available(macOS 13, *) public typealias __safeDI_Social_Page = Page"),
			LimitedType(before: "@_spi(Drafts) @available(macOS 13, *)\n", alias: "@_spi(Drafts) @available(macOS 13, *) public typealias __safeDI_Social_Page = Page"),
			LimitedType(before: "@MainActor\n", alias: "public typealias __safeDI_Social_Page = Page"),
			LimitedType(before: "#if os(Linux)\n@available(macOS 13, *)\n#endif\n", alias: nil),
			LimitedType(before: "@available(macOS 13, *)\npublic enum Screens {\n", after: "\n}", alias: "@available(macOS 13, *) public typealias __safeDI_Social_Screens_Page = Screens.Page"),
			LimitedType(before: "public enum Screens<Kind> {\n", after: "\n}", alias: nil),
			LimitedType(before: "public enum Screens {}\nextension Screens {\n", after: "\n}", alias: nil),
		]

		let before: String
		var after = ""
		let alias: String?

		var aliases: [String] {
			alias.map { [$0] } ?? []
		}

		var testDescription: String {
			before
		}

		func declaration(_ declaration: String) -> String {
			before + declaration + after
		}
	}

	private var filesToDelete: [URL]

	/// Judges the app that `app` makes with the type of the name `namesake` against one module with that type called something else.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ app: (_ namesake: String) -> LibraryOwnTreeApp, namesake: String?, spellingRemovedInOneModule: String? = nil, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let splitApp = app(namesake ?? "")
		let wholeApp = app("Other")
		let oneModule = LibraryOwnTreeApp(
			name: wholeApp.name,
			text: spellingRemovedInOneModule.map { wholeApp.text.replacingOccurrences(of: $0, with: "") } ?? wholeApp.text,
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: splitApp.name, modules: Self.partingFiles(of: splitApp.modules(reversed: reversed)), oneModule: oneModule.oneModule(reversed: reversed), probe: splitApp.probe, filesToDelete: &files)
	}

	/// The line that begins another file in the text of a module.
	private static let beginningOfAnotherFile = "// another file"

	/// `modules` with what follows `beginningOfAnotherFile` in a file of its own.
	private static func partingFiles(of modules: [ModuleFixture]) -> [ModuleFixture] {
		modules.map { module in
			var files = [String: String]()
			for (path, content) in module.swiftFileContentByFilePath {
				for (index, part) in content.components(separatedBy: beginningOfAnotherFile).enumerated() {
					files[index == 0 ? path : "Another\(path)"] = part
				}
			}
			return ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContentByFilePath: files, dependencies: module.dependencies, compilerSettings: module.compilerSettings)
		}
	}

	private static func app(_ name: String, openedValues: String? = nil, _ text: String) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: openedValues)
	}

	enum DeclarationOfNamesake: String, CaseIterable {
		case `class` = "final class"
		case structure = "struct"
		case enumeration = "enum"
		case alias = "typealias"
	}

	private static func appWithScreen(declaration: DeclarationOfNamesake, namesake: String) -> LibraryOwnTreeApp {
		app("screen-of-the-name", """
		// module: Screens package: Shop
		public protocol Footer {}
		@Instantiable(generateDependencyTree: true)
		public final class Settings: Instantiable {
			public init(footer: any Footer) { self.footer = footer }
			@Instantiated public let footer: any Footer
		}
		// module: Account package: Shop
		import Screens
		@Instantiable(generateDependencyTree: true)
		public final class Profile: Instantiable {
			public init(settings: Settings) { self.settings = settings }
			@Instantiated public let settings: Settings
		}
		// module: App package: Shop
		import Account
		import Screens
		\(declaration.rawValue) \(namesake) \(declaration == .alias ? "= Int" : "{}")
		@Instantiable(fulfillingAdditionalTypes: [(any Footer).self])
		public final class AppFooter: Footer, Instantiable {
			public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(profile: Profile) { self.profile = profile }
			@Instantiated public let profile: Profile
		}
		""")
	}

	private static func appWithLibrariesThatFillEachOther(moduleOfBlock: String, namesake: String, ofProtocol isProtocol: Bool, isInLibrary: Bool, appMakesWindow: Bool = false) -> LibraryOwnTreeApp {
		let declaration = "public \(isProtocol ? "protocol" : "final class") \(namesake) {}"
		return app("libraries-that-fill-each-other", """
		// module: Shapes package: Shop
		public protocol Den: Sendable {}
		public protocol Home: Sendable {}
		public protocol Window: Sendable {}
		@Instantiable
		public final class Mark: Instantiable, Sendable {
			public init() {}
		}
		// module: \(moduleOfBlock) package: Shop
		import Shapes
		@Instantiable(generateDependencyTree: true)
		public final class Block: Instantiable, @unchecked Sendable {
			public init(mark: Mark, homeBuilder: ErasedInstantiator<(), any Home>) { self.mark = mark; self.homeBuilder = homeBuilder }
			@Instantiated public let mark: Mark
			@Instantiated(fulfilledByType: "House") public let homeBuilder: ErasedInstantiator<(), any Home>
		}
		// module: Houses package: Shop
		import Shapes
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Home).self])
		public final class House: Instantiable, Home, @unchecked Sendable {
			public init(mark: Mark, den: any Den) { self.mark = mark; self.den = den }
			@Instantiated public let mark: Mark
			@Instantiated public let den: any Den
		}
		// module: Rooms package: Shop
		import Shapes
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Den).self])
		public final class Room: Instantiable, Den, @unchecked Sendable {
			public init(mark: Mark, window: (any Window)?) { self.mark = mark; self.window = window }
			@Instantiated public let mark: Mark
			@Instantiated(onlyIfAvailable: true) public let window: (any Window)?
		}
		// module: Streets package: Shop
		import Shapes
		import \(moduleOfBlock)
		import Houses
		import Rooms
		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable, @unchecked Sendable {
			public init(mark: Mark, block: Block) { self.mark = mark; self.block = block }
			@Instantiated public let mark: Mark
			@Instantiated public let block: Block
		}
		\(isInLibrary ? """
		// module: Parks package: Shop
		\(declaration)

		""" : "")\
		// module: App package: Shop
		import Shapes
		import \(moduleOfBlock)
		import Houses
		import Rooms
		import Streets
		\(isInLibrary ? "import Parks" : declaration)
		\(appMakesWindow ? "@Instantiable(fulfillingAdditionalTypes: [(any Window).self])\npublic final class Pane: Instantiable, Window {\n\tpublic init() {}\n}" : "")
		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
			public init(mark: Mark, street: Street) { self.mark = mark; self.street = street }
			@Instantiated public let mark: Mark
			@Instantiated public let street: Street
		}
		""")
	}

	/// Two library types whose names, joined with those around them, read alike.
	enum TypesNamedAlike: CaseIterable {
		case typeInTypeAndTypeWithUnderscore
		case underscoreAtEndAndAtStart
		case underscoreOfModuleAndOfType
		case zeroAtStartAndUnderscore
	}

	private static func appWithLibraryTypesNamedAlike(_ types: TypesNamedAlike) -> LibraryOwnTreeApp {
		func block(named name: String, hands place: String) -> String {
			let type = place.prefix(1).uppercased() + place.dropFirst()
			return """
			@Instantiable(generateDependencyTree: true)
			public final class \(name): Instantiable {
				public init(\(place): any \(type)) { self.\(place) = \(place) }
				@Instantiated public let \(place): any \(type)
			}
			"""
		}
		let (libraries, imports, nestedType, otherType) = switch types {
		case .typeInTypeAndTypeWithUnderscore:
			(
				"public enum Plans {\n\(block(named: "Block", hands: "window"))\n}\n\(block(named: "Plans_Block", hands: "door"))",
				"",
				"Plans.Block",
				"Plans_Block",
			)
		case .underscoreAtEndAndAtStart:
			(
				"public enum Plans_ {\n\(block(named: "Block", hands: "window"))\n}\npublic enum Plans {\n\(block(named: "_Block", hands: "door"))\n}",
				"",
				"Plans_.Block",
				"Plans._Block",
			)
		case .underscoreOfModuleAndOfType:
			(
				"// module: Plans_ package: Shop\nimport Shapes\n\(block(named: "Block", hands: "window"))\n// module: Plans package: Shop\nimport Shapes\n\(block(named: "_Block", hands: "door"))",
				"import Plans\nimport Plans_",
				"Block",
				"_Block",
			)
		case .zeroAtStartAndUnderscore:
			(
				"public enum Plans {\n\(block(named: "`0Block`", hands: "window"))\n}\n\(block(named: "Plans_Block", hands: "door"))",
				"",
				"Plans.`0Block`",
				"Plans_Block",
			)
		}
		return app("library-types-named-alike", """
		// module: Shapes package: Shop
		public protocol Window {}
		public protocol Door {}
		\(libraries)
		// module: App package: Shop
		import Shapes
		\(imports)
		@Instantiable(fulfillingAdditionalTypes: [(any Window).self])
		public final class Pane: Instantiable, Window {
			public init() {}
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Door).self])
		public final class Gate: Instantiable, Door {
			public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(nested: \(nestedType), other: \(otherType)) { self.nested = nested; self.other = other }
			@Instantiated public let nested: \(nestedType)
			@Instantiated public let other: \(otherType)
		}
		""")
	}

	/// How the type is declared whose extension holds the library type `Block`.
	enum TypeAroundLibraryType: CaseIterable {
		case enumeration
		case enumerationOfSPI
		case inExtensionOfEnumerationOfSPI
		case instantiableOfSPI
		case aliasOfEnumerationOfSPI
		case ofAnotherModule

		var isOfSPI: Bool {
			switch self {
			case .enumeration, .ofAnotherModule: false
			case .enumerationOfSPI, .inExtensionOfEnumerationOfSPI, .instantiableOfSPI, .aliasOfEnumerationOfSPI: true
			}
		}

		/// The declarations, and the name an extension extends the type by.
		var declarationAndName: (declaration: String, name: String) {
			switch self {
			case .enumeration: ("public enum Plans {}", "Plans")
			case .enumerationOfSPI: ("@_spi(Drafts) public enum Plans {}", "Plans")
			case .inExtensionOfEnumerationOfSPI: ("@_spi(Drafts) public enum City {}\nextension City {\n\tpublic enum Plans {}\n}", "City.Plans")
			case .instantiableOfSPI: ("@_spi(Drafts)\n@Instantiable\npublic final class Plans: Instantiable {\n\tpublic init() {}\n}", "Plans")
			case .aliasOfEnumerationOfSPI: ("@_spi(Drafts) public enum Drawings {}\n@_spi(Drafts) public typealias Plans = Drawings", "Plans")
			case .ofAnotherModule: ("", "Plans")
			}
		}
	}

	private static func appWithLibraryTypeInExtension(of typeAround: TypeAroundLibraryType) -> LibraryOwnTreeApp {
		let (declaration, name) = typeAround.declarationAndName
		let importOfLibrary = typeAround.isOfSPI ? "@_spi(Drafts) import Shapes" : "import Shapes"
		return app("library-type-in-extension", """
		// module: Drafts package: Shop
		\(typeAround == .ofAnotherModule ? "public enum Plans {}" : "")
		// module: Shapes package: Shop
		import Drafts
		public protocol Window {}
		\(declaration)
		extension \(name) {
			@Instantiable(generateDependencyTree: true)
			public final class Block: Instantiable {
				public init(window: (any Window)?) { self.window = window }
				@Instantiated(onlyIfAvailable: true) public let window: (any Window)?
			}
		}
		// module: App package: Shop
		import Drafts
		\(importOfLibrary)
		@Instantiable(fulfillingAdditionalTypes: [(any Window).self])
		public final class Pane: Instantiable, Window {
			public init() {}
		}
		@Instantiable(isRoot: true)
		final class Root: Instantiable {
			init(block: \(name).Block) { self.block = block }
			@Instantiated let block: \(name).Block
		}
		""")
	}
}
