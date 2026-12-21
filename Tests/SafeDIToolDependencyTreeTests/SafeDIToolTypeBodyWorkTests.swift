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

/// What laying out roots from the module’s bodies of types costs (`TypeBodies`, `RootReads`): the module binds each type
/// and answers its reads once, and a root pays for the functions it writes and what they take.
struct SafeDIToolTypeBodyWorkTests: ~Copyable {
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
	mutating func run_addsTheSameWorkForEachRoot_whenRootsSharingTypesDouble() async throws {
		let work = try await work(ofSizes: [5, 10, 20]) { Self.chain(typeCount: 40, rootCount: $0) }
		for step in Self.steps {
			#expect(work[20][step] - work[10][step] == 2 * (work[10][step] - work[5][step]))
		}
		// Another root adds its own body and the one property it binds, never the bodies of the types beneath, and the type
		// it builds reads nothing from it.
		#expect(work[10][.bindingTypeBodies] - work[5][.bindingTypeBodies] == 5 * 2)
		#expect(work[10][.answeringReadsFromAbove] - work[5][.answeringReadsFromAbove] == 0)
	}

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

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheTypes_whenChainOfTypesReadingOneValueDoubles() async throws {
		try await expectLinearWork(inSizes: (50, 100, 200)) { Self.chain(typeCount: $0, rootCount: 1) }
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheLoop_whenLoopOfBuildersReadingOneValueDoubles() async throws {
		try await expectLinearWork(inSizes: (10, 20, 40)) { size in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let value: Value", "@Instantiated let member0Builder: Instantiator<Member0>"]),
				seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
			] + (0..<size).map { member in
				seamFixtureType(named: "Member\(member)", isFinalClass: true, declarations: ["@Instantiated let member\((member + 1) % size)Builder: Instantiator<Member\((member + 1) % size)>", "@Received let value: Value"])
			}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheLabels_whenLoopOfTwoBuildersReadsTwiceAsManyLabels() async throws {
		try await expectLinearWork(inSizes: (60, 120, 240)) { labelCount in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<labelCount).map { "@Instantiated let value\($0): Value" } + ["@Instantiated let firstBuilder: Instantiator<First>"]),
				seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
				seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let secondBuilder: Instantiator<Second>"]),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: (0..<labelCount).map { "@Received let value\($0): Value" } + ["@Instantiated let firstBuilder: Instantiator<First>"]),
			]
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_growsWithTheCallers_whenTwiceAsManyBuildersHandOneTypeAValueOfTheirOwn() async throws {
		try await expectLinearWork(inSizes: (20, 40, 80)) { callerCount in
			[
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<callerCount).map { "@Instantiated let caller\($0)Builder: Instantiator<Caller\($0)>" }),
				seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Shared", isFinalClass: true, declarations: ["@Instantiated let reader: Reader"]),
				seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Received let value: Value"]),
			] + (0..<callerCount).map { caller in
				seamFixtureType(named: "Caller\(caller)", isFinalClass: true, declarations: [caller % 2 == 0 ? "@Instantiated let value: Value" : "@Forwarded let value: Value", "@Instantiated let shared: Shared"])
			}
		}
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

	private static let steps: [GenerationWork.Step] = [.bindingTypeBodies, .answeringReadsFromAbove, .settlingReadsOfRoot]

	private var filesToDelete: [URL]

	/// A chain of types whose last reads a value the root binds, so that every type between hands it on.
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
	private mutating func work(ofSizes sizes: [Int], in fixture: (Int) -> [String]) async throws -> WorkBySize {
		var result = WorkBySize()
		for size in sizes {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: fixture(size),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where Self.steps.contains(work.step) {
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
}
