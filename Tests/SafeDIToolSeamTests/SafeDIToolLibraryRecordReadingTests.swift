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

/// What a module reads from the file of a library it calls says of the values its places are handed.
struct SafeDIToolLibraryRecordReadingTests: ~Copyable {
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

	/// `Screen`’s levels hand its parameter `token` on above its call of `Panel`, whose place carries nothing of it. `Shell`
	/// makes that token, so the app’s fill can’t have it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationBoundAfterSite_whenLibraryBetweenHandsItsParameterToTheCallOfThePlacesLibrary() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveDetail.swift"]):9:5: error: `LiveDetail` receives `token: Token?`, which `Shell` builds where it calls `Panel`, but `Shell` passes the builder for `Panel`’s `detail: any Detail` (`detail` of `detailBuilder`) on from its own caller, which cannot hand it `Shell`’s values. Declare `@Received(onlyIfAvailable: true) let token: Token?` on `Panel`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Detail` in module `Middle` or a module it lists among its SafeDI dependencies, so `Shell` fills the builder itself.
			\(fixtures["Middle"]!["Shell.swift"]):10:5: note: `Shell` declares `token: Token` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: [
						"public protocol Detail: AnyObject {}",
						seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
						seamFixtureType(named: "Panel", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let detail: any Detail"]),
						seamFixtureType(named: "Card", isFinalClass: true, declarations: ["@Instantiated let panel: Panel"]),
						seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Received let token: Token", "@Instantiated let card: Card"]),
					]),
					ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: [
						"import Library\n\n" + seamFixtureType(named: "Shell", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
					], dependencies: ["Library"]),
					ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
						"import Library\n\n" + seamFixtureType(named: "LiveDetail", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let token: Token?"], conformances: ", Detail")
							.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Detail.self])\n"),
						"import Middle\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let shell: Shell"]),
					], dependencies: ["Library", "Middle"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
