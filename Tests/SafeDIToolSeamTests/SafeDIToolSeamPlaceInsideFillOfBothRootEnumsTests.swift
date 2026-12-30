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

/// A place of an inner seam built both inside and outside a `@Sendable` function, filled with a type whose tree builds a
/// place the caller can’t fill, or passes one up. The outer seam’s enum has a case for each builder that reaches the inner
/// place, so each way hands on its own values. `App` fills the place with `LiveGadget`, which receives `Screen`’s `id` only if
/// available: it has the value inside the function and `nil` outside it.
struct SafeDIToolSeamPlaceInsideFillOfBothRootEnumsTests: ~Copyable {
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
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfEachWay_whenInnerSeamBuildsItsTypeInsideAndOutsideSendableFunction(reversesInner: Bool) async throws {
		// `Inner` calls `Panel` inside a `@Sendable` function and outside one, and declares either first.
		try await expectBothWaysFilled(
			Self.modules(reversesInner: reversesInner, middle: [
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			MIDDLE
			""",
			expectedApp: """
			APP
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceBeneathFillRoot_whenBothRootEnumsReachItsCase() async throws {
		// `DefaultService`, which fills `Panel`’s `service`, builds no place itself: its `helper` does.
		try await expectBothWaysFilled(
			Self.modules(middle: [
				seamFixtureType(named: "Helper", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let helper: Helper"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			MIDDLE
			""",
			expectedApp: """
			APP
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfEachFill_whenTwoCasesOfBothRootEnumsAreFilled() async throws {
		// `Panel`’s `service` and `tool` are each filled with a type whose tree builds a place `Middle` can’t fill.
		try await expectBothWaysFilled(
			Self.modules(panelDeclarations: ["@Instantiated public let service: any Service", "@Instantiated public let tool: any Tool"], feature: ["public protocol Tool: Sendable {}"], middle: [
				seamFixtureType(named: "Helper", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				seamFixtureType(named: "Tinker", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let helper: Helper"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultTool", fulfilling: "Tool", declarations: ["@Instantiated public let tinker: Tinker"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			MIDDLE
			""",
			expectedApp: """
			APP
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_nestsOnlyFillThatBuildsPlace_whenOtherFillOfBothRootEnumsBuildsNone() async throws {
		// `DefaultService`’s tree builds `Helper`’s `gadget`. `DefaultTool`’s builds `Gizmo`, which renames `thing`, and no place, so
		// only `service` has cases.
		try await expectBothWaysFilled(
			Self.modules(panelDeclarations: ["@Instantiated public let service: any Service", "@Instantiated public let tool: any Tool"], feature: ["public protocol Tool: Sendable {}"], middle: [
				seamFixtureType(named: "Helper", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
				seamFixtureType(named: "Thing", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Gizmo", declarations: ["@Received(fulfilledByDependencyNamed: \"thing\", ofType: Thing.self) public let renamedThing: Thing"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let helper: Helper"], conformances: ", Sendable"),
				Self.fulfillingType(named: "DefaultTool", fulfilling: "Tool", declarations: ["@Instantiated public let thing: Thing", "@Instantiated public let gizmo: Gizmo"], conformances: ", Sendable"),
				Self.outer,
			]),
			expectedMiddle: """
			MIDDLE
			""",
			expectedApp: """
			APP
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPassedUpPlace_whenFillOfBothRootEnumsCallsSeam() async throws {
		// `DefaultService` calls `Deep`, a seam whose `gadget` `Middle` can’t fill, so the call passes it up.
		try await expectBothWaysFilled(
			Self.modules(feature: [seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable")],
				middle: [
					Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
					Self.outer,
				]),
			expectedMiddle: """
			MIDDLE
			""",
			expectedApp: """
			APP
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceInsideNestedFill_whenFillOfBothRootEnumsCallsSeam() async throws {
		// `DefaultService` calls `Deep`, a seam whose `widget` `Middle` fills with `DefaultWidget`, whose `gadget` only `App` can fill.
		try await expectBothWaysFilled(
			Self.modules(feature: [
					"public protocol Widget: Sendable {}",
					seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
				],
				middle: [
					Self.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
					Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
					Self.outer,
				]),
			expectedMiddle: """
			MIDDLE
			""",
			expectedApp: """
			APP
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceTwoFillsDeep_whenBothRootEnumsReachOutermostCase() async throws {
		// `DefaultService` calls `Deep`, whose `widget` `Middle` fills with `DefaultWidget`, which calls `Deeper`, whose `thing` `Middle`
		// fills with `DefaultThing`, whose `gadget` only `App` can fill.
		try await expectBothWaysFilled(
			Self.modules(feature: [
					"public protocol Widget: Sendable {}\npublic protocol Thing: Sendable {}",
					seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
					seamFixtureType(named: "Deeper", isSeam: true, declarations: ["@Instantiated public let thing: any Thing"], conformances: ", Sendable"),
				],
				middle: [
					Self.fulfillingType(named: "DefaultThing", fulfilling: "Thing", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
					Self.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Instantiated public let deeper: Deeper"], conformances: ", Sendable"),
					Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
					Self.outer,
				]),
			expectedMiddle: """
			MIDDLE
			""",
			expectedApp: """
			APP
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceOfFillRootAndOfNestedFill_whenBothRootEnumsReachTheirCase() async throws {
		// `DefaultService` builds a place of its own, `ownGadget`, and calls `Deep`, whose `widget` `Middle` fills with
		// `DefaultWidget`, which builds another.
		try await expectBothWaysFilled(
			Self.modules(feature: [
					"public protocol Widget: Sendable {}",
					seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
				],
				middle: [
					Self.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
					Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep", "@Instantiated public let ownGadget: any Gadget"], conformances: ", Sendable"),
					Self.outer,
				]),
			expectedMiddle: """
			MIDDLE
			""",
			expectedApp: """
			APP
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlacePassedUpTwoSeamsDeep_whenBothRootEnumsReachFill() async throws {
		// `DefaultService` calls `Deep`, whose `widget` `Feature` fills with `SeamWidget`, a seam whose `gadget` only `App` can fill:
		// `Deep` passes it up, and so does the call.
		try await expectBothWaysFilled(
			Self.modules(feature: [
					"public protocol Widget: Sendable {}",
					seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
					seamFixtureType(named: "SeamWidget", isSeam: true, declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Widget, Sendable")
						.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)\n", with: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Widget.self])\n"),
				],
				middle: [
					Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
					Self.outer,
				]),
			expectedMiddle: """
			MIDDLE
			""",
			expectedApp: """
			APP
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlacePassedUpByFillRoot_whenFillOfBothRootEnumsIsSeam() async throws {
		// `Middle` fills `Panel`’s `service` with `SeamService`, a seam of its own whose `gadget` only `App` can fill.
		try await expectBothWaysFilled(
			Self.modules(middle: [
				Self.seamWithPlace(named: "SeamService", fulfilling: "Service"),
				Self.outer,
			]),
			expectedMiddle: """
			MIDDLE
			""",
			expectedApp: """
			APP
			""",
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlacePassedUpByNestedFillRoot_whenNestedFillOfBothRootEnumsIsSeam() async throws {
		// `DefaultService` calls `Deep`, whose `widget` `Middle` fills with `SeamWidget`, a seam of its own whose `gadget` only `App`
		// can fill.
		try await expectBothWaysFilled(
			Self.modules(feature: [
					"public protocol Widget: Sendable {}",
					seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
				],
				middle: [
					Self.seamWithPlace(named: "SeamWidget", fulfilling: "Widget"),
					Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
					Self.outer,
				]),
			expectedMiddle: """
			MIDDLE
			""",
			expectedApp: """
			APP
			""",
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `modules` to generate `expectedMiddle` and `expectedApp`, and to give the values of the same tree built inline.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectBothWaysFilled(
		_ modules: [ModuleFixture],
		expectedMiddle: String,
		expectedApp: String,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		#expect(output.modules["Middle"]?.generatedFiles["Middle.swift"] == generatedFileHeader + expectedMiddle, sourceLocation: sourceLocation)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + expectedApp, sourceLocation: sourceLocation)
		guard compileVerificationIsEnabled else { return }
		let inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent.map { $0.replacingOccurrences(of: "generateDependencyTree: true, ", with: "") }), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().outer.inner.screenBuilder.instantiate(7)")],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// `Outer`, a seam of `Middle` that calls `Inner`.
	private static let outer = seamFixtureType(named: "Outer", isSeam: true, declarations: ["@Instantiated public let inner: Inner"], conformances: ", Sendable")

	private static func fulfillingType(named name: String, fulfilling fulfilledType: String, declarations: [String], conformances: String = "") -> String {
		seamFixtureType(named: name, declarations: declarations, conformances: ", \(fulfilledType)\(conformances)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}

	/// A seam named `name` that fulfills `fulfilledType` and instantiates `gadget: any Gadget`, which only `App` can fill.
	private static func seamWithPlace(named name: String, fulfilling fulfilledType: String) -> String {
		seamFixtureType(named: name, isSeam: true, declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", \(fulfilledType), Sendable")
			.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)\n", with: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}

	/// `Feature`, which declares `Inner`, a seam that builds `Panel`, whose `service` is a hole (or those `panelDeclarations`
	/// declare), at its root and inside the
	/// `@Sendable` function of its `screenBuilder`, so both of `Inner`'s root enums reach `Panel_Scope.service`, and
	/// `feature`; `Middle`, which declares `middle`; and `App`, which fills `Gadget` and declares the root. `Inner` declares
	/// its `screenBuilder` first where `reversesInner`.
	private static func modules(reversesInner: Bool = false, panelDeclarations: [String] = ["@Instantiated public let service: any Service"], feature: [String] = [], middle: [String]) -> [ModuleFixture] {
		let innerDeclarations = ["@Instantiated public let panel: Panel", "@Instantiated public let screenBuilder: SendableInstantiator<Screen>"]
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Service: Sendable {}\npublic protocol Gadget: Sendable {}",
				seamFixtureType(named: "Panel", declarations: panelDeclarations, conformances: ", Sendable"),
				seamFixtureType(named: "Screen", declarations: ["@Forwarded public let id: Int", "@Instantiated public let panel: Panel"], conformances: ", Sendable"),
				seamFixtureType(named: "Inner", isSeam: true, declarations: reversesInner ? innerDeclarations.reversed() : innerDeclarations, conformances: ", Sendable"),
			] + feature),
			ModuleFixture(name: "Middle", packageName: "Other", swiftFileContent: middle.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received(onlyIfAvailable: true) public let id: Int?"], conformances: ", Sendable"),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"], conformances: ", Sendable"),
			].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}
}
