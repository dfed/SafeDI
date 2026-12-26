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

/// `generate` compares the code it is about to write with what the declarations ask for, and reports each declaration whose
/// code is missing. No known input makes the generator lose code, so these tests lose it (`GeneratedCodeLoss`) after the
/// generator has returned it.
struct SafeDIToolMissingGeneratedCodeTests: ~Copyable {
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
	mutating func generate_throwsError_whenInitializerOfRootIsLost() async throws {
		await assertThrowsError(diagnostics: { fixtures in
			"\(fixtures["Root.swift"]):1:1: error: \(Self.missing("generated initializer", of: "Root"))"
		}) {
			try await GeneratedCodeLoss.$lostRoots.withValue(["Root"]) {
				try await executeSafeDIToolTest(swiftFileContent: [Self.type("Root", attribute: "@Instantiable(isRoot: true)"), Self.leaf], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenInitializerOfLibraryTypeIsLost() async throws {
		await assertThrowsError(diagnostics: { fixtures in
			"\(fixtures["Screen.swift"]):1:1: error: \(Self.missing("generated initializer", of: "Screen"))"
		}) {
			try await GeneratedCodeLoss.$lostRoots.withValue(["Screen"]) {
				try await executeSafeDIToolTest(swiftFileContent: [Self.type("Screen", attribute: "@Instantiable(generateDependencyTree: true)"), Self.leaf], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenMockIsLost() async throws {
		await assertThrowsError(diagnostics: { fixtures in
			"\(fixtures["Screen.swift"]):1:1: error: \(Self.missing("generated `mock()`", of: "Screen"))"
		}) {
			try await GeneratedCodeLoss.$lostMocks.withValue(["Screen"]) {
				try await executeSafeDIToolTest(swiftFileContent: [Self.type("Screen", attribute: "@Instantiable(generateMock: true)"), Self.leaf], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenMockTheConfigurationListsIsLost() async throws {
		await assertThrowsError(diagnostics: { fixtures in
			"\(fixtures["Screen.swift"]):1:1: error: \(Self.missing("generated `mock()`", of: "Screen"))"
		}) {
			try await GeneratedCodeLoss.$lostMocks.withValue(["Screen"]) {
				try await executeSafeDIToolTest(swiftFileContent: ["#SafeDIConfiguration(additionalMocksToGenerate: [\"Screen\"])", Self.type("Screen", attribute: "@Instantiable"), Self.leaf], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsEveryLostInitializerInSourceOrder_whenManyAreLost() async throws {
		// Twenty roots whose names sort otherwise than they are declared.
		let names = (0..<20).map { "Root\(($0 * 7) % 20)" }
		let roots = names.map { Self.type($0, attribute: "@Instantiable(isRoot: true)") }.joined(separator: "\n\n")
		await assertThrowsError(diagnostics: { fixtures in
			names.enumerated().map { index, name in
				"\(fixtures["Roots.swift"]):\(8 * index + 1):1: error: \(Self.missing("generated initializer", of: name))"
			}.joined(separator: "\n")
		}) {
			try await GeneratedCodeLoss.$lostRoots.withValue(Set(names)) {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Roots.swift": roots, "Leaf.swift": Self.leaf], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesNoFile_whenInitializerOfRootIsLost() async throws {
		let directory = TestTemporaryDirectory.root.appendingPathComponent("SafeDIToolMissingGeneratedCode-\(UUID().uuidString)", isDirectory: true)
		filesToDelete.append(directory)
		let sources = directory.appendingPathComponent("Sources", isDirectory: true)
		let outputs = directory.appendingPathComponent("Outputs", isDirectory: true)
		try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
		try FileManager.default.createDirectory(at: outputs, withIntermediateDirectories: true)
		try Self.type("Root", attribute: "@Instantiable(isRoot: true)").write(to: sources.appendingPathComponent("Root.swift"), atomically: true, encoding: .utf8)
		try Self.leaf.write(to: sources.appendingPathComponent("Leaf.swift"), atomically: true, encoding: .utf8)
		let tool = try Generate.parse([
			"--include", sources.path,
			"--combined-output", outputs.appendingPathComponent("Generated.swift").path,
			"--module-info-output", outputs.appendingPathComponent("App.safedi").path,
		])

		await #expect(throws: (any Error).self) {
			try await GeneratedCodeLoss.$lostRoots.withValue(["Root"]) {
				try await tool.run()
			}
		}

		#expect(try FileManager.default.contentsOfDirectory(atPath: outputs.path) == [])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let leaf = """
	@Instantiable
	public struct Leaf: Instantiable {
	    public init() {}
	}
	"""

	/// A type of seven lines that builds a `Leaf`.
	private static func type(_ name: String, attribute: String) -> String {
		"""
		\(attribute)
		public struct \(name): Instantiable {
		    public init(leaf: Leaf) {
		        self.leaf = leaf
		    }
		    @Instantiated let leaf: Leaf
		}
		"""
	}

	private static func missing(_ code: String, of type: String) -> String {
		"SafeDI cannot yet generate code for `\(type)`: its \(code) is missing from the generated code. Please file an issue with this graph."
	}
}
