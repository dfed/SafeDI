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

/// A library `Room` holds a `Tower`, which makes a `Rope` and holds a builder of what fills its `Ringing` place. The `Bell` that fills
/// it in another module opens a `Room` again, and an app’s type beneath the `Room`’s `Lighting` place reads the rope. Where the builder
/// is a `Sendable` one, its function takes no rope along, so the `Room` that the `Bell` opens finds none: the app’s type silently got
/// `nil` in every later round, though the `Tower` around it holds a rope.
struct SafeDIToolLibraryValueOutsideReenteringPlaceTests: ~Copyable {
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

	@Test(arguments: [0, 1], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenSendableBuilderOfLibraryLeadsBackToTheRoom(placesBetween: Int, reversed: Bool) async {
		let app = Self.app(placesBetween: placesBetween, bellBuilder: "SendableErasedInstantiator")
		let modules = app.modules(reversed: reversed)
		let moduleOfPlace = placesBetween == 0 ? "Block" : "Quarter"
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "@Received(onlyIfAvailable: true) public let rope: Rope?", in: "App", of: modules)):2: error: `Shade` receives `rope: Rope?`, which `Tower` declares outside the `@Sendable` function that builds `bellBuilder: SendableErasedInstantiator<(), any Ringing>`, and SafeDI hands the builder for `\(placesBetween == 0 ? "Lantern" : "Wick")`’s `shade: (any Shading)?` (`shade` of `shadingOptionalSendableBuilder`) only what that function binds. Move `Shade` to module `\(moduleOfPlace)` or a module that `\(moduleOfPlace)` lists among its SafeDI dependencies.
			\(fixtures["Base"]!.compilerPath(of: "Base.swift")):\(Self.line(of: "@Instantiated public let rope: Rope", in: "Base", of: modules)):2: note: `Tower` declares `rope: Rope` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundTheRopeOneModuleDoes_whenPlainBuilderOfLibraryLeadsBackToTheRoom(reversed: Bool) async throws {
		let app = Self.app(placesBetween: 1, bellBuilder: "ErasedInstantiator")
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = """
		{ () -> [Bool] in
			func next(_ room: Room) -> Room { (room.tower.bellBuilder.instantiate() as! Bell).room }
			func rope(in room: Room) -> Rope? { (((room.light as! Lantern).glow as! Wick).shade as! Shade).rope }
			let first = Root().street.house.room
			let second = next(first)
			let third = next(second)
			let fourth = next(third)
			return [rope(in: first) == nil, rope(in: second) === first.tower.rope, rope(in: third) === second.tower.rope, rope(in: fourth) === third.tower.rope]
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

	/// Each `Tower`’s builder is one more way back to the `Room`, and each leaves its own rope out once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_gathersWhatPlacesLeaveOutInProportionToThem_whenManyBuildersLeadBackToTheRoom() async throws {
		var counts = [Int]()
		for towerCount in [2, 4, 8] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.app(placesBetween: 1, bellBuilder: "SendableErasedInstantiator", towerCount: towerCount, readsRope: false).modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
			counts.append(work.recorded.filter { $0.step == .gatheringHiddenValuesOfFills }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts[0] > 0)
		#expect((counts[2] - counts[1]) * 10 <= (counts[1] - counts[0]) * 2 * 11, "\(counts)")
	}

	// MARK: Apps

	/// - Parameters:
	///   - placesBetween: How many modules stand between the `Lantern`, which fills the `Room`’s place, and the app’s `Shade`: each fills
	///     the place of the one before and has the next.
	///   - bellBuilder: The builder that `Tower` holds of its `Ringing` place.
	///   - towerCount: How many towers a `Room` holds, each with a rope and a bell of its own.
	///   - readsRope: Whether the app’s `Shade` receives the first tower’s rope.
	private static func app(placesBetween: Int, bellBuilder: String, towerCount: Int = 1, readsRope: Bool = true) -> LibraryOwnTreeApp {
		func suffix(_ index: Int) -> String {
			index == 0 ? "" : "\(index)"
		}
		var lines = ["// module: Base package: Town"]
		for name in (0..<towerCount).map({ "Ringing\(suffix($0))" }) + ["Lighting", "Glowing", "Shading"] {
			lines.append("public protocol \(name): AnyObject, Sendable {}")
		}
		for index in 0..<towerCount {
			lines.append(type("Rope\(suffix(index))", holding: []))
			lines.append(type("Tower\(suffix(index))", holding: [
				"@Instantiated public let rope\(suffix(index)): Rope\(suffix(index))",
				"@Instantiated(fulfilledByType: \"Bell\(suffix(index))\") public let bell\(suffix(index))Builder: \(bellBuilder)<(), any Ringing\(suffix(index))>",
			]))
		}
		lines.append(type("Room", "generateDependencyTree: true", holding: (0..<towerCount).map { "@Instantiated public let tower\(suffix($0)): Tower\(suffix($0))" } + ["@Instantiated public let light: any Lighting"]))
		lines.append("// module: Block package: Town\nimport Base")
		for index in 0..<towerCount {
			lines.append(type("Bell\(suffix(index))", "fulfillingAdditionalTypes: [(any Ringing\(suffix(index))).self]", conformingTo: "Ringing\(suffix(index))", holding: ["@Instantiated public let room: Room"]))
		}
		let place = { (label: String, protocolName: String) in "@Instantiated(onlyIfAvailable: true) public let \(label): (any \(protocolName))?" }
		let firstPlace = placesBetween == 0 ? place("shade", "Shading") : place("glow", "Glowing")
		lines.append(type("Lantern", "fulfillingAdditionalTypes: [(any Lighting).self]", conformingTo: "Lighting", holding: [firstPlace]))
		lines.append(type("House", "generateDependencyTree: true", holding: ["@Instantiated public let room: Room"]))
		lines.append("// module: Quarter package: Town\nimport Base\nimport Block")
		if placesBetween > 0 {
			lines.append(type("Wick", "fulfillingAdditionalTypes: [(any Glowing).self]", conformingTo: "Glowing", holding: [place("shade", "Shading")]))
		}
		lines.append(type("Street", "generateDependencyTree: true", holding: ["@Instantiated public let house: House"]))
		lines.append("// module: App package: Town\nimport Base\nimport Block\nimport Quarter")
		lines.append(type("Shade", "fulfillingAdditionalTypes: [(any Shading).self]", conformingTo: "Shading", holding: readsRope ? ["@Received(onlyIfAvailable: true) public let rope: Rope?"] : []))
		lines.append(type("Root", "isRoot: true", holding: ["@Instantiated public let street: Street"]))
		return LibraryOwnTreeApp(name: "value-outside-reentering-place-\(placesBetween)-\(bellBuilder)", text: lines.joined(separator: "\n"), openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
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
