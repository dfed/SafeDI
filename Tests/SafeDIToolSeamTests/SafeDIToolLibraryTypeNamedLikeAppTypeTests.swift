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
	@Test(arguments: OwnType.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenAppTypeOfLibraryProtocolsNameFulfillsIt(ownType: OwnType) async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfDoor(ownType: ownType, isOneModule: $0) }, probe: "Root()")
	}

	/// `Shelf` reads the value as the app’s `Den` and hands it to the library’s `Door`, so one function takes a value that the
	/// app’s type and the library’s type of the name both read. A further library’s `Rug` may read the same value, and writes
	/// the protocol as the app writes its own type, without `any`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenOneFunctionHandsValueToAppTypeAndLibraryType(isReadByFurtherLibrary: Bool) async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfShelf(isOneModule: $0, isReadByFurtherLibrary: isReadByFurtherLibrary) }, probe: "Root()")
	}

	/// A second library declares a protocol of the name too.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenTwoLibrariesAndAppDeclareTypeOfOneName() async throws {
		try await expectSameValuesAsOneModule(
			text: { isOneModule in
				(isOneModule ? "" : """
				// module: Sites package: shop
				public protocol Den {}
				@Instantiable
				public final class Gate: Instantiable {
					public init() {}
				}

				""") + Self.textOfDoor(ownType: .class, isOneModule: isOneModule, importsSites: !isOneModule)
			},
			probe: "Root()",
		)
	}

	/// The library generates the initializer of `Screen`, which takes the `Den` that its `Door` receives and a builder of the
	/// `Badge` that the app fulfills with a type that reads the value too.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibraryInitializerTakesValueOfAppTypesName() async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfScreen(isOneModule: $0) }, probe: "Root()")
	}

	/// The app’s own `Hall` takes one value from its caller, which the app’s `Lamp` receives as the app’s class and the library’s
	/// `Door` as the library’s type of that name. Both modules write the one name, and in either order of `Hall`’s builders it’s
	/// the app’s class.
	@Test(arguments: DenOfHall.all)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenAppTypeTakesOneValueForOwnTypeAndLibraryTypeOfOneName(den: DenOfHall) async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfHall(den, isOneModule: $0) }, probe: "Root()")
	}

	/// The one function that builds the door for `One` and `Two` takes the value as the app’s own type, which the app alone makes.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesAppTypeInFunction_whenAppAloneMakesValueOfLibraryProtocolsName() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.app(text: Self.textOfDoor(ownType: .class, isOneModule: false)).modules(reversed: false),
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

	/// The library’s `Screen` opens itself again and holds the app’s `Den` as `any Den`, its own protocol. No type on the way
	/// makes a `den` of its own, so `Sticker`, which takes the app’s class, gets the app’s value in each round.
	@Test(arguments: [HandsValueOn.insideItsOwnLoop, .insideLoopThroughAnotherType])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibrarysLoopHandsOnAppsValueToReaderOfAppType(handsOn: HandsValueOn) async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfSticker(handsOn: handsOn, isOneModule: $0) }, probe: "Root()")
	}

	/// The app’s `Den` is the library’s protocol by a typealias, so `Sticker` takes the library’s value too. `Hallway` makes a
	/// `den` of its own before it opens the screen again, and `Sticker` gets that one in each later round.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibrarysLoopMakesValueAndAppTypeIsTypealiasOfItsProtocol() async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfSticker(ownType: .typealiasOfProtocol, handsOn: .insideLoopThatMakesItsOwn, isOneModule: $0) }, probe: "Root()")
	}

	/// The protocols are in a module of their own, which holds nothing of SafeDI’s, and SafeDI is told only of the modules that the app
	/// imports, as Bazel lists them.
	@Test(arguments: [HandsValueOn.insideItsOwnLoop, .insideLoopThroughAnotherType])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLoopHandsOnAppsValueAndProtocolsAreInModuleOfTheirOwn(handsOn: HandsValueOn) async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfSticker(handsOn: handsOn, isOneModule: $0, areProtocolsInModuleOfTheirOwn: true) }, probe: "Root()", dependsOnlyOnImports: true)
	}

	/// The same, where the loop makes another `den`, of a type that only a module the app doesn’t list declares.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNamingBothTypes_whenLoopMakesValueOfTypeThatListLacks(reversed: Bool) async throws {
		var app = Self.app(text: Self.textOfSticker(handsOn: .insideLoopThatMakesItsOwn, areProtocolsInModuleOfTheirOwn: true))
		app.dependsOnlyOnImports = true
		let error = try await #require(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let message = try #require("\(error.underlyingError)".split(separator: ": ", maxSplits: 1).last)
		#expect(message == "error: `den: Den` on `Sticker` is this module’s own `Den`, but a type of another module hands it a value of the `Den` that another module declares. Give this module’s `Den` another name and receive the value as that module declares it, or receive a type that holds the value instead.")
	}

	/// A library between opens the loop, and hands the app’s value on as the library’s own type.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenFurtherLibraryOpensLoopThatHandsOnAppsValue() async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfSticker(handsOn: .insideItsOwnLoop, isOneModule: $0, isOpenedByFurtherLibrary: true) }, probe: "Root()", dependsOnlyOnImports: true)
	}

	/// A module that declares a library type of its own takes its own `Den` beneath the loop too: that type opens the loop beside the
	/// app’s root, with a value of its caller, or is all that a library between declares for others, which may leave places to the app.
	@Test(arguments: LibraryTypeOfOwn.allCases, [HandsValueOn.insideItsOwnLoop, .insideLoopThroughAnotherType])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibraryTypeOfModuleThatHasTheNameOpensLoop(openedBy libraryType: LibraryTypeOfOwn, handsOn: HandsValueOn) async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfSticker(handsOn: handsOn, isOneModule: $0, openedByLibraryType: libraryType) }, probe: "Root()")
	}

	/// The same, where the loop makes another `den`.
	@Test(arguments: LibraryTypeOfOwn.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNamingBothTypes_whenLibraryTypeOfModuleThatHasTheNameOpensLoopThatMakesItsOwn(openedBy libraryType: LibraryTypeOfOwn, reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfSticker(handsOn: .insideLoopThatMakesItsOwn, openedByLibraryType: libraryType))
		let error = try await #require(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let message = try #require("\(error.underlyingError)".split(separator: ": ", maxSplits: 1).last)
		#expect(message == "error: `den: Den` on `Sticker` is this module’s own `Den`, but a type of another module hands it a value of the `Den` that `Plans` declares. Give this module’s `Den` another name and receive the value as `Plans` declares it, or receive a type that holds the value instead.")
	}

	/// A library type of the app’s module asks its callers for a `den` that the loop makes of the app’s class. Its initializer would
	/// write `any Den`, which Swift refuses beside that class.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNamingBothTypes_whenLibraryTypeOfModuleThatHasTheNameTakesTheLibrarysValue(reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfHouse)
		let error = try await #require(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let message = try #require("\(error.underlyingError)".split(separator: ": ", maxSplits: 1).last)
		#expect(message == "error: `den: Den?` on `Sticker` is this module’s own `Den`, but a type of another module hands it a value of the `Den` that `Plans` declares. Give this module’s `Den` another name and receive the value as `Plans` declares it, or receive a type that holds the value instead.")
	}

	/// The same, where the library type’s place is handed the loop’s `den` in a struct.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNamingBothTypes_whenLibraryTypeOfModuleThatHasTheNameHandsTheLibrarysValueToItsPlace(reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfHouseWithOpenPlace(builder: "SendableInstantiator", isOneModule: false))
		let error = try await #require(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let message = try #require("\(error.underlyingError)".split(separator: ": ", maxSplits: 1).last)
		#expect(message == "error: `den: Den?` on `Shelf` is this module’s own `Den`, but a type of another module hands it a value of the `Den` that `Plans` declares. Give this module’s `Den` another name and receive the value as `Plans` declares it, or receive a type that holds the value instead.")
	}

	/// Without a `@Sendable` function, the library type’s interface names the app’s class alone.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibraryTypeOfModuleThatHasTheNameHandsItsOwnValueToItsPlace() async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfHouseWithOpenPlace(builder: "Instantiator", isOneModule: $0) }, probe: "Root()")
	}

	/// No type of the app’s module receives a `den`, so its library type `Shop` can only take the library’s value.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNamingTheModulesType_whenInterfaceNamesProtocolThatTypeOfTheModuleHides() async throws {
		let message = try await message(ofErrorFor: """
		// module: Plans package: shop
		public protocol Den {}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable {
			public init(den: (any Den)?) { self.den = den }
			@Received(onlyIfAvailable: true) public let den: (any Den)?
		}
		// module: App package: shop
		import Plans
		@Instantiable
		public final class Den: Instantiable, Plans.Den { public init() {} }
		@Instantiable(generateDependencyTree: true)
		public final class Shop: Instantiable {
			public init(house: House) { self.house = house }
			@Instantiated public let house: House
		}
		""")
		#expect(message == "error: `Shop` needs `den: (any Den)?` from outside, but `App` declares a type named `Den` too, so Swift can’t tell which of the two SafeDI’s generated code means. Give the `Den` of `App` another name, and receive this value as `(any Den)?` wherever a type receives it as that `Den`.")
	}

	/// `Shop` takes `Homes`’ own class, and hands it on. `Street`, whose module sees the protocol and the class, reads both spellings.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNamingTheOtherModulesType_whenInterfaceNamesProtocolThatTypeOfAnotherModuleHides() async throws {
		let message = try await message(ofErrorFor: """
		// module: Plans package: shop
		public protocol Den {}
		public protocol Row {}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable {
			public init(row: (any Row)?) { self.row = row }
			@Instantiated(onlyIfAvailable: true) public let row: (any Row)?
		}
		@Instantiable(generateDependencyTree: true)
		public final class List: Instantiable {
			public init(den: (any Den)?, house: House) {
				self.den = den
				self.house = house
			}
			@Received(onlyIfAvailable: true) public let den: (any Den)?
			@Instantiated public let house: House
		}
		// module: Homes package: shop
		import Plans
		@Instantiable
		public final class Den: Instantiable, Plans.Den { public init() {} }
		@Instantiable(fulfillingAdditionalTypes: [(any Row).self])
		public final class Shelf: Instantiable, Row {
			public init(den: Den?) { self.den = den }
			@Received(onlyIfAvailable: true) public let den: Den?
		}
		@Instantiable(generateDependencyTree: true)
		public final class Shop: Instantiable {
			public init(list: List) { self.list = list }
			@Instantiated public let list: List
		}
		// module: App package: shop
		import Plans
		import Homes
		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable {
			public init(shop: Shop) { self.shop = shop }
			@Instantiated public let shop: Shop
		}
		""")
		#expect(message == "error: `Street` needs `den: (any Den)?` from outside, but `Homes` declares a type named `Den` too, so Swift can’t tell which of the two SafeDI’s generated code means. Give the `Den` of `Homes` another name, and receive this value as `(any Den)?` wherever a type receives it as that `Den`.")
	}

	/// `Street`’s initializer takes `Homes`’ class `Den` in a file that imports `Plans`, which declares a protocol of that name.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenInterfaceNamesTypeThatAnotherModuleHasTheNameOf() async throws {
		try await expectSameValuesAsOneModule(text: Self.textOfStreet, probe: "Root()")
	}

	/// A library that writes its protocol as the app writes its class, without `any`, hands the app’s value on in the same way.
	@Test(arguments: LibraryTypeOfOwn.allCases, [HandsValueOn.insideItsOwnLoop, .insideLoopThroughAnotherType])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLoopOfLibraryThatWritesNoAnyHandsOnAppsValue(openedBy libraryType: LibraryTypeOfOwn, handsOn: HandsValueOn) async throws {
		try await expectSameValuesAsOneModule(text: { Self.text(Self.textOfSticker(handsOn: handsOn, isOneModule: $0, openedByLibraryType: libraryType), libraryWritesAny: false) }, probe: "Root()")
	}

	/// The same library, whose loop makes a `den` of its own, which the app’s class can’t be.
	@Test(arguments: LibraryTypeOfOwn.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNamingBothTypes_whenLoopOfLibraryThatWritesNoAnyMakesItsOwn(openedBy libraryType: LibraryTypeOfOwn, reversed: Bool) async throws {
		let app = Self.app(text: Self.text(Self.textOfSticker(handsOn: .insideLoopThatMakesItsOwn, openedByLibraryType: libraryType), libraryWritesAny: false))
		let error = try await #require(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let message = try #require("\(error.underlyingError)".split(separator: ": ", maxSplits: 1).last)
		#expect(message == "error: `den: Den` on `Sticker` is this module’s own `Den`, but a type of another module hands it a value of the `Den` that `Plans` declares. Give this module’s `Den` another name and receive the value as `Plans` declares it, or receive a type that holds the value instead.")
	}

	/// A library between hands the app’s value on to the looping `Screen` of another library, whose own places then tell of it as the
	/// `Screen`’s parameter. It’s still the app’s value.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibraryBetweenHandsAppsValueToLoopOfAnotherLibrary(screenReceivesItOnlyIfAvailable: Bool, capReceivesIt: Bool) async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfCap(isOneModule: $0, screenReceivesItOnlyIfAvailable: screenReceivesItOnlyIfAvailable, denOfCap: capReceivesIt ? .received : .none) }, probe: "Root()")
	}

	/// The looping `Screen` itself receives no `den`, only the `List` that it builds does, so every place tells of the app’s value as the
	/// `List`’s parameter.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenOnlyLibraryTypeBeneathLoopReceivesAppsValue(readerReceivesItOnlyIfAvailable: Bool) async throws {
		try await expectSameValuesAsOneModule(text: { Self.textOfBadge(isOneModule: $0, readerReceivesItOnlyIfAvailable: readerReceivesItOnlyIfAvailable) }, probe: "Root()")
	}

	/// The same, where the library between makes another `den` above the place that the app fills.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNamingBothTypes_whenLibraryBetweenMakesItsOwnBeneathLoopOfAnotherLibrary(screenReceivesItOnlyIfAvailable: Bool, reversed: Bool) async throws {
		let app = Self.app(text: Self.textOfCap(isOneModule: false, screenReceivesItOnlyIfAvailable: screenReceivesItOnlyIfAvailable, denOfCap: .made))
		let error = try await #require(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let message = try #require("\(error.underlyingError)".split(separator: ": ", maxSplits: 1).last)
		#expect(message == "error: `den: Den?` on `Sticker` is this module’s own `Den`, but a type of another module hands it a value of the `Den` that `Plans` declares. Give this module’s `Den` another name and receive the value as `Plans` declares it, or receive a type that holds the value instead.")
	}

	/// `Shop` hands the app’s value into the loop of another library, and no type of that loop has it, so no place there tells of it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenNoTypeOfAnotherLibrarysLoopReceivesAppsValue(libraryWritesAny: Bool) async throws {
		try await expectSameValuesAsOneModule(text: { Self.text(Self.textOfUntoldList(isOneModule: $0, shelfMakesItsOwn: false), libraryWritesAny: libraryWritesAny) }, probe: "Root()")
	}

	/// The same, where what fills the place that leads back to the loop makes another `den`.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNamingBothTypes_whenTypeOnAnotherLibrarysLoopMakesItsOwnBesideAppsValue(reversed: Bool, libraryWritesAny: Bool) async throws {
		let app = Self.app(text: Self.text(Self.textOfUntoldList(isOneModule: false, shelfMakesItsOwn: true), libraryWritesAny: libraryWritesAny))
		let error = try await #require(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let message = try #require("\(error.underlyingError)".split(separator: ": ", maxSplits: 1).last)
		#expect(message == "error: `den: Den` on `Sticker` is this module’s own `Den`, but a type of another module hands it a value of the `Den` that another module declares. Give this module’s `Den` another name and receive the value as that module declares it, or receive a type that holds the value instead.")
	}

	/// The values of each library type of the app’s module are followed once, so twice the types take twice the steps more.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsValuesInProportionToLibraryTypes_whenAppsModuleDeclaresMoreThatOpenLoop() async throws {
		var steps = [Int]()
		for libraryTypeCount in [2, 4, 8, 16] {
			try await steps.append(stepCount(of: .followingValuesThroughLoops, inTextOfApp: Self.textOfSticker(handsOn: .insideItsOwnLoop, openedByLibraryType: .besideTheRoot, libraryTypeCount: libraryTypeCount), dependsOnlyOnImports: true))
		}
		#expect(steps == [201, 233, 297, 425])
	}

	/// Whether a round of the library’s loop can have another `den` is read once from each place that the loop leads to, so twice
	/// the rooms with a place of their own take twice the steps.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsWhatLoopHandsOnInProportionToItsPlaces_whenRoomsOfLibraryGrow() async throws {
		var steps = [Int]()
		for roomCount in [4, 8, 16, 32] {
			try await steps.append(stepCount(of: .findingLibraryLevelsReachedAgain, inTextOfApp: Self.textOfSticker(handsOn: .insideItsOwnLoop, roomCount: roomCount), dependsOnlyOnImports: true))
		}
		#expect(steps == [34, 58, 106, 202])
	}

	/// Where the library has no loop, each of its places is followed once too.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsValuesInProportionToLibrarysPlaces_whenRoomsOfLibraryWithoutLoopGrow() async throws {
		var steps = [Int]()
		for roomCount in [4, 8, 16, 32] {
			try await steps.append(stepCount(of: .followingValuesThroughLoops, inTextOfApp: Self.textOfSticker(handsOn: .receivedFromTheApp, roomCount: roomCount), dependsOnlyOnImports: true))
		}
		#expect(steps == [239, 411, 755, 1_443])
	}

	/// The library’s `Screen` receives the app’s value as `any Den`, its own protocol, and no loop leads back to it, so the app’s `Sticker` reads the
	/// app’s own.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibraryTypeOutsideLoopReceivesAppsValue(libraryWritesAny: Bool) async throws {
		try await expectSameValuesAsOneModule(text: { Self.text(Self.textOfSticker(handsOn: .receivedFromTheApp, isOneModule: $0), libraryWritesAny: libraryWritesAny) }, probe: "Root()")
	}

	/// A library’s `Home` receives the app’s value and opens `House` in two ways, itself and through what fills its `row`. The app’s `Sticker` takes the
	/// value on both.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibraryTypeThatReceivesAppsValueOpensAnotherInTwoWays(libraryWritesAny: Bool) async throws {
		try await expectSameValuesAsOneModule(text: { Self.text(Self.textOfHome(isOneModule: $0), libraryWritesAny: libraryWritesAny) }, probe: "Root()")
	}

	/// The app’s `Shop`, a library type of its own module, receives the value as the app’s class and opens the library’s loop, whose own parameter has
	/// the library’s type. Nothing fills the loop’s `rug`, so the root’s call of `Shop` tells of the loop’s levels too, and no type reads them there.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenRootOpensLibraryTypeOfItsModuleThatOpensLoopWithEmptyPlace(libraryWritesAny: Bool) async throws {
		try await expectSameValuesAsOneModule(text: { Self.text(Self.textOfShopWithEmptyPlace(isOneModule: $0), libraryWritesAny: libraryWritesAny) }, probe: "Root()")
	}

	/// The library hands on the app’s own value, but the root’s cards stand in more ways than SafeDI follows, so nothing shows that the value is the
	/// app’s everywhere. The code that reads it from the app is made again without that, and the error stands.
	@Test(arguments: [HandsValueOn.insideItsOwnLoop, nil], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNamingBothTypes_whenFollowingAppsValueTakesTooManySteps(handsOn: HandsValueOn?, reversed: Bool) async throws {
		let (text, opened) = if let handsOn {
			(Self.textOfSticker(handsOn: handsOn), "screenBuilder: Instantiator<Screen>")
		} else {
			(Self.textOfHome(isOneModule: false), "shopBuilder: Instantiator<Shop>")
		}
		let cards = ["ace", "king", "queen", "jack", "ten", "nine", "eight", "seven"]
		let app = Self.app(text: """
		\(text.components(separatedBy: "@Instantiable(isRoot: true)")[0])\(SafeDIToolLibraryLoopValuesFollowedTests.table(holding: cards))
		\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Root", isRoot: true, ["@Instantiated let den: Den", "@Instantiated let \(opened)"] + cards.map { "@Instantiated let \($0): Card" } + ["@Instantiated let table: Table"]))
		""")
		let error = try await #require(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		let message = try #require("\(error.underlyingError)".split(separator: ": ", maxSplits: 1).last)
		#expect(message == "error: `den: Den\(handsOn == nil ? "?" : "")` on `Sticker` is this module’s own `Den`, but a type of another module hands it a value of the `Den` that `Plans` declares. Give this module’s `Den` another name and receive the value as `Plans` declares it, or receive a type that holds the value instead.")
	}

	/// The same, where the root also calls a library type whose name another library’s type has, so that SafeDI can’t tell whose code it calls.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNamingBothTypes_whenAppsValueCannotBeFollowedBesideTwoLibraryTypesOfOneName(reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.type
		let text = Self.textOfSticker(handsOn: .insideItsOwnLoop).components(separatedBy: "// module: App package: shop\n")
		var app = Self.app(text: """
		\(text[0])// module: Kit package: shop
		public protocol Banner: AnyObject {}
		// module: Yard package: shop
		import Kit
		\(type("Tower", true, false, nil, nil, ["@Instantiated(onlyIfAvailable: true) let banner: (any Banner)?"]))
		// module: Feature package: shop
		import Yard
		\(type("Gate", true, false, nil, nil, ["@Instantiated let towerBuilder: Instantiator<Tower>"]))
		// module: Top package: shop
		import Feature
		import Kit
		\(type("SaleBanner", false, false, "Banner", "(any Banner)", []))
		\(type("Hall", true, false, nil, nil, ["@Instantiated let gate: Gate"]))
		\(type("Tower", true, false, nil, nil, ["@Instantiated let hall: Hall", "@Instantiated(onlyIfAvailable: true) let banner: (any Banner)?"]))
		// module: App package: shop
		import Top
		\(text[1].components(separatedBy: "@Instantiable(isRoot: true)")[0])\(type("Root", false, true, nil, nil, ["@Instantiated let den: Den", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let tower: Tower"]))
		""")
		app.dependsOnlyOnImports = true
		let error = try await #require(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, modulesBeneath: { $0 }, viewsReferToModules: true, writesModuleProjections: true, filesToDelete: &filesToDelete)
		}
		let message = try #require("\(error.underlyingError)".split(separator: ": ", maxSplits: 1).last)
		#expect(message == "error: `den: Den` on `Sticker` is this module’s own `Den`, but a type of another module hands it a value of the `Den` that `Plans` declares. Give this module’s `Den` another name and receive the value as `Plans` declares it, or receive a type that holds the value instead.")
	}

	/// The library’s `Screen` hands `Sticker` a value that it makes as `any Den`, its own protocol, and `Sticker` takes the app’s
	/// class, which Swift converts it to nowhere. Where a third module declares a type of the name too, the message names no module.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNamingBothTypes_whenLibraryHandsItsOwnTypeToReaderOfAppTypeOfThatName(isDeclaredByThirdModule: Bool) async throws {
		let app = Self.app(text: Self.textOfSticker(handsOn: .insideLoopThatMakesItsOwn, isDeclaredByThirdModule: isDeclaredByThirdModule))
		for (integration, reversed) in MultiModuleIntegration.allCases.flatMap({ integration in [false, true].map { (integration, $0) } }) {
			let error = try await #require(throws: SafeDIToolMultiModuleTestError.self) {
				try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: integration, filesToDelete: &filesToDelete)
			}
			let message = try #require("\(error.underlyingError)".split(separator: ": ", maxSplits: 1).last)
			#expect(message == "error: `den: Den` on `Sticker` is this module’s own `Den`, but a type of another module hands it a value of the `Den` that \(isDeclaredByThirdModule ? "another module" : "`Plans`") declares. Give this module’s `Den` another name and receive the value as \(isDeclaredByThirdModule ? "that module" : "`Plans`") declares it, or receive a type that holds the value instead.")
		}
	}

	/// Each door that a library declares is marked once, whether one library declares the doors or a library each.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_marksHiddenNamesInProportionToTypes_whenLibraryNamesAppTypesNameInEach(isModuleForEach: Bool) async throws {
		var steps = [Int]()
		for doorCount in [4, 8, 16] {
			try await steps.append(stepCount(of: .markingHiddenNames, inTextOfApp: Self.textOfDoors(count: doorCount, isModuleForEach: isModuleForEach), dependsOnlyOnImports: true))
		}
		#expect(steps == [4, 8, 16])
	}

	// MARK: Private

	/// How the library’s `Screen` comes by the value that it hands to what fills its place.
	enum HandsValueOn {
		/// `Screen` opens itself, and the app alone makes the value.
		case insideItsOwnLoop
		/// The same, where a type of the library opens `Screen` again and receives no value.
		case insideLoopThroughAnotherType
		/// That type makes a value of its own, which the screen that it opens then has.
		case insideLoopThatMakesItsOwn
		case receivedFromTheApp
	}

	/// Where the module that declares its own `Den` has a library type that opens the library’s loop.
	enum LibraryTypeOfOwn: CaseIterable {
		case besideTheRoot
		case betweenTheLibraryAndTheApp
		/// As the one between, where the library type leaves two places to the app: one of its own, and the one of the `Screen` that it opens.
		case betweenThemWithPlacesForTheApp
	}

	/// How `Cap`, a type of the library between, has a `den`.
	enum DenOfCap {
		case none
		case received
		case made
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
	private mutating func expectSameValuesAsOneModule(text: (_ isOneModule: Bool) -> String, probe: String, dependsOnlyOnImports: Bool = false) async throws {
		for integration in MultiModuleIntegration.allCases {
			for reversed in [false, true] {
				var files = [URL]()
				defer { filesToDelete += files }
				var app = Self.app(text: text(false))
				app.dependsOnlyOnImports = dependsOnlyOnImports
				try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
					name: "named-like-app-type",
					modules: app.modules(reversed: reversed),
					integration: integration,
					oneModule: Self.app(text: text(true)).oneModule(reversed: reversed),
					probe: probe,
					filesToDelete: &files,
				)
			}
		}
	}

	/// How often `step` is taken while the modules of `text` are generated.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepCount(of step: GenerationWork.Step, inTextOfApp text: String, dependsOnlyOnImports: Bool) async throws -> Int {
		var app = Self.app(text: text)
		app.dependsOnlyOnImports = dependsOnlyOnImports
		let modules = app.modules(reversed: false)
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(0) { $1.step == step ? $0 + $1.elementCount : $0 }
	}

	/// The error, after the place it names, that `text` is refused with.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func message(ofErrorFor text: String) async throws -> String {
		let app = Self.app(text: text)
		let error = try await #require(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		return try String(#require("\(error.underlyingError)".split(separator: ": ", maxSplits: 1).last))
	}

	private static func app(text: String) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: "named-like-app-type", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// `text`, whose library writes `any Den`, or writes its protocol as the app writes its class. In one module, where the protocol is
	/// `Denning`, it stays as it is.
	private static func text(_ text: String, libraryWritesAny: Bool) -> String {
		libraryWritesAny ? text : text.replacingOccurrences(of: #"any Den\b"#, with: "Den", options: .regularExpression)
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

	private static func textOfDoor(ownType: OwnType, isOneModule: Bool, importsSites: Bool = false) -> String {
		let isExistential = switch ownType {
		case .actor, .class, .struct: false
		case .protocol, .typealiasOfProtocol: true
		}
		let den = isOneModule ? "any Denning" : isExistential ? "any Den" : "Den"
		return """
		// module: Plans package: shop
		public protocol \(isOneModule ? "Denning" : "Den") {}
		@Instantiable
		public final class Door: Instantiable {
			public init(den: any \(isOneModule ? "Denning" : "Den")) { self.den = den }
			@Received public let den: any \(isOneModule ? "Denning" : "Den")
		}
		// module: App package: shop
		import Plans
		\(importsSites ? "import Sites" : "")
		\(declarationOfDen(ownType, isOneModule: isOneModule))
		@Instantiable
		public final class One: Instantiable {
			public init(den: \(den), doorBuilder: Instantiator<Door>) {
				self.den = den
				self.doorBuilder = doorBuilder
			}
			@Instantiated public let den: \(den)
			@Instantiated public let doorBuilder: Instantiator<Door>
		}
		@Instantiable
		public final class Two: Instantiable {
			public init(den: \(den), door: Door) {
				self.den = den
				self.door = door
			}
			@Instantiated public let den: \(den)
			@Instantiated public let door: Door
		}
		@Instantiable(isRoot: true)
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

	private static func textOfSticker(ownType: OwnType = .class, handsOn: HandsValueOn, isDeclaredByThirdModule: Bool = false, isOneModule: Bool = false, roomCount: Int = 0, areProtocolsInModuleOfTheirOwn: Bool = false, isOpenedByFurtherLibrary: Bool = false, openedByLibraryType: LibraryTypeOfOwn? = nil, libraryTypeCount: Int = 1) -> String {
		let protocolName = isOneModule ? "Denning" : "Den"
		let libraryDen = "any \(protocolName)"
		let isExistential = switch ownType {
		case .actor, .class, .struct: false
		case .protocol, .typealiasOfProtocol: true
		}
		let den = isOneModule || isExistential ? libraryDen : "Den"
		let (property, typesOfLoop) = switch handsOn {
		case .insideItsOwnLoop:
			((attribute: "@Instantiated", label: "screenBuilder", type: "Instantiator<Screen>"), "")
		case .insideLoopThroughAnotherType:
			((attribute: "@Instantiated", label: "hallway", type: "Hallway"), """
			@Instantiable
			public final class Hallway: Instantiable {
				public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
				@Instantiated public let screenBuilder: Instantiator<Screen>
			}
			""")
		case .insideLoopThatMakesItsOwn:
			((attribute: "@Instantiated", label: "hallway", type: "Hallway"), """
			@Instantiable
			public final class Hallway: Instantiable {
				public init(den: \(libraryDen), screenBuilder: Instantiator<Screen>) {
					self.den = den
					self.screenBuilder = screenBuilder
				}
				@Instantiated(fulfilledByType: "Pit") public let den: \(libraryDen)
				@Instantiated public let screenBuilder: Instantiator<Screen>
			}
			""")
		case .receivedFromTheApp:
			((attribute: "@Received", label: "den", type: libraryDen), "")
		}
		let (isBetween, leavesPlaces) = switch openedByLibraryType {
		case nil, .besideTheRoot: (false, false)
		case .betweenTheLibraryAndTheApp: (true, false)
		case .betweenThemWithPlacesForTheApp: (true, true)
		}
		let pit = handsOn == .insideLoopThatMakesItsOwn ? "@Instantiable\npublic final class Pit: Instantiable, \(protocolName) {\n\tpublic init() {}\n}" : ""
		let opened = isOpenedByFurtherLibrary ? (label: "lobby", type: "Lobby") : (label: "screenBuilder", type: "Instantiator<Screen>")
		// Each room opens the next one, and the screen the first.
		let room = { (index: Int) in
			index < roomCount ? (parameter: ", room: Room\(index)", assignment: "self.room = room", declaration: "@Instantiated public let room: Room\(index)") : (parameter: "", assignment: "", declaration: "")
		}
		return """
		// module: \(areProtocolsInModuleOfTheirOwn ? "Names" : "Plans") package: shop
		public protocol \(protocolName) {}
		public protocol Badge {}
		\(leavesPlaces ? "public protocol Rug {}\npublic protocol Hook {}" : "")
		\(areProtocolsInModuleOfTheirOwn ? "// module: Pits package: shop\nimport Names" : "")
		\(pit)
		\(areProtocolsInModuleOfTheirOwn ? "// module: Plans package: shop\nimport Names\nimport Pits" : "")
		@Instantiable
		public final class Door: Instantiable {
			public init(den: \(libraryDen)) { self.den = den }
			@Received public let den: \(libraryDen)
		}
		\(typesOfLoop)
		\((0..<roomCount).map { index in
			"""
			@Instantiable
			public final class Room\(index): Instantiable {
				public init(badge: any Badge\(room(index + 1).parameter)) {
					self.badge = badge
					\(room(index + 1).assignment)
				}
				@Instantiated public let badge: any Badge
				\(room(index + 1).declaration)
			}
			"""
		}.joined(separator: "\n"))
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable {
			public init(door: Door, badge: any Badge, \(property.label): \(property.type)\(room(0).parameter)\(leavesPlaces ? ", rug: any Rug" : "")) {
				self.door = door
				\(leavesPlaces ? "self.rug = rug" : "")
				self.badge = badge
				\(room(0).assignment)
				self.\(property.label) = \(property.label)
			}
			@Instantiated public let door: Door
			@Instantiated public let badge: any Badge
			\(leavesPlaces ? "@Instantiated public let rug: any Rug" : "")
			\(room(0).declaration)
			\(property.attribute) public let \(property.label): \(property.type)
		}
		\(isDeclaredByThirdModule ? "// module: Sites package: shop\npublic struct Den: Sendable {}\n@Instantiable\npublic final class Site: Instantiable {\n\tpublic init(den: Den) { self.den = den }\n\t@Forwarded public let den: Den\n}" : "")
		\(isOpenedByFurtherLibrary ? """
		// module: Lobbies package: shop
		import Plans
		@Instantiable(generateDependencyTree: true)
		public final class Lobby: Instantiable {
			public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			@Instantiated public let screenBuilder: Instantiator<Screen>
		}
		""" : "")
		// module: \(isBetween ? "Shops" : "App") package: shop
		import Plans
		\(areProtocolsInModuleOfTheirOwn ? "import Names" : "")
		\(isOpenedByFurtherLibrary ? "import Lobbies" : "")
		\(declarationOfDen(ownType, isOneModule: isOneModule).replacingOccurrences(of: "Plans.", with: areProtocolsInModuleOfTheirOwn ? "Names." : "Plans."))
		@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
		public final class Sticker: Instantiable, Badge {
			public init(den: \(den)) { self.den = den }
			@Received public let den: \(den)
		}
		\(openedByLibraryType == .besideTheRoot ? (0..<libraryTypeCount).map { index in
			"""
			@Instantiable(generateDependencyTree: true)
			public final class Shop\(index): Instantiable {
				public init(den: \(den), screenBuilder: Instantiator<Screen>) {
					self.den = den
					self.screenBuilder = screenBuilder
				}
				@Received public let den: \(den)
				@Instantiated public let screenBuilder: Instantiator<Screen>
			}
			"""
		}.joined(separator: "\n") : "")
		@Instantiable(\(isBetween ? "generateDependencyTree" : "isRoot"): true)
		public final class \(isBetween ? "Shop" : "Root"): Instantiable {
			public init(den: \(den), \(opened.label): \(opened.type)\(leavesPlaces ? ", hook: any Hook" : "")) {
				self.den = den
				self.\(opened.label) = \(opened.label)
				\(leavesPlaces ? "self.hook = hook" : "")
			}
			@Instantiated public let den: \(den)
			@Instantiated public let \(opened.label): \(opened.type)
			\(leavesPlaces ? "@Instantiated public let hook: any Hook" : "")
		}
		\(isBetween ? """
		// module: App package: shop
		import Plans
		import Shops
		\(leavesPlaces ? """
		@Instantiable(fulfillingAdditionalTypes: [(any Hook).self])
		public final class Coat: Instantiable, Hook {
			public init() {}
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Rug).self])
		public final class Mat: Instantiable, Rug {
			public init() {}
		}
		""" : "")
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(shop: Shop) { self.shop = shop }
			@Instantiated public let shop: Shop
		}
		""" : "")
		"""
	}

	/// A `Screen` of `Plans` that opens itself through a place, which `Shops` fills, and leaves its own `badge` to the app. Only its `List`
	/// receives the `den`.
	private static func textOfBadge(isOneModule: Bool, readerReceivesItOnlyIfAvailable: Bool) -> String {
		let protocolName = isOneModule ? "Denning" : "Den"
		let den = isOneModule ? "any Denning" : "Den"
		let received = readerReceivesItOnlyIfAvailable ? (attribute: "@Received(onlyIfAvailable: true)", type: isOneModule ? "(any Denning)?" : "Den?") : (attribute: "@Received", type: den)
		return """
		// module: Plans package: shop
		public protocol \(protocolName) {}
		public protocol Badge {}
		public protocol Row {}
		@Instantiable(generateDependencyTree: true)
		public final class List: Instantiable {
			public init(den: any \(protocolName)) { self.den = den }
			@Received public let den: any \(protocolName)
		}
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable {
			public init(badge: any Badge, list: List, rowBuilder: ErasedInstantiator<(), any Row>) {
				self.badge = badge
				self.list = list
				self.rowBuilder = rowBuilder
			}
			@Instantiated public let badge: any Badge
			@Instantiated public let list: List
			@Instantiated(fulfilledByType: "Shelf") public let rowBuilder: ErasedInstantiator<(), any Row>
		}
		// module: Shops package: shop
		import Plans
		@Instantiable(fulfillingAdditionalTypes: [(any Row).self])
		public final class Shelf: Instantiable, Row {
			public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			@Instantiated public let screenBuilder: Instantiator<Screen>
		}
		@Instantiable(generateDependencyTree: true)
		public final class Shop: Instantiable {
			public init(screen: Screen) { self.screen = screen }
			@Instantiated public let screen: Screen
		}
		// module: App package: shop
		import Plans
		import Shops
		\(declarationOfDen(.class, isOneModule: isOneModule))
		@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
		public final class Sticker: Instantiable, Badge {
			public init(den: \(received.type)) { self.den = den }
			\(received.attribute) public let den: \(received.type)
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(den: \(den), shop: Shop) {
				self.den = den
				self.shop = shop
			}
			@Instantiated public let den: \(den)
			@Instantiated public let shop: Shop
		}
		"""
	}

	/// A `Screen` of `Plans` that opens itself through a place, which `Shops`’s `Shelf` fills, and a `List` beneath it, whose `badge` the app fills.
	/// Neither receives the `den` that `Shop` receives. `Shelf` makes another one if `shelfMakesItsOwn`.
	private static func textOfUntoldList(isOneModule: Bool, shelfMakesItsOwn: Bool) -> String {
		let protocolName = isOneModule ? "Denning" : "Den"
		let den = isOneModule ? "any Denning" : "Den"
		return """
		// module: Plans package: shop
		public protocol \(protocolName) {}
		public protocol Badge {}
		public protocol Row {}
		@Instantiable(generateDependencyTree: true)
		public final class List: Instantiable {
			public init(badge: any Badge) { self.badge = badge }
			@Instantiated public let badge: any Badge
		}
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable {
			public init(list: List, rowBuilder: ErasedInstantiator<(), any Row>) {
				self.list = list
				self.rowBuilder = rowBuilder
			}
			@Instantiated public let list: List
			@Instantiated(fulfilledByType: "Shelf") public let rowBuilder: ErasedInstantiator<(), any Row>
		}
		// module: Shops package: shop
		import Plans
		\(shelfMakesItsOwn ? "@Instantiable\npublic final class Pit: Instantiable, \(protocolName) {\n\tpublic init() {}\n}" : "")
		@Instantiable(fulfillingAdditionalTypes: [(any Row).self])
		public final class Shelf: Instantiable, Row {
			public init(screenBuilder: Instantiator<Screen>\(shelfMakesItsOwn ? ", den: any \(protocolName)" : "")) {
				self.screenBuilder = screenBuilder
				\(shelfMakesItsOwn ? "self.den = den" : "")
			}
			@Instantiated public let screenBuilder: Instantiator<Screen>
			\(shelfMakesItsOwn ? "@Instantiated(fulfilledByType: \"Pit\") public let den: any \(protocolName)" : "")
		}
		@Instantiable(generateDependencyTree: true)
		public final class Shop: Instantiable {
			public init(den: any \(protocolName), screen: Screen) {
				self.den = den
				self.screen = screen
			}
			@Received public let den: any \(protocolName)
			@Instantiated public let screen: Screen
		}
		// module: App package: shop
		import Plans
		import Shops
		\(declarationOfDen(.class, isOneModule: isOneModule))
		@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
		public final class Sticker: Instantiable, Badge {
			public init(den: \(den)) { self.den = den }
			@Received public let den: \(den)
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(den: \(den), shop: Shop) {
				self.den = den
				self.shop = shop
			}
			@Instantiated public let den: \(den)
			@Instantiated public let shop: Shop
		}
		"""
	}

	/// A `Screen` of `Plans` that opens itself and has a `rug` that nothing fills, opened by the app’s `Shop`, which the root opens.
	private static func textOfShopWithEmptyPlace(isOneModule: Bool) -> String {
		let protocolName = isOneModule ? "Denning" : "Den"
		let den = isOneModule ? "any Denning" : "Den"
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.type
		return """
		// module: Plans package: shop
		public protocol \(protocolName): Sendable {}
		public protocol Badge: Sendable {}
		public protocol Rug: Sendable {}
		\(type("Door", false, false, nil, nil, ["@Received let den: any \(protocolName)"]))
		\(type("Screen", true, false, nil, nil, ["@Instantiated let door: Door", "@Instantiated let badge: any Badge", "@Instantiated(onlyIfAvailable: true) let rug: (any Rug)?", "@Instantiated let screenBuilder: Instantiator<Screen>"]))
		// module: App package: shop
		import Plans
		\(declarationOfDen(.class, isOneModule: isOneModule))
		\(type("Sticker", false, false, "Badge", "(any Badge)", ["@Received let den: \(den)"]))
		\(type("Shop", true, false, nil, nil, ["@Received let den: \(den)", "@Instantiated let screenBuilder: Instantiator<Screen>"]))
		\(type("Root", false, true, nil, nil, ["@Instantiated let den: \(den)", "@Instantiated let shop: Shop"]))
		"""
	}

	/// A `Home` of `Plans` that receives the `den` and opens `House`, itself and through the `Shelf` of `Shops` in its place. `Shops` fills `House`’s
	/// place with `Cap`, whose `badge` the app fills.
	private static func textOfHome(isOneModule: Bool) -> String {
		let protocolName = isOneModule ? "Denning" : "Den"
		let den = isOneModule ? "any Denning" : "Den"
		let denOfReader = isOneModule ? "(any Denning)?" : "Den?"
		return """
		// module: Plans package: shop
		public protocol \(protocolName): Sendable {}
		public protocol Badge: Sendable {}
		public protocol Row: Sendable {}
		public protocol Lid: Sendable {}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable, Sendable {
			public init(lid: any Lid) { self.lid = lid }
			@Instantiated public let lid: any Lid
		}
		@Instantiable(generateDependencyTree: true)
		public final class Home: Instantiable, Sendable {
			public init(den: (any \(protocolName))?, houseBuilder: SendableInstantiator<House>, row: (any Row)?) {
				self.den = den
				self.houseBuilder = houseBuilder
				self.row = row
			}
			@Received(onlyIfAvailable: true) public let den: (any \(protocolName))?
			@Instantiated public let houseBuilder: SendableInstantiator<House>
			@Instantiated(onlyIfAvailable: true) public let row: (any Row)?
		}
		// module: Shops package: shop
		import Plans
		@Instantiable(fulfillingAdditionalTypes: [(any Lid).self])
		public final class Cap: Instantiable, Lid {
			public init(badge: any Badge) { self.badge = badge }
			@Instantiated public let badge: any Badge
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Row).self])
		public final class Shelf: Instantiable, Row, @unchecked Sendable {
			public init(houseBuilder: Instantiator<House>) { self.houseBuilder = houseBuilder }
			@Instantiated public let houseBuilder: Instantiator<House>
		}
		@Instantiable(generateDependencyTree: true)
		public final class Shop: Instantiable, Sendable {
			public init(home: Home) { self.home = home }
			@Instantiated public let home: Home
		}
		// module: App package: shop
		import Plans
		import Shops
		\(declarationOfDen(.class, isOneModule: isOneModule))
		@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
		public final class Sticker: Instantiable, Badge, Sendable {
			public init(den: \(denOfReader)) { self.den = den }
			@Received(onlyIfAvailable: true) public let den: \(denOfReader)
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(den: \(den), shopBuilder: Instantiator<Shop>) {
				self.den = den
				self.shopBuilder = shopBuilder
			}
			@Instantiated public let den: \(den)
			@Instantiated public let shopBuilder: Instantiator<Shop>
		}
		"""
	}

	/// A `Screen` of `Plans` that opens itself through a place, and a `List` beneath it. `Shops` fills both places, and leaves the `badge` of
	/// what it fills the second with, `Cap`, to the app.
	private static func textOfCap(isOneModule: Bool, screenReceivesItOnlyIfAvailable: Bool, denOfCap: DenOfCap) -> String {
		let protocolName = isOneModule ? "Denning" : "Den"
		let den = isOneModule ? "any Denning" : "Den"
		let denOfReader = isOneModule ? "(any Denning)?" : "Den?"
		let received = screenReceivesItOnlyIfAvailable ? (attribute: "@Received(onlyIfAvailable: true)", type: "(any \(protocolName))?") : (attribute: "@Received", type: "any \(protocolName)")
		let attributeOfCap: String? = switch denOfCap {
		case .none: nil
		case .received: "@Received"
		case .made: "@Instantiated(fulfilledByType: \"Pit\")"
		}
		return """
		// module: Plans package: shop
		public protocol \(protocolName) {}
		public protocol Badge {}
		public protocol Row {}
		public protocol Lid {}
		@Instantiable(generateDependencyTree: true)
		public final class List: Instantiable {
			public init(lid: any Lid) { self.lid = lid }
			@Instantiated public let lid: any Lid
		}
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable {
			public init(den: \(received.type), list: List, rowBuilder: ErasedInstantiator<(), any Row>) {
				self.den = den
				self.list = list
				self.rowBuilder = rowBuilder
			}
			\(received.attribute) public let den: \(received.type)
			@Instantiated public let list: List
			@Instantiated(fulfilledByType: "Shelf") public let rowBuilder: ErasedInstantiator<(), any Row>
		}
		// module: Shops package: shop
		import Plans
		\(denOfCap == .made ? "@Instantiable\npublic final class Pit: Instantiable, \(protocolName) {\n\tpublic init() {}\n}" : "")
		@Instantiable(fulfillingAdditionalTypes: [(any Lid).self])
		public final class Cap: Instantiable, Lid {
			public init(badge: any Badge\(attributeOfCap == nil ? "" : ", den: any \(protocolName)")) {
				self.badge = badge
				\(attributeOfCap == nil ? "" : "self.den = den")
			}
			@Instantiated public let badge: any Badge
			\(attributeOfCap.map { "\($0) public let den: any \(protocolName)" } ?? "")
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Row).self])
		public final class Shelf: Instantiable, Row {
			public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
			@Instantiated public let screenBuilder: Instantiator<Screen>
		}
		@Instantiable(generateDependencyTree: true)
		public final class Shop: Instantiable {
			public init(screen: Screen) { self.screen = screen }
			@Instantiated public let screen: Screen
		}
		// module: App package: shop
		import Plans
		import Shops
		\(declarationOfDen(.class, isOneModule: isOneModule))
		@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
		public final class Sticker: Instantiable, Badge {
			public init(den: \(denOfReader)) { self.den = den }
			@Received(onlyIfAvailable: true) public let den: \(denOfReader)
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(den: \(den), shop: Shop) {
				self.den = den
				self.shop = shop
			}
			@Instantiated public let den: \(den)
			@Instantiated public let shop: Shop
		}
		"""
	}

	/// The app’s `Shelf` makes a `den` and opens the `List` of `Plans`, which hands it on to a further `House`. The app’s own library
	/// type, `Shop`, opens the first `House`, for which nothing makes a `den`.
	private static let textOfHouse = """
	// module: Plans package: shop
	public protocol Den: Sendable {}
	public protocol Row: Sendable {}
	public protocol Badge: Sendable {}
	@Instantiable(generateDependencyTree: true)
	public final class House: Instantiable, Sendable {
		public init(row: any Row, den: (any Den)?) {
			self.row = row
			self.den = den
		}
		@Instantiated public let row: any Row
		@Received(onlyIfAvailable: true) public let den: (any Den)?
	}
	@Instantiable(generateDependencyTree: true)
	public final class List: Instantiable, Sendable {
		public init(badge: any Badge, den: any Den, house: House) {
			self.badge = badge
			self.den = den
			self.house = house
		}
		@Instantiated public let badge: any Badge
		@Received public let den: any Den
		@Instantiated public let house: House
	}
	// module: App package: shop
	import Plans
	@Instantiable
	public final class Den: Instantiable, Plans.Den { public init() {} }
	@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
	public final class Sticker: Instantiable, Badge {
		public init(den: Den?) { self.den = den }
		@Received(onlyIfAvailable: true) public let den: Den?
	}
	@Instantiable(fulfillingAdditionalTypes: [(any Row).self])
	public final class Shelf: Instantiable, Row {
		public init(den: Den, listBuilder: SendableInstantiator<List>) {
			self.den = den
			self.listBuilder = listBuilder
		}
		@Instantiated public let den: Den
		@Instantiated public let listBuilder: SendableInstantiator<List>
	}
	@Instantiable(generateDependencyTree: true)
	public final class Shop: Instantiable {
		public init(house: House) { self.house = house }
		@Instantiated public let house: House
	}
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(shop: Shop) { self.shop = shop }
		@Instantiated public let shop: Shop
	}
	"""

	/// Two library types above each other hand the app’s `den` to a type that fills the place of `House`. A type of `Plans` names the
	/// protocol, so that SafeDI knows of it.
	private static func textOfStreet(isOneModule: Bool) -> String {
		let protocolName = isOneModule ? "Denning" : "Den"
		let den = isOneModule ? "any Denning" : "Den"
		let denOfReader = isOneModule ? "(any Denning)?" : "Den?"
		return """
		// module: Plans package: shop
		public protocol \(protocolName) {}
		public protocol Row {}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable {
			public init(row: any Row) { self.row = row }
			@Instantiated public let row: any Row
		}
		@Instantiable
		public final class Visitor: Instantiable {
			public init(den: any \(protocolName)) { self.den = den }
			@Received public let den: any \(protocolName)
		}
		// module: Homes package: shop
		import Plans
		\(declarationOfDen(.class, isOneModule: isOneModule))
		@Instantiable(fulfillingAdditionalTypes: [(any Row).self])
		public final class Shelf: Instantiable, Row {
			public init(den: \(denOfReader)) { self.den = den }
			@Received(onlyIfAvailable: true) public let den: \(denOfReader)
		}
		@Instantiable(generateDependencyTree: true)
		public final class Shop: Instantiable {
			public init(house: House) { self.house = house }
			@Instantiated public let house: House
		}
		// module: Streets package: shop
		import Plans
		import Homes
		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable {
			public init(shop: Shop) { self.shop = shop }
			@Instantiated public let shop: Shop
		}
		// module: App package: shop
		import Homes
		import Streets
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(den: \(den), street: Street) {
				self.den = den
				self.street = street
			}
			@Instantiated public let den: \(den)
			@Instantiated public let street: Street
		}
		"""
	}

	/// The app’s own library type, `Shop`, makes a `den` and opens the `House` of `Plans`, whose place is filled by a type that leaves a
	/// place to another module and opens the next `House` with `builder`.
	private static func textOfHouseWithOpenPlace(builder: String, isOneModule: Bool) -> String {
		let protocolName = isOneModule ? "Denning" : "Den"
		let den = isOneModule ? "any Denning" : "Den"
		let denOfReader = isOneModule ? "(any Denning)?" : "Den?"
		let isSendable = builder == "SendableInstantiator"
		let sendable = isSendable ? ": Sendable" : ""
		return """
		// module: Plans package: shop
		public protocol \(protocolName)\(sendable) {}
		public protocol Row\(sendable) {}
		public protocol Badge\(sendable) {}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable\(isSendable ? ", Sendable" : "") {
			public init(row: any Row, den: (any \(protocolName))?) {
				self.row = row
				self.den = den
			}
			@Instantiated public let row: any Row
			@Received(onlyIfAvailable: true) public let den: (any \(protocolName))?
		}
		// module: App package: shop
		import Plans
		\(declarationOfDen(.class, isOneModule: isOneModule))
		@Instantiable(fulfillingAdditionalTypes: [(any Row).self])
		public final class Shelf: Instantiable, Row {
			public init(den: \(denOfReader), badge: any Badge, houseBuilder: \(builder)<House>) {
				self.den = den
				self.badge = badge
				self.houseBuilder = houseBuilder
			}
			@Received(onlyIfAvailable: true) public let den: \(denOfReader)
			@Instantiated public let badge: any Badge
			@Instantiated public let houseBuilder: \(builder)<House>
		}
		@Instantiable(generateDependencyTree: true)
		public final class Shop: Instantiable {
			public init(den: \(den), house: House) {
				self.den = den
				self.house = house
			}
			@Instantiated public let den: \(den)
			@Instantiated public let house: House
		}
		// module: Top package: shop
		import Plans
		import App
		@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
		public final class Sticker: Instantiable, Badge { public init() {} }
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(shop: Shop) { self.shop = shop }
			@Instantiated public let shop: Shop
		}
		"""
	}

	private static func textOfShelf(isOneModule: Bool, isReadByFurtherLibrary: Bool) -> String {
		let den = isOneModule ? "any Denning" : "Den"
		return """
		// module: Plans package: shop
		public protocol \(isOneModule ? "Denning" : "Den") {}
		@Instantiable
		public final class Door: Instantiable {
			public init(den: any \(isOneModule ? "Denning" : "Den")) { self.den = den }
			@Received public let den: any \(isOneModule ? "Denning" : "Den")
		}
		\(isReadByFurtherLibrary ? """
		// module: Rugs package: shop
		import Plans
		@Instantiable
		public final class Rug: Instantiable {
			public init(den: \(isOneModule ? "Denning" : "Den")) { self.den = den }
			@Received public let den: \(isOneModule ? "Denning" : "Den")
		}
		""" : "")
		// module: App package: shop
		import Plans
		\(isReadByFurtherLibrary ? "import Rugs" : "")
		\(declarationOfDen(.class, isOneModule: isOneModule))
		@Instantiable
		public final class Shelf: Instantiable {
			public init(den: \(den), doorBuilder: Instantiator<Door>) {
				self.den = den
				self.doorBuilder = doorBuilder
			}
			@Received public let den: \(den)
			@Instantiated public let doorBuilder: Instantiator<Door>
		}
		@Instantiable
		public final class One: Instantiable {
			public init(den: \(den), shelfBuilder: Instantiator<Shelf>) {
				self.den = den
				self.shelfBuilder = shelfBuilder
			}
			@Instantiated public let den: \(den)
			@Instantiated public let shelfBuilder: Instantiator<Shelf>
		}
		@Instantiable
		public final class Two: Instantiable {
			public init(den: \(den), shelf: Shelf\(isReadByFurtherLibrary ? ", rug: Rug" : "")) {
				self.den = den
				self.shelf = shelf
				\(isReadByFurtherLibrary ? "self.rug = rug" : "")
			}
			@Instantiated public let den: \(den)
			@Instantiated public let shelf: Shelf
			\(isReadByFurtherLibrary ? "@Instantiated public let rug: Rug" : "")
		}
		@Instantiable(isRoot: true)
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

	/// What the library’s type of the name is to the app’s class, and how the library’s two types write it.
	struct DenOfHall: CustomTestStringConvertible {
		enum LibraryType: CaseIterable {
			case `class`
			case protocolWithAny
			case protocolWithoutAny
			case protocolWithAnyInOnePlace
		}

		let libraryType: LibraryType
		let isReceivedOnlyIfAvailable: Bool

		static let all = LibraryType.allCases.flatMap { libraryType in
			[false, true].map { DenOfHall(libraryType: libraryType, isReceivedOnlyIfAvailable: $0) }
		}

		var testDescription: String {
			"\(libraryType)\(isReceivedOnlyIfAvailable ? ", only if available" : "")"
		}
	}

	private static func textOfHall(_ value: DenOfHall, isOneModule: Bool) -> String {
		let library = isOneModule ? "Denning" : "Den"
		let inheritedType = isOneModule ? "Denning" : "Plans.Den"
		let (declaration, ownDeclaration, doorDen, windowDen, den) = switch value.libraryType {
		case .class:
			(
				"open class \(library) {\n\tpublic init() {}\n}",
				"@Instantiable\(isOneModule ? "(fulfillingAdditionalTypes: [Denning.self])" : "")\npublic final class Den: \(inheritedType), Instantiable {\n\toverride public init() {}\n}",
				library,
				library,
				library,
			)
		case .protocolWithAny:
			("public protocol \(library) {}", declarationOfDen(.class, isOneModule: isOneModule), "any \(library)", "any \(library)", isOneModule ? "any \(library)" : library)
		case .protocolWithoutAny:
			("public protocol \(library) {}", declarationOfDen(.class, isOneModule: isOneModule), library, library, library)
		case .protocolWithAnyInOnePlace:
			("public protocol \(library) {}", declarationOfDen(.class, isOneModule: isOneModule), "any \(library)", library, library)
		}
		func receive(_ type: String) -> String {
			value.isReceivedOnlyIfAvailable ? "@Received(onlyIfAvailable: true) public let den: (\(type))?" : "@Received public let den: \(type)"
		}
		func parameter(_ type: String) -> String {
			value.isReceivedOnlyIfAvailable ? "(\(type))?" : type
		}
		return """
		// module: Plans package: shop
		\(declaration)
		@Instantiable
		public final class Door: Instantiable {
			public init(den: \(parameter(doorDen))) { self.den = den }
			\(receive(doorDen))
		}
		@Instantiable
		public final class Window: Instantiable {
			public init(den: \(parameter(windowDen)), doorBuilder: Instantiator<Door>) {
				self.den = den
				self.doorBuilder = doorBuilder
			}
			\(receive(windowDen))
			@Instantiated public let doorBuilder: Instantiator<Door>
		}
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable {
			public init(windowBuilder: Instantiator<Window>) { self.windowBuilder = windowBuilder }
			@Instantiated public let windowBuilder: Instantiator<Window>
		}
		// module: App package: shop
		import Plans
		\(ownDeclaration)
		@Instantiable
		public final class Lamp: Instantiable {
			public init(den: \(parameter(den))) { self.den = den }
			\(receive(den))
		}
		@Instantiable(generateDependencyTree: true)
		public final class Hall: Instantiable {
			public init(lampBuilder: Instantiator<Lamp>, screenBuilder: Instantiator<Screen>, windowBuilder: Instantiator<Window>) {
				self.lampBuilder = lampBuilder
				self.screenBuilder = screenBuilder
				self.windowBuilder = windowBuilder
			}
			@Instantiated public let lampBuilder: Instantiator<Lamp>
			@Instantiated public let screenBuilder: Instantiator<Screen>
			@Instantiated public let windowBuilder: Instantiator<Window>
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(den: \(den), hall: Hall) {
				self.den = den
				self.hall = hall
			}
			@Instantiated public let den: \(den)
			@Instantiated public let hall: Hall
		}
		"""
	}

	private static func textOfScreen(isOneModule: Bool) -> String {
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
		@Instantiable
		public final class One: Instantiable {
			public init(den: \(den), screenBuilder: Instantiator<Screen>) {
				self.den = den
				self.screenBuilder = screenBuilder
			}
			@Instantiated public let den: \(den)
			@Instantiated public let screenBuilder: Instantiator<Screen>
		}
		@Instantiable
		public final class Two: Instantiable {
			public init(den: \(den), screen: Screen) {
				self.den = den
				self.screen = screen
			}
			@Instantiated public let den: \(den)
			@Instantiated public let screen: Screen
		}
		@Instantiable(isRoot: true)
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
