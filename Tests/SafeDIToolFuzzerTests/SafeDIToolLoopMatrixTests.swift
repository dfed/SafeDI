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

struct SafeDIToolLoopMatrixTests {
	// MARK: The list

	@Test
	func graphs_readEveryListedLineAsTheGraphItSpells_whenListIsRead() {
		#expect(GraphFuzzerLoopMatrix.graphs.map(\.line) == GraphFuzzerLoopMatrix.listedLines)
	}

	@Test
	func graphs_listEachGraphOnce() {
		#expect(Set(GraphFuzzerLoopMatrix.graphs).count == GraphFuzzerLoopMatrix.graphs.count)
	}

	@Test
	func graphs_holdNoGraphWhosePropertiesContradictEachOther() {
		#expect(GraphFuzzerLoopMatrix.graphs.filter { $0.source == nil }.map(\.line) == [])
	}

	/// The number of pairs of values of two properties that some listed graph combines: every pair that can stand
	/// together, as a search over the graphs `GraphFuzzerLoopMatrixGraph.source` builds found them. A pair leaves only
	/// when a listed graph does, so a smaller count means the list lost one.
	@Test
	func graphs_combineEveryPairOfValuesThatCanStandTogether() {
		struct Pair: Hashable {
			let firstAxis: Int
			let firstValue: String
			let secondAxis: Int
			let secondValue: String
		}
		var pairs = Set<Pair>()
		for graph in GraphFuzzerLoopMatrix.graphs {
			let values = GraphFuzzerLoopMatrixGraph.axes.map { $0.value(graph) }
			for first in values.indices {
				for second in values.indices.dropFirst(first + 1) {
					pairs.insert(Pair(firstAxis: first, firstValue: values[first], secondAxis: second, secondValue: values[second]))
				}
			}
		}
		#expect(pairs.count >= 11_310)
	}

	// MARK: A line

	@Test
	func axes_nameEveryPropertyOfAGraph() {
		#expect(GraphFuzzerLoopMatrixGraph.axes.map(\.name) == Mirror(reflecting: GraphFuzzerLoopMatrixGraph()).children.compactMap(\.label))
	}

	@Test
	func axes_listTheDefaultOfEachPropertyFirst() {
		#expect(GraphFuzzerLoopMatrixGraph.axes.map { $0.value(GraphFuzzerLoopMatrixGraph()) } != [])
		#expect(GraphFuzzerLoopMatrixGraph.axes.filter { $0.value(GraphFuzzerLoopMatrixGraph()) != $0.values.first }.map(\.name) == ["close"])
	}

	@Test(arguments: [
		"shape",
		"shape=",
		"shape=five",
		"size=two",
		"shape=two shape=two",
		"shape=two=one",
	])
	func init_readsNoGraph_whenLineHasAWordThatSpellsNoValueOfAProperty(line: String) {
		#expect(GraphFuzzerLoopMatrixGraph(line: line) == nil)
	}

	// MARK: A graph's source

	@Test(arguments: [
		// `C` is a type only of a ring of three.
		"shape=two reader=c",
		// `A` can't receive the label it declares.
		"shape=two declared=a",
		// Nothing but an instantiator forwards a value.
		"shape=two form=forwarded declared=a reader=b",
		// The form of a second declaration that isn't there says nothing.
		"shape=two laterForm=lazy",
		// The declaration has the form the read asks for already.
		"shape=two read=value",
		// The macro rejects a second rename of a label the type already renames.
		"shape=two rename=a read=renamed",
		// An `Instantiator` builds only an `@Instantiable` type.
		"shape=two form=notInstantiable read=onlyIfAvailableInstantiator",
	])
	func source_isNil_whenPropertiesContradictEachOther(line: String) throws {
		#expect(try #require(GraphFuzzerLoopMatrixGraph(line: line)).source == nil)
	}

	@Test
	func fixture_writesTheLoopAndItsLabel_whenGraphHasOneModule() throws {
		#expect(try source(ofLine: "shape=two form=anyProtocol reader=b read=onlyIfAvailable supplied=a output=mock").fixture(seed: 7).swiftFileContent == [])
	}

	@Test
	func fixture_writesTheLoopIntoTheFirstModule_whenOutputIsALibrary() throws {
		#expect(try source(ofLine: "shape=one enter=lazy form=lazy read=onlyIfAvailable output=librarySeam").fixture(seed: 7).swiftFileContent == [])
	}

	// MARK: Probes

	@Test
	func probes_callEachEntryWithWhatItRequiresAndAgainWithAValueForEveryParameter() throws {
		let source = try source(ofLine: "shape=two reader=b supplied=a output=mock")
		#expect(source.probes(generatedFiles: ["S7_Root+SafeDIMock.swift": """
		extension S7_Root {
			public static func mock(
				engine: S7_Engine,
				engineBuilder: @escaping @MainActor () -> S7_Engine,
				leaf: S7_Leaf? = nil,
				safeDIOverrides: SafeDIOverrides = .init()
			) -> S7_Root {
				fatalError()
			}
		}
		extension S7_A {
			public static func mock(
				__safeDI_leaf: S7_Leaf
			) -> S7_A {
				fatalError()
			}
		}
		"""], seed: 7).map(\.expression) == [])
	}

	@Test
	func probes_callNoEntryThatRequiresAValueNoSampleStandsFor() throws {
		let source = try source(ofLine: "shape=two reader=b")
		#expect(source.probes(generatedFiles: ["S7_Root+SafeDI.swift": """
		extension S7_Root {
			public init(
				unknown: Unknown
			) {
				fatalError()
			}
		}
		"""], seed: 7).map(\.expression) == [])
	}

	@Test
	func forwardedPropertiesSamples_holdOneForTheTypeThatForwardsTheLabel_whenLabelIsForwarded() throws {
		let source = try source(ofLine: "shape=two enter=instantiator form=forwarded declared=a reader=b")
		#expect(source.forwardedPropertiesSamples(seed: 7).map { [$0.type, $0.expression] } == [])
	}

	// MARK: Values

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares the values of compiled generated code."))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func probes_findAMockThatIgnoresAValueItIsHanded() async throws {
		let source = try source(ofLine: "form=notInstantiable output=mock")
		let fixture = source.fixture(seed: 7)
		func generatedFiles(passingLeaf leaf: String) -> [String: String] {
			["S7_Root+SafeDIMock.swift": """
			extension S7_Root {
				public static func mock(leaf: S7_Leaf) -> S7_Root {
					S7_Root(leaf: leaf, a: S7_A(b: S7_B(), leaf: \(leaf)))
				}
			}
			"""]
		}
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let right = generatedFiles(passingLeaf: "leaf")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixture: fixture, generatedFiles: generatedFiles(passingLeaf: "S7_Leaf()")),
			knownRight: DifferentialValuePath(fixture: fixture, generatedFiles: right),
			probes: source.probes(generatedFiles: right, seed: 7),
			filesToDelete: &filesToDelete,
		)
		#expect(try #require(comparison).differences == [])
	}

	// MARK: Helpers

	private func source(ofLine line: String) throws -> GraphFuzzerLoopMatrixSource {
		let graph = try #require(GraphFuzzerLoopMatrixGraph(line: line))
		return try #require(graph.source)
	}
}
