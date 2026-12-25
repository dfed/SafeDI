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

/// Counts what laying out roots from the module’s bodies of types costs (`TypeBodies`, `RootReads`, `RootCode`,
/// `RootCaptures`), for tests that compare fixtures of one shape at several sizes.
enum TypeBodyWork {
	/// The elements each counted step read.
	struct Counts {
		fileprivate var countByStep = [GenerationWork.Step: Int]()

		subscript(step: GenerationWork.Step) -> Int {
			countByStep[step, default: 0]
		}
	}

	struct BySize {
		fileprivate var countsBySize = [Int: Counts]()

		subscript(size: Int) -> Counts {
			countsBySize[size, default: Counts()]
		}
	}

	/// The steps that every fixture with a value received from above takes.
	static let steps: [GenerationWork.Step] = [.bindingTypeBodies, .answeringReadsFromAbove, .orderingRowsOfTypeBodies, .findingWrappersAndSendableBuilders, .settlingReadsOfRoot]

	private static let countedSteps = steps + [.writingLoopsOfRoot, .findingCapturesOfRoot]

	/// What generating the types `fixture` gives for each of `sizes` costs, in the module `moduleName`, which a library type with
	/// open places needs.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	static func counts(ofSizes sizes: [Int], isRefused: Bool = false, moduleName: String? = nil, filesToDelete: inout [URL], sourceLocation: SourceLocation = #_sourceLocation, in fixture: (Int) -> [String]) async throws -> BySize {
		var result = BySize()
		for size in sizes {
			let workTotals = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete.append(contentsOf: files) }
			let content = fixture(size)
			let error = await GenerationWork.$observer.withValue(workTotals.observer) {
				do {
					// The walk of every route, which tests compare the fold of the routes with, grows with the routes of a fixture’s
					// cycles, and a run no test observes doesn’t make it.
					_ = try await FulfillmentFoldChecks.$comparesFoldWithWalk.withValue(false) {
						try await executeSafeDIToolTest(
							swiftFileContent: content,
							buildSwiftOutputDirectory: true,
							filesToDelete: &files,
							// Only the counted work is checked.
							skipCompileVerification: true,
							moduleMembershipArguments: moduleName.map { ["--module-name", $0] } ?? [],
						)
					}
					return (any Error)?.none
				} catch {
					return error
				}
			}
			if isRefused {
				#expect(error != nil, sourceLocation: sourceLocation)
			} else if let error {
				throw error
			}
			for work in workTotals.recorded where countedSteps.contains(work.step) {
				result.countsBySize[size, default: Counts()].countByStep[work.step, default: 0] += work.elementCount
			}
		}
		return result
	}

	/// Expects each step to add the same for each unit of size, from the first size to the second and from the second to the
	/// third, and each of `stepsTaken` to do work at every size: a step that counts nothing says nothing about how it grows.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	static func expectLinear(inSizes sizes: (Int, Int, Int), moduleName: String? = nil, taking stepsTaken: [GenerationWork.Step] = [.bindingTypeBodies], filesToDelete: inout [URL], sourceLocation: SourceLocation = #_sourceLocation, of fixture: (Int) -> [String]) async throws {
		let work = try await counts(ofSizes: [sizes.0, sizes.1, sizes.2], moduleName: moduleName, filesToDelete: &filesToDelete, sourceLocation: sourceLocation, in: fixture)
		for size in [sizes.0, sizes.1, sizes.2] {
			#expect(stepsTaken.filter { work[size][$0] == 0 } == [], "size \(size)", sourceLocation: sourceLocation)
		}
		for step in countedSteps {
			let counts = [sizes.0, sizes.1, sizes.2].map { work[$0][step] }
			#expect((counts[2] - counts[1]) * (sizes.1 - sizes.0) == (counts[1] - counts[0]) * (sizes.2 - sizes.1), "\(step): \(counts)", sourceLocation: sourceLocation)
		}
	}
}
