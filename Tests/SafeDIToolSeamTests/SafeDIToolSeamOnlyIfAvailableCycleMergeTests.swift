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
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsEachCycleMemberAgainOnlyWhileWhatItSeesGrows_whenSeamHoldsManySuchCycles() async throws {
		// Each cycle's members are read a fixed number of times, however many cycles the seam holds: the walk reads the
		// variants of each cycle nine times and the seam's twice, so its work grows with the cycles and no faster. Before the merge only grew what a member sees, two calls that saw the declarations
		// in other orders undid each other's merge, and the walk never ended.
		var work = [Int]()
		for cycleCount in [1, 2, 4] {
			let fixture = Self.fixture(cycleCount: cycleCount)
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [fixture] in
				_ = try await executeSafeDIToolTest(
					swiftFileContent: fixture,
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: cycleCount != 1,
					generatesAsRunNoTestObserves: true,
				)
			}
			continuation.finish()
			var trips = 0
			for await step in stream where step.step == .foldingOnlyIfAvailableCallContexts {
				trips += step.elementCount
			}
			work.append(trips)
		}
		#expect(work == [11, 20, 38])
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
