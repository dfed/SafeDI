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

/// How the errors about what a library’s place can be handed name where a value stands, in both orders of the properties
/// around it: by what is above a place or between two of them, never by one way among several. SafeDI takes such an error back where
/// it can tell that every value is right, so the libraries of some apps hold a ring that is opened at two of its types, whose values
/// may depend on the order of the properties.
struct SafeDIToolSeamPlaceErrorWordingTests: ~Copyable {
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

	/// `Service` builds `Profile` itself and beneath `Card`, so two ways lead to `Shell`’s call of `Inner`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesTypeThatBuildsTheValueAboveTheCall_whenTwoWaysLeadToTheCall(reversed: Bool) async {
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol UserService {}\npublic protocol Logger {}",
				seamFixtureType(named: "Cache", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let logger: any Logger"]),
				seamFixtureType(named: "Profile", isFinalClass: true, declarations: Self.ordered(["@Instantiated let cache: Cache", "@Instantiated let userService: any UserService"], reversed: reversed)),
				seamFixtureType(named: "Card", isFinalClass: true, declarations: ["@Instantiated let profile: Profile"]),
				seamFixtureType(named: "Service", isSeam: true, isFinalClass: true, declarations: Self.ordered(["@Instantiated let card: Card", "@Instantiated let profile: Profile"], reversed: reversed)),
			] + SafeDIToolSeamReenteredFillTests.Fixture.ringEnteredAtTwoTypes),
			ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultUserService", fulfilling: "UserService", declarations: ["@Instantiated let inner: Inner"]),
				seamFixtureType(named: "Shell", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let service: Service"]),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultLogger", fulfilling: "Logger", declarations: ["@Received let cache: Cache"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let shell: Shell"]),
			].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
		await expectError(in: modules) { fixtures in
			"""
			\(fixtures["App"]!["DefaultLogger.swift"]):10:5: error: `DefaultLogger` receives `cache: Cache`, which `Profile` builds above `Shell`’s call of `Inner`, but `Shell` passes the builder for `Inner`’s `logger: any Logger` (`logger` of `loggerBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let cache: Cache` on `Inner`, so SafeDI hands it to the builder, or move `DefaultLogger` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies, so `Shell` fills the builder itself.
			\(fixtures["Feature"]!["Profile.swift"]):\(reversed ? 9 : 8):5: note: `Profile` declares `cache: Cache` here.
			"""
		}
	}

	/// `B` forwards a `tag` and builds `A` again, so the function that builds `A` takes `tag`, and `A` calls `Inner`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesTypeWhoseFunctionTakesTheValueAboveTheCall_whenACyclePassesIt(reversed: Bool) async {
		let modules = [
			ModuleFixture(name: "Core", packageName: "Base", swiftFileContent: [
				"public protocol Api {}",
				seamFixtureType(named: "Tag", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Inner", isSeam: true, declarations: ["@Instantiated let api: any Api"]),
			]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "TagReader", declarations: ["@Received let tag: Tag"]),
				seamFixtureType(named: "A", declarations: Self.ordered(["@Instantiated let reader: TagReader", "@Instantiated let inner: Inner", "@Instantiated let bBuilder: Instantiator<B>"], reversed: reversed)),
				seamFixtureType(named: "B", declarations: Self.ordered(["@Forwarded let tag: Tag", "@Instantiated let aBuilder: Instantiator<A>"], reversed: reversed)),
				seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
			].map { "import Core\n\n" + $0 }, dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Received let tag: Tag"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: Self.ordered(["@Instantiated let tag: Tag", "@Instantiated let hub: Hub"], reversed: reversed)),
			].map { "import Core\nimport Feature\n\n" + $0 }, dependencies: ["Core", "Feature"]),
		]
		await expectError(in: modules) { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):10:5: error: `LiveApi` receives `tag: Tag`, which `A`’s builder function takes as a parameter above `Hub`’s call of `Inner`, because a cycle inside `A`’s tree passes it, but `Hub` passes the builder for `Inner`’s `api: any Api` (`api` of `apiBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let tag: Tag` on `Inner`, so SafeDI hands it to the builder, or move `LiveApi` to module `Feature` or a module that `Feature` lists among its SafeDI dependencies, so `Hub` fills the builder itself.
			\(fixtures["Feature"]!["TagReader.swift"]):9:5: note: `TagReader` receives `tag: Tag` here.
			"""
		}
	}

	/// `DefaultFirst` calls `SubB` again and then declares `x`, which reads that `SubB`, and its `SubB`’s builder is the one `Middle` fills for `Top`. One
	/// that declares `x` first hands it over
	/// (`SafeDIToolSeamReenteredFillTests.generate_handsTheValueDeclaredBeforeTheCall_whenAFillBuildsTheLibraryAgain`).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesWhatIsDeclaredBetweenTheBuilderAndTheCall_whenTheReaderReceivesItOnlyIfAvailable() async {
		await expectError(in: Self.modulesCallingAgain(
			valueBetween: true,
			reader: "@Received(onlyIfAvailable: true) let x: X?",
			reversed: true,
		)) { fixtures in
			"""
			\(fixtures["App"]!["DefaultGadget.swift"]):10:5: error: `DefaultGadget` receives `x: X?`, which `DefaultFirst` declares between the builder for `SubA`’s `first: any First` (`first` of `firstBuilder`) and the call by which `DefaultFirst` instantiates `SubB` again (`subB`), but that call passes the builder on as module `Middle` fills it, which cannot hand it `DefaultFirst`’s values. Declare `@Received(onlyIfAvailable: true) let x: X?` on `SubB`, so SafeDI hands it to the builder, or move the type that fulfills `Second`, and the types it instantiates, to module `Feature` or a module that `Feature` lists among its SafeDI dependencies.
			\(fixtures["Middle"]!["DefaultFirst.swift"]):11:5: note: `DefaultFirst` declares `x: X` here.
			"""
		}
	}

	/// `Host` declares `x` too, so every `Top` has one to receive.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_asksForTheValueAboveEveryPlaceOfTheLibrary_whenTheReaderRequiresIt() async {
		await expectError(in: Self.modulesCallingAgain(
			valueBetween: true,
			valueOnHost: true,
			reader: "@Received let x: X",
			reversed: true,
		)) { fixtures in
			"""
			\(fixtures["App"]!["DefaultGadget.swift"]):10:5: error: `DefaultGadget` receives `x: X`, which `DefaultFirst` declares between the builder for `SubA`’s `first: any First` (`first` of `firstBuilder`) and the call by which `DefaultFirst` instantiates `SubB` again (`subB`), but that call passes the builder on as module `Middle` fills it, which cannot hand it `DefaultFirst`’s values. Declare `@Received let x: X` on `SubB`, with `x` declared above every `SubB`, so SafeDI hands it to the builder; receive it only if available on `SubB` and `DefaultGadget`, with `@Received(onlyIfAvailable: true) let x: X?`; or move the type that fulfills `Second`, and the types it instantiates, to module `Feature` or a module that `Feature` lists among its SafeDI dependencies.
			\(fixtures["Middle"]!["DefaultFirst.swift"]):11:5: note: `DefaultFirst` declares `x: X` here.
			"""
		}
	}

	/// `SubA` declares `x` beside the place whose fill calls `SubB` again.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesTypeThePlaceCarriesTheValueFrom_whenItsFillBuildsTheLibraryAgain(reversed: Bool) async {
		await expectError(in: Self.modulesCallingAgain(
			valueBesidePlace: true,
			reader: "@Received(onlyIfAvailable: true) let x: X?",
			reversed: reversed,
			holdsRingEnteredAtTwoTypes: true,
		)) { fixtures in
			"""
			\(fixtures["App"]!["DefaultGadget.swift"]):10:5: error: `DefaultGadget` receives `x: X?`, which the builder for `SubA`’s `first: any First` (`first` of `firstBuilder`) carries from `SubA`, and that builder’s fill instantiates `SubB` again (`subB`). Inline, `DefaultGadget` would read `SubA`’s `x` inside that `SubB`, but the call passes the builder on as module `Middle` fills it, whose scope there does not carry `x`, so `DefaultGadget` would get `nil` or another value. Declare `@Received(onlyIfAvailable: true) let x: X?` on `SubB`, so SafeDI hands it to the builder, or move the type that fulfills `Second`, and the types it instantiates, to module `Feature` or a module that `Feature` lists among its SafeDI dependencies.
			"""
		}
	}

	/// `X`, which `Service` builds, declares a `logger` of its own and builds `Service` again.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_namesLibraryWhoseTreeBuildsTheValue_whenItPassesItsOwnBuilderOnToItself(reversed: Bool) async {
		let modules = SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol UserService {}",
				seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Profile", declarations: ["@Instantiated let userService: any UserService"]),
				seamFixtureType(named: "X", declarations: Self.ordered(["@Instantiated let logger: Logger", "@Instantiated let serviceBuilder: Instantiator<Service>"], reversed: reversed)),
				seamFixtureType(named: "Service", isSeam: true, declarations: Self.ordered(["@Instantiated let xBuilder: Instantiator<X>", "@Instantiated let profile: Profile"], reversed: reversed)),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultUserService", fulfilling: "UserService", declarations: ["@Received let logger: Logger"]),
				seamFixtureType(named: "Root", isRoot: true, declarations: Self.ordered(["@Instantiated let logger: Logger", "@Instantiated let service: Service"], reversed: reversed)),
			],
		)
		await expectError(in: modules) { fixtures in
			"""
			\(fixtures["App"]!["DefaultUserService.swift"]):9:5: error: `DefaultUserService` receives `logger: Logger`, which `Service`’s tree builds where it instantiates `Service` again, but that call passes the builder `Service` takes for `Profile`’s `userService: any UserService` on unchanged, so the caller that fills it cannot hand it those values. Declare `@Received let logger: Logger` on `Service`, so SafeDI hands it to the builder, or move `DefaultUserService` to module `Feature` or a module that `Feature` lists among its SafeDI dependencies, so `Service` fills the builder itself.
			\(fixtures["Feature"]!["X.swift"]):\(reversed ? 9 : 8):5: note: `X` declares `logger: Logger` here.
			"""
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func ordered(_ declarations: [String], reversed: Bool) -> [String] {
		reversed ? declarations.reversed() : declarations
	}

	/// `Top`, which builds `SubA` and `SubB`, whose places `Middle` fills with `DefaultFirst`, which calls `SubB` again, and
	/// `DefaultSecond`, whose own place `App` fills with `DefaultGadget`, which declares `reader`; and the values named `x`
	/// that stand between the two, beside `SubA`’s place, and on `Host`, whose tree calls `Top`. The one between reads `SubB`
	/// only if it’s available, so SafeDI can’t make it before the call.
	private static func modulesCallingAgain(valueBetween: Bool = false, valueBesidePlace: Bool = false, valueOnHost: Bool = false, reader: String, reversed: Bool, holdsRingEnteredAtTwoTypes: Bool = false) -> [ModuleFixture] {
		func besideValue(_ declaration: String, _ hasValue: Bool) -> [String] {
			ordered((hasValue ? ["@Instantiated let x: X"] : []) + [declaration], reversed: reversed)
		}
		let fixture = SafeDIToolSeamReenteredFillTests.Fixture(
			xIsFinalClass: true,
			xDeclarations: valueBetween ? ["@Received(onlyIfAvailable: true) let subB: SubB?"] : [],
			subADeclarations: besideValue("@Instantiated let first: any First", valueBesidePlace),
			topDeclarations: ordered(["@Instantiated let subA: SubA", "@Instantiated let subB: SubB"], reversed: reversed),
			defaultFirstDeclarations: besideValue("@Instantiated let subB: SubB", valueBetween),
			hostDeclarations: besideValue("@Instantiated let top: Top", valueOnHost),
			gadgetDeclarations: [reader],
		)
		return (holdsRingEnteredAtTwoTypes ? fixture.withRingEnteredAtTwoTypes : fixture).modules
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectError(in modules: [ModuleFixture], diagnostics: (_ fixtures: [String: FixturePaths]) -> String) async {
		var files = [URL]()
		defer { filesToDelete += files }
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: diagnostics) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &files)
		}
	}
}
