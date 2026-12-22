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

struct SafeDIToolCrossModuleMatrixTests {
	// MARK: The lists

	@Test(arguments: GraphFuzzerCrossModuleMatrixFamily.allCases)
	func graphs_readEveryListedLineAsTheGraphItSpells_whenListIsRead(family: GraphFuzzerCrossModuleMatrixFamily) {
		#expect(GraphFuzzerCrossModuleMatrix.graphs(of: family).map(\.line) == GraphFuzzerCrossModuleMatrix.listedLines(of: family))
	}

	@Test(arguments: GraphFuzzerCrossModuleMatrixFamily.allCases)
	func graphs_listEachGraphOnce(family: GraphFuzzerCrossModuleMatrixFamily) {
		let graphs = GraphFuzzerCrossModuleMatrix.graphs(of: family)
		#expect(Set(graphs).count == graphs.count)
	}

	@Test(arguments: GraphFuzzerCrossModuleMatrixFamily.allCases)
	func graphs_holdNoGraphWhosePropertiesContradictEachOther(family: GraphFuzzerCrossModuleMatrixFamily) {
		let contradicting = GraphFuzzerCrossModuleMatrix.graphs(of: family).enumerated().filter { $0.element.source == nil }.map(\.offset)
		#expect(contradicting.isEmpty)
	}

	@Test(arguments: GraphFuzzerCrossModuleMatrixFamily.allCases)
	func pullRequestGraphs_holdEveryPairOfValuesTheFamilysGraphsHold(family: GraphFuzzerCrossModuleMatrixFamily) {
		let graphs = GraphFuzzerCrossModuleMatrix.graphs(of: family)
		let count = GraphFuzzerCrossModuleMatrix.pullRequestGraphCount(of: family)
		let judged = graphs.prefix(count).reduce(into: Set<String>()) { $0.formUnion(GraphFuzzerCrossModuleMatrix.valuePairs(of: $1)) }
		let held = graphs.reduce(into: Set<String>()) { $0.formUnion(GraphFuzzerCrossModuleMatrix.valuePairs(of: $1)) }
		#expect(count < graphs.count)
		#expect(held.subtracting(judged).sorted() == [])
	}

	@Test(arguments: [
		"output=everything",
		"middle",
		"output=seam output=mock",
		"shape=two",
	])
	func init_readsNoGraph_whenLineHasAWordThatSpellsNoValueOfAProperty(line: String) {
		#expect(GraphFuzzerCrossModuleMatrixGraph(family: .filled, line: line) == nil)
	}

	@Test(arguments: [
		"carried=none top=x",
		"middle=none holder=M",
		"absentForm=E",
	])
	func source_isNil_whenFilledPropertiesContradictEachOther(line: String) throws {
		#expect(try #require(GraphFuzzerCrossModuleMatrixGraph(family: .filled, line: line)).source == nil)
	}

	@Test(arguments: [
		"q=none readP=other",
		"readP=none manP=same",
		"pForm=E",
	])
	func source_isNil_whenFillsPropertiesContradictEachOther(line: String) throws {
		#expect(try #require(GraphFuzzerCrossModuleMatrixGraph(family: .fills, line: line)).source == nil)
	}

	// MARK: Fixture

	@Test
	func crossModuleFixture_writesTheLibraryAndTheAppInAFileEach_whenAppFillsASeamsPlace() throws {
		let graph = try #require(GraphFuzzerCrossModuleMatrixGraph(family: .filled, line: "output=seam hole=SE back=E"))
		let fixture = try #require(graph.source).crossModuleFixture(seed: 37)
		#expect(fixture.swiftFileContent == [
			"""
			// module: FuzzFeature
			// file: Library.swift

			public protocol S37_V: Sendable {}

			public enum S37_CreationCounter {
				nonisolated(unsafe) private static var lastStamp = 0

				public static func next() -> Int {
					lastStamp += 1
					return lastStamp
				}
			}

			@Instantiable(generateDependencyTree: true)
			public final class S37_S: Instantiable, @unchecked Sendable {
				public init(hole: SendableErasedInstantiator<(), any S37_V>) {
					self.hole = hole
				}

				@Instantiated(fulfilledByType: "S37_Fill") public let hole: SendableErasedInstantiator<(), any S37_V>

				let differentialValueCreationStamp = S37_CreationCounter.next()
			}

			public final class S37_AnyS: Sendable {
				public init(_ value: S37_S) {
					self.value = value
				}

				public let value: S37_S

				let differentialValueCreationStamp = S37_CreationCounter.next()
			}


			#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)

			""",
			"""
			// module: FuzzApp
			// file: App.swift
			import FuzzFeature

			@Instantiable(generateDependencyTree: true)
			public final class S37_Top: Instantiable, @unchecked Sendable {
				public init(s: S37_S) {
					self.s = s
				}

				@Instantiated public let s: S37_S

				let differentialValueCreationStamp = S37_CreationCounter.next()
			}

			@Instantiable
			public final class S37_Fill: S37_V, Instantiable, @unchecked Sendable {
				public init(sBuilder: ErasedInstantiator<(), S37_AnyS>) {
					self.sBuilder = sBuilder
				}

				@Instantiated(fulfilledByType: "S37_S", erasedToConcreteExistential: true) public let sBuilder: ErasedInstantiator<(), S37_AnyS>

				let differentialValueCreationStamp = S37_CreationCounter.next()
			}


			#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)

			""",
		])
	}
}
