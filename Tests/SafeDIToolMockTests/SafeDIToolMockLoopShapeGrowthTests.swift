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

/// How generating one mock grows with the types beneath it where many of them are in loops, or where one type stands both inside
/// and outside a thread-safe function. Every step of `GenerationWork` is held to it, also one that is added later.
struct SafeDIToolMockLoopShapeGrowthTests: ~Copyable {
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
	mutating func generate_growsWithTheTypes_whenEachTypeBeneathAChainIsBuiltAgainInALoopOfItsOwn() async throws {
		// The last of `size` links builds `size` homes, and each home and its room build each other. A walk up the chain for
		// each home would grow with the square of the size.
		try await expectLinearWork(inSizes: (12, 24, 48)) { size in
			[Self.mockedRoot(declarations: ["@Instantiated let link0: Link0"])]
				+ (0..<size).flatMap { index in
					[
						seamFixtureType(
							named: "Link\(index)",
							isFinalClass: true,
							declarations: index + 1 < size
								? ["@Instantiated let link\(index + 1): Link\(index + 1)"]
								: (0..<size).map { "@Instantiated let home\($0)Builder: Instantiator<Home\($0)>" },
						),
						seamFixtureType(named: "Home\(index)", isFinalClass: true, declarations: ["@Instantiated let room\(index)Builder: Instantiator<Room\(index)>"]),
						seamFixtureType(named: "Room\(index)", isFinalClass: true, declarations: ["@Instantiated let otherHome\(index)Builder: Instantiator<Home\(index)>"]),
					]
				}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithTheChain_whenItStandsInsideAndOutsideASendableBuilderOfItsHolder() async throws {
		// `Screen` holds the chain and builds itself again in a `@Sendable` function, so each link is built both inside such a
		// function and outside it.
		try await expectLinearWork(inSizes: (12, 24, 48)) { size in
			[
				Self.mockedRoot(declarations: ["@Instantiated let first: Screen", "@Instantiated let screenBuilder: Instantiator<Screen>", "@Instantiated let service: Service"]),
				seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Instantiated let screenBuilder: SendableInstantiator<Screen>", "@Instantiated let leaf: Leaf", "@Received let service: Service"]),
				seamFixtureType(named: "Leaf", isFinalClass: true, declarations: ["@Instantiated let link0: Link0", "@Received let service: Service"]),
				seamFixtureType(named: "Service", isFinalClass: true, declarations: []),
			] + (0..<size).map { link in
				seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: link + 1 < size ? ["@Instantiated let link\(link + 1): Link\(link + 1)"] : [])
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Root`, the one type with a mock.
	private static func mockedRoot(declarations: [String]) -> String {
		seamFixtureType(named: "Root", isFinalClass: true, declarations: declarations)
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
	}

	/// Expects no step to add more for each unit of size from the second size to the third than from the first to the second,
	/// and the mock to be written from the types’ bodies.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func expectLinearWork(inSizes sizes: (Int, Int, Int), sourceLocation: SourceLocation = #_sourceLocation, of fixture: (Int) -> [String]) async throws {
		var workBySize = [[GenerationWork.Step: Int]]()
		for size in [sizes.0, sizes.1, sizes.2] {
			let workTotals = GenerationWorkTotals()
			var filesMade = [URL]()
			defer { filesToDelete += filesMade }
			let files = fixture(size)
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: files,
					buildCombinedOutput: true,
					filesToDelete: &filesMade,
					// Only the counted work is checked.
					skipCompileVerification: true,
					activeCompilationConditions: ["DEBUG"],
					generatesAsRunNoTestObserves: true,
				)
			}
			workBySize.append(workTotals.recorded.reduce(into: [:]) { $0[$1.step, default: 0] += $1.elementCount })
		}
		var stepsThatGrowFaster = [String]()
		for step in GenerationWork.Step.allCases {
			let counts = workBySize.map { $0[step, default: 0] }
			if (counts[2] - counts[1]) * (sizes.1 - sizes.0) > (counts[1] - counts[0]) * (sizes.2 - sizes.1) {
				stepsThatGrowFaster.append("\(step.rawValue): \(counts)")
			}
		}
		#expect(stepsThatGrowFaster == [], sourceLocation: sourceLocation)
		#expect(workBySize.allSatisfy { $0[.bindingTypeBodies, default: 0] > 0 }, sourceLocation: sourceLocation)
	}
}
