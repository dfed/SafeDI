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
import SwiftParser
import SwiftSyntax
import Testing
@testable import SafeDIToolTestSupport

struct SafeDIToolCrossModuleMatrixTests {
	// MARK: The lists

	@Test(arguments: GraphFuzzerCrossModuleMatrixFamily.allCases)
	func graphs_readEveryListedLineAsTheGraphItSpells_whenListIsRead(family: GraphFuzzerCrossModuleMatrixFamily) {
		#expect(GraphFuzzerCrossModuleMatrix.graphs(of: family).map(\.line) == GraphFuzzerCrossModuleMatrix.listedLines(of: family))
	}

	@Test(arguments: GraphFuzzerCrossModuleMatrixFamily.allCases)
	func graphs_listEachGraphOnce_whenListIsRead(family: GraphFuzzerCrossModuleMatrixFamily) {
		let graphs = GraphFuzzerCrossModuleMatrix.graphs(of: family)
		#expect(Set(graphs).count == graphs.count)
	}

	@Test(arguments: GraphFuzzerCrossModuleMatrixFamily.allCases)
	func graphs_holdNoGraphWhosePropertiesContradictEachOther_whenListIsRead(family: GraphFuzzerCrossModuleMatrixFamily) {
		let contradicting = GraphFuzzerCrossModuleMatrix.graphs(of: family).enumerated().filter { $0.element.source == nil }.map(\.offset)
		#expect(contradicting.isEmpty)
	}

	@Test(arguments: GraphFuzzerCrossModuleMatrixFamily.allCases)
	func pullRequestGraphs_holdEveryPairOfValues_whenFamilysGraphsHoldThem(family: GraphFuzzerCrossModuleMatrixFamily) {
		let graphs = GraphFuzzerCrossModuleMatrix.graphs(of: family)
		let count = GraphFuzzerCrossModuleMatrix.pullRequestGraphCount(of: family)
		let judged = graphs.prefix(count).filter { $0.source.map { Self.propertiesTheMacroRejects(of: $0).isEmpty } ?? false }.reduce(into: Set<String>()) { $0.formUnion(GraphFuzzerCrossModuleMatrix.valuePairs(of: $1)) }
		let held = graphs.reduce(into: Set<String>()) { $0.formUnion(GraphFuzzerCrossModuleMatrix.valuePairs(of: $1)) }
		#expect(count < graphs.count)
		#expect(held.subtracting(judged).sorted() == [])
	}

	@Test(arguments: GraphFuzzerCrossModuleMatrixFamily.allCases)
	func graphs_declareNoPropertyTheMacroRejects_whenListIsRead(family: GraphFuzzerCrossModuleMatrixFamily) {
		let rejected = GraphFuzzerCrossModuleMatrix.graphs(of: family).enumerated().filter { _, graph in
			!(graph.source.map(Self.propertiesTheMacroRejects(of:)) ?? []).isEmpty
		}
		#expect(rejected.map(\.offset) == [])
	}

	@Test(arguments: GraphFuzzerCrossModuleListedSet.allCases)
	func listedApps_declareNoPropertyTheMacroRejects_whenListIsRead(listedSet: GraphFuzzerCrossModuleListedSet) throws {
		let rejected = try (0..<UInt64(listedSet.graphCount)).filter { seed in
			try !Self.propertiesTheMacroRejects(of: listedSet.source(forSeed: seed).source).isEmpty
		}
		#expect(rejected == [])
	}

	/// A class without a stamp hides from the comparator that a lazy value of it was built early. In the former tests' apps
	/// a class without the attribute has a stamp too, which `fixtureText_givesEachTypeOneMark_whenAppSetsOverrides` counts.
	@Test(arguments: GraphFuzzerCrossModuleListedSet.allCases.filter { $0 != .formerTests })
	func fixtureText_givesEachInstantiableClassOneStamp_whenListIsRead(listedSet: GraphFuzzerCrossModuleListedSet) throws {
		var classesByText = [String: [FixtureClass]]()
		var classesWithoutOneStamp = [String]()
		for seed in 0..<UInt64(listedSet.graphCount) {
			let app = try listedSet.source(forSeed: seed)
			let classes = app.modules.flatMap(\.declarations).flatMap { declaration in
				let text = app.fixtureText(of: declaration)
				if let classes = classesByText[text] {
					return classes
				} else {
					let classes: [FixtureClass]
					switch declaration {
					case let .instantiable(type, conformances, _, _):
						// One function writes these, each one class, so counting the stamps in the text is enough.
						classes = [FixtureClass(
							name: type.name,
							inheritedNames: conformances.components(separatedBy: ", "),
							stampCount: text.components(separatedBy: GraphFuzzerLoopMatrixSource.creationStamp).count - 1,
						)]
					case .instantiableText, .text:
						let visitor = FixtureClassVisitor(viewMode: .sourceAccurate)
						if text.contains("@Instantiable") {
							visitor.walk(Parser.parse(source: text))
						}
						classes = visitor.classes
					}
					classesByText[text] = classes
					return classes
				}
			}
			let stampCountByName = Dictionary(classes.map { ($0.name, $0.stampCount) }, uniquingKeysWith: max)
			classesWithoutOneStamp += classes
				.filter { $0.stampCount + $0.inheritedNames.reduce(0) { $0 + stampCountByName[$1, default: 0] } != 1 }
				.map { "\(seed) \($0.name)" }
		}
		#expect(classesWithoutOneStamp == [])
	}

