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

/// How the mocks of a module that call another module's public mock grow with the types a call's fill builds, and how
/// often a fill that many mocks hand the same public mock is bound.
struct SafeDIToolMockCallsPublicMockGrowthTests: ~Copyable {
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

	/// `Page00`'s mock fills the place of `Shelf` with a chain of 8, 16 and 32 types: one function for each type but the
	/// last, which is built in place, one for the builder and one for the call.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesOneFunctionForEachType_whenFillOfCalledPublicMockBuildsChain() async throws {
		var functionCounts = [Int]()
		for length in [8, 16, 32] {
			let output = try await executeSafeDIToolMultiModuleTest(modules: Self.mocksOverSharedFill(mockCount: 1, chainLength: length), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			let text = try #require(output.modules["Feature"]?.generatedFiles["Feature.swift"])
			functionCounts.append(text.components(separatedBy: "\n").count { $0.contains("func __safeDI_") })
		}
		#expect(functionCounts == [9, 17, 33])
	}

	/// 1, 10 and 100 mocks of a module each hand the public mock of `Shelf` a fill of the same eight types. The call, its
	/// level and the eight types are bound once for the module, so each mock adds the binding of its own type alone, two steps.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_bindsCallAndItsFillOnce_whenManyMocksCallSamePublicMock() async throws {
		var bindings = [Int]()
		for mockCount in [1, 10, 100] {
			let workTotals = GenerationWorkTotals()
			var filesMade = [URL]()
			defer { filesToDelete += filesMade }
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: Self.mocksOverSharedFill(mockCount: mockCount, chainLength: 8), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
			}
			bindings.append(workTotals.recorded.filter { $0.step == .bindingTypeBodies }.map(\.elementCount).reduce(0, +))
		}
		#expect(bindings == [21, 39, 219])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `mockCount` mocks of `Feature`, each of a type that builds `Kit`'s `Shelf`, whose place `Feature` fills with the first
	/// of `chainLength` types that each build the next.
	private static func mocksOverSharedFill(mockCount: Int, chainLength: Int) -> [ModuleFixture] {
		[
			ModuleFixture(
				name: "Kit",
				packageName: "Shop",
				swiftFileContent: ["""
				public protocol Labeled {}

				@Instantiable(generateMock: .public)
				public final class Shelf: Instantiable {
				    init(label: any Labeled, width: Int = 1) { self.label = label; self.width = width }
				    @Instantiated let label: any Labeled
				    let width: Int
				}
				"""],
			),
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: (0..<mockCount).map { number in
					"""
					import Kit

					@Instantiable(generateMock: true)
					public final class Page\(padded(number)): Instantiable {
					    public init(shelf: Shelf) { self.shelf = shelf }
					    @Instantiated let shelf: Shelf
					}
					"""
				} + (0..<chainLength).map { number in
					let isLast = number + 1 == chainLength
					return """
					import Kit

					@Instantiable\(number == 0 ? "(fulfillingAdditionalTypes: [Labeled.self])" : "")
					public final class Tag\(padded(number)): Instantiable\(number == 0 ? ", Labeled" : "") {
					    public init(\(isLast ? "" : "next: Tag\(padded(number + 1)), ")name: String = "tag") { \(isLast ? "" : "self.next = next; ")self.name = name }
					    \(isLast ? "" : "@Instantiated let next: Tag\(padded(number + 1))")
					    let name: String
					}
					"""
				},
				dependencies: ["Kit"],
			),
		]
	}

	private static func padded(_ number: Int) -> String {
		number < 10 ? "0\(number)" : "\(number)"
	}
}
