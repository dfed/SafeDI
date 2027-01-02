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

/// A library that another library calls makes a lazy wrapper of its own around a value it is handed, and hands a fill that
/// wrapper. A fill that reads the value inside a `@Sendable` function takes it from that wrapper as the fill is built, so it
/// gets the instance the nearest type above declares even where that declaration is a `LazilyInstantiated`, which the
/// function could not capture. Where the place is inside a fill that the called library makes of the inner library's place,
/// the read finds the declaration itself: the app gets the error with no library type gets, and a
/// `SendableLazilyInstantiated` makes its value at the first read.
struct SafeDIToolSeamInnerLibraryHandsLazyValueTests: ~Copyable {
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
	mutating func generate_handsFillTheRootsInstance_whenFillOfPlaceOuterLibraryPassesUpReadsRootsLazyValueInSendableFunction() async throws {
		let modules = Self.modules(outer: ["@Instantiated public let inner: Inner"], root: ["@Instantiated let value: LazilyInstantiated<Value>", "@Instantiated let outer: Outer"])
		try await expectValuesOfSendableWrapper(modules, probe: "readerValue(of: root.outer.inner) === root.value.instance")
	}

	@Test
	mutating func generate_throwsCaptureError_whenFillInsideMiddleLibrarysFillReadsRootsLazyValueInSendableFunction() async {
		let modules = Self.modulesWithPlaceInsideMiddlesFill(outer: ["@Instantiated public let inner: Inner"], root: ["@Instantiated let value: LazilyInstantiated<Value>", "@Instantiated let outer: Outer"])
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			Self.captureError(chain: "Root -> Outer -> DefaultService -> Reader", declaredOn: "Root", readerPosition: "\(fixtures["App"]!["Reader.swift"]):10:5", declarationPosition: "\(fixtures["App"]!["Root.swift"]):11:5")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheOuterLibrarysInstance_whenOuterLibraryDeclaresTheLazyValue() async throws {
		let modules = Self.modules(outer: ["@Instantiated public let value: LazilyInstantiated<Value>", "@Instantiated public let inner: Inner"], root: ["@Instantiated let value: Value", "@Instantiated let outer: Outer"])
		try await expectValuesOfSendableWrapper(modules, probe: "readerValue(of: root.outer.inner) === root.outer.value.instance")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillOneInstance_whenFillReadsRootsLazyWrapperAndItsValueInSendableFunction() async throws {
		let modules = Self.modules(outer: ["@Instantiated public let inner: Inner"], fill: ["@Received let value: LazilyInstantiated<Value>"], root: ["@Instantiated let value: LazilyInstantiated<Value>", "@Instantiated let outer: Outer"])
		try await expectValuesOfSendableWrapper(modules, probe: "[readerValue(of: root.outer.inner) === root.value.instance, (root.outer.inner.service as! DefaultService).value.instance === root.value.instance]")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenFillInsideMiddleLibrarysFillReadsValueOfLibraryBetween() async throws {
		// `Between` declares the value `Inner` is handed, which hides the root’s.
		let modules = Self.modulesWithPlaceInsideMiddlesFill(
			innerLibraryTypes: [Self.type("Between", isSeam: true, ["@Instantiated public let value: Value", "@Instantiated public let inner: Inner"])],
			outer: ["@Instantiated public let between: Between"],
			root: ["@Instantiated let value: Value", "@Instantiated let outer: Outer"],
		)
		try await expectSeamBuildsInlineValues(modules, probe: DifferentialValueProbe("Root()"))
	}

	/// `Hall` makes the lamp again in each round of a loop through what the app fills its place with, and `House` hands the app
	/// its own `LazilyInstantiated`. Nothing creates that value for every thread, so two threads that open the `House` of `Pane` at
	/// once would each make a lamp, and the Swift 5 language mode only warns.
	@Test(arguments: [false, true])
	mutating func generate_throwsCaptureError_whenFillsSendableBuilderCallsLibraryThatHandedItLazyValueAgain(reversed: Bool) async {
		func declared(_ declarations: [String]) -> [String] {
			reversed ? declarations.reversed() : declarations
		}
		let modules = [
			ModuleFixture(name: "Houses", packageName: "Shop", swiftFileContent: [
				"public protocol Window: AnyObject, Sendable {}",
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Hall", isFinalClass: true, declarations: declared(["@Instantiated public let lamp: LazilyInstantiated<Lamp>", "@Instantiated public let window: any Window"])),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: declared(["@Received(onlyIfAvailable: true) public let lamp: Lamp?", "@Instantiated public let hallBuilder: Instantiator<Hall>"])),
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"import Houses\n\n" + seamFixtureType(named: "Pane", isFinalClass: true, declarations: ["@Instantiated public let houseBuilder: SendableInstantiator<House>"], conformances: ", Window, @unchecked Sendable").replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Window.self])\n"),
				"import Houses\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let house: House"]),
			], dependencies: ["Houses"]),
		]
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Houses"]!["House.swift"]):\(reversed ? 9 : 8):5: error: @Received property `lamp: Lamp?` cannot be received inside a `@Sendable` function in chain: Root -> House -> Pane -> House. SafeDI builds `houseBuilder: SendableInstantiator<House>` on `Pane` in a `@Sendable` function, which cannot capture `lamp: LazilyInstantiated<Lamp>` on `Hall`, because `LazilyInstantiated<Lamp>` is not `Sendable`. Declare `lamp` on `Hall` as `SendableLazilyInstantiated<Lamp>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Lamp`, to be `Sendable`.
			\(fixtures["Houses"]!["Hall.swift"]):\(reversed ? 9 : 8):5: note: `lamp: LazilyInstantiated<Lamp>` is declared here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	mutating func generate_throwsCaptureErrorNamingMiddleLibrary_whenAnotherLibraryCallsItAndItDeclaresTheLazyValueAboveItsFill() async {
		let modules = Self.modulesWithPlaceInsideMiddlesFill(
			outer: ["@Instantiated public let value: LazilyInstantiated<Value>", "@Instantiated public let inner: Inner"],
			libraryTypes: [Self.type("Hall", isSeam: true, ["@Instantiated public let outer: Outer"])],
			root: ["@Instantiated let value: Value", "@Instantiated let hall: Hall"],
		)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			Self.captureError(chain: "Root -> Hall -> DefaultService -> Reader", declaredOn: "Outer", readerPosition: "\(fixtures["App"]!["Reader.swift"]):10:5", declarationPosition: "\(fixtures["Middle"]!["Outer.swift"]):10:5")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesValueAtItsFirstRead_whenFillInsideMiddleLibrarysFillReadsSendableLazyValue() async throws {
		let modules = Self.modulesWithPlaceInsideMiddlesFill(outer: ["@Instantiated public let inner: Inner"], root: ["@Instantiated let value: SendableLazilyInstantiated<Value>", "@Instantiated let outer: Outer"])
		try await expectSeamBuildsInlineValues(modules, probe: DifferentialValueProbe("{ let root = Root(); let valuesMadeWithRoot = valuesMade; return (valuesMadeWithRoot, root) }()"))
	}

	@Test
	mutating func generate_createsTheOpenersValueInOneObject_whenAppsLoopBesideLibraryCallReadsLazyValueInSendableFunction() async throws {
		// The app builds a library type and, beside it, a loop: `Hub` builds `Reader`, `Reader` builds `Opener`, and `Opener`
		// declares `value` and builds `Hub` again. `Reader` reads `value` from the second round on.
		// The loop is entered outside every `@Sendable` function, so the value stays lazy, and the functions hand on the object
		// that creates it.
		let modules = [
			Self.module("Feature", [
				Self.placeProtocol("Service"),
				Self.type("Value").replacingOccurrences(of: ": Instantiable", with: ": Instantiable, Sendable"),
				Self.type("Outer", isSeam: true, ["@Instantiated public let service: any Service"]),
			]),
			Self.module("App", [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let outer: Outer", "@Instantiated let hub: Hub"]),
				Self.fill("DefaultService", of: "Service", []),
				Self.type("Hub", ["@Instantiated let readerBuilder: SendableInstantiator<Reader>"]),
				Self.type("Reader", ["@Instantiated let openerBuilder: SendableInstantiator<Opener>", "@Received(onlyIfAvailable: true) let value: Value?"]),
				Self.type("Opener", ["@Instantiated let hub: Hub", "@Instantiated let value: LazilyInstantiated<Value>"]),
			], importing: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_serviceBuilder() -> __safeDI_Feature_Outer.__safeDI_ServiceCarrier<any Service> {
		            .init(service: { DefaultService() })
		        }
		        func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_8783409CB40861FC.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Outer(__safeDI_serviceBuilder: __safeDI_serviceBuilder())
		        }
		        let outer: Outer = __safeDI_outer()
		        @Sendable nonisolated func __safeDI_readerBuilder(value: __safeDI_SharedLazyValue<Value?>) -> Reader {
		            let openerBuilder = SendableInstantiator<Opener>(__safeDI_openerBuilder)
		            return Reader(openerBuilder: openerBuilder, value: value.instance)
		        }
		        @Sendable nonisolated func __safeDI_openerBuilder() -> Opener {
		            let __safeDI_shared_value = __safeDI_SharedLazyValue<Value>(__safeDI_value)
		            let value = LazilyInstantiated<Value> { __safeDI_shared_value.instance }
		            let hub: Hub = __safeDI_hub_(value: __safeDI_shared_value)
		            return Opener(hub: hub, value: value)
		        }
		        @Sendable nonisolated func __safeDI_hub_(value: __safeDI_SharedLazyValue<Value>) -> Hub {
		            let readerBuilder = SendableInstantiator<Reader> {
		                __safeDI_readerBuilder(value: __safeDI_SharedLazyValue<Value?> { value.instance })
		            }
		            return Hub(readerBuilder: readerBuilder)
		        }
		        @Sendable nonisolated func __safeDI_value() -> Value {
		            Value()
		        }
		        func __safeDI_hub() -> Hub {
		            let readerBuilder = SendableInstantiator<Reader> {
		                __safeDI_readerBuilder(value: __safeDI_SharedLazyValue<Value?> { nil })
		            }
		            return Hub(readerBuilder: readerBuilder)
		        }
		        let hub: Hub = __safeDI_hub()
		        self.init(outer: outer, hub: hub)
		    }
		}
		"""])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillEachWaysInstance_whenOneOfTwoWaysToTheInnerLibraryDeclaresTheLazyValue(callsInnerFirst: Bool) async throws {
		// `Hall` calls `Outer`, which hands `Inner` its own lazy value, and `Inner` itself, which it hands the root's. One
		// function fills the place on both ways.
		let calls = ["@Instantiated public let outer: Outer", "@Instantiated public let inner: Inner"]
		let modules = Self.modules(
			outer: ["@Instantiated public let value: LazilyInstantiated<Value>", "@Instantiated public let inner: Inner"],
			libraryTypes: [Self.type("Hall", isSeam: true, callsInnerFirst ? calls.reversed() : calls)],
			root: ["@Instantiated let value: Value", "@Instantiated let hall: Hall"],
		)
		try await expectValuesOfSendableWrapper(modules, probe: "[readerValue(of: root.hall.outer.inner) === root.hall.outer.value.instance, readerValue(of: root.hall.inner) === root.value]")
	}

	@Test(arguments: ["Value", "SendableLazilyInstantiated<Value>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenOuterLibraryHidesRootsLazyValueWithOneASendableFunctionMayCapture(declared: String) async throws {
		// The root's `value` is a `LazilyInstantiated`, which no read beneath `Outer` finds.
		let modules = Self.modules(outer: ["@Instantiated public let value: \(declared)", "@Instantiated public let inner: Inner"], root: ["@Instantiated let value: LazilyInstantiated<Value>", "@Instantiated let outer: Outer"])
		try await expectSeamBuildsInlineValues(modules, probe: DifferentialValueProbe("Root()"))
	}

	// MARK: Fixtures

	/// `Inner`, whose `Leaf` receives `value` in a builder, so that `Inner` holds the value in a wrapper of its own, and whose
	/// place `service` the app fills with `DefaultService`, which builds a `Reader` of `value` in a `@Sendable` function; and
	/// `Outer`, which declares `outer`.
	private static func modules(outer: [String], libraryTypes: [String] = [], fill: [String] = [], root: [String]) -> [ModuleFixture] {
		[
			module("Feature", [
				placeProtocol("Service"),
				seamFixtureType(named: "Value", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				type("Leaf", ["@Received public let value: Value"]),
				type("Inner", isSeam: true, ["@Instantiated public let leafBuilder: Instantiator<Leaf>", "@Instantiated public let service: any Service"]),
				type("Outer", isSeam: true, outer),
			] + libraryTypes),
			module("App", appTypes(fill: fill, root: root), importing: ["Feature"]),
		]
	}

	/// `Middle`, whose `Outer` declares `outer` and fills `Inner`’s place `helper` with `HelperWithPlace`, which holds a place
	/// of its own, `service`, that the app fills as in `modules(outer:libraryTypes:fill:root:)`.
	private static func modulesWithPlaceInsideMiddlesFill(innerLibraryTypes: [String] = [], outer: [String], libraryTypes: [String] = [], root: [String]) -> [ModuleFixture] {
		[
			module("Feature", [
				placeProtocol("Helper"),
				"nonisolated(unsafe) public var valuesMade = 0",
				"""
				@Instantiable
				public final class Value: Instantiable, Sendable {
				    public init() {
				        valuesMade += 1
				    }
				}
				""",
				type("Leaf", ["@Received public let value: Value"]),
				type("Inner", isSeam: true, ["@Instantiated public let leafBuilder: Instantiator<Leaf>", "@Instantiated public let helper: any Helper"]),
			] + innerLibraryTypes),
			module("Middle", [
				placeProtocol("Service"),
				fill("HelperWithPlace", of: "Helper", ["@Instantiated let service: any Service"]),
				type("Outer", isSeam: true, outer),
			] + libraryTypes, importing: ["Feature"]),
			module("App", appTypes(root: root), importing: ["Feature", "Middle"]),
		]
	}

	private static func appTypes(fill declarations: [String] = [], root: [String]) -> [String] {
		[
			type("Reader", ["@Received public let value: Value"]),
			fill("DefaultService", of: "Service", declarations + ["@Instantiated let readerBuilder: SendableInstantiator<Reader>"]),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: root),
		]
	}

	private static func captureError(chain: String, declaredOn declaringType: String, readerPosition: String, declarationPosition: String) -> String {
		"""
		\(readerPosition): error: @Received property `value: Value` cannot be received inside a `@Sendable` function in chain: \(chain). SafeDI builds `readerBuilder: SendableInstantiator<Reader>` on `DefaultService` in a `@Sendable` function, which cannot capture `value: LazilyInstantiated<Value>` on `\(declaringType)`, because `LazilyInstantiated<Value>` is not `Sendable`. Declare `value` on `\(declaringType)` as `SendableLazilyInstantiated<Value>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Value`, to be `Sendable`.
		\(declarationPosition): note: `value: LazilyInstantiated<Value>` is declared here
		"""
	}

	private static func placeProtocol(_ name: String) -> String {
		"public protocol \(name): AnyObject {}"
	}

	private static func type(_ name: String, isSeam: Bool = false, _ declarations: [String] = []) -> String {
		seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: declarations)
	}

	private static func fill(_ name: String, of fulfilled: String, _ declarations: [String]) -> String {
		LibraryAppType(name, .fulfilling(fulfilled), declarations).source(reversed: false, isInOneModule: false, isSendable: false)
	}

	private static func module(_ name: String, _ types: [String], importing dependencies: [String] = []) -> ModuleFixture {
		let imports = dependencies.map { "import \($0)\n" }.joined()
		return ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { imports.isEmpty ? $0 : "\(imports)\n\($0)" }, dependencies: dependencies)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `probe`, which reads `root`, a `Root()`, and the value `readerValue(of:)` finds in a library's fill, to give what
	/// it gives where every tree of `modules` is built inline and each `LazilyInstantiated` is a `SendableLazilyInstantiated`,
	/// which a `@Sendable` function may capture.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValuesOfSendableWrapper(_ modules: [ModuleFixture], probe: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		try await expectSeamBuildsInlineValues(
			modules,
			inline: modules.map { module in
				ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContent: module.swiftFileContent.map { $0.replacingOccurrences(of: ": LazilyInstantiated<", with: ": SendableLazilyInstantiated<") }, dependencies: module.dependencies)
			},
			probe: DifferentialValueProbe("{ let root = Root(); func readerValue(of inner: Inner) -> Value { (inner.service as! DefaultService).readerBuilder.instantiate().value }; return \(probe) }()"),
			sourceLocation: sourceLocation,
		)
	}

	/// Expects `modules` to generate and compile in every module, and their seam build to construct the values that `probe`
	/// describes as `inline`, or the same modules, do with no type a seam, which their root builds inline.
	private mutating func expectSeamBuildsInlineValues(_ modules: [ModuleFixture], inline: [ModuleFixture]? = nil, probe: DifferentialValueProbe, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		guard compileVerificationIsEnabled else { return }
		let inlineModules = (inline ?? modules).map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [probe],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