	@Test(arguments: [
		(attribute: "@Instantiated(onlyIfAvailable: true)", type: "ErasedInstantiator<(), any Gone>?"),
		(attribute: "@Instantiated(onlyIfAvailable: true)", type: "LazilyInstantiated<Leaf>?"),
		(attribute: "@Instantiated", type: "ErasedInstantiator<(), any Gone>"),
		(attribute: "@Instantiated(fulfilledByType: \"Leaf\")", type: "Instantiator<Leaf>"),
		(attribute: "@Instantiated(fulfilledByType: \"Leaf\", erasedToConcreteExistential: true)", type: "any LeafP"),
		(attribute: "@Instantiated(fulfilledByType: \"Leaf\", erasedToConcreteExistential: true)", type: "LazilyInstantiated<any LeafP>"),
		(attribute: "@Instantiated", type: "Leaf?"),
	])
	func propertiesTheMacroRejects_holdTheProperty_whenTheMacroHasAnErrorForItsType(attribute: String, type: String) {
		let property = GraphFuzzerLoopMatrixSource.Property(attribute: attribute, label: "leaf", type: type)
		#expect(Self.isRejectedByTheMacro(property))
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

	// MARK: The connect apps

	@Test
	func connectApps_readEveryListedLine_whenListIsRead() throws {
		#expect(GraphFuzzerCrossModuleListedSet.connect.graphCount == 3_225)
		for seed in 0..<UInt64(GraphFuzzerCrossModuleListedSet.connect.graphCount) {
			let app = try GraphFuzzerCrossModuleListedSet.connect.source(forSeed: seed)
			#expect((1...GraphFuzzerCrossModuleListedSet.chainModules.count).contains(app.modules.count))
		}
	}

	@Test(arguments: [(GraphFuzzerCrossModuleListedSet.above, 3_073), (.openApp, 567)])
	func listedApps_readEveryListedLine_whenListIsRead(listedSet: GraphFuzzerCrossModuleListedSet, count: Int) throws {
		#expect(listedSet.graphCount == count)
		#expect(listedSet.pullRequestGraphCount < count)
		for seed in 0..<UInt64(listedSet.graphCount) {
			let app = try listedSet.source(forSeed: seed)
			#expect((2...GraphFuzzerCrossModuleListedSet.maximumModuleCount).contains(app.modules.count))
		}
	}

	@Test(arguments: [(GraphFuzzerCrossModuleListedSet.types, 2_061), (.manual, 899), (.closures, 97), (.reentry, 676), (.received, 1_499), (.formMock, 591), (.landings, 1_281), (.formerTests, 975)])
	func listedOneModuleApps_readEveryListedLine_whenListIsRead(listedSet: GraphFuzzerCrossModuleListedSet, count: Int) throws {
		#expect(listedSet.graphCount == count)
		#expect(listedSet.pullRequestGraphCount <= count)
		for seed in 0..<UInt64(listedSet.graphCount) {
			let app = try listedSet.source(forSeed: seed)
			#expect((1...GraphFuzzerCrossModuleListedSet.maximumModuleCount).contains(app.modules.count))
		}
	}

	@Test
	func typesFixture_writesClassInTheMatrixKitsFormWholeWithItsStamp_whenAppHasOneModule() throws {
		let fixture = try GraphFuzzerCrossModuleListedSet.types.source(forSeed: 698).fixture(seed: 698)
		#expect(fixture.swiftFileContent == [
			"""
			// module: FuzzApp
			// file: App.swift

			public enum S698_CreationCounter {
				nonisolated(unsafe) private static var lastStamp = 0

				public static func next() -> Int {
					lastStamp += 1
					return lastStamp
				}
			}

			public final class S698_Mark: @unchecked Sendable {
			    public init() {}
			}

			public typealias S698_Handler = () -> S698_Mark
			public typealias S698_SendableHandler = @Sendable () -> S698_Mark

			@Instantiable
			public final class S698_A: Instantiable {
			    let differentialValueCreationStamp = S698_CreationCounter.next()

			    public init(b: LazilyInstantiated<S698_B>, leaf: @escaping S698_Handler) {
			        self.b = b
			        self.leaf = leaf
			        self.leafMade = leaf()
			    }

			    @Instantiated public let b: LazilyInstantiated<S698_B>
			    @Received public let leaf: S698_Handler
			    public let leafMade: S698_Mark
			}

			@Instantiable
			public final class S698_B: Instantiable {
			    let differentialValueCreationStamp = S698_CreationCounter.next()

			    public init() {
			    }
			}

			@Instantiable(generateMock: true)
			public final class S698_Root: Instantiable {
			    let differentialValueCreationStamp = S698_CreationCounter.next()

			    public init(midBuilder: Instantiator<S698_Mid>) {
			        self.midBuilder = midBuilder
			    }

			    @Instantiated public let midBuilder: Instantiator<S698_Mid>
			}

			@Instantiable
			public final class S698_Mid: Instantiable {
			    let differentialValueCreationStamp = S698_CreationCounter.next()

			    public init(a: S698_A, otherBuilder: Instantiator<S698_A>) {
			        self.a = a
			        self.otherBuilder = otherBuilder
			    }

			    @Instantiated public let a: S698_A
			    @Instantiated public let otherBuilder: Instantiator<S698_A>
			}

			""",
		])
	}

	@Test
	func typesSource_readsPropertiesOfClassInTheMatrixKitsFormFromItsText_whenAppIsRead() throws {
		let source = try GraphFuzzerCrossModuleListedSet.types.source(forSeed: 698).source
		#expect(source.types.map(\.name) == ["A", "B", "Root", "Mid"])
		#expect(source.types.first?.properties.map { "\($0.attribute) \($0.label): \($0.type)" } == ["@Instantiated b: LazilyInstantiated<B>", "@Received leaf: Handler"])
	}

	@Test
	func manualFixture_prefixesNestedTypeWhereItIsDeclaredAndNamed_whenItSharesItsNameWithATypeAlias() throws {
		let fixture = try GraphFuzzerCrossModuleListedSet.manual.source(forSeed: 299).fixture(seed: 299)
		#expect(fixture.swiftFileContent.last == """
		// module: FuzzApp, lists FuzzFeature
		// file: App.swift
		import FuzzFeature

		@Instantiable
		public final class S299_Grid: Instantiable {
		    let differentialValueCreationStamp = S299_CreationCounter.next()

		    public struct S299_Handler {
		        public init() {}
		    }

		    public init(onTap: S299_Handler, cBuilder: Instantiator<S299_C>, secondBuilder: Instantiator<S299_C>) {
		        self.onTap = onTap
		        self.cBuilder = cBuilder
		        self.secondBuilder = secondBuilder
		    }

		    @Forwarded public let onTap: S299_Handler
		    @Instantiated public let cBuilder: Instantiator<S299_C>
		    @Instantiated public let secondBuilder: Instantiator<S299_C>
		}

		@Instantiable
		public final class S299_C: Instantiable {
		    let differentialValueCreationStamp = S299_CreationCounter.next()

		    public init(dBuilder: Instantiator<S299_D>, gridreader: S299_GridReader) {
		        self.dBuilder = dBuilder
		        self.gridreader = gridreader
		    }

		    @Instantiated public let dBuilder: Instantiator<S299_D>
		    @Instantiated public let gridreader: S299_GridReader
		}

		@Instantiable
		public final class S299_D: Instantiable {
		    let differentialValueCreationStamp = S299_CreationCounter.next()

		    public init(c: S299_C) {
		        self.c = c
		    }

		    @Instantiated public let c: S299_C
		}

		@Instantiable
		public final class S299_GridReader: Instantiable {
		    let differentialValueCreationStamp = S299_CreationCounter.next()

		    public init(onTap: S299_Grid.S299_Handler) {
		        self.onTap = onTap
		    }

		    @Received public let onTap: S299_Grid.S299_Handler
		}

		@Instantiable(isRoot: true)
		public final class S299_Root: Instantiable {
		    let differentialValueCreationStamp = S299_CreationCounter.next()

		    public init(listBuilder: Instantiator<S299_List>, gridBuilder: Instantiator<S299_Grid>) {
		        self.listBuilder = listBuilder
		        self.gridBuilder = gridBuilder
		    }

		    @Instantiated public let listBuilder: Instantiator<S299_List>
		    @Instantiated public let gridBuilder: Instantiator<S299_Grid>
		}

		""")
	}

	@Test
	func manualSource_readsPropertyOfNestedTypeByItsClassesName_whenItSharesItsNameWithATypeAlias() throws {
		let grid = try #require(GraphFuzzerCrossModuleListedSet.manual.source(forSeed: 299).source.types.first { $0.name == "Grid" })
		#expect(grid.properties.map(\.type) == ["Grid.Handler", "Instantiator<C>", "Instantiator<C>"])
	}

	@Test(arguments: [(299, [[], []]), (362, [["DEBUG"]])] as [(UInt64, [[String]])])
	func activeCompilationConditions_nameDebugForModulesThatReadIt_whenManualAppIsWritten(seed: UInt64, conditions: [[String]]) throws {
		let fixture = try GraphFuzzerCrossModuleListedSet.manual.source(forSeed: seed).fixture(seed: seed)
		#expect(fixture.swiftFileContent.map { GraphFuzzerModule.activeCompilationConditions(declaredIn: [$0]) } == conditions)
	}

	@Test
	func manualSource_readsClassWrittenInNoListedForm_whenItIsIsolatedToTheMainActor() throws {
		let root = try #require(GraphFuzzerCrossModuleListedSet.manual.source(forSeed: 355).source.types.first { $0.name == "Root" })
		#expect(root.properties.map { [$0.attribute, $0.label, $0.type] } == [["@Instantiated", "mid", "Mid"]])
	}

	@Test
	func manualSource_readsPropertyOnce_whenEachBranchOfAConditionDeclaresIt() throws {
		let source = try GraphFuzzerCrossModuleListedSet.manual.source(forSeed: 637).source
		#expect(source.types.first { $0.name == "Reader" }?.properties.map(\.label) == ["anyABuilder"])
	}

	@Test
	func manualProbes_passASuperclass_whenAMockRequiresOne() throws {
		let source = try GraphFuzzerCrossModuleListedSet.manual.source(forSeed: 179).source
		#expect(source.probes(generatedFiles: ["Root.swift": """
		extension S179_Root {
			public static func mock(leaf: S179_LeafBase) -> S179_Root {}
		}
		"""], seed: 179).map(\.expression) == ["S179_Root.mock(leaf: differentialValueSample(S179_LeafBase(), named: \"leaf\"))"])
	}

	@Test
	func formerTestsProbes_passAValueToEachPlaceOverridesOffer_whenMockTakesOverrides() throws {
		let source = try GraphFuzzerCrossModuleListedSet.formerTests.source(forSeed: 444).source
		#expect(source.probes(generatedFiles: ["Root.swift": """
		extension S444_Root {
			struct SafeDIOverrides {
				init(
					aBuilder: S444_A.SafeDIMockConfiguration = .init(),
					bBuilder: (@Sendable (SendableInstantiator<S444_A>?) -> S444_B)? = nil,
					count: Int = 3
				) {}
			}

			static func mock(
				safeDIOverrides: SafeDIOverrides = .init()
			) -> S444_Root {}
		}

		extension S444_A {
			nonisolated struct SafeDIMockConfiguration: Sendable {
				init(
					_ safeDIBuilder: (@Sendable (SendableInstantiator<S444_A>, SendableInstantiator<S444_B>?) -> S444_A)? = nil
				) {}
			}
		}
		"""], seed: 444) == [
			DifferentialValueProbe("S444_Root.mock()"),
			DifferentialValueProbe(
				name: "S444_Root.mock(safeDIOverrides: aBuilder.safeDIBuilder)",
				expression: "S444_Root.mock(safeDIOverrides: .init(aBuilder: .init({ differentialValueSample(S444_A(aBuilder: $0, bBuilder: $1), named: \"aBuilder.safeDIBuilder\", showingWhatItHolds: true) })))",
			),
			DifferentialValueProbe(
				name: "S444_Root.mock(safeDIOverrides: bBuilder)",
				expression: "S444_Root.mock(safeDIOverrides: .init(bBuilder: { differentialValueSample(S444_B(aBuilder: $0), named: \"bBuilder\", showingWhatItHolds: true) }))",
			),
			DifferentialValueProbe(
				name: "S444_Root.mock(safeDIOverrides: count)",
				expression: "S444_Root.mock(safeDIOverrides: .init(count: differentialValueNumber(named: \"count\")))",
			),
			DifferentialValueProbe(
				name: "S444_Root.mock(safeDIOverrides: every place)",
				expression: "S444_Root.mock(safeDIOverrides: .init(aBuilder: .init({ differentialValueSample(S444_A(aBuilder: $0, bBuilder: $1), named: \"aBuilder.safeDIBuilder\", showingWhatItHolds: true) }), bBuilder: { differentialValueSample(S444_B(aBuilder: $0), named: \"bBuilder\", showingWhatItHolds: true) }, count: differentialValueNumber(named: \"count\")))",
			),
			DifferentialValueProbe(
				name: "S444_Root.mock(safeDIOverrides: every innermost place)",
				expression: "S444_Root.mock(safeDIOverrides: .init(bBuilder: { differentialValueSample(S444_B(aBuilder: $0), named: \"bBuilder\", showingWhatItHolds: true) }, count: differentialValueNumber(named: \"count\")))",
			),
		])
	}

	/// A type without a mark hides from the comparator that its value was built anew or swapped for an equal one.
	@Test
	func fixtureText_givesEachTypeOneMark_whenAppSetsOverrides() throws {
		let declarations = try Self.formerTestsDeclarations.get()
		#expect(declarations.structureCount == 4_415)
		#expect(declarations.classCount == 3_747)
		#expect(declarations.typesWithoutOneMark == [])
	}

	/// The probes read the generated entries of the types that carry the seed's prefix, so a type without it has a `mock()`
	/// no probe calls.
	@Test
	func declaredNames_holdEachTypeTheAppDeclares_whenAppSetsOverrides() throws {
		#expect(try Self.formerTestsDeclarations.get().typesWithoutPrefix == [])
	}

	/// A value a type throws away hides from the comparator what generated code passed for it, and everything beneath it.
	@Test
	func initializersAndInstantiateMethods_readEachOfTheirParameters_whenAppSetsOverrides() throws {
		let declarations = try Self.formerTestsDeclarations.get()
		#expect(declarations.parameterCount > 6_000)
		#expect(declarations.parametersThrownAway == [])
	}

	/// A structure's sample is told apart by its identity, so it may hold a builder nothing calls.
	@Test
	func formerTestsProbes_passAnObject_whenAnOverrideIsAnOptionalBuilderOfAStructureThatHoldsABuilder() throws {
		let source = try GraphFuzzerCrossModuleListedSet.formerTests.source(forSeed: 420).source
		let generatedFiles = ["Root.swift": """
		extension S420_A {
			struct SafeDIOverrides {
				init(bBuilder: Instantiator<S420_B>? = nil) {}
			}

			static func mock(safeDIOverrides: SafeDIOverrides = .init()) -> S420_A {}
		}
		"""]
		let probe = source.probes(generatedFiles: generatedFiles, seed: 420).first { $0.name == "S420_A.mock(safeDIOverrides: bBuilder)" }
		#expect(probe?.expression == "S420_A.mock(safeDIOverrides: .init(bBuilder: Instantiator { differentialValueSample(S420_B(aBuilder: Instantiator { differentialValueUnreachableSample() }), named: \"bBuilder\") }))")
	}

	@Test
	func formerTestsSource_namesEntriesAndParametersNoProbeReaches_whenNoSampleStandsForAType() throws {
		let source = try GraphFuzzerCrossModuleListedSet.formerTests.source(forSeed: 444).source
		let generatedFiles = ["Root.swift": """
		extension S444_Root {
			static func mock(unknown: S444_Unknown) -> S444_Root {}
		}

		extension S444_A {
			static func mock(unknown: S444_Unknown? = .init()) -> S444_A {}
		}
		"""]
		#expect(source.probeNamesByEntry(generatedFiles: generatedFiles, seed: 444) == ["S444_Root.mock(unknown:)": [], "S444_A.mock(unknown:)": ["S444_A.mock()", "S444_A.mock(unknown: nil)"]])
		#expect(source.parametersWithoutSamples(generatedFiles: generatedFiles, seed: 444) == ["S444_Root.mock(unknown:)"])
	}

	@Test
	func typesProbes_passAnObject_whenAParametersTypeIsAGenericClassThatTakesNothing() throws {
		let source = try GraphFuzzerCrossModuleListedSet.types.source(forSeed: 70).source
		let generatedFiles = ["Root.swift": """
		extension S70_Root {
			public convenience init(leaf: S70_Box<Int>) {}
		}
		"""]
		#expect(source.probes(generatedFiles: generatedFiles, seed: 70).map(\.name) == ["S70_Root(leaf: differentialValueSample(S70_Box<Int>(), named: \"leaf\"))"])
	}

	@Test
	func manualSource_readsPropertiesPastThePropertyWrapper_whenAppWrapsItsProperties() throws {
		let root = try #require(GraphFuzzerCrossModuleListedSet.manual.source(forSeed: 9).source.types.first { $0.name == "Root" })
		#expect(root.properties.map { [$0.attribute, $0.label, $0.type] } == [
			["@Instantiated", "twin", "SendableInstantiator<Leaf>"],
			["@Instantiated", "leaf", "SendableInstantiator<Leaf>"],
			["@Instantiated", "mid", "Mid"],
		])
	}

	@Test
	func closuresSource_readsTypeAliasNestedInAnEnumeration_whenAppNamesItAfterTheEnumeration() throws {
		#expect(try GraphFuzzerCrossModuleListedSet.closures.source(forSeed: 5).source.typeAliases == ["Handler": "() -> Void"])
	}

	@Test
	func closuresSource_readsPropertyAsTheTypeItsNestedAliasNames_whenAStructureOutsideSharesTheName() throws {
		let other = try #require(GraphFuzzerCrossModuleListedSet.closures.source(forSeed: 50).source.types.first { $0.name == "Other" })
		#expect(other.properties.map(\.type) == ["() -> Void"])
	}

	@Test
	func forwardedPropertiesSamples_writeEveryForwardedProperty_whenBuilderTakesTwo() throws {
		let samples = try GraphFuzzerCrossModuleListedSet.closures.source(forSeed: 2).source.forwardedPropertiesSamples(seed: 2)
		#expect(samples.filter { $0.type == "S2_Root.ForwardedProperties" } == [
			DifferentialValueSample(type: "S2_Root.ForwardedProperties", expression: #"(tap0: differentialValueAction(named: "tap0"), tap1: differentialValueAction(named: "tap1"))"#),
		])
	}

	@Test
	func forwardedPropertiesSamples_numberEachOpening_whenTypeForwardsAnInteger() throws {
		let samples = try GraphFuzzerCrossModuleMatrix.source(forSeed: 13, of: .filled).forwardedPropertiesSamples(seed: 13)
		#expect(samples == [
			DifferentialValueSample(type: "S13_S.ForwardedProperties", expression: "differentialValueOpeningNumber()"),
		])
	}

	@Test
	func crossModuleSource_declaresTheForwardedUserAsAClass_whenATypeForwardsIt() throws {
		let source = try GraphFuzzerCrossModuleMatrix.source(forSeed: 209, of: .fills)
		#expect(source.supportingDeclarations.filter { $0.name == "User" }.map(\.text) == [
			"public final class User: Sendable {\n\tpublic init() {}\n}",
		])
	}

	@Test
	func probes_nameThePlaceEachBuilderIsCalledFor_whenPublicMockTakesBuildersOfAClassMadeOnARoute() throws {
		let source = try GraphFuzzerCrossModuleListedSet.closures.source(forSeed: 0).source
		let probes = source.probes(generatedFiles: ["Root.swift": """
		extension S0_Root {
		    public enum Scope {
		        public struct __safeDI_Builder<__safeDI_Built> {
		            let engine: () -> __safeDI_Built
		        }
		    }

		    public static func __safeDI_mock(engineBuilder: S0_Root.Scope.__safeDI_Builder<S0_Engine>) -> S0_Root {}
		}
		"""], seed: 0)
		#expect(probes == [DifferentialValueProbe(
			name: "S0_Root.__safeDI_mock(engineBuilder: each place)",
			expression: "{ @Sendable func builder0(_ place: String) -> S0_Root.Scope.__safeDI_Builder<S0_Engine> { .init(engine: { differentialValue(S0_Engine(route: place + \" > engine\"), handed: []) }) }; return S0_Root.__safeDI_mock(engineBuilder: builder0(\"engineBuilder\")) }()",
		)])
	}

	@Test
	func probes_passEachBuilderAloneWithoutOverrides_whenMockTakesABuilderOfAClassThatErasesAStructure() throws {
		let source = try GraphFuzzerCrossModuleListedSet.received.source(forSeed: 473).source
		let probes = source.probes(generatedFiles: ["A.swift": """
		extension S473_A {
		    public static func mock(anyABuilder: (() -> S473_AnyA)? = nil, safeDIOverrides: SafeDIOverrides = .init()) -> S473_A {}
		}
		"""], seed: 473)
		#expect(probes.map(\.expression) == [
			"S473_A.mock()",
			"S473_A.mock(anyABuilder: { differentialValueSample(S473_AnyA(S473_A(anyABuilder: ErasedInstantiator { differentialValueUnreachableSample() })), named: \"anyABuilder\") })",
		])
	}

	@Test
	func probes_passNil_whenEntryRequiresAnOptionalNoSampleStandsFor() throws {
		let source = try GraphFuzzerCrossModuleListedSet.closures.source(forSeed: 0).source
		let probes = source.probes(generatedFiles: ["Root.swift": """
		extension S0_Root {
		    public init(unknown: S0_Unknown?) {}
		}
		"""], seed: 0)
		#expect(probes.map(\.expression) == ["S0_Root(unknown: nil)"])
	}

	@Test
	func probes_skipTheEntry_whenItRequiresAParameterNoSampleStandsFor() throws {
		let source = try GraphFuzzerCrossModuleListedSet.types.source(forSeed: 376).source
		let probes = source.probes(generatedFiles: ["Root.swift": """
		extension S376_Root {
		    public init(leaf: S376_Unknown) {}
		    public init() {}
		}
		"""], seed: 376)
		#expect(probes.map(\.expression) == ["S376_Root()"])
	}

	@Test
	func listedSource_namesTypeAliases_whenAppDeclaresThem() throws {
		#expect(try GraphFuzzerCrossModuleListedSet.types.source(forSeed: 698).source.typeAliases == ["Handler": "() -> Mark", "SendableHandler": "@Sendable () -> Mark"])
		#expect(try GraphFuzzerCrossModuleListedSet.connect.source(forSeed: 717).source.typeAliases == ["Refresh": "() -> Void"])
	}

	@Test
	func connectFixture_writesEachModuleInAFileListingWhatItsBuildHandsTheTool_whenAppHasThreeModules() throws {
		let fixture = try GraphFuzzerCrossModuleListedSet.connect.source(forSeed: 717).fixture(seed: 717)
		#expect(fixture.swiftFileContent == [
			"""
			// module: FuzzSession
			// file: Base.swift

			public enum S717_CreationCounter {
				nonisolated(unsafe) private static var lastStamp = 0

				public static func next() -> Int {
					lastStamp += 1
					return lastStamp
				}
			}

			public protocol S717_Service: Sendable {}
			public typealias S717_Refresh = () -> Void

			@Instantiable(fulfillingAdditionalTypes: [S717_Service.self])
			public final class S717_LocalService: Instantiable, S717_Service, @unchecked Sendable {
			    let differentialValueCreationStamp = S717_CreationCounter.next()

			    public init(onRefresh: @escaping S717_Refresh) {
			        self.onRefresh = onRefresh
			    }

			    @Received public let onRefresh: S717_Refresh
			}

			""",
			"""
			// module: FuzzFeature, lists FuzzSession
			// file: Middle.swift
			import FuzzSession

			@Instantiable(generateMock: .public)
			public final class S717_Home: Instantiable, @unchecked Sendable {
			    let differentialValueCreationStamp = S717_CreationCounter.next()

			    public init(service: any S717_Service) {
			        self.service = service
			    }

			    @Instantiated public let service: any S717_Service
			}

			""",
			"""
			// module: FuzzApp, lists FuzzFeature
			// file: App.swift
			import FuzzSession
			import FuzzFeature

			@Instantiable
			public final class S717_Panel: Instantiable, @unchecked Sendable {
			    let differentialValueCreationStamp = S717_CreationCounter.next()

			    public init(onRefresh: @escaping S717_Refresh, row: S717_Row) {
			        self.onRefresh = onRefresh
			        self.row = row
			    }

			    @Forwarded public let onRefresh: S717_Refresh
			    @Instantiated public let row: S717_Row
			}

			@Instantiable
			public final class S717_Row: Instantiable, @unchecked Sendable {
			    let differentialValueCreationStamp = S717_CreationCounter.next()

			    public init(cellBuilder: Instantiator<S717_Cell>) {
			        self.cellBuilder = cellBuilder
			    }

			    @Instantiated public let cellBuilder: Instantiator<S717_Cell>
			}

			@Instantiable
			public final class S717_Cell: Instantiable, @unchecked Sendable {
			    let differentialValueCreationStamp = S717_CreationCounter.next()

			    public init(home: S717_Home, rowBuilder: Instantiator<S717_Row>) {
			        self.home = home
			        self.rowBuilder = rowBuilder
			    }

			    @Instantiated public let home: S717_Home
			    @Instantiated public let rowBuilder: Instantiator<S717_Row>
			}

			@Instantiable(generateMock: true)
			public final class S717_Root: Instantiable, @unchecked Sendable {
			    let differentialValueCreationStamp = S717_CreationCounter.next()

			    public init(panelBuilder: Instantiator<S717_Panel>) {
			        self.panelBuilder = panelBuilder
			    }

			    @Instantiated public let panelBuilder: Instantiator<S717_Panel>
			}

			""",
		])
	}

	@Test
	func dependencyLists_listTheModulesTheFirstLineNames_whenFilesNameWhatTheirBuildsList() {
		let fixture = GraphFuzzerFixture(seed: 0, swiftFileContent: [
			"// module: FuzzSession\n",
			"// module: FuzzFeature, lists FuzzSession\n",
			"// module: FuzzApp, lists FuzzSession\n",
		])
		let lists = fixture.dependencyLists(modules: [.seamDependency, .seamModule, .samePackageCaller], integration: .moduleInfo, listsTransitiveDependencies: false)
		#expect(lists == [.seamDependency: [], .seamModule: [.seamDependency], .samePackageCaller: [.seamDependency]])
	}

	// MARK: Helpers

	/// What the apps of the `former-tests` set declare. Reading them takes long in a debug build, so the tests share it.
	private struct FormerTestsDeclarations {
		var structureCount = 0
		var classCount = 0
		var parameterCount = 0
		var typesWithoutOneMark = [String]()
		var typesWithoutPrefix = [String]()
		var parametersThrownAway = [String]()

		init() throws {
			for seed in 0..<UInt64(GraphFuzzerCrossModuleListedSet.formerTests.graphCount) {
				let app = try GraphFuzzerCrossModuleListedSet.formerTests.source(forSeed: seed)
				let visitor = FixtureTypeVisitor(viewMode: .sourceAccurate)
				let declaredNames = Set(app.declaredNames)
				for declaration in app.modules.flatMap(\.declarations) {
					let file = Parser.parse(source: app.fixtureText(of: declaration))
					visitor.walk(file)
					let names = file.statements.compactMap { statement -> String? in
						guard case let .decl(declaration) = statement.item, declaration.asProtocol((any DeclGroupSyntax).self) != nil else { return nil }
						return declaration.asProtocol((any NamedDeclSyntax).self)?.name.text
					}
					typesWithoutPrefix += names.filter { !declaredNames.contains($0) }.map { "\(seed) \($0)" }
				}
				structureCount += visitor.structures.count
				classCount += visitor.classes.count
				parameterCount += visitor.parameterCount
				parametersThrownAway += visitor.parametersThrownAway.map { "\(seed) \($0)" }
				let classNames = Set(visitor.classes.map(\.name))
				typesWithoutOneMark += visitor.structures.filter { $0.markCount != 1 }.map { "\(seed) \($0.name)" }
				// A class that inherits from one of the app's has its stamp.
				typesWithoutOneMark += visitor.classes.filter { $0.markCount != (classNames.isDisjoint(with: $0.inheritedNames) ? 1 : 0) }.map { "\(seed) \($0.name)" }
			}
		}
	}

	private static let formerTestsDeclarations = Result { try FormerTestsDeclarations() }

	/// The properties of `source`'s types that SafeDI's macro rejects by their attribute and type alone. An app that declares
	/// one never compiles, so release acceptance puts it in class A and compares nothing.
	private static func propertiesTheMacroRejects(of source: GraphFuzzerLoopMatrixSource) -> [GraphFuzzerLoopMatrixSource.Property] {
		source.types.flatMap(\.properties).filter(isRejectedByTheMacro)
	}

	private static func isRejectedByTheMacro(_ property: GraphFuzzerLoopMatrixSource.Property) -> Bool {
		guard property.attribute.hasPrefix("@Instantiated") else { return false }
		let isOnlyIfAvailable = property.attribute.contains("onlyIfAvailable: true")
		let namesFulfillingType = property.attribute.contains("fulfilledByType: ")
		let erasesToConcreteExistential = property.attribute.contains("erasedToConcreteExistential: true")
		let isErasedBuilder = property.type.range(of: "^(Sendable)?ErasedInstantiator<", options: .regularExpression) != nil
		let isBuilder = property.type.range(of: "^(Sendable)?Instantiator<", options: .regularExpression) != nil
		let isLazy = property.type.range(of: "^(Sendable)?LazilyInstantiated<", options: .regularExpression) != nil
		return isOnlyIfAvailable && (isErasedBuilder || isBuilder || isLazy)
			|| isOnlyIfAvailable != property.type.hasSuffix("?")
			|| isErasedBuilder && !namesFulfillingType
			|| isBuilder && namesFulfillingType
			|| erasesToConcreteExistential && (property.type.hasPrefix("any ") || isLazy && property.type.contains("<any "))
	}
}

/// A class or actor a listed app declares `@Instantiable`.
private struct FixtureClass {
	let name: String
	let inheritedNames: [String]
	/// How many creation stamps the class stores itself.
	let stampCount: Int
}

/// Finds the classes and actors declared `@Instantiable`.
private final class FixtureClassVisitor: SyntaxVisitor {
	private(set) var classes = [FixtureClass]()

	override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
		record(name: node.name, attributes: node.attributes, inheritance: node.inheritanceClause, members: node.memberBlock.members)
		return .visitChildren
	}

	override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
		record(name: node.name, attributes: node.attributes, inheritance: node.inheritanceClause, members: node.memberBlock.members)
		return .visitChildren
	}

	private func record(name: TokenSyntax, attributes: AttributeListSyntax, inheritance: InheritanceClauseSyntax?, members: MemberBlockItemListSyntax) {
		let isInstantiable = attributes.contains { attribute in
			attribute.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Instantiable"
		}
		guard isInstantiable else { return }
		classes.append(FixtureClass(
			name: name.text,
			inheritedNames: inheritance?.inheritedTypes.map(\.type.trimmedDescription) ?? [],
			stampCount: members.count { $0.decl.trimmedDescription == GraphFuzzerLoopMatrixSource.creationStamp },
		))
	}
}

/// The structures, and the classes and actors, a text declares, with how many marks each stores: an identity or a stamp.
private final class FixtureTypeVisitor: SyntaxVisitor {
	struct FixtureType {
		let name: String
		let inheritedNames: [String]
		let markCount: Int
	}

	private(set) var structures = [FixtureType]()
	private(set) var classes = [FixtureType]()
	/// The parameters of the initializers and of each `instantiate(…)`.
	private(set) var parameterCount = 0
	/// Those the initializer or method that takes them never reads.
	private(set) var parametersThrownAway = [String]()

	override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
		readParameters(node.signature.parameterClause, in: node.body)
		return .visitChildren
	}

	override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
		if node.name.text == "instantiate" {
			readParameters(node.signature.parameterClause, in: node.body)
		}
		return .visitChildren
	}

	private func readParameters(_ clause: FunctionParameterClauseSyntax, in body: CodeBlockSyntax?) {
		// An argument’s label repeats its parameter’s name, so only the names the body refers to count.
		let read = Set(body?.tokens(viewMode: .sourceAccurate).filter { $0.nextToken(viewMode: .sourceAccurate)?.tokenKind != .colon }.map(\.text) ?? [])
		let names = clause.parameters.map { ($0.secondName ?? $0.firstName).text }
		parameterCount += names.count
		parametersThrownAway += names.filter { !read.contains($0) }
	}

	override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
		structures.append(fixtureType(named: node.name, inheriting: node.inheritanceClause, members: node.memberBlock, mark: GraphFuzzerLoopMatrixSource.structureIdentity))
		return .visitChildren
	}

	override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
		classes.append(fixtureType(named: node.name, inheriting: node.inheritanceClause, members: node.memberBlock, mark: GraphFuzzerLoopMatrixSource.creationStamp))
		return .visitChildren
	}

	override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
		classes.append(fixtureType(named: node.name, inheriting: node.inheritanceClause, members: node.memberBlock, mark: GraphFuzzerLoopMatrixSource.creationStamp))
		return .visitChildren
	}

	private func fixtureType(named name: TokenSyntax, inheriting inheritance: InheritanceClauseSyntax?, members: MemberBlockSyntax, mark: String) -> FixtureType {
		FixtureType(
			name: name.text,
			inheritedNames: inheritance?.inheritedTypes.map(\.type.trimmedDescription) ?? [],
			markCount: members.members.count { $0.decl.trimmedDescription == mark },
		)
	}
}
