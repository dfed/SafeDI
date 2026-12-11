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

/// A `LazilyInstantiated` declaration's instance is built at its first read, once, however the wrapper reaches its
/// reader. Each fixture counts the instances built, and each probe lists the count after every step of a run of the
/// generated code, compiled and run by the differential value comparator.
struct SafeDIToolLazilyInstantiatedValueTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = []
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	/// A `LazilyInstantiated` declaration's instance is built when it is first read, wherever its reader is: beneath the
	/// declaring type itself (the direct path), and beneath a type on the declaring type's cycle, whose function takes
	/// the wrapper as a parameter. The fixture counts each `Leaf` built, and each probe lists the count after every
	/// step.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsLazilyInstantiatedInstanceAtFirstRead_whenReaderIsBeneathDeclaringTypeOrAcrossCall() async throws {
		let source = """
		@Instantiable(isRoot: true)
		public final class PlanLazyCountRoot: Instantiable {
		    public init(s0Builder: Instantiator<PlanLazyCountS0>) {
		        self.s0Builder = s0Builder
		    }

		    @Instantiated public let s0Builder: Instantiator<PlanLazyCountS0>
		}

		@Instantiable
		public final class PlanLazyCountS0: Instantiable {
		    public init(leaf: LazilyInstantiated<PlanLazyCountLeaf>, readerBuilder: Instantiator<PlanLazyCountReader>, s1Builder: Instantiator<PlanLazyCountS1>) {
		        self.leaf = leaf
		        self.readerBuilder = readerBuilder
		        self.s1Builder = s1Builder
		    }

		    @Instantiated public let leaf: LazilyInstantiated<PlanLazyCountLeaf>
		    @Instantiated public let readerBuilder: Instantiator<PlanLazyCountReader>
		    @Instantiated public let s1Builder: Instantiator<PlanLazyCountS1>
		}

		@Instantiable
		public final class PlanLazyCountS1: Instantiable {
		    public init(readerBuilder: Instantiator<PlanLazyCountReader>, s0Builder: Instantiator<PlanLazyCountS0>) {
		        self.readerBuilder = readerBuilder
		        self.s0Builder = s0Builder
		    }

		    @Instantiated public let readerBuilder: Instantiator<PlanLazyCountReader>
		    @Instantiated public let s0Builder: Instantiator<PlanLazyCountS0>
		}

		@Instantiable
		public final class PlanLazyCountReader: Instantiable {
		    public init(leaf: PlanLazyCountLeaf) {
		        self.leaf = leaf
		    }

		    @Received public let leaf: PlanLazyCountLeaf
		}

		@Instantiable
		public final class PlanLazyCountLeaf: Instantiable {
		    public init() {
		        PlanLazyCount.leavesBuilt += 1
		    }
		}

		public enum PlanLazyCount {
		    nonisolated(unsafe) public static var leavesBuilt = 0

		    /// The leaves built after the root, after its screen, and after each of two readers beneath that screen.
		    public static func leavesBuiltOnDirectPath() -> [Int] {
		        leavesBuilt = 0
		        let root = PlanLazyCountRoot()
		        var counts = [leavesBuilt]
		        let s0 = root.s0Builder.instantiate()
		        counts.append(leavesBuilt)
		        let firstReader = s0.readerBuilder.instantiate()
		        counts.append(leavesBuilt)
		        let secondReader = s0.readerBuilder.instantiate()
		        counts.append(leavesBuilt)
		        counts.append(firstReader.leaf === secondReader.leaf ? 1 : 0)
		        return counts
		    }

		    /// The leaves built after the root, after its screen, after the screen that one opens, after a reader beneath
		    /// that screen, after the first screen opened again from there, and after a reader beneath it.
		    public static func leavesBuiltThroughParameter() -> [Int] {
		        leavesBuilt = 0
		        let root = PlanLazyCountRoot()
		        var counts = [leavesBuilt]
		        let s0 = root.s0Builder.instantiate()
		        counts.append(leavesBuilt)
		        let s1 = s0.s1Builder.instantiate()
		        counts.append(leavesBuilt)
		        let reader = s1.readerBuilder.instantiate()
		        counts.append(leavesBuilt)
		        let innerS0 = s1.s0Builder.instantiate()
		        counts.append(leavesBuilt)
		        let innerReader = innerS0.readerBuilder.instantiate()
		        counts.append(leavesBuilt)
		        counts.append(reader.leaf === s0.leaf.instance ? 1 : 0)
		        counts.append(innerReader.leaf === reader.leaf ? 1 : 0)
		        return counts
		    }
		}

		"""
		let fileName = "PlanLazyCount.swift"
		let code = try #require(await Self.generatedCode(ofSource: source, fileName: fileName))
		let graph = DifferentialValueGraph(
			name: "lazy count",
			feature: DifferentialValuePath(fixtureFiles: [fileName: source], generatedFiles: ["SafeDI.swift": code]),
			knownRight: DifferentialValuePath(fixtureFiles: [fileName: source], generatedFiles: ["SafeDI.swift": code]),
			probes: [
				DifferentialValueProbe("PlanLazyCount.leavesBuiltOnDirectPath()"),
				DifferentialValueProbe("PlanLazyCount.leavesBuiltThroughParameter()"),
			],
		)
		guard let comparison = try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete)?.first else { return }
		let result = try comparison.result.get()
		#expect(result.differences.map(\.description) == [])
		// Nothing is built until a reader is: the root, its screen and the screen that one opens build no leaf. Each
		// screen's readers share its one leaf (the last entries are 1 where two readers hold one instance), and the first
		// screen opened again declares a leaf of its own.
		#expect(result.featureDescription == """
		probe PlanLazyCount.leavesBuiltOnDirectPath()
		Array<Int>
		  0: Int 0
		  1: Int 0
		  2: Int 1
		  3: Int 1
		  4: Int 1
		probe PlanLazyCount.leavesBuiltThroughParameter()
		Array<Int>
		  0: Int 0
		  1: Int 0
		  2: Int 0
		  3: Int 1
		  4: Int 1
		  5: Int 2
		  6: Int 1
		  7: Int 0

		""")
	}

	/// A `LazilyInstantiated` declaration's instance is built once, at its first read, where the wrapper is passed
	/// through two functions of a cycle before its reader, and a `LazilyInstantiated` closes that cycle.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsLazilyInstantiatedInstanceOnceAtFirstRead_whenWrapperPassesThroughTwoFunctionsOfCycleLazyWrapperCloses() async throws {
		let source = """
		@Instantiable(isRoot: true)
		public final class PlanLazyRingRoot: Instantiable {
		    public init(s0Builder: Instantiator<PlanLazyRingS0>) {
		        self.s0Builder = s0Builder
		    }

		    @Instantiated public let s0Builder: Instantiator<PlanLazyRingS0>
		}

		@Instantiable
		public final class PlanLazyRingS0: Instantiable {
		    public init(leaf: LazilyInstantiated<PlanLazyRingLeaf>, s1Builder: Instantiator<PlanLazyRingS1>) {
		        self.leaf = leaf
		        self.s1Builder = s1Builder
		    }

		    @Instantiated public let leaf: LazilyInstantiated<PlanLazyRingLeaf>
		    @Instantiated public let s1Builder: Instantiator<PlanLazyRingS1>
		}

		@Instantiable
		public final class PlanLazyRingS1: Instantiable {
		    public init(s2Builder: Instantiator<PlanLazyRingS2>) {
		        self.s2Builder = s2Builder
		    }

		    @Instantiated public let s2Builder: Instantiator<PlanLazyRingS2>
		}

		@Instantiable
		public final class PlanLazyRingS2: Instantiable {
		    public init(readerBuilder: Instantiator<PlanLazyRingReader>, s0: LazilyInstantiated<PlanLazyRingS0>) {
		        self.readerBuilder = readerBuilder
		        self.s0 = s0
		    }

		    @Instantiated public let readerBuilder: Instantiator<PlanLazyRingReader>
		    @Instantiated public let s0: LazilyInstantiated<PlanLazyRingS0>
		}

		@Instantiable
		public final class PlanLazyRingReader: Instantiable {
		    public init(leaf: PlanLazyRingLeaf) {
		        self.leaf = leaf
		    }

		    @Received public let leaf: PlanLazyRingLeaf
		}

		@Instantiable
		public final class PlanLazyRingLeaf: Instantiable {
		    public init() {
		        PlanLazyRing.leavesBuilt += 1
		    }
		}

		public enum PlanLazyRing {
		    nonisolated(unsafe) public static var leavesBuilt = 0

		    /// The leaves built after the root, after each of the three screens of the ring, after each of two readers
		    /// beneath the last, and after the first screen is read from the wrapper that closes the ring; then whether
		    /// the two readers and the first screen hold one leaf, and whether the screen read from the closing wrapper
		    /// holds another.
		    public static func leavesBuiltAroundRing() -> [Int] {
		        leavesBuilt = 0
		        let root = PlanLazyRingRoot()
		        var counts = [leavesBuilt]
		        let s0 = root.s0Builder.instantiate()
		        counts.append(leavesBuilt)
		        let s1 = s0.s1Builder.instantiate()
		        counts.append(leavesBuilt)
		        let s2 = s1.s2Builder.instantiate()
		        counts.append(leavesBuilt)
		        let firstReader = s2.readerBuilder.instantiate()
		        counts.append(leavesBuilt)
		        let secondReader = s2.readerBuilder.instantiate()
		        counts.append(leavesBuilt)
		        let closingS0 = s2.s0.instance
		        counts.append(leavesBuilt)
		        counts.append(firstReader.leaf === secondReader.leaf && firstReader.leaf === s0.leaf.instance ? 1 : 0)
		        counts.append(leavesBuilt)
		        counts.append(closingS0.leaf.instance === s0.leaf.instance ? 1 : 0)
		        counts.append(leavesBuilt)
		        return counts
		    }
		}

		"""
		let fileName = "PlanLazyRing.swift"
		let code = try #require(await Self.generatedCode(ofSource: source, fileName: fileName))
		let graph = DifferentialValueGraph(
			name: "lazy ring",
			feature: DifferentialValuePath(fixtureFiles: [fileName: source], generatedFiles: ["SafeDI.swift": code]),
			knownRight: DifferentialValuePath(fixtureFiles: [fileName: source], generatedFiles: ["SafeDI.swift": code]),
			probes: [DifferentialValueProbe("PlanLazyRing.leavesBuiltAroundRing()")],
		)
		guard let comparison = try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete)?.first else { return }
		let result = try comparison.result.get()
		#expect(result.differences.map(\.description) == [])
		// No screen builds the leaf; the first reader does, the second shares it with the first screen, and reading the
		// screen the closing wrapper holds builds none until that screen's own leaf is read, which is another instance.
		#expect(result.featureDescription == """
		probe PlanLazyRing.leavesBuiltAroundRing()
		Array<Int>
		  0: Int 0
		  1: Int 0
		  2: Int 0
		  3: Int 0
		  4: Int 1
		  5: Int 1
		  6: Int 1
		  7: Int 1
		  8: Int 1
		  9: Int 0
		  10: Int 2

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The code `generate` writes for one fixture file, or `nil` where the tool rejects it.
	private static func generatedCode(ofSource source: String, fileName: String) async -> String? {
		let directory = TestTemporaryDirectory.uniquePath(prefix: "lazy-value-\(fileName)-")
		defer { try? FileManager.default.removeItem(at: directory) }
		do {
			try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
			let fixture = directory.appendingPathComponent(fileName)
			try source.write(to: fixture, atomically: true, encoding: .utf8)
			let csv = directory.appendingPathComponent("sources.csv")
			try fixture.path.write(to: csv, atomically: true, encoding: .utf8)
			let output = directory.appendingPathComponent("SafeDI.swift")
			let tool = try Generate.parse([csv.path, "--combined-output", output.path, "--active-compilation-conditions", "DEBUG"])
			_ = try await tool.generate()
			return try String(contentsOf: output, encoding: .utf8)
		} catch {
			return nil
		}
	}
}
