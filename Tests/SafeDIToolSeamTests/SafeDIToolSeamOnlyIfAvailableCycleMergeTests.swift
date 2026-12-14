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

/// A seam whose tree holds a cycle of lazily built members, one of which builds `Tag` lazily while another receives `Tag?`
/// only if available. The calls of the cycle's members see the label's two declarations in other orders; the walk that
/// answers reads only if available folds them into what each member sees, and reads a member again only where that grew.
struct SafeDIToolSeamOnlyIfAvailableCycleMergeTests: ~Copyable {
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

	@Test
	mutating func generate_passesReaderWhatEachCallSees_whenCycleMembersSeeLazyDeclarationAndOptionalReceiveInOtherOrders() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.fixture(cycleCount: 1),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"CycleSeam+SafeDI.swift": generatedFileHeader + """
			extension CycleSeam {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_tag __safeDI_tag_: @autoclosure @escaping @Sendable () -> CycleTag?) {
			        let tag = SendableLazilyInstantiated<CycleTag?>(__safeDI_tag_)
			        @inline(never) @Sendable nonisolated func __safeDI_bBuilder(tag: CycleTag?) -> Cycle0B {
			            let reader = Cycle0Reader(tag: tag)
			            let c = SendableLazilyInstantiated<Cycle0C>(__safeDI_c)
			            let a = SendableLazilyInstantiated<Cycle0A> {
			                __safeDI_a(tag: tag)
			            }
			            return Cycle0B(reader: reader, c: c, a: a)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_c() -> Cycle0C {
			            let tag = SendableLazilyInstantiated<CycleTag>(__safeDI_tag)
			            let bBuilder = SendableInstantiator<Cycle0B> {
			                __safeDI_bBuilder(tag: tag.instance)
			            }
			            return Cycle0C(tag: tag, bBuilder: bBuilder)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_a(tag: CycleTag?) -> Cycle0A {
			            let bBuilder = SendableInstantiator<Cycle0B> {
			                __safeDI_bBuilder(tag: tag)
			            }
			            return Cycle0A(bBuilder: bBuilder)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_tag() -> CycleTag {
			            CycleTag()
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_a0() -> Cycle0A {
			            let bBuilder = SendableInstantiator<Cycle0B> {
			                __safeDI_bBuilder(tag: tag.instance)
			            }
			            return Cycle0A(bBuilder: bBuilder)
			        }
			        let a0 = SendableLazilyInstantiated<Cycle0A>(__safeDI_a0)
			        self.init(a0: a0)
			    }
			}

			extension CycleSeam {
			    public enum __safeDI_CycleSeam_2B5F1DA721ADF17B {}
			}
			""",
		])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachCycleMemberAgainOnlyWhileWhatItSeesGrows_whenSeamHoldsManySuchCycles() async throws {
		// Each cycle's members are read a fixed number of times, however many cycles the seam holds: the walk reads the
		// variants of each cycle nine times and the seam's twice, so its work grows with the cycles and no faster. Before the merge only grew what a member sees, two calls that saw the declarations
		// in other orders undid each other's merge, and the walk never ended.
		var work = [Int]()
		for cycleCount in [1, 2, 4] {
			let fixture = Self.fixture(cycleCount: cycleCount)
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) { [fixture] in
				_ = try await executeSafeDIToolTest(
					swiftFileContent: fixture,
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: cycleCount != 1,
					generatesAsRunNoTestObserves: true,
				)
			}
			var trips = 0
			for step in workTotals.recorded where step.step == .foldingOnlyIfAvailableCallContexts {
				trips += step.elementCount
			}
			work.append(trips)
		}
		#expect(work == [11, 20, 38])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_passesLoopParameterToRenamedReceive_whenSeamHoldsLoopThatDeclaresLabelOnlyBeneathItsEntry() async throws {
		// The seam holds a loop, `Hub -> Reader -> Opener -> Hub`, that declares `leaf` lazily in `Opener`, beneath where the
		// seam enters it. `Hub`'s function takes `leaf` from the seam's parameter and from the loop, and `RenamedReader`, which
		// renames `leaf` only if available, reads it there. The walk that answers reads only if available visits the seam's
		// variants 13 times, as it did before loop members' labels were stored in their rows.
		let workTotals = GenerationWorkTotals()
		let output = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateDependencyTree: true)
					public final class Host: Instantiable, Sendable {
					    public init(hub: SendableLazilyInstantiated<Hub>) { self.hub = hub }
					    @Instantiated let hub: SendableLazilyInstantiated<Hub>
					}

					@Instantiable
					public final class Hub: Instantiable, Sendable {
					    public init(readerBuilder: SendableInstantiator<Reader>, providerBuilder: SendableInstantiator<Provider>, renamedReaderBuilder: SendableInstantiator<RenamedReader>) { self.readerBuilder = readerBuilder; self.providerBuilder = providerBuilder; self.renamedReaderBuilder = renamedReaderBuilder }
					    @Instantiated let readerBuilder: SendableInstantiator<Reader>
					    @Instantiated let providerBuilder: SendableInstantiator<Provider>
					    @Instantiated let renamedReaderBuilder: SendableInstantiator<RenamedReader>
					}

					@Instantiable
					public final class Reader: Instantiable, Sendable {
					    public init(openerBuilder: SendableInstantiator<Opener>, leaf: Leaf?) { self.openerBuilder = openerBuilder; self.leaf = leaf }
					    @Instantiated let openerBuilder: SendableInstantiator<Opener>
					    @Received(onlyIfAvailable: true) let leaf: Leaf?
					}

					@Instantiable
					public final class Opener: Instantiable, Sendable {
					    public init(hub: SendableLazilyInstantiated<Hub>, leaf: SendableLazilyInstantiated<Leaf>) { self.hub = hub; self.leaf = leaf }
					    @Instantiated let hub: SendableLazilyInstantiated<Hub>
					    @Instantiated let leaf: SendableLazilyInstantiated<Leaf>
					}

					@Instantiable
					public final class RenamedReader: Instantiable, Sendable {
					    public init(currentLeaf: Leaf?) { self.currentLeaf = currentLeaf }
					    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let currentLeaf: Leaf?
					}

					@Instantiable
					public final class Leaf: Instantiable, Sendable {
					    public init() {}
					}

					@Instantiable
					public final class Provider: Instantiable, Sendable {
					    public init(readerBuilder: SendableInstantiator<Reader>, leaf: Leaf?) { self.readerBuilder = readerBuilder; self.leaf = leaf }
					    @Instantiated let readerBuilder: SendableInstantiator<Reader>
					    @Received(onlyIfAvailable: true) let leaf: Leaf?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				generatesAsRunNoTestObserves: true,
			)
		}
		var visits = 0
		for step in workTotals.recorded where step.step == .foldingOnlyIfAvailableCallContexts {
			visits += step.elementCount
		}

		#expect(output.generatedFiles == [
			"Host+SafeDI.swift": generatedFileHeader + """
			extension Host {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_leaf __safeDI_leaf_: @autoclosure @escaping @Sendable () -> Leaf?) {
			        let leaf = SendableLazilyInstantiated<Leaf?>(__safeDI_leaf_)
			        @inline(never) @Sendable nonisolated func __safeDI_hub(leaf: Leaf?) -> Hub {
			            let readerBuilder = SendableInstantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = SendableInstantiator<Provider> {
			                __safeDI_providerBuilder(leaf: leaf)
			            }
			            let renamedReaderBuilder = SendableInstantiator<RenamedReader> {
			                __safeDI_renamedReaderBuilder(leaf: leaf)
			            }
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder, renamedReaderBuilder: renamedReaderBuilder)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_readerBuilder(leaf: Leaf?) -> Reader {
			            let openerBuilder = SendableInstantiator<Opener>(__safeDI_openerBuilder)
			            return Reader(openerBuilder: openerBuilder, leaf: leaf)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_openerBuilder() -> Opener {
			            let leaf = SendableLazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hub = SendableLazilyInstantiated<Hub> {
			                __safeDI_hub(leaf: leaf.instance)
			            }
			            return Opener(hub: hub, leaf: leaf)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_providerBuilder(leaf: Leaf?) -> Provider {
			            let readerBuilder = SendableInstantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            return Provider(readerBuilder: readerBuilder, leaf: leaf)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_renamedReaderBuilder(leaf: Leaf?) -> RenamedReader {
			            let currentLeaf: Leaf? = leaf // Declared as RenamedReader.currentLeaf
			            return RenamedReader(currentLeaf: currentLeaf)
			        }
			        let hub = SendableLazilyInstantiated<Hub> {
			            __safeDI_hub(leaf: leaf.instance)
			        }
			        self.init(hub: hub)
			    }
			}

			extension Host {
			    public enum __safeDI_Host_F5EEF2385F9137E3 {}
			}
			""",
		])
		#expect(visits == 13)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A seam that builds `cycleCount` cycles, each of its own types: `Cycle{n}A` builds `Cycle{n}B` with a builder, which
	/// builds a reader of `tag` and, lazily, `Cycle{n}C` and `Cycle{n}A`; `Cycle{n}C` builds `tag` lazily and `Cycle{n}B`
	/// with a builder.
	private static func fixture(cycleCount: Int) -> [String] {
		let seamParameters = (0..<cycleCount).map { "a\($0): SendableLazilyInstantiated<Cycle\($0)A>" }.joined(separator: ", ")
		var files = [
			"""
			@Instantiable
			public final class CycleTag: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable(generateDependencyTree: true)
			public final class CycleSeam: Instantiable, Sendable {
			    public init(\(seamParameters)) {
			\((0..<cycleCount).map { "        self.a\($0) = a\($0)" }.joined(separator: "\n"))
			    }

			\((0..<cycleCount).map { "    @Instantiated let a\($0): SendableLazilyInstantiated<Cycle\($0)A>" }.joined(separator: "\n"))
			}
			""",
		]
		for cycle in 0..<cycleCount {
			files.append("""
			@Instantiable
			public final class Cycle\(cycle)A: Instantiable, Sendable {
			    public init(bBuilder: SendableInstantiator<Cycle\(cycle)B>) {
			        self.bBuilder = bBuilder
			    }

			    @Instantiated let bBuilder: SendableInstantiator<Cycle\(cycle)B>
			}
			""")
			files.append("""
			@Instantiable
			public final class Cycle\(cycle)B: Instantiable, Sendable {
			    public init(reader: Cycle\(cycle)Reader, c: SendableLazilyInstantiated<Cycle\(cycle)C>, a: SendableLazilyInstantiated<Cycle\(cycle)A>) {
			        self.reader = reader
			        self.c = c
			        self.a = a
			    }

			    @Instantiated let reader: Cycle\(cycle)Reader
			    @Instantiated let c: SendableLazilyInstantiated<Cycle\(cycle)C>
			    @Instantiated let a: SendableLazilyInstantiated<Cycle\(cycle)A>
			}
			""")
			files.append("""
			@Instantiable
			public final class Cycle\(cycle)C: Instantiable, Sendable {
			    public init(tag: SendableLazilyInstantiated<CycleTag>, bBuilder: SendableInstantiator<Cycle\(cycle)B>) {
			        self.tag = tag
			        self.bBuilder = bBuilder
			    }

			    @Instantiated let tag: SendableLazilyInstantiated<CycleTag>
			    @Instantiated let bBuilder: SendableInstantiator<Cycle\(cycle)B>
			}
			""")
			files.append("""
			@Instantiable
			public final class Cycle\(cycle)Reader: Instantiable, Sendable {
			    public init(tag: CycleTag?) {
			        self.tag = tag
			    }

			    @Received(onlyIfAvailable: true) let tag: CycleTag?
			}
			""")
		}
		return files
	}
}
