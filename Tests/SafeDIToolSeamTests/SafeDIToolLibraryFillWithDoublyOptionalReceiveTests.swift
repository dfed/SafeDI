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

/// `App` fills the `badge` of the library type `Hall` with a `LiveBadge`, which receives `db: Db??` only if available. `Root` declares
/// `db: Db`, which the fill gets, as it would for a receive of `Db?`, and which `Root` builds first.
struct SafeDIToolLibraryFillWithDoublyOptionalReceiveTests: ~Copyable {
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
	mutating func generate_handsAppsValueToFill_whenFillReceivesItDoublyOptional() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Badge {}",
					seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
					seamFixtureType(named: "Hall", isSeam: true, declarations: ["@Instantiated let badge: any Badge"]),
				]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					"""
					import Feature

					@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
					public struct LiveBadge: Instantiable, Badge {
					    public init(db: Db??) {
					        self.db = db
					    }

					    @Received(onlyIfAvailable: true) let db: Db??
					}
					""",
					"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let hall: Hall", "@Instantiated let db: Db"]),
				], dependencies: ["Feature"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        let db = Db()
		        func __safeDI_badgeBuilder() -> __safeDI_Feature_Hall.__safeDI_BadgeCarrier<any Badge> {
		            .init(badge: { LiveBadge(db: db) })
		        }
		        func __safeDI_hall() -> Hall {
		            _ = Hall.__safeDI_Hall_47A377101D7EDA48.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Hall(__safeDI_badgeBuilder: __safeDI_badgeBuilder())
		        }
		        let hall: Hall = __safeDI_hall()
		        self.init(hall: hall, db: db)
		    }
		}
		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
