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
import SafeDIToolTestSupport
import Testing

/// Tests that a type of the app reads the nearest value in every round of a loop through a library’s place, where the function that
/// builds the place takes the value along on every way to it.
struct SafeDIToolLibraryValueTakenAlongEveryWayTests: ~Copyable {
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

	/// The library `House` has a place for a `Light` in its attic and its cellar. The `Lamp` that fills it leads back to the `House`, and
	/// leaves its `Shade` to the app, whose `Shade` reads a `Lock`.
	@Test(arguments: Ways.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsShadeTheNearestLock_whenEveryWayToItsPlaceTakesTheLockAlong(ways: Ways, reversed: Bool) async throws {
		let app = ways.app
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	enum Ways: CaseIterable {
		/// `Sendable` builders open the attic and the cellar. Only the hall makes a lock, and the shade takes one where there is one.
		case twoSendableBuilders
		/// A plain builder opens the cellar and `Sendable` ones the attic and the study. The cellar and the study make a lock each.
		case plainBuilderAmongSendableOnes
		/// The lamp’s own box makes the lock. What fills the place of another library type, `Barn`, opens the `House` as well.
		case placesOfTwoLibraries

		var app: LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "\(self)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
		}

		private var text: String {
			switch self {
			case .twoSendableBuilders:
				"""
				// module: Kit package: kitpackage
				public protocol Light: AnyObject, Sendable {}
				\(type("Lock", []))
				\(type("Attic", ["@Instantiated let light: any Light"]))
				\(type("Cellar", ["@Instantiated let light: any Light"]))
				\(type("House", isLibraryType: true, ["@Instantiated let cellarBuilder: SendableInstantiator<Cellar>", "@Instantiated let atticBuilder: SendableInstantiator<Attic>"]))
				// module: Feature package: featurepackage
				import Kit
				public protocol Shading: AnyObject, Sendable {}
				\(type("Lamp", conformance: "Light", fulfilling: "(any Light)", ["@Instantiated let shade: any Shading", "@Instantiated let hallBuilder: Instantiator<Hall>", "@Instantiated let houseBuilder: Instantiator<House>"]))
				\(type("Hall", ["@Instantiated let lock: Lock", "@Instantiated let houseBuilder: Instantiator<House>"]))
				\(type("Shop", isLibraryType: true, ["@Instantiated let houseBuilder: Instantiator<House>"]))
				// module: App package: apppackage
				import Feature
				import Kit
				\(type("Shade", conformance: "Shading", fulfilling: "(any Shading)", ["@Received(onlyIfAvailable: true) let lock: Lock?"]))
				\(type("Root", isRoot: true, ["@Instantiated let shop: Shop"]))
				"""
			case .plainBuilderAmongSendableOnes:
				"""
				// module: Kit package: kitpackage
				public protocol Light: AnyObject, Sendable {}
				\(type("Lock", []))
				\(type("Attic", ["@Instantiated let light: any Light"]))
				\(type("Cellar", ["@Instantiated let light: any Light", "@Instantiated let lock: Lock"]))
				\(type("Study", ["@Instantiated let light: any Light", "@Instantiated let lock: Lock"]))
				\(type("House", isLibraryType: true, ["@Instantiated let atticBuilder: SendableInstantiator<Attic>", "@Instantiated let cellarBuilder: Instantiator<Cellar>", "@Instantiated let studyBuilder: SendableInstantiator<Study>"]))
				// module: Feature package: featurepackage
				import Kit
				public protocol Shading: AnyObject, Sendable {}
				\(type("Lamp", conformance: "Light", fulfilling: "(any Light)", ["@Instantiated let shade: any Shading", "@Instantiated let loftBuilder: Instantiator<Loft>", "@Instantiated let hallBuilder: Instantiator<Hall>"]))
				\(type("Loft", ["@Instantiated let hallBuilder: Instantiator<Hall>"]))
				\(type("Hall", ["@Instantiated let houseBuilder: Instantiator<House>"]))
				\(type("Shop", isLibraryType: true, ["@Instantiated let houseBuilder: SendableInstantiator<House>"]))
				// module: App package: apppackage
				import Feature
				import Kit
				\(type("Shade", conformance: "Shading", fulfilling: "(any Shading)", ["@Received let lock: Lock"]))
				\(type("Root", isRoot: true, ["@Instantiated let lock: Lock", "@Instantiated let shop: Shop"]))
				"""
			case .placesOfTwoLibraries:
				"""
				// module: Kit package: kitpackage
				public protocol Light: AnyObject, Sendable {}
				\(type("Lock", []))
				\(type("Attic", ["@Instantiated let light: any Light"]))
				\(type("Cellar", ["@Instantiated let light: any Light"]))
				\(type("House", isLibraryType: true, ["@Instantiated let cellarBuilder: SendableInstantiator<Cellar>", "@Instantiated let atticBuilder: Instantiator<Attic>"]))
				public protocol Glow: AnyObject, Sendable {}
				\(type("Nook", ["@Instantiated let glow: any Glow", "@Instantiated let lock: Lock"]))
				\(type("Barn", isLibraryType: true, ["@Instantiated let nookBuilder: Instantiator<Nook>"]))
				// module: Feature package: featurepackage
				import Kit
				public protocol Shading: AnyObject, Sendable {}
				\(type("Lamp", conformance: "Light", fulfilling: "(any Light)", ["@Instantiated let box: Box", "@Instantiated let houseBuilder: SendableInstantiator<House>"]))
				\(type("Box", ["@Instantiated let shade: any Shading", "@Instantiated let lock: Lock"]))
				\(type("Hall", ["@Instantiated let porch: Porch"]))
				\(type("Porch", ["@Instantiated let houseBuilder: SendableInstantiator<House>"]))
				public protocol Tint: AnyObject, Sendable {}
				\(type("Glower", conformance: "Glow", fulfilling: "(any Glow)", ["@Instantiated let tint: any Tint", "@Instantiated let houseBuilder: SendableInstantiator<House>", "@Instantiated let lock: Lock"]))
				\(type("Shop", isLibraryType: true, ["@Instantiated let hallBuilder: SendableInstantiator<Hall>"]))
				// module: App package: apppackage
				import Feature
				import Kit
				\(type("Shade", conformance: "Shading", fulfilling: "(any Shading)", ["@Received let lock: Lock"]))
				\(type("Tinter", conformance: "Tint", fulfilling: "(any Tint)", ["@Received let lock: Lock"]))
				\(type("Root", isRoot: true, ["@Instantiated let lock: Lock", "@Instantiated let shop: Shop"]))
				"""
			}
		}

		private func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, fulfilling type: String? = nil, _ declarations: [String]) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: conformance, fulfilling: type, declarations)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
