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

/// A library’s `Room` holds a `Hall`, which makes a rope and opens a `Cap`. `CapFill`, in the library `Feature`, opens a `Room` again, and
/// `HatFill`, also there, opens a `Vent` inside the `Room`’s `Hat`. A third library fills the `Vent` with a type that opens a `Grille`, and
/// the app’s type at the `Grille` reads the rope. `Feature` tells whoever fills the `Vent` that the `Hall`’s rope doesn’t reach it, but
/// nobody told the `Grille` inside that fill: where a `@Sendable` function stands on the way, the app’s type silently got `nil`.
struct SafeDIToolLibraryPlaceFieldInsideFillTests: ~Copyable {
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

	@Test(arguments: [SendableBuilder.wayBack, .vent], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFieldOfReenteringPlace_whenSendableFunctionStandsBeforePlaceInsideFill(sendableBuilder: SendableBuilder, reversed: Bool) async {
		let modules = Self.app(sendableBuilder: sendableBuilder).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "@Received(onlyIfAvailable: true) public let rope: Rope?", in: "App", of: modules)):2: error: `GrilleFill` receives `rope: Rope?`, which the builder for `Hall`’s `capBuilder: ErasedInstantiator<(), any Cap>` (`capBuilder` of `capFill_CapBuilder`) carries from `Hall`, and that builder’s fill instantiates `Room` again (`roomBuilder`). Inline, `GrilleFill` would read `Hall`’s `rope` inside that `Room`, but the call passes the builder on as module `Feature` fills it, whose scope there does not carry `rope`, so `GrilleFill` would get `nil` or another value. Declare `@Received(onlyIfAvailable: true) let rope: Rope?` on `Room`, so SafeDI hands it to the builder, or move the type that fulfills `Hat`, and the types it instantiates, to module `Kit` or a module that `Kit` lists among its SafeDI dependencies.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// With plain builders, and with a `Sendable` one outside the way from the `Hall` to the `Grille`, each `Room`’s `Grille` gets the rope
	/// of the `Hall` around it.
	@Test(arguments: [SendableBuilder.none, .hall], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceInsideFillTheRopeOneModuleDoes_whenNoSendableFunctionStandsBeforeIt(sendableBuilder: SendableBuilder, reversed: Bool) async throws {
		let app = Self.app(sendableBuilder: sendableBuilder)
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			func hall(of room: Room) -> Hall { room.hallBuilder.instantiate() }
			func next(_ hall: Hall) -> Room { (hall.capBuilder.instantiate() as! CapFill).roomBuilder.instantiate() }
			func rope(in room: Room) -> Rope? { (((room.hat as! HatFill).ventBuilder.instantiate() as! VentFill).grille as! GrilleFill).rope }
			let first = Root().porch.house.room
			let firstHall = hall(of: first)
			let second = next(firstHall)
			let secondHall = hall(of: second)
			let third = next(secondHall)
			let fourth = next(hall(of: third))
			return [rope(in: first) == nil, rope(in: second) === firstHall.rope, rope(in: third) === secondHall.rope, rope(in: fourth) != nil]
		}()
		"""
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: probe,
			splitProbe: probe,
			filesToDelete: &files,
		)
	}

	/// The place inside the fill takes over each of the `Hall`’s ropes once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_takesOverFieldsOfReenteringPlacesInProportionToThem_whenHallMakesManyRopes() async throws {
		var counts = [Int]()
		for ropeCount in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(sendableBuilder: .wayBack, ropeCount: ropeCount, readsRope: false).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { $0.step == .gatheringHiddenValuesOfFills }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts[0] > 0)
		#expect((counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 2 * 11, "\(counts)")
	}

	// MARK: Apps

	/// The one builder of the loop that is a `Sendable` one.
	enum SendableBuilder {
		case none
		/// `Room`’s builder of its `Hall`, which stands before the rope.
		case hall
		/// `CapFill`’s builder of the next `Room`.
		case wayBack
		/// `HatFill`’s builder of its `Vent`.
		case vent
	}

	/// - Parameters:
	///   - ropeCount: How many ropes, each of a type of its own, a `Hall` makes.
	///   - readsRope: Whether the app’s `GrilleFill` receives the first rope.
	private static func app(sendableBuilder: SendableBuilder, ropeCount: Int = 1, readsRope: Bool = true) -> LibraryOwnTreeApp {
		func prefix(_ builder: SendableBuilder) -> String {
			builder == sendableBuilder ? "Sendable" : ""
		}
		func suffix(_ index: Int) -> String {
			index == 0 ? "" : "\(index)"
		}
		var lines = ["// module: Kit package: Town"]
		for name in ["Cap", "Hat", "Vent", "Grille"] {
			lines.append("public protocol \(name): AnyObject, Sendable {}")
		}
		for index in 0..<ropeCount {
			lines.append(type("Rope\(suffix(index))", holding: []))
		}
		lines.append(type("Hall", holding: (0..<ropeCount).map { "@Instantiated public let rope\(suffix($0)): Rope\(suffix($0))" } + ["@Instantiated(fulfilledByType: \"CapFill\") public let capBuilder: ErasedInstantiator<(), any Cap>"]))
		lines.append(type("Room", "generateDependencyTree: true", holding: ["@Instantiated public let hallBuilder: \(prefix(.hall))Instantiator<Hall>", "@Instantiated public let hat: any Hat"]))
		lines.append("// module: Feature package: Town\nimport Kit")
		lines.append(type("CapFill", "fulfillingAdditionalTypes: [(any Cap).self]", conformingTo: "Cap", holding: ["@Instantiated public let roomBuilder: \(prefix(.wayBack))Instantiator<Room>"]))
		lines.append(type("HatFill", "fulfillingAdditionalTypes: [(any Hat).self]", conformingTo: "Hat", holding: ["@Instantiated(fulfilledByType: \"VentFill\") public let ventBuilder: \(prefix(.vent))ErasedInstantiator<(), any Vent>"]))
		lines.append(type("House", "generateDependencyTree: true", holding: ["@Instantiated public let room: Room"]))
		lines.append("// module: Extra package: Town\nimport Kit\nimport Feature")
		lines.append(type("VentFill", "fulfillingAdditionalTypes: [(any Vent).self]", conformingTo: "Vent", holding: ["@Instantiated(onlyIfAvailable: true) public let grille: (any Grille)?"]))
		lines.append(type("Porch", "generateDependencyTree: true", holding: ["@Instantiated public let house: House"]))
		lines.append("// module: App package: Town\nimport Kit\nimport Feature\nimport Extra")
		lines.append(type("GrilleFill", "fulfillingAdditionalTypes: [(any Grille).self]", conformingTo: "Grille", holding: readsRope ? ["@Received(onlyIfAvailable: true) public let rope: Rope?"] : []))
		lines.append(type("Root", "isRoot: true", holding: ["@Instantiated public let porch: Porch"]))
		return LibraryOwnTreeApp(name: "place-field-inside-fill-\(sendableBuilder)", text: lines.joined(separator: "\n"), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
	}

	private static func type(_ name: String, _ arguments: String = "", conformingTo protocols: String = "", holding declarations: [String]) -> String {
		let properties = declarations.map { $0.split(separator: " let ", maxSplits: 1)[1].split(separator: ": ", maxSplits: 1) }
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
		public final class \(name): Instantiable\(protocols.isEmpty ? "" : ", \(protocols)"), @unchecked Sendable {
			public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
		\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
		}
		"""
	}

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
