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

/// Apps in which a type of another module has the name of a type that a library means: of the type of a library's place, or of
/// a value that the app hands a library type. SafeDI asks which module's type a name means, and the app's code spells no such
/// name where none is needed. Each app is judged by what it builds, against the same types in one module, which can't hold two
/// types of one name and so calls the other one something else.
struct SafeDIToolLibraryTypeNamesakeTests: ~Copyable {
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
			namesake: "Badge",
			reversed: reversed,
		)
	}

	@Test(arguments: ["(any Badge)?", "Instantiator<Tab>", "SendableInstantiator<Tab>", "LazilyInstantiated<Tab>"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceEmpty_whenAnotherModulesTypeHasTheNameOfThePlacesProtocol(held: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithOpenPlace(ofPublicTypeNamed: $0, held: held) },
			namesake: "Badge",
			reversed: reversed,
		)
	}

	/// `Walls` writes the protocol without its module, as it has no other type of the name, or with it. The app's mock builds the
	/// library inline, where another of the library's types receives what fills the place.
	@Test(arguments: ["Hall", "Doors.Hall"].flatMap { claimed in [Namesake.structure, .protocol, .alias].map { (claimed, $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenThirdModulesTypeMeansTheLibrarysProtocol(claimedBesideNamesake: (claimed: String, namesake: Namesake), reversed: Bool) async throws {
		for place in ["@Instantiated(onlyIfAvailable: true) public let hall: (any Hall)?", "@Instantiated public let hall: any Hall"] {
			for isMocked in [false, true] {
				try await expectSameValuesAsOneModule(
					{ Self.appWithFillInThirdModule(claiming: claimedBesideNamesake.claimed, place: place, namesake: claimedBesideNamesake.namesake, named: $0, isMocked: isMocked) },
					namesake: "Hall",
					spellingRemovedInOneModule: "Doors.",
					reversed: reversed,
				)
			}
		}
	}

	/// The app’s own `Hall` is the library's type under a second name, so the app's type fills the place.
	@Test(arguments: LibrarysTypeAlias.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenAppsTypeAliasOfThePlacesNameStandsForTheLibrarysType(alias: LibrarysTypeAlias, reversed: Bool) async throws {
		for placedType in PlacedType.allCases {
			for (isOptional, isMocked) in [(false, false), (true, false), (false, true), (true, true)] {
				try await expectSameValuesAsOneModule(
					{ Self.appWithTypeAliasOfTheLibrarysType(alias, placedType: placedType, isOptional: isOptional, isMocked: isMocked, named: $0) },
					namesake: "Hall",
					spellingRemovedInOneModule: "Doors.",
					reversed: reversed,
				)
			}
		}
	}

	/// `Walls` claims the place by a type alias of its own, and the app's `Hall` is another type.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenThirdModulesTypeAliasStandsForTheLibrarysProtocol(reversed: Bool) async throws {
		for place in ["@Instantiated(onlyIfAvailable: true) public let hall: (any Hall)?", "@Instantiated public let hall: any Hall"] {
			try await expectSameValuesAsOneModule(
				{ Self.appWithFillInThirdModule(claiming: "Hall", place: place, wallsDeclare: "public typealias \($0 == "Hall" ? "Hall" : "WallsHall") = Doors.Hall", namesake: .structure, named: $0) },
				namesake: "Hall",
				spellingRemovedInOneModule: "Doors.",
				reversed: reversed,
			)
		}
	}

	/// Swift refuses type aliases that stand for each other, so the place keeps its name and Swift's error is what the user reads.
	@Test
	mutating func generate_keepsTheNameOfThePlacesType_whenAppsTypeAliasesStandForEachOther() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.appWithTypeAliasesThatStandForEachOther.modules(reversed: false),
			integration: .swiftPackagePlugin,
			compileVerification: .skipped,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles["App+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Doors)
		import Doors
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_hallOptionalBuilder() -> __safeDI_Doors_Door.__safeDI_HallOptionalCarrier<(any Hall)?> {
		            .init(hall: { Passage(room: nil) })
		        }
		        func __safeDI_door() -> Door {
		            _ = Door.__safeDI_Door_910A8E84553A941D.self // If this line does not compile, add the SafeDI plugin to the target that declares Door.
		            return Door(__safeDI_hallOptionalBuilder: __safeDI_hallOptionalBuilder())
		        }
		        let door: Door = __safeDI_door()
		        self.init(door: door)
		    }
		}
		""")
	}

	/// The module that calls the library, an app or a library itself, has an `@Instantiable` type of the name too, which fills
	/// no place.
	@Test(arguments: PlaceType.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenAppsTypeFulfillsTheProtocolUnderItsModulesName(placeType: PlaceType, reversed: Bool) async throws {
		for (isOptional, isInLibrary) in [(false, false), (true, false), (false, true), (true, true)] {
			try await expectSameValuesAsOneModule(
				{ Self.appWithTypeFulfillingTheProtocolUnderItsModulesName(placeType, isOptional: isOptional, isInLibrary: isInLibrary, namesake: $0) },
				namesake: placeType.outermostName,
				spellingRemovedInOneModule: "Social.",
				reversed: reversed,
			)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsLoop_whenTypeThatFulfillsTheProtocolUnderItsModulesNameHoldsBuilderOfTheLibraryType(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithTypeFulfillingTheProtocolUnderItsModulesName(.protocol, isOptional: true, held: "pageBuilder: Instantiator<Page>", namesake: $0) },
			namesake: "Badge",
			spellingRemovedInOneModule: "Social.",
			reversed: reversed,
		)
	}

	/// A library type's code is made after that of the library types that it reaches, some of them only through a type that is
	/// listed for a protocol under its module's name. Each app holds 24 such rows of types, named so that half of the library
	/// types come before those they reach in the order of names, and half after them.
	@Test(arguments: FulfillerOfProtocolUnderItsModulesName.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEveryPlace_whateverTheNamesOfTheLibraryTypesThatTheListedTypesReach(fulfiller: FulfillerOfProtocolUnderItsModulesName, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithRowsOfLibraryTypes(fulfiller: fulfiller, namesake: $0) },
			namesake: "Hall",
			spellingRemovedInOneModule: "Doors.",
			reversed: reversed,
		)
	}

	@Test
	mutating func generate_throwsSignatureComputedAfterCallersError_whenLibraryTypesAreTakenCallersFirst() async {
		// No input takes them so, since the order is found over what the look-up reads: the test turns the order round.
		await assertThrowsMultiModuleError(inModule: "Homes", diagnostics: { fixtures in
			"""
			\(fixtures["Homes"]!["Homes.swift"]):1:1: error: SafeDI cannot generate the dependency tree of `Porch`: it worked out the generated initializers of `Home`, which build `Porch`, before the one of `Porch` itself. This is a defect in SafeDI; report it with these types’ declarations.
			"""
		}) {
			try await DependencyTreeGenerator.$putsCallersFirstOverride.withValue(true) {
				_ = try await executeSafeDIToolMultiModuleTest(
					modules: Self.app("callers-first", """
					// module: Homes package: Shop
					@Instantiable(generateDependencyTree: true)
					public final class Porch: Instantiable {
						public init() {}
					}
					@Instantiable(generateDependencyTree: true)
					public final class Home: Instantiable {
						public init(porch: Porch) { self.porch = porch }
						@Instantiated public let porch: Porch
					}
					""").modules(reversed: false),
					integration: .moduleInfo,
					filesToDelete: &filesToDelete,
				)
			}
		}
	}

	/// The library's `Door` means its own protocol, which the app's of the name refines, so the app's `Passage` fills it. The
	/// `Step` of another module spells that protocol with its module, and nothing is listed for it so spelled: production gives
	/// `Step` no `hall`, and neither does the mock.
	@Test(arguments: ["Root()", "Root.mock()"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPropertyOfTypeSpelledWithItsModuleEmpty_whenAppsTypeOfTheNameFillsAnotherModulesProperty(openedValues: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ namesake in
				// One module can't hold two protocols of one name, so there `Door` names the one that `Passage` is listed for.
				Self.app("mock-of-type-spelled-with-its-module", openedValues: openedValues, """
				// module: Doors package: Shop
				public protocol Hall {}
				@Instantiable
				public final class Door: Instantiable {
					public init(hall: (any \(namesake))?) { self.hall = hall }
					@Instantiated(onlyIfAvailable: true) public let hall: (any \(namesake))?
				}
				// module: Porches package: Shop
				import Doors
				@Instantiable
				public final class Step: Instantiable {
					public init(hall: (any Doors.Hall)?) { self.hall = hall }
					@Instantiated(onlyIfAvailable: true) public let hall: (any Doors.Hall)?
				}
				// module: App package: Shop
				import Doors
				import Porches
				public protocol \(namesake): Doors.Hall {}
				@Instantiable(fulfillingAdditionalTypes: [(any \(namesake)).self])
				public final class Passage: Instantiable, \(namesake) {
					public init() {}
				}
				@Instantiable(isRoot: true, generateMock: true)
				public final class Root: Instantiable {
					public init(door: Door, step: Step) { self.door = door; self.step = step }
					@Instantiated public let door: Door
					@Instantiated public let step: Step
				}
				""")
			},
			namesake: "Hall",
			spellingRemovedInOneModule: "Doors.",
			reversed: reversed,
		)
	}

	/// The mock of `Door` is called in another package, which can't reach its initializer. The app lists `Passage` for its own
	/// protocol and `Hallway` for the library's; whether `Hallway` is of the app's protocol too decides only what Swift accepts.
	@Test(arguments: ["(any Hall)?", "any Hall"].flatMap { place in ["Hall", "Doors.Hall"].map { (place, $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfPublicMockWithTypeListedForTheLibrarysProtocol_whenAppListsAnotherForItsOwnOfTheName(placeAndHallway: (place: String, protocolOfHallway: String), reversed: Bool) async throws {
		for openedValues in ["Root()", "Root.mock()"] {
			try await expectSameValuesAsOneModule(
				{ namesake in
					Self.app("public-mock-of-door", openedValues: openedValues, """
					// module: Doors package: Doors
					public protocol Hall {}
					@Instantiable(generateDependencyTree: true, generateMock: .public)
					public final class Door: Instantiable {
						init(hall: \(placeAndHallway.place)) { self.hall = hall }
						@Instantiated\(placeAndHallway.place.hasSuffix("?") ? "(onlyIfAvailable: true)" : "") public let hall: \(placeAndHallway.place)
					}
					// module: App package: Shop
					import Doors
					public protocol \(namesake): Doors.Hall {}
					@Instantiable(fulfillingAdditionalTypes: [(any \(namesake)).self])
					public final class Passage: Instantiable, \(namesake) {
						public init() {}
					}
					@Instantiable(fulfillingAdditionalTypes: [(any Doors.Hall).self])
					public final class Hallway: Instantiable, \(placeAndHallway.protocolOfHallway == "Hall" ? namesake : placeAndHallway.protocolOfHallway) {
						public init() {}
					}
					@Instantiable(isRoot: true, generateMock: true)
					public final class Root: Instantiable {
						public init(door: Door) { self.door = door }
						@Instantiated public let door: Door
					}
					""")
				},
				namesake: "Hall",
				spellingRemovedInOneModule: "Doors.",
				reversed: reversed,
			)
		}
	}

	/// `Holder` builds as many types as it declares values that each of them receives, so that a scan of its declarations for
	/// each value would take steps by the square of their number.
	@Test(arguments: [false, true])
	mutating func generate_comparesValuesOfOneLabelInStepsThatGrowWithTheirNumber_whenOneTypeDeclaresAndBuildsEach(isMocked: Bool) async throws {
		var steps = [Int]()
		for count in [8, 16, 32] {
			let numbers = 0..<count
			let app = Self.app("many-values-of-one-name", """
			// module: Doors package: Shop
			public protocol Hall {}
			\(numbers.map { number in
				"""
				@Instantiable
				public final class Door\(number): Instantiable {
					public init(hall\(number): any Hall) { self.hall\(number) = hall\(number) }
					@Received public let hall\(number): any Hall
				}
				"""
			}.joined(separator: "\n"))
			// module: App package: Shop
			import Doors
			protocol Hall: Doors.Hall {}
			@Instantiable(fulfillingAdditionalTypes: [(any Hall).self])
			final class Passage: Instantiable, Hall {
				init() {}
			}
			@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
			public final class Holder: Instantiable {
				init(\(numbers.map { "hall\($0): any Hall, door\($0): Door\($0)" }.joined(separator: ", "))) {
					\(numbers.map { "self.hall\($0) = hall\($0); self.door\($0) = door\($0)" }.joined(separator: "\n\t\t"))
				}
				\(numbers.map { "@Instantiated let hall\($0): any Hall\n\t@Instantiated let door\($0): Door\($0)" }.joined(separator: "\n\t"))
			}
			""")
			let work = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			steps.append(work.recorded.filter { $0.step == .comparingValuesOfOneLabel }.map(\.elementCount).reduce(0, +))
		}
		#expect(steps == (isMocked ? [80, 160, 320] : [40, 80, 160]))
	}

	@Test
	mutating func generate_throwsDependencyCycle_whenTypeThatFulfillsTheProtocolUnderItsModulesNameHoldsTheLibraryType() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:2: error: Dependency cycle: `Page` -> `(any Badge)?` -> `Page`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `page: Page`, `badge: (any Badge)?` to an instantiator.
			\(fixtures["Social"]!["Social.swift"]):6:1: note: `Page` is part of the cycle
			\(fixtures["App"]!["App.swift"]):2:1: note: `Badge` is part of the cycle
			"""
		}) {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: Self.appWithTypeFulfillingTheProtocolUnderItsModulesName(.protocol, isOptional: true, held: "page: Page", namesake: "Badge").modules(reversed: false),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// The other type stands in a file that no `@Instantiable` declaration mentions, so SafeDI knows nothing of it. The libraries’
	/// module is called something else, or as the type itself, which hides the module.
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

	@Test(arguments: TypesNamedAlike.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsBothPlaces_whenNamesOfTwoLibraryTypesDifferOnlyInWhereAnUnderscoreStands(types: TypesNamedAlike, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule({ _ in Self.appWithLibraryTypesNamedAlike(types) }, namesake: nil, reversed: reversed)
	}

	/// The library type stands in an extension of a type, and the type’s own declaration says who may name it.
	@Test(arguments: TypeAroundLibraryType.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenLibraryTypeIsDeclaredInExtensionOfAnotherType(typeAround: TypeAroundLibraryType, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule({ _ in Self.appWithLibraryTypeInExtension(of: typeAround) }, namesake: nil, spellingRemovedInOneModule: "@_spi(Drafts) ", reversed: reversed)
	}

	/// `Walls` can see two modules' public `Hall`, and SafeDI doesn’t read which one its file imports: the place keeps its name,
	/// and Swift refuses the app, which has a `Hall` of its own.
	/// `Walls` declares a protocol of the name of its own, and its `Passage` conforms to that and to the library's, but is
	/// listed only for its own. A type listed for the library's fills the place, and `Passage` does where there is none.
	@Test(arguments: ThirdModulesProtocol.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceWithTypeListedForTheLibrarysProtocolBeforeOneThatConformsToIt_whenThirdModuleDeclaresProtocolOfTheName(thirdModulesProtocol: ThirdModulesProtocol, reversed: Bool) async throws {
		for appsType in AppsTypeOfTheName.allCases {
			for (isOptional, isListedTypeThere) in [(true, false), (true, true), (false, false), (false, true)] {
				for isMocked in [false, true] {
					try await expectSameValuesAsOneModule(
						{ Self.appWithProtocolOfTheNameInThirdModule(thirdModulesProtocol, appsType: appsType, isOptional: isOptional, isListedTypeThere: isListedTypeThere, isMocked: isMocked, named: $0) },
						namesake: "Hall",
						spellingRemovedInOneModule: "Doors.",
						reversed: reversed,
					)
				}
			}
		}
	}

	/// `Passage` is listed for the protocol `Hall` that its own module declares, `Walls` or the app, and declarations somewhere
	/// say in one way or another that it conforms to the library's `Hall` too.
	@Test(arguments: ConformanceToTheLibrarysProtocol.allCases.flatMap { conformance in [false, true].map { (conformance, $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenTypeListedForItsModulesProtocolOfTheNameConformsToTheLibrarysToo(conformanceAndModule: (conformance: ConformanceToTheLibrarysProtocol, isInApp: Bool), reversed: Bool) async throws {
		for isOptional in [false, true] {
			for (hasOwnTree, isMocked) in [(true, false), (true, true), (false, false), (false, true)] {
				try await expectSameValuesAsOneModule(
					{ Self.appWithTypeConformingToTheLibrarysProtocol(conformanceAndModule.conformance, isInApp: conformanceAndModule.isInApp, isOptional: isOptional, hasOwnTree: hasOwnTree, isMocked: isMocked, named: $0) },
					namesake: "Hall",
					spellingRemovedInOneModule: "Doors.",
					reversed: reversed,
				)
			}
		}
	}

	/// The library's types find a value by its label and type, whichever module's type makes it and whatever optional or wrapper
	/// they write around the type.
	@Test(arguments: HallThatIsHanded.allCases.filter { $0 != .appsUnrelatedProtocol }.flatMap { hall in ReceivedHall.allCases.map { (hall, $0) } }.filter { $0 == .appsTypeAlias || $1 != .lazyIfAvailable }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLibrarysTypesTheValue_whenAnotherModuleMeansItsProtocolByNameOrRefinesIt(hallAndReceived: (hall: HallThatIsHanded, received: ReceivedHall), reversed: Bool) async throws {
		for isMadeInLibrary in [false, true] {
			for (hasOwnTree, isMocked) in [(true, false), (true, true), (false, false), (false, true)] {
				try await expectSameValuesAsOneModule(
					{ Self.appHandingHall(hallAndReceived.hall, received: hallAndReceived.received, isMadeInLibrary: isMadeInLibrary, hasOwnTree: hasOwnTree, isMocked: isMocked, named: $0) },
					namesake: "Hall",
					spellingRemovedInOneModule: "Doors.",
					reversed: reversed,
				)
			}
		}
	}

	/// The library's types take no value of the app's protocol where that has nothing to do with theirs, and no
	/// `LazilyInstantiated` of it where it refines theirs. A value received only if available is no silent `nil` then.
	@Test(arguments: ReceivedHall.allCases.map { (HallThatIsHanded.appsUnrelatedProtocol, $0) } + [(HallThatIsHanded.appsProtocol, ReceivedHall.lazyIfAvailable)], [false, true])
	mutating func generate_writesCodeSwiftRefuses_whenAppHandsValueThatIsNoneOfTheLibrarysProtocol(hallAndReceived: (hall: HallThatIsHanded, received: ReceivedHall), hasOwnTree: Bool) async throws {
		for isMocked in [false, true] {
			try await expectSwiftRefusesApp(
				Self.appHandingHall(hallAndReceived.hall, received: hallAndReceived.received, isMadeInLibrary: false, hasOwnTree: hasOwnTree, isMocked: isMocked, named: "Hall"),
				message: hallAndReceived.received == .lazyIfAvailable ? "LazilyInstantiated<any App.Hall>" : "type 'any Hall' does not conform to",
				reversed: false,
			)
		}
	}

	/// The app lists one type for its own protocol and another for the library's of the same name. The library's place gets the
	/// one listed for the library's, and the app's own `hall`, which has the label of the library's, the other one.
	@Test(arguments: [false, true].flatMap { conformsToBoth in [false, true].map { (conformsToBoth, $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsEachPlaceWithTypeListedForItsProtocol_whenAppListsOneForItsOwnAndOneForTheLibrarysOfTheName(conformsToBothAndIsOptional: (conformsToBoth: Bool, isOptional: Bool), reversed: Bool) async throws {
		for (hasOwnTree, isMocked) in [(true, false), (true, true), (false, false), (false, true)] {
			for rootHoldsItsOwn in [false, true] {
				try await expectSameValuesAsOneModule(
					{ Self.appWithTypeListedForEachProtocol(conformsToBoth: conformsToBothAndIsOptional.conformsToBoth, isOptional: conformsToBothAndIsOptional.isOptional, hasOwnTree: hasOwnTree, isMocked: isMocked, rootHoldsItsOwn: rootHoldsItsOwn, named: $0) },
					namesake: "Hall",
					spellingRemovedInOneModule: "Doors.",
					reversed: reversed,
				)
			}
		}
	}

	/// The app lists a type for each of the two protocols, and beside the library's plain `Door`, whose place is open, stands a
	/// type with a tree of its own. The place gets the type that it gets without that type.
	@Test(arguments: TypeWithOwnTreeBesideDoor.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfPlainLibraryType_whenTypeWithOwnTreeStandsBesideItAndAppListsTypeForEachProtocolOfTheName(typeBesideDoor: TypeWithOwnTreeBesideDoor, reversed: Bool) async throws {
		for isOptional in [false, true] {
			for isMocked in [false, true] {
				try await expectSameValuesAsOneModule(
					{ Self.appWithTypeWithOwnTree(typeBesideDoor, isOptional: isOptional, isMocked: isMocked, named: $0) },
					namesake: "Hall",
					spellingRemovedInOneModule: "Doors.",
					reversed: reversed,
				)
			}
		}
	}

	/// `Walls` declares a protocol of the name and lists its type for the library's under the library's name. Nothing in the app
	/// mentions the app's own protocol of the name, so SafeDI doesn't know of it, and the app's mocks, which build `Page` themselves,
	/// find what the code of `Walls` finds.
	@Test(arguments: UnmentionedProtocolOfTheName.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenTypeIsListedUnderTheLibrarysNameAndNothingMentionsTheAppsProtocolOfTheName(appsProtocol: UnmentionedProtocolOfTheName, reversed: Bool) async throws {
		for isOptional in [false, true] {
			for isMocked in [false, true] {
				try await expectSameValuesAsOneModule(
					{ Self.appWithUnmentionedProtocol(appsProtocol, isOptional: isOptional, isMocked: isMocked, named: $0) },
					namesake: "Hall",
					spellingRemovedInOneModule: "Doors.",
					reversed: reversed,
				)
			}
		}
	}

	/// The app lists `Pane` for the protocol under the name of the module that declares it, and the library writes that protocol
	/// without its module. An only-if-available place that got no `Pane` would be a silent `nil`.
	@Test(arguments: AppsWindow.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfProtocolThatModuleBeneathTheLibraryDeclares_whenAppListsTypeForItUnderThatModulesName(appsWindow: AppsWindow, reversed: Bool) async throws {
		for isMocked in [false, true] {
			// Only a library type with a tree of its own leaves a required place open.
			for (hasOwnTree, isOptional) in [(false, true), (true, false), (true, true)] {
				try await expectSameValuesAsOneModule(
					{ Self.appWithWindowOfModuleBeneathTheLibrary(appsWindow, hasOwnTree: hasOwnTree, isOptional: isOptional, isMocked: isMocked, named: $0) },
					namesake: "Window",
					spellingRemovedInOneModule: "Core.",
					reversed: reversed,
				)
			}
		}
	}

	/// The app makes a value of its own class, which has the name of the protocol that the library receives and conforms to it.
	/// The library's `Door` is handed that value, as SafeDI 2.4.6 does, though the types of the two properties only share a name.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLibraryTheValue_whenAppsClassOfTheProtocolsNameConformsToIt(isOptional: Bool, reversed: Bool) async throws {
		for hasOwnTree in [false, true] {
			try await expectSameValuesAsOneModule(
				{ Self.appHandingItsOwnClass(isOptional: isOptional, hasOwnTree: hasOwnTree, protocolNamed: $0) },
				namesake: "Hall",
				spellingRemovedInOneModule: "Doors.",
				reversed: reversed,
			)
		}
	}

	/// Only the app says that `Passage` conforms to the library's protocol, which SafeDI doesn’t read.
	@Test
	mutating func generate_saysWhyTypeFillsPlace_whenItIsListedForAnotherModulesProtocolOfTheName() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.appWithTypeListedForAnotherProtocolOfTheName(conforms: true, isOptional: true, hasOwnTree: true, isMocked: false).modules(reversed: false),
			integration: .swiftPackagePlugin,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles["App+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Doors)
		import Doors
		#endif
		#if canImport(Walls)
		import Walls
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_hallOptionalBuilder() -> __safeDI_Doors_Door.__safeDI_HallOptionalCarrier<__safeDI_Doors_Door.__safeDI_HallOptionalBuilt> {
		            // `hall` of `Door`: `Passage` is listed for another `Hall`, and no type is listed for `Doors.Hall`. If Swift reports that `Passage` doesn’t conform to it, list a type that does, or rename one of the two types.
		            .init(hall: { Passage() })
		        }
		        func __safeDI_door() -> Door {
		            _ = Door.__safeDI_Door_910A8E84553A941D.self // If this line does not compile, add the SafeDI plugin to the target that declares Door.
		            return Door(__safeDI_hallOptionalBuilder: __safeDI_hallOptionalBuilder())
		        }
		        let door: Door = __safeDI_door()
		        self.init(door: door)
		    }
		}
		""")
	}

	/// Nothing says that `Passage` conforms to the library's protocol.
	@Test(arguments: [false, true], [false, true])
	mutating func generate_writesCodeSwiftRefuses_whenTypeListedForAnotherModulesProtocolOfTheNameDoesNotConformToTheLibrarys(isOptional: Bool, hasOwnTree: Bool) async throws {
		for isMocked in [false, true] {
			try await expectSwiftRefusesApp(
				Self.appWithTypeListedForAnotherProtocolOfTheName(conforms: false, isOptional: isOptional, hasOwnTree: hasOwnTree, isMocked: isMocked),
				message: "'Passage'",
				reversed: false,
			)
		}
	}

	/// `Walls` reaches the library's protocol under another path, so its type fills the place.
	@Test(arguments: PathToTheLibrarysProtocol.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenThirdModuleReachesTheLibrarysProtocolUnderAnotherPath(path: PathToTheLibrarysProtocol, reversed: Bool) async throws {
		for isOptional in [false, true] {
			for isMocked in [false, true] {
				try await expectSameValuesAsOneModule(
					{ Self.appWithThirdModuleReachingTheLibrarysProtocol(under: path, isOptional: isOptional, isMocked: isMocked, named: $0) },
					namesake: "Hall",
					spellingRemovedInOneModule: path == .reexported ? "@_exported " : "Doors.",
					reversed: reversed,
				)
			}
		}
	}

	@Test
	mutating func generate_keepsTheNameOfThePlacesType_whenThirdModuleCouldMeanEitherOfTwoTypes() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.appWithFillThatCouldMeanEitherOfTwoTypes.modules(reversed: false),
			integration: .swiftPackagePlugin,
			compileVerification: .skipped,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles["App+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Doors)
		import Doors
		#endif
		#if canImport(Walls)
		import Walls
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_hallOptionalBuilder() -> __safeDI_Doors_Door.__safeDI_HallOptionalCarrier<(any Hall)?> {
		            .init(hall: { Passage() })
		        }
		        func __safeDI_door() -> Door {
		            _ = Door.__safeDI_Door_910A8E84553A941D.self // If this line does not compile, add the SafeDI plugin to the target that declares Door.
		            return Door(__safeDI_hallOptionalBuilder: __safeDI_hallOptionalBuilder())
		        }
		        let door: Door = __safeDI_door()
		        self.init(door: door)
		    }
		}
		""")
	}

	@Test
	mutating func generate_throwsUnfilledPlaceSpelledWithItsModule_whenOnlyAnAppsTypeOfTheProtocolsNameIsThere() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:2: error: No @Instantiable type or extension that module `App` can see fulfills `Social.Badge`, which @Instantiated property `badge: any Badge` instantiates in chain: Root -> Page. `Page` generates its dependency tree in module `Social`, which cannot see one either, so the initializer SafeDI generated for it takes `badgeBuilder`, whose member `badge` builds `badge`, and the root `Root` must fill it. Decorate `Social.Badge`, or an extension of it, with @Instantiable; list `Social.Badge` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it; or, if such a declaration is in another module, make that module one SafeDI reads for this target: add its target to this target’s `dependencies` in `Package.swift`, declare that module with `safedi_swift_library` (or a `safedi_compile` rule) and list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, or give its target `SafeDI.preCompileScript` and list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist.
			\(fixtures["Social"]!["Social.swift"]):5:2: note: `Page` instantiates `badge: any Badge` here.
			"""
		}) {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: Self.appWithTypeOfTheProtocolsNameAlone.modules(reversed: false),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceBeneathActorsLoopEmpty_whenAppsTypeHasTheNameOfItsProtocol(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithPlaceBeneathActorsLoop(namesake: $0) },
			namesake: "Badge",
			reversed: reversed,
		)
	}

	@Test(arguments: HandedValue.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLibraryTheValue_whenTwoImportedModulesHaveTypeOfItsName(value: HandedValue, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appHanding(value, namesake: $0) },
			namesake: "Lamp",
			reversed: reversed,
		)
	}

	/// `Left`'s call of the door stands beneath the mark, and `Right`'s doesn't.
	@Test(arguments: ["root", "room", "shed", "shed with a mark"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachDoorTheMarkAroundIt_whenTwoLibraryTypesBuildTheDoorAndOneStandsBeneathTheMark(right: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ _ in Self.appWithTwoWaysToDoor(right: right) },
			namesake: nil,
			reversed: reversed,
		)
	}

	/// The app's code reads a value beside the call of a library type, in a type that is opened round after round. SafeDI refuses
	/// a lazy value in a `@Sendable` function.
	@Test(arguments: ["Lamp", "LazilyInstantiated<Lamp>", "forwarded"].flatMap { value in ["Page", "Instantiator<Page>", "SendableInstantiator<Page>", "LazilyInstantiated<Page>"].map { (value, $0) } }.filter { $0 != ("LazilyInstantiated<Lamp>", "SendableInstantiator<Page>") }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLibraryTheValueOfItsRound_whenTypeThatCallsItIsOpenedAgain(valueAndPage: (value: String, page: String), reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ _ in Self.appOpeningRoomAgain(value: valueAndPage.value, page: valueAndPage.page) },
			namesake: nil,
			reversed: reversed,
		)
	}

	/// Beside a library call whose function reads a value of the app’s type around it, every call of `Room` hands `nil` for the
	/// lazy value it stands in, some of them from a `@Sendable` function, which can’t capture that value.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesOwnLazyValueNil_whenAnotherLibraryCallReadsTheValueBesideIt(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ _ in Self.appWithLibraryThatReceivesItsOwnLazyValue },
			namesake: nil,
			reversed: reversed,
		)
	}

	/// Generated code names no protocol of the standard library that a type of the app could hide.
	@Test(arguments: Namesake.allCases.flatMap { namesake in ["ExpressibleByNilLiteral", "SendableMetatype", "Swift"].map { (namesake, $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceEmpty_whenAppsOwnTypeHasTheNameOfAProtocolOfTheStandardLibrary(namesakeAndName: (namesake: Namesake, name: String), reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithOpenPlace(namesake: namesakeAndName.namesake, named: $0) },
			namesake: namesakeAndName.name,
			reversed: reversed,
		)
	}

	@Test(arguments: ["ExpressibleByNilLiteral", "SendableMetatype", "Swift"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceEmpty_whenAnotherModulesTypeHasTheNameOfAProtocolOfTheStandardLibrary(name: String, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithOpenPlace(ofPublicTypeNamed: $0, held: "(any Badge)?") },
			namesake: name,
			reversed: reversed,
		)
	}

	/// Two types call the library, so its function takes the value. SafeDI knows both types of the name.
	@Test(arguments: HandedValue.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLibraryEachCallersValue_whenTwoImportedModulesHaveTypeOfItsName(value: HandedValue, reversed: Bool) async throws {
		for declaration in ["public struct", "public final class", "public typealias"] {
			try await expectSameValuesAsOneModule(
				{ Self.appHanding(value, callers: ["Holder", "Shelf"], declaringNamesakeAs: declaration, isNamesakeMentioned: true, namesake: $0) },
				namesake: "Lamp",
				reversed: reversed,
			)
		}
	}

	/// Two types call the library, so its function takes the value, and no `@Instantiable` declaration mentions the other type
	/// of the name, so SafeDI doesn’t know that there is one, as with the types of a framework.
	@Test(arguments: ValuesDeclaration.allCases.flatMap { declaration in [HandedValue.received, .readOnlyIfAvailable].map { (declaration, $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLibraryEachCallersValue_whenModuleHasTypeOfItsNameThatSafeDIDoesNotKnow(declarationAndValue: (declaration: ValuesDeclaration, value: HandedValue), reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appHanding(declarationAndValue.value, declaredAs: declarationAndValue.declaration, callers: ["Holder", "Shelf"], namesake: $0) },
			namesake: declarationAndValue.declaration.importedName,
			reversed: reversed,
		)
	}

	/// `Frame` makes the hall that the library beneath it reads, so the two spell its type alike, whatever the name means in the app.
	@Test(arguments: HallsReader.allCases.flatMap { reader in ["any Hall", "LazilyInstantiated<any Hall>"].map { (reader, $0) } }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLibraryTheValueOfPlainLibraryType_whenAppsTypeAliasOfItsNameStandsForTheLibrarysType(readerAndHeld: (reader: HallsReader, held: String), reversed: Bool) async throws {
		for isBeneathAnotherLibraryType in [false, true] {
			try await expectSameValuesAsOneModule(
				{ Self.appWithHallMadeAboveTheLibrary(readBy: readerAndHeld.reader, heldAs: readerAndHeld.held, isBeneathAnotherLibraryType: isBeneathAnotherLibraryType, appsDeclaration: "public typealias \($0) = Doors.Hall", mentionedAs: "any \($0)") },
				namesake: "Hall",
				spellingRemovedInOneModule: "Doors.",
				reversed: reversed,
			)
		}
	}

	/// The app's code would have to write the library's name for the hall, so the app stops instead of losing the hall silently.
	@Test(arguments: HallsReader.allCases, [false, true])
	mutating func generate_writesCodeSwiftRefuses_whenPlainLibraryTypeMakesLibrarysValueAndAppHasAnotherTypeOfItsName(reader: HallsReader, reversed: Bool) async throws {
		try await expectSwiftRefusesApp(
			Self.appWithHallMadeAboveTheLibrary(readBy: reader, heldAs: "any Hall", isBeneathAnotherLibraryType: false, appsDeclaration: "public struct Hall {}", mentionedAs: "Hall"),
			message: "cannot convert value of type 'Big' to specified type 'Hall'",
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLibraryTheValueFromAbove_whenItsModuleHasTypeAliasOfTheValuesName(isRenamed: Bool, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithLibraryWhoseModuleHasTypeAlias(isRenamed: isRenamed, appsHall: "any Hall", named: $0) },
			namesake: "Hall",
			spellingRemovedInOneModule: "Doors.",
			reversed: reversed,
		)
	}

	@Test
	mutating func generate_throwsUnfulfilledPropertyWithTheSpellingToWrite_whenAppHandsLibraryValueUnderItsModulesName() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Doors"]!["Doors.swift"]):5:2: error: @Received property `hall: any Hall` is not @Instantiated or @Forwarded in chain: Root -> Room -> Door. Did you mean `hall: any Doors.Hall`?
			\(fixtures["Doors"]!["Doors.swift"]):5:29-5:37: fixit: any Doors.Hall
			"""
		}) {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: Self.appWithLibraryWhoseModuleHasTypeAlias(isRenamed: false, appsHall: "any Doors.Hall", named: "Hall").modules(reversed: false),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// `Door`, whose hall `Wall` receives by the app's name for the protocol, keeps the name, and `Big` is found by the module's.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsHallThatAppsTypeReceives_whenItIsListedUnderItsModulesNameAndReceivedByTypeAlias(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithHallReceivedByTypeAlias(named: $0) },
			namesake: "Hall",
			spellingRemovedInOneModule: "Doors.",
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsHandWrittenMockOfLibrarysTypeTheValue_whenAppHasTypeOfTheValuesName(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			{ Self.appWithHandWrittenMockTakingHall(namesake: $0) },
			namesake: "Hall",
			reversed: reversed,
		)
	}

	/// Foundation declares a `Notification` and a `Unit`. `Quiet`’s function captures the value of its one call, so its file
	/// names no type.
	@Test(arguments: ["", "internal "])
	mutating func generate_importsTypesOfParametersByThemselves_onlyInFileWhoseFunctionsTakeThem(level: String) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modulesHandingTypesNamedLikeFoundations(importLevel: level),
			integration: .swiftPackagePlugin,
			filesToDelete: &filesToDelete,
		)

		let header = """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Alerts)
		\(level)import Alerts
		"""
		let otherImports = """

		#endif
		#if canImport(Doors)
		\(level)import Doors
		#endif
		#if canImport(Foundation)
		import Foundation
		#endif
		"""
		let app = output.modules["App"]?.generatedFiles
		#expect(app?["Root+SafeDI.swift"] == header + """

		\(level)import class Alerts.Notification
		\(level)import struct Alerts.Unit
		""" + otherImports + """


		extension Root {
		    public convenience init() {
		        func __safeDI_door(unit: Unit, notification: Notification) -> Door {
		            _ = Door.__safeDI_Door_910A8E84553A941D.self // If this line does not compile, add the SafeDI plugin to the target that declares Door.
		            return Door(__safeDI_hallOptionalBuilder: __safeDI_hallOptionalBuilder(unit: unit, notification: notification))
		        }
		        func __safeDI_hallOptionalBuilder(unit: Unit, notification: Notification) -> __safeDI_Doors_Door.__safeDI_HallOptionalCarrier<__safeDI_Doors_Door.__safeDI_HallOptionalBuilt> {
		            .init(hall: { Passage(unit: unit, notification: notification) })
		        }
		        func __safeDI_room() -> Room {
		            let unit = Unit()
		            let notification = Notification()
		            let door: Door = __safeDI_door(unit: unit, notification: notification)
		            return Room(unit: unit, notification: notification, door: door)
		        }
		        let room: Room = __safeDI_room()
		        func __safeDI_shed() -> Shed {
		            let unit = Unit()
		            let notification = Notification()
		            let door: Door = __safeDI_door(unit: unit, notification: notification)
		            return Shed(unit: unit, notification: notification, door: door)
		        }
		        let shed: Shed = __safeDI_shed()
		        self.init(room: room, shed: shed)
		    }
		}
		""")
		#expect(app?["Quiet+SafeDI.swift"] == header + otherImports + """


		extension Quiet {
		    public convenience init() {
		        let unit = Unit()
		        let notification = Notification()
		        func __safeDI_hallOptionalBuilder() -> __safeDI_Doors_Door.__safeDI_HallOptionalCarrier<__safeDI_Doors_Door.__safeDI_HallOptionalBuilt> {
		            .init(hall: { Passage(unit: unit, notification: notification) })
		        }
		        func __safeDI_door() -> Door {
		            _ = Door.__safeDI_Door_910A8E84553A941D.self // If this line does not compile, add the SafeDI plugin to the target that declares Door.
		            return Door(__safeDI_hallOptionalBuilder: __safeDI_hallOptionalBuilder())
		        }
		        let door: Door = __safeDI_door()
		        self.init(unit: unit, notification: notification, door: door)
		    }
		}
		""")
	}

	// MARK: Private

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

	private mutating func expectSwiftRefusesApp(_ app: LibraryOwnTreeApp, message: String, reversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: app.modules(reversed: reversed),
			integration: .moduleInfo,
			compileVerification: .returningOutcomeOnly,
			filesToDelete: &filesToDelete,
		)

		guard compileVerificationIsEnabled else { return }
		let failure = try #require(output.compilation?.failure)
		#expect(failure.moduleName == "App")
		#expect(failure.standardError.contains(message), "Unexpected compiler output \(failure.standardError)")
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

	/// What the app's own type of the name is.
	enum Namesake: CaseIterable {
		case `class`
		case structure
		case enumeration
		case `protocol`
		case alias
		case nestedInRoot
		case instantiable

		/// The declaration, and an `@Instantiable` type that mentions it: SafeDI records no plain type that none mentions.
		func declaration(named name: String, isMentioned: Bool) -> String {
			let declaration = switch self {
			case .class: "final class \(name) {}"
			case .structure: "struct \(name) {}"
			case .enumeration: "enum \(name) {}"
			case .protocol: "protocol \(name) {}"
			case .alias: "typealias \(name) = Int"
			case .nestedInRoot: ""
			case .instantiable: "@Instantiable\nfinal class \(name): Instantiable {\n\tinit() {}\n}"
			}
			return isMentioned ? """
			\(declaration)
			@Instantiable
			final class Uses: Instantiable {
				init(used: \(self == .protocol ? "(any \(name))" : name)?) { self.used = used }
				@Received(onlyIfAvailable: true) let used: \(self == .protocol ? "(any \(name))" : name)?
			}
			""" : declaration
		}
	}

	private static func appWithOpenPlace(namesake: Namesake, named name: String) -> LibraryOwnTreeApp {
		app("open-place", """
		// module: Social package: Shop
		public protocol Badge {}
		@Instantiable(generateDependencyTree: true)
		public final class Page: Instantiable {
			public init(badge: (any Badge)?) { self.badge = badge }
			@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
		}
		// module: App package: Shop
		import Social
		\(namesake.declaration(named: name, isMentioned: false))
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(page: Page) { self.page = page }
			@Instantiated public let page: Page
			\(namesake == .nestedInRoot ? "struct \(name) {}" : "")
		}
		""")
	}

	private static func appWithOpenPlace(ofPublicTypeNamed name: String, held: String) -> LibraryOwnTreeApp {
		let property = held.contains("Tab") ? "@Instantiated public let tab: \(held)" : "@Instantiated(onlyIfAvailable: true) public let badge: \(held)"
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
		public final class \(name) {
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

	private static func appWithFillInThirdModule(claiming claimed: String, place: String, wallsDeclare declaration: String = "", namesake: Namesake, named name: String, isMocked: Bool = false) -> LibraryOwnTreeApp {
		let placeType = place.contains("?") ? "(any Hall)?" : "any Hall"
		return app(isMocked ? "fill-in-third-module-mocked" : "fill-in-third-module", openedValues: isMocked ? "Root.mock()" : nil, """
		// module: Doors package: Shop
		public protocol Hall {}
		@Instantiable(generateDependencyTree: true)
		public final class Door: Instantiable {
			public init(hall: \(placeType)\(isMocked ? ", nook: Nook" : "")) { self.hall = hall\(isMocked ? "; self.nook = nook" : "") }
			\(place)
			\(isMocked ? "@Instantiated public let nook: Nook" : "")
		}
		\(isMocked ? """
		@Instantiable
		public final class Nook: Instantiable {
			public init(hall: \(placeType)) { self.hall = hall }
			@Received public let hall: \(placeType)
		}
		""" : "")
		// module: Walls package: Shop
		import Doors
		\(declaration)
		@Instantiable(fulfillingAdditionalTypes: [(any \(claimed)).self])
		public final class Passage: Instantiable, \(claimed) {
			public init() {}
		}
		// module: App package: Shop
		import Doors
		import Walls
		\(namesake.declaration(named: name, isMentioned: true))
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(door: Door) { self.door = door }
			@Instantiated public let door: Door
		}
		""")
	}

	/// The access of the protocol that `Walls` declares under the name of the library's, and whether SafeDI knows it from more
	/// than the type that fulfills it.
	enum ThirdModulesProtocol: CaseIterable {
		case `public`
		case `internal`
		case publicAndMentioned
	}

	/// The app's own type of the name.
	enum AppsTypeOfTheName: CaseIterable {
		case none
		case structure
		case structureMentioned
	}

	private static func appWithProtocolOfTheNameInThirdModule(_ thirdModulesProtocol: ThirdModulesProtocol, appsType: AppsTypeOfTheName, isOptional: Bool, isListedTypeThere: Bool, isMocked: Bool, named name: String) -> LibraryOwnTreeApp {
		let placeType = isOptional ? "(any Hall)?" : "any Hall"
		let appsName = name == "Hall" ? "Hall" : "AppsHall"
		return app("protocol-of-the-name-in-third-module", openedValues: isMocked ? "Root.mock()" : nil, """
		// module: Doors package: Shop
		public protocol Hall {}
		@Instantiable(generateDependencyTree: true)
		public final class Door: Instantiable {
			public init(hall: \(placeType)) { self.hall = hall }
			@Instantiated\(isOptional ? "(onlyIfAvailable: true)" : "") public let hall: \(placeType)
		}
		// module: Walls package: Shop
		import Doors
		\(thirdModulesProtocol == .internal ? "" : "public ")protocol \(name) {}
		@Instantiable(fulfillingAdditionalTypes: [(any \(name)).self\(name == "Hall" || isListedTypeThere ? "" : ", (any Hall).self")])
		public final class Passage: Instantiable, \(name), Doors.Hall {
			public init() {}
		}
		\(thirdModulesProtocol == .publicAndMentioned ? """
		@Instantiable
		public final class Wall: Instantiable {
			public init(hall: any \(name)) { self.hall = hall }
			@Received public let hall: any \(name)
		}
		""" : "")
		// module: App package: Shop
		import Doors
		import Walls
		\(appsType == .none ? "" : Namesake.structure.declaration(named: appsName, isMentioned: appsType == .structureMentioned))
		\(isListedTypeThere ? """
		@Instantiable(fulfillingAdditionalTypes: [(any Doors.Hall).self])
		public final class Hallway: Instantiable, Doors.Hall {
			public init() {}
		}
		""" : "")
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(door: Door) { self.door = door }
			@Instantiated public let door: Door
		}
		""")
	}

	/// How declarations say that a `Passage` listed for its own module's protocol of the library's name conforms to the
	/// library's.
	enum ConformanceToTheLibrarysProtocol: CaseIterable {
		case declaration
		case protocolOfTheName
		case protocolOfTheNameInTwoSteps
		case anotherProtocol
		case superclass
		case superclassInTwoSteps
		case typeAlias
		case composition
		case typeAliasOfComposition
		case extensionInTheFile
		case extensionInAnotherFile
		case extensionInTheApp

		/// What the protocol of the name refines, and what `Passage` inherits from beside `Instantiable`.
		func inherited(protocolNamed name: String) -> (byProtocol: String?, byPassage: String) {
			switch self {
			case .declaration: (nil, "\(name), Doors.Hall")
			case .protocolOfTheName: ("Doors.Hall", name)
			case .protocolOfTheNameInTwoSteps: ("Porch", name)
			case .anotherProtocol, .typeAlias: (nil, "\(name), Porch")
			case .superclass, .superclassInTwoSteps: (nil, "Way, \(name)")
			case .composition: (nil, "\(name) & Doors.Hall")
			case .typeAliasOfComposition: (nil, "Porch")
			case .extensionInTheFile, .extensionInAnotherFile, .extensionInTheApp: (nil, name)
			}
		}

		/// The declarations beside `Passage`.
		func declarations(protocolNamed name: String) -> String {
			switch self {
			case .declaration, .protocolOfTheName, .composition, .extensionInTheApp: ""
			case .protocolOfTheNameInTwoSteps, .anotherProtocol: "public protocol Porch: Doors.Hall {}"
			case .superclass: "open class Way: Doors.Hall {\n\tpublic init() {}\n}"
			case .superclassInTwoSteps: "open class Road: Doors.Hall {\n\tpublic init() {}\n}\nopen class Way: Road {}"
			case .typeAlias: "public typealias Porch = Doors.Hall"
			case .typeAliasOfComposition: "public typealias Porch = \(name) & Doors.Hall"
			case .extensionInTheFile: "extension Passage: Doors.Hall {}"
			case .extensionInAnotherFile: "\(beginningOfAnotherFile)\nimport Doors\nextension Passage: Doors.Hall {}"
			}
		}

		var isSuperclass: Bool {
			self == .superclass || self == .superclassInTwoSteps
		}
	}

	private static func appWithTypeConformingToTheLibrarysProtocol(_ conformance: ConformanceToTheLibrarysProtocol, isInApp: Bool, isOptional: Bool, hasOwnTree: Bool, isMocked: Bool, named name: String) -> LibraryOwnTreeApp {
		let placeType = isOptional ? "(any Hall)?" : "any Hall"
		let inherited = conformance.inherited(protocolNamed: name)
		let passage = """
		public protocol \(name)\(inherited.byProtocol.map { ": \($0)" } ?? "") {}
		@Instantiable(fulfillingAdditionalTypes: [(any \(name)).self\(name == "Hall" ? "" : ", (any Hall).self")])
		public final class Passage: \(conformance.isSuperclass ? "\(inherited.byPassage), Instantiable" : "Instantiable, \(inherited.byPassage)") {
			public \(conformance.isSuperclass ? "override " : "")init() {}
		}
		\(conformance.declarations(protocolNamed: name))
		"""
		return app("type-conforming-to-the-library-protocol", openedValues: isMocked ? "Root.mock()" : nil, """
		// module: Doors package: Shop
		public protocol Hall {}
		@Instantiable\(hasOwnTree ? "(generateDependencyTree: true)" : "")
		public final class Door: Instantiable {
			public init(hall: \(placeType)) { self.hall = hall }
			@Instantiated\(isOptional ? "(onlyIfAvailable: true)" : "") public let hall: \(placeType)
		}
		// module: Walls package: Shop
		import Doors
		\(isInApp ? "" : passage)
		// module: App package: Shop
		import Doors
		import Walls
		\(conformance == .extensionInTheApp ? "extension Passage: Doors.Hall {}" : "")
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(door: Door) { self.door = door }
			@Instantiated public let door: Door
		}
		\(isInApp ? passage : "")
		""")
	}

	/// The `Hall` that the library's types receive, as the module of `Passage` means it.
	enum HallThatIsHanded: CaseIterable {
		case appsTypeAlias
		case appsProtocol
		case thirdModulesProtocol
		/// A protocol that doesn't refine the library's.
		case appsUnrelatedProtocol
	}

	/// How the library's types receive the `Hall`.
	enum ReceivedHall: CaseIterable {
		case required
		case ifAvailable
		case lazyIfAvailable
	}

	private static func appHandingHall(_ hall: HallThatIsHanded, received: ReceivedHall, isMadeInLibrary: Bool, hasOwnTree: Bool, isMocked: Bool, named name: String) -> LibraryOwnTreeApp {
		let declaration = switch hall {
		case .appsTypeAlias: "public typealias \(name) = Doors.Hall"
		case .appsProtocol: "public protocol \(name): Doors.Hall {}"
		case .thirdModulesProtocol: "protocol \(name): Doors.Hall {}"
		case .appsUnrelatedProtocol: "public protocol \(name) {}"
		}
		let (madeType, receivedType) = switch received {
		case .required: ("any Hall", "any Hall")
		case .ifAvailable: ("any Hall", "(any Hall)?")
		case .lazyIfAvailable: ("LazilyInstantiated<any Hall>", "LazilyInstantiated<any Hall>?")
		}
		let source = received == .required ? "" : "(onlyIfAvailable: true)"
		// SafeDI makes no lazy value only if available.
		let isLazilyMadeInLibrary = isMadeInLibrary && received == .lazyIfAvailable
		let doorsType = isLazilyMadeInLibrary ? madeType : receivedType
		let passage = """
		\(declaration)
		@Instantiable(fulfillingAdditionalTypes: [(any \(hall == .appsTypeAlias ? "Hall" : name)).self\(name == "Hall" || hall == .appsTypeAlias ? "" : ", (any Hall).self")])
		public final class Passage: Instantiable, \(name) {
			public init() {}
		}
		"""
		return app("handed-hall", openedValues: isMocked ? "Root.mock()" : nil, """
		// module: Doors package: Shop
		public protocol Hall {}
		@Instantiable
		public final class Desk: Instantiable {
			public init(hall: \(receivedType), way: \(receivedType)) { self.hall = hall; self.way = way }
			@Received\(source) public let hall: \(receivedType)
			@Received(fulfilledByDependencyNamed: "hall", ofType: (\(madeType)).self\(received == .required ? "" : ", onlyIfAvailable: true")) public let way: \(receivedType)
		}
		@Instantiable\(hasOwnTree ? "(generateDependencyTree: true)" : "")
		public final class Door: Instantiable {
			public init(hall: \(doorsType), desk: Desk) { self.hall = hall; self.desk = desk }
			@\(isMadeInLibrary ? "Instantiated" : "Received")\(isLazilyMadeInLibrary ? "" : source) public let hall: \(doorsType)
			@Instantiated public let desk: Desk
		}
		// module: Walls package: Shop
		import Doors
		\(hall == .thirdModulesProtocol ? passage : "")
		// module: App package: Shop
		import Doors
		import Walls
		\(hall == .thirdModulesProtocol ? "" : passage)
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(\(isMadeInLibrary ? "" : "hall: \(madeType), ")door: Door) { \(isMadeInLibrary ? "" : "self.hall = hall; ")self.door = door }
			\(isMadeInLibrary ? "" : "@Instantiated public let hall: \(madeType)")
			@Instantiated public let door: Door
		}
		""")
	}

	private static func appWithTypeListedForEachProtocol(conformsToBoth: Bool, isOptional: Bool, hasOwnTree: Bool, isMocked: Bool, rootHoldsItsOwn: Bool, named name: String) -> LibraryOwnTreeApp {
		let placeType = isOptional ? "(any Hall)?" : "any Hall"
		let argument = isOptional ? "(onlyIfAvailable: true)" : ""
		return app("type-listed-for-each-protocol", openedValues: isMocked ? "Root.mock()" : nil, """
		// module: Doors package: Shop
		public protocol Hall {}
		@Instantiable
		public final class Desk: Instantiable {
			public init(hall: \(placeType)) { self.hall = hall }
			@Received\(argument) public let hall: \(placeType)
		}
		@Instantiable\(hasOwnTree ? "(generateDependencyTree: true)" : "")
		public final class Door: Instantiable {
			public init(hall: \(placeType), desk: Desk) { self.hall = hall; self.desk = desk }
			@Instantiated\(argument) public let hall: \(placeType)
			@Instantiated public let desk: Desk
		}
		// module: App package: Shop
		import Doors
		public protocol \(name): Doors.Hall {}
		@Instantiable(fulfillingAdditionalTypes: [(any \(name)).self])
		public final class Passage: Instantiable, \(name) {
			public init() {}
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Doors.Hall).self])
		public final class Hallway: Instantiable, \(conformsToBoth ? name : "Doors.Hall") {
			public init() {}
		}
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(\(rootHoldsItsOwn ? "hall: any \(name), " : "")door: Door) { \(rootHoldsItsOwn ? "self.hall = hall; " : "")self.door = door }
			\(rootHoldsItsOwn ? "@Instantiated public let hall: any \(name)" : "")
			@Instantiated public let door: Door
		}
		""")
	}

	/// The app's own protocol of the name of the library's, which no `@Instantiable` declaration mentions.
	enum UnmentionedProtocolOfTheName: CaseIterable {
		case none
		case refiningTheLibrarys
		case unrelated
	}

	private static func appWithUnmentionedProtocol(_ appsProtocol: UnmentionedProtocolOfTheName, isOptional: Bool, isMocked: Bool, named name: String) -> LibraryOwnTreeApp {
		let placeType = isOptional ? "(any Hall)?" : "any Hall"
		let nameInApp = name == "Hall" ? name : "Apps\(name)"
		let appsDeclaration = switch appsProtocol {
		case .none: ""
		case .refiningTheLibrarys: "public protocol \(nameInApp): Doors.Hall {}"
		case .unrelated: "public protocol \(nameInApp) {}"
		}
		return app("unmentioned-protocol-of-the-name", openedValues: isMocked ? "Root.mock()" : nil, """
		// module: Doors package: Shop
		public protocol Hall {}
		@Instantiable
		public final class Desk: Instantiable {
			public init(hall: \(placeType)) { self.hall = hall }
			@Received\(isOptional ? "(onlyIfAvailable: true)" : "") public let hall: \(placeType)
		}
		@Instantiable
		public final class Door: Instantiable {
			public init(hall: \(placeType), desk: Desk) { self.hall = hall; self.desk = desk }
			@Instantiated\(isOptional ? "(onlyIfAvailable: true)" : "") public let hall: \(placeType)
			@Instantiated public let desk: Desk
		}
		// module: Walls package: Shop
		import Doors
		public protocol \(name) {}
		@Instantiable(fulfillingAdditionalTypes: [(any Doors.Hall).self])
		public final class Passage: Instantiable, Doors.Hall {
			public init() {}
		}
		@Instantiable(generateDependencyTree: true)
		public final class Page: Instantiable {
			public init(door: Door) { self.door = door }
			@Instantiated public let door: Door
		}
		// module: App package: Shop
		import Doors
		import Walls
		\(appsDeclaration)
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(page: Page, door: Door) { self.page = page; self.door = door }
			@Instantiated public let page: Page
			@Instantiated public let door: Door
		}
		""")
	}

	/// What the app declares beside the protocol `Window` of `Core`.
	enum AppsWindow: CaseIterable {
		case none
		/// A protocol of the name that no type is listed for.
		case unlisted
		/// A protocol of the name that a second type is listed for.
		case listed
	}

	private static func appWithWindowOfModuleBeneathTheLibrary(_ appsWindow: AppsWindow, hasOwnTree: Bool, isOptional: Bool, isMocked: Bool, named name: String) -> LibraryOwnTreeApp {
		let placeType = isOptional ? "(any Window)?" : "any Window"
		let appsDeclaration = switch appsWindow {
		case .none: ""
		case .unlisted: "public protocol \(name) {}"
		case .listed: """
			public protocol \(name) {}
			@Instantiable(fulfillingAdditionalTypes: [(any \(name)).self])
			public final class Hatch: Instantiable, \(name) {
				public init() {}
			}
			"""
		}
		return app("window-of-module-beneath-the-library", openedValues: isMocked ? "Root.mock()" : nil, """
		// module: Core package: Shop
		public protocol Window {}
		@Instantiable
		public final class Frame: Instantiable {
			public init() {}
		}
		// module: Homes package: Shop
		import Core
		@Instantiable\(hasOwnTree ? "(generateDependencyTree: true)" : "")
		public final class House: Instantiable {
			public init(window: \(placeType)) { self.window = window }
			@Instantiated\(isOptional ? "(onlyIfAvailable: true)" : "") public let window: \(placeType)
		}
		// module: App package: Shop
		import Core
		import Homes
		\(appsDeclaration)
		@Instantiable(fulfillingAdditionalTypes: [(any Core.Window).self])
		public final class Pane: Instantiable, Core.Window {
			public init() {}
		}
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(house: House, frame: Frame) { self.house = house; self.frame = frame }
			@Instantiated public let house: House
			@Instantiated public let frame: Frame
		}
		""")
	}

	/// One module, where the library's protocol has another name than the class, says that the class is what `Door` receives.
	private static func appHandingItsOwnClass(isOptional: Bool, hasOwnTree: Bool, protocolNamed name: String) -> LibraryOwnTreeApp {
		let receivedType = isOptional ? "(any \(name))?" : "any \(name)"
		let (listedType, madeType) = name == "Hall" ? ("", name) : ("(fulfillingAdditionalTypes: [(any \(name)).self])", "any \(name)")
		return app("handed-class-of-the-protocols-name", """
		// module: Doors package: Shop
		public protocol \(name) {}
		@Instantiable\(hasOwnTree ? "(generateDependencyTree: true)" : "")
		public final class Door: Instantiable {
			public init(hall: \(receivedType)) { self.hall = hall }
			@Received\(isOptional ? "(onlyIfAvailable: true)" : "") public let hall: \(receivedType)
		}
		// module: App package: Shop
		import Doors
		@Instantiable\(listedType)
		public final class Hall: Instantiable, Doors.\(name) {
			public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(hall: \(madeType), door: Door) { self.hall = hall; self.door = door }
			@Instantiated public let hall: \(madeType)
			@Instantiated public let door: Door
		}
		""")
	}

	/// The type with a tree of its own that stands beside `Door`, a library type without one.
	enum TypeWithOwnTreeBesideDoor: CaseIterable {
		case unusedWithoutProperties
		case unusedReceivingHall
		case builtBesideDoor
		case builtByUnusedType
		case unusedMakingDoor
		case makingDoorAndBuiltByUnusedType
		case inAppMakingDoor
	}

	private static func appWithTypeWithOwnTree(_ type: TypeWithOwnTreeBesideDoor, isOptional: Bool, isMocked: Bool, named name: String) -> LibraryOwnTreeApp {
		let placeType = isOptional ? "(any Hall)?" : "any Hall"
		let shedMakesDoor = switch type {
		case .inAppMakingDoor, .makingDoorAndBuiltByUnusedType, .unusedMakingDoor: true
		case .builtBesideDoor, .builtByUnusedType, .unusedReceivingHall, .unusedWithoutProperties: false
		}
		let shedReceivesHall = type != .unusedWithoutProperties && type != .inAppMakingDoor
		let rootHoldsShed = type == .builtBesideDoor || type == .inAppMakingDoor
		let isHeldByUnusedType = type == .builtByUnusedType || type == .makingDoorAndBuiltByUnusedType
		let shed = """
		@Instantiable(generateDependencyTree: true)
		public final class Shed: Instantiable {
			public init(\([shedReceivesHall ? "hall: (any Hall)?" : nil, shedMakesDoor ? "door: Door" : nil].compactMap(\.self).joined(separator: ", "))) {
				\(shedReceivesHall ? "self.hall = hall" : "")
				\(shedMakesDoor ? "self.door = door" : "")
			}
			\(shedReceivesHall ? "@Received(onlyIfAvailable: true) public let hall: (any Hall)?" : "")
			\(shedMakesDoor ? "@Instantiated public let door: Door" : "")
		}
		"""
		return app("type-with-own-tree-beside-door", openedValues: isMocked ? "Root.mock()" : nil, """
		// module: Doors package: Shop
		public protocol Hall {}
		@Instantiable
		public final class Desk: Instantiable {
			public init(hall: \(placeType)) { self.hall = hall }
			@Received\(isOptional ? "(onlyIfAvailable: true)" : "") public let hall: \(placeType)
		}
		@Instantiable
		public final class Door: Instantiable {
			public init(hall: \(placeType), desk: Desk) { self.hall = hall; self.desk = desk }
			@Instantiated\(isOptional ? "(onlyIfAvailable: true)" : "") public let hall: \(placeType)
			@Instantiated public let desk: Desk
		}
		\(type == .inAppMakingDoor ? "" : shed)
		// module: App package: Shop
		import Doors
		public protocol \(name): Doors.Hall {}
		@Instantiable(fulfillingAdditionalTypes: [(any \(name)).self])
		public final class Passage: Instantiable, \(name) {
			public init() {}
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Doors.Hall).self])
		public final class Hallway: Instantiable, Doors.Hall {
			public init() {}
		}
		\(type == .inAppMakingDoor ? shed : "")
		\(isHeldByUnusedType ? "@Instantiable\npublic final class Unused: Instantiable {\n\tpublic init(shed: Shed) { self.shed = shed }\n\t@Instantiated public let shed: Shed\n}" : "")
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(door: Door\(rootHoldsShed ? ", shed: Shed" : "")) { self.door = door\(rootHoldsShed ? "; self.shed = shed" : "") }
			@Instantiated public let door: Door
			\(rootHoldsShed ? "@Instantiated public let shed: Shed" : "")
		}
		""")
	}

	private static func appWithTypeListedForAnotherProtocolOfTheName(conforms: Bool, isOptional: Bool, hasOwnTree: Bool, isMocked: Bool) -> LibraryOwnTreeApp {
		let placeType = isOptional ? "(any Hall)?" : "any Hall"
		return app("type-listed-for-another-protocol-of-the-name", """
		// module: Doors package: Shop
		public protocol Hall {}
		@Instantiable\(hasOwnTree ? "(generateDependencyTree: true)" : "")
		public final class Door: Instantiable {
			public init(hall: \(placeType)) { self.hall = hall }
			@Instantiated\(isOptional ? "(onlyIfAvailable: true)" : "") public let hall: \(placeType)
		}
		// module: Walls package: Shop
		import Doors
		protocol Hall {}
		@Instantiable(fulfillingAdditionalTypes: [(any Hall).self])
		public final class Passage: Instantiable, Hall {
			public init() {}
		}
		// module: App package: Shop
		import Doors
		import Walls
		\(conforms ? "extension Passage: Doors.Hall {}" : "")
		@Instantiable(\(isMocked ? "generateMock" : "isRoot"): true)
		public final class Root: Instantiable {
			public init(door: Door) { self.door = door }
			@Instantiated public let door: Door
		}
		""")
	}

	/// How `Walls` comes to the library's protocol by the bare name.
	enum PathToTheLibrarysProtocol: CaseIterable {
		case typeAlias
		case typeAliasOfInternalAccess
		case reexported
		case conditionallyCompiled
	}

	private static func appWithThirdModuleReachingTheLibrarysProtocol(under path: PathToTheLibrarysProtocol, isOptional: Bool, isMocked: Bool, named name: String) -> LibraryOwnTreeApp {
		let placeType = isOptional ? "(any Hall)?" : "any Hall"
		let declaration = "public protocol Hall {}"
		let (coresProtocol, librarysProtocol, wallsDeclaration) = switch path {
		case .typeAlias: ("", declaration, "public typealias \(name) = Doors.Hall")
		case .typeAliasOfInternalAccess: ("", declaration, "typealias \(name) = Doors.Hall")
		case .reexported: (declaration, "@_exported import Halls", "")
		case .conditionallyCompiled: ("", "#if os(Linux) || os(macOS)\n\(declaration)\n#endif", "")
		}
		return app("library-protocol-under-another-path", openedValues: isMocked ? "Root.mock()" : nil, """
		// module: Halls package: Shop
		\(coresProtocol)
		// module: Doors package: Shop
		\(librarysProtocol)
		@Instantiable(generateDependencyTree: true)
		public final class Door: Instantiable {
			public init(hall: \(placeType)) { self.hall = hall }
			@Instantiated\(isOptional ? "(onlyIfAvailable: true)" : "") public let hall: \(placeType)
		}
		// module: Walls package: Shop
		import Doors
		\(wallsDeclaration)
		@Instantiable(fulfillingAdditionalTypes: [(any Hall).self])
		public final class Passage: Instantiable, Hall {
			public init() {}
		}
		// module: App package: Shop
		import Doors
		import Walls
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(door: Door) { self.door = door }
			@Instantiated public let door: Door
		}
		""")
	}

	/// How the app's type alias leads to the library's type.
	enum LibrarysTypeAlias: CaseIterable {
		case ofTheType
		case ofAnotherAlias
		case ofAnotherModulesAlias
		case ofTheTypeTheLibrarysAliasStandsFor
	}

	/// What the library's place takes.
	enum PlacedType: CaseIterable {
		case `protocol`
		case `class`
		case structure
	}

	private static func appWithTypeAliasOfTheLibrarysType(_ alias: LibrarysTypeAlias, placedType: PlacedType, isOptional: Bool, isMocked: Bool, named name: String) -> LibraryOwnTreeApp {
		let spelledType = placedType == .protocol ? "any Hall" : "Hall"
		let place = isOptional ? "(\(spelledType))?" : spelledType
		func declaration(named name: String) -> String {
			switch placedType {
			case .protocol: "public protocol \(name) {}"
			case .class: "public final class \(name) {\n\tpublic init() {}\n}"
			case .structure: "public struct \(name) {\n\tpublic init() {}\n}"
			}
		}
		let modulesBeneath = switch alias {
		case .ofTheType, .ofAnotherAlias, .ofAnotherModulesAlias: ""
		case .ofTheTypeTheLibrarysAliasStandsFor: "// module: Core package: Shop\n\(declaration(named: "CoreHall"))"
		}
		let librarysDeclaration = switch alias {
		case .ofTheType, .ofAnotherAlias, .ofAnotherModulesAlias: declaration(named: "Hall")
		case .ofTheTypeTheLibrarysAliasStandsFor: "import Core\npublic typealias Hall = CoreHall"
		}
		let modulesBetween = switch alias {
		case .ofTheType, .ofAnotherAlias, .ofTheTypeTheLibrarysAliasStandsFor: ""
		case .ofAnotherModulesAlias: "// module: Lobby package: Shop\nimport Doors\npublic typealias LobbyHall = Doors.Hall"
		}
		let appsDeclaration = switch alias {
		case .ofTheType: "public typealias \(name) = Doors.Hall"
		case .ofAnotherAlias: "public typealias DoorsHall = Doors.Hall\npublic typealias \(name) = DoorsHall"
		case .ofAnotherModulesAlias: "import Lobby\npublic typealias \(name) = LobbyHall"
		case .ofTheTypeTheLibrarysAliasStandsFor: "import Core\npublic typealias \(name) = CoreHall"
		}
		let fill = switch placedType {
		case .protocol: """
			@Instantiable(fulfillingAdditionalTypes: [(any Hall).self])
			public final class Passage: Instantiable, Hall {
				public init() {}
			}
			"""
		case .class, .structure: """
			@Instantiable
			extension Hall: Instantiable {
				public static func instantiate() -> Hall { Hall() }
			}
			"""
		}
		return app("type-alias-of-the-librarys-type", openedValues: isMocked ? "Root.mock()" : nil, """
		\(modulesBeneath)
		// module: Doors package: Shop
		\(librarysDeclaration)
		@Instantiable(generateDependencyTree: true)
		public final class Door: Instantiable {
			public init(hall: \(place)) { self.hall = hall }
			@Instantiated\(isOptional ? "(onlyIfAvailable: true)" : "") public let hall: \(place)
		}
		\(modulesBetween)
		// module: App package: Shop
		import Doors
		\(appsDeclaration)
		\(fill)
		@Instantiable
		public final class Uses: Instantiable {
			public init(used: (\(spelledType))?) { self.used = used }
			@Received(onlyIfAvailable: true) let used: (\(spelledType))?
		}
		@Instantiable(isRoot: true\(isMocked ? ", generateMock: true" : ""))
		public final class Root: Instantiable {
			public init(door: Door) { self.door = door }
			@Instantiated public let door: Door
		}
		""")
	}

	private static let appWithTypeAliasesThatStandForEachOther = app("type-aliases-that-stand-for-each-other", """
	// module: Doors package: Shop
	public protocol Hall {}
	@Instantiable(generateDependencyTree: true)
	public final class Door: Instantiable {
		public init(hall: (any Hall)?) { self.hall = hall }
		@Instantiated(onlyIfAvailable: true) public let hall: (any Hall)?
	}
	// module: App package: Shop
	import Doors
	typealias Hall = Room
	typealias Room = Hall
	@Instantiable(fulfillingAdditionalTypes: [(any Hall).self])
	public final class Passage: Instantiable, Hall {
		init(room: (any Room)?) { self.room = room }
		@Received(onlyIfAvailable: true) let room: (any Room)?
	}
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(door: Door) { self.door = door }
		@Instantiated public let door: Door
	}
	""")

	/// How the library spells the type of its place.
	enum PlaceType: CaseIterable {
		case `protocol`
		case nestedProtocol
		case composition

		/// The name that the app has a type of too.
		var outermostName: String {
			switch self {
			case .protocol, .composition: "Badge"
			case .nestedProtocol: "Signs"
			}
		}

		/// The type, with `module` before the name that the app has a type of too.
		func spelled(before module: String) -> String {
			switch self {
			case .protocol: "\(module)Badge"
			case .nestedProtocol: "\(module)Signs.Badge"
			case .composition: "\(module)Badge & Pinned"
			}
		}
	}

	/// - Parameters:
	///   - isInLibrary: Whether a library holds the type that fills the place, and calls the library whose place it is.
	///   - held: What the type that fills the place builds.
	private static func appWithTypeFulfillingTheProtocolUnderItsModulesName(_ placeType: PlaceType, isOptional: Bool, isInLibrary: Bool = false, held: String = "ribbon: Ribbon", namesake: String) -> LibraryOwnTreeApp {
		let place = isOptional ? "(any \(placeType.spelled(before: "")))?" : "any \(placeType.spelled(before: ""))"
		let label = held.components(separatedBy: ":")[0]
		return app("fulfills-under-modules-name", """
		// module: Social package: Shop
		public protocol Badge {}
		public protocol Pinned {}
		public enum Signs {
			public protocol Badge {}
		}
		@Instantiable(generateDependencyTree: true)
		public final class Page: Instantiable {
			public init(badge: \(place)) { self.badge = badge }
			@Instantiated\(isOptional ? "(onlyIfAvailable: true)" : "") public let badge: \(place)
		}
		// module: \(isInLibrary ? "Homes" : "App") package: Shop
		import Social
		@Instantiable
		final class \(namesake): Instantiable {
			init() {}
		}
		@Instantiable(fulfillingAdditionalTypes: [(any \(placeType.spelled(before: "Social."))).self])
		final class Emblem: Instantiable, \(placeType.spelled(before: "Social.")) {
			init(\(held)) { self.\(label) = \(label) }
			@Instantiated let \(held)
		}
		@Instantiable
		final class Ribbon: Instantiable {
			init() {}
		}
		@Instantiable(\(isInLibrary ? "generateDependencyTree: true" : "isRoot: true"))
		public final class \(isInLibrary ? "Home" : "Root"): Instantiable {
			public init(page: Page) { self.page = page }
			@Instantiated public let page: Page
		}
		\(isInLibrary ? """
		// module: App package: Shop
		import Homes
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(home: Home) { self.home = home }
			@Instantiated public let home: Home
		}
		""" : "")
		""")
	}

	/// What the type is that is listed for the library's protocol under its module's name.
	enum FulfillerOfProtocolUnderItsModulesName: CaseIterable {
		case buildsLibraryType
		case isLibraryType
		case opensTheLibraryTypeWhosePlaceItFillsAgain
	}

	private static func appWithRowsOfLibraryTypes(fulfiller: FulfillerOfProtocolUnderItsModulesName, namesake: String) -> LibraryOwnTreeApp {
		let letters = "ABCDEFGHIJKLMNOPQRSTUVWX".map(String.init)
		return app("rows-of-library-types", """
		// module: Doors package: Shop
		\(letters.map { row in
			"""
			public protocol Hall\(row) {}
			@Instantiable(generateDependencyTree: true)
			public final class Door\(row): Instantiable {
				public init(hall: (any Hall\(row))?) { self.hall = hall }
				@Instantiated(onlyIfAvailable: true) public let hall: (any Hall\(row))?
			}
			"""
		}.joined(separator: "\n"))
		// module: Aisles package: Shop
		import Doors
		\(letters.map { row in
			let aisle = "\(row)Aisle"
			let (attributes, held) = switch fulfiller {
			case .buildsLibraryType: ("", "bench: MiddleBench\(row)")
			case .isLibraryType: ("generateDependencyTree: true, ", "bench: MiddleBench\(row)")
			case .opensTheLibraryTypeWhosePlaceItFillsAgain: ("generateDependencyTree: true, ", "aisleBuilder: Instantiator<\(aisle)>")
			}
			let label = held.components(separatedBy: ":")[0]
			return """
			@Instantiable
			public final class \(namesake)\(row): Instantiable {
				public init() {}
			}
			@Instantiable(generateDependencyTree: true)
			public final class \(aisle): Instantiable {
				public init(door: Door\(row)) { self.door = door }
				@Instantiated public let door: Door\(row)
			}
			@Instantiable(generateDependencyTree: true)
			public final class MiddleBench\(row): Instantiable {
				public init() {}
			}
			@Instantiable(\(attributes)fulfillingAdditionalTypes: [(any Doors.Hall\(row)).self])
			public final class MiddlePassage\(row): Instantiable, Doors.Hall\(row) {
				public init(\(held)) { self.\(label) = \(label) }
				@Instantiated public let \(held)
			}
			"""
		}.joined(separator: "\n"))
		// module: App package: Shop
		import Aisles
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(\(letters.map { "aisle\($0): \($0)Aisle" }.joined(separator: ", "))) {
				\(letters.map { "self.aisle\($0) = aisle\($0)" }.joined(separator: "\n\t\t"))
			}
			\(letters.map { "@Instantiated public let aisle\($0): \($0)Aisle" }.joined(separator: "\n\t"))
		}
		""")
	}

	private static let appWithFillThatCouldMeanEitherOfTwoTypes = app("either-of-two-types", """
	// module: Doors package: Shop
	public protocol Hall {}
	@Instantiable(generateDependencyTree: true)
	public final class Door: Instantiable {
		public init(hall: (any Hall)?) { self.hall = hall }
		@Instantiated(onlyIfAvailable: true) public let hall: (any Hall)?
	}
	// module: Floors package: Shop
	public protocol Hall {}
	@Instantiable
	public final class Floor: Instantiable {
		public init(hall: (any Hall)?) { self.hall = hall }
		@Received(onlyIfAvailable: true) public let hall: (any Hall)?
	}
	// module: Walls package: Shop
	import Doors
	@Instantiable(fulfillingAdditionalTypes: [(any Hall).self])
	public final class Passage: Instantiable, Hall {
		public init() {}
	}
	// module: App package: Shop
	import Doors
	import Walls
	struct Hall {}
	@Instantiable
	final class Uses: Instantiable {
		init(used: Hall?) { self.used = used }
		@Received(onlyIfAvailable: true) let used: Hall?
	}
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(door: Door) { self.door = door }
		@Instantiated public let door: Door
	}
	""")

	private static let appWithTypeOfTheProtocolsNameAlone = app("type-of-the-name-alone", """
	// module: Social package: Shop
	public protocol Badge {}
	@Instantiable(generateDependencyTree: true)
	public final class Page: Instantiable {
		public init(badge: any Badge) { self.badge = badge }
		@Instantiated public let badge: any Badge
	}
	// module: App package: Shop
	import Social
	@Instantiable
	final class Badge: Instantiable {
		init() {}
	}
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(page: Page) { self.page = page }
		@Instantiated public let page: Page
	}
	""")

	private static func appWithLibrariesThatFillEachOther(moduleOfBlock: String, namesake: String, ofProtocol isProtocol: Bool, isInLibrary: Bool) -> LibraryOwnTreeApp {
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

	private static func appWithPlaceBeneathActorsLoop(namesake: String) -> LibraryOwnTreeApp {
		app("place-beneath-actors-loop", openedValues: "Root().street.page.list.itemBuilder.instantiate(Token())", """
		// module: Lists package: Shop
		public protocol Item: Sendable {}
		public final class Token: Sendable {
			public init() {}
		}
		@Instantiable(generateDependencyTree: true)
		public final class List: Instantiable, @unchecked Sendable {
			public init(itemBuilder: SendableErasedInstantiator<Token, any Item>) { self.itemBuilder = itemBuilder }
			@Instantiated(fulfilledByType: "Row") public let itemBuilder: SendableErasedInstantiator<Token, any Item>
		}
		// module: Rows package: Shop
		import Lists
		public protocol Label: Sendable {}
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Item).self])
		public final class Row: Instantiable, Item, @unchecked Sendable {
			public init(token: Token, label: any Label) { self.token = token; self.label = label }
			@Forwarded public let token: Token
			@Instantiated public let label: any Label
		}
		// module: Social package: Shop
		import Lists
		import Rows
		public protocol Badge: Sendable {}
		@Instantiable
		actor Sheet: Instantiable {
			init(badge: (any Badge)?, againBuilder: Instantiator<Sheet>) { self.badge = badge; self.againBuilder = againBuilder }
			@Instantiated(onlyIfAvailable: true) let badge: (any Badge)?
			@Instantiated let againBuilder: Instantiator<Sheet>
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Label).self])
		public final class Tab: Instantiable, Label, @unchecked Sendable {
			init(sheet: Sheet) { self.sheet = sheet }
			@Instantiated let sheet: Sheet
		}
		@Instantiable(generateDependencyTree: true)
		public final class Page: Instantiable, @unchecked Sendable {
			public init(list: List) { self.list = list }
			@Instantiated public let list: List
		}
		// module: Streets package: Shop
		import Social
		@Instantiable
		final class Leaf: Instantiable, Sendable {
			init() {}
		}
		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable, @unchecked Sendable {
			init(page: Page, sheet: Leaf) { self.page = page; self.sheet = sheet }
			@Instantiated public let page: Page
			@Instantiated let sheet: Leaf
		}
		// module: App package: Shop
		import Streets
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(street: Street) { self.street = street }
			@Instantiated public let street: Street
		}
		@Instantiable
		final class \(namesake): Instantiable, Sendable {
			init() {}
		}
		""")
	}

	/// How the lamp that `Holder` makes gets to the library. Where a builder makes the lamp, or a type between the two
	/// builds the page, the app doesn’t compile, as on SafeDI 2.4.6: its code names the lamp’s type.
	enum HandedValue: CaseIterable {
		case received
		case readOnlyIfAvailable
		case readByFill
		case besideBuilder
		case besideSendableBuilder
	}

	/// How `Social` declares the lamp.
	enum ValuesDeclaration: CaseIterable {
		case `class`
		case structure
		case actor
		case nested
		case besideTypeNamedLikeItsModule

		/// What a file imports the lamp by, which is the outermost type of a nested one.
		var importedName: String {
			self == .nested ? "Lamps" : "Lamp"
		}

		var typeName: String {
			self == .nested ? "Lamps.Lamp" : "Lamp"
		}

		var source: String {
			let keywords = switch self {
			case .class, .nested, .besideTypeNamedLikeItsModule: "final class"
			case .structure: "struct"
			case .actor: "actor"
			}
			let lamp = """
			@Instantiable
			public \(keywords) Lamp: Instantiable, Sendable {
				public init() {}
			}
			"""
			return switch self {
			case .class, .structure, .actor: lamp
			case .nested: "public enum Lamps {\n\(lamp)\n}"
			case .besideTypeNamedLikeItsModule: lamp + "\npublic struct Social {}"
			}
		}
	}

	/// `Social`, which the app imports, has the lamp, and `Shades`, which it imports too, a public type named `namesake`, whose
	/// initializer takes an argument. No code of the app writes the name.
	private static func appHanding(_ value: HandedValue, declaredAs valuesDeclaration: ValuesDeclaration = .class, callers: [String] = ["Holder"], declaringNamesakeAs declaration: String = "public struct", isNamesakeMentioned: Bool = false, namesake: String) -> LibraryOwnTreeApp {
		let lamp = valuesDeclaration.typeName
		let pageProperty: String? = switch value {
		case .received, .besideBuilder, .besideSendableBuilder: "@Received public let lamp: \(lamp)"
		case .readOnlyIfAvailable: "@Received(onlyIfAvailable: true) public let lamp: \(lamp)?"
		case .readByFill: nil
		}
		let pageType = pageProperty?.components(separatedBy: "let lamp: ").last
		let held = switch value {
		case .besideBuilder: "Instantiator<Page>"
		case .besideSendableBuilder: "SendableInstantiator<Page>"
		case .received, .readOnlyIfAvailable, .readByFill: "Page"
		}
		return app(callers.count == 1 ? "value-of-shared-name" : "value-of-shared-name-from-two-types", """
		// module: Social package: Shop
		public protocol Badge: Sendable {}
		\(valuesDeclaration.source)
		@Instantiable(generateDependencyTree: true)
		public final class Page: Instantiable {
			public init(\(pageType.map { "lamp: \($0), " } ?? "")badge: (any Badge)?) { \(pageType == nil ? "" : "self.lamp = lamp; ")self.badge = badge }
			\(pageProperty ?? "")
			@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
		}
		// module: Holders package: Shop
		import Social
		\(callers.map { caller in """
		@Instantiable
		public final class \(caller): Instantiable {
			public init(lamp: \(lamp), held: \(held)) { self.lamp = lamp; self.held = held }
			@Instantiated public let lamp: \(lamp)
			@Instantiated public let held: \(held)
		}
		""" }.joined(separator: "\n"))
		@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
		public final class Pin: Instantiable, Badge, Sendable {
			public init(lamp: \(lamp)?) { self.lamp = lamp }
			@Received(onlyIfAvailable: true) public let lamp: \(lamp)?
		}
		// module: Shades package: Shop
		\(declaration) \(namesake)\(declaration.hasSuffix("typealias") ? " = Int" : " {\n\tpublic init(name: String) {}\n}")
		@Instantiable
		public final class Shade: Instantiable {
			public init(\(isNamesakeMentioned ? "tint: \(namesake)?" : "")) {\(isNamesakeMentioned ? " self.tint = tint " : "")}
			\(isNamesakeMentioned ? "@Received(onlyIfAvailable: true) public let tint: \(namesake)?" : "")
		}
		// module: App package: Shop
		import Holders
		import Shades
		import Social
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(\(callers.map { "\($0.lowercased()): \($0), " }.joined())shade: Shade) { \(callers.map { "self.\($0.lowercased()) = \($0.lowercased()); " }.joined())self.shade = shade }
			\(callers.map { "@Instantiated public let \($0.lowercased()): \($0)" }.joined(separator: "\n\t"))
			@Instantiated public let shade: Shade
		}
		""")
	}

	/// How `Door`, which a library's tree builds, reads the hall made above the library.
	enum HallsReader: CaseIterable {
		case onlyIfAvailable
		case lazyOnlyIfAvailable
		case renamed

		var property: String {
			switch self {
			case .onlyIfAvailable: "@Received(onlyIfAvailable: true) public let hall: (any Hall)?"
			case .lazyOnlyIfAvailable: "@Received(onlyIfAvailable: true) public let hall: LazilyInstantiated<any Hall>?"
			case .renamed: "@Received(fulfilledByDependencyNamed: \"hall\", ofType: (any Hall).self, onlyIfAvailable: true) public let hallway: (any Hall)?"
			}
		}

		var parameter: String {
			property.components(separatedBy: "public let ")[1]
		}

		var label: String {
			parameter.components(separatedBy: ":")[0]
		}
	}

	/// The app builds `Frame`, which makes the hall, and `Room`'s tree, or that of `House` above it, takes it from there.
	private static func appWithHallMadeAboveTheLibrary(readBy reader: HallsReader, heldAs held: String, isBeneathAnotherLibraryType: Bool, appsDeclaration: String, mentionedAs mentioned: String) -> LibraryOwnTreeApp {
		app("hall-made-above-the-library", """
		// module: Doors package: Shop
		public protocol Hall {}
		@Instantiable(fulfillingAdditionalTypes: [(any Hall).self])
		public final class Big: Instantiable, Hall {
			public init() {}
		}
		@Instantiable
		public final class Door: Instantiable {
			public init(\(reader.parameter)) { self.\(reader.label) = \(reader.label) }
			\(reader.property)
		}
		@Instantiable(generateDependencyTree: true)
		public final class Room: Instantiable {
			public init(door: Door) { self.door = door }
			@Instantiated public let door: Door
		}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable {
			public init(room: Room) { self.room = room }
			@Instantiated public let room: Room
		}
		@Instantiable
		public final class Frame: Instantiable {
			public init(hall: \(held), held: \(isBeneathAnotherLibraryType ? "House" : "Room")) { self.hall = hall; self.held = held }
			@Instantiated public let hall: \(held)
			@Instantiated public let held: \(isBeneathAnotherLibraryType ? "House" : "Room")
		}
		// module: App package: Shop
		import Doors
		\(appsDeclaration)
		@Instantiable
		public final class Uses: Instantiable {
			public init(used: (\(mentioned))?) { self.used = used }
			@Received(onlyIfAvailable: true) public let used: (\(mentioned))?
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(frame: Frame) { self.frame = frame }
			@Instantiated public let frame: Frame
		}
		""")
	}

	/// `Room`'s module calls the hall of `Doors` by a type alias of its name too, and the app makes the hall.
	private static func appWithLibraryWhoseModuleHasTypeAlias(isRenamed: Bool, appsHall: String, named name: String) -> LibraryOwnTreeApp {
		app("library-with-a-type-alias-of-the-name", """
		// module: Doors package: Shop
		public protocol Hall {}
		@Instantiable
		public final class Door: Instantiable {
			public init(\(isRenamed ? "hallway" : "hall"): any Hall) { self.\(isRenamed ? "hallway" : "hall") = \(isRenamed ? "hallway" : "hall") }
			\(isRenamed ? "@Received(fulfilledByDependencyNamed: \"hall\", ofType: (any Hall).self) public let hallway" : "@Received public let hall"): any Hall
		}
		// module: Walls package: Shop
		import Doors
		public typealias \(name) = Doors.Hall
		@Instantiable
		public final class Uses: Instantiable {
			public init(used: (any \(name))?) { self.used = used }
			@Received(onlyIfAvailable: true) public let used: (any \(name))?
		}
		@Instantiable(generateDependencyTree: true)
		public final class Room: Instantiable {
			public init(door: Door, uses: Uses) { self.door = door; self.uses = uses }
			@Instantiated public let door: Door
			@Instantiated public let uses: Uses
		}
		// module: App package: Shop
		import Doors
		import Walls
		@Instantiable(fulfillingAdditionalTypes: [(\(appsHall)).self])
		public final class Big: Instantiable, Doors.Hall {
			public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(hall: \(appsHall), room: Room) { self.hall = hall; self.room = room }
			@Instantiated public let hall: \(appsHall)
			@Instantiated public let room: Room
		}
		""")
	}

	private static func appWithHallReceivedByTypeAlias(named name: String) -> LibraryOwnTreeApp {
		app("hall-received-by-type-alias", """
		// module: Doors package: Shop
		public protocol Hall {}
		public protocol Panel {}
		@Instantiable
		public final class Door: Instantiable {
			public init(hall: any Hall, panel: any Panel) { self.hall = hall; self.panel = panel }
			@Instantiated public let hall: any Hall
			@Instantiated public let panel: any Panel
		}
		@Instantiable(generateDependencyTree: true)
		public final class Room: Instantiable {
			public init(name: String?) { self.name = name }
			@Received(onlyIfAvailable: true) public let name: String?
		}
		// module: App package: Shop
		import Doors
		public typealias \(name) = Doors.Hall
		@Instantiable(fulfillingAdditionalTypes: [(any Doors.Hall).self])
		public final class Big: Instantiable, Doors.Hall {
			public init() {}
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Panel).self])
		public final class Wall: Instantiable, Panel {
			public init(hall: any Hall) { self.hall = hall }
			@Received public let hall: any Hall
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(door: Door, room: Room) { self.door = door; self.room = room }
			@Instantiated public let door: Door
			@Instantiated public let room: Room
		}
		""")
	}

	private static func appWithHandWrittenMockTakingHall(namesake: String) -> LibraryOwnTreeApp {
		app("hand-written-mock-taking-a-hall", openedValues: "Root.mock()", """
		// module: Doors package: Shop
		public protocol Hall {}
		@Instantiable(fulfillingAdditionalTypes: [(any Hall).self])
		public final class Big: Instantiable, Hall {
			public init() {}
		}
		@Instantiable
		public final class Door: Instantiable {
			public init(hall: any Hall) { self.hall = hall }
			@Received public let hall: any Hall
			#if DEBUG
			public static func mock(hall: any Hall) -> Door { Door(hall: hall) }
			#endif
		}
		@Instantiable
		public final class Frame: Instantiable {
			public init(hall: any Hall, door: Door) { self.hall = hall; self.door = door }
			@Instantiated public let hall: any Hall
			@Instantiated public let door: Door
		}
		// module: App package: Shop
		import Doors
		public struct \(namesake) {}
		@Instantiable
		public final class Uses: Instantiable {
			public init(used: \(namesake)?) { self.used = used }
			@Received(onlyIfAvailable: true) public let used: \(namesake)?
		}
		@Instantiable(isRoot: true, generateMock: true)
		public final class Root: Instantiable {
			public init(frame: Frame) { self.frame = frame }
			@Instantiated public let frame: Frame
		}
		""")
	}

	/// `Root` calls `Door` from two types, and `Quiet` from one. `Clock`, in a file of its own, imports Foundation.
	private static func modulesHandingTypesNamedLikeFoundations(importLevel: String) -> [ModuleFixture] {
		func caller(_ name: String, isRoot: Bool = false) -> String {
			"""
			@Instantiable\(isRoot ? "(isRoot: true)" : "")
			final class \(name): Instantiable {
				init(unit: Unit, notification: Notification, door: Door) { self.unit = unit; self.notification = notification; self.door = door }
				@Instantiated let unit: Unit
				@Instantiated let notification: Notification
				@Instantiated let door: Door
			}
			"""
		}
		let imports = "\(importLevel)import Alerts\n\(importLevel)import Doors\n"
		return [
			ModuleFixture(
				name: "Alerts",
				packageName: "Shop",
				swiftFileContent: [
					"""
					@Instantiable
					public final class Notification: Instantiable {
						public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Unit: Instantiable {
						public init() {}
					}
					""",
				],
			),
			ModuleFixture(
				name: "Doors",
				packageName: "Shop",
				swiftFileContent: [
					"""
					public protocol Hall {}
					@Instantiable(generateDependencyTree: true)
					public final class Door: Instantiable {
						public init(hall: (any Hall)?) { self.hall = hall }
						@Instantiated(onlyIfAvailable: true) public let hall: (any Hall)?
					}
					""",
				],
			),
			ModuleFixture(
				name: "App",
				packageName: "Shop",
				swiftFileContentByFilePath: [
					"Root.swift": imports + """
					@Instantiable(isRoot: true)
					final class Root: Instantiable {
						init(room: Room, shed: Shed) { self.room = room; self.shed = shed }
						@Instantiated let room: Room
						@Instantiated let shed: Shed
					}
					\(caller("Room"))
					\(caller("Shed"))
					@Instantiable(fulfillingAdditionalTypes: [(any Hall).self])
					final class Passage: Instantiable, Hall {
						init(unit: Unit, notification: Notification) { self.unit = unit; self.notification = notification }
						@Received let unit: Unit
						@Received let notification: Notification
					}
					""",
					"Quiet.swift": imports + caller("Quiet", isRoot: true),
					"Clock.swift": """
					import Foundation
					@Instantiable
					final class Clock: Instantiable {
						init(start: Date) { self.start = start }
						@Forwarded let start: Date
					}
					""",
				],
				dependencies: ["Alerts", "Doors"],
			),
		]
	}

	private static func appWithTwoWaysToDoor(right: String) -> LibraryOwnTreeApp {
		let rootHolds = switch right {
		case "root": "right: Right"
		case "room": nil as String?
		default: "shed: Shed"
		}
		func properties(_ properties: [String]) -> String {
			"public init(\(properties.joined(separator: ", "))) { \(properties.map { $0.components(separatedBy: ":")[0] }.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }\n\t" + properties.map { "@Instantiated public let \($0)" }.joined(separator: "\n\t")
		}
		return app("two-ways-to-door", """
		// module: Doors package: Shop
		public protocol Handle {}
		@Instantiable(generateDependencyTree: true)
		public final class Door: Instantiable {
			public init(handle: (any Handle)?) { self.handle = handle }
			@Instantiated(onlyIfAvailable: true) public let handle: (any Handle)?
		}
		@Instantiable(generateDependencyTree: true)
		public final class Left: Instantiable {
			\(properties(["door: Door"]))
		}
		@Instantiable(generateDependencyTree: true)
		public final class Right: Instantiable {
			\(properties(["door: Door"]))
		}
		// module: App package: Shop
		import Doors
		@Instantiable
		public final class Mark: Instantiable {
			public init() {}
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Handle).self])
		public final class Knob: Instantiable, Handle {
			public init(mark: Mark?) { self.mark = mark }
			@Received(onlyIfAvailable: true) public let mark: Mark?
		}
		@Instantiable
		public final class Room: Instantiable {
			\(properties(["mark: Mark", "left: Left"] + (right == "room" ? ["right: Right"] : [])))
		}
		@Instantiable
		public final class Shed: Instantiable {
			\(properties((right == "shed with a mark" ? ["mark: Mark"] : []) + ["right: Right"]))
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			\(properties(["room: Room"] + (rootHolds.map { [$0] } ?? [])))
		}
		""")
	}

	private static func appOpeningRoomAgain(value: String, page: String) -> LibraryOwnTreeApp {
		let isForwarded = value == "forwarded"
		let lamp = isForwarded ? "Lamp" : value
		let pageValue = page.contains("<") ? (page.hasPrefix("Lazily") ? "room.page.instance" : "room.page.instantiate()") : "room.page"
		let argument = isForwarded ? "Lamp()" : ""
		return app("room-opened-again", openedValues: """
		{ () -> [Any] in
			var room = Root().roomBuilder.instantiate(\(argument))
			var rounds = [Any]()
			for _ in 0..<3 {
				rounds += [room, \(pageValue), \(pageValue)]
				room = room.nextBuilder.instantiate(\(argument))
			}
			return rounds
		}()
		""", """
		// module: Social package: Shop
		public protocol Badge: Sendable {}
		@Instantiable
		public final class Lamp: Instantiable, Sendable {
			public init() {}
		}
		@Instantiable(generateDependencyTree: true)
		public final class Page: Instantiable {
			public init(badge: (any Badge)?) { self.badge = badge }
			@Instantiated(onlyIfAvailable: true) public let badge: (any Badge)?
		}
		// module: App package: Shop
		import Social
		@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
		public final class Pin: Instantiable, Badge, @unchecked Sendable {
			public init(lamp: \(lamp)) { self.lamp = lamp }
			@Received public let lamp: \(lamp)
		}
		@Instantiable
		public final class Room: Instantiable {
			public init(lamp: \(lamp), page: \(page), nextBuilder: Instantiator<Room>) { self.lamp = lamp; self.page = page; self.nextBuilder = nextBuilder }
			\(isForwarded ? "@Forwarded" : "@Instantiated") public let lamp: \(lamp)
			@Instantiated public let page: \(page)
			@Instantiated public let nextBuilder: Instantiator<Room>
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(roomBuilder: Instantiator<Room>) { self.roomBuilder = roomBuilder }
			@Instantiated public let roomBuilder: Instantiator<Room>
		}
		""")
	}

	/// `Shelf`’s call reads `Nook`’s `lamp`. `Room` receives the lazy value that the root holds it in, and so do the types that
	/// fill its places.
	private static var appWithLibraryThatReceivesItsOwnLazyValue: LibraryOwnTreeApp {
		app("own-lazy-value-beside-library-call", openedValues: """
		{ () -> [Any] in
			let root = Root()
			let view = root.room.instance.view.instance as! Window
			let screen = root.room.instance.screenBuilder.instantiate() as! Panel
			return [root, view, view.nextBuilder.instantiate(), screen, screen.nextBuilder.instantiate()]
		}()
		""", """
		// module: Library package: Shop
		public protocol View: Sendable {}
		public protocol Screen: Sendable {}
		public protocol Sill {}
		@Instantiable
		public final class Lamp: Instantiable {
			public init() {}
		}
		@Instantiable(generateDependencyTree: true)
		public final class Shelf: Instantiable {
			public init(lamp: Lamp, sill: (any Sill)?) { self.lamp = lamp; self.sill = sill }
			@Received public let lamp: Lamp
			@Instantiated(onlyIfAvailable: true) public let sill: (any Sill)?
		}
		@Instantiable(generateDependencyTree: true)
		public final class Room: Instantiable, @unchecked Sendable {
			public init(room: LazilyInstantiated<Room>?, view: SendableLazilyInstantiated<any View>, screenBuilder: ErasedInstantiator<(), any Screen>) { self.room = room; self.view = view; self.screenBuilder = screenBuilder }
			@Received(onlyIfAvailable: true) public let room: LazilyInstantiated<Room>?
			@Instantiated public let view: SendableLazilyInstantiated<any View>
			@Instantiated(fulfilledByType: "Panel") public let screenBuilder: ErasedInstantiator<(), any Screen>
		}
		// module: App package: Shop
		import Library
		@Instantiable
		public final class Reader: Instantiable, @unchecked Sendable {
			public init(room: LazilyInstantiated<Room>?) { self.room = room }
			@Received(onlyIfAvailable: true) public let room: LazilyInstantiated<Room>?
		}
		@Instantiable(fulfillingAdditionalTypes: [(any View).self])
		public final class Window: Instantiable, View, @unchecked Sendable {
			public init(reader: Reader, nextBuilder: SendableInstantiator<Room>) { self.reader = reader; self.nextBuilder = nextBuilder }
			@Instantiated public let reader: Reader
			@Instantiated public let nextBuilder: SendableInstantiator<Room>
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Screen).self])
		public final class Panel: Instantiable, Screen, @unchecked Sendable {
			public init(reader: Reader, nextBuilder: Instantiator<Room>) { self.reader = reader; self.nextBuilder = nextBuilder }
			@Instantiated public let reader: Reader
			@Instantiated public let nextBuilder: Instantiator<Room>
		}
		@Instantiable
		public final class Nook: Instantiable {
			public init(lamp: Lamp, shelf: Shelf) { self.lamp = lamp; self.shelf = shelf }
			@Instantiated public let lamp: Lamp
			@Instantiated public let shelf: Shelf
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(room: LazilyInstantiated<Room>, nook: Nook) { self.room = room; self.nook = nook }
			@Instantiated public let room: LazilyInstantiated<Room>
			@Instantiated public let nook: Nook
		}
		""")
	}
}
