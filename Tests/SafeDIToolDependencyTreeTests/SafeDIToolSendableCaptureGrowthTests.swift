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

/// The work of a root's `@Sendable` capture check over shapes whose paths grow exponentially with their size: cycles nested
/// one inside the next, each entered at two identities, and one big group every member of which the root enters. The check
/// folds each variant's function once, so its work, and the generation's, grows with the size, whether the graph captures
/// nothing or one receive deep in the nest captures a wrapper the root declares, whose error's chain comes from the fold.
struct SafeDIToolSendableCaptureGrowthTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_generatesWithWorkLinearInLevels_whenEachNestedCycleIsEnteredAtTwoIdentities() async throws {
		let (workByLevel, errorCounts) = try await workAndErrors(ofSizes: Self.sizes) { Self.nestedCycles(levels: $0, deepestReceivesTag: false) }
		#expect(errorCounts == [0, 0, 0])
		Self.expectLinear(workByLevel)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_reportsOneCaptureWithWorkLinearInLevels_whenDeepestMemberOfNestedCyclesReceivesRootsBuilder() async throws {
		let (workByLevel, errorCounts) = try await workAndErrors(ofSizes: Self.sizes) { Self.nestedCycles(levels: $0, deepestReceivesTag: true) }
		#expect(errorCounts == [1, 1, 1])
		Self.expectLinear(workByLevel)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_generatesWithWorkLinearInMembers_whenRootEntersEveryMemberOfOneBigGroup() async throws {
		let (workByMemberCount, errorCounts) = try await workAndErrors(ofSizes: Self.sizes) { Self.bigGroup(memberCount: $0) }
		#expect(errorCounts == [0, 0, 0])
		Self.expectLinear(workByMemberCount)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_sharesOneCreationWithWorkLinearInLevels_whenDeepestMemberOfNestedCyclesReceivesRootsLazyValue() async throws {
		// Each level hands the object that creates `leaf` on, so the walk from its readers up to `Root` passes every level.
		let (workByLevel, errorCounts) = try await workAndErrors(ofSizes: Self.sizes) { Self.nestedCycles(levels: $0, deepestReceivesTag: false, deepestReceivesLeaf: true) }
		#expect(errorCounts == [0, 0, 0])
		Self.expectLinear(workByLevel)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_sharesOneCreationWithWorkLinearInMembers_whenEveryMemberOfOneBigGroupReceivesRootsLazyValue() async throws {
		let (workByMemberCount, errorCounts) = try await workAndErrors(ofSizes: Self.sizes) { Self.bigGroup(memberCount: $0, receivesLeaf: true) }
		#expect(errorCounts == [0, 0, 0])
		Self.expectLinear(workByMemberCount)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let sizes = [4, 8, 16]

	/// The work every step of the generation counts (`GenerationWork`), and the number of errors it reports, at each size.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func workAndErrors(ofSizes sizes: [Int], swiftFileContent: (Int) -> [String]) async throws -> (work: [Int: Int], errorCounts: [Int]) {
		var workBySize = [Int: Int]()
		var errorCounts = [Int]()
		if let smallestSize = sizes.first {
			// The smallest size also generates with each world's report checked, uncounted, so that the checks still
			// see each shape. An error it reports is the one the counted run of the same size reports.
			var files = [URL]()
			_ = try? await executeSafeDIToolTest(swiftFileContent: swiftFileContent(smallestSize), buildSwiftOutputDirectory: true, filesToDelete: &files, skipCompileVerification: true)
			filesToDelete += files
		}
		for size in sizes {
			let content = swiftFileContent(size)
			var files = [URL]()
			let count = GenerationWorkCount(of: Set(GenerationWork.Step.allCases))
			let errorCount: Int = await GenerationWork.$observer.withValue(count.observer) {
				do {
					// Counted without each world's report, which draws every path through a world: these graphs
					// double their paths with each level.
					_ = try await executeSafeDIToolTest(swiftFileContent: content, buildSwiftOutputDirectory: true, filesToDelete: &files, skipCompileVerification: true, checksEveryWorldReport: false)
					return 0
				} catch {
					return "\(error)".components(separatedBy: "\n").count { $0.contains(": error: ") }
				}
			}
			filesToDelete += files
			workBySize[size] = count.elementCount
			errorCounts.append(errorCount)
		}
		return (workBySize, errorCounts)
	}

	/// Expects the work to at most double, with a tenth to spare, each time the size doubles.
	private static func expectLinear(_ workBySize: [Int: Int]) {
		for (smaller, larger) in zip(sizes, sizes.dropFirst()) {
			let smallerWork = workBySize[smaller] ?? 0
			let largerWork = workBySize[larger] ?? 0
			#expect(smallerWork > 0)
			#expect(Double(largerWork) / Double(max(smallerWork, 1)) <= 2 * 1.1, "The generation does \(smallerWork) units of work at size \(smaller) and \(largerWork) at size \(larger)")
		}
	}

	/// Levels of two-member cycles, `X<n>` and `Y<n>` building each other, where `X<n>` builds `X<n+1>` and `Y<n>` builds
	/// `Y<n+1>` `@Sendable`, and `X<n+1>` builds `X<n>` again: each level's cycle is entered at both its members. Where
	/// `deepestReceivesTag`, the deepest `X` receives the root's `Instantiator<Tag>`, which a `@Sendable` function above it
	/// captures. Where `deepestReceivesLeaf`, it receives the root's lazy `leaf`.
	private static func nestedCycles(levels: Int, deepestReceivesTag: Bool, deepestReceivesLeaf: Bool = false) -> [String] {
		var content = [
			declaration(of: "Root", isRoot: true, instantiated: ["x0Builder: Instantiator<X0>", "tagBuilder: Instantiator<Tag>"] + (deepestReceivesLeaf ? [lazyLeaf] : []), received: []),
			"@Instantiable public final class Tag: Instantiable { public init() {} }",
		] + (deepestReceivesLeaf ? [leaf] : [])
		for level in 0..<levels {
			for member in ["X", "Y"] {
				let partner = member == "X" ? "y\(level)Builder: Instantiator<Y\(level)>" : "x\(level)Builder: Instantiator<X\(level)>"
				var instantiated = [partner]
				if level + 1 < levels {
					instantiated.append(member == "X" ? "x\(level + 1)Builder: Instantiator<X\(level + 1)>" : "y\(level + 1)Builder: SendableInstantiator<Y\(level + 1)>")
				}
				if member == "X", level > 0 {
					instantiated.append("x\(level - 1)Builder: Instantiator<X\(level - 1)>")
				}
				let received = member == "X" && level + 1 == levels ? (deepestReceivesTag ? ["tagBuilder: Instantiator<Tag>"] : []) + (deepestReceivesLeaf ? ["leaf: Leaf"] : []) : []
				content.append(declaration(of: "\(member)\(level)", instantiated: instantiated, received: received))
			}
		}
		return content
	}

	/// A ring of `memberCount` types, each building the next and, `@Sendable`, the one after it, every one of which the root
	/// builds. Where `receivesLeaf`, each receives the root's lazy `leaf`.
	private static func bigGroup(memberCount: Int, receivesLeaf: Bool = false) -> [String] {
		var content = [declaration(of: "Root", isRoot: true, instantiated: (0..<memberCount).map { "n\($0)Builder: Instantiator<N\($0)>" } + (receivesLeaf ? [lazyLeaf] : []), received: [])]
		if receivesLeaf {
			content.append(leaf)
		}
		for member in 0..<memberCount {
			let next = (member + 1) % memberCount
			let afterNext = (member + 2) % memberCount
			content.append(declaration(of: "N\(member)", instantiated: ["n\(next)Builder: Instantiator<N\(next)>", "n\(afterNext)Builder: SendableInstantiator<N\(afterNext)>"], received: receivesLeaf ? ["leaf: Leaf"] : []))
		}
		return content
	}

	private static let leaf = "@Instantiable public final class Leaf: Instantiable, Sendable { public init() {} }"
	private static let lazyLeaf = "leaf: LazilyInstantiated<Leaf>"

	private static func declaration(of typeName: String, isRoot: Bool = false, instantiated: [String], received: [String]) -> String {
		let parameters = instantiated + received
		let labels = parameters.map { $0.components(separatedBy: ":")[0] }
		let properties = instantiated.map { "    @Instantiated let \($0)" } + received.map { "    @Received let \($0)" }
		return """
		@Instantiable\(isRoot ? "(isRoot: true)" : "") public final class \(typeName): Instantiable {
		\(properties.joined(separator: "\n"))
		    public init(\(parameters.joined(separator: ", "))) { \(labels.map { "self.\($0) = \($0)" }.joined(separator: "; ")) }
		}
		"""
	}
}
