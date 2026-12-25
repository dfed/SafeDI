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

	/// The shared function's body takes every parameter that its calls add, each once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesBackEachAddedParameterOnce_whenEveryLibraryAboveKeepsTypeOfTheNameOfOneInTheLoop() async {
		var steps = [Int]()
		for libraries in [5, 10, 20] {
			await steps.append(stepsAnsweringReads(of: Self.librariesKeepingTypeOfTheNameOfOneInTheLoop(count: libraries), countedAs: .bindingTypeBodies))
		}
		#expect(steps == [357, 642, 1_212])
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
		#expect(steps == [60, 60, 60])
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
		#expect(steps == [141, 249, 465])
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
