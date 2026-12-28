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

/// What laying out roots from the module’s bodies of types costs (`TypeBodies`, `RootReads`, `RootCode`, `RootCaptures`): the
/// module binds each type and answers its reads once, and a root pays for the functions it writes and what they take.
struct Old412SafeDIToolTypeBodyWorkTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_buildsNoWorldOfFacts_whenModuleGeneratesNoLibraryType() async throws {
		// A world hashes the values of its declarations as it is built, one world for each root: only a module that
		// generates a library type builds them.
		var hashedValueCounts = [Bool: Int]()
		for generatesLibraryType in [false, true] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.chain(typeCount: 5, rootCount: 3) + (generatesLibraryType ? [unrelatedLibraryType] : []),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where work.step == .hashingWorldValues {
				hashedValueCounts[generatesLibraryType, default: 0] += work.elementCount
			}
		}
		#expect(hashedValueCounts[false] == nil)
		#expect(hashedValueCounts[true, default: 0] > 0)
	}

	// MARK: Private

	private struct Work {
		var countByStep = [GenerationWork.Step: Int]()

		subscript(step: GenerationWork.Step) -> Int {
			countByStep[step, default: 0]
		}
	}

	private struct WorkBySize {
		var workBySize = [Int: Work]()

		subscript(size: Int) -> Work {
			workBySize[size, default: Work()]
		}
	}

	private static let steps: [GenerationWork.Step] = [.bindingTypeBodies, .answeringReadsFromAbove, .orderingRowsOfTypeBodies, .findingWrappersAndSendableBuilders, .settlingReadsOfRoot]
	private static let countedSteps = steps + [.writingLoopsOfRoot, .findingCapturesOfRoot, .writingFunctionLines]

	private var filesToDelete: [URL]

	private static func actor(named name: String, declarations: [String]) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations)
			.replacingOccurrences(of: "final class \(name)", with: "actor \(name)")
	}

	/// A loop of `size` builders, each of which builds the next and the one after it, whose last member reads the root's
	/// `valueCount` lazy values, and in which each member declares again the values `declaringAgain` names.
	private static func loopReadByItsLastMember(size: Int, valueCount: Int, declaringAgain: (Int) -> [Int]) -> [String] {
		[
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<valueCount).map { "@Instantiated let value\($0): LazilyInstantiated<Value>" } + ["@Instantiated let member0Builder: Instantiator<Member0>"]),
			seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
		] + (0..<size).map { member in
			seamFixtureType(
				named: "Member\(member)",
				isFinalClass: true,
				declarations: ["@Instantiated let member\((member + 1) % size)Builder: Instantiator<Member\((member + 1) % size)>", "@Instantiated let member\((member + 2) % size)Builder: Instantiator<Member\((member + 2) % size)>"]
					+ declaringAgain(member).map { "@Instantiated let value\($0): Value" }
					+ (member == size - 1 ? (0..<valueCount).map { "@Received let value\($0): Value" } : []),
			)
		}
	}

	/// A root that builds `count` pages, each of which declares `value` as a plain lazy wrapper and builds `type` in a
	/// `@Sendable` function, which cannot capture the wrapper.
	private static func pages(count: Int, building type: String) -> [String] {
		[
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<count).map { "@Instantiated let page\($0): Page\($0)" }),
			seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
		] + (0..<count).map { page in
			seamFixtureType(named: "Page\(page)", isFinalClass: true, declarations: ["@Instantiated let value: LazilyInstantiated<Value>", "@Instantiated let typeBuilder: SendableInstantiator<\(type)>"])
		}
	}

	/// A chain of types whose last reads a value that `Top`, the type every root builds, binds, so that every type between
	/// hands it on, and no type reads anything from a root.
	private static func chain(typeCount: Int, rootCount: Int) -> [String] {
		(0..<rootCount).map { root in
			seamFixtureType(named: "Root\(root)", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let top: Top"])
		} + [
			seamFixtureType(named: "Top", isFinalClass: true, declarations: ["@Instantiated let value: Value", "@Instantiated let link0: Link0"]),
			seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
		] + (0..<typeCount).map { link in
			seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: [link + 1 < typeCount ? "@Instantiated let link\(link + 1): Link\(link + 1)" : "@Received let value: Value"])
		}
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(ofSizes sizes: [Int], isRefused: Bool = false, in fixture: (Int) -> [String]) async throws -> WorkBySize {
		var result = WorkBySize()
		for size in sizes {
			let workTotals = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete.append(contentsOf: files) }
			let content = fixture(size)
			let error = await GenerationWork.$observer.withValue(workTotals.observer) {
				do {
					_ = try await executeSafeDIToolTest(
						swiftFileContent: content,
						buildSwiftOutputDirectory: true,
						filesToDelete: &files,
						skipCompileVerification: true,
					)
					return (any Error)?.none
				} catch {
					return error
				}
			}
			if isRefused {
				#expect(error != nil)
			} else if let error {
				throw error
			}
			for work in workTotals.recorded where Self.countedSteps.contains(work.step) {
				result.workBySize[size, default: Work()].countByStep[work.step, default: 0] += work.elementCount
			}
		}
		return result
	}

	/// Expects each step to count something, and to add twice as much where the size grows by twice as much.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func expectLinearWork(inSizes sizes: (Int, Int, Int), of fixture: (Int) -> [String]) async throws {
		let work = try await work(ofSizes: [sizes.0, sizes.1, sizes.2], in: fixture)
		for step in Self.steps {
			#expect(work[sizes.0][step] > 0)
			#expect(work[sizes.2][step] - work[sizes.1][step] == 2 * (work[sizes.1][step] - work[sizes.0][step]), "\(step)")
		}
	}

	/// A root above `pageCount` pages, each with a loop of its own, whose screen builds the next page, and all but the first
	/// with an actor that receives the builder of the loop before it.
	private static func nestedLoopsWithActors(pageCount: Int) -> [String] {
		let pages = (0..<pageCount).map { page in
			let cache = page > 0 ? ["@Instantiated let cache\(page): Cache\(page)"] : []
			return seamFixtureType(named: "Page\(page)", isFinalClass: true, declarations: ["@Instantiated let screen\(page)Builder: Instantiator<Screen\(page)>"] + cache)
		}
		let screens = (0..<pageCount).map { page in
			let nextPage = page + 1 < pageCount ? ["@Instantiated let page\(page + 1)Builder: Instantiator<Page\(page + 1)>"] : []
			return seamFixtureType(named: "Screen\(page)", isFinalClass: true, declarations: nextPage + ["@Received let screen\(page)Builder: Instantiator<Screen\(page)>"])
		}
		let caches = (1..<pageCount).map { page in
			actor(named: "Cache\(page)", declarations: ["@Received let screen\(page - 1)Builder: Instantiator<Screen\(page - 1)>"])
		}
		return [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let page0Builder: Instantiator<Page0>"])] + pages + screens + caches
	}

	/// Expects a build that is refused for what a `@Sendable` function captures to find it in work that adds twice as much
	/// where the size grows by twice as much: a join keeps a fixed number of declarations, however many reach it.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func expectLinearSearchForCaptures(inSizes sizes: (Int, Int, Int), of fixture: (Int) -> [String]) async throws {
		let work = try await work(ofSizes: [sizes.0, sizes.1, sizes.2], isRefused: true, in: fixture)
		let steps = [sizes.0, sizes.1, sizes.2].map { work[$0][.findingCapturesOfRoot] }
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}
}
