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
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A place a library's file lists that the app's code would hand `nil` though the app declares a type for it.
struct SafeDIToolSeamPlaceWithoutFillTests: ~Copyable {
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
	mutating func generate_reportsPlaceThenFillsIt_whenLibrarysFileListsItsCaseAtAnotherSite() async throws {
		let library = try await executeSafeDIToolMultiModuleTest(modules: [Self.library], integration: .moduleInfo, filesToDelete: &filesToDelete)
		let module = try #require(library.modules["Lib"])
		let file = try #require(module.moduleInfoFile)
		let path = try #require(module.moduleInfoOutputPath)
		let expected = try await Self.generatedCode(readingLibraryAt: path, filesToDelete: &filesToDelete)

		let compiled = try await executeSafeDIToolMultiModuleTest(modules: [Self.library, Self.app], integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(compiled.modules["App"]?.generatedFiles.values.sorted() == expected?.values.sorted())

		try ModuleInfoFile(module: file.module, moduleName: "Lib", seamSignatures: file.seamSignatures.decoded.map(Self.listingPlacesAtAnotherSite), view: file.view)
			.moduleInfoData
			.write(to: URL(fileURLWithPath: path))

		// The run that reads the file throws, so `generate` runs again computing the library's signature itself. The harness
		// records what the first run threw.
		// A type's position isn't part of its module's file, so the error names the file alone.
		let error = "/Shop/Sources/Lib/Screen.swift: error: SafeDI cannot find what this module gives `Screen` for `detail`. Please file an issue with this graph."
		var files = [URL]()
		defer { filesToDelete += files }
		var code: [String: String]?
		try await withKnownIssue("the run that reads the changed file throws") {
			code = try await Self.generatedCode(readingLibraryAt: path, filesToDelete: &files)
		} matching: { issue in
			issue.comments.contains { $0.rawValue.hasSuffix(error) }
		}
		#expect(code == expected)
	}

	// MARK: Fixtures

	private static let library = ModuleFixture(name: "Lib", packageName: "Shop", swiftFileContent: [
		"public protocol Detail: AnyObject {}",
		seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated(onlyIfAvailable: true) let detail: (any Detail)?"]),
	])

	/// `stored` with every case of a place naming a site that the signature holds no place at.
	private static func listingPlacesAtAnotherSite(_ stored: StoredSeamSignature) -> StoredSeamSignature {
		StoredSeamSignature(seamType: stored.seamType, signature: stored.signature.map { signature in
			var signature = signature
			for index in signature.scopeEnums.indices {
				for position in signature.scopeEnums[index].cases.indices {
					signature.scopeEnums[index].cases[position].kind = .place(sites: [SeamSignature.Hole.Site(seamType: stored.seamType, path: [])])
				}
			}
			return signature
		})
	}

	/// An app that builds `Screen` and declares a type for its place.
	private static let app = ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
		"import Lib\n\n" + seamFixtureType(named: "LiveDetail", isFinalClass: true, declarations: [], conformances: ", Detail")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Detail.self])\n"),
		"import Lib\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
	], dependencies: ["Lib"])

	/// The code of `app` with the library's file at `path`. A run that reads one file has no module to compile the code with,
	/// so the test compiles it beside the library in a run of both.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func generatedCode(readingLibraryAt path: String, filesToDelete: inout [URL]) async throws -> [String: String]? {
		try await executeSafeDIToolTest(
			swiftFileContent: app.swiftFileContent,
			dependentModuleInfoPaths: [path],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			skipCompileVerification: true,
		).dependencyTreeFiles
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
