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
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Apps that declare a type of the name of a library’s: `any Den` in the library’s declarations is its protocol, and in the
/// code generated for the app the bare name is the app’s own type. Each app is compared with the same types in one module, where
/// the library’s type has a name of its own (`Denning`).
struct SafeDIToolLibraryTypeNamedLikeAppTypeTests: ~Copyable {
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

	/// `One` and `Two` each make the app’s `Den` and a builder of the library’s `Door`, which receives it, so one function builds
	/// the door for both and takes the value.
	@Test(arguments: OwnType.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenAppTypeOfLibraryProtocolsNameFulfillsIt(ownType: OwnType, inMock: Bool) async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfDoor(ownType: ownType, isMocked: inMock, isOneModule: $0) }, probe: inMock ? "Root.mock()" : "Root()")
	}

	/// `Shelf` reads the value as the app’s `Den` and hands it to the library’s `Door`, so one function takes a value that the
	/// app’s type and the library’s type of the name both read.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenOneFunctionHandsValueToAppTypeAndLibraryType(inMock: Bool) async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfShelf(isMocked: inMock, isOneModule: $0) }, probe: inMock ? "Root.mock()" : "Root()")
	}

	/// The library makes the value itself, and the app has a type of the name that is no such value.
	@Test(arguments: ["public final class Den { public init() {} }", "public struct Den: Sendable { public init() {} }", "public actor Den { public init() {} }", "public enum Den { case small; public init() { self = .small } }"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibraryMakesValueAndAppTypeIsUnrelated(declaration: String, inMock: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: { Self.textOfHall(declaration: declaration, isMocked: inMock, isOneModule: $0) },
			probe: inMock ? "Root.mock().oneBuilder.instantiate(Den())" : "Root().oneBuilder.instantiate(Den())",
		)
	}

	/// The library’s value is of the protocol and `Sendable`: `any Den & Sendable` compiles with the app’s class `Den` as well,
	/// and means a value of that class.
	@Test(arguments: ["public final class Den { public init() {} }", "public struct Den: Sendable { public init() {} }"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibraryMakesValueOfComposition(declaration: String, inMock: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: { Self.textOfHall(declaration: declaration, isValueOfComposition: true, isMocked: inMock, isOneModule: $0) },
			probe: inMock ? "Root.mock().oneBuilder.instantiate(Den())" : "Root().oneBuilder.instantiate(Den())",
		)
	}

	/// The library’s type is nested in one that shares its name with a type of the app’s.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibraryTypeIsNestedInTypeOfAppTypesName(inMock: Bool) async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfPin(isMocked: inMock, isOneModule: $0) }, probe: inMock ? "Root.mock()" : "Root()")
	}

	/// A second library declares a protocol of the name too.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenTwoLibrariesAndAppDeclareTypeOfOneName(inMock: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: { isOneModule in
				(isOneModule ? "" : """
				// module: Sites package: shop
				public protocol Den {}
				@Instantiable
				public final class Gate: Instantiable {
					public init() {}
				}

				""") + Self.textOfDoor(ownType: .class, isMocked: inMock, isOneModule: isOneModule, importsSites: !isOneModule)
			},
			probe: inMock ? "Root.mock()" : "Root()",
		)
	}

	/// The library generates the initializer of `Screen`, which takes the `Den` that its `Door` receives and a builder of the
	/// `Badge` that the app fulfills with a type that reads the value too.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibraryInitializerTakesValueOfAppTypesName(inMock: Bool) async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfScreen(isMocked: inMock, isOneModule: $0) }, probe: inMock ? "Root.mock()" : "Root()")
	}

	/// The app’s `Den` lists the library’s protocol by its module, since `(any Den).self` would name the app’s own type there,
	/// and the library makes the value in a place of its own.
	@Test(arguments: [OwnType.actor, .class, .struct])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsLibrarysPlace_whenAppTypeOfItsProtocolsNameListsTheProtocolWithItsModule(ownType: OwnType) async throws {
		for inMock in [false, true] {
			try await expectSameValuesAsOneModule(text: { Self.textOfHouse(ownType: ownType, isMocked: inMock, isOneModule: $0) }, probe: inMock ? "Root.mock()" : "Root()")
		}
	}

	/// The same app, whose library has another place that nothing fills: the error names that place alone.
	@Test
	mutating func generate_throwsForTheOtherPlaceAlone_whenAppTypeListingLibrarysProtocolOfItsNameFillsOne() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(NormalizedFilePath(fixtures["App"]!.compilerPath(of: "App.swift")).path):9:2: error: No @Instantiable type or extension that module `App` can see fulfills `Lamp`, which @Instantiated property `lamp: any Lamp` instantiates in chain: Root -> House. `House` generates its dependency tree in module `Plans`, which cannot see one either, so the initializer SafeDI generated for it takes `lampBuilder`, whose member `lamp` builds `lamp`, and the root `Root` must fill it. Decorate `Lamp`, or an extension of it, with @Instantiable; list `Lamp` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it; or, if such a declaration is in another module, make that module one SafeDI reads for this target: add its target to this target’s `dependencies` in `Package.swift`, declare that module with `safedi_swift_library` (or a `safedi_compile` rule) and list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, or give its target `SafeDI.preCompileScript` and list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist.
			\(NormalizedFilePath(fixtures["Plans"]!.compilerPath(of: "Plans.swift")).path):7:2: note: `House` instantiates `lamp: any Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.app(text: """
				// module: Plans package: shop
				public protocol Den {}
				public protocol Lamp {}
				@Instantiable(generateDependencyTree: true)
				public final class House: Instantiable {
					public init(den: any Den, lamp: any Lamp) { self.den = den; self.lamp = lamp }
					@Instantiated public let den: any Den
					@Instantiated public let lamp: any Lamp
				}
				// module: App package: shop
				import Plans
				@Instantiable(fulfillingAdditionalTypes: [(any Plans.Den).self])
				public final class Den: Instantiable, Plans.Den {
					public init() {}
				}
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
					public init(house: House) { self.house = house }
					@Instantiated public let house: House
				}
				""").modules(reversed: false),
				integration: .moduleInfo,
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// The mock of the app’s root calls the public mock of the library’s `Hall`, which takes a builder of a `Door`.
	@Test(arguments: MultiModuleIntegration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsPublicMock_whenItsBuilderTakesValueOfAppTypesName(integration: MultiModuleIntegration, reversed: Bool) async throws {
		let app = Self.app(text: """
		// module: Plans package: shop
		public protocol Den {}
		@Instantiable
		public final class Door: Instantiable {
			public init(den: any Den) { self.den = den }
			@Received public let den: any Den
		}
		@Instantiable(generateMock: .public)
		public final class Hall: Instantiable {
			public init(den: any Den, doorBuilder: Instantiator<Door>) {
				self.den = den
				self.doorBuilder = doorBuilder
			}
			@Received public let den: any Den
			@Instantiated let doorBuilder: Instantiator<Door>
		}
		// module: App package: shop
		import Plans
		@Instantiable
		public final class Den: Instantiable, Plans.Den {
			public init() {}
		}
		@Instantiable(isRoot: true, generateMock: true)
		public final class Root: Instantiable {
			public init(den: Den, hallBuilder: Instantiator<Hall>) {
				self.den = den
				self.hallBuilder = hallBuilder
			}
			@Instantiated public let den: Den
			@Instantiated public let hallBuilder: Instantiator<Hall>
		}
		""")
		_ = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: integration, filesToDelete: &filesToDelete)
	}

	/// The one function that builds the door for `One` and `Two` takes the value as the app’s own type, which the app alone makes.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesAppTypeInFunction_whenAppAloneMakesValueOfLibraryProtocolsName() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.app(text: Self.textOfDoor(ownType: .class, isMocked: false, isOneModule: false)).modules(reversed: false),
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Plans)
		import Plans
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_doorBuilder(den: Den) -> Door {
		            Door(den: den)
		        }
		        func __safeDI_one() -> One {
		            let den = Den()
		            let doorBuilder = Instantiator<Door> {
		                __safeDI_doorBuilder(den: den)
		            }
		            return One(den: den, doorBuilder: doorBuilder)
		        }
		        let one: One = __safeDI_one()
		        func __safeDI_two() -> Two {
		            let den = Den()
		            let door = Door(den: den)
		            return Two(den: den, door: door)
		        }
		        let two: Two = __safeDI_two()
		        self.init(one: one, two: two)
		    }
		}
		""")
	}

	/// A diagnostic is about declarations, so it spells the library’s type as the library does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_warnsSpellingLibraryTypeAsDeclared_whenLibraryTypeReceivesLazyValueOfAppTypesName() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.app(text: """
			// module: Plans package: shop
			public protocol Den {}
			@Instantiable
			public final class Door: Instantiable {
				public init(den: any Den) { self.den = den }
				@Received public let den: any Den
			}
			// module: App package: shop
			import Plans
			@Instantiable
			public final class Den: Instantiable, Plans.Den {
				public init() {}
			}
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(den: LazilyInstantiated<Den>, door: Door) {
					self.den = den
					self.door = door
				}
				@Instantiated let den: LazilyInstantiated<Den>
				@Instantiated let door: Door
			}
			""").modules(reversed: false),
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		let app = try #require(output.modules["App"])
		#expect(app.warnings.map(\.message) == [
			"@Instantiated property `den: LazilyInstantiated<Den>` is instantiated whenever `Root` is created: `Door` is created with `Root` and receives the instance as `den: any Den`. To instantiate it lazily, receive `den: LazilyInstantiated<Den>` on `Door`.",
		])
	}

	/// The library’s `Screen` hands `Sticker` a value that it holds as `any Den`, its own protocol, and `Sticker` takes the app’s
	/// class, which Swift converts it to nowhere. Where a third module declares a type of the name too, the message names no module.
	@Test(arguments: HandsValueOn.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNamingBothTypes_whenLibraryHandsItsOwnTypeToReaderOfAppTypeOfThatName(handsOn: HandsValueOn, isDeclaredByThirdModule: Bool) async throws {
		let app = Self.app(text: Self.textOfSticker(handsOn: handsOn, isDeclaredByThirdModule: isDeclaredByThirdModule))
		for (integration, reversed) in MultiModuleIntegration.allCases.flatMap({ integration in [false, true].map { (integration, $0) } }) {
			let error = try await #require(throws: SafeDIToolMultiModuleTestError.self) {
				try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: integration, filesToDelete: &filesToDelete)
			}
			let message = try #require("\(error.underlyingError)".split(separator: ": ", maxSplits: 1).last)
			#expect(message == "error: `den: Den` on `Sticker` is this module’s own `Den`, but a type of another module hands it a value of the `Den` that \(isDeclaredByThirdModule ? "another module" : "`Plans`") declares. Give this module’s `Den` another name and receive the value as \(isDeclaredByThirdModule ? "that module" : "`Plans`") declares it, or receive a type that holds the value instead.")
		}
	}

	/// A test hands an override’s closure any value of the library’s protocol, so a mock names that with its module.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesLibraryTypeWithItsModuleInOverride_whenAppTypeHasLibraryProtocolsName() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.app(text: """
			// module: Plans package: shop
			public protocol Den {}
			@Instantiable
			public final class Door: Instantiable {
				public init(den: any Den) { self.den = den }
				@Received public let den: any Den
			}
			// module: App package: shop
			import Plans
			@Instantiable
			public final class Den: Instantiable, Plans.Den {
				public init() {}
			}
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
				public init(den: Den, door: Door) {
					self.den = den
					self.door = door
				}
				@Instantiated public let den: Den
				@Instantiated public let door: Door
			}
			""").modules(reversed: false),
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Plans)
		import Plans
		#endif

		extension Root {
		    public convenience init() {
		        let den = Den()
		        let door = Door(den: den)
		        self.init(den: den, door: door)
		    }
		}

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            den: (() -> Den)? = nil,
		            door: ((any Plans.Den) -> Door)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                den: den,
		                door: door
		            )
		        }

		        var den: (() -> Den)? { __safeDI_storage.den }
		        var door: ((any Plans.Den) -> Door)? { __safeDI_storage.door }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                den: (() -> Den)?,
		                door: ((any Plans.Den) -> Door)?
		            ) {
		                self.den = den
		                self.door = door
		            }

		            let den: (() -> Den)?
		            let door: ((any Plans.Den) -> Door)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let den = if let safeDIBuilder = safeDIOverrides.den { safeDIBuilder() } else { Den() }
		        let door = if let safeDIBuilder = safeDIOverrides.door { safeDIBuilder(den) } else { Door(den: den) }
		        return Root(den: den, door: door)
		    }
		}
		#endif
		""")
	}

	/// Each of four libraries re-exports the one beneath it and lists only that one, and the lowest one’s `Den` is handed up to
	/// the top. A feature beside them and the app each declare a `Den` too. The mock takes the lowest library’s.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenThreeModulesDeclareTypeOfOneNameAndLibrariesReexportIt() async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfChainOfOneName(count: 4, listsOnlyLibraryBeneath: true, isMocked: true, isOneModule: $0) }, probe: "Root.mock()")
	}

	/// Each door that a library declares is marked once, whether one library declares the doors or a library each. Where the
	/// library that declares them declares the protocol too, each of the app’s two types is read once as well, for a name that it
	/// writes with its module. The module of the protocol alone declares no type that SafeDI builds, so SafeDI reads no list of
	/// what a library depends on to find it.
	@Test(arguments: [(isModuleForEach: false, steps: [6, 10, 18]), (isModuleForEach: true, steps: [4, 8, 16])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_marksHiddenNamesInProportionToTypes_whenLibraryNamesAppTypesNameInEach(isModuleForEach: Bool, steps expectedSteps: [Int]) async throws {
		var steps = [Int]()
		for doorCount in [4, 8, 16] {
			try await steps.append(stepsOfMarking(inTextOfApp: Self.textOfDoors(count: doorCount, isModuleForEach: isModuleForEach), dependsOnlyOnImports: true))
		}
		#expect(steps == expectedSteps)
	}

	/// A chain of libraries, each of which hands on what those beneath it receive, lists for each library all that are beneath
	/// it and itself. The names read are those in the lists, once for each library that writes the name of another’s type, and not
	/// once more for each library that is listed: 4 marked, and lists of 2, 3 and 4 names, for 4 libraries. Each of the
	/// app’s own types, a `Den` for each library and the root, is read once as well.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsWhatEachLibraryDependsOnOnce_whenChainOfLibrariesHandsOnHiddenNames() async throws {
		var steps = [Int]()
		for libraryCount in [4, 8, 16] {
			try await steps.append(stepsOfMarking(inTextOfApp: Self.textOfChain(count: libraryCount), dependsOnlyOnImports: false))
		}
		#expect(steps == [18, 52, 168])
	}

	/// The lowest library’s `Den` is handed up a chain of libraries, and a feature beside the chain declares a `Den` too. No
	/// library’s list names the feature, so SafeDI looks whether it is beneath one that is listed. It reads each library’s list
	/// once more for that, not once for each library above it. Where each library lists only the one beneath it, and re-exports
	/// it, SafeDI looks for the lowest one in the same way.
	@Test(arguments: [(listsOnlyLibraryBeneath: false, steps: [27, 83, 291]), (listsOnlyLibraryBeneath: true, steps: [27, 55, 111])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachLibrarysListOnceMore_whenModuleBesideChainDeclaresTheNameToo(listsOnlyLibraryBeneath: Bool, steps expectedSteps: [Int]) async throws {
		var steps = [Int]()
		for libraryCount in [4, 8, 16] {
			try await steps.append(stepsOfMarking(inTextOfApp: Self.textOfChainOfOneName(count: libraryCount, listsOnlyLibraryBeneath: listsOnlyLibraryBeneath), dependsOnlyOnImports: true))
		}
		#expect(steps == expectedSteps)
	}

	// MARK: Private

	/// How the library’s `Screen` comes by the value that it hands to what fills its place.
	enum HandsValueOn: CaseIterable {
		case insideItsOwnLoop
		case receivedFromTheApp
	}

	/// How the app declares `Den`.
	enum OwnType: CaseIterable {
		case actor
		case `class`
		case `protocol`
		case `struct`
		case typealiasOfProtocol
	}

	private var filesToDelete: [URL]

	/// Expects the app of `text(false)` to build for `probe` what `text(true)`, whose modules are one, builds, in both orders of
	/// its properties and both ways that modules read each other.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(text: (_ isOneModule: Bool) -> String, probe: String) async throws {
		for integration in MultiModuleIntegration.allCases {
			for reversed in [false, true] {
				var files = [URL]()
				defer { filesToDelete += files }
				try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
					name: "named-like-app-type",
					modules: Self.app(text: text(false)).modules(reversed: reversed),
					integration: integration,
					oneModule: Self.app(text: text(true)).oneModule(reversed: reversed),
					probe: probe,
					filesToDelete: &files,
				)
			}
		}
	}

	/// The steps that marking the hidden names takes while the modules of `text` are generated.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsOfMarking(inTextOfApp text: String, dependsOnlyOnImports: Bool) async throws -> Int {
		var app = Self.app(text: text)
		app.dependsOnlyOnImports = dependsOnlyOnImports
		let modules = app.modules(reversed: false)
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(0) { $1.step == .markingHiddenNames ? $0 + $1.elementCount : $0 }
	}

	private static func app(text: String) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: "named-like-app-type", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// The app’s `Den`, and the types that the app’s members spell it by.
	private static func declarationOfDen(_ ownType: OwnType, isOneModule: Bool) -> String {
		let library = isOneModule ? "Denning" : "Plans.Den"
		let attribute = isOneModule ? "@Instantiable(fulfillingAdditionalTypes: [(any Denning).self])" : "@Instantiable"
		return switch ownType {
		case .actor:
			"""
			\(attribute)
			public actor Den: Instantiable, \(library) {
				public init() {}
			}
			"""
		case .class:
			"""
			\(attribute)
			public final class Den: Instantiable, \(library) {
				public init() {}
			}
			"""
		case .protocol:
			"""
			public protocol \(isOneModule ? "OwnDen: Denning" : "Den: Plans.Den") {}
			@Instantiable(fulfillingAdditionalTypes: [(any \(isOneModule ? "Denning" : "Den")).self])
			public final class Cosy: Instantiable, \(isOneModule ? "OwnDen" : "Den") {
				public init() {}
			}
			"""
		case .struct:
			"""
			\(attribute)
			public struct Den: Instantiable, \(library) {
				public init() {}
			}
			"""
		case .typealiasOfProtocol:
			"""
			\(isOneModule ? "" : "public typealias Den = Plans.Den")
			@Instantiable(fulfillingAdditionalTypes: [(any \(isOneModule ? "Denning" : "Den")).self])
			public final class Cosy: Instantiable, \(library) {
				public init() {}
			}
			"""
		}
	}

	private static func textOfDoor(ownType: OwnType, isMocked: Bool, isOneModule: Bool, importsSites: Bool = false) -> String {
		let mocks = isMocked ? "generateMock: true" : ""
		let isExistential = switch ownType {
		case .actor, .class, .struct: false
		case .protocol, .typealiasOfProtocol: true
		}
		let den = isOneModule ? "any Denning" : isExistential ? "any Den" : "Den"
		return """
		// module: Plans package: shop
		public protocol \(isOneModule ? "Denning" : "Den") {}
		@Instantiable(\(mocks))
		public final class Door: Instantiable {
			public init(den: any \(isOneModule ? "Denning" : "Den")) { self.den = den }
			@Received public let den: any \(isOneModule ? "Denning" : "Den")
		}
		// module: App package: shop
		import Plans
		\(importsSites ? "import Sites" : "")
		\(declarationOfDen(ownType, isOneModule: isOneModule))
		@Instantiable(\(mocks))
		public final class One: Instantiable {
			public init(den: \(den), doorBuilder: Instantiator<Door>) {
				self.den = den
				self.doorBuilder = doorBuilder
			}
			@Instantiated public let den: \(den)
			@Instantiated public let doorBuilder: Instantiator<Door>
		}
		@Instantiable(\(mocks))
		public final class Two: Instantiable {
			public init(den: \(den), door: Door) {
				self.den = den
				self.door = door
			}
			@Instantiated public let den: \(den)
			@Instantiated public let door: Door
		}
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(one: One, two: Two) {
				self.one = one
				self.two = two
			}
			@Instantiated public let one: One
			@Instantiated public let two: Two
		}
		"""
	}

	private static func textOfHouse(ownType: OwnType, isMocked: Bool, isOneModule: Bool) -> String {
		let library = isOneModule ? "Denning" : "Den"
		return """
		// module: Plans package: shop
		public protocol \(library) {}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable {
			public init(den: any \(library)) { self.den = den }
			@Instantiated public let den: any \(library)
		}
		// module: App package: shop
		import Plans
		\(declarationOfDen(ownType, isOneModule: isOneModule).replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Plans.Den).self])\n"))
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(house: House) { self.house = house }
			@Instantiated public let house: House
		}
		"""
	}

	private static func textOfDoors(count: Int, isModuleForEach: Bool) -> String {
		"""
		// module: Plans package: shop
		public protocol Den {}
		\((0..<count).map { index in
			"""
			\(isModuleForEach ? "// module: Rooms\(index) package: shop\nimport Plans" : "")
			@Instantiable
			public final class Door\(index): Instantiable {
				public init(den: any Den) { self.den = den }
				@Received public let den: any Den
			}
			"""
		}.joined(separator: "\n"))
		// module: App package: shop
		import Plans
		\(isModuleForEach ? (0..<count).map { "import Rooms\($0)" }.joined(separator: "\n") : "")
		@Instantiable
		public final class Den: Instantiable, Plans.Den {
			public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(den: Den, \((0..<count).map { "door\($0): Door\($0)" }.joined(separator: ", "))) {
				self.den = den
				\((0..<count).map { "self.door\($0) = door\($0)" }.joined(separator: "\n\t\t"))
			}
			@Instantiated public let den: Den
			\((0..<count).map { "@Instantiated public let door\($0): Door\($0)" }.joined(separator: "\n\t"))
		}
		"""
	}

	/// A chain of `count` libraries, each with a tree of its own that holds the one beneath it and receives a protocol of its
	/// own, all of which the app’s types of the same names fill.
	private static func textOfChain(count: Int) -> String {
		"""
		\((0..<count).map { index in
			"""
			// module: Plans\(index) package: shop
			\(index > 0 ? "import Plans\(index - 1)" : "")
			public protocol Den\(index) {}
			@Instantiable(generateDependencyTree: true)
			public final class House\(index): Instantiable {
				public init(den\(index): any Den\(index)\(index > 0 ? ", house\(index - 1): House\(index - 1)" : "")) {
					self.den\(index) = den\(index)
					\(index > 0 ? "self.house\(index - 1) = house\(index - 1)" : "")
				}
				@Received public let den\(index): any Den\(index)
				\(index > 0 ? "@Instantiated public let house\(index - 1): House\(index - 1)" : "")
			}
			"""
		}.joined(separator: "\n"))
		// module: App package: shop
		\((0..<count).map { index in
			"""
			import Plans\(index)
			"""
		}.joined(separator: "\n"))
		\((0..<count).map { index in
			"""
			@Instantiable
			public final class Den\(index): Instantiable, Plans\(index).Den\(index) {
				public init() {}
			}
			"""
		}.joined(separator: "\n"))
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(\((0..<count).map { "den\($0): Den\($0), " }.joined())house\(count - 1): House\(count - 1)) {
				\((0..<count).map { "self.den\($0) = den\($0)" }.joined(separator: "\n\t\t"))
				self.house\(count - 1) = house\(count - 1)
			}
			\((0..<count).map { "@Instantiated public let den\($0): Den\($0)" }.joined(separator: "\n\t"))
			@Instantiated public let house\(count - 1): House\(count - 1)
		}
		"""
	}

	private static func textOfSticker(handsOn: HandsValueOn, isDeclaredByThirdModule: Bool) -> String {
		let property = switch handsOn {
		case .insideItsOwnLoop: (attribute: "@Instantiated", declaration: "screenBuilder: Instantiator<Screen>", label: "screenBuilder")
		case .receivedFromTheApp: (attribute: "@Received", declaration: "den: any Den", label: "den")
		}
		return """
		// module: Plans package: shop
		public protocol Den {}
		public protocol Badge {}
		@Instantiable
		public final class Door: Instantiable {
			public init(den: any Den) { self.den = den }
			@Received public let den: any Den
		}
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable {
			public init(door: Door, badge: any Badge, \(property.declaration)) {
				self.door = door
				self.badge = badge
				self.\(property.label) = \(property.label)
			}
			@Instantiated public let door: Door
			@Instantiated public let badge: any Badge
			\(property.attribute) public let \(property.declaration)
		}
		\(isDeclaredByThirdModule ? "// module: Sites package: shop\npublic struct Den: Sendable {}\n@Instantiable\npublic final class Site: Instantiable {\n\tpublic init(den: Den) { self.den = den }\n\t@Forwarded public let den: Den\n}" : "")
		// module: App package: shop
		import Plans
		@Instantiable
		public final class Den: Instantiable, Plans.Den {
			public init() {}
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
		public final class Sticker: Instantiable, Badge {
			public init(den: Den) { self.den = den }
			@Received public let den: Den
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(den: Den, screenBuilder: Instantiator<Screen>) {
				self.den = den
				self.screenBuilder = screenBuilder
			}
			@Instantiated public let den: Den
			@Instantiated public let screenBuilder: Instantiator<Screen>
		}
		"""
	}

	/// `count` libraries, each of which opens the one beneath it and hands on the lowest one’s `Den`, and beside them a feature
	/// with a `Den` of its own.
	private static func textOfChainOfOneName(count: Int, listsOnlyLibraryBeneath: Bool, isMocked: Bool = false, isOneModule: Bool = false) -> String {
		let libraryDen = isOneModule ? "Denning" : "Den"
		let featureDen = isOneModule ? "Denim" : "Den"
		let den = isOneModule ? "any Denning" : "Den"
		return """
		\((0..<count).map { index in
			"""
			// module: Plans\(index) package: shop
			\(isOneModule ? "" : listsOnlyLibraryBeneath ? index > 0 ? "@_exported import Plans\(index - 1)" : "" : (0..<index).map { "import Plans\($0)" }.joined(separator: "\n"))
			\(index == 0 ? "public protocol \(libraryDen) {}" : "")
			@Instantiable(generateDependencyTree: true\(isMocked ? ", generateMock: true" : ""))
			public final class House\(index): Instantiable {
				public init(den: any \(libraryDen)\(index > 0 ? ", house: House\(index - 1)" : "")) {
					self.den = den
					\(index > 0 ? "self.house = house" : "")
				}
				@Received public let den: any \(libraryDen)
				\(index > 0 ? "@Instantiated public let house: House\(index - 1)" : "")
			}
			"""
		}.joined(separator: "\n"))
		// module: Feature package: shop
		public protocol \(featureDen) {}
		@Instantiable
		public final class Candle: Instantiable, \(featureDen) {
			public init() {}
		}
		@Instantiable(generateDependencyTree: true\(isMocked ? ", generateMock: true" : ""))
		public final class Lamp: Instantiable {
			public init(den: any \(featureDen)) { self.den = den }
			@Instantiated(fulfilledByType: "Candle") public let den: any \(featureDen)
		}
		// module: App package: shop
		\((0..<count).map { "import Plans\($0)" }.joined(separator: "\n"))
		import Feature
		\(declarationOfDen(.class, isOneModule: isOneModule).replacingOccurrences(of: "Plans.", with: "Plans0."))
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(den: \(den), house: House\(count - 1), lampBuilder: Instantiator<Lamp>) {
				self.den = den
				self.house = house
				self.lampBuilder = lampBuilder
			}
			@Instantiated public let den: \(den)
			@Instantiated public let house: House\(count - 1)
			@Instantiated public let lampBuilder: Instantiator<Lamp>
		}
		"""
	}

	private static func textOfShelf(isMocked: Bool, isOneModule: Bool) -> String {
		let mocks = isMocked ? "generateMock: true" : ""
		let den = isOneModule ? "any Denning" : "Den"
		return """
		// module: Plans package: shop
		public protocol \(isOneModule ? "Denning" : "Den") {}
		@Instantiable(\(mocks))
		public final class Door: Instantiable {
			public init(den: any \(isOneModule ? "Denning" : "Den")) { self.den = den }
			@Received public let den: any \(isOneModule ? "Denning" : "Den")
		}
		// module: App package: shop
		import Plans
		\(declarationOfDen(.class, isOneModule: isOneModule))
		@Instantiable(\(mocks))
		public final class Shelf: Instantiable {
			public init(den: \(den), doorBuilder: Instantiator<Door>) {
				self.den = den
				self.doorBuilder = doorBuilder
			}
			@Received public let den: \(den)
			@Instantiated public let doorBuilder: Instantiator<Door>
		}
		@Instantiable(\(mocks))
		public final class One: Instantiable {
			public init(den: \(den), shelfBuilder: Instantiator<Shelf>) {
				self.den = den
				self.shelfBuilder = shelfBuilder
			}
			@Instantiated public let den: \(den)
			@Instantiated public let shelfBuilder: Instantiator<Shelf>
		}
		@Instantiable(\(mocks))
		public final class Two: Instantiable {
			public init(den: \(den), shelf: Shelf) {
				self.den = den
				self.shelf = shelf
			}
			@Instantiated public let den: \(den)
			@Instantiated public let shelf: Shelf
		}
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(one: One, two: Two) {
				self.one = one
				self.two = two
			}
			@Instantiated public let one: One
			@Instantiated public let two: Two
		}
		"""
	}

	private static func textOfHall(declaration: String, isValueOfComposition: Bool = false, isMocked: Bool, isOneModule: Bool) -> String {
		let mocks = isMocked ? "generateMock: true" : ""
		let library = isOneModule ? "Denning" : "Den"
		let held = isValueOfComposition ? "any \(library) & Sendable" : "any \(library)"
		return """
		// module: Plans package: shop
		public protocol \(library) {}
		@Instantiable(\(mocks))
		public final class Door: Instantiable {
			public init(den: \(held)) { self.den = den }
			@Received public let den: \(held)
		}
		@Instantiable(fulfillingAdditionalTypes: [(\(held)).self])
		public final class Lodge: Instantiable, \(library)\(isValueOfComposition ? ", Sendable" : "") {
			public init() {}
		}
		@Instantiable(\(mocks))
		public final class Hall: Instantiable {
			public init(den: \(held), doorBuilder: Instantiator<Door>) {
				self.den = den
				self.doorBuilder = doorBuilder
			}
			@Instantiated public let den: \(held)
			@Instantiated public let doorBuilder: Instantiator<Door>
		}
		// module: App package: shop
		import Plans
		\(declaration)
		@Instantiable(\(mocks))
		public final class One: Instantiable {
			public init(own: Den, hall: Hall) {
				self.own = own
				self.hall = hall
			}
			@Forwarded public let own: Den
			@Instantiated public let hall: Hall
		}
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(oneBuilder: Instantiator<One>) { self.oneBuilder = oneBuilder }
			@Instantiated public let oneBuilder: Instantiator<One>
		}
		"""
	}

	private static func textOfPin(isMocked: Bool, isOneModule: Bool) -> String {
		let mocks = isMocked ? "generateMock: true" : ""
		return """
		// module: Plans package: shop
		public enum Space {}
		extension Space {
			@Instantiable
			public final class Pin: Instantiable {
				public init() {}
			}
		}
		@Instantiable(\(mocks))
		public final class Door: Instantiable {
			public init(pin: Space.Pin) { self.pin = pin }
			@Received public let pin: Space.Pin
		}
		@Instantiable(\(mocks))
		public final class Hall: Instantiable {
			public init(pin: Space.Pin, doorBuilder: Instantiator<Door>) {
				self.pin = pin
				self.doorBuilder = doorBuilder
			}
			@Instantiated public let pin: Space.Pin
			@Instantiated public let doorBuilder: Instantiator<Door>
		}
		// module: App package: shop
		import Plans
		\(isOneModule ? "" : "public enum Space {}")
		extension Space {
			@Instantiable
			public final class Seat: Instantiable {
				public init() {}
			}
		}
		@Instantiable(\(mocks))
		public final class One: Instantiable {
			public init(seat: Space.Seat, hall: Hall) {
				self.seat = seat
				self.hall = hall
			}
			@Instantiated public let seat: Space.Seat
			@Instantiated public let hall: Hall
		}
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(one: One) { self.one = one }
			@Instantiated public let one: One
		}
		"""
	}

	private static func textOfScreen(isMocked: Bool, isOneModule: Bool) -> String {
		let mocks = isMocked ? "generateMock: true" : ""
		let den = isOneModule ? "any Denning" : "Den"
		let library = isOneModule ? "Denning" : "Den"
		return """
		// module: Plans package: shop
		public protocol \(library) {}
		public protocol Badge {}
		@Instantiable
		public final class Door: Instantiable {
			public init(den: any \(library)) { self.den = den }
			@Received public let den: any \(library)
		}
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable {
			public init(door: Door, badge: any Badge) {
				self.door = door
				self.badge = badge
			}
			@Instantiated public let door: Door
			@Instantiated public let badge: any Badge
		}
		// module: App package: shop
		import Plans
		\(declarationOfDen(.class, isOneModule: isOneModule))
		@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
		public final class Sticker: Instantiable, Badge {
			public init(den: \(den)) { self.den = den }
			@Received public let den: \(den)
		}
		@Instantiable(\(mocks))
		public final class One: Instantiable {
			public init(den: \(den), screenBuilder: Instantiator<Screen>) {
				self.den = den
				self.screenBuilder = screenBuilder
			}
			@Instantiated public let den: \(den)
			@Instantiated public let screenBuilder: Instantiator<Screen>
		}
		@Instantiable(\(mocks))
		public final class Two: Instantiable {
			public init(den: \(den), screen: Screen) {
				self.den = den
				self.screen = screen
			}
			@Instantiated public let den: \(den)
			@Instantiated public let screen: Screen
		}
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(one: One, two: Two) {
				self.one = one
				self.two = two
			}
			@Instantiated public let one: One
			@Instantiated public let two: Two
		}
		"""
	}
}
