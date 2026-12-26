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

	@Test(arguments: App.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenFillReadsWrapperOfLabelLibrarysLoopHandsAsInstance(app: App) async throws {
		guard compileVerificationIsEnabled else { return }
		try await expectInlineValues(of: app.modules, at: ["Root()", "Root().hub.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"])
	}

	/// What stands around the loop, or beneath the fill, doesn’t matter as long as each declaration a read of the fill can find
	/// is the wrapper.
	@Test(arguments: AppAroundTheLoop.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenOnlyWrappersOfTheLabelStandAroundLibrarysLoop(app: AppAroundTheLoop, isReversed: Bool) async throws {
		guard compileVerificationIsEnabled else { return }
		try await expectInlineValues(of: app.modules(isReversed: isReversed), at: ["Root()"] + app.rounds)
	}

	/// The library above, or the app, has a type of the name of one in the loop, which the library’s file names without its
	/// module. The code is that of an app where the name is another.
	@Test(arguments: ["A", "B", "Reader"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsAppAsForDistinctNames_whenLibraryAboveKeepsTypeOfTheNameOfOneInTheLoopAndFillReadsWrapper(name: String, isReversed: Bool) async throws {
		var files = [String]()
		for keptName in [name, "Shelf"] {
			let output = try await executeSafeDIToolMultiModuleTest(modules: Self.libraryAboveKeepsType(named: keptName, rootDeclaresInstance: false, isReversed: isReversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
			let file = try #require(output.modules["App"]?.generatedFiles["App.swift"])
			files.append(file.replacing(#/_[0-9A-F]{16}(?![0-9A-Za-z])/#, with: "").replacing("_Shelf<", with: "_\(name)<"))
		}
		#expect(files[0] == files[1])
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsSameUnpassableCycleLabelInEitherOrder_whenFillReadsWrapperOfLabelLibrarysLoopHandsAsInstance(isReversed: Bool) async {
		let modules = [
			Self.feature(tagOfB: "SendableLazilyInstantiated<Tag>", isReversed: isReversed),
			Self.app(building: "hub: Hub", rootDeclaresInstance: true, fill: [App.Read.wrapper.declaration], isReversed: isReversed),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):9:5: error: @Received property `tag: SendableLazilyInstantiated<Tag>` is received in chain: A -> LiveApi. A dependency cycle builds `A` again beneath `B`, which declares `tag: SendableLazilyInstantiated<Tag>` with the same label, and SafeDI hands each `A` one value of `tag`. `A` and the types it builds receive `tag` as `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag`, which one value cannot carry together. Receive `tag: SendableLazilyInstantiated<Tag>` and `tag: Tag` under different labels to fix.
			\(fixtures["Feature"]!["B.swift"]):\(isReversed ? 9 : 8):5: note: `tag: SendableLazilyInstantiated<Tag>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	mutating func generate_throwsUnpassableCycleLabelAtTheFirstReader_whenTypeBeneathFillAndRenameReadTheWrapper() async {
		let modules = Self.readersBeneathTheFill(rootDeclaresInstance: true)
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
		let modules = Self.fillBeneathMiddleLibrarysFill(rootDeclaresInstance: true, isReversed: isReversed)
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
		let modules = Self.sixLoopsSharingReader(rootDeclaresInstance: true)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			(0..<6).map { Self.diagnostic(page: "Page\($0)", tagged: "Tagged\(5 - $0)", fixtures: fixtures) }.joined(separator: "\n")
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
			Self.app(building: "own: Own", rootDeclaresInstance: true, fill: [App.Read.wrapper.declaration], types: [Self.type(name), Self.type("Own", ["@Instantiated let named: \(name)", "@Instantiated let hub: Hub"])]),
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
		let modules = Self.libraryAboveKeepsType(named: name, rootDeclaresInstance: true, isReversed: isReversed)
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
		let modules = Self.placeAlsoReachedOutsideTheLoop(by: wayOutside, rootDeclaresInstance: true, isReversed: isReversed)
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
		let modules = Self.placeAlsoReachedOutsideTheLoop(by: wayOutside, loopBuilder: "Instantiator", rootDeclaresInstance: true, isReversed: isReversed)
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
			Self.app(building: "upper: Upper", rootDeclaresInstance: true, fill: [App.Read.wrapper.declaration], isReversed: isReversed, importing: ["Feature", "Shell"]),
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
		let modules = Self.libraryAboveHandsOnPlaceAlsoReachedOutsideTheLoop(rootDeclaresInstance: true, isReversed: isReversed)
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
				Self.app(building: "hub: Hub", rootDeclaresInstance: true, fill: [App.Read.wrapper.declaration]),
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
				Self.app(building: "hub: Hub", rootDeclaresInstance: true, fill: [App.Read.wrapper.declaration]),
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
			await steps.append(stepsAnsweringReads(of: Self.loop(ofPlaces: count, rootDeclaresInstance: true)))
		}
		#expect(steps == [186, 326, 606])
	}

	// MARK: Fixtures

	/// One of the 56 apps of this shape: who reads the label how, and who declares it above the loop.
	struct App: CaseIterable, CustomTestStringConvertible {
		enum Read: CaseIterable {
			case instance
			case instanceOnlyIfAvailable
			case renamedInstanceOnlyIfAvailable
			case wrapper
			case wrapperOnlyIfAvailable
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
				case .wrapperOnlyIfAvailable:
					"@Received(onlyIfAvailable: true) public let tag: SendableLazilyInstantiated<Tag>?"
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
				(readerRead == .instance ? [Read.wrapper, .wrapperOnlyIfAvailable, .renamedWrapper] : [.wrapper, .renamedWrapper]).flatMap { fillRead in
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

	/// One of the apps whose library’s loop, place or fill differs from `App`’s.
	enum AppAroundTheLoop: CaseIterable {
		case readersBeneathTheFill
		case fillBeneathMiddleLibrarysFill
		case sixLoopsSharingReader
		case placeInEachTypeOfTheLoop
		case placeAlsoReachedOutsideTheLoop
		case placeAlsoReachedOutsideLoopOfPlainBuilders
		case libraryAboveHandsPlaceOn
		case placeBeneathPlainWrappers

		func modules(isReversed: Bool) -> [ModuleFixture] {
			switch self {
			case .readersBeneathTheFill:
				SafeDIToolSeamLoopLabelInOneFormTests.readersBeneathTheFill(rootDeclaresInstance: false, isReversed: isReversed)
			case .fillBeneathMiddleLibrarysFill:
				SafeDIToolSeamLoopLabelInOneFormTests.fillBeneathMiddleLibrarysFill(rootDeclaresInstance: false, isReversed: isReversed)
			case .sixLoopsSharingReader:
				SafeDIToolSeamLoopLabelInOneFormTests.sixLoopsSharingReader(rootDeclaresInstance: false, isReversed: isReversed)
			case .placeInEachTypeOfTheLoop:
				SafeDIToolSeamLoopLabelInOneFormTests.loop(ofPlaces: 3, rootDeclaresInstance: false, isReversed: isReversed)
			case .placeAlsoReachedOutsideTheLoop:
				SafeDIToolSeamLoopLabelInOneFormTests.placeAlsoReachedOutsideTheLoop(by: "cardBuilder: SendableInstantiator<Card>", rootDeclaresInstance: false, isReversed: isReversed)
			case .placeAlsoReachedOutsideLoopOfPlainBuilders:
				SafeDIToolSeamLoopLabelInOneFormTests.placeAlsoReachedOutsideTheLoop(by: "side: Side", loopBuilder: "Instantiator", rootDeclaresInstance: false, isReversed: isReversed)
			case .libraryAboveHandsPlaceOn:
				SafeDIToolSeamLoopLabelInOneFormTests.libraryAboveHandsOnPlaceAlsoReachedOutsideTheLoop(rootDeclaresInstance: false, isReversed: isReversed)
			case .placeBeneathPlainWrappers:
				AppAroundTheLoop.placeAlsoReachedOutsideLoopOfPlainBuilders.modules(isReversed: isReversed).map { module in
					ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContent: module.swiftFileContent.map { $0.replacingOccurrences(of: "SendableLazilyInstantiated", with: "LazilyInstantiated") }, dependencies: module.dependencies)
				}
			}
		}

		/// Expressions of what the first round and later ones build.
		var rounds: [String] {
			let page = ".pageBuilder.instantiate()"
			let nextPage = ".stepBuilder.instantiate()\(page)"
			return switch self {
			case .readersBeneathTheFill:
				["Root().hub.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"]
			case .fillBeneathMiddleLibrarysFill:
				["Root().middle.hub.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"]
			case .sixLoopsSharingReader:
				(0..<6).map { "Root().hub.page\($0)Builder.instantiate().tagged\(5 - $0)Builder.instantiate().page\($0)Builder.instantiate()" }
			case .placeInEachTypeOfTheLoop:
				["Root().hub.member0Builder.instantiate().member1Builder.instantiate().member2Builder.instantiate().lastBuilder.instantiate().member0Builder.instantiate().member1Builder.instantiate()"]
			case .placeAlsoReachedOutsideTheLoop:
				["Root().hub.cardBuilder.instantiate()", "Root().hub\(page)", "Root().hub\(page)\(nextPage)"]
			case .placeAlsoReachedOutsideLoopOfPlainBuilders, .placeBeneathPlainWrappers:
				["Root().hub.side", "Root().hub\(page)", "Root().hub\(page)\(nextPage)"]
			case .libraryAboveHandsPlaceOn:
				["Root().upper.shelf.hub\(page)\(nextPage)"]
			}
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

	/// Compares the values of `modules` with those of the same types built inline: the root’s, those that `beside` names, and
	/// those of the pages of three rounds of the loop, `firstPage` the first.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectInlineValuesInThreeRounds(of modules: [ModuleFixture], firstPage page: String = "Root().card.hubBuilder.instantiate().pageBuilder.instantiate()", beside: [String] = []) async throws {
		let nextPage = ".stepBuilder.instantiate().pageBuilder.instantiate()"
		try await expectInlineValues(of: modules, at: ["Root()"] + beside + [page, "\(page)\(nextPage)", "\(page)\(nextPage)\(nextPage)"])
	}

	/// Compares what each of `expressions` builds in `modules` with what it builds where the same types are built inline.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectInlineValues(of modules: [ModuleFixture], at expressions: [String]) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &files)
		let inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: expressions.map { DifferentialValueProbe($0) },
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
		let modules = Self.libraryAboveCallingCardBesideTheLoop(card: [], isReversed: isReversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveApi.swift"]):10:5: error: `LiveApi` receives `tag: SendableLazilyInstantiated<Tag>`, which `Step` declares between where `Hub` instantiates `pageBuilder: SendableInstantiator<Page>` and where `Step` instantiates it again. Inline, the `Page` built again receives `Step`’s `tag`, but SafeDI hands the builder for `Card`’s `api: any Api` (`api` of `apiBuilder`) the same values at every level of that cycle. Declare `@Received let tag: SendableLazilyInstantiated<Tag>` on `Card`, so each `Page` passes its `Card` the `tag` of its own level, which the builder is then handed, or declare an @Instantiable type that fulfills `Api` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Step.swift"]):8:5: note: `Step` declares `tag: SendableLazilyInstantiated<Tag>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What the error of the test above advises: `Card` receives the `tag` of its own round and hands it to its place.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValuesInEachRound_whenLibraryOfThePlaceBesideTheLoopReceivesWhatTheErrorNames(isReversed: Bool) async throws {
		guard compileVerificationIsEnabled else { return }
		try await expectInlineValuesInThreeRounds(
			of: Self.libraryAboveCallingCardBesideTheLoop(card: [App.Read.wrapper.declaration], isReversed: isReversed),
			firstPage: "Root().outer.hub.pageBuilder.instantiate()",
			beside: ["Root().outer.cardBuilder.instantiate()"],
		)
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

	/// A library `Outer` that calls `Card`, a library type that holds the place, and `Hub`, whose loop builds `Card` again
	/// beneath `Step`’s `tag`.
	/// - Parameter card: What `Card` declares besides its place.
	private static func libraryAboveCallingCardBesideTheLoop(card: [String], isReversed: Bool) -> [ModuleFixture] {
		[
			module("Feature", [
				"public protocol Api: AnyObject, Sendable {}",
				type("Tag"),
				type("Card", isSeam: true, card + ["@Instantiated public let api: any Api"]),
				type("Page", ["@Instantiated public let card: Card", "@Instantiated public let stepBuilder: SendableInstantiator<Step>"]),
				type("Step", ["@Instantiated public let tag: SendableLazilyInstantiated<Tag>", "@Instantiated public let pageBuilder: SendableInstantiator<Page>"]),
				type("Hub", isSeam: true, ["@Instantiated public let pageBuilder: SendableInstantiator<Page>"]),
			]),
			module("Shell", [
				type("Outer", isSeam: true, ["@Instantiated public let cardBuilder: SendableInstantiator<Card>", "@Instantiated public let hub: Hub"], isReversed: isReversed),
			], importing: ["Feature"]),
			app(root: ["@Instantiated public let tag: SendableLazilyInstantiated<Tag>", "@Instantiated public let outer: Outer"], fill: [App.Read.wrapper.declaration], isReversed: false, importing: ["Feature", "Shell"]),
		]
	}

	/// An app whose `LiveApi` reads nothing itself: `First`, which it builds, renames the wrapper, and `Second` receives it.
	private static func readersBeneathTheFill(rootDeclaresInstance: Bool, isReversed: Bool = false) -> [ModuleFixture] {
		[
			feature(tagOfB: "SendableLazilyInstantiated<Tag>", isReversed: isReversed),
			app(building: "hub: Hub", rootDeclaresInstance: rootDeclaresInstance, fill: ["@Instantiated public let second: Second", "@Instantiated public let first: First"], types: [
				type("First", [App.Read.renamedWrapper.declaration]),
				type("Second", [App.Read.wrapper.declaration]),
			], isReversed: isReversed),
		]
	}

	/// `Other` fills `api` with `MiddleApi`, which holds the place `service`, and the app’s `LiveService` fills that.
	private static func fillBeneathMiddleLibrarysFill(rootDeclaresInstance: Bool, isReversed: Bool) -> [ModuleFixture] {
		let wrapper = App.Read.wrapper.declaration
		return [
			feature(tagOfB: "SendableLazilyInstantiated<Tag>", isReversed: isReversed),
			module("Other", [
				"public protocol Service: AnyObject, Sendable {}",
				LibraryAppType("MiddleApi", .fulfilling("Api"), ["@Instantiated public let service: any Service"]).source(reversed: false, isInOneModule: false, isSendable: true),
				type("Middle", isSeam: true, ["@Instantiated public let hub: Hub"]),
			], importing: ["Feature"]),
			module("App", [
				LibraryAppType("LiveService", .fulfilling("Service"), [rootDeclaresInstance ? onlyIfAvailable(wrapper) : wrapper, "@Instantiated public let reader: Reader"]).source(reversed: isReversed, isInOneModule: false, isSendable: true),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: [declarationAboveTheLoop(ofInstance: rootDeclaresInstance), "@Instantiated public let middle: Middle"], conformances: ", @unchecked Sendable"),
			], importing: ["Feature", "Other"]),
		]
	}

	/// A library of six loops, whose types that hold the place all build the one type that receives the instance.
	private static func sixLoopsSharingReader(rootDeclaresInstance: Bool, isReversed: Bool = false) -> [ModuleFixture] {
		let indices = 0..<6
		return [
			featureOfTypesSharingReader(indices.map { index in
				("Page\(index)", ["@Instantiated public let tagged\(5 - index)Builder: SendableInstantiator<Tagged\(5 - index)>"])
			}, declaringTagAgain: indices.map { index in
				("Tagged\(index)", ["@Instantiated public let page\(5 - index)Builder: SendableInstantiator<Page\(5 - index)>"])
			}),
			app(building: "hub: Hub", rootDeclaresInstance: rootDeclaresInstance, fill: [App.Read.wrapper.declaration], isReversed: isReversed),
		]
	}

	/// The library keeps the types of its loop to itself, and so does `Shell`, the library above it, whose type `name` builds
	/// `Hub`.
	private static func libraryAboveKeepsType(named name: String, rootDeclaresInstance: Bool, isReversed: Bool) -> [ModuleFixture] {
		[
			featureKeepingItsLoop(isReversed: isReversed),
			module("Shell", [
				keptType(name, ["@Instantiated public let hub: Hub"]),
				type("Upper", isSeam: true, ["@Instantiated public let kept: \(name)"]).replacingOccurrences(of: "public init(", with: "init("),
			], importing: ["Feature"]),
			app(building: "upper: Upper", rootDeclaresInstance: rootDeclaresInstance, fill: [App.Read.wrapper.declaration], isReversed: isReversed, importing: ["Feature", "Shell"]),
		]
	}

	private static func placeAlsoReachedOutsideTheLoop(by wayOutside: String, loopBuilder: String = "SendableInstantiator", rootDeclaresInstance: Bool, isReversed: Bool) -> [ModuleFixture] {
		[
			featureReachingPlaceTwice(wayOutside: wayOutside, isReversed: isReversed, loopBuilder: loopBuilder),
			app(building: "hub: Hub", rootDeclaresInstance: rootDeclaresInstance, fill: [App.Read.wrapper.declaration]),
		]
	}

	private static func libraryAboveHandsOnPlaceAlsoReachedOutsideTheLoop(rootDeclaresInstance: Bool, isReversed: Bool) -> [ModuleFixture] {
		[
			featureReachingPlaceTwice(wayOutside: "card: Card", isReversed: isReversed, loopBuilder: "Instantiator"),
			module("Shell", [
				type("Shelf", ["@Instantiated public let hub: Hub"]),
				type("Upper", isSeam: true, ["@Instantiated public let shelf: Shelf"]),
			], importing: ["Feature"]),
			app(building: "upper: Upper", rootDeclaresInstance: rootDeclaresInstance, fill: [App.Read.wrapper.declaration], importing: ["Feature", "Shell"]),
		]
	}

	/// The library whose type `Card` holds the place, built by `Page`, a type of the loop, and by `Hub` itself through its
	/// property `wayOutside`.
	private static func featureReachingPlaceTwice(wayOutside: String, isReversed: Bool, keepsPage: Bool = false, loopBuilder: String = "SendableInstantiator") -> ModuleFixture {
		let pageDeclarations = ["@Instantiated public let card: Card", "@Instantiated public let reader: Reader", "@Instantiated public let stepBuilder: \(loopBuilder)<Step>"]
		let hub = type("Hub", isSeam: true, ["@Instantiated public let \(wayOutside)", "@Instantiated public let pageBuilder: \(loopBuilder)<Page>"], isReversed: isReversed)
		let step = ["@Instantiated public let tag: SendableLazilyInstantiated<Tag>", "@Instantiated public let pageBuilder: \(loopBuilder)<Page>"]
		return module("Feature", [
			"public protocol Api: AnyObject, Sendable {}",
			type("Tag"),
			type("Reader", ["@Received public let tag: Tag"]),
			type("Card", ["@Instantiated public let api: any Api"]),
			type("Side", ["@Instantiated public let card: Card"]),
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
			app(building: "all: All", rootDeclaresInstance: true, fill: [App.Read.wrapper.declaration], types: [type("All", names.indices.map { "@Instantiated let upper\($0): Upper\($0)" })], importing: ["Feature"] + names),
		]
	}

	private static func app(root: [String], fill: [String], types: [String] = [], isReversed: Bool = false, importing libraries: [String] = ["Feature"]) -> ModuleFixture {
		module("App", types + [
			LibraryAppType("LiveApi", .fulfilling("Api"), fill).source(reversed: isReversed, isInOneModule: false, isSendable: true),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: isReversed ? root.reversed() : root, conformances: ", @unchecked Sendable"),
		], importing: libraries)
	}

	/// An app whose root declares the label above `library`, a library type: as the wrapper, or, where `rootDeclaresInstance`,
	/// as the instance. The library's read finds that one in the first round. The fill reads the wrapper only if available and
	/// finds none there, so the instance the library hands isn't what the fill reads.
	private static func app(building library: String, rootDeclaresInstance: Bool, fill: [String], types: [String] = [], isReversed: Bool = false, importing libraries: [String] = ["Feature"]) -> ModuleFixture {
		app(
			root: [declarationAboveTheLoop(ofInstance: rootDeclaresInstance), "@Instantiated public let \(library)"],
			fill: rootDeclaresInstance ? fill.map(onlyIfAvailable) : fill,
			types: rootDeclaresInstance ? types.map(onlyIfAvailable) : types,
			isReversed: isReversed,
			importing: libraries,
		)
	}

	private static func declarationAboveTheLoop(ofInstance isInstance: Bool) -> String {
		"@Instantiated public let tag: \(isInstance ? "Tag" : "SendableLazilyInstantiated<Tag>")"
	}

	/// The source with each read of the wrapper as one only if available.
	private static func onlyIfAvailable(_ source: String) -> String {
		source
			.replacingOccurrences(of: "@Received public let tag: SendableLazilyInstantiated<Tag>", with: "@Received(onlyIfAvailable: true) public let tag: SendableLazilyInstantiated<Tag>?")
			.replacingOccurrences(of: "ofType: SendableLazilyInstantiated<Tag>.self) public let lazyTag: SendableLazilyInstantiated<Tag>", with: "ofType: SendableLazilyInstantiated<Tag>.self, onlyIfAvailable: true) public let lazyTag: SendableLazilyInstantiated<Tag>?")
			.replacingOccurrences(of: "Tag: SendableLazilyInstantiated<Tag>)", with: "Tag: SendableLazilyInstantiated<Tag>?)")
			.replacingOccurrences(of: "(tag: SendableLazilyInstantiated<Tag>)", with: "(tag: SendableLazilyInstantiated<Tag>?)")
	}

	private static func loop(ofPlaces count: Int, rootDeclaresInstance: Bool, isReversed: Bool = false) -> [ModuleFixture] {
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
				], isReversed: isReversed)
			}),
			app(building: "hub: Hub", rootDeclaresInstance: rootDeclaresInstance, fill: [App.Read.wrapper.declaration], isReversed: isReversed),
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
