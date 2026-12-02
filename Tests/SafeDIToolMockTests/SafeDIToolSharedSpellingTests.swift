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
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Roots of one module that spell one protocol apart (`Service` and `any Service`), which `==` equates, above a subtree
/// they share that spells it `any Service`: each root's generated code spells it as the root's own declarations do, whatever the other roots spell and in whichever order the
/// module's files come, as it does when the root is the module's only one.
/// Whether a root's mock calls the home of a type the roots share (`MockHomes`) depends on which roots the module has, so
/// the comparison with a root alone runs without homes, and with homes the roots' output is the same in every order.
struct SafeDIToolSharedSpellingTests: ~Copyable {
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
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_spellsEachRootsServiceAsItsOwnDeclarations_whenSixRootsSpellItApartInEachOrder(laysOutMockRoots: Bool) async throws {
		let rootCount = 6
		var alone = [String: String]()
		for root in 0..<rootCount {
			let (output, namesDifferences) = try await Self.generate(files: Self.sharedFiles + Self.files(ofRoot: root), laysOutMockRoots: laysOutMockRoots, writesHomes: false, filesToDelete: &filesToDelete)
			#expect(namesDifferences == [], "root \(root) alone")
			for (name, text) in output where name.hasPrefix("Root\(root)") {
				alone[name] = text
			}
		}
		// Every root's files, in the six rotations of the roots' order, so that each spelling is met first by some run.
		for rotation in 0..<rootCount {
			let roots = (0..<rootCount).map { ($0 + rotation) % rootCount }
			let (output, namesDifferences) = try await Self.generate(files: Self.sharedFiles + roots.flatMap(Self.files(ofRoot:)), laysOutMockRoots: laysOutMockRoots, writesHomes: false, filesToDelete: &filesToDelete)
			#expect(namesDifferences == [], "rotation \(rotation)")
			let together = output.filter { name, _ in name.hasPrefix("Root") }
			#expect(together == alone, "rotation \(rotation)")
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheSameCodeInEachOrder_whenSixRootsSpellTheirServiceApartAndMocksCallHomes(laysOutMockRoots: Bool) async throws {
		let rootCount = 6
		var firstRotation: [String: String]?
		for rotation in 0..<rootCount {
			let roots = (0..<rootCount).map { ($0 + rotation) % rootCount }
			let (output, namesDifferences) = try await Self.generate(files: Self.sharedFiles + roots.flatMap(Self.files(ofRoot:)), laysOutMockRoots: laysOutMockRoots, writesHomes: true, filesToDelete: &filesToDelete)
			#expect(namesDifferences == [], "rotation \(rotation)")
			if let firstRotation {
				#expect(output == firstRotation, "rotation \(rotation)")
			} else {
				firstRotation = output
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The spelling root `root` and its screen use: `Service` and `any Service` in turn, so that each rotation of six
	/// roots starts with either.
	private static func spelling(ofRoot root: Int) -> String {
		root.isMultiple(of: 2) ? "Service" : "any Service"
	}

	private static let sharedFiles = [
		"""
		public protocol Service {}
		""",
		"""
		@Instantiable(fulfillingAdditionalTypes: [(any Service).self])
		public final class LiveService: Service, Instantiable {
		    public init() {}
		}
		""",
		// A subtree every root's screen instantiates, whose receiver spells the service `any Service` beneath it.
		"""
		@Instantiable(generateMock: true)
		public final class Panel: Instantiable {
		    public init(section: Section) {
		        self.section = section
		    }

		    @Instantiated let section: Section
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public final class Section: Instantiable {
		    public init(service: any Service) {
		        self.service = service
		    }

		    @Received let service: any Service
		}
		""",
	]

	private static func files(ofRoot root: Int) -> [String] {
		let spelling = spelling(ofRoot: root)
		return [
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root\(root): Instantiable {
			    public init(service: \(spelling), screen: Screen\(root)) {
			        self.service = service
			        self.screen = screen
			    }

			    @Instantiated let service: \(spelling)
			    @Instantiated let screen: Screen\(root)
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen\(root): Instantiable {
			    public init(service: \(spelling), panel: Panel) {
			        self.service = service
			        self.panel = panel
			    }

			    @Received let service: \(spelling)
			    @Instantiated let panel: Panel
			}
			""",
		]
	}

	/// Every file `generate` wrote for `files`, by name: dependency trees and mocks; and, for each mock root the module's
	/// mock worlds name from facts, each way its names from its world's top graph differ from today's, which spell each
	/// property as the root's own declarations do.
	private static func generate(files: [String], laysOutMockRoots: Bool, writesHomes: Bool, filesToDelete: inout [URL]) async throws -> (files: [String: String], namesDifferences: [String]) {
		let (stream, continuation) = AsyncStream.makeStream(of: MockRootNamesFromFactsReport.self)
		let files = try await MockBuilderHomesObservation.$writesHomes.withValue(writesHomes) {
			try await NodeRecordsObservation.$laysOutMockRoots.withValue(laysOutMockRoots) {
				try await NodeRecordsObservation.$recordsFilledCalls.withValue(laysOutMockRoots) {
					try await NodeRecordsObservation.$sharesMockWorlds.withValue(laysOutMockRoots) {
						try await MockRootNamesFromFactsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
							let output = try await executeSafeDIToolTest(
								swiftFileContent: files,
								buildSwiftOutputDirectory: true,
								filesToDelete: &filesToDelete,
							)
							var files = [String: String]()
							for (name, text) in output.dependencyTreeFiles {
								files[name] = text
							}
							for (name, text) in output.mockFiles {
								files[name] = text
							}
							return files
						}
					}
				}
			}
		}
		continuation.finish()
		var namesDifferences = [String]()
		for await report in stream {
			for root in report.roots where root.fromFacts != nil && !root.differences.isEmpty {
				namesDifferences.append("\(root.mockedType): \(root.differences.joined(separator: "; "))")
			}
		}
		return (files, namesDifferences)
	}
}
