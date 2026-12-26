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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The order in which a library type creates a place that the app fills and a property that leads back to it.
struct SafeDIToolLibraryCreationOrderTests: ~Copyable {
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

	/// `Page` leads to its place `shade` through `screen` too, but only through another library’s place, which `Page` fills.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_createsSiblingBeforePlace_whenSiblingLeadsBackThroughPlaceOfAnotherLibrary(reversed: Bool) async throws {
		let shelf = seamFixtureType(named: "Shelf", isSeam: true, isFinalClass: true, declarations: [Self.contentBuilder])

		try await expectCreations("Screen, Shade, Page", byLastOf: "let root = Root()", "_ = root.shelf.contentBuilder.instantiate()", modules: Self.modulesOfPage(builtBy: shelf, reversed: reversed))
	}

	/// `Page` leads back as above, and the library makes a `Page` under a label of its own and enters the loop nowhere else.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_createsPlaceAndSiblingAsDeclared_whenLibraryEntersLoopThroughFillOnlyAtTypeOfPlace(reversed: Bool) async throws {
		let shelf = Self.type("Shelf", "pageBuilder: Instantiator<Page>", arguments: "generateDependencyTree: true", reversed: false)

		try await expectCreations(
			reversed ? "Screen, Shade, Page" : "Shade, Screen, Page",
			byLastOf: "let root = Root()", "_ = root.shelf.pageBuilder.instantiate()",
			modules: Self.modulesOfPage(builtBy: shelf, reversed: reversed),
		)
	}

	/// The library also makes the `Screen`, so that every way from there to the place `shade` goes through a `Page`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_createsSiblingBeforePlace_whenLibraryAlsoEntersLoopThroughFillAtSibling(reversed: Bool) async throws {
		let shelf = Self.type("Shelf", "pageBuilder: Instantiator<Page>", "screenBuilder: Instantiator<Screen>", arguments: "generateDependencyTree: true", reversed: false)

		try await expectCreations(
			"Screen, Shade, Page",
			byLastOf: "let root = Root()", "_ = root.shelf.pageBuilder.instantiate()",
			modules: Self.modulesOfPage(builtBy: shelf, reversed: reversed),
		)
	}

	// MARK: Fixtures

	/// Records what the types of the library and the app create.
	private static let creations = """
	public enum Creations {
	    nonisolated(unsafe) public static var names = [String]()

	    public static func record(_ name: String) {
	        names.append(name)
	    }
	}
	"""

	/// A type that records its creation. Each property is its label and its type.
	private static func type(_ name: String, _ properties: String..., conformances: String = "", arguments: String = "", reversed: Bool) -> String {
		let properties = reversed ? properties.reversed() : properties
		let labels = properties.map { String($0.prefix { $0 != ":" }) }
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
		public final class \(name): Instantiable, @unchecked Sendable\(conformances) {
		    public init(\(properties.joined(separator: ", "))) {
		\((labels.map { "        self.\($0) = \($0)" } + ["        Creations.record(\"\(name)\")"]).joined(separator: "\n"))
		    }

		\(properties.map { "    @Instantiated public let \($0)" }.joined(separator: "\n"))
		}
		"""
	}

	private static let contentBuilder = #"@Instantiated(fulfilledByType: "Page") public let contentBuilder: ErasedInstantiator<(), any Content>"#

	/// `Page` and its place `shade`, a `Screen` of another library whose place `Page` fills, `shelf`, and an app.
	private static func modulesOfPage(builtBy shelf: String, reversed: Bool) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: [
				creations,
				"public protocol Content {}\npublic protocol Shading: Sendable {}",
				"""
				@Instantiable(generateDependencyTree: true)
				public final class Screen: Instantiable, @unchecked Sendable {
				    public init(contentBuilder: ErasedInstantiator<(), any Content>) {
				        self.contentBuilder = contentBuilder
				        Creations.record("Screen")
				    }

				    \(contentBuilder)
				}
				""",
			]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				type("Page", "shade: any Shading", "screen: Screen", conformances: ", Content", arguments: "fulfillingAdditionalTypes: [Content.self]", reversed: reversed),
				shelf,
			].map { "import Base\n\n\($0)" }, dependencies: ["Base"]),
			app(building: "shelf: Shelf", dependencies: ["Base", "Feature"]),
		]
	}

	/// An app whose root builds `property` and which fills the place of an `any Shading`.
	private static func app(building property: String, dependencies: [String] = ["Feature"]) -> ModuleFixture {
		ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
			type("Shade", conformances: ", Shading", arguments: "fulfillingAdditionalTypes: [Shading.self]", reversed: false),
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let \(property)"]),
		].map { file in dependencies.map { "import \($0)\n" }.joined() + "\n\(file)" }, dependencies: dependencies)
	}

	/// Expects that the last of `statements` creates `names` in their order.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectCreations(_ names: String, byLastOf statements: String..., modules: [ModuleFixture]) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func walk() {
		    \((statements.dropLast() + ["Creations.names = []"] + statements.suffix(1)).joined(separator: "\n    "))
		    print(Creations.names.joined(separator: ", "))
		}
		walk()
		""", filesToDelete: &filesToDelete)

		if let printed {
			#expect(printed == "\(names)\n")
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
