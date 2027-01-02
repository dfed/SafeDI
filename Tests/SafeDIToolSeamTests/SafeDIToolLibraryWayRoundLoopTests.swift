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
import SafeDIToolLibrary
import Testing
@testable import SafeDIToolTestSupport

/// Tests that a library's file lists the way to a place no longer than the way is, however often SafeDI reads the loop
/// that the place stands in.
struct SafeDIToolLibraryWayRoundLoopTests: ~Copyable {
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
	mutating func generate_listsEachWayToPlaceOnceRoundTheLoop_whenLibraryTypesOpenOneAnotherInALoop(propertiesReversed: Bool) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules(propertiesReversed: propertiesReversed), integration: .moduleInfo, filesToDelete: &filesToDelete)

		let moduleInfoFile = output.modules["Home"]?.moduleInfoFile
		let signatures = try #require(moduleInfoFile).seamSignaturesReadBack
		var ways = [String]()
		var typesOnWays = [String]()
		for stored in signatures {
			let holes = try #require(stored.signature).holes
			ways += holes.map { hole in
				([stored.seamType.asSource] + hole.passedUpRoute.map(\.property.label) + hole.declaredSitePath.map(\.property.label)).joined(separator: ".")
			}
			typesOnWays += holes.map { hole in
				([stored.seamType] + hole.typesToOwner.map(\.type)).map(\.asSource).joined(separator: ".")
			}
		}
		// Reversed, `Gamma` opens `Theta`, which leads back to it, before it opens `Beta`.
		let wayOfGamma = propertiesReversed ? "thetaBuilder.gammaBuilder.betaBuilder.window" : "betaBuilder.window"
		#expect(ways.sorted() == [
			"Alpha.deltaBuilder.thetaBuilder.gammaBuilder.\(wayOfGamma)",
			"Beta.window",
			"Delta.thetaBuilder.gammaBuilder.\(wayOfGamma)",
			"Gamma.\(wayOfGamma)",
			"House.alphaBuilder.deltaBuilder.thetaBuilder.gammaBuilder.\(wayOfGamma)",
		])
		let typesAfterGamma = propertiesReversed ? "Theta.Gamma.Beta" : "Beta"
		#expect(typesOnWays.sorted() == [
			"Alpha.Delta.Theta.Gamma.\(typesAfterGamma)",
			"Beta",
			"Delta.Theta.Gamma.\(typesAfterGamma)",
			"Gamma.\(typesAfterGamma)",
			"House.Alpha.Delta.Theta.Gamma.\(typesAfterGamma)",
		])
	}

	/// `Alpha` reaches the place of `Beta` through `Theta`, which opens `Gamma`. `Beta` opens `Gamma` by the same label, so what
	/// `Alpha` was first read from holds that label too, declared by `Beta`. Only the declaration changes later, never a label.
	@Test
	mutating func generate_listsTheDeclarationsOnTheWayToPlace_whenAnotherTypeOfTheLoopDeclaresTheSameLabel() async throws {
		func type(_ name: String, _ declarations: [String]) -> String {
			seamFixtureType(named: name, isSeam: true, isFinalClass: true, declarations: declarations)
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: [ModuleFixture(name: "Home", packageName: "Shop", swiftFileContent: [
			"public protocol Window {}",
			type("Alpha", ["@Instantiated let thetaBuilder: Instantiator<Theta>", "@Instantiated let betaBuilder: Instantiator<Beta>"]),
			type("Beta", ["@Instantiated let window: any Window", "@Instantiated let gammaBuilder: Instantiator<Gamma>"]),
			type("Gamma", ["@Instantiated let alphaBuilder: Instantiator<Alpha>", "@Instantiated let thetaBuilder: Instantiator<Theta>"]),
			type("Theta", ["@Instantiated let gammaBuilder: Instantiator<Gamma>"]),
		])], integration: .moduleInfo, filesToDelete: &filesToDelete)

		let signature = try #require(output.modules["Home"]?.moduleInfoFile?.seamSignaturesReadBack.first { $0.seamType.asSource == "Alpha" }?.signature)
		#expect(signature.holes.map { ($0.passedUpRoute + $0.declaredSitePath).map(\.property.label) } == [["thetaBuilder", "gammaBuilder", "alphaBuilder", "betaBuilder", "window"]])
		#expect(signature.holes.map { $0.uncarriedDeclarations.map { "\($0.declaringType.asSource).\($0.property.label)" } } == [[
			"Beta.window",
			"Alpha.thetaBuilder",
			"Alpha.betaBuilder",
			"Gamma.alphaBuilder",
			"Theta.gammaBuilder",
		]])
	}

	/// `First` and `Second` open each other before they open `Shelf`, so the way of each to the place of `Shelf` leads through the
	/// other. Where a type of the loop is an error, SafeDI reads all of them at once, each from what the others were before.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsTheErrorOfOneType_whenTwoOthersOfItsLoopReachThePlaceThroughEachOther(propertiesReversed: Bool) async {
		func type(_ name: String, isSeam: Bool = false, _ declarations: [String]) -> String {
			seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: propertiesReversed ? declarations.reversed() : declarations)
		}
		let labels = propertiesReversed
			? [(type: "LabelOfNumber", title: "Int"), (type: "LabelOfText", title: "String")]
			: [(type: "LabelOfText", title: "String"), (type: "LabelOfNumber", title: "Int")]
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Wrong.swift"]):1:1: error: SafeDI cannot generate the dependency tree of `Wrong`: its tree receives `title` as `title: \(labels[0].title)` on `\(labels[0].type)` and `title: \(labels[1].title)` on `\(labels[1].type)`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Rename one of the properties, or @Instantiated one of them inside the tree, which then makes an instance of its own.
			\(fixtures["\(labels[0].type).swift"]):7:5: note: `\(labels[0].type)` receives `title: \(labels[0].title)` here.
			\(fixtures["\(labels[1].type).swift"]):7:5: note: `\(labels[1].type)` receives `title: \(labels[1].title)` here.
			"""
		}) {
			try await executeSafeDIToolTest(swiftFileContent: [
				"public protocol Window {}",
				type("LabelOfText", ["@Received let title: String"]),
				type("LabelOfNumber", ["@Received let title: Int"]),
				type("Shelf", isSeam: true, [#"@Instantiated(fulfilledByType: "Pane", onlyIfAvailable: true) let window: (any Window)?"#]),
				type("First", isSeam: true, ["@Instantiated let secondBuilder: Instantiator<Second>", "@Instantiated let shelfBuilder: Instantiator<Shelf>", "@Instantiated let wrongBuilder: Instantiator<Wrong>"]),
				type("Second", isSeam: true, ["@Instantiated let firstBuilder: Instantiator<First>", "@Instantiated let shelfBuilder: Instantiator<Shelf>"]),
				type("Wrong", isSeam: true, ["@Instantiated let labelOfText: LabelOfText", "@Instantiated let labelOfNumber: LabelOfNumber", "@Instantiated let firstBuilder: Instantiator<First>"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Shapes

	/// A library whose `Alpha`, `Delta`, `Gamma` and `Beta` open one another in a loop, `Beta` with an open place, which the
	/// app fills with a `Pane`.
	private static func modules(propertiesReversed: Bool) -> [ModuleFixture] {
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, _ declarations: [String], conformances: String = "") -> String {
			seamFixtureType(named: name, isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: propertiesReversed ? declarations.reversed() : declarations, conformances: conformances)
		}
		return [
			ModuleFixture(name: "Core", packageName: "Shop", swiftFileContent: [
				type("Note", []).replacingOccurrences(of: ": Instantiable", with: ": Instantiable, Sendable"),
			]),
			ModuleFixture(name: "Home", packageName: "Shop", swiftFileContent: ["public protocol Window {}"] + [
				type("Alpha", isSeam: true, ["@Instantiated let note: Note", "@Instantiated let deltaBuilder: Instantiator<Delta>"]),
				type("Delta", isSeam: true, ["@Instantiated let note: Note", "@Instantiated let thetaBuilder: Instantiator<Theta>"]),
				type("Theta", ["@Instantiated let gammaBuilder: SendableInstantiator<Gamma>"]),
				type("Gamma", isSeam: true, ["@Received let note: Note", "@Instantiated let betaBuilder: SendableInstantiator<Beta>", "@Instantiated let thetaBuilder: Instantiator<Theta>"]),
				type("Beta", isSeam: true, ["@Instantiated let alphaBuilder: Instantiator<Alpha>", #"@Instantiated(fulfilledByType: "Pane", onlyIfAvailable: true) let window: (any Window)?"#]),
				type("House", isSeam: true, ["@Instantiated let alphaBuilder: Instantiator<Alpha>"]),
			].map { "import Core\n\n" + $0 }, dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"import Core\nimport Home\n\n" + type("Pane", [], conformances: ", Window"),
				"import Core\nimport Home\n\n" + type("Main", isRoot: true, ["@Instantiated let note: Note", "@Instantiated let house: House"]),
			], dependencies: ["Core", "Home"]),
		]
	}

	private var filesToDelete: [URL]
}
