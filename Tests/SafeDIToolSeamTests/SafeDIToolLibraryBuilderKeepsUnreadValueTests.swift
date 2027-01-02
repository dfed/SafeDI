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

/// The library type `FirstFill` is forwarded a session and holds the builder of the library type `SecondFill`, which is
/// forwarded a tag. The library `Upper` around both hands the app the session and the tag together for the place beneath them,
/// so the builder of `SecondFill` keeps the session, though the app may read only the tag. A session that stores that builder
/// would then never be freed.
struct SafeDIToolLibraryBuilderKeepsUnreadValueTests: ~Copyable {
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

	/// The app builds the library types whose initializers would hand on the builder that keeps the session.
	@Test(arguments: MultiModuleIntegration.allCases, [(reversed: false, swiftLanguageMode: "5"), (reversed: true, swiftLanguageMode: "6")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_freesTheSession_whenPlacesTypeLeavesOutWhatTheOuterLibraryTypeIsForwarded(integration: MultiModuleIntegration, form: (reversed: Bool, swiftLanguageMode: String)) async throws {
		var app = Self.app()
		app.swiftLanguageMode = form.swiftLanguageMode
		let modules = app.modules(reversed: form.reversed)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func openedSession(of root: Root) -> (session: () -> Session?, tag: Int) {
		    let first = root.caller.outer.first.instantiate(Session()) as! FirstFill
		    first.session.keptBuilder = Box(first.second)
		    let second = first.second.instantiate(Tag(number: 7)) as! SecondFill
		    weak var session = first.session
		    return ({ session }, (second.placeBuilder.instantiate() as! Live).tag.number)
		}

		let opened = openedSession(of: Root())
		print("tag: \\(opened.tag), session: \\(opened.session() == nil ? "freed" : "kept")")

		final class Box {
		    init(_ builder: ErasedInstantiator<Tag, any Second>) {
		        self.builder = builder
		    }

		    let builder: ErasedInstantiator<Tag, any Second>
		}
		""", filesToDelete: &filesToDelete)
		guard let printed else { return }
		#expect(printed == """
		tag: 7, session: freed

		""")
	}

	/// The app sees no declaration of the shelf that the library type builds, so it has to call the library’s initializer.
	@Test(arguments: [false, true], [false, true])
	mutating func generate_throwsValueKeptUnread_whenTheAppCannotBuildTheLibraryTypeAboveAPlaceItFills(reversed: Bool, dependsOnlyOnImports: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:1: error: The builder `second: ErasedInstantiator<Tag, any Second>` of `FirstFill` can keep `session: Session` alive, which `first: ErasedInstantiator<Session, any First>` forwards to `FirstFill`, though nothing built for `placeBuilder: SendableErasedInstantiator<(), any Place>` of `SecondFill` reads `session`. If `session` holds that builder in turn, neither is ever freed. This module can’t build these types itself, which would keep nothing, because it doesn’t see `HiddenShelf` of `Upper`. To fix this, declare `second` as `SendableErasedInstantiator` in place of `ErasedInstantiator`, or declare `placeBuilder` as `ErasedInstantiator` in place of `SendableErasedInstantiator`.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(dependsOnlyOnImports: dependsOnlyOnImports, kept: .typeThatOnlyTheLibrarySees).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// No declaration of the app is at fault, so the app builds the library types whose initializers would hand the builder on.
	@Test(arguments: MultiModuleIntegration.allCases, [(reversed: false, swiftLanguageMode: "5"), (reversed: true, swiftLanguageMode: "6")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_freesTheSession_whenNothingFillsTheOptionalPlace(integration: MultiModuleIntegration, form: (reversed: Bool, swiftLanguageMode: String)) async throws {
		var app = Self.app(holdingOptionalPlaceInCabinet: true, appType: "")
		app.swiftLanguageMode = form.swiftLanguageMode
		let modules = app.modules(reversed: form.reversed)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func openedSession(of root: Root) -> (session: () -> Session?, tag: Int, hasPlace: Bool) {
		    let first = root.caller.outer.first.instantiate(Session()) as! FirstFill
		    first.session.keptBuilder = Box(first.second)
		    let second = first.second.instantiate(Tag(number: 7)) as! SecondFill
		    weak var session = first.session
		    return ({ session }, second.tag.number, second.placeBuilder.instantiate().place != nil)
		}

		let opened = openedSession(of: Root())
		print("tag: \\(opened.tag), place: \\(opened.hasPlace), session: \\(opened.session() == nil ? "freed" : "kept")")

		final class Box {
		    init(_ builder: ErasedInstantiator<Tag, any Second>) {
		        self.builder = builder
		    }

		    let builder: ErasedInstantiator<Tag, any Second>
		}
		""", filesToDelete: &filesToDelete)
		guard let printed else { return }
		#expect(printed == """
		tag: 7, place: false, session: freed

		""")
	}

	@Test
	mutating func generatedCode_saysWhyALibraryTypeIsBuiltInline_whenNothingFillsTheOptionalPlace() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.app(holdingOptionalPlaceInCabinet: true, appType: "").modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Base)
		import Base
		#endif
		#if canImport(FirstModule)
		import FirstModule
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(SecondModule)
		import SecondModule
		#endif
		#if canImport(Upper)
		import Upper
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_outer() -> Outer {
		            let first = ErasedInstantiator<Session, any First> {
		                __safeDI_first(session: $0)
		            }
		            return Outer(first: first) // Built inline, not with the initializer SafeDI generates for `Outer`, so that no builder keeps a forwarded value alive that nothing here reads.
		        }
		        func __safeDI_first(session: Session) -> FirstFill {
		            _ = FirstFill.__safeDI_FirstFill_E2ED633B33B9F5CB.self // If this line does not compile, compile the code SafeDI generates for module FirstModule into FirstModule: under Bazel, add FirstModule’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return FirstFill(__safeDI_session: session, __safeDI_secondFill_SecondBuilder: __safeDI_secondFill_SecondBuilder())
		        }
		        func __safeDI_secondFill_SecondBuilder() -> __safeDI_FirstModule_FirstFill.__safeDI_SecondFill_SecondCarrier<any Second> {
		            .init(second: { values_session in { __safeDI_second(tag: $0) } })
		        }
		        func __safeDI_second(tag: Tag) -> SecondFill {
		            _ = SecondFill.__safeDI_SecondFill_7B83705A8EFA9A56.self // If this line does not compile, compile the code SafeDI generates for module SecondModule into SecondModule: under Bazel, add SecondModule’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return SecondFill(__safeDI_tag: tag, __safeDI_placeOptionalSendableBuilder: __safeDI_placeOptionalSendableBuilder())
		        }
		        @Sendable nonisolated func __safeDI_placeOptionalSendableBuilder<__safeDI_Built>() -> __safeDI_SecondModule_SecondFill.__safeDI_PlaceOptionalSendableCarrier<__safeDI_Built?> {
		            .init(placeBuilder: { __safeDI_placeBuilder() })
		        }
		        @Sendable nonisolated func __safeDI_placeBuilder<__safeDI_Built>() -> __safeDI_SecondModule_SecondFill.__safeDI_PlaceOptionalCarrier_Cabinet<__safeDI_Built?> {
		            .init(place: { nil })
		        }
		        func __safeDI_caller() -> Caller {
		            let outer: Outer = __safeDI_outer()
		            return Caller(outer: outer) // Built inline, not with the initializer SafeDI generates for `Caller`, so that no builder keeps a forwarded value alive that nothing here reads.
		        }
		        let caller: Caller = __safeDI_caller()
		        self.init(caller: caller)
		    }
		}
		""")
	}

