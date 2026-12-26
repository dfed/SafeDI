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

/// A property instantiated only if available whose type is spelled as no `@Instantiable` type can be, such as an array, in an
/// app with a library type. Only hand-written code builds such a type, so the property is `nil`, as without the library type.
struct SafeDIToolUnbuildableSpellingOnlyIfAvailableTests: ~Copyable {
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
	mutating func generate_passesNilForEachSpelling_whenAppBuildsTypeBesideLibraryType() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				Self.library(Self.type("Crate", ["lid: Lid"], arguments: "generateDependencyTree: true")),
				Self.app(
					Self.type("Shelf", Self.spellings.map { "\($0.label): \($0.type)" }),
					Self.type("Root", ["shelf: Shelf", "crate: Crate"], arguments: "isRoot: true"),
				),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Crates)
		import Crates
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_shelf() -> Shelf {
		            let names: [String]? = nil
		            let ages: [String: Int]? = nil
		            let size: (width: Int, height: Int)? = nil
		            let onTap: (() -> Void)? = nil
		            let kind: Lid.Type? = nil
		            return Shelf(names: names, ages: ages, size: size, onTap: onTap, kind: kind)
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        func __safeDI_crate() -> Crate {
		            _ = Crate.__safeDI_Crate_CBF29CE484222325.self // If this line does not compile, compile the code SafeDI generates for module Crates into Crates: under Bazel, add Crates’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Crate()
		        }
		        let crate: Crate = __safeDI_crate()
		        self.init(shelf: shelf, crate: crate)
		    }
		}
		""")
	}

	@Test(arguments: Position.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenPropertyStandsAt(position: Position, reversed: Bool) async throws {
		let names = "names: [String]?"
		let crate: [String]
		let shelf: [String]
		let root: [String]
		switch position {
		case .root:
			(crate, shelf, root) = (["lid: Lid"], [], [names, "shelf: Shelf", "crate: Crate"])
		case .libraryType:
			(crate, shelf, root) = (["lid: Lid", names], [], ["shelf: Shelf", "crate: Crate"])
		case .fill:
			(crate, shelf, root) = (["lid: Lid", "panel: any Panel"], [names], ["crate: Crate"])
		case .loop:
			(crate, shelf, root) = (["lid: Lid"], [names, "shelfBuilder: Instantiator<Shelf>"], ["shelf: Shelf", "crate: Crate"])
		}
		func modules(isSplit: Bool) -> [ModuleFixture] {
			let library = Self.type("Crate", crate, arguments: isSplit ? "generateDependencyTree: true" : "", reversed: reversed)
			let app = [
				Self.type("Shelf", shelf, arguments: "fulfillingAdditionalTypes: [Panel.self]", conformance: ", Panel", reversed: reversed),
				Self.type("Root", root, arguments: "isRoot: true", reversed: reversed),
			]
			return isSplit
				? [Self.library(library), Self.app(app[0], app[1])]
				: [ModuleFixture(name: "App", packageName: "Depot", swiftFileContent: Self.librarySources + [library] + app)]
		}
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: "\(position)", modules: modules(isSplit: true), oneModule: modules(isSplit: false), probe: "Root()", filesToDelete: &filesToDelete)
	}

	// MARK: Fixtures

	enum Position: CaseIterable {
		case root
		case libraryType
		case fill
		case loop
	}

	private static let spellings: [(label: String, type: String)] = [
		("names", "[String]?"),
		("ages", "[String: Int]?"),
		("size", "(width: Int, height: Int)?"),
		("onTap", "(() -> Void)?"),
		("kind", "Lid.Type?"),
	]

	private static let librarySources = [
		"public protocol Panel: Sendable {}",
		type("Lid", []),
	]

	private static func library(_ crate: String) -> ModuleFixture {
		ModuleFixture(name: "Crates", packageName: "Depot", swiftFileContent: librarySources + [crate])
	}

	private static func app(_ types: String...) -> ModuleFixture {
		ModuleFixture(name: "App", packageName: "Depot", swiftFileContent: types.map { "import Crates\n\n\($0)" }, dependencies: ["Crates"])
	}

	/// A type that instantiates `properties`, each its label and its type: the optional ones only if available.
	private static func type(_ name: String, _ properties: [String], arguments: String = "", conformance: String = "", reversed: Bool = false) -> String {
		let properties = reversed ? properties.reversed() : properties
		let labels = properties.map { String($0.prefix { $0 != ":" }) }
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
		public final class \(name): Instantiable, @unchecked Sendable\(conformance) {
		    public init(\(properties.joined(separator: ", "))) {
		\(labels.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    @Instantiated\($0.hasSuffix("?") ? "(onlyIfAvailable: true)" : "") public let \($0)" }.joined(separator: "\n"))
		}
		"""
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
