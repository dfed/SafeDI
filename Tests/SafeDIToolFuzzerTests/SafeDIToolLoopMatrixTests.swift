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
	func graphs_listEachGraphOnce_whenListIsRead() {
		#expect(Set(GraphFuzzerLoopMatrix.graphs).count == GraphFuzzerLoopMatrix.graphs.count)
	}

	@Test
	func graphs_holdNoGraphWhosePropertiesContradictEachOther_whenListIsRead() {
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
	func axes_listTheDefaultOfEachPropertyButCloseFirst() {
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
		let fixture = try source(ofLine: "shape=two form=anyProtocol reader=b read=onlyIfAvailable supplied=a output=mock").fixture(seed: 7)
		#expect(fixture.swiftFileContent.joined(separator: "\n// Next file\n") == """
		// file: S7_LeafProtocol.swift

		public protocol S7_LeafProtocol: AnyObject {}

		public final class S7_Engine {
			public init(place: String = "", handed: [Any] = []) {
				self.place = place
				self.handed = handed
			}

			/// Where in the graph the builder that made this was called, and with what.
			public let place: String
			public let handed: [Any]

			let differentialValueCreationStamp = S7_CreationCounter.next()
		}

		public enum S7_CreationCounter {
			nonisolated(unsafe) private static var lastStamp = 0

			public static func next() -> Int {
				lastStamp += 1
				return lastStamp
			}
		}

		// Next file
		@Instantiable(fulfillingAdditionalTypes: [S7_LeafProtocol.self])
		public final class S7_Leaf: S7_LeafProtocol, Instantiable {
			public init() {
			}

			let differentialValueCreationStamp = S7_CreationCounter.next()
		}

		// Next file
		@Instantiable(generateMock: true)
		public final class S7_Root: Instantiable {
			public init(leaf: any S7_LeafProtocol, a: S7_A) {
				self.leaf = leaf
				self.a = a
			}

			@Instantiated public let leaf: any S7_LeafProtocol
			@Instantiated public let a: S7_A

			let differentialValueCreationStamp = S7_CreationCounter.next()
		}

		// Next file
		@Instantiable
		public final class S7_A: Instantiable {
			public init(b: S7_B, engine: S7_Engine) {
				self.b = b
				self.engine = engine
			}

			@Instantiated public let b: S7_B
			@Instantiated public let engine: S7_Engine

			let differentialValueCreationStamp = S7_CreationCounter.next()
		}

		// Next file
		@Instantiable
		public final class S7_B: Instantiable {
			public init(aBuilder: Instantiator<S7_A>, leaf: (any S7_LeafProtocol)?) {
				self.aBuilder = aBuilder
				self.leaf = leaf
			}

			@Instantiated public let aBuilder: Instantiator<S7_A>
			@Received(onlyIfAvailable: true) public let leaf: (any S7_LeafProtocol)?

			let differentialValueCreationStamp = S7_CreationCounter.next()
		}

		""")
	}

	@Test
	func fixture_writesTheLoopIntoTheFirstModule_whenOutputIsALibrary() throws {
		let fixture = try source(ofLine: "shape=one enter=lazy form=lazy read=onlyIfAvailable output=librarySeam").fixture(seed: 7)
		#expect(fixture.swiftFileContent.joined(separator: "\n// Next file\n") == """
		// module: FuzzFeature
		// file: S7_CreationCounter.swift

		public enum S7_CreationCounter {
			nonisolated(unsafe) private static var lastStamp = 0

			public static func next() -> Int {
				lastStamp += 1
				return lastStamp
			}
		}

		// Next file
		// module: FuzzFeature

		@Instantiable
		public final class S7_Leaf: Instantiable {
			public init() {
			}

			let differentialValueCreationStamp = S7_CreationCounter.next()
		}

		// Next file
		// module: FuzzFeature

		@Instantiable(generateDependencyTree: true)
		public final class S7_A: Instantiable {
			public init(aBuilder: Instantiator<S7_A>, leaf: LazilyInstantiated<S7_Leaf>?) {
				self.aBuilder = aBuilder
				self.leaf = leaf
			}

			@Instantiated public let aBuilder: Instantiator<S7_A>
			@Received(onlyIfAvailable: true) public let leaf: LazilyInstantiated<S7_Leaf>?

			let differentialValueCreationStamp = S7_CreationCounter.next()
		}


		#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)

		// Next file
		// module: FuzzApp
		import FuzzFeature

		@Instantiable(isRoot: true)
		public final class S7_Root: Instantiable {
			public init(leaf: LazilyInstantiated<S7_Leaf>, a: LazilyInstantiated<S7_A>) {
				self.leaf = leaf
				self.a = a
			}

			@Instantiated public let leaf: LazilyInstantiated<S7_Leaf>
			@Instantiated public let a: LazilyInstantiated<S7_A>

			let differentialValueCreationStamp = S7_CreationCounter.next()
		}

		""")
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
		"""], seed: 7).map(\.expression) == [
			"S7_Root.mock(engine: differentialValueSample(S7_Engine(), named: \"engine\"), engineBuilder: { differentialValueSample(S7_Engine(), named: \"engineBuilder\") })",
			"S7_Root.mock(engine: differentialValueSample(S7_Engine(), named: \"engine\"), engineBuilder: { differentialValueSample(S7_Engine(), named: \"engineBuilder\") }, leaf: differentialValueSample(S7_Leaf(), named: \"leaf\"))",
		])
	}

	@Test
	func probes_passAStandInOfTheTestsOwn_whenTheTypeThatFulfillsTheProtocolTakesItselfByValue() throws {
		let source = try GraphFuzzerLoopMatrix.source(forSeed: 626)
		#expect(source.probes(generatedFiles: ["S626_Root+SafeDIMock.swift": """
		extension S626_Root {
			public static func mock(
				leaf: any S626_LeafProtocol
			) -> S626_Root {
				fatalError()
			}
		}
		"""], seed: 626).map(\.expression) == [
			"S626_Root.mock(leaf: differentialValueSample({ final class StandIn: S626_LeafProtocol {}; return StandIn() }(), named: \"leaf\"))",
		])
	}

	@Test
	func probes_callAPublicMockWithABuilderThatTellsItsPlaceForEachPlace() throws {
		let source = try source(ofLine: "shape=two supplied=a output=publicMock")
		#expect(source.probes(generatedFiles: ["S7_Root+SafeDIMock.swift": """
		extension S7_Root {
			nonisolated public enum SafeDIMockScope_S7_Engine {
				nonisolated public struct aBuilder_Values {}

				nonisolated public enum S7_A_Scope {
					nonisolated public struct engine_Values {}

					nonisolated public struct __safeDI_Builder<__safeDI_Built> {
						public let engine: (engine_Values) -> __safeDI_Built
					}
				}

				nonisolated public struct __safeDI_Builder<__safeDI_Built> {
					public let aBuilder: (aBuilder_Values) -> SafeDIMockScope_S7_Engine.S7_A_Scope.__safeDI_Builder<__safeDI_Built>
				}
			}

			public static func __safeDI_mock(
				s7_EngineBuilder __safeDI_s7_EngineBuilder: S7_Root.SafeDIMockScope_S7_Engine.__safeDI_Builder<S7_Engine>,
				safeDIOverrides: SafeDIOverrides = .init()
			) -> S7_Root {
				fatalError()
			}
		}
		"""], seed: 7) == [
			DifferentialValueProbe(
				name: "S7_Root.__safeDI_mock(s7_EngineBuilder: each place)",
				expression: "{ @Sendable func builder1(_ place: String) -> S7_Root.SafeDIMockScope_S7_Engine.S7_A_Scope.__safeDI_Builder<S7_Engine> { .init(engine: { differentialValue(S7_Engine(place: place + \" > engine\", handed: [$0]), handed: [$0], areShown: true) }) }; @Sendable func builder0(_ place: String) -> S7_Root.SafeDIMockScope_S7_Engine.__safeDI_Builder<S7_Engine> { .init(aBuilder: { _ in builder1(place + \" > aBuilder\") }) }; return S7_Root.__safeDI_mock(s7_EngineBuilder: builder0(\"s7_EngineBuilder\")) }()",
			),
		])
	}

	@Test
	func probes_writeValuesNamedAfterTheParameter_whenEntryRequiresStandardLibraryValuesAndTuples() throws {
		let source = try source(ofLine: "shape=two reader=b")
		#expect(source.probes(generatedFiles: ["S7_Root+SafeDI.swift": """
		extension S7_Root {
			public init(
				name: String,
				count: Int,
				leaves: [S7_Leaf],
				pair: (first: S7_Leaf, String)
			) {
				fatalError()
			}
		}
		"""], seed: 7).map(\.expression) == [
			"S7_Root(name: \"name\", count: differentialValueNumber(named: \"count\"), leaves: [differentialValueSample(S7_Leaf(), named: \"leaves\")], pair: (first: differentialValueSample(S7_Leaf(), named: \"pair\"), \"pair\"))",
		])
	}

	@Test
	func probes_callASeamsInitializerWithBuildersThatTellTheirPlace_whenItTakesCarriers() throws {
		let source = try source(ofLine: "shape=two reader=b")
		#expect(source.probes(generatedFiles: ["S7_Root+SafeDI.swift": """
		extension S7_Root {
			public final class __safeDI_InnerCarrier<__safeDI_Built> {
				public let leaf: () -> __safeDI_Built
			}

			public final class __safeDI_LeafCarrier<__safeDI_Built> {
				public let inner: __safeDI_InnerCarrier<__safeDI_Built>
				public let leafBuilder: () -> Instantiator<S7_Leaf>.Builder
			}

			internal init(
				__safeDI_leaf: __safeDI_LeafCarrier<S7_Leaf>
			) {
				fatalError()
			}
		}
		"""], seed: 7) == [
			DifferentialValueProbe(
				name: "S7_Root(__safeDI_leaf: each place)",
				expression: "{ @Sendable func builder1(_ place: String) -> S7_Root.__safeDI_InnerCarrier<S7_Leaf> { .init(leaf: { differentialValue(differentialValueSample(S7_Leaf(), named: place + \" > leaf\"), handed: []) }) }; @Sendable func builder0(_ place: String) -> S7_Root.__safeDI_LeafCarrier<S7_Leaf> { .init(inner: builder1(place + \" > inner\"), leafBuilder: { { differentialValue(differentialValueSample(S7_Leaf(), named: place + \" > leafBuilder\"), handed: [$0]) } }) }; return S7_Root(__safeDI_leaf: builder0(\"__safeDI_leaf\")) }()",
			),
		])
	}

	@Test
	func probes_buildAnotherLibrarysBuilderTypeAtEachPlace_whenACarrierHoldsOne() throws {
		let source = try source(ofLine: "shape=two reader=b")
		#expect(source.probes(generatedFiles: ["S7_Root+SafeDI.swift": """
		extension S7_A {
			public final class __safeDI_PartCarrier<__safeDI_Built> {
				public let part: () -> __safeDI_Built
			}
		}
		extension S7_Root {
			public enum Scope {
				public struct __safeDI_Builder<__safeDI_Built> {
					public let leaf: () -> __safeDI_Built
				}
			}

			public final class __safeDI_LeafCarrier<__safeDI_Built> {
				public let mid: S7_A.__safeDI_PartCarrier<Scope.__safeDI_Builder<__safeDI_Built>>
			}

			internal init(
				__safeDI_leaf: __safeDI_LeafCarrier<S7_Leaf>
			) {
				fatalError()
			}
		}
		"""], seed: 7) == [
			DifferentialValueProbe(
				name: "S7_Root(__safeDI_leaf: each place)",
				expression: "{ @Sendable func builder2(_ place: String) -> S7_Root.Scope.__safeDI_Builder<S7_Leaf> { .init(leaf: { differentialValue(differentialValueSample(S7_Leaf(), named: place + \" > leaf\"), handed: []) }) }; @Sendable func builder1(_ place: String) -> S7_A.__safeDI_PartCarrier<S7_Root.Scope.__safeDI_Builder<S7_Leaf>> { .init(part: { builder2(place + \" > part\") }) }; @Sendable func builder0(_ place: String) -> S7_Root.__safeDI_LeafCarrier<S7_Leaf> { .init(mid: builder1(place + \" > mid\")) }; return S7_Root(__safeDI_leaf: builder0(\"__safeDI_leaf\")) }()",
			),
		])
	}

	/// Another module's code names a library's type by the alias that the library's module declares.
	@Test
	func probes_buildAnotherLibrarysBuilderTypeAtEachPlace_whenACarrierNamesItByItsTypesAlias() throws {
		let source = try source(ofLine: "shape=two reader=b")
		#expect(source.probes(generatedFiles: ["S7_Root+SafeDI.swift": """
		extension S7_A {
			public final class __safeDI_PartCarrier<__safeDI_Built> {
				public let part: () -> __safeDI_Built
			}
		}
		public typealias __safeDI_Library_S7_0A = S7_A

		extension S7_Root {
			public enum Scope {
				public struct __safeDI_Builder<__safeDI_Built> {
					public let leaf: () -> __safeDI_Built
				}
			}

			public final class __safeDI_LeafCarrier<__safeDI_Built> {
				public let mid: __safeDI_Library_S7_0A.__safeDI_PartCarrier<Scope.__safeDI_Builder<__safeDI_Built>>
			}

			internal init(
				__safeDI_leaf: __safeDI_LeafCarrier<S7_Leaf>
			) {
				fatalError()
			}
		}
		"""], seed: 7) == [
			DifferentialValueProbe(
				name: "S7_Root(__safeDI_leaf: each place)",
				expression: "{ @Sendable func builder2(_ place: String) -> S7_Root.Scope.__safeDI_Builder<S7_Leaf> { .init(leaf: { differentialValue(differentialValueSample(S7_Leaf(), named: place + \" > leaf\"), handed: []) }) }; @Sendable func builder1(_ place: String) -> __safeDI_Library_S7_0A.__safeDI_PartCarrier<S7_Root.Scope.__safeDI_Builder<S7_Leaf>> { .init(part: { builder2(place + \" > part\") }) }; @Sendable func builder0(_ place: String) -> S7_Root.__safeDI_LeafCarrier<S7_Leaf> { .init(mid: builder1(place + \" > mid\")) }; return S7_Root(__safeDI_leaf: builder0(\"__safeDI_leaf\")) }()",
			),
		])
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
		#expect(source.forwardedPropertiesSamples(seed: 7).map { [$0.type, $0.expression] } == [
			["S7_A.ForwardedProperties", "differentialValueSample(S7_Leaf(), named: \"leaf\")"],
		])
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
		let differences = try #require(comparison).differences
		#expect(differences == [
			DifferentialValueDifference(
				probe: "S7_Root.mock(leaf: differentialValueSample(S7_Leaf(), named: \"leaf\"))",
				path: ["<1> S7_Root", "a", "leaf"],
				feature: "leaf: <5> S7_Leaf",
				knownRight: "leaf: <2> S7_Leaf (seen, first at <1> S7_Root > leaf)",
			),
		])
	}

	// MARK: Helpers

	private func source(ofLine line: String) throws -> GraphFuzzerLoopMatrixSource {
		let graph = try #require(GraphFuzzerLoopMatrixGraph(line: line))
		return try #require(graph.source)
	}
}
