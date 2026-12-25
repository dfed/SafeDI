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

/// A loop of a library hands a label to each type it builds again, in the form the library itself receives. `Hub`, a library
/// type, builds `A`, `A` builds `Reader`, the place `api` and `B`, and `B` declares `tag` as a lazy wrapper and builds `A`
/// again. `Reader` receives the instance, so the function that builds `A` takes the instance. An app's fill of `api` that
/// receives the wrapper finds no value of the loop's, where the same types in one module hand it `B`'s at every round.
struct SafeDIToolSeamLoopLabelInOneFormTests: ~Copyable {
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

	/// `LiveApi` reads the label in the form the loop takes it, so the app builds, and each round’s `LiveApi` gets the value
	/// the library hands to its place.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsLabelToFillOnce_whenFillReadsItInTheFormTheLoopTakes() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			Self.feature(tagOfB: "SendableLazilyInstantiated<Tag>"),
			Self.app(root: ["@Instantiated let tag: Tag", "@Instantiated let hub: Hub"], fill: [App.Read.instance.declaration]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == [
			"App.swift": generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public convenience init() {
			        let tag = Tag()
			        @Sendable nonisolated func __safeDI_apiSendableBuilder() -> Hub.__safeDI_ApiSendableCarrier<any Api> {
			            .init(aBuilder: { __safeDI_aBuilder() })
			        }
			        @Sendable nonisolated func __safeDI_aBuilder() -> Hub.__safeDI_ApiCarrier_A<any Api> {
			            .init(api: { values_tag, values_reader, values_bBuilder in LiveApi(tag: values_tag) })
			        }
			        func __safeDI_hub() -> Hub {
			            _ = Hub.__safeDI_Hub_59DB0B64ACF8ABE7.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Hub(__safeDI_tag: tag, __safeDI_apiSendableBuilder: __safeDI_apiSendableBuilder())
			        }
			        let hub: Hub = __safeDI_hub()
			        self.init(tag: tag, hub: hub)
			    }
			}
			""",
		])
	}

	@Test(arguments: App.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenFillReadsWrapperOfLabelLibrarysLoopHandsAsInstance(app: App) async {
		guard compileVerificationIsEnabled else { return }
		var files = [URL]()
		defer { filesToDelete += files }
		await withKnownIssue("A library’s loop takes a label only in the forms the library receives, so SafeDI refuses the app (`unpassableCycleLabel`). Once a library hands its fills the wrapper, SafeDI builds the app and needs no `loopLabelsHandedInOneForm`.") {
			let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules, integration: .moduleInfo, filesToDelete: &files)
			let inlineModules = app.modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), dependencies: $0.dependencies) }
			let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			try await expectDifferentialValuesAgree(
				feature: DifferentialValuePath(output: output, modules: app.modules),
				knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
				probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().hub.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()")],
				filesToDelete: &files,
			)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsSameUnpassableCycleLabelInEitherOrder_whenFillReadsWrapperOfLabelLibrarysLoopHandsAsInstance(isReversed: Bool) async {
		let app = App(readerRead: .instance, fillRead: .wrapper, declares: .rootOnly, isReversed: isReversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: @Received property `tag: SendableLazilyInstantiated<Tag>` is received in chain: A -> LiveApi. A dependency cycle builds `A` again beneath `B`, which declares `tag: SendableLazilyInstantiated<Tag>` with the same label, and SafeDI hands each `A` one value of `tag`. `A` and the types it builds receive `tag` as `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag`, which one value cannot carry together. Receive `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["B.swift"]):\(isReversed ? 9 : 8):5: note: `tag: SendableLazilyInstantiated<Tag>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	mutating func generate_throwsUnpassableCycleLabelAtTheFirstReader_whenTypeBeneathFillAndRenameReadTheWrapper() async {
		// `LiveApi` reads nothing itself: `First`, which it builds, renames the wrapper, and `Second` receives it.
		let modules = [
			Self.feature(tagOfB: "SendableLazilyInstantiated<Tag>"),
			Self.app(root: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let hub: Hub"], fill: ["@Instantiated let second: Second", "@Instantiated let first: First"], types: [
				Self.type("First", [App.Read.renamedWrapper.declaration]),
				Self.type("Second", [App.Read.wrapper.declaration]),
			]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["First.swift"]):9:5: error: @Received property `tag: SendableLazilyInstantiated<Tag>` is received in chain: A -> LiveApi -> First. A dependency cycle builds `A` again beneath `B`, which declares `tag: SendableLazilyInstantiated<Tag>` with the same label, and SafeDI hands each `A` one value of `tag`. `A` and the types it builds receive `tag` as `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag`, which one value cannot carry together. Receive `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["B.swift"]):8:5: note: `tag: SendableLazilyInstantiated<Tag>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsUnpassableCycleLabel_whenFillBeneathMiddleLibrarysFillReadsWrapperAndTypeBeneathItReadsInstance(isReversed: Bool) async {
		// `Other` fills `api` with `MiddleApi`, which holds the place `service`, and the app's `LiveService` fills that.
		let modules = [
			Self.feature(tagOfB: "SendableLazilyInstantiated<Tag>", isReversed: isReversed),
			Self.module("Other", [
				"public protocol Service: AnyObject, Sendable {}",
				LibraryAppType("MiddleApi", .fulfilling("Api"), ["@Instantiated public let service: any Service"]).source(reversed: false, isInOneModule: false, isSendable: true),
				Self.type("Middle", isSeam: true, ["@Instantiated public let hub: Hub"]),
			], importing: ["Feature"]),
			Self.module("App", [
				LibraryAppType("LiveService", .fulfilling("Service"), [App.Read.wrapper.declaration, "@Instantiated let reader: Reader"]).source(reversed: isReversed, isInOneModule: false, isSendable: true),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let middle: Middle"], conformances: ", @unchecked Sendable"),
			], importing: ["Feature", "Other"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveService.swift"]):\(isReversed ? 12 : 11):5: error: @Received property `tag: SendableLazilyInstantiated<Tag>` is received in chain: A -> MiddleApi -> LiveService. A dependency cycle builds `A` again beneath `B`, which declares `tag: SendableLazilyInstantiated<Tag>` with the same label, and SafeDI hands each `A` one value of `tag`. `A` and the types it builds receive `tag` as `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag`, which one value cannot carry together. Receive `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["B.swift"]):\(isReversed ? 9 : 8):5: note: `tag: SendableLazilyInstantiated<Tag>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A root builds `Hub` and `Upper`, whose library keeps a type of its own above `Hub`. No loop builds that type again, so
	/// its name, that of a type the loop takes the label into or another, doesn't decide whether the two calls share the
	/// functions of `Hub`'s levels.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesSharedFunctionsAsForDistinctNames_whenLibraryKeepsTypeOfTheNameOfOneTheLoopBuildsAgain(isReversed: Bool) async throws {
		var files = [String]()
		for keptName in ["A", "Shelf"] {
			let output = try await executeSafeDIToolMultiModuleTest(modules: Self.libraryAboveKeepingType(named: keptName, isReversed: isReversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
			let file = try #require(output.modules["App"]?.generatedFiles["App.swift"])
			files.append(file.replacing(#/_[0-9A-F]{16}(?![0-9A-Za-z])/#, with: "").replacing("Shelf", with: "A"))
		}
		#expect(files[0] == files[1])
	}

	/// The first reader of the label is the same for all six functions, so every error stands at one place in the source, and
	/// their texts order them.
	@Test
	mutating func generate_throwsUnpassableCycleLabelsInTheOrderOfTheirTexts_whenSixLoopsShareOneReader() async {
		let indices = 0..<6
		let modules = [
			Self.featureOfTypesSharingReader(indices.map { index in
				("Page\(index)", ["@Instantiated public let tagged\(5 - index)Builder: SendableInstantiator<Tagged\(5 - index)>"])
			}, declaringTagAgain: indices.map { index in
				("Tagged\(index)", ["@Instantiated public let page\(5 - index)Builder: SendableInstantiator<Page\(5 - index)>"])
			}),
			Self.app(root: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let hub: Hub"], fill: [App.Read.wrapper.declaration]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			indices.map { Self.diagnostic(page: "Page\($0)", tagged: "Tagged\(5 - $0)", fixtures: fixtures) }.joined(separator: "\n")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The library keeps the types of its loop to itself, and the app declares a type of the name of one of them. The app's
	/// run spells the library's type of that name with its module's.
	@Test(arguments: ["A", "B", "Reader"])
	mutating func generate_throwsUnpassableCycleLabel_whenAppDeclaresTypeOfTheNameOfOneTheLibrarysLoopKeeps(name: String) async {
		let modules = [
			Self.featureKeepingItsLoop(isReversed: false),
			Self.app(root: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let own: \(name)", "@Instantiated let hub: Hub"], fill: [App.Read.wrapper.declaration], types: [Self.type(name)]),
		]
		let (a, b) = (name == "A" ? "Feature.A" : "A", name == "B" ? "Feature.B" : "B")
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: @Received property `tag: SendableLazilyInstantiated<Tag>` is received in chain: \(a) -> LiveApi. A dependency cycle builds `\(a)` again beneath `\(b)`, which declares `tag: SendableLazilyInstantiated<Tag>` with the same label, and SafeDI hands each `\(a)` one value of `tag`. `\(a)` and the types it builds receive `tag` as `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag`, which one value cannot carry together. Receive `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["B.swift"]):8:5: note: `tag: SendableLazilyInstantiated<Tag>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The library keeps the types of its loop to itself, and so does the library above it, whose type of one of their names
	/// builds `Hub`. The library's file says which type takes the label for a place, and not in which module, so SafeDI finds
	/// each type of that name on the way.
	@Test(arguments: ["A", "B", "Reader", "Shelf"], [false, true])
	mutating func generate_throwsUnpassableCycleLabel_whenLibraryAboveKeepsTypeOfTheNameOfOneTheLibrarysLoopKeeps(name: String, isReversed: Bool) async {
		let modules = [
			Self.featureKeepingItsLoop(isReversed: isReversed),
			Self.module("Shell", [
				Self.keptType(name, ["@Instantiated let hub: Hub"]),
				Self.type("Upper", isSeam: true, ["@Instantiated let kept: \(name)"]).replacingOccurrences(of: "public init(", with: "init("),
			], importing: ["Feature"]),
			Self.app(root: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let upper: Upper"], fill: [App.Read.wrapper.declaration], isReversed: isReversed, importing: ["Feature", "Shell"]),
		]
		let (a, b) = (name == "A" ? "Feature.A" : "A", name == "B" ? "Feature.B" : "B")
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):10:5: error: @Received property `tag: SendableLazilyInstantiated<Tag>` is received in chain: \(a) -> LiveApi. A dependency cycle builds `\(a)` again beneath `\(b)`, which declares `tag: SendableLazilyInstantiated<Tag>` with the same label, and SafeDI hands each `\(a)` one value of `tag`. `\(a)` and the types it builds receive `tag` as `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag`, which one value cannot carry together. Receive `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["B.swift"]):\(isReversed ? 9 : 8):5: note: `tag: SendableLazilyInstantiated<Tag>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Each library above `Hub` keeps a type of the name of one that `Hub`'s loop hands the label, so each adds a parameter of
	/// its own to the function that all their calls share. One more library costs the same whatever the count of the others.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_addsToTheSharedFunctionWhatEachCallAdds_whenEveryLibraryAboveKeepsTypeOfTheNameOfOneInTheLoop() async {
		var steps = [Int]()
		for libraries in [5, 10, 20] {
			await steps.append(stepsAnsweringReads(of: Self.librariesKeepingTypeOfTheNameOfOneInTheLoop(count: libraries), countedAs: .comparingLibraryLevels))
		}
		#expect(steps == [234, 474, 954])
	}

	/// The library also builds the type that holds the place outside the loop, so its file lists the place by that way or by
	/// the loop's, as the names, the forms and the order of the two properties decide.
	@Test(arguments: ["aBuilder: SendableInstantiator<Card>", "cardBuilder: SendableInstantiator<Card>", "zBuilder: SendableInstantiator<Card>", "card: Card"], [false, true])
	mutating func generate_throwsUnpassableCycleLabel_whenLibraryAlsoReachesPlaceOutsideTheLoop(wayOutside: String, isReversed: Bool) async {
		let modules = [
			Self.featureReachingPlaceTwice(wayOutside: wayOutside, isReversed: isReversed),
			Self.app(root: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let hub: Hub"], fill: [App.Read.wrapper.declaration], isReversed: isReversed),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: @Received property `tag: SendableLazilyInstantiated<Tag>` is received in chain: Page -> Card -> LiveApi. A dependency cycle builds `Page` again beneath `Step`, which declares `tag: SendableLazilyInstantiated<Tag>` with the same label, and SafeDI hands each `Page` one value of `tag`. `Page` and the types it builds receive `tag` as `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag`, which one value cannot carry together. Receive `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["Step.swift"]):\(isReversed ? 9 : 8):5: note: `tag: SendableLazilyInstantiated<Tag>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Where the loop's builders are plain, the place has one builder for both ways, and the library's file tells what the way
	/// of the later property holds beside the first's.
	@Test(arguments: ["card: Card", "side: Side", "cardBuilder: Instantiator<Card>"], [false, true])
	mutating func generate_throwsUnpassableCycleLabel_whenLibraryAlsoReachesPlaceOutsideLoopOfPlainBuilders(wayOutside: String, isReversed: Bool) async {
		let modules = [
			Self.featureReachingPlaceTwice(wayOutside: wayOutside, isReversed: isReversed, loopBuilder: "Instantiator"),
			Self.app(root: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let hub: Hub"], fill: [App.Read.wrapper.declaration]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: @Received property `tag: SendableLazilyInstantiated<Tag>` is received in chain: Page -> Card -> LiveApi. A dependency cycle builds `Page` again beneath `Step`, which declares `tag: SendableLazilyInstantiated<Tag>` with the same label, and SafeDI hands each `Page` one value of `tag`. `Page` and the types it builds receive `tag` as `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag`, which one value cannot carry together. Receive `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["Step.swift"]):\(isReversed ? 9 : 8):5: note: `tag: SendableLazilyInstantiated<Tag>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A library above passes the place up, with what each way to it holds, and keeps a type of the name of one in the loop.
	@Test(arguments: ["Page", "Shelf"], [false, true])
	mutating func generate_throwsUnpassableCycleLabel_whenLibraryAboveHandsOnPlaceAlsoReachedOutsideTheLoop(name: String, isReversed: Bool) async {
		let modules = [
			Self.featureReachingPlaceTwice(wayOutside: "cardBuilder: SendableInstantiator<Card>", isReversed: isReversed, keepsPage: true),
			Self.module("Shell", [
				Self.keptType(name, ["@Instantiated let hub: Hub"]),
				Self.type("Upper", isSeam: true, ["@Instantiated let kept: \(name)"]).replacingOccurrences(of: "public init(", with: "init("),
			], importing: ["Feature"]),
			Self.app(root: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let upper: Upper"], fill: [App.Read.wrapper.declaration], isReversed: isReversed, importing: ["Feature", "Shell"]),
		]
		let page = name == "Page" ? "Feature.Page" : "Page"
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):10:5: error: @Received property `tag: SendableLazilyInstantiated<Tag>` is received in chain: \(page) -> Card -> LiveApi. A dependency cycle builds `\(page)` again beneath `Step`, which declares `tag: SendableLazilyInstantiated<Tag>` with the same label, and SafeDI hands each `\(page)` one value of `tag`. `\(page)` and the types it builds receive `tag` as `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag`, which one value cannot carry together. Receive `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["Step.swift"]):\(isReversed ? 9 : 8):5: note: `tag: SendableLazilyInstantiated<Tag>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A library above passes the place of a loop of plain builders up, whose first way does not lead through the loop.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnpassableCycleLabel_whenLibraryAboveHandsOnPlaceAlsoReachedOutsideLoopOfPlainBuilders(isReversed: Bool) async {
		let modules = [
			Self.featureReachingPlaceTwice(wayOutside: "card: Card", isReversed: isReversed, loopBuilder: "Instantiator"),
			Self.module("Shell", [
				Self.type("Shelf", ["@Instantiated let hub: Hub"]),
				Self.type("Upper", isSeam: true, ["@Instantiated let shelf: Shelf"]),
			], importing: ["Feature"]),
			Self.app(root: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let upper: Upper"], fill: [App.Read.wrapper.declaration], importing: ["Feature", "Shell"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):10:5: error: @Received property `tag: SendableLazilyInstantiated<Tag>` is received in chain: Page -> Card -> LiveApi. A dependency cycle builds `Page` again beneath `Step`, which declares `tag: SendableLazilyInstantiated<Tag>` with the same label, and SafeDI hands each `Page` one value of `tag`. `Page` and the types it builds receive `tag` as `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag`, which one value cannot carry together. Receive `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["Step.swift"]):\(isReversed ? 9 : 8):5: note: `tag: SendableLazilyInstantiated<Tag>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The shared function's body takes every parameter that its calls add, each once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesBackEachAddedParameterOnce_whenEveryLibraryAboveKeepsTypeOfTheNameOfOneInTheLoop() async {
		var steps = [Int]()
		for libraries in [5, 10, 20] {
			await steps.append(stepsAnsweringReads(of: Self.librariesKeepingTypeOfTheNameOfOneInTheLoop(count: libraries), countedAs: .bindingTypeBodies))
		}
		#expect(steps == [483, 858, 1_608])
	}

	@Test(arguments: [1, 3])
	mutating func generate_throwsOneUnpassableCycleLabel_whenCallsOfSeveralLibrariesShareTheFunctionOfTheLoop(libraries: Int) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):\(libraries + 9):5: error: @Received property `tag: SendableLazilyInstantiated<Tag>` is received in chain: Feature.A -> LiveApi. A dependency cycle builds `Feature.A` again beneath `B`, which declares `tag: SendableLazilyInstantiated<Tag>` with the same label, and SafeDI hands each `Feature.A` one value of `tag`. `Feature.A` and the types it builds receive `tag` as `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag`, which one value cannot carry together. Receive `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["B.swift"]):8:5: note: `tag: SendableLazilyInstantiated<Tag>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.librariesKeepingTypeOfTheNameOfOneInTheLoop(count: libraries), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Both calls share the loop's functions, whose place hands its fill the `tag` of the round it is built in.
	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheLabelOfItsRound_whenLibrarysLoopTakesTheLabel(integration: MultiModuleIntegration) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.libraryAboveKeepingType(named: "A", isReversed: false), integration: integration, filesToDelete: &filesToDelete)
		func remark(_ module: String, _ type: String) -> String {
			switch integration {
			case .moduleInfo:
				"// If this line does not compile, compile the code SafeDI generates for module \(module) into \(module): under Bazel, add \(module)’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes."
			case .swiftPackagePlugin:
				"// If this line does not compile, add the SafeDI plugin to the target that declares \(type)."
			}
		}
		#expect(output.modules["App"]?.generatedFiles == [integration == .moduleInfo ? "App.swift" : "Root+SafeDI.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(Outer)
		import Outer
		#endif

		extension Root {
		    public convenience init() {
		        let tag = Tag()
		        @Sendable nonisolated func __safeDI_apiSendableBuilder() -> Hub.__safeDI_ApiSendableCarrier<any Api> {
		            .init(aBuilder: { __safeDI_aBuilder() })
		        }
		        @Sendable nonisolated func __safeDI_aBuilder() -> Hub.__safeDI_ApiCarrier_A<any Api> {
		            .init(api: { values in LiveApi(tag: values.tag) })
		        }
		        func __safeDI_hub() -> Hub {
		            _ = Hub.__safeDI_Hub_31B9F41B494BA877.self \(remark("Feature", "Hub"))
		            return Hub(__safeDI_tag: tag, __safeDI_apiSendableBuilder: __safeDI_apiSendableBuilder())
		        }
		        let hub: Hub = __safeDI_hub()
		        @Sendable nonisolated func __safeDI_apiSendableBuilder_() -> Upper.__safeDI_ApiSendableCarrier<any Api> {
		            .init(kept_Sendable: __safeDI_kept_Sendable())
		        }
		        @Sendable nonisolated func __safeDI_kept_Sendable() -> Upper.__safeDI_ApiSendableCarrier_A<any Api> {
		            .init(hub_Sendable: __safeDI_apiSendableBuilder())
		        }
		        func __safeDI_upper() -> Upper {
		            _ = Upper.__safeDI_Upper_B539E6C263D40A60.self \(remark("Outer", "Upper"))
		            return Upper(__safeDI_tag: tag, __safeDI_apiSendableBuilder: __safeDI_apiSendableBuilder_())
		        }
		        let upper: Upper = __safeDI_upper()
		        @Sendable nonisolated func __safeDI_tag() -> Tag {
		            Tag()
		        }
		        func __safeDI_panel() -> Panel {
		            let tag = SendableLazilyInstantiated<Tag>(__safeDI_tag)
		            let page = Page(tag: tag)
		            return Panel(tag: tag, page: page)
		        }
		        let panel: Panel = __safeDI_panel()
		        self.init(tag: tag, hub: hub, upper: upper, panel: panel)
		    }
		}
		"""])
	}

	/// The type a loop takes a label for is looked up among the types on the way to a place, once for each place.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksOnceAtEachTypeOnTheWay_whenLibrarysLoopHoldsItsPlaceBeneathOtherTypes() async {
		var steps = [Int]()
		for typesOnTheWay in [10, 20, 40] {
			let modules = [
				Self.module("Feature", [
					"public protocol Api: AnyObject, Sendable {}",
					Self.type("Tag"),
					Self.type("Reader", ["@Received let tag: Tag"]),
					Self.type("A", ["@Instantiated let link0: Link0", "@Instantiated let reader: Reader", "@Instantiated let bBuilder: SendableInstantiator<B>"]),
					Self.type("B", ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let aBuilder: SendableInstantiator<A>"]),
					Self.type("Hub", isSeam: true, ["@Instantiated let aBuilder: SendableInstantiator<A>"]),
				] + (0..<typesOnTheWay).map { index in
					Self.type("Link\(index)", [index + 1 < typesOnTheWay ? "@Instantiated let link\(index + 1): Link\(index + 1)" : "@Instantiated let api: any Api"])
				}),
				Self.app(root: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let hub: Hub"], fill: [App.Read.wrapper.declaration]),
			]
			await steps.append(stepsAnsweringReads(of: modules, countedAs: .comparingLibraryLevels))
		}
		#expect(steps == [90, 150, 270])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksAtNoTypeOutsideTheLoop_whenLibraryHoldsTypesTheLoopDoesNotBuild() async {
		var steps = [Int]()
		for unrelatedTypes in [100, 200, 400] {
			await steps.append(stepsAnsweringReads(of: [
				Self.feature(tagOfB: "SendableLazilyInstantiated<Tag>", types: (0..<unrelatedTypes).map { Self.type("Unrelated\($0)") }),
				Self.app(root: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let hub: Hub"], fill: [App.Read.wrapper.declaration]),
			]))
		}
		#expect(steps == [78, 78, 78])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInWorkThatGrowsWithTheLoop_whenEachTypeOfTheLoopHoldsAPlaceThatReadsTheLabel() async {
		// `Hub` builds the first of `count` types, each of which holds a place and builds the next in a builder, and the last
		// builds the first again beneath a declaration of the label.
		var steps = [Int]()
		for count in [4, 8, 16] {
			await steps.append(stepsAnsweringReads(of: Self.loop(ofPlaces: count)))
		}
		#expect(steps == [186, 326, 606])
	}

	// MARK: Fixtures

	/// One of the 48 apps of this shape: who reads the label how, and who declares it above the loop.
	struct App: CaseIterable, CustomTestStringConvertible {
		enum Read: CaseIterable {
			case instance
			case instanceOnlyIfAvailable
			case renamedInstanceOnlyIfAvailable
			case wrapper
			case renamedWrapper

			var declaration: String {
				switch self {
				case .instance:
					"@Received public let tag: Tag"
				case .instanceOnlyIfAvailable:
					"@Received(onlyIfAvailable: true) public let tag: Tag?"
				case .renamedInstanceOnlyIfAvailable:
					"@Received(fulfilledByDependencyNamed: \"tag\", ofType: Tag.self, onlyIfAvailable: true) public let plainTag: Tag?"
				case .wrapper:
					"@Received public let tag: SendableLazilyInstantiated<Tag>"
				case .renamedWrapper:
					"@Received(fulfilledByDependencyNamed: \"tag\", ofType: SendableLazilyInstantiated<Tag>.self) public let lazyTag: SendableLazilyInstantiated<Tag>"
				}
			}
		}

		enum Declares: CaseIterable {
			case rootOnly
			case hubOnly
			case hubAndRootsInstance
			case hubAndRootsWrapper

			var hub: [String] {
				switch self {
				case .rootOnly:
					[]
				case .hubOnly, .hubAndRootsInstance, .hubAndRootsWrapper:
					["@Instantiated public let tag: SendableLazilyInstantiated<Tag>"]
				}
			}

			var root: [String] {
				switch self {
				case .hubOnly:
					[]
				case .hubAndRootsInstance:
					["@Instantiated public let tag: Tag"]
				case .rootOnly, .hubAndRootsWrapper:
					["@Instantiated public let tag: SendableLazilyInstantiated<Tag>"]
				}
			}
		}

		let readerRead: Read
		let fillRead: Read
		let declares: Declares
		let isReversed: Bool

		static var allCases: [App] {
			[Read.instance, .instanceOnlyIfAvailable, .renamedInstanceOnlyIfAvailable].flatMap { readerRead in
				[Read.wrapper, .renamedWrapper].flatMap { fillRead in
					Declares.allCases.flatMap { declares in
						[false, true].map { App(readerRead: readerRead, fillRead: fillRead, declares: declares, isReversed: $0) }
					}
				}
			}
		}

		var testDescription: String {
			"\(readerRead), \(fillRead), \(declares)\(isReversed ? ", reversed" : "")"
		}

		var modules: [ModuleFixture] {
			[
				SafeDIToolSeamLoopLabelInOneFormTests.feature(readerRead: readerRead, tagOfB: "SendableLazilyInstantiated<Tag>", hub: declares.hub, isReversed: isReversed),
				SafeDIToolSeamLoopLabelInOneFormTests.app(root: declares.root + ["@Instantiated public let hub: Hub"], fill: [fillRead.declaration], isReversed: isReversed),
			]
		}
	}

	/// One of the apps in which a library type that holds a place opens a loop that builds it again.
	struct OwnPlaceInLoop: CaseIterable, CustomTestStringConvertible {
		let placeIsOnlyIfAvailable: Bool
		let readIsOnlyIfAvailable: Bool
		let isReversed: Bool

		static var allCases: [OwnPlaceInLoop] {
			[false, true].flatMap { placeIsOnlyIfAvailable in
				[false, true].flatMap { readIsOnlyIfAvailable in
					[false, true].map { OwnPlaceInLoop(placeIsOnlyIfAvailable: placeIsOnlyIfAvailable, readIsOnlyIfAvailable: readIsOnlyIfAvailable, isReversed: $0) }
				}
			}
		}

		var testDescription: String {
			"\(placeIsOnlyIfAvailable ? "optional" : "required") place, \(readIsOnlyIfAvailable ? "optional" : "required") read\(isReversed ? ", reversed" : "")"
		}

		/// - Parameters:
		///   - card: What `Card` declares besides its place and `Hub`.
		///   - step: What `Step` declares besides the page it builds again.
		func modules(card: [String], step: [String]) -> [ModuleFixture] {
			[
				SafeDIToolSeamLoopLabelInOneFormTests.module("Feature", [
					"public protocol Api: AnyObject, Sendable {}",
					SafeDIToolSeamLoopLabelInOneFormTests.type("Tag"),
					SafeDIToolSeamLoopLabelInOneFormTests.type("Card", isSeam: true, card + [placeIsOnlyIfAvailable ? "@Instantiated(onlyIfAvailable: true) public let api: (any Api)?" : "@Instantiated public let api: any Api", "@Instantiated public let hubBuilder: SendableInstantiator<Hub>"], isReversed: isReversed),
					SafeDIToolSeamLoopLabelInOneFormTests.type("Hub", isSeam: true, ["@Instantiated public let pageBuilder: SendableInstantiator<Page>"]),
					SafeDIToolSeamLoopLabelInOneFormTests.type("Page", ["@Instantiated public let card: Card", "@Instantiated public let stepBuilder: SendableInstantiator<Step>"], isReversed: isReversed),
					SafeDIToolSeamLoopLabelInOneFormTests.type("Step", step + ["@Instantiated public let pageBuilder: SendableInstantiator<Page>"], isReversed: isReversed),
				]),
				SafeDIToolSeamLoopLabelInOneFormTests.app(
					root: ["@Instantiated public let tag: SendableLazilyInstantiated<Tag>", "@Instantiated public let card: Card"],
					fill: [readIsOnlyIfAvailable ? "@Received(onlyIfAvailable: true) public let tag: SendableLazilyInstantiated<Tag>?" : "@Received public let tag: SendableLazilyInstantiated<Tag>"],
					isReversed: isReversed,
				),
			]
		}
	}

	/// Compares the values of `modules`, an `OwnPlaceInLoop`, with those of the same types built inline: the first `Card`’s, and
	/// those of the pages of three rounds of the loop.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectInlineValuesInThreeRounds(of modules: [ModuleFixture]) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &files)
		let inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		let page = "Root().card.hubBuilder.instantiate().pageBuilder.instantiate()"
		let nextPage = ".stepBuilder.instantiate().pageBuilder.instantiate()"
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe(page), DifferentialValueProbe("\(page)\(nextPage)"), DifferentialValueProbe("\(page)\(nextPage)\(nextPage)")],
			filesToDelete: &files,
		)
	}

	private static func feature(readerRead: App.Read = .instance, tagOfB: String, hub: [String] = [], types: [String] = [], isReversed: Bool = false) -> ModuleFixture {
		module("Feature", [
			"public protocol Api: AnyObject, Sendable {}",
			type("Tag"),
			type("Reader", [readerRead.declaration]),
			type("A", ["@Instantiated public let api: any Api", "@Instantiated public let reader: Reader", "@Instantiated public let bBuilder: SendableInstantiator<B>"], isReversed: isReversed),
			type("B", ["@Instantiated public let tag: \(tagOfB)", "@Instantiated public let aBuilder: SendableInstantiator<A>"], isReversed: isReversed),
			type("Hub", isSeam: true, hub + ["@Instantiated public let aBuilder: SendableInstantiator<A>"], isReversed: isReversed),
		] + types)
	}

	/// A library whose `Hub` builds each of `pages`, which hold the place and receive the instance, and whose `taggedTypes`
	/// declare the label again as a lazy wrapper.
	private static func featureOfTypesSharingReader(_ pages: [(name: String, declarations: [String])], declaringTagAgain taggedTypes: [(name: String, declarations: [String])]) -> ModuleFixture {
		module("Feature", [
			"public protocol Api: AnyObject, Sendable {}",
			type("Tag"),
			type("Reader", [App.Read.instance.declaration]),
			type("Hub", isSeam: true, pages.indices.map { "@Instantiated public let page\($0)Builder: SendableInstantiator<Page\($0)>" }),
		]
			+ pages.map { type($0.name, ["@Instantiated public let api: any Api", "@Instantiated public let reader: Reader"] + $0.declarations) }
			+ taggedTypes.map { type($0.name, ["@Instantiated public let tag: SendableLazilyInstantiated<Tag>"] + $0.declarations) })
	}

	/// The error for the function that builds `page`, whose loop declares the label again in `tagged`.
	private static func diagnostic(page: String, tagged: String, fixtures: [String: FixturePaths]) -> String {
		"""
		\(fixtures["App"]!["LiveApi.swift"]):9:5: error: @Received property `tag: SendableLazilyInstantiated<Tag>` is received in chain: \(page) -> LiveApi. A dependency cycle builds `\(page)` again beneath `\(tagged)`, which declares `tag: SendableLazilyInstantiated<Tag>` with the same label, and SafeDI hands each `\(page)` one value of `tag`. `\(page)` and the types it builds receive `tag` as `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag`, which one value cannot carry together. Receive `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag` under different labels to fix.
		\(fixtures["Feature"]!["\(tagged).swift"]):8:5: note: `tag: SendableLazilyInstantiated<Tag>` is declared here
		"""
	}

	/// The library with a loop of types that only it names.
	private static func featureKeepingItsLoop(isReversed: Bool) -> ModuleFixture {
		module("Feature", [
			"public protocol Api: AnyObject, Sendable {}",
			type("Tag"),
			keptType("Reader", ["@Received let tag: Tag"]),
			keptType("A", ["@Instantiated let api: any Api", "@Instantiated let reader: Reader", "@Instantiated let bBuilder: SendableInstantiator<B>"], isReversed: isReversed),
			keptType("B", ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let aBuilder: SendableInstantiator<A>"], isReversed: isReversed),
			type("Hub", isSeam: true, ["@Instantiated let aBuilder: SendableInstantiator<A>"]).replacingOccurrences(of: "public init(", with: "init("),
		])
	}

	/// `Card` is a library type itself. `Outer`, a library above, calls it and `Hub`, whose loop builds `Card` again beneath
	/// `Step`’s `tag`. The app hands `Card`’s place one builder for both, whichever of the two properties comes first.
	@Test(arguments: [false, true])
	mutating func generate_throwsValueDeclaredInTheLoop_whenLibraryAboveCallsTheLibraryOfThePlaceBesideTheLoop(isReversed: Bool) async {
		let modules = [
			Self.module("Feature", [
				"public protocol Api: AnyObject, Sendable {}",
				Self.type("Tag"),
				Self.type("Card", isSeam: true, ["@Instantiated let api: any Api"]),
				Self.type("Page", ["@Instantiated let card: Card", "@Instantiated let stepBuilder: SendableInstantiator<Step>"]),
				Self.type("Step", ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let pageBuilder: SendableInstantiator<Page>"]),
				Self.type("Hub", isSeam: true, ["@Instantiated let pageBuilder: SendableInstantiator<Page>"]),
			]),
			Self.module("Shell", [
				Self.type("Outer", isSeam: true, ["@Instantiated let cardBuilder: SendableInstantiator<Card>", "@Instantiated let hub: Hub"], isReversed: isReversed),
			], importing: ["Feature"]),
			Self.app(root: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let outer: Outer"], fill: [App.Read.wrapper.declaration], isReversed: false, importing: ["Feature", "Shell"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):10:5: error: `LiveApi` receives `tag: SendableLazilyInstantiated<Tag>`, which `Step` declares between where `Hub` instantiates `pageBuilder: SendableInstantiator<Page>` and where `Step` instantiates it again. Inline, the `Page` built again receives `Step`’s `tag`, but SafeDI hands the builder for `Card`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let tag: SendableLazilyInstantiated<Tag>` on `Card`, so each `Page` passes its `Card` the `tag` of its own level, which the builder is then handed, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Step.swift"]):8:5: note: `Step` declares `tag: SendableLazilyInstantiated<Tag>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Card` is a library type itself, holds the place and opens `Hub`, whose loop builds `Card` again beneath `Step`’s `tag`.
	/// It receives the `tag` of its own round and hands it to its place.
	@Test(arguments: OwnPlaceInLoop.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValuesInEachRound_whenLibraryTypeTheLoopBuildsAgainReceivesWhatTheLoopDeclares(app: OwnPlaceInLoop) async throws {
		guard compileVerificationIsEnabled else { return }
		try await expectInlineValuesInThreeRounds(of: app.modules(card: ["@Received public let tag: SendableLazilyInstantiated<Tag>"], step: ["@Instantiated public let tag: SendableLazilyInstantiated<Tag>"]))
	}

	/// A loop that only receives the label hands every round the value of the first, which the app’s builder holds.
	@Test(arguments: OwnPlaceInLoop.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValuesInEachRound_whenLoopThatBuildsTheLibraryTypeAgainOnlyReceivesTheLabel(app: OwnPlaceInLoop) async throws {
		guard compileVerificationIsEnabled else { return }
		try await expectInlineValuesInThreeRounds(of: app.modules(card: [], step: ["@Received public let tag: SendableLazilyInstantiated<Tag>"]))
	}

	/// The library whose type `Card` holds the place, built by `Page`, a type of the loop, and by `Hub` itself through its
	/// property `wayOutside`.
	private static func featureReachingPlaceTwice(wayOutside: String, isReversed: Bool, keepsPage: Bool = false, loopBuilder: String = "SendableInstantiator") -> ModuleFixture {
		let pageDeclarations = ["@Instantiated let card: Card", "@Instantiated let reader: Reader", "@Instantiated let stepBuilder: \(loopBuilder)<Step>"]
		let hub = type("Hub", isSeam: true, ["@Instantiated let \(wayOutside)", "@Instantiated let pageBuilder: \(loopBuilder)<Page>"], isReversed: isReversed)
		let step = ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let pageBuilder: \(loopBuilder)<Page>"]
		return module("Feature", [
			"public protocol Api: AnyObject, Sendable {}",
			type("Tag"),
			type("Reader", ["@Received let tag: Tag"]),
			type("Card", ["@Instantiated let api: any Api"]),
			type("Side", ["@Instantiated let card: Card"]),
			keepsPage ? keptType("Page", pageDeclarations, isReversed: isReversed) : type("Page", pageDeclarations, isReversed: isReversed),
			keepsPage ? keptType("Step", step, isReversed: isReversed) : type("Step", step, isReversed: isReversed),
			keepsPage ? hub.replacingOccurrences(of: "public init(", with: "init(") : hub,
		])
	}

	/// A library whose `Upper` builds `Hub` beneath a type of its own, and an app whose root builds both.
	private static func libraryAboveKeepingType(named keptName: String, isReversed: Bool) -> [ModuleFixture] {
		[
			featureKeepingItsLoop(isReversed: isReversed),
			module("Outer", [
				keptType(keptName, ["@Instantiated let hub: Hub"]),
				type("Upper", isSeam: true, ["@Instantiated let kept: \(keptName)"]).replacingOccurrences(of: "public init(", with: "init("),
			], importing: ["Feature"]),
			app(
				root: ["@Instantiated let tag: Tag", "@Instantiated let hub: Hub", "@Instantiated let upper: Upper", "@Instantiated let panel: Panel"],
				fill: [App.Read.instance.declaration],
				types: [
					type("Panel", ["@Instantiated public let tag: SendableLazilyInstantiated<Tag>", "@Instantiated public let page: Page"]),
					type("Page", [App.Read.wrapper.declaration]),
				],
				isReversed: isReversed,
				importing: ["Feature", "Outer"],
			),
		]
	}

	/// `count` libraries above `Hub` that each keep a type of the name of one in its loop, and an app that builds all of them.
	private static func librariesKeepingTypeOfTheNameOfOneInTheLoop(count: Int) -> [ModuleFixture] {
		let names = (0..<count).map { "Shell\($0)" }
		return [featureKeepingItsLoop(isReversed: false)] + names.enumerated().map { index, name in
			module(name, [
				keptType("A", ["@Instantiated let hub: Hub"]),
				type("Upper\(index)", isSeam: true, ["@Instantiated let kept: A"]).replacingOccurrences(of: "public init(", with: "init("),
			], importing: ["Feature"])
		} + [
			app(root: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>"] + names.indices.map { "@Instantiated let upper\($0): Upper\($0)" }, fill: [App.Read.wrapper.declaration], importing: ["Feature"] + names),
		]
	}

	private static func app(root: [String], fill: [String], types: [String] = [], isReversed: Bool = false, importing libraries: [String] = ["Feature"]) -> ModuleFixture {
		module("App", types + [
			LibraryAppType("LiveApi", .fulfilling("Api"), fill).source(reversed: isReversed, isInOneModule: false, isSendable: true),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: isReversed ? root.reversed() : root, conformances: ", @unchecked Sendable"),
		], importing: libraries)
	}

	private static func loop(ofPlaces count: Int) -> [ModuleFixture] {
		[
			module("Feature", [
				"public protocol Api: AnyObject, Sendable {}",
				type("Tag"),
				type("Reader", [App.Read.instance.declaration]),
				type("Last", ["@Instantiated public let tag: SendableLazilyInstantiated<Tag>", "@Instantiated public let member0Builder: SendableInstantiator<Member0>"]),
				type("Hub", isSeam: true, ["@Instantiated public let member0Builder: SendableInstantiator<Member0>"]),
			] + (0..<count).map { index in
				type("Member\(index)", [
					"@Instantiated public let api: any Api",
					"@Instantiated public let reader: Reader",
					index == count - 1 ? "@Instantiated public let lastBuilder: SendableInstantiator<Last>" : "@Instantiated public let member\(index + 1)Builder: SendableInstantiator<Member\(index + 1)>",
				])
			}),
			module("App", [
				LibraryAppType("LiveApi", .fulfilling("Api"), [App.Read.wrapper.declaration]).source(reversed: false, isInOneModule: false, isSendable: true),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let hub: Hub"], conformances: ", @unchecked Sendable"),
			], importing: ["Feature"]),
		]
	}

	private static func type(_ name: String, isSeam: Bool = false, _ declarations: [String] = [], isReversed: Bool = false) -> String {
		seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: isReversed ? declarations.reversed() : declarations, conformances: ", @unchecked Sendable")
	}

	/// A type that only its own module names.
	private static func keptType(_ name: String, _ declarations: [String], isReversed: Bool = false) -> String {
		type(name, declarations, isReversed: isReversed).replacingOccurrences(of: "public ", with: "")
	}

	private static func module(_ name: String, _ types: [String], importing dependencies: [String] = []) -> ModuleFixture {
		let imports = dependencies.map { "import \($0)\n" }.joined()
		return ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { imports.isEmpty ? $0 : "\(imports)\n\($0)" }, dependencies: dependencies)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The steps SafeDI takes to answer the reads of the bodies of `modules`’ types, which it refuses.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsAnsweringReads(of modules: [ModuleFixture], countedAs step: GenerationWork.Step = .answeringReadsFromAbove) async -> Int {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		await #expect(throws: (any Error).self) {
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
		}
		return work.recorded.filter { $0.step == step }.reduce(0) { $0 + $1.elementCount }
	}
}
