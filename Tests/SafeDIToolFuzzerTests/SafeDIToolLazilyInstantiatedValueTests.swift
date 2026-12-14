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

	/// A `LazilyInstantiated` declaration's instance is built at its first read where a type on its cycle receives it only
	/// if available and the cycle's function is called with the wrapper, with a constant of the label, and with `nil`:
	/// the function takes the optional wrapper, in the tree and in the mock alike, so building the declaring type builds
	/// no instance, whichever builder reached it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles and runs the generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsLazilyInstantiatedInstanceAtFirstRead_whenOnlyIfAvailableReceiverOnCycleIsAlsoCalledWithConstantAndNil() async throws {
		let source = """
		@Instantiable(isRoot: true, generateMock: true)
		public final class PlanLazyOptionalRoot: Instantiable {
		    public init(hub: PlanLazyOptionalHub, hubBuilder: Instantiator<PlanLazyOptionalHub>) {
		        self.hub = hub
		        self.hubBuilder = hubBuilder
		    }

		    @Instantiated public let hub: PlanLazyOptionalHub
		    @Instantiated public let hubBuilder: Instantiator<PlanLazyOptionalHub>
		}

		@Instantiable
		public final class PlanLazyOptionalHub: Instantiable {
		    public init(readerBuilder: Instantiator<PlanLazyOptionalReader>, providerBuilder: Instantiator<PlanLazyOptionalProvider>) {
		        self.readerBuilder = readerBuilder
		        self.providerBuilder = providerBuilder
		    }

		    @Instantiated public let readerBuilder: Instantiator<PlanLazyOptionalReader>
		    @Instantiated public let providerBuilder: Instantiator<PlanLazyOptionalProvider>
		}

		@Instantiable
		public final class PlanLazyOptionalProvider: Instantiable {
		    public init(readerBuilder: Instantiator<PlanLazyOptionalReader>, leaf: PlanLazyOptionalLeaf) {
		        self.readerBuilder = readerBuilder
		        self.leaf = leaf
		    }

		    @Instantiated public let readerBuilder: Instantiator<PlanLazyOptionalReader>
		    @Instantiated public let leaf: PlanLazyOptionalLeaf
		}

		@Instantiable
		public final class PlanLazyOptionalReader: Instantiable {
		    public init(openerBuilder: Instantiator<PlanLazyOptionalOpener>, leaf: PlanLazyOptionalLeaf?) {
		        self.openerBuilder = openerBuilder
		        self.leaf = leaf
		    }

		    @Instantiated public let openerBuilder: Instantiator<PlanLazyOptionalOpener>
		    @Received(onlyIfAvailable: true) public let leaf: PlanLazyOptionalLeaf?
		}

		@Instantiable
		public final class PlanLazyOptionalOpener: Instantiable {
		    public init(hub: PlanLazyOptionalHub, leaf: LazilyInstantiated<PlanLazyOptionalLeaf>) {
		        self.hub = hub
		        self.leaf = leaf
		    }

		    @Instantiated public let hub: PlanLazyOptionalHub
		    @Instantiated public let leaf: LazilyInstantiated<PlanLazyOptionalLeaf>
		}

		@Instantiable
		public final class PlanLazyOptionalLeaf: Instantiable {
		    public init() {
		        PlanLazyOptional.leavesBuilt += 1
		    }
		}

		public enum PlanLazyOptional {
		    nonisolated(unsafe) public static var leavesBuilt = 0

		    /// The leaves built after the tree's root, after an opener reached through the root's hub, after an opener
		    /// reached through the root's hub builder, and after a reader beneath that opener's hub; then whether that
		    /// reader holds the opener's leaf.
		    public static func leavesBuiltByTree() -> [Int] {
		        leavesBuilt = 0
		        return leavesBuilt(from: PlanLazyOptionalRoot())
		    }

		    /// The same steps from the mock's root.
		    public static func leavesBuiltByMock() -> [Int] {
		        leavesBuilt = 0
		        return leavesBuilt(from: PlanLazyOptionalRoot.mock())
		    }

		    private static func leavesBuilt(from root: PlanLazyOptionalRoot) -> [Int] {
		        var counts = [leavesBuilt]
		        let openerThroughHub = root.hub.readerBuilder.instantiate().openerBuilder.instantiate()
		        counts.append(leavesBuilt)
		        let openerThroughHubBuilder = root.hubBuilder.instantiate().readerBuilder.instantiate().openerBuilder.instantiate()
		        counts.append(leavesBuilt)
		        let reader = openerThroughHubBuilder.hub.readerBuilder.instantiate()
		        counts.append(leavesBuilt)
		        counts.append(reader.leaf === openerThroughHubBuilder.leaf.instance ? 1 : 0)
		        counts.append(leavesBuilt)
		        _ = openerThroughHub
		        return counts
		    }
		}

		"""
		let fileName = "PlanLazyOptional.swift"
		let code = try #require(await Self.generatedCode(ofSource: source, fileName: fileName))
		let graph = DifferentialValueGraph(
			name: "lazy optional",
			feature: DifferentialValuePath(fixtureFiles: [fileName: source], generatedFiles: ["SafeDI.swift": code]),
			knownRight: DifferentialValuePath(fixtureFiles: [fileName: source], generatedFiles: ["SafeDI.swift": code]),
			probes: [
				DifferentialValueProbe("PlanLazyOptional.leavesBuiltByTree()"),
				DifferentialValueProbe("PlanLazyOptional.leavesBuiltByMock()"),
			],
		)
		let comparison = try #require(await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete)?.first)
		let result = try comparison.result.get()
		#expect(result.differences.map(\.description) == [])
		// No opener builds a leaf, whichever builder reached it; the reader beneath the second builds the one leaf it shares
		// with that opener. The tree and the mock build each leaf at the same step. Without the fix the tree reads 0, 1, 2,
		// 2, 1, 2: each opener builds its leaf where it is built, and the mock reads as here.
		#expect(result.featureDescription == """
		probe PlanLazyOptional.leavesBuiltByTree()
		Array<Int>
		  0: Int 0
		  1: Int 0
		  2: Int 0
		  3: Int 1
		  4: Int 1
		  5: Int 1
		probe PlanLazyOptional.leavesBuiltByMock()
		Array<Int>
		  0: Int 0
		  1: Int 0
		  2: Int 0
		  3: Int 1
		  4: Int 1
		  5: Int 1

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles and runs the generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsLazilyInstantiatedInstanceAtFirstRead_whenOnlyIfAvailableReceiverOnCycleIsCalledWithTheWrapperAndOneOtherCaller() async throws {
		// One function builds `Hub` for two callers: the root, which holds a value of `leaf` in the first graph and nothing
		// (`nil`) in the second, and `Opener`, which holds the lazy wrapper. The tree's function takes the wrapper (the
		// optional one beside `nil`), with the text release 2.4.5 writes (the text cells
		// `generate_passesWrapperAlongCycle_whenOnlyIfAvailableReceiveIsAnsweredByLazyWrapperAndByValueAlone` and
		// `generate_passesOptionalWrapperAlongCycle_whenOnlyIfAvailableReceiveIsAnsweredByLazyWrapperAndByNilAlone` in
		// `SafeDIToolLazyCycleOnlyIfAvailableWrapperTests`), and so does the mock's. Both build no leaf where `Opener` is
		// built, and the leaf at the read beneath it.
		var graphs = [DifferentialValueGraph]()
		for (name, source) in [("TwoCallerValue", Self.twoCallerValueSource), ("TwoCallerNil", Self.twoCallerNilSource)] {
			let fileName = "\(name).swift"
			let code = try #require(await Self.generatedCode(ofSource: source, fileName: fileName))
			graphs.append(DifferentialValueGraph(
				name: name,
				feature: DifferentialValuePath(fixtureFiles: [fileName: source], generatedFiles: ["SafeDI.swift": code]),
				knownRight: DifferentialValuePath(fixtureFiles: [fileName: source], generatedFiles: ["SafeDI.swift": code]),
				probes: [DifferentialValueProbe("\(name).leavesBuiltByTree()"), DifferentialValueProbe("\(name).leavesBuiltByMock()")],
			))
		}
		let comparisons = try #require(await DifferentialValueOracle.compare(graphs: graphs, filesToDelete: &filesToDelete))
		let results = try comparisons.map { try $0.result.get() }
		#expect(results.flatMap(\.differences).map(\.description) == [])
		// The root's leaf is the one leaf until the reader beneath the opener reads the opener's; no step before builds one,
		// in the tree and the mock alike.
		#expect(results.map(\.featureDescription) == [
			"""
			probe TwoCallerValue.leavesBuiltByTree()
			Array<Int>
			  0: Int 1
			  1: Int 1
			  2: Int 1
			  3: Int 2
			  4: Int 1
			  5: Int 1
			  6: Int 2
			probe TwoCallerValue.leavesBuiltByMock()
			Array<Int>
			  0: Int 1
			  1: Int 1
			  2: Int 1
			  3: Int 2
			  4: Int 1
			  5: Int 1
			  6: Int 2

			""",
			"""
			probe TwoCallerNil.leavesBuiltByTree()
			Array<Int>
			  0: Int 0
			  1: Int 0
			  2: Int 0
			  3: Int 1
			  4: Int 1
			  5: Int 1
			  6: Int 1
			probe TwoCallerNil.leavesBuiltByMock()
			Array<Int>
			  0: Int 0
			  1: Int 0
			  2: Int 0
			  3: Int 1
			  4: Int 1
			  5: Int 1
			  6: Int 1

			""",
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles and runs the generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsOnTheHeldValueWithoutBuildingAnother_whenCallerOfOnlyIfAvailableReceiverOnCycleHoldsAFinishedValue() async throws {
		// `Provider` holds a finished leaf and calls the function `Opener` calls with its lazy wrapper, so it hands its leaf
		// on wrapped (`LazilyInstantiated<Leaf> { leaf }`): the reader it builds holds the provider's leaf, and neither the
		// reader nor the opener beneath it builds another.
		let fileName = "PlanHeldValue.swift"
		let code = try #require(await Self.generatedCode(ofSource: Self.heldValueSource, fileName: fileName))
		let graph = DifferentialValueGraph(
			name: "held value",
			feature: DifferentialValuePath(fixtureFiles: [fileName: Self.heldValueSource], generatedFiles: ["SafeDI.swift": code]),
			knownRight: DifferentialValuePath(fixtureFiles: [fileName: Self.heldValueSource], generatedFiles: ["SafeDI.swift": code]),
			probes: [DifferentialValueProbe("PlanHeldValue.leavesBuiltByTree()"), DifferentialValueProbe("PlanHeldValue.leavesBuiltByMock()")],
		)
		let comparison = try #require(await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete)?.first)
		let result = try comparison.result.get()
		#expect(result.differences.map(\.description) == [])
		// The provider builds the one leaf; the reader and the opener beneath it build none, and the reader holds that leaf,
		// in the tree and the mock alike.
		#expect(result.featureDescription == """
		probe PlanHeldValue.leavesBuiltByTree()
		Array<Int>
		  0: Int 0
		  1: Int 1
		  2: Int 1
		  3: Int 1
		  4: Int 1
		probe PlanHeldValue.leavesBuiltByMock()
		Array<Int>
		  0: Int 0
		  1: Int 1
		  2: Int 1
		  3: Int 1
		  4: Int 1

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let heldValueSource = """
	@Instantiable(isRoot: true, generateMock: true)
	public final class PlanHeldValueRoot: Instantiable {
	    public init(hub: PlanHeldValueHub, hubBuilder: Instantiator<PlanHeldValueHub>) {
	        self.hub = hub
	        self.hubBuilder = hubBuilder
	    }

	    @Instantiated public let hub: PlanHeldValueHub
	    @Instantiated public let hubBuilder: Instantiator<PlanHeldValueHub>
	}

	@Instantiable
	public final class PlanHeldValueHub: Instantiable {
	    public init(readerBuilder: Instantiator<PlanHeldValueReader>, providerBuilder: Instantiator<PlanHeldValueProvider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }

	    @Instantiated public let readerBuilder: Instantiator<PlanHeldValueReader>
	    @Instantiated public let providerBuilder: Instantiator<PlanHeldValueProvider>
	}

	@Instantiable
	public final class PlanHeldValueProvider: Instantiable {
	    public init(readerBuilder: Instantiator<PlanHeldValueReader>, leaf: PlanHeldValueLeaf) {
	        self.readerBuilder = readerBuilder
	        self.leaf = leaf
	    }

	    @Instantiated public let readerBuilder: Instantiator<PlanHeldValueReader>
	    @Instantiated public let leaf: PlanHeldValueLeaf
	}

	@Instantiable
	public final class PlanHeldValueReader: Instantiable {
	    public init(openerBuilder: Instantiator<PlanHeldValueOpener>, leaf: PlanHeldValueLeaf?) {
	        self.openerBuilder = openerBuilder
	        self.leaf = leaf
	    }

	    @Instantiated public let openerBuilder: Instantiator<PlanHeldValueOpener>
	    @Received(onlyIfAvailable: true) public let leaf: PlanHeldValueLeaf?
	}

	@Instantiable
	public final class PlanHeldValueOpener: Instantiable {
	    public init(hub: PlanHeldValueHub, leaf: LazilyInstantiated<PlanHeldValueLeaf>) {
	        self.hub = hub
	        self.leaf = leaf
	    }

	    @Instantiated public let hub: PlanHeldValueHub
	    @Instantiated public let leaf: LazilyInstantiated<PlanHeldValueLeaf>
	}

	@Instantiable
	public final class PlanHeldValueLeaf: Instantiable {
	    public init() {
	        PlanHeldValue.leavesBuilt += 1
	    }
	}

	public enum PlanHeldValue {
	    nonisolated(unsafe) public static var leavesBuilt = 0

	    /// The leaves built after the tree's root, after a provider built through the root's hub, which holds its leaf, after a
	    /// reader built through that provider, and after an opener beneath that reader; then whether the reader holds the
	    /// provider's leaf.
	    public static func leavesBuiltByTree() -> [Int] {
	        leavesBuilt = 0
	        return leavesBuilt(from: PlanHeldValueRoot())
	    }

	    /// The same steps from the mock's root.
	    public static func leavesBuiltByMock() -> [Int] {
	        leavesBuilt = 0
	        return leavesBuilt(from: PlanHeldValueRoot.mock())
	    }

	    private static func leavesBuilt(from root: PlanHeldValueRoot) -> [Int] {
	        var counts = [leavesBuilt]
	        let provider = root.hub.providerBuilder.instantiate()
	        counts.append(leavesBuilt)
	        let reader = provider.readerBuilder.instantiate()
	        counts.append(leavesBuilt)
	        _ = reader.openerBuilder.instantiate()
	        counts.append(leavesBuilt)
	        counts.append(reader.leaf === provider.leaf ? 1 : 0)
	        return counts
	    }
	}
	"""

	private static let twoCallerValueSource = """
	@Instantiable(isRoot: true, generateMock: true)
	public final class TwoCallerValueRoot: Instantiable {
	    public init(leaf: TwoCallerValueLeaf, hub: TwoCallerValueHub) {
	        self.leaf = leaf
	        self.hub = hub
	    }

	    @Instantiated public let leaf: TwoCallerValueLeaf
	    @Instantiated public let hub: TwoCallerValueHub
	}

	@Instantiable
	public final class TwoCallerValueHub: Instantiable {
	    public init(readerBuilder: Instantiator<TwoCallerValueReader>) {
	        self.readerBuilder = readerBuilder
	    }

	    @Instantiated public let readerBuilder: Instantiator<TwoCallerValueReader>
	}

	@Instantiable
	public final class TwoCallerValueReader: Instantiable {
	    public init(openerBuilder: Instantiator<TwoCallerValueOpener>, leaf: TwoCallerValueLeaf?) {
	        self.openerBuilder = openerBuilder
	        self.leaf = leaf
	    }

	    @Instantiated public let openerBuilder: Instantiator<TwoCallerValueOpener>
	    @Received(onlyIfAvailable: true) public let leaf: TwoCallerValueLeaf?
	}

	@Instantiable
	public final class TwoCallerValueOpener: Instantiable {
	    public init(hub: TwoCallerValueHub, leaf: LazilyInstantiated<TwoCallerValueLeaf>) {
	        self.hub = hub
	        self.leaf = leaf
	    }

	    @Instantiated public let hub: TwoCallerValueHub
	    @Instantiated public let leaf: LazilyInstantiated<TwoCallerValueLeaf>
	}

	@Instantiable
	public final class TwoCallerValueLeaf: Instantiable {
	    public init() {
	        TwoCallerValue.leavesBuilt += 1
	    }
	}

	public enum TwoCallerValue {
	    nonisolated(unsafe) public static var leavesBuilt = 0

	    /// The leaves built after the root, after the reader the root's hub builds, after an opener beneath it, and after
	    /// the reader that opener's hub builds; then whether the first reader holds the root's leaf, and whether the second
	    /// holds the opener's leaf, and the leaves built after that read.
	    public static func leavesBuiltByTree() -> [Int] {
	        leavesBuilt = 0
	        return leavesBuilt(from: TwoCallerValueRoot())
	    }

	    /// The same steps from the mock's root.
	    public static func leavesBuiltByMock() -> [Int] {
	        leavesBuilt = 0
	        return leavesBuilt(from: TwoCallerValueRoot.mock())
	    }

	    private static func leavesBuilt(from root: TwoCallerValueRoot) -> [Int] {
	        var counts = [leavesBuilt]
	        let reader = root.hub.readerBuilder.instantiate()
	        counts.append(leavesBuilt)
	        let opener = reader.openerBuilder.instantiate()
	        counts.append(leavesBuilt)
	        let openerReader = opener.hub.readerBuilder.instantiate()
	        counts.append(leavesBuilt)
	        counts.append(reader.leaf === root.leaf ? 1 : 0)
	        counts.append(openerReader.leaf === opener.leaf.instance ? 1 : 0)
	        counts.append(leavesBuilt)
	        return counts
	    }
	}
	"""

	private static let twoCallerNilSource = """
	@Instantiable(isRoot: true, generateMock: true)
	public final class TwoCallerNilRoot: Instantiable {
	    public init(hub: TwoCallerNilHub) {
	        self.hub = hub
	    }

	    @Instantiated public let hub: TwoCallerNilHub
	}

	@Instantiable
	public final class TwoCallerNilHub: Instantiable {
	    public init(readerBuilder: Instantiator<TwoCallerNilReader>) {
	        self.readerBuilder = readerBuilder
	    }

	    @Instantiated public let readerBuilder: Instantiator<TwoCallerNilReader>
	}

	@Instantiable
	public final class TwoCallerNilReader: Instantiable {
	    public init(openerBuilder: Instantiator<TwoCallerNilOpener>, leaf: TwoCallerNilLeaf?) {
	        self.openerBuilder = openerBuilder
	        self.leaf = leaf
	    }

	    @Instantiated public let openerBuilder: Instantiator<TwoCallerNilOpener>
	    @Received(onlyIfAvailable: true) public let leaf: TwoCallerNilLeaf?
	}

	@Instantiable
	public final class TwoCallerNilOpener: Instantiable {
	    public init(hub: TwoCallerNilHub, leaf: LazilyInstantiated<TwoCallerNilLeaf>) {
	        self.hub = hub
	        self.leaf = leaf
	    }

	    @Instantiated public let hub: TwoCallerNilHub
	    @Instantiated public let leaf: LazilyInstantiated<TwoCallerNilLeaf>
	}

	@Instantiable
	public final class TwoCallerNilLeaf: Instantiable {
	    public init() {
	        TwoCallerNil.leavesBuilt += 1
	    }
	}

	public enum TwoCallerNil {
	    nonisolated(unsafe) public static var leavesBuilt = 0

	    /// The leaves built after the root, after the reader the root's hub builds, after an opener beneath it, and after
	    /// the reader that opener's hub builds; then whether the first reader holds `nil`, and whether the second
	    /// holds the opener's leaf, and the leaves built after that read.
	    public static func leavesBuiltByTree() -> [Int] {
	        leavesBuilt = 0
	        return leavesBuilt(from: TwoCallerNilRoot())
	    }

	    /// The same steps from the mock's root.
	    public static func leavesBuiltByMock() -> [Int] {
	        leavesBuilt = 0
	        return leavesBuilt(from: TwoCallerNilRoot.mock())
	    }

	    private static func leavesBuilt(from root: TwoCallerNilRoot) -> [Int] {
	        var counts = [leavesBuilt]
	        let reader = root.hub.readerBuilder.instantiate()
	        counts.append(leavesBuilt)
	        let opener = reader.openerBuilder.instantiate()
	        counts.append(leavesBuilt)
	        let openerReader = opener.hub.readerBuilder.instantiate()
	        counts.append(leavesBuilt)
	        counts.append(reader.leaf == nil ? 1 : 0)
	        counts.append(openerReader.leaf === opener.leaf.instance ? 1 : 0)
	        counts.append(leavesBuilt)
	        return counts
	    }
	}
	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `twoCallerValueSource`, on 2026-12-13.
	/// What release 2.4.5's `SafeDITool generate` wrote for `twoCallerNilSource`, on 2026-12-13.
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
