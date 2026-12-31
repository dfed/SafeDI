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

	@Test(arguments: [false, true], [false, true])
	mutating func generate_throwsValueKeptUnread_whenPlacesTypeLeavesOutWhatTheOuterLibraryTypeIsForwarded(reversed: Bool, dependsOnlyOnImports: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:1: error: The builder `second: ErasedInstantiator<Tag, any Second>` of `FirstFill` can keep `session: Session` alive, which `first: ErasedInstantiator<Session, any First>` forwards to `FirstFill`, though nothing built for `placeBuilder: SendableErasedInstantiator<(), any Place>` of `SecondFill` reads `session`. If `session` holds that builder in turn, neither is ever freed. To fix this, declare `second` as `SendableErasedInstantiator` in place of `ErasedInstantiator`, or declare `placeBuilder` as `ErasedInstantiator` in place of `SendableErasedInstantiator`.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(dependsOnlyOnImports: dependsOnlyOnImports).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// No type of the app stands for the place, so the error is at the app’s root.
	@Test(arguments: [false, true])
	mutating func generate_throwsValueKeptUnread_whenNothingFillsTheOptionalPlace(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:1: error: The builder `second: ErasedInstantiator<Tag, any Second>` of `FirstFill` can keep `session: Session` alive, which `first: ErasedInstantiator<Session, any First>` forwards to `FirstFill`, though nothing built for `place: (any Place)?` of `Cabinet` reads `session`. If `session` holds that builder in turn, neither is ever freed. To fix this, declare `second` as `SendableErasedInstantiator` in place of `ErasedInstantiator`, or declare `placeBuilder` as `Instantiator` in place of `SendableInstantiator`.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(holdingOptionalPlaceInCabinet: true, appType: "").modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A `Sendable` builder of `SecondFill` would hide the name, which the app reads, from the place.
	@Test(arguments: [false, true])
	mutating func generate_namesOnlyTheWayOutBeneathTheBuilder_whenPlacesTypeReadsAnotherValueFromAboveIt(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:1: error: The builder `second: ErasedInstantiator<Tag, any Second>` of `FirstFill` can keep `session: Session` alive, which `first: ErasedInstantiator<(name: Name, session: Session), any First>` forwards to `FirstFill`, though nothing built for `placeBuilder: SendableErasedInstantiator<(), any Place>` of `SecondFill` reads `session`. If `session` holds that builder in turn, neither is ever freed. To fix this, declare `placeBuilder` as `ErasedInstantiator` in place of `SendableErasedInstantiator`.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(forwardingNameToo: true, appType: Self.live(reading: "name: Name")).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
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
		    weak let session = first.session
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

	/// The builder has to keep the session, as it does in one module.
	@Test(arguments: [false, true])
	mutating func generate_buildsTheApp_whenPlacesTypeReadsTheSession(reversed: Bool) async throws {
		try await executeSafeDIToolMultiModuleTest(modules: Self.app(appType: Self.live(reading: "session: Session")).modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	/// A `String` holds no object, so nothing is kept from being freed.
	@Test(arguments: [false, true])
	mutating func generate_buildsTheApp_whenTheUnreadValueIsAString(reversed: Bool) async throws {
		try await executeSafeDIToolMultiModuleTest(modules: Self.app(sessionType: "String").modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
	}

	/// Each library of the app adds the same work, and none is looked at again for another.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForUnreadValuesInProportionToLibraries_whenManyLibrariesHoldSuchBuilders() async {
		var steps = [Int]()
		for libraries in [4, 8, 16] {
			let work = GenerationWorkTotals()
			let modules = Self.app(libraries: libraries).modules(reversed: false)
			var files = [URL]()
			defer { filesToDelete += files }
			await #expect(throws: (any Error).self) {
				try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingValuesKeptUnread ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [120, 240, 480])
	}

	// MARK: Private

	private var filesToDelete: [URL]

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
			// module: Upper package: shop
			import Base
			import FirstModule
			import SecondModule
			import SafeDI
			@Instantiable(generateDependencyTree: true)
			public final class Caller: Instantiable {
			    public init(\(outers.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(outers.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
			\(outers.map { "    @Instantiated public let \($0.label): \($0.type)" }.joined(separator: "\n"))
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
