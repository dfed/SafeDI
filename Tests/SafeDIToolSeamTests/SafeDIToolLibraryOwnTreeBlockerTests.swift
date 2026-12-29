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

/// Apps that the last release builds right, or that it gets silently wrong, and whose fault sits in a library type’s own
/// tree: each has to build what the same types build in one module, with its properties as written and with every type’s
/// properties in reverse. An app of this suite is judged as those of `SafeDIToolLibraryOwnTreeAgainstOneModuleTests` are.
struct SafeDIToolLibraryOwnTreeBlockerTests: ~Copyable {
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

	@Test(arguments: loops, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibraryTypesTreeHoldsLoop(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: loopsThatPassUpBuilders, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundTheCallersBuilder_whenLibraryTypeOfLoopPassesPlaceUp(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: loopsWithOpenValue, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundTheOpenValue_whenFillInModulesLoopReadsIt(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: laterRounds, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValuesOfItsRound_whenFillBuildsTheForwardingLibraryAgain(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: twoScreens, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheUserOfItsScreen_whenTwoScreensAreOpenedBeneathAnotherUser(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: lazyValues, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibraryTypesTreeReadsLazyValue(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: lazyValuesMadeEarly, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesLazyValueNoEarlierThanOneModule_whenOpenerInLibraryTypesTreeHoldsIt(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: placesInsideFills, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenFillHoldsPlaceOfAnotherLibrary(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: placesLeftBesideFilledOne, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_asksItsCallerForPlace_whenLibraryFillsAnotherPlaceOfTheLibraryItCalls(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: fillsThatBuildTheLibraryAgain, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenFillsBuildLibraryAgainThatBuildsItselfBehindSendableBuilder(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: loopsEnteredAtTwoTypes, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundTheCallersValue_whenLibraryTypeEntersLoopAtTwoOfItsTypes(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(app, reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsBuilderTheRenamedValue_whenLibraryTypeKeepsTheLabelOfTheValueItRenames(reversed: Bool) async throws {
		// `Home`’s initializer takes `service` as a closure and binds the value it erases to the same label, which `Leaf` reads.
		try await expectSameValuesAsOneModule(Self.app("library-renames-value-under-its-own-label"), reversed: reversed)
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenCalledLibraryBuildsFillAgainInsideSendableFunction(reversed: Bool) async {
		// `Studio` builds itself again beneath a `@Sendable` function, and `Painter` with it, whose `detecting` only the caller of
		// `Mixer` can build.
		let modules = Self.app("library-builds-itself-again-behind-sendable-builder-beneath-its-fill").modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"""
			\(fixtures["Middle"]!["Middle.swift"]):\(reversed ? 19 : 20):5: error: SafeDI cannot hand every `Painter` in `Mixer`’s dependency tree what the caller of `Mixer` builds for `detecting: (any Detecting)?`: the tree builds `Painter` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Detecting` in module `Middle` or a module it lists among its SafeDI dependencies, so `Mixer`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsUnreachableOpenPlaceAtTheFirst_whenTwoTypesOfTheModuleDeclareIt(reversed: Bool) async {
		// `Brush`, which `Painter` builds, declares a `detecting` too, further down in the file.
		let modules = Self.app("library-builds-itself-again-behind-sendable-builder-beneath-fill-with-two-places").modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"""
			\(fixtures["Middle"]!["Middle.swift"]):21:5: error: SafeDI cannot hand every `Painter` in `Mixer`’s dependency tree what the caller of `Mixer` builds for `detecting: (any Detecting)?`: the tree builds `Painter` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Detecting` in module `Middle` or a module it lists among its SafeDI dependencies, so `Mixer`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheValueItsCallerHands_whenLoopInLibraryTypesTreeBuildsTwoMoreOfItsLabel(reversed: Bool) async throws {
		// The loop is built once plainly and once `Sendable`, so the initializer declares two functions that build a `ledger`,
		// beside its parameter of that label. A function with the parameter's name would hide what the caller hands.
		try await expectSameValuesAsOneModule(Self.app("loop-builds-type-the-library-also-takes"), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsInstanceOfNearestLazyValue_whenLoopBeneathSendableLazyValueHoldsPlainOne(reversed: Bool) async throws {
		// A `Reader` beneath a `Menu` reads the menu’s plain lazy `account`, and one beneath the `Panel` the panel’s `Sendable`
		// one. A closure that made the plain wrapper a `Sendable` one to call one function for both would not compile.
		try await expectSameValuesAsOneModule(Self.app("loop-reads-plain-and-sendable-lazy-value-of-one-label"), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesFillTheValueOfTheModuleAbove_whenLibraryItFillsBuildsItBehindSendableBuilder(reversed: Bool) async throws {
		// `Desk` holds the place that `Painter` fills outside a `@Sendable` function of its own, so `Painter` reads `detecting`
		// from a plain level, which `Studio`’s level of the `Sendable` family has to hold.
		try await expectSameValuesAsOneModule(Self.app("fill-behind-sendable-builder-builds-its-library-again"), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesOwnLazyValueNil_whenNothingHandsItToTheLibraryBuiltAgainBehindSendableBuilder(reversed: Bool) async throws {
		// `Top` holds `S` as the lazy `x`, and `S` receives `x` only if available, which is `nil` while `x` itself is built.
		// `Fill` builds `S` again in a `@Sendable` function, where it can’t capture `x`, and needn’t.
		try await expectSameValuesAsOneModule(
			Self.app(
				"library-receives-its-own-lazy-value",
				root: "TopApp",
				opening: """
				{
					let library = TopApp().topTop.x.instance
					let next = [(library.hole.instance as! Fill).sBuilder.instantiate(), (library.other.instantiate() as! Fill2).sBuilder.instantiate()]
					return ([library] + next).map { ($0.x == nil, $0.gone) }
				}()
				""",
			),
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundTheValue_whenLibraryReceivesItBesideItsOwnLazyValue(reversed: Bool) async throws {
		// As above, where `S` also receives a `clock` only if available, which `Top` makes. Both reach `Fill` through what `S`
		// hands its places: no call has `x`, and every call has the `clock`.
		try await expectSameValuesAsOneModule(
			Self.app(
				"library-receives-its-own-lazy-value-beside-a-value",
				root: "TopApp",
				opening: """
				{
					let top = TopApp().topTop
					let library = top.x.instance
					let next = [(library.hole.instance as! Fill).sBuilder.instantiate(), (library.other.instantiate() as! Fill2).sBuilder.instantiate()]
					return ([library] + next).map { ($0.x == nil, $0.clock === top.clock, $0.gone) }
				}()
				""",
			),
			reversed: reversed,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsClosureThatMakesLazyValue_whenAppAlsoLeavesOwnLazyValueOfLibraryOut() async throws {
		// The builder of `nextBuilder` would capture the lazy `room`, so the root’s reads are answered twice (`RootReads`). `Left`
		// holds a plain `cup` where `Right` holds a lazy one, so `shelf` takes a closure, which the second answer has to keep.
		let type = { (name: String, declarations: [String]) in seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", @unchecked Sendable") }
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Rooms", packageName: "Shop", swiftFileContent: [
				"public protocol View: Sendable {}",
				seamFixtureType(named: "Room", isSeam: true, isFinalClass: true, declarations: [
					"@Received(onlyIfAvailable: true) public let room: LazilyInstantiated<Room>?",
					"@Instantiated public let view: SendableLazilyInstantiated<any View>",
				], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let room: LazilyInstantiated<Room>", "@Instantiated public let left: Left", "@Instantiated public let right: Right"]),
				type("Left", ["@Instantiated public let cup: Cup", "@Instantiated public let shelf: Shelf"]),
				type("Right", ["@Instantiated public let cup: LazilyInstantiated<Cup>", "@Instantiated public let shelf: Shelf"]),
				type("Shelf", ["@Instantiated public let near: Near", "@Instantiated public let far: Far"]),
				type("Near", ["@Received public let cup: Cup"]),
				type("Far", ["@Received public let cup: Cup"]),
				type("Cup", []),
				type("LocalView", ["@Instantiated public let nextBuilder: SendableInstantiator<Room>", "@Instantiated public let reader: Reader"])
					.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [View.self])")
					.replacingOccurrences(of: ", @unchecked Sendable", with: ", View, @unchecked Sendable"),
				type("Reader", ["@Received(onlyIfAvailable: true) public let room: LazilyInstantiated<Room>?"]),
			].map { "import Rooms\n\n" + $0 }, dependencies: ["Rooms"]),
		], integration: .swiftPackagePlugin, compileVerification: .recordingIssues, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Rooms)
		import Rooms
		#endif

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_viewSendableBuilder() -> Room.__safeDI_ViewSendableCarrier<any View> {
		            .init(view: { __safeDI_view() })
		        }
		        @Sendable nonisolated func __safeDI_view() -> LocalView {
		            let nextBuilder = SendableInstantiator<Room>(__safeDI_nextBuilder)
		            let reader = Reader(room: nil)
		            return LocalView(nextBuilder: nextBuilder, reader: reader)
		        }
		        @Sendable nonisolated func __safeDI_nextBuilder() -> Room {
		            _ = Room.__safeDI_Room_2CE285C910A9137F.self // If this line does not compile, add the SafeDI plugin to the target that declares Room.
		            return Room(__safeDI_room: nil, __safeDI_viewSendableBuilder: __safeDI_viewSendableBuilder())
		        }
		        func __safeDI_room() -> Room {
		            _ = Room.__safeDI_Room_2CE285C910A9137F.self // If this line does not compile, add the SafeDI plugin to the target that declares Room.
		            return Room(__safeDI_room: nil, __safeDI_viewSendableBuilder: __safeDI_viewSendableBuilder())
		        }
		        let room = LazilyInstantiated<Room>(__safeDI_room)
		        func __safeDI_shelf(cup: @escaping () -> LazilyInstantiated<Cup>) -> Shelf {
		            let near = Near(cup: cup().instance)
		            let far = Far(cup: cup().instance)
		            return Shelf(near: near, far: far)
		        }
		        func __safeDI_left() -> Left {
		            let cup = Cup()
		            let shelf: Shelf = __safeDI_shelf(cup: { LazilyInstantiated<Cup> { cup } })
		            return Left(cup: cup, shelf: shelf)
		        }
		        let left: Left = __safeDI_left()
		        func __safeDI_cup() -> Cup {
		            Cup()
		        }
		        func __safeDI_right() -> Right {
		            let cup = LazilyInstantiated<Cup>(__safeDI_cup)
		            let shelf: Shelf = __safeDI_shelf(cup: { cup })
		            return Right(cup: cup, shelf: shelf)
		        }
		        let right: Right = __safeDI_right()
		        self.init(room: room, left: left, right: right)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsClosureThatMakesLazyValue_whenAppAlsoLeavesOwnLazyValueOfLibraryOut() async throws {
		// The builder of `nextBuilder` would capture the lazy `room`, so the root’s reads are answered twice (`RootReads`). `Left`
		// holds a plain `cup` where `Right` holds a lazy one, so `shelf` takes a closure, which the second answer has to keep.
		let type = { (name: String, declarations: [String]) in seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", @unchecked Sendable") }
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Rooms", packageName: "Shop", swiftFileContent: [
				"public protocol View: Sendable {}",
				seamFixtureType(named: "Room", isSeam: true, isFinalClass: true, declarations: [
					"@Received(onlyIfAvailable: true) public let room: LazilyInstantiated<Room>?",
					"@Instantiated public let view: SendableLazilyInstantiated<any View>",
				], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let room: LazilyInstantiated<Room>", "@Instantiated public let left: Left", "@Instantiated public let right: Right"]),
				type("Left", ["@Instantiated public let cup: Cup", "@Instantiated public let shelf: Shelf"]),
				type("Right", ["@Instantiated public let cup: LazilyInstantiated<Cup>", "@Instantiated public let shelf: Shelf"]),
				type("Shelf", ["@Instantiated public let near: Near", "@Instantiated public let far: Far"]),
				type("Near", ["@Received public let cup: Cup"]),
				type("Far", ["@Received public let cup: Cup"]),
				type("Cup", []),
				type("LocalView", ["@Instantiated public let nextBuilder: SendableInstantiator<Room>", "@Instantiated public let reader: Reader"])
					.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [View.self])")
					.replacingOccurrences(of: ", @unchecked Sendable", with: ", View, @unchecked Sendable"),
				type("Reader", ["@Received(onlyIfAvailable: true) public let room: LazilyInstantiated<Room>?"]),
			].map { "import Rooms\n\n" + $0 }, dependencies: ["Rooms"]),
		], integration: .swiftPackagePlugin, compileVerification: .recordingIssues, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Rooms)
		import Rooms
		#endif

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_viewSendableBuilder() -> Room.__safeDI_ViewSendableCarrier<any View> {
		            .init(view: { __safeDI_view() })
		        }
		        @Sendable nonisolated func __safeDI_view() -> LocalView {
		            let nextBuilder = SendableInstantiator<Room>(__safeDI_nextBuilder)
		            let reader = Reader(room: nil)
		            return LocalView(nextBuilder: nextBuilder, reader: reader)
		        }
		        @Sendable nonisolated func __safeDI_nextBuilder() -> Room {
		            _ = Room.__safeDI_Room_2CE285C910A9137F.self // If this line does not compile, add the SafeDI plugin to the target that declares Room.
		            return Room(__safeDI_room: nil, __safeDI_viewSendableBuilder: __safeDI_viewSendableBuilder())
		        }
		        func __safeDI_room() -> Room {
		            _ = Room.__safeDI_Room_2CE285C910A9137F.self // If this line does not compile, add the SafeDI plugin to the target that declares Room.
		            return Room(__safeDI_room: nil, __safeDI_viewSendableBuilder: __safeDI_viewSendableBuilder())
		        }
		        let room = LazilyInstantiated<Room>(__safeDI_room)
		        func __safeDI_shelf(cup: @escaping () -> LazilyInstantiated<Cup>) -> Shelf {
		            let near = Near(cup: cup().instance)
		            let far = Far(cup: cup().instance)
		            return Shelf(near: near, far: far)
		        }
		        func __safeDI_left() -> Left {
		            let cup = Cup()
		            let shelf: Shelf = __safeDI_shelf(cup: { LazilyInstantiated<Cup> { cup } })
		            return Left(cup: cup, shelf: shelf)
		        }
		        let left: Left = __safeDI_left()
		        func __safeDI_cup() -> Cup {
		            Cup()
		        }
		        func __safeDI_right() -> Right {
		            let cup = LazilyInstantiated<Cup>(__safeDI_cup)
		            let shelf: Shelf = __safeDI_shelf(cup: { cup })
		            return Right(cup: cup, shelf: shelf)
		        }
		        let right: Right = __safeDI_right()
		        self.init(room: room, left: left, right: right)
		    }
		}
		""")
	}

	@Test
	mutating func generate_throwsNonSendableCapture_whenOneCallOfTheLibraryHandsItsOwnLazyValue() async {
		// `Keeper` hands `Room` the lazy `room` it holds. The fill behind `nextBuilder` reads what each call hands, so its
		// `@Sendable` function would capture that wrapper.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Reader.swift"]):9:5: error: @Received property `room: LazilyInstantiated<Room>?` cannot be received inside a `@Sendable` function in chain: Root -> Keeper -> Room -> LocalView -> Reader. `Room`’s tree builds `view: SendableLazilyInstantiated<any View>` on `Room` inside a `@Sendable` function, so the function SafeDI generates to fill its builder is `@Sendable` too, and it cannot capture `room: LazilyInstantiated<Room>` on `Keeper`, because `LazilyInstantiated<Room>` is not `Sendable`. Declare `room` on `Keeper`, and this property, as `SendableLazilyInstantiated<Room>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Room`, to be `Sendable`.
			\(fixtures["App"]!["Keeper.swift"]):10:5: note: `room: LazilyInstantiated<Room>` is declared here
			\(fixtures["Rooms"]!["Room.swift"]):9:5: error: @Received property `room: LazilyInstantiated<Room>?` cannot be received inside a `@Sendable` function in chain: Root -> Keeper -> Room -> LocalView -> Room. `Room`’s tree builds `view: SendableLazilyInstantiated<any View>` on `Room` inside a `@Sendable` function, so the function SafeDI generates to fill its builder is `@Sendable` too, and it cannot capture `room: LazilyInstantiated<Room>` on `Keeper`, because `LazilyInstantiated<Room>` is not `Sendable`. Declare `room` on `Keeper`, and this property, as `SendableLazilyInstantiated<Room>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Room`, to be `Sendable`.
			\(fixtures["App"]!["Keeper.swift"]):10:5: note: `room: LazilyInstantiated<Room>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.libraryThatReceivesItsOwnLazyValue(keeper: ["@Instantiated public let room: LazilyInstantiated<Room>", "@Instantiated public let other: Room"]), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	mutating func generate_throwsNonSendableCapture_whenPlainFillHandsOnWhatOneCallOfTheLibraryHands() async {
		// `Keeper` hands `Room` the lazy `room` it holds. The fill of `exit`, which no `@Sendable` function builds, hands it on
		// to the `Room` it builds, whose fill of `view` builds a third in one.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Rooms"]!["Room.swift"]):9:5: error: @Received property `room: LazilyInstantiated<Room>?` cannot be received inside a `@Sendable` function in chain: Root -> Keeper -> Room -> LocalView -> Room. `Room`’s tree builds `view: SendableLazilyInstantiated<any View>` on `Room` inside a `@Sendable` function, so the function SafeDI generates to fill its builder is `@Sendable` too, and it cannot capture `room: LazilyInstantiated<Room>` on `Keeper`, because `LazilyInstantiated<Room>` is not `Sendable`. Declare `room` on `Keeper` and `Room`, and this property, as `SendableLazilyInstantiated<Room>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Room`, to be `Sendable`.
			\(fixtures["App"]!["Keeper.swift"]):10:5: note: `room: LazilyInstantiated<Room>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: [
				ModuleFixture(name: "Rooms", packageName: "Shop", swiftFileContent: [
					"public protocol View: Sendable {}",
					"public protocol Exit: Sendable {}",
					seamFixtureType(named: "Room", isSeam: true, isFinalClass: true, declarations: [
						"@Received(onlyIfAvailable: true) public let room: LazilyInstantiated<Room>?",
						"@Instantiated public let view: SendableLazilyInstantiated<any View>",
						"@Instantiated public let exit: any Exit",
					], conformances: ", @unchecked Sendable"),
				]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let keeper: Keeper"]),
					seamFixtureType(named: "Keeper", isFinalClass: true, declarations: ["@Instantiated public let room: LazilyInstantiated<Room>", "@Instantiated public let other: Room"]),
					seamFixtureType(named: "LocalView", isFinalClass: true, declarations: ["@Instantiated public let nextBuilder: SendableInstantiator<Room>"], conformances: ", View, @unchecked Sendable").replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any View).self])\n"),
					seamFixtureType(named: "LocalExit", isFinalClass: true, declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"], conformances: ", Exit, @unchecked Sendable").replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Exit).self])\n"),
				].map { "import Rooms\n\n" + $0 }, dependencies: ["Rooms"]),
			], integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	mutating func generate_throwsUnreachableDeclaration_whenTheLibrarysOwnTreeBuildsItAgainUnderItsOwnLazyValue() async {
		// `Again` hands the `Room` it builds a lazy `room` that no caller of `Room` sees, and `Room` passes its fill on to it.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Reader.swift"]):9:5: error: `Reader` receives `room: LazilyInstantiated<Room>?`, which `Room`’s tree builds where it instantiates `Room` again, but that call passes the builder `Room` takes for `Room`’s `view: SendableLazilyInstantiated<any View>` on unchanged, so the caller that fills it cannot hand it those values. Instantiate `room` outside `Room` and declare `@Received let room: LazilyInstantiated<Room>` on `Room`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `View` in module `Rooms` or a module it lists among its SafeDI dependencies, so `Room` fills the builder itself.
			\(fixtures["Rooms"]!["Again.swift"]):8:5: note: `Again` declares `room: LazilyInstantiated<Room>` here.
			\(fixtures["Rooms"]!["Room.swift"]):9:5: error: `Room` receives `room: LazilyInstantiated<Room>?`, which `Room`’s tree builds where it instantiates `Room` again, but that call passes the builder `Room` takes for `Room`’s `view: SendableLazilyInstantiated<any View>` on unchanged, so the caller that fills it cannot hand it those values. Instantiate `room` outside `Room` and declare `@Received let room: LazilyInstantiated<Room>` on `Room`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `View` in module `Rooms` or a module it lists among its SafeDI dependencies, so `Room` fills the builder itself.
			\(fixtures["Rooms"]!["Again.swift"]):8:5: note: `Again` declares `room: LazilyInstantiated<Room>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.libraryThatReceivesItsOwnLazyValue(again: ["@Instantiated public let room: LazilyInstantiated<Room>", "@Instantiated public let roomBuilder: Instantiator<Room>"]), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnavailableInSendableFunction_whenOnlyCallAboveTheLibraryHandsItsOwnLazyValue() async {
		// Each function between the root and the second `Room` gets `nil` from every call but the one that comes from the root. That
		// one hands `room` on through all of them, up to the `@Sendable` function that can’t capture it.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Rooms"]!["Room.swift"]):8:5: error: @Received property `room: LazilyInstantiated<Room>?` cannot be received inside a `@Sendable` function in chain: Root -> Room -> LocalView -> Room. SafeDI builds `nextBuilder: SendableInstantiator<Room>` on `LocalView` in a `@Sendable` function, which cannot capture `room: LazilyInstantiated<Room>?` on `Room`, because `LazilyInstantiated<Room>` is not `Sendable`. Declare `room` on `Root` and `Room`, and this property, as `SendableLazilyInstantiated<Room>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Room`, to be `Sendable`.
			\(fixtures["Rooms"]!["Room.swift"]):8:5: note: `room: LazilyInstantiated<Room>?` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: [
				ModuleFixture(name: "Rooms", packageName: "Shop", swiftFileContent: [
					"public protocol View: Sendable {}",
					seamFixtureType(named: "Room", isSeam: true, isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) public let room: LazilyInstantiated<Room>?", "@Instantiated public let view: any View"], conformances: ", @unchecked Sendable"),
				]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let room: LazilyInstantiated<Room>", "@Instantiated public let other: Room"]),
					seamFixtureType(named: "LocalView", isFinalClass: true, declarations: ["@Instantiated public let nextBuilder: SendableInstantiator<Room>"], conformances: ", View, @unchecked Sendable").replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [View.self])"),
				].map { "import Rooms\n\n" + $0 }, dependencies: ["Rooms"]),
			], integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: ["actor-with-own-tree-receives-lazy-value-in-loop", "actors-with-own-tree-receive-lazy-value-from-one-function"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsActorTheLazyValue_whenLibraryTypesTreeBuildsActorWithItsOwnTree(app: String, reversed: Bool) async throws {
		// `Beacon`’s initializer takes its signal as a closure, which captures the lazy wrapper. Swift lets a function hand an
		// actor a closure that captures what the function takes only where that is `Sendable`.
		try await expectSameValuesAsOneModule(Self.app(app), reversed: reversed)
	}

	@Test(arguments: ["library-fills-builder-of-library-with-fill-that-leaves-place-open", "library-fills-builder-taking-value-with-fill-that-leaves-place-open"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsTheBuilderThatHoldsTheFillsLevel_whenLibraryBuildsLibraryThatBuildsThePlaceThroughBuilder(app: String, reversed: Bool) async throws {
		// `Coast` fills the `lamp` of the `LongPier` that `Harbor`’s `pierBuilder` builds. `BrassLamp`’s `buoy` stays open, so what
		// `Coast` is handed for it is held behind `pierBuilder` as well: a builder, which has to be called for the level.
		try await expectSameValuesAsOneModule(Self.app(app), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheLevelOfEachLibraryItCalls_whenLibrarysOwnFillLeavesPlaceOpen(reversed: Bool) async throws {
		// `Coast` declares no place of `BrassLamp`’s and only leaves its `buoy` open, one library further in than the `Harbor` it
		// builds. The empty level it hands on holds `BrassLamp`’s.
		try await expectSameValuesAsOneModule(Self.app("library-fills-two-places-with-fill-that-leaves-place-open"), reversed: reversed)
	}

	@Test(arguments: ["actor-that-leaves-place-open-in-fill-of-library", "actor-whose-fill-leaves-place-open"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesEmptyLevelWhereActorTakesIt_whenNothingHandsLibrarysOwnTreeTheLevel(app: String, reversed: Bool) async throws {
		// Swift lets no function give an actor’s initializer a level that is not `Sendable` and that a closure captured.
		try await expectSameValuesAsOneModule(Self.app(app), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsActorSendableLevel_whenItsFillIsForwardedAValueAndBuildsTheActorAgain(reversed: Bool) async throws {
		// `BrassLamp` hands `Harbor` a level that captures the function which hands on the place of `buoyBuilder` for a `tide`.
		// Where that function isn’t `@Sendable`, Swift 6.2 reports "sending value of non-Sendable type" for the level.
		try await expectSameValuesAsOneModule(Self.app("actor-in-loop-with-fill-that-is-forwarded-value"), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsLibraryAgainBehindSendableBuilder_whenOnlyPlaceItsFillLeavesOpenIsBuiltIfAvailable(reversed: Bool) async throws {
		// Nothing hands `Coast` a level for `BrassLamp`’s `buoy`, so there is none that `harborBuilder`’s `@Sendable` function would
		// have to capture.
		try await expectSameValuesAsOneModule(Self.app("library-built-again-behind-sendable-builder-above-fill-that-leaves-place-open"), reversed: reversed)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNonSendableCapture_whenLibraryHandsNineValuesToTheLevelOfPlainBuilderReceivedBySendableOne() async {
		// More than eight values travel to `ferryBuilder`’s level as one struct, each field of which is read where the
		// `@Sendable` function that makes a `Pier` would capture it.
		await assertThrowsMultiModuleError(inModule: "Library", diagnostics: { fixtures in
			"""
			\(fixtures["Library"]!["Pier.swift"]):7:5: error: @Received property `ferryBuilder: Instantiator<Ferry>` cannot be received inside a `@Sendable` function in chain: Harbor -> Pier. SafeDI builds `pierBuilder: SendableInstantiator<Pier>` on `Harbor` in a `@Sendable` function, which cannot capture `ferryBuilder: Instantiator<Ferry>` on `Harbor`, because `Instantiator<Ferry>` is not `Sendable`. Declare `ferryBuilder` on `Harbor`, and this property, as `SendableInstantiator<Ferry>` to fix. `SendableInstantiator<Ferry>` builds `Ferry` in a `@Sendable` function, so what the tree of `Ferry` receives from outside that function must be `Sendable` too.
			\(fixtures["Library"]!["Harbor.swift"]):26:5: note: `ferryBuilder: Instantiator<Ferry>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [ModuleFixture(
					name: "Library",
					packageName: "shop",
					swiftFileContent: ["public protocol Flag {}"]
						+ (0..<9).map { seamFixtureType(named: "Crate\($0)", isFinalClass: true, declarations: []) }
						+ [
							seamFixtureType(named: "Harbor", isSeam: true, isFinalClass: true, declarations: (0..<9).map { "@Instantiated public let crate\($0): Crate\($0)" } + ["@Instantiated public let ferryBuilder: Instantiator<Ferry>", "@Instantiated public let pierBuilder: SendableInstantiator<Pier>"]),
							seamFixtureType(named: "Ferry", isFinalClass: true, declarations: ["@Received public let pierBuilder: SendableInstantiator<Pier>", "@Instantiated public let flag: any Flag"]),
							seamFixtureType(named: "Pier", isFinalClass: true, declarations: ["@Received public let ferryBuilder: Instantiator<Ferry>"]),
						],
				)],
				integration: .moduleInfo,
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test(arguments: loopsWhoseTypesHoldEachOthersBuilder, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesCodeThatCompiles_whenBuilderOfLibraryTypesTreeNamesBuilderOfItsLoop(app: String, reversed: Bool) async throws {
		// Judged by its code compiling: each type of the loop holds the others’ builders, so a walk of the values never ends.
		let modules = app == "200605"
			? FrozenApp(seed: app, from: libraryOwnTreeFrozenBlockers).modules(reversed: reversed)
			: Self.app(app).modules(reversed: reversed)
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &files)
	}

	// MARK: Apps

	/// A frozen app of the closing run and its smallest form.
	private static let loopsWhoseTypesHoldEachOthersBuilder = ["200605", "loop-mates-hold-each-others-builder"]

	/// Loops of builders inside a library type’s own tree, or in the module that calls it.
	private static let loops = [
		app("ring-of-received-builders-through-library-type"),
		app("two-builders-of-one-loop", root: "Shop"),
		app("library-builds-type-in-ordinary-tree", root: "T0", splitProbe: "T0(__safeDI_v0: nil)"),
		app("filler-loop-below-library", root: "RavenRoot"),
		app("sendable-builder-closes-loop-through-library"),
		app("loop-reads-its-own-builder-renamed"),
		app("module-loop-around-library-loop", root: "PebbleApp"),
		app("one-type-fills-two-places-in-loop"),
		app("open-values-by-name-in-module-loop", root: "Shop"),
		app("library-receives-its-own-builder-renamed", root: "Root2", opening: "Root2().t1Builder.instantiate(T3())"),
		app("lazy-loop-below-forwarded-leaf", root: "Shop"),
		app("loop-label-spelled-two-ways", root: "Shop"),
		app("fill-builds-library-in-two-forms", root: "Home"),
		app("loop-reads-value-library-type-declares-lazily", root: "Shop"),
		app("three-builders-into-one-loop", root: "Shop"),
		app("lazy-row-builds-panel-and-screen-again"),
		app("loop-value-declared-under-second-name", root: "Shop"),
		app("fill-in-sendable-loop-reads-library-value", opening: """
		{
			let screen = Root().library.carrierBuilder.instantiate().screenBuilder.instantiate() as! Screen
			return [screen, screen.parser.presenterBuilder.instantiate().parserBuilder.instantiate()]
		}()
		"""),
		app("fill-in-sendable-loop-reads-value-only-if-available"),
		app("loop-entered-lazily-and-through-builder-holds-sendable-builder"),
		app("loop-made-again-holds-place-of-library-it-fills"),
		app("loop-member-opens-library-whose-fill-reads-loop-mate"),
	]

	/// `S` receives `gone` only if available and `Top`, which fills `S`’s place with a type that builds `S` again, asks its own
	/// caller for it. `TopApp` hands two builders, the plain one and the `Sendable` one.
	private static let loopsThatPassUpBuilders = [
		"library-loop-drops-builder-silently",
		"library-loop-leaves-out-builder-argument",
		"library-loop-loses-plain-builder",
		"library-with-loop-of-its-own-passes-up-builder",
		"library-with-loop-of-its-own-filled-by-library-above",
	].map { app($0, root: "TopApp") }

	/// A value the module’s caller declares, which a fill in the module’s own loop reads in every round.
	private static let loopsWithOpenValue = [
		app("value-lost-after-first-round"),
		app("value-lost-after-first-round-sendable"),
		app("value-lost-after-first-round-two-entries"),
	]

	/// A library forwards values and builds a second library whose fill reads them and builds the first one again, with values
	/// of its own: the fill of the second round reads the second round’s.
	private static let laterRounds = [
		app("second-round-through-library-builder", opening: secondRound(from: "($0.planner.instantiate().editorBuilder.instantiate() as! LiveEditor)")),
		app("second-round-through-lazy-library", opening: secondRound(from: "($0.planner.instance.ledgerBuilder.instantiate().editorBuilder.instantiate() as! LiveEditor)")),
		app("second-round-through-stored-library", opening: secondRound(from: "($0.planner.editorBuilder.instantiate() as! LiveEditor)")),
		app("sendable-place-keeps-first-value", opening: """
		{
			let first = Root().storeBuilder.instantiate().vault.ledgerBuilder.instantiate(User(id: 1))
			let second = (first.apiBuilder.instantiate() as! Store).vault.ledgerBuilder.instantiate(User(id: 2))
			return [first, second]
		}()
		"""),
	]

	/// The engine of the first round and the one its editor builds, where `editor` reaches the editor of the engine `$0`.
	private static func secondRound(from editor: String) -> String {
		"""
		{
			let editor: (Engine) -> LiveEditor = { \(editor) }
			let first = Root().engineBuilder.instantiate((count: 1, identifier: "first"))
			let second = editor(first).engineBuilder.instantiate((count: 2, identifier: "second"))
			return [editor(first), editor(second)]
		}()
		"""
	}

	/// The `inner-place-*` apps with two screens open at once, each for a user of its own, beneath a shell whose user, where it
	/// has one, is a third.
	private static let twoScreens = {
		let written = libraryOwnTreeAppSources.keys.filter { $0.hasPrefix("inner-place-") && $0.contains("-forwarded-") }
		let filledByTheRootsModule = libraryOwnTreeBlockerSources.keys.filter { $0.hasPrefix("inner-place-") }
		return (written + filledByTheRootsModule).sorted().map { name in
			let screens = name.contains("-t1-") ? 1 : name.contains("-t2-") ? 2 : 3
			let shellUser = name.contains("-forwarded-") ? "User(name: \"Shell\")" : ""
			return app(name, opening: """
			{
				let screenBuilder = Root().shellBuilder.instantiate(\(shellUser)).outer\(String(repeating: ".opened", count: screens))
				return [screenBuilder.instantiate(User(name: "A")), screenBuilder.instantiate(User(name: "B"))]
			}()
			""")
		}
	}()

	/// Lazy values a library type’s tree declares, hands on or reads under another name.
	private static let lazyValues = [
		app("wrapper-read-only-if-available", splitProbe: "Root(__safeDI_leaf: nil)"),
		app("erased-rename-of-lazy-value"),
		app("wrapping-rename-of-lazy-value"),
		app("renamed-only-if-available-value"),
		app("fill-built-before-lazy-loop-mate"),
		app("lazy-value-crosses-plain-builder", opening: "Root().screenBuilder.instantiate(User(name: \"A\"))"),
		app("sendable-lazy-value-crosses-plain-builder", opening: "Root().screenBuilder.instantiate(User(name: \"A\"))"),
	]

	/// `XOpener` declares `leaf: SendableLazilyInstantiated<XLeaf>`, which nothing reads before the panel does.
	private static let lazyValuesMadeEarly = [
		app("lazy-made-early-inner-741", root: "TopApp", stampsCreation: true),
		app("lazy-made-early-inner-1025", root: "TopApp", stampsCreation: true),
		app("lazy-made-early-triples-7944", root: "TopApp", stampsCreation: true),
	]

	/// A fill with a place that a module further out fills, or a library’s `Sendable` builder beneath values that aren’t
	/// `Sendable`.
	private static let placesInsideFills = [
		app("place-inside-fill-of-both-roots", opening: "Root().outer.inner.screenBuilder.instantiate(1)"),
		app("place-inside-fill-reads-outer-value", opening: """
		{
			let screenBuilder = Root().shellBuilder.instantiate(User(name: "Shell")).outer.screenBuilder
			return [screenBuilder.instantiate(User(name: "A")), screenBuilder.instantiate(User(name: "B"))]
		}()
		"""),
		app("loop-type-forwards-its-own-value", opening: "Root().panelBuilder.instantiate({})"),
		app("sendable-builder-above-value-not-sendable", opening: "Root().outer.opened.instantiate(User(name: \"A\"))"),
		app("sendable-builder-above-ten-values", opening: "Root().outer.opened.instantiate(User(name: \"A\"))"),
	]

	/// `Mixer`’s module fills one place of `Loader`, a library type further in, and leaves `detecting` for the module of
	/// `Root`, so `Mixer` has to ask its caller for it.
	private static let placesLeftBesideFilledOne = [
		app("place-left-beside-filled-one"),
		app("place-left-beside-filled-one-in-loop"),
		app("place-left-beside-filled-one-in-loop-read-directly"),
		app("place-left-beside-filled-one-in-loop-of-value"),
		app("required-place-left-beside-filled-one-in-loop"),
	]

	/// `Studio`, a library type, builds itself again through `Desk`’s `SendableInstantiator`, and both types that `Mixer`’s
	/// module fills its places with build it once more. `Detector` fills the place that both modules leave open.
	private static let fillsThatBuildTheLibraryAgain = [
		app("fills-build-library-again-behind-sendable-builder"),
		app("fills-build-library-again-behind-sendable-builder-of-its-loop"),
	]

	/// `Shelf` builds both types of a loop, and only `Album` leads to the place: `Page`, which builds `Album` again, is handed a
	/// level of its own by one way in and not by the other.
	/// The two apps before the last enter the loop at a type first met where it closes the loop: the levels the library publishes
	/// hold that type’s as well. In the last, fills of two places of `Stand` enter one loop, and only one of them is handed the
	/// plain level that both could read.
	private static let loopsEnteredAtTwoTypes = [
		app("loop-entered-at-two-types"),
		app("loop-entered-at-two-types-with-values-before-the-builder"),
		app("loop-entered-behind-a-sendable-builder-two-types-away"),
		app("loop-entered-at-one-type-behind-a-sendable-builder"),
		app("library-loops-through-fills-behind-a-sendable-builder"),
		app("loop-entered-at-both-types-with-a-lazy-value"),
		app("loop-entered-through-a-fill-and-at-another-type"),
		app("loop-entered-by-the-fills-of-two-places"),
	]

	/// - Parameters:
	///   - openUntil: Why the app fails today in both orders, and what makes it work.
	///   - root: The type the app starts from.
	///   - opening: What to build instead of the root alone.
	///   - splitProbe: What the split app builds instead, where the library’s initializer takes values.
	private static func app(_ name: String, openUntil: String? = nil, root: String = "Root", stampsCreation: Bool = false, opening openedValues: String? = nil, splitProbe: String? = nil) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(
			name: name,
			text: libraryOwnTreeBlockerSources[name] ?? libraryOwnTreeAppSources[name]!,
			openAsWrittenUntil: openUntil,
			openReversedUntil: openUntil,
			rejection: nil,
			reversedRejection: nil,
			root: root,
			stampsCreation: stampsCreation,
			openedValues: openedValues,
			splitProbe: splitProbe,
		)
	}

	/// `Room` receives its own lazy value only if available, and the app's fill builds `Room` again behind a `Sendable` builder.
	///
	/// - Parameters:
	///   - keeper: What a type of the app beneath the root declares, which holds nothing otherwise.
	///   - again: What a type that `Room`’s tree builds through a builder declares, which holds nothing otherwise.
	private static func libraryThatReceivesItsOwnLazyValue(keeper: [String] = [], again: [String] = []) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Rooms", packageName: "Shop", swiftFileContent: [
				"public protocol View: Sendable {}",
				seamFixtureType(named: "Again", isFinalClass: true, declarations: again, conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Room", isSeam: true, isFinalClass: true, declarations: [
					"@Received(onlyIfAvailable: true) public let room: LazilyInstantiated<Room>?",
					"@Instantiated public let view: SendableLazilyInstantiated<any View>",
					"@Instantiated public let againBuilder: Instantiator<Again>",
				], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let first: Room", "@Instantiated public let keeper: Keeper"]),
				seamFixtureType(named: "Keeper", isFinalClass: true, declarations: keeper),
				seamFixtureType(named: "LocalView", isFinalClass: true, declarations: ["@Instantiated public let nextBuilder: SendableInstantiator<Room>", "@Instantiated public let reader: Reader"], conformances: ", View, @unchecked Sendable").replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [View.self])"),
				seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) public let room: LazilyInstantiated<Room>?"], conformances: ", @unchecked Sendable"),
			].map { "import Rooms\n\n" + $0 }, dependencies: ["Rooms"]),
		]
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `app` to build the same values split as in one module, or to be refused where it is known to be.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await Self.expectingKnownIssue(app.openUntil(reversed: reversed)) {
			try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, splitProbe: app.splitProbe, filesToDelete: &files)
		}
	}

	/// Runs `body`, which is expected to get an error of the tool where `reason` says until when.
	static func expectingKnownIssue(_ reason: String?, _ body: () async throws -> Void) async throws {
		if let reason {
			try await withKnownIssue(Comment(rawValue: reason)) { try await body() } matching: { $0.error is SafeDIToolMultiModuleTestError }
		} else {
			try await body()
		}
	}
}
