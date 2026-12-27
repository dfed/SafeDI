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

/// A case nested by type that both of an inner seam's root enums reach, filled with a type whose tree builds a place the
/// caller cannot fill, or passes one up: the one function that fills the case would be handed the values struct of either
/// builder struct, and the member for the place it builds can carry only one. The error names the first place the fill's tree builds
/// or passes up, in the order the tree declares them, wherever in the tree it is.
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
	mutating func generate_namesBuildersOfBothRootEnums_whenFillOfTheirCaseBuildsPlace(reversesInner: Bool) async {
		// `Inner` calls `Panel` inside a `@Sendable` function and outside one. The error names the builder of each, whichever
		// `Inner` declares first.
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"""
			\(fixtures["Middle"]!["DefaultService.swift"]):9:5: error: SafeDI fills every place of the builders for `Panel`’s `service: any Service` (`service` of `serviceBuilder`) and `Panel`’s `service: any Service` (`service` of `serviceSendableBuilder`) with one function, whose tree builds `DefaultService`’s `gadget: any Gadget`, which no type that module `Middle` can see fulfills. `Inner` builds `Panel` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Gadget` in module `Middle` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Service` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Panel.swift"]):7:5: note: `Panel` instantiates `service: any Service` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(reversesInner: reversesInner, middle: [
					Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
					Self.outer,
				]),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// `Page`, which `DefaultService` opens, builds `Inner` again, so the fill stands on the loop that it opens, as does the
	/// type beneath it that builds the place.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsPlaceInsideFillOfCaseOfBothRootEnums_whenFillBuildsItsLibraryAgain(reversesInner: Bool, isBuiltBeneathFill: Bool) async {
		let owner = isBuiltBeneathFill ? "Helper" : "DefaultService"
		let opensPage = ["@Instantiated public let pageBuilder: SendableInstantiator<Page>", "@Instantiated public let gadget: any Gadget"]
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"""
			\(fixtures["Middle"]!["\(owner).swift"]):11:5: error: SafeDI fills every place of the builders for `Panel`’s `service: any Service` (`service` of `serviceBuilder`) and `Panel`’s `service: any Service` (`service` of `serviceSendableBuilder`) with one function, whose tree builds `\(owner)`’s `gadget: any Gadget`, which no type that module `Middle` can see fulfills. `Inner` builds `Panel` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Gadget` in module `Middle` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Service` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Panel.swift"]):7:5: note: `Panel` instantiates `service: any Service` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(reversesInner: reversesInner, middle: [
					seamFixtureType(named: "Page", declarations: ["@Instantiated public let inner: Inner"], conformances: ", Sendable"),
					Self.outer,
				] + (isBuiltBeneathFill ? [
					seamFixtureType(named: "Helper", declarations: opensPage, conformances: ", Sendable"),
					Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let helper: Helper"], conformances: ", Sendable"),
				] : [
					Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: opensPage, conformances: ", Sendable"),
				])),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsPlaceInsideFillOfCaseOfBothRootEnumsNamingPlaceBeneathFillRoot_whenFillBuildsPlaceInTypeItInstantiates() async {
		// `DefaultService`, which fills `Panel`'s `service`, builds no place itself: its `helper` does, which only `App` can
		// fill. The error names `Helper`'s `gadget`, a level beneath the fill's root.
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"""
			\(fixtures["Middle"]!["Helper.swift"]):9:5: error: SafeDI fills every place of the builders for `Panel`’s `service: any Service` (`service` of `serviceBuilder`) and `Panel`’s `service: any Service` (`service` of `serviceSendableBuilder`) with one function, whose tree builds `Helper`’s `gadget: any Gadget`, which no type that module `Middle` can see fulfills. `Inner` builds `Panel` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Gadget` in module `Middle` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Service` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Panel.swift"]):7:5: note: `Panel` instantiates `service: any Service` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(middle: [
					seamFixtureType(named: "Helper", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
					Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let helper: Helper"], conformances: ", Sendable"),
					Self.outer,
				]),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorOfEachPlaceInDeclarationOrder_whenTwoFillsOfBothRootEnumsEachBuildAPlace() async {
		// `Panel`'s `service` and `tool`, whose cases both of `Inner`'s root enums reach, are each filled with a type whose
		// tree builds a place `Middle` cannot fill.
		let modules = Self.modules(panelDeclarations: ["@Instantiated public let service: any Service", "@Instantiated public let tool: any Tool"], feature: ["public protocol Tool: Sendable {}"], middle: [
			seamFixtureType(named: "Helper", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
			seamFixtureType(named: "Tinker", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
			Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let helper: Helper"], conformances: ", Sendable"),
			Self.fulfillingType(named: "DefaultTool", fulfilling: "Tool", declarations: ["@Instantiated public let tinker: Tinker"], conformances: ", Sendable"),
			Self.outer,
		])
		let expectedDiagnostics: (_ fixtures: [String: FixturePaths]) -> String = { fixtures in
			"""
			\(fixtures["Middle"]!["Helper.swift"]):9:5: error: SafeDI fills every place of the builders for `Panel`’s `service: any Service` (`service` of `serviceBuilder`) and `Panel`’s `service: any Service` (`service` of `serviceSendableBuilder`) with one function, whose tree builds `Helper`’s `gadget: any Gadget`, which no type that module `Middle` can see fulfills. `Inner` builds `Panel` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Gadget` in module `Middle` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Service` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Panel.swift"]):8:5: note: `Panel` instantiates `service: any Service` here.
			\(fixtures["Middle"]!["Tinker.swift"]):9:5: error: SafeDI fills every place of the builders for `Panel`’s `tool: any Tool` (`tool` of `toolBuilder`) and `Panel`’s `tool: any Tool` (`tool` of `toolSendableBuilder`) with one function, whose tree builds `Tinker`’s `gadget: any Gadget`, which no type that module `Middle` can see fulfills. `Inner` builds `Panel` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Gadget` in module `Middle` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Tool` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Panel.swift"]):9:5: note: `Panel` instantiates `tool: any Tool` here.
			"""
		}
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: expectedDiagnostics) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsOnlyPlaceOfFillThatBuildsOne_whenOtherFillOfCaseOfBothRootEnumsBuildsRenamedPropertyAndNoPlace() async {
		// `Panel`'s `service` and `tool` are both cases both of `Inner`'s root enums reach. `DefaultService`'s tree builds
		// `Helper`'s `gadget`, which `Middle` cannot fill; `DefaultTool`'s tree builds `Gizmo`, which renames `DefaultTool`'s
		// `thing`, and no place. The one error names `Helper`'s `gadget`: the walk passes the rename and finds no place in
		// `tool`'s fill.
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"""
			\(fixtures["Middle"]!["Helper.swift"]):9:5: error: SafeDI fills every place of the builders for `Panel`’s `service: any Service` (`service` of `serviceBuilder`) and `Panel`’s `service: any Service` (`service` of `serviceSendableBuilder`) with one function, whose tree builds `Helper`’s `gadget: any Gadget`, which no type that module `Middle` can see fulfills. `Inner` builds `Panel` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Gadget` in module `Middle` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Service` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Panel.swift"]):8:5: note: `Panel` instantiates `service: any Service` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(panelDeclarations: ["@Instantiated public let service: any Service", "@Instantiated public let tool: any Tool"], feature: ["public protocol Tool: Sendable {}"], middle: [
					seamFixtureType(named: "Helper", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
					seamFixtureType(named: "Thing", declarations: [], conformances: ", Sendable"),
					seamFixtureType(named: "Gizmo", declarations: ["@Received(fulfilledByDependencyNamed: \"thing\", ofType: Thing.self) public let renamedThing: Thing"], conformances: ", Sendable"),
					Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let helper: Helper"], conformances: ", Sendable"),
					Self.fulfillingType(named: "DefaultTool", fulfilling: "Tool", declarations: ["@Instantiated public let thing: Thing", "@Instantiated public let gizmo: Gizmo"], conformances: ", Sendable"),
					Self.outer,
				]),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsPlaceInsideFillOfCaseOfBothRootEnumsNamingPassedUpPlace_whenFillCallsSeamWhosePlaceItPassesUp() async {
		// `DefaultService` calls `Deep`, a seam whose `gadget` `Middle` cannot fill, so the call passes it up. The error names
		// `Deep`'s `gadget`, the place the call passes up.
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"""
			\(fixtures["Feature"]!["Deep.swift"]):7:5: error: SafeDI fills every place of the builders for `Panel`’s `service: any Service` (`service` of `serviceBuilder`) and `Panel`’s `service: any Service` (`service` of `serviceSendableBuilder`) with one function, whose tree builds `Deep`’s `gadget: any Gadget`, which no type that module `Middle` can see fulfills. `Inner` builds `Panel` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Gadget` in module `Middle` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Service` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Panel.swift"]):7:5: note: `Panel` instantiates `service: any Service` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable")],
					middle: [
						Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
						Self.outer,
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsPlaceInsideFillOfCaseOfBothRootEnumsNamingPlaceInsideNestedFill_whenFillCallsSeamWhoseFillBuildsPlace() async {
		// `DefaultService` calls `Deep`, a seam whose `widget` `Middle` fills with `DefaultWidget`, whose `gadget` only `App`
		// can fill: the place is inside a fill nested in `DefaultService`'s tree, and the error names it.
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"""
			\(fixtures["Middle"]!["DefaultWidget.swift"]):9:5: error: SafeDI fills every place of the builders for `Panel`’s `service: any Service` (`service` of `serviceBuilder`) and `Panel`’s `service: any Service` (`service` of `serviceSendableBuilder`) with one function, whose tree builds `DefaultWidget`’s `gadget: any Gadget`, which no type that module `Middle` can see fulfills. `Inner` builds `Panel` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Gadget` in module `Middle` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Service` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Panel.swift"]):7:5: note: `Panel` instantiates `service: any Service` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [
						"public protocol Widget: Sendable {}",
						seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
					],
					middle: [
						Self.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
						Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
						Self.outer,
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsPlaceInsideFillOfCaseOfBothRootEnumsNamingPlaceTwoFillsDeep_whenNestedFillCallsSeamWhoseFillBuildsPlace() async {
		// `DefaultService` calls `Deep`, whose `widget` `Middle` fills with `DefaultWidget`, which calls `Deeper`, whose `thing`
		// `Middle` fills with `DefaultThing`, whose `gadget` only `App` can fill: the place is two fills deep, and the error
		// names it.
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"""
			\(fixtures["Middle"]!["DefaultThing.swift"]):9:5: error: SafeDI fills every place of the builders for `Panel`’s `service: any Service` (`service` of `serviceBuilder`) and `Panel`’s `service: any Service` (`service` of `serviceSendableBuilder`) with one function, whose tree builds `DefaultThing`’s `gadget: any Gadget`, which no type that module `Middle` can see fulfills. `Inner` builds `Panel` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Gadget` in module `Middle` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Service` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Panel.swift"]):7:5: note: `Panel` instantiates `service: any Service` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [
						"public protocol Widget: Sendable {}\npublic protocol Thing: Sendable {}",
						seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
						seamFixtureType(named: "Deeper", isSeam: true, declarations: ["@Instantiated public let thing: any Thing"], conformances: ", Sendable"),
					],
					middle: [
						Self.fulfillingType(named: "DefaultThing", fulfilling: "Thing", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
						Self.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Instantiated public let deeper: Deeper"], conformances: ", Sendable"),
						Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
						Self.outer,
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsPlaceInsideFillOfCaseOfBothRootEnumsNamingFillRootsOwnPlace_whenFillRootAlsoCallsSeamWhoseFillBuildsPlace() async {
		// `DefaultService` calls `Deep`, whose `widget` `Middle` fills with `DefaultWidget`, which builds a place, and then
		// builds a place of its own, `ownGadget`. The walk names a level's own places before those beneath its children, so
		// the error names `ownGadget`, not the place inside the nested fill.
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"""
			\(fixtures["Middle"]!["DefaultService.swift"]):11:5: error: SafeDI fills every place of the builders for `Panel`’s `service: any Service` (`service` of `serviceBuilder`) and `Panel`’s `service: any Service` (`service` of `serviceSendableBuilder`) with one function, whose tree builds `DefaultService`’s `ownGadget: any Gadget`, which no type that module `Middle` can see fulfills. `Inner` builds `Panel` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Gadget` in module `Middle` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Service` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Panel.swift"]):7:5: note: `Panel` instantiates `service: any Service` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [
						"public protocol Widget: Sendable {}",
						seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
					],
					middle: [
						Self.fulfillingType(named: "DefaultWidget", fulfilling: "Widget", declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Sendable"),
						Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep", "@Instantiated public let ownGadget: any Gadget"], conformances: ", Sendable"),
						Self.outer,
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsPlaceInsideFillOfCaseOfBothRootEnumsNamingPlacePassedUpTwoSeamsDeep_whenCalledSeamFillsBuilderWithSeamWithPlace() async {
		// `DefaultService` calls `Deep`, whose `widget` `Feature` fills inside `Deep`'s own tree with `SeamWidget`, a seam of
		// `Feature` whose `gadget` only `App` can fill: `Deep` passes `SeamWidget`'s `gadget` up, and so does the call. The
		// error names `SeamWidget`'s `gadget`.
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"""
			\(fixtures["Feature"]!["SeamWidget.swift"]):7:5: error: SafeDI fills every place of the builders for `Panel`’s `service: any Service` (`service` of `serviceBuilder`) and `Panel`’s `service: any Service` (`service` of `serviceSendableBuilder`) with one function, whose tree builds `SeamWidget`’s `gadget: any Gadget`, which no type that module `Middle` can see fulfills. `Inner` builds `Panel` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Gadget` in module `Middle` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Service` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Panel.swift"]):7:5: note: `Panel` instantiates `service: any Service` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [
						"public protocol Widget: Sendable {}",
						seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
						seamFixtureType(named: "SeamWidget", isSeam: true, declarations: ["@Instantiated public let gadget: any Gadget"], conformances: ", Widget, Sendable")
							.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)\n", with: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Widget.self])\n"),
					],
					middle: [
						Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
						Self.outer,
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsPlaceInsideFillOfCaseOfBothRootEnumsNamingPlacePassedUpByFillRoot_whenFillRootIsSeamWithPlace() async {
		// `Middle` fills `Panel`'s `service` with `SeamService`, a seam of its own whose `gadget` only `App` can fill: the fill's
		// root is a call that passes `gadget` up, and the error names it.
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"""
			\(fixtures["Middle"]!["SeamService.swift"]):9:5: error: SafeDI fills every place of the builders for `Panel`’s `service: any Service` (`service` of `serviceBuilder`) and `Panel`’s `service: any Service` (`service` of `serviceSendableBuilder`) with one function, whose tree builds `SeamService`’s `gadget: any Gadget`, which no type that module `Middle` can see fulfills. `Inner` builds `Panel` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Gadget` in module `Middle` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Service` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Panel.swift"]):7:5: note: `Panel` instantiates `service: any Service` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(middle: [
					Self.seamWithPlace(named: "SeamService", fulfilling: "Service"),
					Self.outer,
				]),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsPlaceInsideFillOfCaseOfBothRootEnumsNamingPlacePassedUpByNestedFillRoot_whenNestedFillRootIsSeamWithPlace() async {
		// `DefaultService` calls `Deep`, whose `widget` `Middle` fills with `SeamWidget`, a seam of its own whose `gadget` only
		// `App` can fill: the nested fill's root is a call that passes `gadget` up, and the error names it. A fill whose root is
		// a seam call drops the places the call passes up, as for the fill of `service` itself, so no error is reported and
		// the code does not compile. This expects the error once the fill passes the place up.
		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"""
			\(fixtures["Middle"]!["SeamWidget.swift"]):9:5: error: SafeDI fills every place of the builders for `Panel`’s `service: any Service` (`service` of `serviceBuilder`) and `Panel`’s `service: any Service` (`service` of `serviceSendableBuilder`) with one function, whose tree builds `SeamWidget`’s `gadget: any Gadget`, which no type that module `Middle` can see fulfills. `Inner` builds `Panel` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Gadget` in module `Middle` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Service` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Panel.swift"]):7:5: note: `Panel` instantiates `service: any Service` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(
					feature: [
						"public protocol Widget: Sendable {}",
						seamFixtureType(named: "Deep", isSeam: true, declarations: ["@Instantiated public let widget: any Widget"], conformances: ", Sendable"),
					],
					middle: [
						Self.seamWithPlace(named: "SeamWidget", fulfilling: "Widget"),
						Self.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: ["@Instantiated public let deep: Deep"], conformances: ", Sendable"),
						Self.outer,
					],
				),
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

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
				fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let outer: Outer"], conformances: ", Sendable"),
			].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
		]
	}
}
