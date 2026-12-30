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
@testable import SafeDIToolTestSupport

/// A library type hands the place that the app fills a value of its caller’s: `Workshop` hands `Window` the `Lamp` that its
/// `Gallery` reads. Its own loop builds a `Workshop` again, through a `Nook` that makes a `Lamp` for it, and through a `Balcony`
/// that it opens in a `@Sendable` function. So the app’s `Root` declares the `Lamp` of the first round alone.
struct SafeDIToolLibraryHandedValueOfItsRoundTests: ~Copyable {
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

	/// SafeDI 2.4.6 built each of these apps, and gave some later `Pane`s the `Lamp` of `Root`.
	@Test(arguments: [[], ["Nook"], ["Balcony"], ["Nook", "Balcony"]], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfItsRound_whenLoopOfTheLibraryMakesItsCallersValueAnew(featuresOfTheirOwn: [String], reversed: Bool) async throws {
		let app = Self.app(featuresOfTheirOwn: featuresOfTheirOwn)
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

	// MARK: Private

	private var filesToDelete: [URL]

	/// - Parameter featuresOfTheirOwn: Which types of the loop are library types, each of a module of its own. The others are in
	///   the module of `Workshop`.
	private static func app(featuresOfTheirOwn: [String]) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let features = [
			("Nook", "Trail", ["@Instantiated let lamp: Lamp", "@Instantiated(fulfilledByType: \"Balcony\") let westBuilder: ErasedInstantiator<(), any Arch>"]),
			("Balcony", "Arch", ["@Instantiated(fulfilledByType: \"Workshop\") let onwardBuilder: ErasedInstantiator<(), any Shutter>"]),
		].map { name, fulfilled, declarations in
			(name, text: type.type(name, isLibraryType: featuresOfTheirOwn.contains(name), conformance: fulfilled, fulfilling: fulfilled, declarations))
		}
		let modules = featuresOfTheirOwn.map { "\($0)s" }
		let text = """
		// module: Base package: shop
		\(["Window", "Trail", "Arch", "Shutter"].map { "public protocol \($0): Sendable {}" }.joined(separator: "\n"))
		\(type.type("Lamp", []))
		\(features.filter { featuresOfTheirOwn.contains($0.0) }.map { "// module: \($0.0)s package: shop\nimport Base\n\($0.text)" }.joined(separator: "\n"))
		// module: Workshops package: shop
		\((["Base"] + modules).map { "import \($0)" }.joined(separator: "\n"))
		\(features.filter { !featuresOfTheirOwn.contains($0.0) }.map(\.text).joined(separator: "\n"))
		\(type.type("Gallery", ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
		\(type.type("Hall", ["@Instantiated let near: any Trail"]))
		\(type.type("Workshop", isLibraryType: true, conformance: "Shutter", fulfilling: "Shutter", [
			"@Instantiated(onlyIfAvailable: true) let window: (any Window)?",
			"@Instantiated let gallery: Gallery",
			"@Instantiated let hall: Hall",
			"@Instantiated(fulfilledByType: \"Balcony\") let westBuilder: SendableErasedInstantiator<(), any Arch>",
		]))
		// module: App package: shop
		\((["Base"] + modules + ["Workshops"]).map { "import \($0)" }.joined(separator: "\n"))
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
		\(type.type("House", ["@Instantiated let workshop: Workshop"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let lamp: Lamp", "@Instantiated let house: House"]))
		"""
		return LibraryOwnTreeApp(name: "workshop-with-\(featuresOfTheirOwn.joined(separator: "-and-"))", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
	}
}
