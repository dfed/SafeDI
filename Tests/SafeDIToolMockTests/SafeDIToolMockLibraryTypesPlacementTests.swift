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

/// How many functions the mock code of 2.4.7 writes for library types (`generateDependencyTree: true`) and for another
/// module's types, next to published SafeDI 2.4.6, and which modules it leaves on the mock code before it.
struct SafeDIToolMockLibraryTypesPlacementTests: ~Copyable {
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

	/// `Deck.mock` and `Feed.mock` each build another module’s `Board`, `Gauge` and `Needle` inside a thread-safe builder. 2.4.6
	/// writes 13 functions, those of the three types in each mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesAsManyFunctionsAsReleased_whenTwoMocksBuildOtherModulesPlainType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		#expect(try await functionCount(of: .plainType, inModule: "Mid", order: order) == 13)
	}

	/// `Tour.mock` and `Visit.mock` each build `Hall` with a thread-safe builder, and beneath it another module’s library type
	/// `Gallery` with its tree. 2.4.6 writes 18 functions, those of the tree in each mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesAsManyFunctionsAsReleased_whenTwoMocksBuildOtherModulesLibraryType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		#expect(try await functionCount(of: .libraryType, inModule: "Mid", order: order) == 18)
	}

	/// The library type `Catalog` stands at a plain place of `Fair.mock` and beneath a thread-safe builder, and has a mock of its
	/// own. 2.4.6 writes 28 functions, one or more per place of a type.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesFewerFunctionsThanReleased_whenLibraryTypeStandsAtPlainAndThreadSafePlaces(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		#expect(try await functionCount(of: .ownLibraryType, inModule: "Feature", order: order) == 17)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func generatedText(of application: MockLibraryTypesApplication, inModule moduleName: String, order: MockLibraryTypesApplication.PropertyOrder, sourceLocation: SourceLocation = #_sourceLocation) async throws -> String {
		let output = try await executeSafeDIToolMultiModuleTest(modules: application.moduleFixtures(order: order), integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		return try #require(output.modules[moduleName]?.generatedFiles["\(moduleName).swift"], sourceLocation: sourceLocation)
	}

	/// The functions the module's mocks declare, which stand after the library types' own trees.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func functionCount(of application: MockLibraryTypesApplication, inModule moduleName: String, order: MockLibraryTypesApplication.PropertyOrder) async throws -> Int {
		try await generatedText(of: application, inModule: moduleName, order: order).components(separatedBy: "\n").drop { $0 != "#if DEBUG" }.count { $0.contains("func __safeDI_") }
	}
}
