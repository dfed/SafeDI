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

/// `Street` calls the library type `Block` and fills its place with the library type `House`, whose own place it fills with
/// the library type `Room`. SafeDI 2.4.6 never asked for the `Window` of that `Room`, and gave it `nil`. `Street` now passes it
/// on to the app, whose `Pane` reads a `Lamp` that no builder can hand it. The app still builds, as with 2.4.6.
struct SafeDIToolLibraryPlaceNothingCanFillTests: ~Copyable {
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

	@Test(arguments: MakerOfLamp.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNil_whenPlaceNeverAskedForBeforeReadsWhatNoBuilderIsHanded(maker: MakerOfLamp, reversed: Bool) async throws {
		let app = Self.app(lampMadeBy: maker)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "false", splitProbe: Self.windowIsBuilt(lampMadeBy: maker), filesToDelete: &files)
	}

	/// `Square` calls `Block` as `Street` does, and hands its own builder what the `Pane` reads, so only one of the two calls
	/// gives `nil`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfOneCall_whenAnotherCallLeavesPlaceOfTheSameTypeNil(reversed: Bool) async throws {
		let app = Self.app(lampMadeBy: .house, callsRoomToo: true)
		var files = [URL]()
		defer { filesToDelete += files }
		let roomOfItsOwn = "Root().hut.room.window != nil"
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[false, true]", splitProbe: "[\(Self.windowIsBuilt(lampMadeBy: .house)), \(roomOfItsOwn)]", filesToDelete: &files)
	}

	/// SafeDI 2.4.6 asked for the place of the `House` itself.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfFillingLibraryType_whenPlaceOfLibraryTypeBeneathItIsLeftNil(reversed: Bool) async throws {
		let app = Self.app(lampMadeBy: .house, houseHasYard: true)
		var files = [URL]()
		defer { filesToDelete += files }
		let yard = "(Root().street.block.houseBuilder.instantiate() as! House).yard != nil"
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[true, false]", splitProbe: "[\(yard), \(Self.windowIsBuilt(lampMadeBy: .house))]", filesToDelete: &files)
	}

	/// The `Room` builds a `House` again and forwards it a `Lamp` of its own.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNilInEveryRound_whenLibraryTypeOfPlaceBuildsTheFillAroundItAgain(reversed: Bool) async throws {
		let app = Self.app(lampMadeBy: .forwarded, roomBuildsHouseAgain: true)
		var files = [URL]()
		defer { filesToDelete += files }
		let rounds = (0...2).map { round in
			"((Root().street.block.houseBuilder.instantiate(Lamp()) as! House)" + String(repeating: ".den as! Room).nextHouseBuilder.instantiate(Lamp()) as! House)", count: round) + ".den as! Room).window != nil"
		}.enumerated().map { String(repeating: "((", count: $0.offset) + $0.element }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[false, false, false]", splitProbe: "[\(rounds.joined(separator: ", "))]", filesToDelete: &files)
	}

	/// `Pane` opens, through `Frame` and `Glass`, the `Nook` whose `window` it fills, a loop no builder closes. Each `Street` passes that one place up, so the
	/// same cycle is found for each, and the window of every street is left out.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNil_whenOneLoopIsFoundForSeveralLibraryTypesCalled(eachHasAnEntryPoint: Bool, reversed: Bool) async throws {
		let streets = ["StreetA", "StreetB", "StreetC"]
		let entryPoints = eachHasAnEntryPoint
			? streets.map { Self.type("\($0)Root", isRoot: true, ["@Instantiated public let street: \($0)"]) }
			: [Self.type("Root", isRoot: true, streets.map { "@Instantiated public let \($0.lowercased()): \($0)" })]
		let app = LibraryOwnTreeApp(name: "one-loop-of-several-library-types", text: """
		// module: Plans package: Town
		public protocol Window: AnyObject {}
		public protocol Home: AnyObject {}
		public protocol Den: AnyObject {}
		\(Self.type("Block", isLibraryType: true, ["@Instantiated public let home: any Home"]))
		// module: Houses package: Town
		import Plans
		\(Self.type("House", isLibraryType: true, conformances: ", Home", fulfilling: "Home", ["@Instantiated public let den: any Den"]))
		// module: Rooms package: Town
		import Plans
		\(Self.type("Nook", ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"]))
		\(Self.type("Room", isLibraryType: true, conformances: ", Den", fulfilling: "Den", ["@Instantiated public let nookBuilder: Instantiator<Nook>"]))
		// module: Streets package: Town
		import Houses
		import Plans
		import Rooms
		\(streets.map { Self.type($0, isLibraryType: true, ["@Instantiated public let block: Block"]) }.joined(separator: "\n"))
		// module: App package: Town
		import Houses
		import Plans
		import Rooms
		import Streets
		\(Self.type("Pane", conformances: ", Window", fulfilling: "Window", ["@Instantiated public let frame: Frame"]))
		\(Self.type("Frame", ["@Instantiated public let glass: Glass"]))
		\(Self.type("Glass", ["@Instantiated public let nookBuilder: Instantiator<Nook>"]))
		\(entryPoints.joined(separator: "\n"))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		let windows = streets.map { street in
			"((\(eachHasAnEntryPoint ? "\(street)Root().street" : "Root().\(street.lowercased())").block.home as! House).den as! Room).nookBuilder.instantiate().window != nil"
		}
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "[false, false, false]", splitProbe: "[\(windows.joined(separator: ", "))]", filesToDelete: &files)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesPlaceAndSaysWhyItIsNil_whenPlaceReadsWhatNoBuilderIsHanded() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: .house).modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Houses)
		import Houses
		#endif
		#if canImport(Plans)
		import Plans
		#endif
		#if canImport(Rooms)
		import Rooms
		#endif
		#if canImport(Streets)
		import Streets
		#endif

		nonisolated func __safeDI_level_Block_CC2CE12783542F51<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> Block.__safeDI_House_HomeCarrier<__safeDI_Built> {
		    .init(houseBuilder: { { _ in __safeDI_placeBuilder() } })
		}

		nonisolated func __safeDI_level_House_1EA29B003D8C678B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> House.__safeDI_DenCarrier<__safeDI_Built> {
		    .init(den: { values_lamp in __safeDI_placeBuilder() })
		}

		extension Root {
		    public convenience init() {
		        func __safeDI_windowOptionalBuilder() -> Street.SafeDIScope_WindowOptional.__safeDI_Builder<(any Window)?> {
		            .init(block_house_HomeBuilder: { _ in __safeDI_level_Block_CC2CE12783542F51(__safeDI_placeBuilder: { __safeDI_block_house_HomeBuilder() }) })
		        }
		        func __safeDI_block_house_HomeBuilder() -> Street.SafeDIScope_WindowOptional.House_Scope.__safeDI_Builder<(any Window)?> {
		            .init(houseBuilder_denBuilder: { _ in __safeDI_level_House_1EA29B003D8C678B(__safeDI_placeBuilder: { __safeDI_houseBuilder_denBuilder() }) })
		        }
		        func __safeDI_houseBuilder_denBuilder() -> Room.__safeDI_WindowOptionalCarrier<(any Window)?> {
		            // `window` of `Room` is `nil`: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.
		            .init(window: { nil })
		        }
		        func __safeDI_street() -> Street {
		            _ = Street.__safeDI_Street_4864019799B0DFDD.self // If this line does not compile, compile the code SafeDI generates for module Streets into Streets: under Bazel, add Streets’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Street(__safeDI_windowOptionalBuilder: __safeDI_windowOptionalBuilder())
		        }
		        let street: Street = __safeDI_street()
		        self.init(street: street)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesReasonOnce_whenOneReasonLeavesTwoPlacesNil() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(lampMadeBy: .house, windows: 2, onePaneFillsEveryWindow: true).modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Houses)
		import Houses
		#endif
		#if canImport(Plans)
		import Plans
		#endif
		#if canImport(Rooms)
		import Rooms
		#endif
		#if canImport(Streets)
		import Streets
		#endif

		nonisolated func __safeDI_level_Block_CC2CE12783542F51<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> Block.__safeDI_House_HomeCarrier<__safeDI_Built> {
		    .init(houseBuilder: { { _ in __safeDI_placeBuilder() } })
		}

		nonisolated func __safeDI_level_House_1EA29B003D8C678B<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> House.__safeDI_DenCarrier<__safeDI_Built> {
		    .init(den: { values_lamp in __safeDI_placeBuilder() })
		}

		extension Root {
		    public convenience init() {
		        func __safeDI_windowOptionalBuilder() -> Street.SafeDIScope_WindowOptional.__safeDI_Builder<(any Window)?> {
		            .init(block_house_HomeBuilder: { _ in __safeDI_level_Block_CC2CE12783542F51(__safeDI_placeBuilder: { __safeDI_block_house_HomeBuilder() }) })
		        }
		        func __safeDI_block_house_HomeBuilder() -> Street.SafeDIScope_WindowOptional.House_Scope.__safeDI_Builder<(any Window)?> {
		            .init(houseBuilder_denBuilder: { _ in __safeDI_level_House_1EA29B003D8C678B(__safeDI_placeBuilder: { __safeDI_houseBuilder_denBuilder() }) })
		        }
		        func __safeDI_houseBuilder_denBuilder() -> Room.__safeDI_WindowOptionalCarrier<(any Window)?> {
		            // `window` of `Room` is `nil`: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builders for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) and `Room`’s `window1: (any Window1)?` (`window1` of `window1OptionalBuilder`) on from its own caller, which cannot hand them that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builders, or declare an @Instantiable type that fulfills `Window1` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builders itself and declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builders itself.
		            .init(window: { nil })
		        }
		        func __safeDI_window1OptionalBuilder() -> Street.SafeDIScope_Window1Optional.__safeDI_Builder<(any Window1)?> {
		            .init(block_house_HomeBuilder: { _ in __safeDI_level_Block_CC2CE12783542F51(__safeDI_placeBuilder: { __safeDI_block_house_HomeBuilder_() }) })
		        }
		        func __safeDI_block_house_HomeBuilder_() -> Street.SafeDIScope_Window1Optional.House_Scope.__safeDI_Builder<(any Window1)?> {
		            .init(houseBuilder_denBuilder: { _ in __safeDI_level_House_1EA29B003D8C678B(__safeDI_placeBuilder: { __safeDI_houseBuilder_denBuilder_() }) })
		        }
		        func __safeDI_houseBuilder_denBuilder_() -> Room.__safeDI_Window1OptionalCarrier<(any Window1)?> {
		            // `window1` of `Room` is `nil` for the reason given above at `window` of `Room`.
		            .init(window1: { values_window in nil })
		        }
		        func __safeDI_street() -> Street {
		            _ = Street.__safeDI_Street_91DD8019EE409F7C.self // If this line does not compile, compile the code SafeDI generates for module Streets into Streets: under Bazel, add Streets’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Street(__safeDI_window1OptionalBuilder: __safeDI_window1OptionalBuilder(), __safeDI_windowOptionalBuilder: __safeDI_windowOptionalBuilder())
		        }
		        let street: Street = __safeDI_street()
		        self.init(street: street)
		    }
		}
		""")
	}

	/// SafeDI 2.4.6 generated code that doesn't compile for this app.
	@Test
	mutating func generate_throwsFillFinding_whenPlaceNeverAskedForBeforeIsRequired() async {
		let modules = Self.app(lampMadeBy: .house, isWindowRequired: true).modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: any Window` (`window` of `windowBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!["Houses.swift"]):5:2: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Street` also calls `Room` itself, beside a `Lamp` of its own. SafeDI 2.4.6 asked for the place of that `Room`, and
	/// reported it.
	@Test
	mutating func generate_throwsFillFinding_whenPlaceAskedForBeforeIsBuiltOnlyIfAvailable() async {
		let modules = Self.app(lampMadeBy: .house, streetCallsRoom: true).modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):8:2: error: `Pane` receives `lamp: Lamp`, which `Street` builds where it calls `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it `Street`’s values. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Streets"]!["Streets.swift"]):8:2: note: `Street` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Root` holds, in `Porch`, a builder that forwards other values than its type takes. That error comes alone, before what
	/// is wrong with the `Pane` that fills the window of the `Room` it calls.
	@Test
	mutating func generate_throwsErasedInstantiatorErrorAlone_whenEntryPointAlsoLeadsToPlaceNothingCanFill() async {
		let modules = LibraryOwnTreeApp(name: "builder-forwards-other-values", text: """
		// module: Rooms package: Town
		public protocol Window: AnyObject {}
		\(Self.type("Nook", ["@Instantiated public let window: any Window"]))
		\(Self.type("Room", isLibraryType: true, ["@Instantiated public let nookBuilder: Instantiator<Nook>"]))
		// module: App package: Town
		import Rooms
		public protocol Door: AnyObject {}
		\(Self.type("Pane", conformances: ", Window", fulfilling: "Window", ["@Instantiated public let nookBuilder: Instantiator<Nook>"]))
		\(Self.type("RedDoor", conformances: ", Door", fulfilling: "Door", ["@Forwarded public let name: String"]))
		\(Self.type("Porch", [#"@Instantiated(fulfilledByType: "RedDoor") public let doorBuilder: ErasedInstantiator<Int, any Door>"#]))
		\(Self.type("Root", isRoot: true, ["@Instantiated public let room: Room", "@Instantiated public let porch: Porch"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):16:2: error: The first generic argument of `doorBuilder: ErasedInstantiator<Int, any Door>` on `Porch` must be the @Forwarded properties of `RedDoor`, which it builds. Declare it as `ErasedInstantiator<String, any Door>`.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Growth

	/// The places that SafeDI 2.4.6 asked for are found once for a library type, however many of its places are left `nil`.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsPlacesAskedForBeforeInProportionToPlaces_whenEveryWindowIsLeftNil() async throws {
		var steps = [Int]()
		for windows in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(lampMadeBy: .house, windows: windows).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingPlacesAskedForBefore ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [22, 42, 82])
	}

	/// The places a call leaves `nil` are the same for every entry point that leads to it, so its fills are judged once. An
	/// entry point adds the steps to the call, however many windows the call leaves `nil`. The bodies of the app's types are
	/// made once too, though its declarations are made again without the fills: made twice, they would add their steps again.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_judgesFillsOnce_whenEveryEntryPointLeadsToWindowsLeftNil() async throws {
		var stepsByRoots = [[Int]]()
		var bodySteps = [Int]()
		for roots in [1, 8, 16] {
			var steps = [Int]()
			for windows in [8, 16] {
				let work = GenerationWorkTotals()
				let modules = Self.app(lampMadeBy: .house, windows: windows, roots: roots).modules(reversed: false)
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
				}
				steps.append(work.recorded.reduce(0) { $1.step == .readingFillTrees ? $0 + $1.elementCount : $0 })
				if roots == 1 {
					bodySteps.append(work.recorded.reduce(0) { $1.step == .bindingTypeBodies ? $0 + $1.elementCount : $0 })
				}
			}
			stepsByRoots.append(steps)
		}
		#expect(bodySteps == [328, 780])
		#expect(stepsByRoots == [[155, 251], [198, 294], [246, 342]])
	}

	/// The one reason names every place it holds for, so text that gave it at each place would grow with their square.
	@Test
	mutating func generate_writesCommentsInProportionToPlaces_whenOneReasonLeavesEveryWindowNil() async throws {
		var charactersOfComments = [Int]()
		for windows in [16, 32, 64] {
			let modules = Self.app(lampMadeBy: .house, windows: windows, onePaneFillsEveryWindow: true).modules(reversed: false)
			let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			let lines = try #require(output.modules["App"]?.generatedFiles["App.swift"]).split(separator: "\n")
			charactersOfComments.append(lines.filter { $0.contains(" is `nil`") }.reduce(0) { $0 + $1.count })
		}
		let (added, addedByTwiceAsMany) = (charactersOfComments[1] - charactersOfComments[0], charactersOfComments[2] - charactersOfComments[1])
		#expect(added > 0)
		// A label's number has one more digit from ten on, never two in these sizes.
		#expect(Double(addedByTwiceAsMany) / Double(added) < 2.1, "\(charactersOfComments)")
	}

	// MARK: Apps

	/// What makes the `Lamp` that the `Pane` reads.
	enum MakerOfLamp: String, CaseIterable, CustomTestStringConvertible {
		case house
		/// `Block`, which a `House` receives it from.
		case block
		/// `House` forwards it, and builds a `Room` in a `@Sendable` function.
		case forwarded

		var testDescription: String {
			rawValue
		}
	}

	/// Whether the window of the `Room` that the `House` of `Street`’s `Block` holds is built.
	private static func windowIsBuilt(lampMadeBy maker: MakerOfLamp) -> String {
		let house = "(Root().street.block.houseBuilder.instantiate(\(maker == .forwarded ? "Lamp()" : "")) as! House)"
		return "(\(house).den\(maker == .forwarded ? "Builder.instantiate()" : "") as! Room).window != nil"
	}

	private static func app(lampMadeBy maker: MakerOfLamp, isWindowRequired: Bool = false, callsRoomToo: Bool = false, houseHasYard: Bool = false, streetCallsRoom: Bool = false, roomBuildsHouseAgain: Bool = false, windows: Int = 1, onePaneFillsEveryWindow: Bool = false, roots: Int = 1) -> LibraryOwnTreeApp {
		let forwarded = maker == .forwarded ? "Lamp" : "()"
		let lampOfHouse = switch maker {
		case .house: "@Instantiated public let lamp: Lamp"
		case .block: "@Received public let lamp: Lamp"
		case .forwarded: "@Forwarded public let lamp: Lamp"
		}
		let den = maker == .forwarded && !roomBuildsHouseAgain
			? "@Instantiated(fulfilledByType: \"Room\") public let denBuilder: SendableErasedInstantiator<(), any Den>"
			: "@Instantiated public let den: any Den"
		let numbers = [""] + (1..<windows).map(String.init)
		let windowsOfRoom = numbers.map { isWindowRequired ? "@Instantiated public let window\($0): any Window\($0)" : "@Instantiated(onlyIfAvailable: true) public let window\($0): (any Window\($0))?" }
		let placeOfHouse = houseHasYard ? ["@Instantiated(onlyIfAvailable: true) public let yard: (any Yard)?"] : []
		let nextHouse = roomBuildsHouseAgain ? ["@Instantiated(fulfilledByType: \"House\") public let nextHouseBuilder: ErasedInstantiator<Lamp, any Home>"] : []
		let windowTypes = numbers.map { "Window\($0)" }
		let panes = onePaneFillsEveryWindow
			? [type("Pane", conformances: windowTypes.map { ", \($0)" }.joined(), fulfilling: windowTypes, ["@Received public let lamp: Lamp"])]
			: zip(numbers, windowTypes).map { type("Pane\($0)", conformances: ", \($1)", fulfilling: $1, ["@Received public let lamp: Lamp"]) }
		let text = """
		// module: Plans package: Town
		\(numbers.map { "public protocol Window\($0): Sendable {}" }.joined(separator: "\n"))
		public protocol Home: Sendable {}
		public protocol Den: Sendable {}
		public protocol Yard: Sendable {}
		\(type("Lamp", []))
		\(type("Block", isLibraryType: true, (maker == .block ? ["@Instantiated public let lamp: Lamp"] : []) + ["@Instantiated(fulfilledByType: \"House\") public let houseBuilder: ErasedInstantiator<\(forwarded), any Home>"]))
		// module: Houses package: Town
		import Plans
		\(type("House", isLibraryType: true, conformances: ", Home", fulfilling: "Home", [lampOfHouse, den] + placeOfHouse))
		// module: Rooms package: Town
		import Plans
		\(type("Room", isLibraryType: true, conformances: ", Den", fulfilling: "Den", nextHouse + windowsOfRoom))
		// module: Streets package: Town
		import Houses
		import Plans
		import Rooms
		\(type("Street", isLibraryType: true, ["@Instantiated public let block: Block"] + (streetCallsRoom ? ["@Instantiated public let lamp: Lamp", "@Instantiated public let room: Room"] : [])))
		// module: App package: Town
		import Houses
		import Plans
		import Rooms
		import Streets
		\(panes.joined(separator: "\n"))
		\(houseHasYard ? type("Fence", conformances: ", Yard", fulfilling: "Yard", []) : "")
		\(callsRoomToo ? type("Hut", ["@Instantiated public let lamp: Lamp", "@Instantiated public let room: Room"]) : "")
		\(type("Root", isRoot: true, ["@Instantiated public let street: Street"] + (callsRoomToo ? ["@Instantiated public let hut: Hut"] : [])))
		\((1..<roots).map { type("Root\($0)", isRoot: true, ["@Instantiated public let street: Street"]) }.joined(separator: "\n"))
		"""
		return LibraryOwnTreeApp(name: "place-nothing-can-fill-\(maker.rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformances: String = "", fulfilling type: String, _ declarations: [String]) -> String {
		self.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformances: conformances, fulfilling: [type], declarations)
	}

	private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformances: String = "", fulfilling types: [String] = [], _ declarations: [String]) -> String {
		let fulfilled = types.map { "(any \($0)).self" }.joined(separator: ", ")
		let arguments = (isLibraryType ? ["generateDependencyTree: true"] : []) + (isRoot ? ["isRoot: true"] : []) + (types.isEmpty ? [] : ["fulfillingAdditionalTypes: [\(fulfilled)]"])
		let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
		public final class \(name): Instantiable\(conformances), @unchecked Sendable {
			public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
		\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
		}
		"""
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
