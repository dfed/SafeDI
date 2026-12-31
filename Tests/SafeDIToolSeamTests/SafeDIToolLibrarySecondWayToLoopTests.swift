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
@testable import SafeDIToolTestSupport

/// `Barn`, a library type, leads back to the `House` around it twice, through `Nook`, which leaves its shade to the app, and through
/// `Porch`, which makes a lock. Both hold the place that `Glower` fills, so what stands beneath it is read once. A shade beneath the
/// way through `Porch` receives that lock.
struct SafeDIToolLibrarySecondWayToLoopTests: ~Copyable {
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

	/// A `@Sendable` function on the way takes no lock along: `Barn`’s own, which hands the shade’s builder on, the one that opens
	/// the `House` again, or the one that `Porch` hands what fills its place.
	@Test(arguments: [BarnApp(barn: "SendableInstantiator<Barn>"), BarnApp(houseOfGlower: "SendableInstantiator<House>"), BarnApp(glowOfPorch: "SendableErasedInstantiator<(), any Glow>")], [false, true])
	mutating func generate_throwsUnfulfillable_whenTheSecondWayMakesTheLockAndASendableFunctionDropsIt(barnApp: BarnApp, propertiesReversed: Bool) async {
		let modules = barnApp.app.modules(reversed: propertiesReversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `LiveShade` receives `lock: Lock?`, which `Porch` declares between the builder for `Shelf`’s `light: any Light` (`light` of `lightBuilder`) and the call by which `Glower` instantiates `House` again (`house`), but that call passes the builder on as module `Feature` fills it, which cannot hand it `Porch`’s values. SafeDI hands the builder for `Nook`’s `shade: any Shade` (`shade` of `shadeBuilder`) only what a `@Sendable` function binds, so no value `House` receives reaches it: move `LiveShade` to module `Kit` or a module that `Kit` lists among its SafeDI dependencies.
			\(fixtures["Kit"]!["Kit.swift"]):\(propertiesReversed ? 34 : 33):2: note: `Porch` declares `lock: Lock` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The error’s advice in both property orders. And without it, where `Porch` is what a `@Sendable` function opens, or nothing is,
	/// the levels on the way take the lock along, also to the lights of two shelves of the `House`.
	@Test(arguments: [
		(BarnApp(barn: "SendableInstantiator<Barn>", isShadeInKit: true), false),
		(BarnApp(barn: "SendableInstantiator<Barn>", isShadeInKit: true), true),
		(BarnApp(porch: "SendableInstantiator<Porch>"), false),
		(BarnApp(), false),
		(BarnApp(shelfOfCellar: "LazilyInstantiated<Shelf>", hasAttic: true), false),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheShadeTheNearestLock_whenEachWayTakesItAlong(barnApp: BarnApp, propertiesReversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let app = barnApp.app
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: propertiesReversed), oneModule: app.oneModule(reversed: propertiesReversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	/// `Barn` makes the lock of each of the N ways back, so each of the N places on them tells of N locks: what each place tells is read
	/// once, and what `Barn` declares is read once for all ways.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_gathersHiddenValuesInProportionToWhatThePlacesTell_whenManyWaysLeadBackToTheHouse() async throws {
		var counts = [Int]()
		for porchCount in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = BarnApp(porch: "SendableInstantiator<Porch>", porchCount: porchCount).app.modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { $0.step == .gatheringHiddenValuesOfFills }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts == [381, 873, 2_433])
	}

	/// An app that opens a `House`, whose `Shelf`’s light, a `Lantern`, leads through a `Barn` back to the `House`.
	struct BarnApp {
		/// How `Lantern` holds its `Barn`.
		var barn = "Barn"
		/// How `Barn` holds its `Porch`.
		var porch = "Porch"
		/// How `Glower` holds its `House`.
		var houseOfGlower = "House"
		/// How `Porch` holds what `Glower` fills.
		var glowOfPorch = "ErasedInstantiator<(), any Glow>"
		/// How `Cellar` holds its `Shelf`.
		var shelfOfCellar = "Shelf"
		/// Whether an `Attic` with a `Shelf` of its own stands in the `House`.
		var hasAttic = false
		var isShadeInKit = false
		/// How many types like `Porch`, each with a lock of its own, lead back to the `House`.
		var porchCount = 1

		var app: LibraryOwnTreeApp {
			func glow(_ builder: String) -> String {
				#"@Instantiated(fulfilledByType: "Glower") public let glowBuilder: \#(builder)"#
			}
			let shade = type("LiveShade", "fulfillingAdditionalTypes: [Shade.self]", conformance: "Shade", ["@Received(onlyIfAvailable: true) public let lock: Lock?"])
			let porches = ["Porch"] + (1..<porchCount).map { "Porch\($0)" }
			return LibraryOwnTreeApp(name: "second-way-to-loop", text: """
			// module: Kit package: Port
			public protocol Light: AnyObject, Sendable {}
			public protocol Glow: AnyObject, Sendable {}
			public protocol Shade: AnyObject, Sendable {}
			\(type("Lock", "", []))
			\(type("Shelf", "", ["@Instantiated public let light: any Light"]))
			\(type("Cellar", "", ["@Instantiated public let shelf: \(shelfOfCellar)"]))
			\(type("House", "generateDependencyTree: true", ["@Instantiated public let cellar: Cellar"] + (hasAttic ? ["@Instantiated public let attic: Attic"] : [])))\(hasAttic ? "\n" + type("Attic", "", ["@Instantiated public let shelf: Shelf"]) : "")
			\(type("Nook", "", ["@Instantiated public let shade: any Shade", glow("ErasedInstantiator<(), any Glow>")]))
			\(porches.map { type($0, "", ["@Instantiated public let lock: Lock", glow(glowOfPorch)]) }.joined(separator: "\n"))
			\(type("Barn", "generateDependencyTree: true", ["@Instantiated public let nook: Nook", "@Instantiated public let porch: \(porch)"] + porches.dropFirst().map { "@Instantiated public let \($0.lowercased()): \($0)" }))
			\(isShadeInKit ? shade : "")
			// module: Feature package: Port
			import Kit
			\(type("Lantern", "fulfillingAdditionalTypes: [Light.self]", conformance: "Light", ["@Instantiated public let barn: \(barn)"]))
			\(type("Glower", "fulfillingAdditionalTypes: [Glow.self]", conformance: "Glow", ["@Instantiated public let house: \(houseOfGlower)"]))
			\(type("Shop", "generateDependencyTree: true", ["@Instantiated public let house: House"]))
			// module: App package: Port
			import Feature
			import Kit
			\(isShadeInKit ? "" : shade)
			\(type("Root", "isRoot: true", ["@Instantiated public let shop: Shop"]))
			""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}

/// The declaration of a class whose initializer takes `declarations`.
private func type(_ name: String, _ arguments: String = "", conformance: String? = nil, _ declarations: [String]) -> String {
	let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
	return """
	@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
	public final class \(name): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
	\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
	}
	"""
}
