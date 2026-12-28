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
struct Old412SafeDIToolSeamOnlyIfAvailableCycleMergeTests: ~Copyable {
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
