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

/// An app's fill, or a type beneath it, that reads a value a library declares or that nothing provides.
struct SafeDIToolSeamFillReadsLibraryValueTests: ~Copyable {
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

	@Test(arguments: [false, true])
	mutating func generate_throwsNonSendableWrapperCapturedNamingInnermostLibrary_whenSendableBuilderBeneathFillOfMiddleLibrarysPlaceReadsItsLazyValue(isReversed: Bool) async {
		// `Inner` declares `value`, `Middle`'s library fills `Inner`'s place `helper` with `LiveHelper`, which reads `value`
		// and holds the place `service`, and the app fills that.
		let modules = [
			Self.module("Feature", [
				"public protocol Service: AnyObject {}",
				"public protocol Helper: AnyObject {}",
				Self.type("Value"),
				Self.type("Inner", isSeam: true, ["@Instantiated public let value: LazilyInstantiated<Value>", "@Instantiated public let helper: any Helper"], isReversed: isReversed),
			]),
			Self.module("Other", [
				Self.type("LiveHelper", ["@Received public let value: LazilyInstantiated<Value>", "@Instantiated public let service: any Service"], fulfilling: "Helper", isReversed: isReversed),
				Self.type("Middle", isSeam: true, ["@Instantiated public let inner: Inner"]),
			], importing: ["Feature"]),
			Self.module("App", [
				Self.type("Reader", ["@Received public let value: LazilyInstantiated<Value>"]),
				Self.type("LiveService", ["@Instantiated public let readerBuilder: SendableInstantiator<Reader>"], fulfilling: "Service"),
				Self.type("Root", isRoot: true, ["@Instantiated public let middle: Middle"]),
			], importing: ["Feature", "Other"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Reader.swift"]):10:5: error: @Received property `value: LazilyInstantiated<Value>` cannot be received inside a `@Sendable` function in chain: Root -> Middle -> LiveService -> Reader. SafeDI builds `readerBuilder: SendableInstantiator<Reader>` on `LiveService` in a `@Sendable` function, which cannot capture `value: LazilyInstantiated<Value>` on `Inner`, because `LazilyInstantiated<Value>` is not `Sendable`. Declare `value` on `Inner`, and this property, as `SendableLazilyInstantiated<Value>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Value`, to be `Sendable`. Or, where it need not be `Sendable`, declare `readerBuilder` on `LiveService` as `Instantiator<Reader>`.
			\(fixtures["Feature"]!["Inner.swift"]):\(isReversed ? 9 : 8):5: note: `value: LazilyInstantiated<Value>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	mutating func generate_throwsNonSendableWrapperCaptured_whenFillOfSendableBuilderReadsBuilderForwardedToLibrary() async {
		let modules = [
			Self.module("Feature", [
				"public protocol Service: AnyObject {}",
				Self.type("Value"),
				Self.type("Page", isSeam: true, ["@Forwarded public let valueBuilder: Instantiator<Value>", #"@Instantiated(fulfilledByType: "LiveService") public let serviceBuilder: SendableErasedInstantiator<(), any Service>"#]),
			]),
			Self.module("App", [
				Self.type("LiveService", ["@Received public let valueBuilder: Instantiator<Value>"], fulfilling: "Service"),
				Self.type("Root", isRoot: true, ["@Instantiated public let pageBuilder: Instantiator<Page>"]),
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveService.swift"]):9:5: error: @Received property `valueBuilder: Instantiator<Value>` cannot be received inside a `@Sendable` function in chain: Root -> Page -> LiveService. `Page`’s tree builds `serviceBuilder: SendableErasedInstantiator<(), any Service>` on `Page` inside a `@Sendable` function, so the function SafeDI generates to fill its builder is `@Sendable` too, and it cannot capture `valueBuilder: Instantiator<Value>` on `Page`, because `Instantiator<Value>` is not `Sendable`. Declare `valueBuilder` on `Page`, and this property, as `SendableInstantiator<Value>` to fix. `SendableInstantiator<Value>` builds `Value` in a `@Sendable` function, so what the tree of `Value` receives from outside that function must be `Sendable` too.
			note: `valueBuilder: Instantiator<Value>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	mutating func generate_throwsMismatchOfErasedBuilder_whenRootsFillAlsoReadsValueItsLibraryCannotHand() async {
		// `Reader`, beneath the fill, receives `value`, which `Middle` declares where the library that holds the place cannot
		// hand it on. The root's own builder is wrong by itself, and that error comes first.
		let modules = [
			Self.module("Feature", [
				"public protocol Service: AnyObject {}",
				Self.type("Value"),
				Self.type("Inner", isSeam: true, ["@Instantiated public let service: any Service"]),
				Self.type("Middle", isSeam: true, ["@Instantiated public let value: Value", "@Instantiated public let inner: Inner"]),
			]),
			Self.module("App", [
				"public final class AnyChild { public init(_ child: Child) {} }",
				Self.type("Child", ["@Forwarded public let name: String"]),
				Self.type("LiveService", ["@Received public let value: Value"], fulfilling: "Service"),
				Self.type("Root", isRoot: true, ["@Instantiated public let middle: Middle", #"@Instantiated(fulfilledByType: "Child", erasedToConcreteExistential: true) public let childBuilder: ErasedInstantiator<Int, AnyChild>"#]),
			], importing: ["Feature"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Root.swift"]):11:5: error: The first generic argument of `childBuilder: ErasedInstantiator<Int, AnyChild>` on `Root` must be the @Forwarded properties of `Child`, which it builds. Declare it as `ErasedInstantiator<String, AnyChild>`.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsNil_whenFillDeclaresOnlyIfAvailableValueOfUnknownTypeThatTypeBeneathItReceives() async throws {
		let modules = [
			Self.module("Feature", [
				"public protocol Service: AnyObject {}",
				"public protocol Value: AnyObject {}",
				Self.type("Page", isSeam: true, ["@Instantiated public let service: any Service"]),
			]),
			Self.module("App", [
				Self.type("Reader", ["@Received public let value: (any Value)?"]),
				Self.type("LiveService", ["@Instantiated(onlyIfAvailable: true) public let value: (any Value)?", "@Instantiated public let readerBuilder: Instantiator<Reader>"], fulfilling: "Service"),
				Self.type("Root", isRoot: true, ["@Instantiated public let page: Page"]),
			], importing: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_serviceBuilder() -> Page.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { __safeDI_service() })
		        }
		        func __safeDI_service() -> LiveService {
		            let value: (any Value)? = nil
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(value: value)
		            }
		            return LiveService(value: value, readerBuilder: readerBuilder)
		        }
		        func __safeDI_readerBuilder(value: (any Value)?) -> Reader {
		            Reader(value: value)
		        }
		        func __safeDI_page() -> Page {
		            _ = Page.__safeDI_Page_CC6D10F1397D8E8C.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Page(__safeDI_serviceBuilder: __safeDI_serviceBuilder())
		        }
		        let page: Page = __safeDI_page()
		        self.init(page: page)
		    }
		}
		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, _ declarations: [String] = [], fulfilling conformance: String? = nil, isReversed: Bool = false) -> String {
		let declarations = isReversed ? declarations.reversed() : declarations
		return if let conformance {
			LibraryAppType(name, .fulfilling(conformance), declarations).source(reversed: false, isInOneModule: false, isSendable: false)
		} else {
			seamFixtureType(named: name, isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: declarations)
		}
	}

	private static func module(_ name: String, _ types: [String], importing dependencies: [String] = []) -> ModuleFixture {
		let imports = dependencies.map { "import \($0)\n" }.joined()
		return ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { imports.isEmpty ? $0 : "\(imports)\n\($0)" }, dependencies: dependencies)
	}
}
