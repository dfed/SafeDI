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

/// The functions that write a library's level once for every level that holds it: `Page0` keeps a place, which `Page1`, of
/// a library above it, fills with a type that holds a place of its own, and so on, so an app that fills the last places
/// forms the levels of each library inside those of the ones above. A level's function that reads nothing of a root stands
/// once in the module, whichever roots call it.
struct SafeDIToolSeamSharedLevelFunctionTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenLibrariesBuildTheLibraryBeneathInSendableBuilder() async throws {
		try await expectInlineValues(of: Self.libraries(levels: 3, isSendable: true) + [Self.app(
			levels: 3,
			isSendable: true,
			reads: ["@Received let store: Store"],
			types: [Self.type("Store", isSendable: true)],
			roots: [Self.root("Root", ["@Instantiated let store: Store", "@Instantiated let page2: Page2"])],
		)])
	}

	@Test(arguments: [2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenLibrariesFillPlacesOfTheLibraryBeneath(levels: Int, declaresInReverse: Bool) async throws {
		// Each library declares `mark<level>`, which the app's fill reads beside `store`, and `value` again, whose nearest
		// declaration the fill reads.
		try await expectInlineValues(of: Self.libraries(levels: levels, declaresInReverse: declaresInReverse) + [Self.app(
			levels: levels,
			reads: (0..<levels).map { "@Received let mark\($0): Mark\($0)" } + ["@Received let store: Store", "@Received let value: Value"],
			types: [Self.type("Store")],
			roots: [Self.root("Root", ["@Instantiated let store: Store", "@Instantiated let value: Value", "@Instantiated let page\(levels - 1): Page\(levels - 1)"])],
		)])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenFirstLibrarysLabelIsNameOfValueCapturedAroundIt(declaresInReverse: Bool) async throws {
		// The closure `Lib1`'s level hands on takes `Lib0`'s `values_value` and captures its own `value` out of a struct.
		try await expectInlineValues(of: Self.libraries(levels: 3, declaresInReverse: declaresInReverse, labelOfFirstMark: "values_value") + [Self.app(
			levels: 3,
			reads: ["@Received let values_value: Mark0", "@Received let value: Value"],
			types: [],
			roots: [Self.root("Root", ["@Instantiated let page2: Page2"])],
		)])
	}

	/// The two homes open `G`, then `F`, which opens `G` too, and the other way round, so each leads to as many levels as the
	/// other, and to the values the fill reads in another order. The roots that open them stand in one file.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheSameDeclarationsButForTheNames_whenLibraryTypesAndRootsAreRenamed(opensEachInARootOfItsOwn: Bool) async throws {
		var files = Set<[String]>()
		for names in Self.namesInEveryOrder {
			let homes = names.prefix(2).map { "@Instantiated let page\($0): Home\($0)" }
			let roots = opensEachInARootOfItsOwn ? zip(names, homes).map { Self.root("Root\($0)", [$1]) } : [Self.root("Root\(names[2])", homes)]
			let output = try await executeSafeDIToolMultiModuleTest(modules: [
				Self.module("Lib0", [
					"public protocol PlaceOfG: AnyObject {}",
					Self.type("Y"),
					seamFixtureType(named: "G", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let y: Y", "@Instantiated public let placeOfG: any PlaceOfG"]),
				], importing: []),
				Self.module("Lib1", [
					"public protocol PlaceOfF: AnyObject {}",
					Self.type("X"),
					LibraryAppType("PartOfG", .fulfilling("PlaceOfG"), ["@Instantiated public let placeOfF: any PlaceOfF"]).source(reversed: false, isInOneModule: false, isSendable: false),
					seamFixtureType(named: "F", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let x: X", "@Instantiated public let g: G"]),
				], importing: ["Lib0"]),
				Self.module("Lib2", [
					"public protocol PlaceOfHome: AnyObject {}",
					LibraryAppType("PartOfF", .fulfilling("PlaceOfF"), ["@Instantiated public let placeOfHome: any PlaceOfHome"]).source(reversed: false, isInOneModule: false, isSendable: false),
					seamFixtureType(named: "Home\(names[0])", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let g: G", "@Instantiated public let f: F"]),
					seamFixtureType(named: "Home\(names[1])", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let f: F", "@Instantiated public let g: G"]),
				], importing: ["Lib0", "Lib1"]),
				Self.module("App", [([
					LibraryAppType("Fill", .fulfilling("PlaceOfHome"), ["@Received(onlyIfAvailable: true) let x: X?", "@Received(onlyIfAvailable: true) let y: Y?"]).source(reversed: false, isInOneModule: false, isSendable: false),
				] + roots).joined(separator: "\n\n")], importing: ["Lib0", "Lib1", "Lib2"]),
			], integration: .moduleInfo, filesToDelete: &filesToDelete)
			let file = try #require(output.modules["App"]?.generatedFiles["App.swift"])
			files.insert(Self.declarations(of: file, withRolesForNames: names, hidingHashes: true))
		}
		#expect(files.count == 1)
	}

	/// `Desk` holds two places whose fills open `HomeA` and `HomeB`, which open `F` and `G` in either order, and the module
	/// that declares it keeps it. The app declares a `Desk` of its own. Only the name that holds the hash of the library's
	/// signature differs from the code for a library type of another name, whichever place's protocol sorts first.
	@Test(arguments: [("Alpha", "Beta"), ("Beta", "Alpha")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesSharedFunctionsAsForDistinctNames_whenAppDeclaresTypeOfTheNameOfOneTheLibraryKeeps(first: String, second: String) async throws {
		var files = [String]()
		for nameInLibrary in ["Desk", "Shelf"] {
			let output = try await executeSafeDIToolMultiModuleTest(modules: Self.homesOpeningEachOther + [
				Self.libraryKeepingDesk(named: nameInLibrary, first: first, second: second),
				Self.module("App", [
					Self.type("Desk"),
					Self.root("Root", ["@Instantiated let desk: Desk", "@Instantiated let outer: Outer"]),
				] + Self.fillsOpeningHomes(first: first, second: second), importing: ["Lib0", "Lib1", "Lib2", "Lib3"]),
			], integration: .moduleInfo, filesToDelete: &filesToDelete)
			try files.append(Self.withoutHashes(#require(output.modules["App"]?.generatedFiles["App.swift"])).replacing(nameInLibrary, with: "Desk"))
		}
		#expect(files[0] == files[1])
	}

	@Test
	mutating func generate_declaresLevelFunctionsOnceForTheModule_whenAppDeclaresTypeOfTheNameOfOneTheLibraryKeeps() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.homesOpeningEachOther + [
			Self.libraryKeepingDesk(named: "Desk", first: "Alpha", second: "Beta"),
			Self.module("App", [
				Self.type("Desk"),
				Self.root("Root", ["@Instantiated let desk: Desk", "@Instantiated let outer: Outer"]),
			] + Self.fillsOpeningHomes(first: "Alpha", second: "Beta"), importing: ["Lib0", "Lib1", "Lib2", "Lib3"]),
		], integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Lib0)
		import Lib0
		import class Lib0.Y
		#endif
		#if canImport(Lib1)
		import Lib1
		import class Lib1.X
		#endif
		#if canImport(Lib2)
		import Lib2
		#endif
		#if canImport(Lib3)
		import Lib3
		#endif

		nonisolated func __safeDI_level_G_04A34E7FE46507C5<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Y?) -> __safeDI_Built) -> __safeDI_Lib0_G.__safeDI_PlaceOfGCarrier<__safeDI_Built> {
		    .init(placeOfG: { values_y in __safeDI_placeBuilder(values_y) })
		}

		nonisolated func __safeDI_level_F_D658152139B57C42<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Y?, X?) -> __safeDI_Built) -> __safeDI_Lib1_F.SafeDIScope_PlaceOfF.__safeDI_Builder<__safeDI_Built> {
		    .init(g_placeOfGBuilder: { values in __safeDI_level_G_04A34E7FE46507C5(__safeDI_placeBuilder: { [values_x = values.x] y in __safeDI_level_F_2E4926717161BBF0(__safeDI_placeBuilder: { __safeDI_placeBuilder(y, values_x) }) }) })
		}

		nonisolated func __safeDI_level_F_2E4926717161BBF0<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Lib1_F.SafeDIScope_PlaceOfF.PartOfG_Scope.__safeDI_Builder<__safeDI_Built> {
		    .init(placeOfF: { _ in __safeDI_placeBuilder() })
		}

		extension Root {
		    public convenience init() {
		        let desk = Desk()
		        func __safeDI_placeAlphaBuilder() -> __safeDI_Lib3_Outer.__safeDI_PlaceAlphaCarrier<any PlaceAlpha> {
		            .init(desk: __safeDI_desk())
		        }
		        func __safeDI_desk() -> __safeDI_Lib3_Outer.__safeDI_PlaceAlphaCarrier_Desk<any PlaceAlpha> {
		            .init(first: { __safeDI_first() })
		        }
		        func __safeDI_first() -> FirstFill {
		            let homeA: HomeA = __safeDI_homeA()
		            return FirstFill(homeA: homeA)
		        }
		        func __safeDI_homeA() -> HomeA {
		            _ = HomeA.__safeDI_HomeA_B257AE98A92BF2AD.self // If this line does not compile, add the SafeDI plugin to the target that declares HomeA.
		            return HomeA(__safeDI_placeOfHomeBuilder: __safeDI_placeOfHomeBuilder())
		        }
		        func __safeDI_placeOfHomeBuilder() -> __safeDI_Lib2_HomeA.SafeDIScope_PlaceOfHome.__safeDI_Builder<any PlaceOfHome> {
		            .init(g_placeOfGBuilder: { _ in __safeDI_level_G_04A34E7FE46507C5(__safeDI_placeBuilder: { y in __safeDI_g_placeOfGBuilder(y: y) }) }, f_placeOfFBuilder: { values in __safeDI_level_F_D658152139B57C42(__safeDI_placeBuilder: { y, x in __safeDI_placeOfF(x: x, y: y) }) })
		        }
		        func __safeDI_g_placeOfGBuilder(y: Y?) -> __safeDI_Lib2_HomeA.SafeDIScope_PlaceOfHome.PartOfG_Scope.__safeDI_Builder<any PlaceOfHome> {
		            .init(placeOfF: { _ in __safeDI_placeOfF(x: nil, y: y) })
		        }
		        func __safeDI_placeOfF(x: X?, y: Y?) -> __safeDI_Lib2_HomeA.SafeDIScope_PlaceOfHome.PartOfF_Scope.__safeDI_Builder<any PlaceOfHome> {
		            .init(placeOfHome: { _ in Fill(x: x, y: y) })
		        }
		        func __safeDI_placeBetaBuilder() -> __safeDI_Lib3_Outer.__safeDI_PlaceBetaCarrier<any PlaceBeta> {
		            .init(desk: __safeDI_desk_())
		        }
		        func __safeDI_desk_() -> __safeDI_Lib3_Outer.__safeDI_PlaceBetaCarrier_Desk<any PlaceBeta> {
		            .init(second: { values_first in __safeDI_second() })
		        }
		        func __safeDI_second() -> SecondFill {
		            let homeB: HomeB = __safeDI_homeB()
		            return SecondFill(homeB: homeB)
		        }
		        func __safeDI_homeB() -> HomeB {
		            _ = HomeB.__safeDI_HomeB_2E6E783FA24CFF81.self // If this line does not compile, add the SafeDI plugin to the target that declares HomeB.
		            return HomeB(__safeDI_placeOfHomeBuilder: __safeDI_placeOfHomeBuilder_())
		        }
		        func __safeDI_placeOfHomeBuilder_() -> __safeDI_Lib2_HomeB.SafeDIScope_PlaceOfHome.__safeDI_Builder<any PlaceOfHome> {
		            .init(f_placeOfFBuilder: { _ in __safeDI_level_F_D658152139B57C42(__safeDI_placeBuilder: { y, x in __safeDI_placeOfF_(x: x, y: y) }) }, g_placeOfGBuilder: { values in __safeDI_level_G_04A34E7FE46507C5(__safeDI_placeBuilder: { y in __safeDI_g_placeOfGBuilder_(y: y) }) })
		        }
		        func __safeDI_g_placeOfGBuilder_(y: Y?) -> __safeDI_Lib2_HomeB.SafeDIScope_PlaceOfHome.PartOfG_Scope.__safeDI_Builder<any PlaceOfHome> {
		            .init(placeOfF: { _ in __safeDI_placeOfF_(x: nil, y: y) })
		        }
		        func __safeDI_placeOfF_(x: X?, y: Y?) -> __safeDI_Lib2_HomeB.SafeDIScope_PlaceOfHome.PartOfF_Scope.__safeDI_Builder<any PlaceOfHome> {
		            .init(placeOfHome: { _ in Fill(x: x, y: y) })
		        }
		        func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_87CF80EDDCB3BEA3.self // If this line does not compile, add the SafeDI plugin to the target that declares Outer.
		            return Outer(__safeDI_placeAlphaBuilder: __safeDI_placeAlphaBuilder(), __safeDI_placeBetaBuilder: __safeDI_placeBetaBuilder())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(desk: desk, outer: outer)
		    }
		}
		"""])
	}

	/// Two libraries each keep a type of one name, and the way to the places leads through both.
	@Test(arguments: [("Alpha", "Beta"), ("Beta", "Alpha")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesSharedFunctionsAsForDistinctNames_whenTwoLibrariesOnTheWayKeepTypesOfOneName(first: String, second: String) async throws {
		var files = [String]()
		for nameInLibrary in ["Desk", "Shelf"] {
			let output = try await executeSafeDIToolMultiModuleTest(modules: Self.homesOpeningEachOther + [
				Self.libraryKeepingDesk(named: nameInLibrary, first: first, second: second),
				Self.module("Lib4", [
					Self.keptType("Desk", ["@Instantiated let outer: Outer"]),
					seamFixtureType(named: "Upper", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let desk: Desk"]).replacingOccurrences(of: "public init(", with: "init("),
				], importing: ["Lib3"]),
				Self.module("App", [
					Self.root("Root", ["@Instantiated let upper: Upper"]),
				] + Self.fillsOpeningHomes(first: first, second: second), importing: ["Lib0", "Lib1", "Lib2", "Lib3", "Lib4"]),
			], integration: .moduleInfo, filesToDelete: &filesToDelete)
			try files.append(Self.withoutHashes(#require(output.modules["App"]?.generatedFiles["App.swift"])).replacing(nameInLibrary, with: "Desk"))
		}
		#expect(files[0] == files[1])
	}

	/// The library type the app calls builds a page of each of two libraries, and each of those keeps a type of the called
	/// type's name on the way to the page's place.
	@Test(arguments: [("Alpha", "Beta"), ("Beta", "Alpha")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesSharedFunctionsAsForDistinctNames_whenLibrariesBeneathKeepTypesOfTheCalledTypesName(first: String, second: String) async throws {
		var files = [String]()
		for nameInLibrary in ["Upper", "Shelf"] {
			let pages = ["Alpha", "Beta"].map { place in
				Self.module("Lib\(place)", [
					"public protocol Place\(place): AnyObject {}",
					Self.keptType(nameInLibrary, ["@Instantiated let place: any Place\(place)"]),
					seamFixtureType(named: "Page\(place)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let kept: \(nameInLibrary)"]).replacingOccurrences(of: "public init(", with: "init("),
				], importing: [])
			}
			let output = try await executeSafeDIToolMultiModuleTest(modules: Self.homesOpeningEachOther + pages + [
				Self.module("Lib3", [
					seamFixtureType(named: "Upper", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let page\(first): Page\(first)", "@Instantiated public let page\(second): Page\(second)"]),
				], importing: ["LibAlpha", "LibBeta"]),
				Self.module("App", [
					Self.root("Root", ["@Instantiated let upper: Upper"]),
				] + Self.fillsOpeningHomes(first: first, second: second), importing: ["Lib0", "Lib1", "Lib2", "LibAlpha", "LibBeta", "Lib3"]),
			], integration: .moduleInfo, filesToDelete: &filesToDelete)
			try files.append(Self.withoutHashes(#require(output.modules["App"]?.generatedFiles["App.swift"])).replacing(nameInLibrary, with: "Upper"))
		}
		#expect(files[0] == files[1])
	}

	/// The roots of a module are generated beside one another and end in any order. Each of these calls a library type of its
	/// own, whose level is a function that the file declares once for all roots.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresSharedFunctionsInTheOrderOfTheRootsThatCallThem_whenOneFileHoldsManyRoots() async throws {
		let numbers = 10..<34
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			Self.module("Lib0", numbers.flatMap { number in [
				"public protocol PlaceOfPage\(number): AnyObject {}",
				seamFixtureType(named: "Page\(number)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let place: any PlaceOfPage\(number)"]),
			] }, importing: []),
			Self.module("Lib1", ["public protocol Detail: AnyObject {}"] + numbers.flatMap { number in [
				LibraryAppType("PartOfPage\(number)", .fulfilling("PlaceOfPage\(number)"), ["@Instantiated public let detail: any Detail"]).source(reversed: false, isInOneModule: false, isSendable: false),
				seamFixtureType(named: "Hall\(number)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let page: Page\(number)"]),
			] }, importing: ["Lib0"]),
			Self.module("App", [([
				LibraryAppType("LiveDetail", .fulfilling("Detail"), []).source(reversed: false, isInOneModule: false, isSendable: false),
			] + numbers.map { Self.root("Root\($0)", ["@Instantiated let hall: Hall\($0)"]) }).joined(separator: "\n\n")], importing: ["Lib0", "Lib1"]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		let file = try #require(output.modules["App"]?.generatedFiles["App.swift"])
		#expect(file.matches(of: #/func __safeDI_level_Page([0-9]+)_/#).map { String($0.1) } == numbers.map(String.init))
	}

	/// `Screen` spells its place `Detail` and `Home`, which holds `Screen` too, spells its own `any Detail`. One function forms
	/// the level of `Screen`'s place for both, whichever root the generator meets first.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheSameDeclarationsButForTheNames_whenRootsAreRenamedAndLibrariesSpellOneTypeWithAndWithoutAny() async throws {
		var files = Set<[String]>()
		for names in Self.namesInEveryOrder {
			let output = try await executeSafeDIToolMultiModuleTest(modules: [
				Self.module("Lib0", [
					"public protocol Detail: AnyObject {}",
					seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let detail: Detail"]),
				], importing: []),
				Self.module("Lib1", [
					seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let other: any Detail", "@Instantiated public let screen: Screen"]),
				], importing: ["Lib0"]),
				Self.module("App", [[
					LibraryAppType("LiveDetail", .fulfilling("Detail"), []).source(reversed: false, isInOneModule: false, isSendable: false),
					Self.root("Root\(names[0])", ["@Instantiated let screen: Screen"]),
					Self.root("Root\(names[1])", ["@Instantiated let home: Home"]),
					Self.root("Root\(names[2])", ["@Instantiated let screen: Screen", "@Instantiated let home: Home"]),
				].joined(separator: "\n\n")], importing: ["Lib0", "Lib1"]),
			], integration: .moduleInfo, filesToDelete: &filesToDelete)
			let file = try #require(output.modules["App"]?.generatedFiles["App.swift"])
			files.insert(Self.declarations(of: file, withRolesForNames: names, hidingHashes: false))
		}
		#expect(files.count == 1)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresLevelFunctionInFirstFileWhoseRootCallsIt_whenSeveralRootsDo() async throws {
		let generatedFiles = try await generatedAppFiles(roots: ["Lobby", "Hall", "Porch"], reaching: ["Hall", "Porch"], integration: .swiftPackagePlugin)
		#expect(generatedFiles == [
			"Hall+SafeDI.swift": generatedFileHeader + """
			#if canImport(Lib0)
			import Lib0
			import class Lib0.Mark0
			#endif
			#if canImport(Lib1)
			import Lib1
			#endif

			nonisolated func __safeDI_level_Page0_DC1FCE91BA2C2431<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Mark0) -> __safeDI_Built) -> __safeDI_Lib0_Page0.__safeDI_Place0x0Carrier<__safeDI_Built> {
			    .init(place0x0: { values_mark0 in __safeDI_placeBuilder(values_mark0) })
			}

			extension Hall {
			    public convenience init() {
			        func __safeDI_place1x0Builder() -> __safeDI_Lib1_Page1.SafeDIScope_Place1x0.__safeDI_Builder<any Place1x0> {
			            .init(page0_place0x0Builder: { values in __safeDI_level_Page0_DC1FCE91BA2C2431(__safeDI_placeBuilder: { mark0 in __safeDI_page0_place0x0Builder(mark0: mark0) }) })
			        }
			        func __safeDI_page0_place0x0Builder(mark0: Mark0) -> __safeDI_Lib1_Page1.SafeDIScope_Place1x0.Part1x0_Scope.__safeDI_Builder<any Place1x0> {
			            .init(place1x0: { _ in Fill0(mark0: mark0) })
			        }
			        func __safeDI_page1() -> Page1 {
			            _ = Page1.__safeDI_Page1_C296466B19303313.self // If this line does not compile, add the SafeDI plugin to the target that declares Page1.
			            return Page1(__safeDI_place1x0Builder: __safeDI_place1x0Builder())
			        }
			        let page1: Page1 = __safeDI_page1()
			        self.init(page1: page1)
			    }
			}
			""",
			"Lobby+SafeDI.swift": generatedFileHeader + """
			#if canImport(Lib0)
			import Lib0
			#endif
			#if canImport(Lib1)
			import Lib1
			#endif

			extension Lobby {
			    public convenience init() {
			        let store = Store()
			        self.init(store: store)
			    }
			}
			""",
			"Porch+SafeDI.swift": generatedFileHeader + """
			#if canImport(Lib0)
			import Lib0
			import class Lib0.Mark0
			#endif
			#if canImport(Lib1)
			import Lib1
			#endif

			extension Porch {
			    public convenience init() {
			        func __safeDI_place1x0Builder() -> __safeDI_Lib1_Page1.SafeDIScope_Place1x0.__safeDI_Builder<any Place1x0> {
			            .init(page0_place0x0Builder: { values in __safeDI_level_Page0_DC1FCE91BA2C2431(__safeDI_placeBuilder: { mark0 in __safeDI_page0_place0x0Builder(mark0: mark0) }) })
			        }
			        func __safeDI_page0_place0x0Builder(mark0: Mark0) -> __safeDI_Lib1_Page1.SafeDIScope_Place1x0.Part1x0_Scope.__safeDI_Builder<any Place1x0> {
			            .init(place1x0: { _ in Fill0(mark0: mark0) })
			        }
			        func __safeDI_page1() -> Page1 {
			            _ = Page1.__safeDI_Page1_C296466B19303313.self // If this line does not compile, add the SafeDI plugin to the target that declares Page1.
			            return Page1(__safeDI_place1x0Builder: __safeDI_place1x0Builder())
			        }
			        let page1: Page1 = __safeDI_page1()
			        self.init(page1: page1)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresLevelFunctionInNextFile_whenFirstRootNoLongerCallsIt() async throws {
		let generatedFiles = try await generatedAppFiles(roots: ["Lobby", "Hall", "Porch"], reaching: ["Porch"], integration: .swiftPackagePlugin)
		#expect(generatedFiles == [
			"Hall+SafeDI.swift": generatedFileHeader + """
			#if canImport(Lib0)
			import Lib0
			#endif
			#if canImport(Lib1)
			import Lib1
			#endif

			extension Hall {
			    public convenience init() {
			        let store = Store()
			        self.init(store: store)
			    }
			}
			""",
			"Lobby+SafeDI.swift": generatedFileHeader + """
			#if canImport(Lib0)
			import Lib0
			#endif
			#if canImport(Lib1)
			import Lib1
			#endif

			extension Lobby {
			    public convenience init() {
			        let store = Store()
			        self.init(store: store)
			    }
			}
			""",
			"Porch+SafeDI.swift": generatedFileHeader + """
			#if canImport(Lib0)
			import Lib0
			import class Lib0.Mark0
			#endif
			#if canImport(Lib1)
			import Lib1
			#endif

			nonisolated func __safeDI_level_Page0_DC1FCE91BA2C2431<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Mark0) -> __safeDI_Built) -> __safeDI_Lib0_Page0.__safeDI_Place0x0Carrier<__safeDI_Built> {
			    .init(place0x0: { values_mark0 in __safeDI_placeBuilder(values_mark0) })
			}

			extension Porch {
			    public convenience init() {
			        func __safeDI_place1x0Builder() -> __safeDI_Lib1_Page1.SafeDIScope_Place1x0.__safeDI_Builder<any Place1x0> {
			            .init(page0_place0x0Builder: { values in __safeDI_level_Page0_DC1FCE91BA2C2431(__safeDI_placeBuilder: { mark0 in __safeDI_page0_place0x0Builder(mark0: mark0) }) })
			        }
			        func __safeDI_page0_place0x0Builder(mark0: Mark0) -> __safeDI_Lib1_Page1.SafeDIScope_Place1x0.Part1x0_Scope.__safeDI_Builder<any Place1x0> {
			            .init(place1x0: { _ in Fill0(mark0: mark0) })
			        }
			        func __safeDI_page1() -> Page1 {
			            _ = Page1.__safeDI_Page1_C296466B19303313.self // If this line does not compile, add the SafeDI plugin to the target that declares Page1.
			            return Page1(__safeDI_place1x0Builder: __safeDI_place1x0Builder())
			        }
			        let page1: Page1 = __safeDI_page1()
			        self.init(page1: page1)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresLevelFunctionInNextFile_whenFirstRootThatCallsItIsNotCompiled() async throws {
		let generatedFiles = try await generatedAppFiles(roots: ["Lobby", "Hall", "Porch"], reaching: ["Hall", "Porch"], compiledOnlyWithFlag: ["Hall"], integration: .swiftPackagePlugin)
		#expect(generatedFiles == [
			"Hall+SafeDI.swift": generatedFileHeader + """
			#if canImport(Lib0)
			import Lib0
			#endif
			#if canImport(Lib1)
			import Lib1
			#endif

			#if FLAG
			#error("SafeDI scanned this module assuming `#if FLAG` was inactive, but it is active in this compilation. Report the conditions this target compiles with to SafeDITool, as the \\"Reporting active conditions\\" section of the SafeDI manual describes for your build system.")
			#endif


			""",
			"Lobby+SafeDI.swift": generatedFileHeader + """
			#if canImport(Lib0)
			import Lib0
			#endif
			#if canImport(Lib1)
			import Lib1
			#endif

			#if FLAG
			#error("SafeDI scanned this module assuming `#if FLAG` was inactive, but it is active in this compilation. Report the conditions this target compiles with to SafeDITool, as the \\"Reporting active conditions\\" section of the SafeDI manual describes for your build system.")
			#endif

			extension Lobby {
			    public convenience init() {
			        let store = Store()
			        self.init(store: store)
			    }
			}
			""",
			"Porch+SafeDI.swift": generatedFileHeader + """
			#if canImport(Lib0)
			import Lib0
			import class Lib0.Mark0
			#endif
			#if canImport(Lib1)
			import Lib1
			#endif

			#if FLAG
			#error("SafeDI scanned this module assuming `#if FLAG` was inactive, but it is active in this compilation. Report the conditions this target compiles with to SafeDITool, as the \\"Reporting active conditions\\" section of the SafeDI manual describes for your build system.")
			#endif

			nonisolated func __safeDI_level_Page0_DC1FCE91BA2C2431<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Mark0) -> __safeDI_Built) -> __safeDI_Lib0_Page0.__safeDI_Place0x0Carrier<__safeDI_Built> {
			    .init(place0x0: { values_mark0 in __safeDI_placeBuilder(values_mark0) })
			}

			extension Porch {
			    public convenience init() {
			        func __safeDI_place1x0Builder() -> __safeDI_Lib1_Page1.SafeDIScope_Place1x0.__safeDI_Builder<any Place1x0> {
			            .init(page0_place0x0Builder: { values in __safeDI_level_Page0_DC1FCE91BA2C2431(__safeDI_placeBuilder: { mark0 in __safeDI_page0_place0x0Builder(mark0: mark0) }) })
			        }
			        func __safeDI_page0_place0x0Builder(mark0: Mark0) -> __safeDI_Lib1_Page1.SafeDIScope_Place1x0.Part1x0_Scope.__safeDI_Builder<any Place1x0> {
			            .init(place1x0: { _ in Fill0(mark0: mark0) })
			        }
			        func __safeDI_page1() -> Page1 {
			            _ = Page1.__safeDI_Page1_C296466B19303313.self // If this line does not compile, add the SafeDI plugin to the target that declares Page1.
			            return Page1(__safeDI_place1x0Builder: __safeDI_place1x0Builder())
			        }
			        let page1: Page1 = __safeDI_page1()
			        self.init(page1: page1)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresNoLevelFunction_whenNoRootCallsIt() async throws {
		let generatedFiles = try await generatedAppFiles(roots: ["Lobby", "Hall", "Porch"], reaching: [], integration: .swiftPackagePlugin)
		#expect(generatedFiles == [
			"Hall+SafeDI.swift": generatedFileHeader + """
			#if canImport(Lib0)
			import Lib0
			#endif
			#if canImport(Lib1)
			import Lib1
			#endif

			extension Hall {
			    public convenience init() {
			        let store = Store()
			        self.init(store: store)
			    }
			}
			""",
			"Lobby+SafeDI.swift": generatedFileHeader + """
			#if canImport(Lib0)
			import Lib0
			#endif
			#if canImport(Lib1)
			import Lib1
			#endif

			extension Lobby {
			    public convenience init() {
			        let store = Store()
			        self.init(store: store)
			    }
			}
			""",
			"Porch+SafeDI.swift": generatedFileHeader + """
			#if canImport(Lib0)
			import Lib0
			#endif
			#if canImport(Lib1)
			import Lib1
			#endif

			extension Porch {
			    public convenience init() {
			        let store = Store()
			        self.init(store: store)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresLevelFunctionOnceBeforeTheRoots_whenModulesCodeIsOneFile() async throws {
		let generatedFiles = try await generatedAppFiles(roots: ["Lobby", "Hall", "Porch"], reaching: ["Hall", "Porch"], integration: .moduleInfo)
		#expect(generatedFiles == [
			"App.swift": generatedFileHeader + """
			#if canImport(Lib0)
			import Lib0
			import class Lib0.Mark0
			#endif
			#if canImport(Lib1)
			import Lib1
			#endif

			nonisolated func __safeDI_level_Page0_DC1FCE91BA2C2431<__safeDI_Built>(__safeDI_placeBuilder: @escaping (Mark0) -> __safeDI_Built) -> __safeDI_Lib0_Page0.__safeDI_Place0x0Carrier<__safeDI_Built> {
			    .init(place0x0: { values_mark0 in __safeDI_placeBuilder(values_mark0) })
			}

			extension Hall {
			    public convenience init() {
			        func __safeDI_place1x0Builder() -> __safeDI_Lib1_Page1.SafeDIScope_Place1x0.__safeDI_Builder<any Place1x0> {
			            .init(page0_place0x0Builder: { values in __safeDI_level_Page0_DC1FCE91BA2C2431(__safeDI_placeBuilder: { mark0 in __safeDI_page0_place0x0Builder(mark0: mark0) }) })
			        }
			        func __safeDI_page0_place0x0Builder(mark0: Mark0) -> __safeDI_Lib1_Page1.SafeDIScope_Place1x0.Part1x0_Scope.__safeDI_Builder<any Place1x0> {
			            .init(place1x0: { _ in Fill0(mark0: mark0) })
			        }
			        func __safeDI_page1() -> Page1 {
			            _ = Page1.__safeDI_Page1_C296466B19303313.self // If this line does not compile, compile the code SafeDI generates for module Lib1 into Lib1: under Bazel, add Lib1’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Page1(__safeDI_place1x0Builder: __safeDI_place1x0Builder())
			        }
			        let page1: Page1 = __safeDI_page1()
			        self.init(page1: page1)
			    }
			}

			extension Lobby {
			    public convenience init() {
			        let store = Store()
			        self.init(store: store)
			    }
			}

			extension Porch {
			    public convenience init() {
			        func __safeDI_place1x0Builder() -> __safeDI_Lib1_Page1.SafeDIScope_Place1x0.__safeDI_Builder<any Place1x0> {
			            .init(page0_place0x0Builder: { values in __safeDI_level_Page0_DC1FCE91BA2C2431(__safeDI_placeBuilder: { mark0 in __safeDI_page0_place0x0Builder(mark0: mark0) }) })
			        }
			        func __safeDI_page0_place0x0Builder(mark0: Mark0) -> __safeDI_Lib1_Page1.SafeDIScope_Place1x0.Part1x0_Scope.__safeDI_Builder<any Place1x0> {
			            .init(place1x0: { _ in Fill0(mark0: mark0) })
			        }
			        func __safeDI_page1() -> Page1 {
			            _ = Page1.__safeDI_Page1_C296466B19303313.self // If this line does not compile, compile the code SafeDI generates for module Lib1 into Lib1: under Bazel, add Lib1’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Page1(__safeDI_place1x0Builder: __safeDI_place1x0Builder())
			        }
			        let page1: Page1 = __safeDI_page1()
			        self.init(page1: page1)
			    }
			}
			""",
		])
	}

	/// Two equally short ways lead to the level that the first round of `twin`’s loop reads: through `twin` itself, and through
	/// `midBuilder`, which `Root` declares first. The round reads it through `twin`, as it does where `twin` is declared first.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsFirstRoundsLevelThroughLoopsOwnProperty_whenAnotherPropertyIsDeclaredFirst() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(
					name: "Library",
					packageName: "shop",
					swiftFileContent: [
						"""
						public protocol Engine: Sendable {}
						""",
						"""
						@Instantiable
						public final class Leaf: Instantiable, @unchecked Sendable {
						    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
						    @Instantiated public let aBuilder: Instantiator<A>
						}
						""",
						"""
						@Instantiable
						public final class A: Instantiable, @unchecked Sendable {
						    public init(b: B, readerBuilder: Instantiator<Reader>, engine: any Engine) { self.b = b; self.readerBuilder = readerBuilder; self.engine = engine }
						    @Instantiated public let engine: any Engine
						    @Instantiated public let readerBuilder: Instantiator<Reader>
						    @Instantiated public let b: B
						}
						""",
						"""
						@Instantiable
						public final class B: Instantiable, @unchecked Sendable {
						    public init(leaf: SendableInstantiator<Leaf>, twin: SendableInstantiator<Leaf>, engine: any Engine) { self.leaf = leaf; self.twin = twin; self.engine = engine }
						    @Instantiated public let engine: any Engine
						    @Received public let twin: SendableInstantiator<Leaf>
						    @Instantiated public let leaf: SendableInstantiator<Leaf>
						}
						""",
						"""
						@Instantiable(generateDependencyTree: true)
						public final class Root: Instantiable, @unchecked Sendable {
						    public init(twin: SendableInstantiator<Leaf>, midBuilder: Instantiator<Mid>) { self.twin = twin; self.midBuilder = midBuilder }
						    @Instantiated public let midBuilder: Instantiator<Mid>
						    @Instantiated public let twin: SendableInstantiator<Leaf>
						}
						""",
						"""
						@Instantiable
						public final class Mid: Instantiable, @unchecked Sendable {
						    public init(otherBuilder: Instantiator<A>) { self.otherBuilder = otherBuilder }
						    @Instantiated public let otherBuilder: Instantiator<A>
						}
						""",
						"""
						@Instantiable
						public final class Reader: Instantiable, @unchecked Sendable {
						    public init(renamed: SendableInstantiator<Leaf>?) { self.renamed = renamed }
						    @Received(fulfilledByDependencyNamed: "leaf", ofType: SendableInstantiator<Leaf>.self, onlyIfAvailable: true) public let renamed: SendableInstantiator<Leaf>?
						}
						""",
					],
				),
			],
			integration: .swiftPackagePlugin,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["Library"]?.generatedFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_EngineCarrier<__safeDI_Built> {
		        public let midBuilder: (SendableInstantiator<Leaf>?, SendableInstantiator<Leaf>) -> __safeDI_EngineCarrier_Mid<__safeDI_Built>

		        public init(midBuilder: @escaping (SendableInstantiator<Leaf>?, SendableInstantiator<Leaf>) -> __safeDI_EngineCarrier_Mid<__safeDI_Built>) {
		            self.midBuilder = midBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_EngineCarrier_Mid<__safeDI_Built> {
		        public let otherBuilder: __safeDI_EngineCarrier_A<__safeDI_Built>

		        public init(otherBuilder: __safeDI_EngineCarrier_A<__safeDI_Built>) {
		            self.otherBuilder = otherBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_EngineCarrier_Leaf<__safeDI_Built> {
		        public let aBuilder: (SendableInstantiator<Leaf>, SendableInstantiator<Leaf>?) -> __safeDI_EngineCarrier_A<__safeDI_Built>

		        public init(aBuilder: @escaping (SendableInstantiator<Leaf>, SendableInstantiator<Leaf>?) -> __safeDI_EngineCarrier_A<__safeDI_Built>) {
		            self.aBuilder = aBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_EngineCarrier_A<__safeDI_Built> {
		        public let engine: (SendableInstantiator<Leaf>?, SendableInstantiator<Leaf>, Instantiator<Reader>) -> __safeDI_Built
		        public let b: (SendableInstantiator<Leaf>?, SendableInstantiator<Leaf>, Instantiator<Reader>, any Engine) -> __safeDI_EngineCarrier_B<__safeDI_Built>

		        public init(engine: @escaping (SendableInstantiator<Leaf>?, SendableInstantiator<Leaf>, Instantiator<Reader>) -> __safeDI_Built, b: @escaping (SendableInstantiator<Leaf>?, SendableInstantiator<Leaf>, Instantiator<Reader>, any Engine) -> __safeDI_EngineCarrier_B<__safeDI_Built>) {
		            self.engine = engine
		            self.b = b
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_EngineCarrier_B<__safeDI_Built> {
		        public let engine: (SendableInstantiator<Leaf>) -> __safeDI_Built

		        public init(engine: @escaping (SendableInstantiator<Leaf>) -> __safeDI_Built) {
		            self.engine = engine
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_EngineSendableCarrier<__safeDI_Built>: Sendable {
		        public let midBuilder_Sendable: __safeDI_EngineSendableCarrier_Mid<__safeDI_Built>
		        public let twin: @Sendable () -> __safeDI_EngineCarrier_Leaf<__safeDI_Built>
		        public let twin_Sendable: __safeDI_EngineSendableCarrier_Leaf<__safeDI_Built>

		        public init(midBuilder_Sendable: __safeDI_EngineSendableCarrier_Mid<__safeDI_Built>, twin: @escaping @Sendable () -> __safeDI_EngineCarrier_Leaf<__safeDI_Built>, twin_Sendable: __safeDI_EngineSendableCarrier_Leaf<__safeDI_Built>) {
		            self.midBuilder_Sendable = midBuilder_Sendable
		            self.twin = twin
		            self.twin_Sendable = twin_Sendable
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_EngineSendableCarrier_Mid<__safeDI_Built>: Sendable {
		        public let otherBuilder_Sendable: __safeDI_EngineSendableCarrier_A<__safeDI_Built>

		        public init(otherBuilder_Sendable: __safeDI_EngineSendableCarrier_A<__safeDI_Built>) {
		            self.otherBuilder_Sendable = otherBuilder_Sendable
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_EngineSendableCarrier_Leaf<__safeDI_Built>: Sendable {
		        public let aBuilder: @Sendable () -> __safeDI_EngineCarrier_A<__safeDI_Built>
		        public let aBuilder_Sendable: @Sendable () -> __safeDI_EngineSendableCarrier_A<__safeDI_Built>

		        public init(aBuilder: @escaping @Sendable () -> __safeDI_EngineCarrier_A<__safeDI_Built>, aBuilder_Sendable: @escaping @Sendable () -> __safeDI_EngineSendableCarrier_A<__safeDI_Built>) {
		            self.aBuilder = aBuilder
		            self.aBuilder_Sendable = aBuilder_Sendable
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_EngineSendableCarrier_A<__safeDI_Built>: Sendable {
		        public let b: @Sendable () -> __safeDI_EngineCarrier_B<__safeDI_Built>
		        public let b_Sendable: @Sendable () -> __safeDI_EngineSendableCarrier_B<__safeDI_Built>

		        public init(b: @escaping @Sendable () -> __safeDI_EngineCarrier_B<__safeDI_Built>, b_Sendable: @escaping @Sendable () -> __safeDI_EngineSendableCarrier_B<__safeDI_Built>) {
		            self.b = b
		            self.b_Sendable = b_Sendable
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_EngineSendableCarrier_B<__safeDI_Built>: Sendable {
		        public let leaf: @Sendable () -> __safeDI_EngineCarrier_Leaf<__safeDI_Built>
		        public let leaf_Sendable: @Sendable () -> __safeDI_EngineSendableCarrier_Leaf<__safeDI_Built>

		        public init(leaf: @escaping @Sendable () -> __safeDI_EngineCarrier_Leaf<__safeDI_Built>, leaf_Sendable: @escaping @Sendable () -> __safeDI_EngineSendableCarrier_Leaf<__safeDI_Built>) {
		            self.leaf = leaf
		            self.leaf_Sendable = leaf_Sendable
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_leaf leaf: SendableInstantiator<Leaf>?, __safeDI_engineBuilder: __safeDI_EngineCarrier<any Engine>, __safeDI_engineSendableBuilder: __safeDI_EngineSendableCarrier<any Engine>) {
		        @inline(never) @Sendable nonisolated func __safeDI_twin(twin: SendableInstantiator<Leaf>, leaf: SendableInstantiator<Leaf>?, up: __safeDI_EngineCarrier_Leaf<any Engine>, up_above: __safeDI_EngineSendableCarrier_Leaf<any Engine>) -> Leaf {
		            let up_aBuilder = up.aBuilder(twin, leaf)
		            let up_above_aBuilder_Sendable = up_above.aBuilder_Sendable
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(leaf: leaf, twin: twin, up: up_aBuilder, up_above: up_above_aBuilder_Sendable())
		            }
		            return Leaf(aBuilder: aBuilder)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_aBuilder(leaf: SendableInstantiator<Leaf>?, twin: SendableInstantiator<Leaf>, up: __safeDI_EngineCarrier_A<any Engine>, up_above: __safeDI_EngineSendableCarrier_A<any Engine>) -> A {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(leaf: leaf)
		            }
		            let engine: any Engine = up.engine(leaf, twin, readerBuilder)
		            let b: B = __safeDI_b(twin: twin, up: up_above.b(), up_above: up_above.b_Sendable())
		            return A(b: b, readerBuilder: readerBuilder, engine: engine)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_b(twin: SendableInstantiator<Leaf>, up: __safeDI_EngineCarrier_B<any Engine>, up_above: __safeDI_EngineSendableCarrier_B<any Engine>) -> B {
		            let engine: any Engine = up.engine(twin)
		            let up_above_leaf = up_above.leaf
		            let up_above_leaf_Sendable = up_above.leaf_Sendable
		            @inline(never) @Sendable nonisolated func __safeDI_make_leaf() -> SendableInstantiator<Leaf> {
		                SendableInstantiator<Leaf> {
		                    __safeDI_twin(twin: twin, leaf: __safeDI_make_leaf(), up: up_above_leaf(), up_above: up_above_leaf_Sendable())
		                }
		            }
		            let leaf = __safeDI_make_leaf()
		            return B(leaf: leaf, twin: twin, engine: engine)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_readerBuilder(leaf: SendableInstantiator<Leaf>?) -> Reader {
		            let renamed: SendableInstantiator<Leaf>? = leaf // Declared as Reader.renamed
		            return Reader(renamed: renamed)
		        }
		        let __safeDI_engineSendableBuilder_twin = __safeDI_engineSendableBuilder.twin
		        let __safeDI_engineSendableBuilder_twin_Sendable = __safeDI_engineSendableBuilder.twin_Sendable
		        @inline(never) @Sendable nonisolated func __safeDI_make_twin() -> SendableInstantiator<Leaf> {
		            SendableInstantiator<Leaf> {
		                __safeDI_twin(twin: __safeDI_make_twin(), leaf: leaf, up: __safeDI_engineSendableBuilder_twin(), up_above: __safeDI_engineSendableBuilder_twin_Sendable)
		            }
		        }
		        let twin = __safeDI_make_twin()
		        @inline(never) func __safeDI_otherBuilder(up: __safeDI_EngineCarrier_A<any Engine>, up_above: __safeDI_EngineSendableCarrier_A<any Engine>) -> A {
		            let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder_)
		            let engine: any Engine = up.engine(leaf, twin, readerBuilder)
		            let b: B = __safeDI_b_(up: up.b(leaf, twin, readerBuilder, engine), up_above: up_above.b_Sendable())
		            return A(b: b, readerBuilder: readerBuilder, engine: engine)
		        }
		        @inline(never) func __safeDI_readerBuilder_() -> Reader {
		            let renamed: SendableInstantiator<Leaf>? = leaf // Declared as Reader.renamed
		            return Reader(renamed: renamed)
		        }
		        @inline(never) func __safeDI_b_(up: __safeDI_EngineCarrier_B<any Engine>, up_above: __safeDI_EngineSendableCarrier_B<any Engine>) -> B {
		            let engine: any Engine = up.engine(twin)
		            let up_above_leaf = up_above.leaf
		            let up_above_leaf_Sendable = up_above.leaf_Sendable
		            @inline(never) @Sendable nonisolated func __safeDI_make_leaf_() -> SendableInstantiator<Leaf> {
		                SendableInstantiator<Leaf> {
		                    __safeDI_twin(twin: twin, leaf: __safeDI_make_leaf_(), up: up_above_leaf(), up_above: up_above_leaf_Sendable())
		                }
		            }
		            let leaf = __safeDI_make_leaf_()
		            return B(leaf: leaf, twin: twin, engine: engine)
		        }
		        @inline(never) func __safeDI_midBuilder(up: __safeDI_EngineCarrier_Mid<any Engine>, up_above: __safeDI_EngineSendableCarrier_Mid<any Engine>) -> Mid {
		            let otherBuilder = Instantiator<A> {
		                __safeDI_otherBuilder(up: up.otherBuilder, up_above: up_above.otherBuilder_Sendable)
		            }
		            return Mid(otherBuilder: otherBuilder)
		        }
		        let __safeDI_engineBuilder_midBuilder = __safeDI_engineBuilder.midBuilder(leaf, twin)
		        let __safeDI_engineSendableBuilder_midBuilder_Sendable = __safeDI_engineSendableBuilder.midBuilder_Sendable
		        let midBuilder = Instantiator<Mid> {
		            __safeDI_midBuilder(up: __safeDI_engineBuilder_midBuilder, up_above: __safeDI_engineSendableBuilder_midBuilder_Sendable)
		        }
		        self.init(twin: twin, midBuilder: midBuilder)
		    }
		}

		public typealias __safeDI_Library_Root = Root

		extension Root {
		    public enum __safeDI_Root_8D17122F3BDDC702 {}
		}
		""", "Unexpected output \(output.modules["Library"]?.generatedFiles["Root+SafeDI.swift"] ?? "")")
	}

	/// The work of an app's bodies and roots, and the code of its file, grow with the levels where the fill reads nothing
	/// of them, and with the values it reads of the first library where the levels stay. Before a level had a function of its
	/// own for every level that holds it, two places on each of eight libraries wrote 2^8 of them.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheLevelsAndWithTheValues_whenLibrariesFillPlacesOfTheLibraryBeneath() async throws {
		var levelCosts = [Cost]()
		for levels in [2, 4, 8] {
			try await levelCosts.append(cost(levels: levels, values: 1))
		}
		var valueCosts = [Cost]()
		for values in [4, 8, 16] {
			try await valueCosts.append(cost(levels: 3, values: values))
		}
		#expect(levelCosts == [Cost(steps: 225, names: 282), Cost(steps: 523, names: 570), Cost(steps: 1_107, names: 1_146)])
		#expect(valueCosts == [Cost(steps: 703, names: 558), Cost(steps: 1_143, names: 743), Cost(steps: 2_023, names: 1_103)])
	}

	/// A root opens each of a stack of features, and each feature opens the ones below it, so a feature's levels are reached
	/// through every feature above it. Before one function formed a level for every library call that gives it the same facts,
	/// each call wrote its own. The steps leave out `comparingLibraryLevels`, which grows faster and is held to its count in
	/// `generate_comparesEachLevelALibrarysFileListsOnce_whenRootOpensEachFeatureOfAStack`.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheFeatures_whenRootOpensEachFeatureOfAStack() async throws {
		var costs = [Cost]()
		var bytes = [Int]()
		for features in [4, 8, 16, 32] {
			let (cost, file) = try await cost(of: Self.stackedFeatures(features))
			costs.append(cost)
			bytes.append(file.utf8.count)
		}
		#expect(costs == [Cost(steps: 243, names: 499), Cost(steps: 495, names: 959), Cost(steps: 999, names: 1_879), Cost(steps: 2_007, names: 3_719)])
		for (smaller, larger) in zip(bytes, bytes.dropFirst()) {
			#expect(Double(larger) <= Double(smaller) * 2.1)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenRootOpensEachFeatureOfAStack() async throws {
		try await expectInlineValues(of: Self.stackedFeatures(4))
	}

	/// Counted is a look at each level, case and value that a called library's file lists, once for each call. Each file repeats
	/// the levels of the libraries beneath it, so the text of a stack's files grows with the square of the stack, and the count
	/// with it: linear in the text, fourfold for twice the features. A file that only refers to the levels of the libraries
	/// beneath it removes this.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_comparesEachLevelALibrarysFileListsOnce_whenRootOpensEachFeatureOfAStack() async throws {
		var steps = [Int]()
		for features in [4, 8, 16, 32] {
			try await steps.append(cost(of: Self.stackedFeatures(features), steps: [.comparingLibraryLevels]).cost.steps)
		}
		// 12, 28, 60 and 124 ask which levels give a value, one for each call of a level.
		#expect(steps == [86, 330, 1_298, 5_154])
	}

	/// An app lists its types for protocols of another module that have the names of a library's places. Which modules may declare
	/// a place's protocol is found once for the library's module, so what each module adds doesn't grow with the places.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsModulesBeneathLibraryOnceForAllItsPlaces_whenAppListsTypesForOtherProtocolsOfTheNames() async throws {
		var steps = [Int]()
		for (places, modules) in [(4, 4), (4, 8), (4, 16), (16, 4), (16, 8), (16, 16)] {
			try await steps.append(cost(of: Self.listedForOtherProtocols(places: places, modulesBeneath: modules), steps: [.comparingLibraryLevels]).cost.steps)
		}
		// Each module more adds three steps, for 4 places as for 16: itself, its import of SafeDI, and the library's import of it.
		// The rest looks at the places' own levels.
		#expect(steps == [30, 42, 66, 168, 180, 204])
	}

	// MARK: Fixtures

	/// `Page` leaves `places` places empty, whose protocols a module without `@Instantiable` types declares, beside
	/// `modulesBeneath` other modules. The app lists a type for a protocol of each place's name that the module `Signs` declares.
	private static func listedForOtherProtocols(places: Int, modulesBeneath: Int) -> [ModuleFixture] {
		let protocols = (0..<places).map { "public protocol Badge\($0): AnyObject {}" }
		let modulesOfTheirOwn = (0..<modulesBeneath).map { module("Part\($0)", [type("Part\($0)Type")], importing: []) }
		let beneath = ["Kit"] + modulesOfTheirOwn.map(\.name)
		let page = seamFixtureType(named: "Page", isSeam: true, isFinalClass: true, declarations: (0..<places).map { "@Instantiated(onlyIfAvailable: true) public let badge\($0): (any Badge\($0))?" })
		let medals = (0..<places).map { "@Instantiable(fulfillingAdditionalTypes: [(any Signs.Badge\($0)).self])\npublic final class Medal\($0): Instantiable, Signs.Badge\($0) {\n\tpublic init() {}\n}" }
		return [module("Kit", protocols, importing: [])] + modulesOfTheirOwn + [
			module("Library", [page], importing: beneath),
			module("Signs", protocols, importing: []),
			module("App", medals + [root("Root", ["@Instantiated let page: Page"])], importing: beneath + ["Library", "Signs"]),
		]
	}

	/// Three names in each of their six orders.
	private static let namesInEveryOrder = [["Ant", "Bee", "Cat"], ["Ant", "Cat", "Bee"], ["Bee", "Ant", "Cat"], ["Bee", "Cat", "Ant"], ["Cat", "Ant", "Bee"], ["Cat", "Bee", "Ant"]]

	/// The declarations of `file` with each of `names` replaced by its position among them, so that two files that differ in the
	/// names alone read the same. A file declares its roots in the order of their names, and before each the functions it is
	/// the first to call, so the declarations are sorted.
	/// - Parameter hidingHashes: Whether the hashes, which follow the names of the library types a name is made from, read as
	///   one word.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func declarations(of file: String, withRolesForNames names: [String], hidingHashes: Bool) -> [String] {
		let file = names.enumerated().reduce(file) { $0.replacing($1.element, with: "\($1.offset)") }
		return (hidingHashes ? file.replacing(#/_[0-9A-F]{16}/#, with: "_hash") : file)
			.components(separatedBy: "\n\n")
			.map { $0.trimmingCharacters(in: .newlines) }
			.sorted()
	}

	/// What an app’s module costs beyond the libraries beneath it: the steps its bodies and roots take, and the names its
	/// file holds.
	private struct Cost: Equatable {
		let steps: Int
		let names: Int
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func cost(levels: Int, values: Int) async throws -> Cost {
		let labels = (0..<values).map { "mark0\($0 == 0 ? "" : "x\($0)")" }
		let libraries = Self.libraries(levels: levels, places: 2, valuesOfFirst: values)
		let app = Self.app(
			levels: levels,
			places: 2,
			reads: labels.map { "@Received let \($0): Mark0" },
			types: [],
			roots: [Self.root("Root", ["@Instantiated let page\(levels - 1): Page\(levels - 1)"])],
		)
		return try await cost(of: libraries + [app]).cost
	}

	/// The cost of the module `App`, the last of `modules`, with the file it is the cost of. Its steps are those of every
	/// module less those of the libraries by themselves, whose own initializers take steps of the same names.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func cost(of modules: [ModuleFixture], steps: Set<GenerationWork.Step> = [.bindingTypeBodies, .answeringReadsFromAbove, .orderingRowsOfTypeBodies, .settlingReadsOfRoot]) async throws -> (cost: Cost, file: String) {
		let ofLibraries = try await countedSteps(of: modules.dropLast(), steps: steps)
		let whole = try await countedSteps(of: modules, steps: steps)
		let file = try #require(whole.output.modules["App"]?.generatedFiles["App.swift"])
		return (Cost(
			steps: whole.count - ofLibraries.count,
			names: file.split { !$0.isLetter && !$0.isNumber && $0 != "_" }.count,
		), file)
	}

	/// The elements `steps` count while `modules` are built, and what the build generates.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func countedSteps(of modules: [ModuleFixture], steps: Set<GenerationWork.Step>) async throws -> (count: Int, output: MultiModuleTestOutput) {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		let output = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
		}
		return (work.recorded.filter { steps.contains($0.step) }.reduce(0) { $0 + $1.elementCount }, output)
	}

	/// The files generated for an app of one place on each of two libraries, whose `roots` each build `Page1` where they are
	/// among `reaching`, and stand in an `#if` clause of a condition no build sets where they are among `compiledOnlyWithFlag`.
	private mutating func generatedAppFiles(roots: [String], reaching: Set<String>, compiledOnlyWithFlag: Set<String> = [], integration: MultiModuleIntegration) async throws -> [String: String]? {
		let modules = Self.libraries(levels: 2) + [Self.app(
			levels: 2,
			reads: ["@Received let mark0: Mark0"],
			types: [Self.type("Store")],
			roots: roots.map { name in
				let root = Self.root(name, [reaching.contains(name) ? "@Instantiated let page1: Page1" : "@Instantiated let store: Store"])
				return compiledOnlyWithFlag.contains(name) ? "#if FLAG\n\(root)\n#endif" : root
			},
		)]
		return try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, filesToDelete: &filesToDelete).modules["App"]?.generatedFiles
	}

	/// Libraries `Lib0`, `Lib1` and so on. `Page<level>` declares `mark<level>`, and `value` again where the levels are odd.
	/// `Page0` keeps `places` places. Every other builds the page beneath it, whose places it fills with types that keep
	/// `places` places each, and where the types are `isSendable`, it builds that page in a `Sendable` builder.
	private static func libraries(levels: Int, places: Int = 1, valuesOfFirst: Int = 1, isSendable: Bool = false, declaresInReverse: Bool = false, labelOfFirstMark: String = "mark0") -> [ModuleFixture] {
		(0..<levels).map { level in
			let kept = (0..<places).map { "@Instantiated public let place\(level)x\($0): any Place\(level)x\($0)" }
			var page = ["@Instantiated public let \(level == 0 ? labelOfFirstMark : "mark\(level)"): Mark\(level)"]
			if level == 0 {
				page += (1..<valuesOfFirst).map { "@Instantiated public let mark0x\($0): Mark0" } + kept
			} else {
				page += (level.isMultiple(of: 2) ? [] : ["@Instantiated public let value: Value"]) + [isSendable ? "@Instantiated public let page\(level - 1)Builder: SendableInstantiator<Page\(level - 1)>" : "@Instantiated public let page\(level - 1): Page\(level - 1)"]
			}
			var types = (0..<places).map { "public protocol Place\(level)x\($0): AnyObject\(isSendable ? ", Sendable" : "") {}" } + [type("Mark\(level)", isSendable: isSendable)]
			if level == 0 {
				types.append(type("Value", isSendable: isSendable))
			} else {
				types += (0..<places).map { LibraryAppType("Part\(level)x\($0)", .fulfilling("Place\(level - 1)x\($0)"), kept).source(reversed: false, isInOneModule: false, isSendable: isSendable) }
			}
			types.append(seamFixtureType(named: "Page\(level)", isSeam: true, isFinalClass: true, declarations: declaresInReverse ? page.reversed() : page, conformances: isSendable ? ", @unchecked Sendable" : ""))
			return module("Lib\(level)", types, importing: (0..<level).map { "Lib\($0)" })
		}
	}

	/// The app over `levels` libraries: a type for each place of the last, which declares `reads`, then `types` and `roots`.
	private static func app(levels: Int, places: Int = 1, isSendable: Bool = false, reads: [String], types: [String], roots: [String]) -> ModuleFixture {
		let fills = (0..<places).map { LibraryAppType("Fill\($0)", .fulfilling("Place\(levels - 1)x\($0)"), reads).source(reversed: false, isInOneModule: false, isSendable: isSendable) }
		return module("App", fills + types + roots, importing: (0..<levels).map { "Lib\($0)" })
	}

	/// A type that only its own module names, with its initializer.
	private static func keptType(_ name: String, _ declarations: [String]) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations).replacingOccurrences(of: "public ", with: "")
	}

	/// `HomeA` opens `G`, then `F`, which opens `G` too, and `HomeB` opens them the other way round.
	private static let homesOpeningEachOther = [
		module("Lib0", [
			"public protocol PlaceOfG: AnyObject {}",
			type("Y"),
			seamFixtureType(named: "G", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let y: Y", "@Instantiated public let placeOfG: any PlaceOfG"]),
		], importing: []),
		module("Lib1", [
			"public protocol PlaceOfF: AnyObject {}",
			type("X"),
			LibraryAppType("PartOfG", .fulfilling("PlaceOfG"), ["@Instantiated public let placeOfF: any PlaceOfF"]).source(reversed: false, isInOneModule: false, isSendable: false),
			seamFixtureType(named: "F", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let x: X", "@Instantiated public let g: G"]),
		], importing: ["Lib0"]),
		module("Lib2", [
			"public protocol PlaceOfHome: AnyObject {}",
			LibraryAppType("PartOfF", .fulfilling("PlaceOfF"), ["@Instantiated public let placeOfHome: any PlaceOfHome"]).source(reversed: false, isInOneModule: false, isSendable: false),
			seamFixtureType(named: "HomeA", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let g: G", "@Instantiated public let f: F"]),
			seamFixtureType(named: "HomeB", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let f: F", "@Instantiated public let g: G"]),
		], importing: ["Lib0", "Lib1"]),
	]

	/// `Lib3`, whose `Outer` builds a type named `name` that the library keeps, with a place for `Place<first>` and one for
	/// `Place<second>`.
	private static func libraryKeepingDesk(named name: String, first: String, second: String) -> ModuleFixture {
		module("Lib3", [
			"public protocol PlaceAlpha: AnyObject {}",
			"public protocol PlaceBeta: AnyObject {}",
			keptType(name, ["@Instantiated let first: any Place\(first)", "@Instantiated let second: any Place\(second)"]),
			seamFixtureType(named: "Outer", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let desk: \(name)"]).replacingOccurrences(of: "public init(", with: "init("),
		], importing: [])
	}

	/// The app's fills of the places of `libraryKeepingDesk` and `homesOpeningEachOther`.
	private static func fillsOpeningHomes(first: String, second: String) -> [String] {
		[
			LibraryAppType("Fill", .fulfilling("PlaceOfHome"), ["@Received(onlyIfAvailable: true) let x: X?", "@Received(onlyIfAvailable: true) let y: Y?"]),
			LibraryAppType("FirstFill", .fulfilling("Place\(first)"), ["@Instantiated let homeA: HomeA"]),
			LibraryAppType("SecondFill", .fulfilling("Place\(second)"), ["@Instantiated let homeB: HomeB"]),
		].map { $0.source(reversed: false, isInOneModule: false, isSendable: false) }
	}

	/// `code` without the hashes of the libraries' signatures in its names.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func withoutHashes(_ code: String) -> String {
		code.replacing(#/__safeDI_(Outer|Upper)_[0-9A-F]{16}/#) { "__safeDI_\($0.output.1)" }
	}

	/// Libraries `Lib0`, `Lib1` and so on, each of a type `Feature<number>` that opens the feature below it and the one three
	/// below, and a screen that keeps a place, and an app whose root opens each of `count` features and fills every place with
	/// one type.
	private static func stackedFeatures(_ count: Int) -> [ModuleFixture] {
		let core = module("Core", ["public protocol Client: AnyObject {}", type("Network")], importing: [])
		let features = (0..<count).map { number in
			let below = [number - 1, number - 3].filter { $0 >= 0 }
			return module("Lib\(number)", [
				type("State\(number)"),
				seamFixtureType(named: "Screen\(number)", isFinalClass: true, declarations: ["@Forwarded public let id: Int", "@Received public let state: State\(number)", "@Instantiated public let client: any Client"]),
				seamFixtureType(named: "Feature\(number)", isSeam: true, isFinalClass: true, declarations: ["@Received public let network: Network", "@Instantiated public let state: State\(number)", "@Instantiated public let screenBuilder: Instantiator<Screen\(number)>"] + below.map { "@Instantiated public let feature\($0)Builder: Instantiator<Feature\($0)>" }),
			], importing: ["Core"] + (0..<number).map { "Lib\($0)" })
		}
		return [core] + features + [module("App", [
			LibraryAppType("LiveClient", .fulfilling("Client"), ["@Received let network: Network", "@Received let id: Int"]).source(reversed: false, isInOneModule: false, isSendable: false),
			root("Root", ["@Instantiated let network: Network"] + (0..<count).map { "@Instantiated let feature\($0)Builder: Instantiator<Feature\($0)>" }),
		], importing: ["Core"] + (0..<count).map { "Lib\($0)" })]
	}

	private static func type(_ name: String, isSendable: Bool = false) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: [], conformances: isSendable ? ", @unchecked Sendable" : "")
	}

	private static func root(_ name: String, _ declarations: [String]) -> String {
		seamFixtureType(named: name, isRoot: true, isFinalClass: true, declarations: declarations)
	}

	private static func module(_ name: String, _ types: [String], importing dependencies: [String]) -> ModuleFixture {
		let imports = dependencies.map { "import \($0)\n" }.joined()
		return ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { imports.isEmpty ? $0 : "\(imports)\n\($0)" }, dependencies: dependencies)
	}

	// MARK: Private

	/// Expects `Root()` to hold what it holds where every tree of `modules` is built inline.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectInlineValues(of modules: [ModuleFixture]) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		let inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	private var filesToDelete: [URL]
}
