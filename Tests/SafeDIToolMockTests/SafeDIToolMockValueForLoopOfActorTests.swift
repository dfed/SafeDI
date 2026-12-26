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

/// What the generated `mock()` of a type that builds itself hands on of a value nothing in the module builds, where another
/// mock of the module needs that value in a thread-safe builder. An `actor`’s initializer takes only what Swift can send to
/// it, so `mock()` may capture nothing but the value. Compared by value with what published SafeDI 2.4.6 built from the
/// same fixture. Under `SAFEDI_SKIP_COMPILE_CHECK` only the generation runs.
struct SafeDIToolMockValueForLoopOfActorTests: ~Copyable {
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

	@Test(arguments: ["actor", "final class"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsValueNothingBuildsToEveryRound_whenTypeBuildsItselfAndAnotherMockNeedsValueInSendableBuilder(keyword: String, isReversed: Bool) async throws {
		let fixtureFiles = ["App.swift": Self.fixture(sheetIs: keyword, isReversed: isReversed)]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			running: #"""
			func rounds(from first: Sheet) async -> String {
			    var sheet = first
			    var described = [String]()
			    for _ in 0..<3 {
			        await described.append(sheet.badge.name)
			        sheet = await sheet.again()
			    }
			    return described.joined(separator: ", ")
			}
			let author = Author()
			print("sheet: \(await rounds(from: Sheet.mock(author: author, badge: Pin(name: "taken"))))")
			print("sheets overridden: \(await rounds(from: Sheet.mock(author: author, badge: Pin(name: "taken"), safeDIOverrides: .init(againBuilder: .init { author, _, againBuilder in Sheet(author: author, badge: Pin(name: "set"), againBuilder: againBuilder) }))))")
			print("book: \(await rounds(from: Book.mock(author: author, badge: Pin(name: "book's")).sheetBuilder.instantiate()))")
			"""#,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == """
		sheet: taken, taken, taken
		sheets overridden: taken, set, set
		book: book's, book's, book's

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Sheet` builds itself through a plain `Instantiator` and needs a `Badge`, which nothing in the module builds. `Book`
	/// builds sheets through a `SendableInstantiator`, so its mock takes the `Badge` for a thread-safe function.
	private static func fixture(sheetIs keyword: String, isReversed: Bool) -> String {
		func arranged(_ properties: [String]) -> String {
			(isReversed ? properties.reversed() : properties).map { "    \($0)" }.joined(separator: "\n")
		}
		return """
		public protocol Badge: Sendable {
		    var name: String { get }
		}

		public struct Pin: Badge {
		    public init(name: String) {
		        self.name = name
		    }

		    public let name: String
		}

		public final class Author: Sendable {
		    public init() {}
		}

		@Instantiable(generateMock: true)
		public final class Book: Instantiable {
		    public init(author: Author, sheetBuilder: SendableInstantiator<Sheet>) {
		        self.author = author
		        self.sheetBuilder = sheetBuilder
		    }

		\(arranged([
			"@Forwarded public let author: Author",
			"@Instantiated public let sheetBuilder: SendableInstantiator<Sheet>",
		]))
		}

		@Instantiable(generateMock: true)
		public \(keyword) Sheet: Instantiable {
		    public init(author: Author, badge: any Badge, againBuilder: Instantiator<Sheet>) {
		        self.author = author
		        self.badge = badge
		        self.againBuilder = againBuilder
		    }

		\(arranged([
			"@Received public let author: Author",
			"@Instantiated public let badge: any Badge",
			"@Instantiated public let againBuilder: Instantiator<Sheet>",
		]))

		    public func again() -> Sheet {
		        againBuilder.instantiate()
		    }
		}
		"""
	}
}
