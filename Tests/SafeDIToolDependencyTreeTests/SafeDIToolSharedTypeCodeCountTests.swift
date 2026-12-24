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

/// The code of a type that is built by plain and by `Sendable` builders appears at most twice in a root’s or a seam’s
/// generated code, once in each form, however many places build the type.
struct SafeDIToolSharedTypeCodeCountTests: ~Copyable {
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

	@Test(arguments: [1, 2, 20])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesEachTypeAtMostTwice_whenPlainAndSendableBuildersOfARootReachIt(placeCount: Int) async throws {
		try await expectShelfWrittenAtMostTwice(attribute: "isRoot: true", placeCount: placeCount, declaresTheme: false)
	}

	/// What differs between the places, the `theme` each hands to `Page`, is a value the code takes, not another copy of it.
	@Test(arguments: [1, 2, 20])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesEachTypeAtMostTwice_whenEachPlaceOfARootDeclaresTheValueItReceives(placeCount: Int) async throws {
		try await expectShelfWrittenAtMostTwice(attribute: "isRoot: true", placeCount: placeCount, declaresTheme: true)
	}

	@Test(arguments: [1, 2, 20])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesEachTypeAtMostTwice_whenPlainAndSendableBuildersOfASeamReachIt(placeCount: Int) async throws {
		try await expectShelfWrittenAtMostTwice(attribute: "generateDependencyTree: true", placeCount: placeCount, declaresTheme: false)
	}

	@Test(arguments: [1, 2, 20])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesEachTypeAtMostTwice_whenEachPlaceOfASeamDeclaresTheValueItReceives(placeCount: Int) async throws {
		try await expectShelfWrittenAtMostTwice(attribute: "generateDependencyTree: true", placeCount: placeCount, declaresTheme: true)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Generates for a `Root` with `attribute`, which builds `placeCount` types by an `Instantiator` and as many by a
	/// `SendableInstantiator`, each of which holds a `Shelf`, which holds a `Book`, which holds a `Page`. Where
	/// `declaresTheme`, each of those types declares the `theme` that `Page` receives.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectShelfWrittenAtMostTwice(
		attribute: String,
		placeCount: Int,
		declaresTheme: Bool,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let placeDeclarations = (declaresTheme ? ["@Instantiated public let theme: Theme"] : []) + ["@Instantiated public let shelf: Shelf"]
		let types = [
			releasedValueType(named: "Root", attribute: attribute, declarations: (0..<placeCount).flatMap { index in
				["@Instantiated public let plain\(index)Builder: Instantiator<Plain\(index)>", "@Instantiated public let shared\(index)Builder: SendableInstantiator<Shared\(index)>"]
			}),
			releasedValueType(named: "Shelf", conformances: ", Sendable", declarations: ["@Instantiated public let book: Book"]),
			releasedValueType(named: "Book", conformances: ", Sendable", declarations: ["@Instantiated public let page: Page"]),
			releasedValueType(named: "Page", conformances: ", Sendable", declarations: declaresTheme ? ["@Received public let theme: Theme"] : []),
			releasedValueType(named: "Theme", conformances: ", Sendable"),
		] + (0..<placeCount).flatMap { index in
			[
				releasedValueType(named: "Plain\(index)", declarations: placeDeclarations),
				releasedValueType(named: "Shared\(index)", conformances: ", Sendable", declarations: placeDeclarations),
			]
		}

		let output = try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		let code = try #require(output.generatedFiles, sourceLocation: sourceLocation).values.joined(separator: "\n")
		let constructionCounts = Dictionary(uniqueKeysWithValues: ["Shelf", "Book", "Page"].map { ($0, code.components(separatedBy: " \($0)(").count - 1) })
		#expect(constructionCounts.filter { !(1...2).contains($0.value) } == [:], sourceLocation: sourceLocation)
	}
}
