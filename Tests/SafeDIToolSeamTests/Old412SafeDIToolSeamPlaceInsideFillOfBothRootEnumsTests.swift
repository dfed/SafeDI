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
struct Old412SafeDIToolSeamPlaceInsideFillOfBothRootEnumsTests: ~Copyable {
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
	mutating func generate_throwsTheWalksErrorsInItsOrder_whenPlacesComeFromFacts() async {
		// `Panel`'s `service` and `tool`, whose cases both of `Inner`'s root enums reach, are each filled with a type whose
		// tree builds a place `Middle` cannot fill. With the places from facts
		// (`NodeRecordsObservation.assemblesPlacesFromFacts`), the errors are the walk's, in its order, with the switch on as off.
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
		await withGoneSwitch(true) {
			await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: expectedDiagnostics) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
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
