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

/// The edges the module's mock configurations leave out, one per lazy cycle (`DependencyTreeGenerator.cycleEdges(in:)`),
/// read from the records of the frozen mock scope map. Which edge of a cycle is left out follows the order of the types'
/// names, as it has since 2.4.5: the walk enters each cycle at the type whose name sorts first.
struct SafeDIToolMockCycleEdgesFromRecordsTests: ~Copyable {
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

	/// `Alpha` builds `Beta`, which opens `Alpha` again through an instantiator. `Alpha` sorts first, so the walk enters the
	/// cycle there and leaves out `Beta`'s edge back to it: `Beta`'s configuration has no `alphaBuilder` field.
	@Test
	mutating func mock_leavesOutEdgeIntoTypeWhoseNameSortsFirst_whenBuilderHolderSortsLast() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.lazyCycle(builtType: "Alpha", builderHolder: "Beta"),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            alpha: Alpha.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                alpha: alpha
		            )
		        }

		        var alpha: Alpha.SafeDIMockConfiguration { __safeDI_storage.alpha }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                alpha: Alpha.SafeDIMockConfiguration
		            ) {
		                self.alpha = alpha
		            }

		            let alpha: Alpha.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_alpha(__safeDI_entered: __safeDI_Entered<Alpha.SafeDIMockConfiguration>) -> Alpha {
		            let beta: Beta = __safeDI_beta(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.beta))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(beta) } else { Alpha(beta: beta) }
		        }
		        func __safeDI_beta(__safeDI_entered: __safeDI_Entered<Beta.SafeDIMockConfiguration>) -> Beta {
		            let alphaBuilder = Instantiator<Alpha> { __safeDI_alpha(__safeDI_entered: __safeDI_entered.entering(1, Alpha.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(alphaBuilder) } else { Beta(alphaBuilder: alphaBuilder) }
		        }
		        let alpha: Alpha = __safeDI_alpha(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.alpha))
		        return Root(alpha: alpha)
		    }
		}
		#endif
		""")
	}

	/// The same cycle with the built type named `Zulu`: `Beta` sorts first, so the walk enters the cycle there and leaves out
	/// `Zulu`'s edge to it: `Zulu`'s configuration has no `beta` field, and `Beta`'s keeps `zuluBuilder`.
	@Test
	mutating func mock_leavesOutEdgeIntoTypeWhoseNameSortsFirst_whenBuilderHolderSortsFirst() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.lazyCycle(builtType: "Zulu", builderHolder: "Beta"),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            zulu: Zulu.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                zulu: zulu
		            )
		        }

		        var zulu: Zulu.SafeDIMockConfiguration { __safeDI_storage.zulu }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                zulu: Zulu.SafeDIMockConfiguration
		            ) {
		                self.zulu = zulu
		            }

		            let zulu: Zulu.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_zulu(__safeDI_entered: __safeDI_Entered<Zulu.SafeDIMockConfiguration>) -> Zulu {
		            let beta: Beta = __safeDI_beta(__safeDI_entered: __safeDI_entered.entering(0, Beta.SafeDIMockConfiguration()))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(beta) } else { Zulu(beta: beta) }
		        }
		        func __safeDI_beta(__safeDI_entered: __safeDI_Entered<Beta.SafeDIMockConfiguration>) -> Beta {
		            let zuluBuilder = Instantiator<Zulu> { __safeDI_zulu(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.zuluBuilder, nearestOfType: true)) }
		            return Beta(zuluBuilder: zuluBuilder)
		        }
		        let zulu: Zulu = __safeDI_zulu(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.zulu))
		        return Root(zulu: zulu)
		    }
		}
		#endif
		""")
	}

	/// Twenty lazy cycles, each of `A<k>` and `B<k>`, declared in a permuted order, half closed through an instantiator of
	/// `A<k>` and half through one of `B<k>`, which a root builds by the type the cycle's constant enters it at. The walk
	/// enters every cycle at `A<k>`, whose name sorts first, so it leaves out `B<k>`'s edge to `A<k>` in each: an
	/// order that followed the records, the declarations or the root's children would enter some at `B<k>`.
	@Test
	mutating func mock_leavesOutEdgeIntoTypeWhoseNameSortsFirst_whenTwentyLazyCyclesAreDeclaredInPermutedOrder() async throws {
		let (comparisons, continuation) = AsyncStream.makeStream(of: CycleEdgesComparison.self)
		let ringCount = 20
		var files = [String]()
		var rootLabels = [(label: String, type: String)]()
		for position in 0..<ringCount {
			let ring = (position * 7 + 13) % ringCount
			// The type that holds the constant child comes first, and the type it builds holds the instantiator.
			let (constantHolder, builderHolder) = ring.isMultiple(of: 2) ? ("A\(ring)", "B\(ring)") : ("B\(ring)", "A\(ring)")
			let builderHolderLabel = builderHolder.lowercased()
			let constantHolderLabel = constantHolder.lowercased()
			files.append("""
			@Instantiable
			public struct \(constantHolder): Instantiable {
			    public init(\(builderHolderLabel): \(builderHolder)) { self.\(builderHolderLabel) = \(builderHolderLabel) }
			    @Instantiated let \(builderHolderLabel): \(builderHolder)
			}
			""")
			files.append("""
			@Instantiable
			public struct \(builderHolder): Instantiable {
			    public init(\(constantHolderLabel)Builder: Instantiator<\(constantHolder)>) { self.\(constantHolderLabel)Builder = \(constantHolderLabel)Builder }
			    @Instantiated let \(constantHolderLabel)Builder: Instantiator<\(constantHolder)>
			}
			""")
			rootLabels.append((label: constantHolderLabel, type: constantHolder))
		}
		files.append("""
		@Instantiable(generateMock: true)
		public struct Root: Instantiable {
		    public init(\(rootLabels.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(rootLabels.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }
		\(rootLabels.map { "    @Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		""")
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		_ = try await CycleEdgesObservation.$comparesScopeMap.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: files,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesMade,
				skipCompileVerification: true,
			)
		}
		continuation.finish()
		var edges = [[String]]()
		for await comparison in comparisons {
			edges.append(comparison.fromRecords)
		}

		#expect(edges == [[
			"B0 -> A0",
			"B1 -> A1",
			"B10 -> A10",
			"B11 -> A11",
			"B12 -> A12",
			"B13 -> A13",
			"B14 -> A14",
			"B15 -> A15",
			"B16 -> A16",
			"B17 -> A17",
			"B18 -> A18",
			"B19 -> A19",
			"B2 -> A2",
			"B3 -> A3",
			"B4 -> A4",
			"B5 -> A5",
			"B6 -> A6",
			"B7 -> A7",
			"B8 -> A8",
			"B9 -> A9",
		]])
	}

	/// The fold reads each record of the frozen mock scope map once: `Alpha` fulfills `AlphaProtocol` too, so two keys of
	/// the map name its one record, and the map holds three records for four keys.
	@Test
	mutating func mock_foldsEachRecordOnce_whenTwoKeysOfTheMapNameOneRecord() async throws {
		let (works, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Root: Instantiable {
					    public init(alpha: Alpha) { self.alpha = alpha }
					    @Instantiated let alpha: Alpha
					}
					""",
					"""
					public protocol AlphaProtocol {}

					@Instantiable(fulfillingAdditionalTypes: [AlphaProtocol.self])
					public struct Alpha: Instantiable, AlphaProtocol {
					    public init(beta: Beta) { self.beta = beta }
					    @Instantiated let beta: Beta
					}
					""",
					"""
					@Instantiable
					public struct Beta: Instantiable {
					    public init(alphaBuilder: Instantiator<Alpha>) { self.alphaBuilder = alphaBuilder }
					    @Instantiated let alphaBuilder: Instantiator<Alpha>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesMade,
				skipCompileVerification: true,
			)
		}
		continuation.finish()
		var recordsFolded = 0
		for await work in works where work.step == .foldingCycleEdges {
			recordsFolded += work.elementCount
		}

		#expect(recordsFolded == 3)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A root that builds `builtType`, which builds `builderHolder`, which opens `builtType` again through an instantiator.
	private static func lazyCycle(builtType: String, builderHolder: String) -> [String] {
		let builtLabel = builtType.prefix(1).lowercased() + builtType.dropFirst()
		let holderLabel = builderHolder.prefix(1).lowercased() + builderHolder.dropFirst()
		return [
			"""
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(\(builtLabel): \(builtType)) { self.\(builtLabel) = \(builtLabel) }
			    @Instantiated let \(builtLabel): \(builtType)
			}
			""",
			"""
			@Instantiable
			public struct \(builtType): Instantiable {
			    public init(\(holderLabel): \(builderHolder)) { self.\(holderLabel) = \(holderLabel) }
			    @Instantiated let \(holderLabel): \(builderHolder)
			}
			""",
			"""
			@Instantiable
			public struct \(builderHolder): Instantiable {
			    public init(\(builtLabel)Builder: Instantiator<\(builtType)>) { self.\(builtLabel)Builder = \(builtLabel)Builder }
			    @Instantiated let \(builtLabel)Builder: Instantiator<\(builtType)>
			}
			""",
		]
	}
}