	/// Each library type that the app can’t build as its own module does, or that a library type of the app builds, is called as before,
	/// so the error stands. It gives no reason where the tree built inline has an error of its own.
	@Test(arguments: [
		.typeThatOnlyTheLibrarySees,
		LibraryTypeNotToBuildInline(name: "a type that only the library sees, beside one of the app for the same protocol", libraryModule: "", libraryType: LibraryTypeNotToBuildInline.typeThatOnlyTheLibrarySees.libraryType, shelf: "HiddenShelf", appType: """
		@Instantiable(fulfillingAdditionalTypes: [(any Shelf).self])
		public final class OwnShelf: Instantiable, Shelf {
		    public init() {}
		}
		""", line: 10, reason: LibraryTypeNotToBuildInline.typeThatOnlyTheLibrarySees.reason),
		LibraryTypeNotToBuildInline(name: "a type of a module that the app doesn’t list", libraryModule: """
		// module: Shelves package: shop
		import Base
		import SafeDI
		@Instantiable(fulfillingAdditionalTypes: [(any Shelf).self])
		public final class FarShelf: Instantiable, Shelf { public init() {} }
		""", libraryType: "import Shelves", shelf: "FarShelf", appType: "", line: 7, reason: " This module can’t build these types itself, which would keep nothing, because it doesn’t see `FarShelf` of `Shelves`."),
		LibraryTypeNotToBuildInline(name: "a library type of the app", libraryModule: "", libraryType: "", shelf: nil, appType: """
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable {
		    public init(caller: Caller) { self.caller = caller }
		    @Instantiated public let caller: Caller
		}
		""", line: 6, reason: " This module can’t build these types itself, which would keep nothing, because `Screen` builds `Caller`, and its `generateDependencyTree: true` lets other modules build `Screen`.", lastWayOut: ", or, if no other module builds `Screen`, remove `generateDependencyTree: true` from it"),
		LibraryTypeNotToBuildInline(name: "a library type of the app within another", libraryModule: "", libraryType: "", shelf: nil, appType: """
		@Instantiable(generateDependencyTree: true)
		public final class Around: Instantiable {
		    public init(pane: Pane) { self.pane = pane }
		    @Instantiated public let pane: Pane
		}
		@Instantiable(generateDependencyTree: true)
		public final class Pane: Instantiable {
		    public init(caller: Caller) { self.caller = caller }
		    @Instantiated public let caller: Caller
		}
		""", line: 6, reason: " This module can’t build these types itself, which would keep nothing, because `Pane` builds `Caller`, and its `generateDependencyTree: true` lets other modules build `Pane`.", lastWayOut: ", or, if no other module builds `Pane`, remove `generateDependencyTree: true` from it"),
		LibraryTypeNotToBuildInline(name: "a type that only the library sees, beneath a library type of the app", libraryModule: "", libraryType: LibraryTypeNotToBuildInline.typeThatOnlyTheLibrarySees.libraryType, shelf: "HiddenShelf", appType: """
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable {
		    public init(caller: Caller) { self.caller = caller }
		    @Instantiated public let caller: Caller
		}
		""", line: 6, reason: LibraryTypeNotToBuildInline.typeThatOnlyTheLibrarySees.reason),
		LibraryTypeNotToBuildInline(name: "a place that two libraries each fill with a type of their own", libraryModule: LibraryTypeNotToBuildInline.librariesThatEachFillOnePlace, libraryType: """
		import Doors
		import Left
		import Right
		@Instantiable(fulfillingAdditionalTypes: [(any Shelf).self])
		public final class Gates: Instantiable, Shelf {
		    public init(leftGate: LeftGate, rightGate: RightGate) { self.leftGate = leftGate; self.rightGate = rightGate }
		    @Instantiated public let leftGate: LeftGate
		    @Instantiated public let rightGate: RightGate
		}
		""", shelf: "Gates", appType: """
		import Doors
		import Left
		import Right
		""", line: 9, reason: ""),
		LibraryTypeNotToBuildInline(name: "a library type of the app that builds it through one of those libraries", libraryModule: LibraryTypeNotToBuildInline.librariesThatEachFillOnePlace, libraryType: "", shelf: nil, appType: """
		import Doors
		import Left
		import Right
		@Instantiable(generateDependencyTree: true)
		public final class Gates: Instantiable {
		    public init(leftGate: LeftGate, rightGate: RightGate) { self.leftGate = leftGate; self.rightGate = rightGate }
		    @Instantiated public let leftGate: LeftGate
		    @Instantiated public let rightGate: RightGate
		}
		""", line: 9, reason: " This module can’t build these types itself, which would keep nothing, because `Gates` builds `Outer`, and its `generateDependencyTree: true` lets other modules build `Gates`.", lastWayOut: ", or, if no other module builds `Gates`, remove `generateDependencyTree: true` from it"),
	], [false, true])
	mutating func generate_throwsValueKeptUnread_whenTheAppCannotBuildTheLibraryTypeAboveAnEmptyPlace(kept: LibraryTypeNotToBuildInline, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(kept.line):1: error: The builder `second: ErasedInstantiator<Tag, any Second>` of `FirstFill` can keep `session: Session` alive, which `first: ErasedInstantiator<Session, any First>` forwards to `FirstFill`, though nothing built for `place: (any Place)?` of `Cabinet` reads `session`. If `session` holds that builder in turn, neither is ever freed.\(kept.reason) To fix this, declare `second` as `SendableErasedInstantiator` in place of `ErasedInstantiator`, or declare `placeBuilder` as `Instantiator` in place of `SendableInstantiator`\(kept.lastWayOut).
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(holdingOptionalPlaceInCabinet: true, appType: kept.appType, kept: kept).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A `Sendable` builder of `SecondFill` would hide the name, which the app reads, from the place.
	@Test(arguments: [false, true])
	mutating func generate_namesOnlyTheWayOutBeneathTheBuilder_whenPlacesTypeReadsAnotherValueFromAboveIt(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:1: error: The builder `second: ErasedInstantiator<Tag, any Second>` of `FirstFill` can keep `session: Session` alive, which `first: ErasedInstantiator<(name: Name, session: Session), any First>` forwards to `FirstFill`, though nothing built for `placeBuilder: SendableErasedInstantiator<(), any Place>` of `SecondFill` reads `session`. If `session` holds that builder in turn, neither is ever freed. This module can’t build these types itself, which would keep nothing, because it doesn’t see `HiddenShelf` of `Upper`. To fix this, declare `placeBuilder` as `ErasedInstantiator` in place of `SendableErasedInstantiator`.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(forwardingNameToo: true, appType: Self.live(reading: "name: Name"), kept: .typeThatOnlyTheLibrarySees).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What the error advises, each in turn: the builder that the session stores keeps nothing of the session.
	@Test(arguments: [(second: "SendableErasedInstantiator", place: "SendableErasedInstantiator"), (second: "ErasedInstantiator", place: "ErasedInstantiator")], ["5", "6"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_freesTheSession_whenABuilderIsDeclaredAsTheErrorAdvises(builders: (second: String, place: String), swiftLanguageMode: String) async throws {
		var app = Self.app(secondBuilder: builders.second, placeBuilder: builders.place)
		app.swiftLanguageMode = swiftLanguageMode
		let modules = app.modules(reversed: false)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func openedSession(of root: Root) -> (session: () -> Session?, tag: Int) {
		    let first = root.caller.outer.first.instantiate(Session()) as! FirstFill
		    first.session.keptBuilder = Box(first.second)
		    let second = first.second.instantiate(Tag(number: 7)) as! SecondFill
		    weak var session = first.session
		    return ({ session }, (second.placeBuilder.instantiate() as! Live).tag.number)
		}

		let opened = openedSession(of: Root())
		print("tag: \\(opened.tag), session: \\(opened.session() == nil ? "freed" : "kept")")

		final class Box {
		    init(_ builder: \(builders.second)<Tag, any Second>) {
		        self.builder = builder
		    }

		    let builder: \(builders.second)<Tag, any Second>
		}
		""", filesToDelete: &filesToDelete)
		guard let printed else { return }
		#expect(printed == """
		tag: 7, session: freed

		""")
	}

	/// The third way out: the app builds the library types itself once its own type is no library type.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_freesTheSession_whenTheAttributeIsRemovedAsTheErrorAdvises(reversed: Bool) async throws {
		let modules = Self.app(holdingOptionalPlaceInCabinet: true, appType: """
		@Instantiable
		public final class Screen: Instantiable {
		    public init(caller: Caller) { self.caller = caller }
		    @Instantiated public let caller: Caller
		}
		@Instantiable(isRoot: true)
		public final class ScreenRoot: Instantiable {
		    public init(screen: Screen) { self.screen = screen }
		    @Instantiated public let screen: Screen
		}
		""").modules(reversed: reversed)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func openedSession(of root: ScreenRoot) -> () -> Session? {
		    let first = root.screen.caller.outer.first.instantiate(Session()) as! FirstFill
		    first.session.keptBuilder = Box(first.second)
		    weak var session = first.session
		    return { session }
		}

		print("session: \\(openedSession(of: ScreenRoot())() == nil ? "freed" : "kept")")

		final class Box {
		    init(_ builder: ErasedInstantiator<Tag, any Second>) {
		        self.builder = builder
		    }

		    let builder: ErasedInstantiator<Tag, any Second>
		}
		""", filesToDelete: &filesToDelete)
		guard let printed else { return }
		#expect(printed == """
		session: freed

		""")
	}

	/// The builder has to keep the session, as it does in one module.
	@Test(arguments: [false, true])
	mutating func generate_buildsTheApp_whenPlacesTypeReadsTheSession(reversed: Bool) async throws {
		try await executeSafeDIToolMultiModuleTest(modules: Self.app(appType: Self.live(reading: "session: Session")).modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	/// The app’s own function holds the name, which it reads, and not the session beside it.
	@Test(arguments: [false, true])
	mutating func generate_buildsTheApp_whenPlacesTypeReadsAnotherValueFromAboveTheBuilder(reversed: Bool) async throws {
		try await executeSafeDIToolMultiModuleTest(modules: Self.app(forwardingNameToo: true, appType: Self.live(reading: "name: Name")).modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	/// A `String` holds no object, so nothing is kept from being freed.
	@Test(arguments: [false, true])
	mutating func generate_buildsTheApp_whenTheUnreadValueIsAString(reversed: Bool) async throws {
		try await executeSafeDIToolMultiModuleTest(modules: Self.app(sessionType: "String").modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	/// Each library of the app adds the same work, and none is looked at again for another.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForUnreadValuesInProportionToLibraries_whenManyLibrariesHoldSuchBuilders(isPlaceEmpty: Bool) async throws {
		var steps = [Int]()
		for libraries in [4, 8, 16] {
			let work = GenerationWorkTotals()
			let modules = (isPlaceEmpty ? Self.app(holdingOptionalPlaceInCabinet: true, appType: "", libraries: libraries) : Self.app(libraries: libraries)).modules(reversed: false)
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingValuesKeptUnread ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [73, 145, 289])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Why an app can’t build a library type itself.
	struct LibraryTypeNotToBuildInline: CustomTestStringConvertible {
		let name: String
		let libraryModule: String
		/// What the library `Upper` declares or imports beside its own type.
		let libraryType: String
		/// The type that stands for the shelf of the library’s type, where that has one.
		let shelf: String?
		let appType: String
		/// Where the app declares its first tree.
		let line: Int
		/// What the error says of it.
		let reason: String
		/// What the error advises beside the two builders.
		var lastWayOut = ""

		var testDescription: String {
			name
		}

		/// `Left` and `Right` each fill the place of `Hall` with a type of their own, and the one of `Left` builds `Outer`.
		static let librariesThatEachFillOnePlace = """
		// module: Doors package: shop
		import SafeDI
		public protocol Door: AnyObject {}
		@Instantiable(generateDependencyTree: true)
		public final class Hall: Instantiable {
		    public init(door: any Door) { self.door = door }
		    @Instantiated public let door: any Door
		}
		// module: Left package: shop
		import Base
		import Doors
		import FirstModule
		import SecondModule
		import SafeDI
		@Instantiable(fulfillingAdditionalTypes: [(any Door).self])
		final class LeftDoor: Instantiable, Door {
		    init(outer: Outer) { self.outer = outer }
		    @Instantiated let outer: Outer
		}
		@Instantiable(generateDependencyTree: true)
		public final class LeftGate: Instantiable {
		    public init(hall: Hall) { self.hall = hall }
		    @Instantiated public let hall: Hall
		}
		// module: Right package: shop
		import Doors
		import SafeDI
		@Instantiable(fulfillingAdditionalTypes: [(any Door).self])
		final class RightDoor: Instantiable, Door {
		    init() {}
		}
		@Instantiable(generateDependencyTree: true)
		public final class RightGate: Instantiable {
		    public init(hall: Hall) { self.hall = hall }
		    @Instantiated public let hall: Hall
		}
		"""
		static let typeThatOnlyTheLibrarySees = LibraryTypeNotToBuildInline(name: "a type that only the library sees", libraryModule: "", libraryType: "@Instantiable(fulfillingAdditionalTypes: [(any Shelf).self]) final class HiddenShelf: Instantiable, Shelf { init() {} }", shelf: "HiddenShelf", appType: "", line: 7, reason: " This module can’t build these types itself, which would keep nothing, because it doesn’t see `HiddenShelf` of `Upper`.")
	}

	private static func live(reading value: String) -> String {
		let label = value.prefix { $0 != ":" }
		return """
		@Instantiable(fulfillingAdditionalTypes: [(any Place).self])
		public final class Live: Instantiable, Place, @unchecked Sendable {
		    public init(\(value)) { self.\(label) = \(label) }
		    @Received public let \(value)
		}
		"""
	}

	private static func app(
		sessionType: String = "Session",
		forwardingNameToo: Bool = false,
		secondBuilder: String = "ErasedInstantiator",
		placeBuilder: String = "SendableErasedInstantiator",
		holdingOptionalPlaceInCabinet: Bool = false,
		appType: String = live(reading: "tag: Tag"),
		libraries: Int = 1,
		dependsOnlyOnImports: Bool = true,
		kept: LibraryTypeNotToBuildInline? = nil,
	) -> LibraryOwnTreeApp {
		let numbers = (0..<libraries).map { $0 == 0 ? "" : "\($0)" }
		let forwarded = forwardingNameToo ? "(name: Name, session: \(sessionType))" : sessionType
		let placeType = holdingOptionalPlaceInCabinet ? "SendableInstantiator<Cabinet>" : "\(placeBuilder)<(), any Place>"
		let base = """
		// module: Base package: shop
		import SafeDI
		public protocol Place: AnyObject, Sendable {}
		public struct Tag: Sendable {
		    public init(number: Int) { self.number = number }
		    public let number: Int
		}
		public protocol Shelf: AnyObject {}
		public final class Name: Sendable {
		    public init() {}
		}
		public final class Session: @unchecked Sendable {
		    public init() {}
		    public var keptBuilder: AnyObject?
		}
		@Instantiable
		public final class Cabinet: Instantiable, Sendable {
		    public init(place: (any Place)?) { self.place = place }
		    @Instantiated(onlyIfAvailable: true) public let place: (any Place)?
		}
		"""
		let outerLibraries = numbers.map { number in
			"""
			public protocol First\(number): AnyObject {}
			public protocol Second\(number): AnyObject {}
			@Instantiable(generateDependencyTree: true)
			public final class Outer\(number): Instantiable {
			    public init(first: ErasedInstantiator<\(forwarded), any First\(number)>) { self.first = first }
			    @Instantiated(fulfilledByType: "FirstFill\(number)") public let first: ErasedInstantiator<\(forwarded), any First\(number)>
			}
			"""
		}
		let firstFills = numbers.map { number in
			"""
			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any First\(number)).self])
			public final class FirstFill\(number): Instantiable, First\(number) {
			    public init(session: \(sessionType), \(forwardingNameToo ? "name: Name, " : "")second: \(secondBuilder)<Tag, any Second\(number)>) { self.session = session; \(forwardingNameToo ? "self.name = name; " : "")self.second = second }
			    @Forwarded public let session: \(sessionType)
			    \(forwardingNameToo ? "@Forwarded public let name: Name" : "")
			    @Instantiated(fulfilledByType: "SecondFill\(number)") public let second: \(secondBuilder)<Tag, any Second\(number)>
			}
			"""
		}
		let secondFills = numbers.map { number in
			"""
			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Second\(number)).self])
			public final class SecondFill\(number): Instantiable, Second\(number) {
			    public init(tag: Tag, placeBuilder: \(placeType)) { self.tag = tag; self.placeBuilder = placeBuilder }
			    @Forwarded public let tag: Tag
			    @Instantiated\(holdingOptionalPlaceInCabinet ? "" : "(fulfilledByType: \"Live\")") public let placeBuilder: \(placeType)
			}
			"""
		}
		let outers = numbers.map { (label: "outer\($0)", type: "Outer\($0)") }
		let shelves = kept?.shelf == nil ? [] : [(label: "shelf", type: "any Shelf")]
		var app = LibraryOwnTreeApp(
			name: "session that stores a builder",
			text: """
			\(base)
			\(outerLibraries.joined(separator: "\n"))
			// module: FirstModule package: shop
			import Base
			import SafeDI
			\(firstFills.joined(separator: "\n"))
			// module: SecondModule package: shop
			import Base
			import SafeDI
			\(secondFills.joined(separator: "\n"))
			\(kept?.libraryModule ?? "")
			// module: Upper package: shop
			import Base
			import FirstModule
			import SecondModule
			import SafeDI
			\(kept?.libraryType ?? "")
			@Instantiable(generateDependencyTree: true)
			public final class Caller: Instantiable {
			    public init(\((outers + shelves).map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \((outers + shelves).map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
			\(outers.map { "    @Instantiated public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			\(kept?.shelf.map { "    @Instantiated(fulfilledByType: \"\($0)\") public let shelf: any Shelf" } ?? "")
			}
			// module: App package: shop
			import Base
			import FirstModule
			import SecondModule
			import Upper
			import SafeDI
			\(appType)
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(caller: Caller) { self.caller = caller }
			    @Instantiated public let caller: Caller
			}
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
		app.dependsOnlyOnImports = dependsOnlyOnImports
		return app
	}
}
