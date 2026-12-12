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

/// An internal mock root whose tree holds a loop of builders, laid out from the node records of its world
/// (`NodeRecords+Loops.swift`): each member's function begins by making again the members its tree receives, a loop the
/// root declares whose members are handed nothing keeps the walk's bytes, a loop at a level below it hands its members
/// the level's configuration (approved difference 16), and the values equal the walk's with an override at every member.
struct SafeDIToolNodeRecordsMockLoopTests: ~Copyable {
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

	/// A loop the mock root declares whose members are handed nothing keeps the walk's bytes.
	@Test
	mutating func mock_laysOutLoopAsTheWalkWritesIt_whenRootDeclaresLoopOfPlainBuilders() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: Instantiator<A>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == walkOutput.mockFiles["Root+SafeDIMock.swift"])
	}

	/// The loop of `mock_makesMemberAgainWithNoOverride_whenLevelOnCycleLeavesMemberOutOfItsConfiguration`, whose member
	/// `B` takes a default with a side effect into its configuration. The loop's home is `Holder`, not the mock root, so the
	/// `A` that `Holder` makes again with no override rebinds `B` with `Holder`'s own field, as 2.4.5 reads the one default
	/// `Holder`'s configuration made, and no configuration is made again: the records lay the root out, and each probe's
	/// count of defaults evaluated is 2.4.5's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLoopMemberTakesDefaultValuedParameterIntoItsConfiguration() async throws {
		let fixture = [
			"A.swift": """
			@Instantiable(generateMock: true)
			public final class A: Instantiable {
			    public init(holderBuilder: Instantiator<Holder>, bBuilder: Instantiator<B>?) {
			        self.holderBuilder = holderBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let holderBuilder: Instantiator<Holder>
			    @Received(onlyIfAvailable: true) let bBuilder: Instantiator<B>?
			}
			""",
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {
			        self.aBuilder = aBuilder
			        self.stamp = stamp
			    }
			    @Received let aBuilder: Instantiator<A>
			    let stamp: Stamp
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let paths = [
			".holderBuilder.instantiate().bBuilder.instantiate()",
			".holderBuilder.instantiate().aBuilder.instantiate().bBuilder!.instantiate()",
			".holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate()",
			".holderBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().aBuilder.instantiate().bBuilder!.instantiate()",
		]
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: paths.flatMap { path in
				[
					DifferentialValueProbe(name: "holderBuilder.bBuilder.stamp reaches \(path)", expression: "{ let given = Stamp(); return A.mock(safeDIOverrides: .init(holderBuilder: .init(bBuilder: .init(stamp: given))))\(path).stamp === given }()"),
					DifferentialValueProbe(name: "defaults evaluated by \(path)", expression: "{ let before = DefaultCount.value; _ = A.mock()\(path); return DefaultCount.value - before }()"),
				]
			},
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// 2.4.5 evaluates `B`'s default once, when `mock()` makes `Holder`'s configuration, and every `B` reads it.
		#expect(description == """
		probe holderBuilder.bBuilder.stamp reaches .holderBuilder.instantiate().bBuilder.instantiate()
		Bool true
		probe defaults evaluated by .holderBuilder.instantiate().bBuilder.instantiate()
		Int 1
		probe holderBuilder.bBuilder.stamp reaches .holderBuilder.instantiate().aBuilder.instantiate().bBuilder!.instantiate()
		Bool true
		probe defaults evaluated by .holderBuilder.instantiate().aBuilder.instantiate().bBuilder!.instantiate()
		Int 1
		probe holderBuilder.bBuilder.stamp reaches .holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate()
		Bool true
		probe defaults evaluated by .holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate()
		Int 1
		probe holderBuilder.bBuilder.stamp reaches .holderBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().aBuilder.instantiate().bBuilder!.instantiate()
		Bool true
		probe defaults evaluated by .holderBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().aBuilder.instantiate().bBuilder!.instantiate()
		Int 1

		""")
	}

	/// `A` and `B` form a loop that `Root`, its home level, and `C` both build, and `A` receives `B` only if available, so
	/// a configuration leaves `B` out and the records make the loop's configurations again. `Root`'s own default is a
	/// parameter of `mock()`, evaluated once per call as the walk evaluates it, so it keeps no walk: the records lay the
	/// root out, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenRootLevelLeavingMemberOutTakesDefaultWithSideEffect() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp: Sendable {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Instantiated let bBuilder: SendableInstantiator<B>
			    let stamp: Stamp
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(bBuilder: SendableInstantiator<B>?, cBuilder: SendableInstantiator<C>, stamp: Stamp = Stamp()) {
			        self.bBuilder = bBuilder
			        self.cBuilder = cBuilder
			        self.stamp = stamp
			    }
			    @Received(onlyIfAvailable: true) let bBuilder: SendableInstantiator<B>?
			    @Instantiated let cBuilder: SendableInstantiator<C>
			    let stamp: Stamp
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {
			        self.aBuilder = aBuilder
			        self.stamp = stamp
			    }
			    @Received let aBuilder: SendableInstantiator<A>
			    let stamp: Stamp
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable, @unchecked Sendable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Instantiated let bBuilder: SendableInstantiator<B>
			    let stamp: Stamp
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				"Root.mock()",
				"Root.mock().aBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()",
				"Root.mock().bBuilder.instantiate().aBuilder.instantiate().cBuilder.instantiate()",
				"Root.mock(stamp: Stamp()).aBuilder.instantiate()",
			].map { DifferentialValueProbe(name: "defaults evaluated by \($0)", expression: "{ let before = DefaultCount.value; _ = \($0); return DefaultCount.value - before }()") },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A loop of `@Sendable` builders whose configurations leave out the edges from `B` back to `A` and `Root`, where every
	/// member takes a `Sendable` default with a side effect. A configuration `@Sendable`-typed stores such a field as a
	/// closure each construction calls, so a configuration the records make again evaluates the default no more often
	/// than the walk's: the records lay the root out, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLoopLeavingMemberOutTakesSendableDefaultWithSideEffect() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp: Sendable {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(aBuilder: SendableInstantiator<A>, stamp: Stamp = Stamp()) {
			        self.aBuilder = aBuilder
			        self.stamp = stamp
			    }
			    @Received let aBuilder: SendableInstantiator<A>
			    let stamp: Stamp
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(rootBuilder: SendableInstantiator<Root>?, bBuilder: SendableInstantiator<B>, stamp: Stamp = Stamp()) {
			        self.rootBuilder = rootBuilder
			        self.bBuilder = bBuilder
			        self.stamp = stamp
			    }
			    @Received(onlyIfAvailable: true) let rootBuilder: SendableInstantiator<Root>?
			    @Instantiated let bBuilder: SendableInstantiator<B>
			    let stamp: Stamp
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(aBuilder: SendableInstantiator<A>, rootBuilder: SendableInstantiator<Root>, stamp: Stamp = Stamp()) {
			        self.aBuilder = aBuilder
			        self.rootBuilder = rootBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Instantiated let rootBuilder: SendableInstantiator<Root>
			    let stamp: Stamp
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				"Root.mock()",
				"Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()",
				"Root.mock().aBuilder.instantiate().bBuilder.instantiate().rootBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()",
				"Root.mock(safeDIOverrides: .init(aBuilder: .init(stamp: Stamp()))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()",
			].map { DifferentialValueProbe(name: "defaults evaluated by \($0)", expression: "{ let before = DefaultCount.value; _ = \($0); return DefaultCount.value - before }()") },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A loop of plain builders whose home is the mock root, where `B`, a level of another type, leaves out the edges back
	/// to `A` and `Root`, and every member takes a default with a side effect. `B` hands `mock()`'s own field for the
	/// member it leaves out, the configuration the walk's cycle closes on, rather than one made again, so no default is
	/// evaluated again: the records lay the root out, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLevelLeavesOutMemberOfLoopWhoseHomeIsMockRoot() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {
			        self.aBuilder = aBuilder
			        self.stamp = stamp
			    }
			    @Received let aBuilder: Instantiator<A>
			    let stamp: Stamp
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(rootBuilder: Instantiator<Root>?, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {
			        self.rootBuilder = rootBuilder
			        self.bBuilder = bBuilder
			        self.stamp = stamp
			    }
			    @Received(onlyIfAvailable: true) let rootBuilder: Instantiator<Root>?
			    @Instantiated let bBuilder: Instantiator<B>
			    let stamp: Stamp
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>, rootBuilder: Instantiator<Root>, stamp: Stamp = Stamp()) {
			        self.aBuilder = aBuilder
			        self.rootBuilder = rootBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let rootBuilder: Instantiator<Root>
			    let stamp: Stamp
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				"Root.mock()",
				"Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()",
				"Root.mock().aBuilder.instantiate().bBuilder.instantiate().rootBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()",
				"Root.mock(safeDIOverrides: .init(aBuilder: .init(stamp: Stamp()))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()",
			].map { DifferentialValueProbe(name: "defaults evaluated by \($0)", expression: "{ let before = DefaultCount.value; _ = \($0); return DefaultCount.value - before }()") },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// The declarations the walks from the mock root that avoid a place of a member of its loop reach
	/// (`GenerationWork.Step.findingMockLoopLevelsBeneathEveryPlace`), in the loop of
	/// `mock_laysOutLoopFromNodeRecords_whenLevelLeavesOutMemberOfLoopWhoseHomeIsMockRoot` with `leafCount` leaves the
	/// root builds beside it, where `A` receives `rootBuilder` always: the mock root then builds `Root` beside `A`, two
	/// members of the loop, so the root keeps its level and is the loop's home. The same three walks run whatever the
	/// leaves, and each reaches every leaf, so the work grows by the number of walks for each leaf added, as linearly as
	/// the world does.
	@Test(arguments: [1, 4, 16])
	mutating func mock_walksWorldOncePerLeftOutMemberAsked_whenLevelLeavesOutMemberOfLoopWhoseHomeIsMockRoot(leafCount: Int) async throws {
		let leaves = (0..<leafCount).map { "Leaf\($0)" }
		var fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, \(leaves.map { "child\($0): \($0)" }.joined(separator: ", ")), stamp: Stamp = Stamp()) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: Instantiator<A>
			\(leaves.map { "    @Instantiated let child\($0): \($0)" }.joined(separator: "\n"))
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(rootBuilder: Instantiator<Root>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let rootBuilder: Instantiator<Root>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>, rootBuilder: Instantiator<Root>, stamp: Stamp = Stamp()) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let rootBuilder: Instantiator<Root>
			}
			""",
			"Stamp.swift": """
			public final class Stamp {
			    public init() {}
			}
			""",
		]
		for leaf in leaves {
			fixture["\(leaf).swift"] = """
			@Instantiable
			public final class \(leaf): Instantiable {
			    public init() {}
			}
			"""
		}
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		let (_, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
		continuation.finish()
		var walks = [Int]()
		for await counted in stream where counted.step == .findingMockLoopLevelsBeneathEveryPlace {
			walks.append(counted.elementCount)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		// Each walk reaches the root, its leaves and the `Root` it builds for `A`'s `rootBuilder`, never `A`, the only place
		// of `aBuilder`, nor `B` beneath it: once where the world's loop levels are found, and once for each of `A` and `B`
		// asked whether its loop refuses nothing.
		#expect(walks == Array(repeating: leafCount + 2, count: 3))
	}

	/// A loop of plain builders whose home is `T0`, not the mock root `T2`, which receives `t8Builder` only if available
	/// and which `T0` makes again leaving out its edge back to `T0`, where every member takes a `Sendable` default with a
	/// side effect. `T2` made again with no override rebinds `T1` with `T0`'s own field, not left out, so no configuration
	/// is made again where the walk makes none: the records lay the root out, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLevelLeavesOutMemberOfLoopWhoseHomeIsNotMockRoot() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp: Sendable {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
			"Root.swift": """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t7Builder: Instantiator<T2>, t8Builder: Instantiator<T1>) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t7Builder: Instantiator<T2>
			    @Instantiated let t8Builder: Instantiator<T1>
			}
			""",
			"T0.swift": """
			@Instantiable
			public final class T0: Instantiable {
			    public init(t7Builder: Instantiator<T2>, t8Builder: Instantiator<T1>, stamp: Stamp = Stamp()) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			        self.stamp = stamp
			    }
			    @Instantiated let t7Builder: Instantiator<T2>
			    @Instantiated let t8Builder: Instantiator<T1>
			    let stamp: Stamp
			}
			""",
			"T1.swift": """
			@Instantiable
			public final class T1: Instantiable {
			    public init(t7Builder: Instantiator<T2>, stamp: Stamp = Stamp()) {
			        self.t7Builder = t7Builder
			        self.stamp = stamp
			    }
			    @Received let t7Builder: Instantiator<T2>
			    let stamp: Stamp
			}
			""",
			"T2.swift": """
			@Instantiable(generateMock: true)
			public final class T2: Instantiable {
			    public init(t8Builder: Instantiator<T1>?, t9Builder: Instantiator<T0>, stamp: Stamp = Stamp()) {
			        self.t8Builder = t8Builder
			        self.t9Builder = t9Builder
			        self.stamp = stamp
			    }
			    @Received(onlyIfAvailable: true) let t8Builder: Instantiator<T1>?
			    @Instantiated let t9Builder: Instantiator<T0>
			    let stamp: Stamp
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let paths = [
			".t9Builder.instantiate()",
			".t9Builder.instantiate().t7Builder.instantiate().t8Builder?.instantiate()",
			".t9Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate()",
			".t9Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate()",
		]
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: paths.flatMap { path in
				[
					DifferentialValueProbe(name: "t9Builder.t8Builder.stamp reaches \(path)", expression: "{ let given = Stamp(); let built = T2.mock(safeDIOverrides: .init(t9Builder: .init(t8Builder: .init(stamp: given))))\(path); return (built as AnyObject?).map { ($0 as? T1)?.stamp === given } ?? nil }()"),
					DifferentialValueProbe(name: "defaults evaluated by \(path)", expression: "{ let before = DefaultCount.value; _ = T2.mock()\(path); return DefaultCount.value - before }()"),
				]
			},
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A loop of builders whose home is the mock root `Root`, where `Screen` enters `Flow`, a level of another type, left
	/// out: `Screen` receives `peerBuilder` only if available and leaves `flowBuilder` out of its configuration. Each member
	/// `Flow` makes hands the level `nil` rather than a value made of the fields of `Flow`'s configuration, which would make
	/// that configuration and the defaults of each configuration in it before the members, where 2.4.5 makes none: the
	/// stamp each probe's value takes is made as many defaults after `mock()` begins as 2.4.5's (value kit, both modes).
	@Test
	mutating func mock_makesNoConfigurationOfLevelBeforeItsMembers_whenLevelOfAnotherTypeIsEnteredLeftOutBeneathMockRootHome() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp {
			    public init() {
			        DefaultCount.value += 1
			        serial = DefaultCount.value
			    }
			    public let serial: Int
			}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, peerBuilder: Instantiator<Peer>, stamp: Stamp = Stamp()) {
			        self.screenBuilder = screenBuilder
			        self.peerBuilder = peerBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    @Instantiated let peerBuilder: Instantiator<Peer>
			    let stamp: Stamp
			}
			""",
			"Screen.swift": """
			@Instantiable
			public final class Screen: Instantiable {
			    public init(peerBuilder: Instantiator<Peer>?, flowBuilder: Instantiator<Flow>, stamp: Stamp = Stamp()) {
			        self.peerBuilder = peerBuilder
			        self.flowBuilder = flowBuilder
			        self.stamp = stamp
			    }
			    @Received(onlyIfAvailable: true) let peerBuilder: Instantiator<Peer>?
			    @Instantiated let flowBuilder: Instantiator<Flow>
			    let stamp: Stamp
			}
			""",
			"Flow.swift": """
			@Instantiable
			public final class Flow: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, peerBuilder: Instantiator<Peer>, stamp: Stamp = Stamp()) {
			        self.screenBuilder = screenBuilder
			        self.peerBuilder = peerBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    @Instantiated let peerBuilder: Instantiator<Peer>
			    let stamp: Stamp
			}
			""",
			"Peer.swift": """
			@Instantiable
			public final class Peer: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, stamp: Stamp = Stamp()) {
			        self.screenBuilder = screenBuilder
			        self.stamp = stamp
			    }
			    @Received let screenBuilder: Instantiator<Screen>
			    let stamp: Stamp
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let paths = [
			".screenBuilder.instantiate().flowBuilder.instantiate()",
			".screenBuilder.instantiate().flowBuilder.instantiate().peerBuilder.instantiate()",
			".screenBuilder.instantiate().flowBuilder.instantiate().screenBuilder.instantiate()",
			".screenBuilder.instantiate().flowBuilder.instantiate().peerBuilder.instantiate().screenBuilder.instantiate().flowBuilder.instantiate()",
		]
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: paths.map { path in
				DifferentialValueProbe(name: "defaults made by the stamp of \(path)", expression: "{ let before = DefaultCount.value; return Root.mock()\(path).stamp.serial - before }()")
			},
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// Making `Flow`'s configuration in each member's call beneath it would make three defaults more before the stamp of
		// each member `Flow` makes: 8 and 9.
		#expect(description == """
		probe defaults made by the stamp of .screenBuilder.instantiate().flowBuilder.instantiate()
		Int 4
		probe defaults made by the stamp of .screenBuilder.instantiate().flowBuilder.instantiate().peerBuilder.instantiate()
		Int 5
		probe defaults made by the stamp of .screenBuilder.instantiate().flowBuilder.instantiate().screenBuilder.instantiate()
		Int 2
		probe defaults made by the stamp of .screenBuilder.instantiate().flowBuilder.instantiate().peerBuilder.instantiate().screenBuilder.instantiate().flowBuilder.instantiate()
		Int 6

		""")
	}

	/// A loop of plain builders whose home is the mock root `T7`, where `T9`, built by the root itself, leaves out its edge
	/// back to `T7`, and every member takes a default with a side effect. No place of `t7Builder` is above `T9`, since `T7`
	/// is the root's own type, so `T8`, which `T9` builds beside that edge, makes `T7` again from the field `T9` hands, as
	/// 2.4.5 makes it with no override beneath `T9`'s own edge. That field is `nil`, so `T7` is entered left out and no
	/// configuration is made on each call, where 2.4.5 makes none: each probe's count of defaults evaluated is 2.4.5's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLevelLeavingMemberOutIsBuiltBesideEveryPlaceOfIt() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
			"T7.swift": """
			@Instantiable(generateMock: true)
			public final class T7: Instantiable {
			    public init(t8Builder: Instantiator<T8>, t9Builder: Instantiator<T9>, stamp: Stamp = Stamp()) {
			        self.t8Builder = t8Builder
			        self.t9Builder = t9Builder
			        self.stamp = stamp
			    }
			    @Received let t8Builder: Instantiator<T8>
			    @Instantiated let t9Builder: Instantiator<T9>
			    let stamp: Stamp
			}
			""",
			"T8.swift": """
			@Instantiable
			public final class T8: Instantiable {
			    public init(t7Builder: Instantiator<T7>, stamp: Stamp = Stamp()) {
			        self.t7Builder = t7Builder
			        self.stamp = stamp
			    }
			    @Received let t7Builder: Instantiator<T7>
			    let stamp: Stamp
			}
			""",
			"T9.swift": """
			@Instantiable
			public final class T9: Instantiable {
			    public init(t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>, stamp: Stamp = Stamp()) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			        self.stamp = stamp
			    }
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			    let stamp: Stamp
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let paths = [
			".t9Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate()",
			".t9Builder.instantiate().t7Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate()",
			".t9Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate()",
			".t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate()",
		]
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: paths.map { path in
				DifferentialValueProbe(name: "defaults evaluated by \(path)", expression: "{ let before = DefaultCount.value; _ = T7.mock()\(path); return DefaultCount.value - before }()")
			},
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// 2.4.5 evaluates seven defaults when `mock()` makes its overrides, and one more for each `T7` made with no override.
		#expect(description == """
		probe defaults evaluated by .t9Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate()
		Int 8
		probe defaults evaluated by .t9Builder.instantiate().t7Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate()
		Int 9
		probe defaults evaluated by .t9Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate()
		Int 8
		probe defaults evaluated by .t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate()
		Int 7

		""")
	}

	/// A loop of plain builders, `T1` making itself again, whose home is the mock root `T0`, where `T3`, which the root's
	/// `T2` builds, leaves out its edge to `T1`, and every type takes a default with a side effect. No place of
	/// `t1Builder` is above `T3`, but `T3` is of the type of every child `T1` builds beside its own loop: beneath `T3`,
	/// `T1` is made with no override, and the `T3` it makes again finds `T3`'s own place the nearest of its type and reads
	/// its configuration, as 2.4.5 reads the nearest configuration of `T3`'s type there. So no configuration made beneath
	/// the edge is read, and each probe's count of defaults evaluated is 2.4.5's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLevelLeavingMemberOutIsOfTypeOfEveryChildOfMember() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
			"T0.swift": """
			@Instantiable(generateMock: true)
			public final class T0: Instantiable {
			    public init(t2: T2, t1Builder: Instantiator<T1>, stamp: Stamp = Stamp()) {
			        self.t2 = t2
			        self.t1Builder = t1Builder
			        self.stamp = stamp
			    }
			    @Instantiated let t2: T2
			    @Instantiated let t1Builder: Instantiator<T1>
			    let stamp: Stamp
			}
			""",
			"T1.swift": """
			@Instantiable
			public final class T1: Instantiable {
			    public init(t3Builder: Instantiator<T3>, t1Builder: Instantiator<T1>, stamp: Stamp = Stamp()) {
			        self.t3Builder = t3Builder
			        self.t1Builder = t1Builder
			        self.stamp = stamp
			    }
			    @Instantiated let t3Builder: Instantiator<T3>
			    @Received let t1Builder: Instantiator<T1>
			    let stamp: Stamp
			}
			""",
			"T2.swift": """
			@Instantiable
			public final class T2: Instantiable {
			    public init(t3: T3, stamp: Stamp = Stamp()) {
			        self.t3 = t3
			        self.stamp = stamp
			    }
			    @Instantiated let t3: T3
			    let stamp: Stamp
			}
			""",
			"T3.swift": """
			@Instantiable
			public final class T3: Instantiable {
			    public init(t1Builder: Instantiator<T1>, stamp: Stamp = Stamp()) {
			        self.t1Builder = t1Builder
			        self.stamp = stamp
			    }
			    @Instantiated let t1Builder: Instantiator<T1>
			    let stamp: Stamp
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let paths = [
			".t2.t3.t1Builder.instantiate()",
			".t2.t3.t1Builder.instantiate().t3Builder.instantiate()",
			".t2.t3.t1Builder.instantiate().t3Builder.instantiate().t1Builder.instantiate().t1Builder.instantiate()",
			".t1Builder.instantiate().t3Builder.instantiate().t1Builder.instantiate()",
		]
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: paths.flatMap { path in
				[
					DifferentialValueProbe(name: "defaults evaluated by \(path)", expression: "{ let before = DefaultCount.value; _ = T0.mock()\(path); return DefaultCount.value - before }()"),
					DifferentialValueProbe(name: "t2.t3.stamp reaches \(path)", expression: "{ let given = Stamp(); return T0.mock(safeDIOverrides: .init(t2: .init(t3: .init(stamp: given))))\(path).stamp === given }()"),
				]
			},
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// 2.4.5 evaluates five defaults when `mock()` makes its overrides, and one more for each `T1` made with no override.
		#expect(description == """
		probe defaults evaluated by .t2.t3.t1Builder.instantiate()
		Int 6
		probe t2.t3.stamp reaches .t2.t3.t1Builder.instantiate()
		Bool false
		probe defaults evaluated by .t2.t3.t1Builder.instantiate().t3Builder.instantiate()
		Int 6
		probe t2.t3.stamp reaches .t2.t3.t1Builder.instantiate().t3Builder.instantiate()
		Bool true
		probe defaults evaluated by .t2.t3.t1Builder.instantiate().t3Builder.instantiate().t1Builder.instantiate().t1Builder.instantiate()
		Int 8
		probe t2.t3.stamp reaches .t2.t3.t1Builder.instantiate().t3Builder.instantiate().t1Builder.instantiate().t1Builder.instantiate()
		Bool false
		probe defaults evaluated by .t1Builder.instantiate().t3Builder.instantiate().t1Builder.instantiate()
		Int 5
		probe t2.t3.stamp reaches .t1Builder.instantiate().t3Builder.instantiate().t1Builder.instantiate()
		Bool false

		""")
	}

	/// A loop of `@Sendable` builders whose home is the mock root `T7`, where `T9`, which the root builds, leaves out its
	/// edge back to `T7`, and `T8` and `T9` take a `Sendable` default with a side effect. Beneath `T9`, `T7` is made again
	/// with no override, entered left out, but the `T8` it makes again is configured by `T9`'s own field, as the walk's
	/// copy of `T7` nested in `T9`'s function calls the function of `T8` that reads `T9`'s field: an override of that
	/// field reaches it, as 2.4.5's mock applies it. The walk's values are not the known-right ones here: it gives that
	/// `T8` its own default too, so the values are pinned to 2.4.5's.
	@Test
	mutating func mock_handsLevelsFieldToMemberMadeAgainBeneathMemberLeftOut_whenLoopOfSendableBuildersTakesDefaultWithSideEffect() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp: Sendable {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
			"T7.swift": """
			@Instantiable(generateMock: true)
			public final class T7: Instantiable, @unchecked Sendable {
			    public init(t8Builder: SendableInstantiator<T8>, t9Builder: SendableInstantiator<T9>) {
			        self.t8Builder = t8Builder
			        self.t9Builder = t9Builder
			    }
			    @Received let t8Builder: SendableInstantiator<T8>
			    @Instantiated let t9Builder: SendableInstantiator<T9>
			}
			""",
			"T8.swift": """
			@Instantiable
			public final class T8: Instantiable, @unchecked Sendable {
			    public init(t7Builder: SendableInstantiator<T7>, stamp: Stamp = Stamp()) {
			        self.t7Builder = t7Builder
			        self.stamp = stamp
			    }
			    @Received let t7Builder: SendableInstantiator<T7>
			    let stamp: Stamp
			}
			""",
			"T9.swift": """
			@Instantiable
			public final class T9: Instantiable, @unchecked Sendable {
			    public init(t7Builder: SendableInstantiator<T7>, t8Builder: SendableInstantiator<T8>, stamp: Stamp = Stamp()) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			        self.stamp = stamp
			    }
			    @Instantiated let t7Builder: SendableInstantiator<T7>
			    @Instantiated let t8Builder: SendableInstantiator<T8>
			    let stamp: Stamp
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let paths = [
			".t9Builder.instantiate().t7Builder.instantiate().t8Builder.instantiate()",
			".t9Builder.instantiate().t8Builder.instantiate()",
			".t9Builder.instantiate().t7Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate()",
			".t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t7Builder.instantiate().t8Builder.instantiate()",
		]
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: paths.flatMap { path in
				[
					DifferentialValueProbe(name: "t9Builder.t8Builder.stamp reaches \(path)", expression: "{ let given = Stamp(); return T7.mock(safeDIOverrides: .init(t9Builder: .init(t8Builder: .init(stamp: given))))\(path).stamp === given }()"),
					DifferentialValueProbe(name: "defaults evaluated by \(path)", expression: "{ let before = DefaultCount.value; _ = T7.mock()\(path); return DefaultCount.value - before }()"),
				]
			},
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// 2.4.5 hands `T9`'s field to the `T8` made beneath the `T7` that `T9` makes again: the first probe is `true`.
		#expect(description == """
		probe t9Builder.t8Builder.stamp reaches .t9Builder.instantiate().t7Builder.instantiate().t8Builder.instantiate()
		Bool true
		probe defaults evaluated by .t9Builder.instantiate().t7Builder.instantiate().t8Builder.instantiate()
		Int 2
		probe t9Builder.t8Builder.stamp reaches .t9Builder.instantiate().t8Builder.instantiate()
		Bool true
		probe defaults evaluated by .t9Builder.instantiate().t8Builder.instantiate()
		Int 2
		probe t9Builder.t8Builder.stamp reaches .t9Builder.instantiate().t7Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate()
		Bool true
		probe defaults evaluated by .t9Builder.instantiate().t7Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate()
		Int 4
		probe t9Builder.t8Builder.stamp reaches .t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t7Builder.instantiate().t8Builder.instantiate()
		Bool false
		probe defaults evaluated by .t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t7Builder.instantiate().t8Builder.instantiate()
		Int 3

		""")
	}

	/// The loop of `mock_laysOutLoopFromNodeRecords_whenLoopLeavingMemberOutTakesSendableDefaultWithSideEffect`, whose
	/// members take default-valued parameters whose defaults are literals of standard library value types, one an
	/// `@autoclosure`'s, and `nil`. The records make again the configurations of the members `B` leaves out, whose defaults
	/// are each read as a literal that makes the same value on every evaluation (`defaultValueIsTheSameOnEveryEvaluation(of:)`),
	/// so the records lay the root out, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLoopMemberTakesParametersWhoseDefaultsAreLiterals() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(aBuilder: SendableInstantiator<A>, isEnabled: Bool = false, note: String? = nil) {
			        self.aBuilder = aBuilder
			        self.isEnabled = isEnabled
			        self.note = note
			    }
			    @Received let aBuilder: SendableInstantiator<A>
			    let isEnabled: Bool
			    let note: String?
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable, @unchecked Sendable {
			    public init(rootBuilder: SendableInstantiator<Root>?, bBuilder: SendableInstantiator<B>, title: String = "default", count: Int = -1, ratio: Double = 0.5) {
			        self.rootBuilder = rootBuilder
			        self.bBuilder = bBuilder
			        self.title = title
			        self.count = count
			        self.ratio = ratio
			    }
			    @Received(onlyIfAvailable: true) let rootBuilder: SendableInstantiator<Root>?
			    @Instantiated let bBuilder: SendableInstantiator<B>
			    let title: String
			    let count: Int
			    let ratio: Double
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable, @unchecked Sendable {
			    public init(aBuilder: SendableInstantiator<A>, rootBuilder: SendableInstantiator<Root>, isEnabled: Bool = true, scale: Float = -2, pollInterval: @autoclosure @escaping () -> Int = 3) {
			        self.aBuilder = aBuilder
			        self.rootBuilder = rootBuilder
			        self.isEnabled = isEnabled
			        self.scale = scale
			        self.pollInterval = pollInterval()
			    }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Instantiated let rootBuilder: SendableInstantiator<Root>
			    let isEnabled: Bool
			    let scale: Float
			    let pollInterval: Int
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().rootBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A public mock whose own type a member it builds receives, so the mock's builder is a loop that makes only itself
	/// again, and both types take a default-valued parameter whose default has a side effect. A public mock's configuration
	/// leaves such a field `nil`, and every construction evaluates the default, in the walk as in the records, so the records
	/// lay the root out, and each call evaluates as many defaults as the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenPublicMocksLoopMemberTakesDefaultEvaluatedOnEveryConstruction() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp {
			    public init() {
			        DefaultCount.value += 1
			        serial = DefaultCount.value
			    }

			    public let serial: Int
			}
			""",
			"Node.swift": """
			@Instantiable(generateMock: .public)
			public final class Node: Instantiable {
			    public init(part: Part, stamp: Stamp = Stamp()) {
			        self.part = part
			        self.stamp = stamp
			    }

			    @Instantiated public let part: Part
			    public let stamp: Stamp
			}
			""",
			"Part.swift": """
			@Instantiable
			public final class Part: Instantiable {
			    public init(nodeBuilder: Instantiator<Node>, stamp: Stamp = Stamp()) {
			        self.nodeBuilder = nodeBuilder
			        self.stamp = stamp
			    }

			    @Received public let nodeBuilder: Instantiator<Node>
			    public let stamp: Stamp
			}
			""",
			"Root.swift": """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(nodeBuilder: Instantiator<Node>) {
			        self.nodeBuilder = nodeBuilder
			    }

			    @Instantiated public let nodeBuilder: Instantiator<Node>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				"Node.mock()",
				"Node.mock().part.nodeBuilder.instantiate()",
				"Node.mock().part.nodeBuilder.instantiate().part.nodeBuilder.instantiate()",
				"Node.mock(safeDIOverrides: .init(part: .init(stamp: Stamp()))).part.nodeBuilder.instantiate().part",
				"Node.mock(safeDIOverrides: .init(nodeBuilder: .init(stamp: Stamp()))).part.nodeBuilder.instantiate().part.nodeBuilder.instantiate()",
			].map { DifferentialValueProbe(name: "defaults evaluated by \($0)", expression: "{ let before = DefaultCount.value; _ = \($0); return DefaultCount.value - before }()") },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A loop of builders that makes only `A` again, which two levels of different types build, the mock root and `Holder`,
	/// and whose member takes a default-valued parameter whose default has a side effect. Neither level leaves the member
	/// out, so every configuration the records hand it is one the walk makes too, read whole from its level's, and each
	/// default runs as often as in the walk: the records lay the root out, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLevelsOfTwoTypesHandMemberTakingDefaultWithSideEffect() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, holder: Holder) {
			        self.aBuilder = aBuilder
			        self.holder = holder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let holder: Holder
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {
			        self.aBuilder = aBuilder
			        self.stamp = stamp
			    }
			    @Received let aBuilder: Instantiator<A>
			    let stamp: Stamp
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				"Root.mock()",
				"Root.mock().aBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()",
				"Root.mock().holder.aBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()",
			].map { DifferentialValueProbe(name: "defaults evaluated by \($0)", expression: "{ let before = DefaultCount.value; _ = \($0); return DefaultCount.value - before }()") } + [
				"Root.mock().aBuilder",
				"Root.mock().holder.aBuilder",
			].map { DifferentialValueProbe(name: "one stamp on every lap of \($0)", expression: "{ let a = \($0).instantiate(); return a.stamp === a.aBuilder.instantiate().aBuilder.instantiate().stamp }()") },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A loop of builders, `A` and `B`, that two levels of different types build, the mock root and `Level`, where only the
	/// root takes a default-valued parameter whose default has a side effect. Every level hands the members a value of the
	/// root's overrides type made of their fields, whose other fields take their defaults on every call, but the root's own
	/// parameter is one `mock()` takes, evaluated once, and no field takes such a default: the records lay the root out,
	/// and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLevelsOfTwoTypesBuildLoopAndOnlyRootTakesDefaultWithSideEffect() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, level: Level, stamp: Stamp = Stamp()) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.level = level
			        self.stamp = stamp
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			    @Instantiated let level: Level
			    let stamp: Stamp
			}
			""",
			"Level.swift": """
			@Instantiable
			public final class Level: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }
			    @Received let bBuilder: Instantiator<B>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }
			    @Received let aBuilder: Instantiator<A>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				"Root.mock()",
				"Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()",
				"Root.mock().level.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()",
			].map { DifferentialValueProbe(name: "defaults evaluated by \($0)", expression: "{ let before = DefaultCount.value; _ = \($0); return DefaultCount.value - before }()") },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A loop whose home level, `Level`, is built only beneath an edge its builder's configuration leaves out: `Page`'s
	/// configuration holds no field of `lazyLevel`, so 2.4.5's walk builds `Level`, and every member it makes, with no
	/// override, evaluating each default once per construction. The loop's members take `Level`'s overrides optionally,
	/// `nil` where `Level` was entered left out, so no configuration of `Level` is made, whose defaults would be evaluated
	/// again, and a member made again from `nil` is built with no override: the records lay the root out, and each call
	/// beneath `Level` evaluates the defaults 2.4.5 evaluates there. The walk's mock is laid out from the same records here,
	/// so the counts are pinned rather than compared with it.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLoopsHomeLevelIsBuiltOnlyBeneathEdgeLeftOutOfItsBuildersConfiguration() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp {
			    public init() {
			        DefaultCount.value += 1
			        serial = DefaultCount.value
			    }

			    public let serial: Int
			}
			""",
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(panelBuilder: Instantiator<Panel>, stamp: Stamp = Stamp()) {
			        self.panelBuilder = panelBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let panelBuilder: Instantiator<Panel>
			    let stamp: Stamp
			}
			""",
			"Panel.swift": """
			@Instantiable
			public final class Panel: Instantiable {
			    public init(pageBuilder: Instantiator<Page>, stamp: Stamp = Stamp()) {
			        self.pageBuilder = pageBuilder
			        self.stamp = stamp
			    }
			    @Received let pageBuilder: Instantiator<Page>
			    let stamp: Stamp
			}
			""",
			"Page.swift": """
			@Instantiable
			public final class Page: Instantiable {
			    public init(lazyLevel: LazilyInstantiated<Level>, screenBuilder: Instantiator<Screen>?, stamp: Stamp = Stamp()) {
			        self.lazyLevel = lazyLevel
			        self.screenBuilder = screenBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let lazyLevel: LazilyInstantiated<Level>
			    @Received(onlyIfAvailable: true) let screenBuilder: Instantiator<Screen>?
			    let stamp: Stamp
			}
			""",
			"Level.swift": """
			@Instantiable
			public final class Level: Instantiable {
			    public init(pageBuilder: Instantiator<Page>, screenBuilder: Instantiator<Screen>, stamp: Stamp = Stamp()) {
			        self.pageBuilder = pageBuilder
			        self.screenBuilder = screenBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let pageBuilder: Instantiator<Page>
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    let stamp: Stamp
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let level = "Screen.mock().panelBuilder.instantiate().pageBuilder.instantiate().lazyLevel.instance"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				"screenBuilder.instantiate().panelBuilder.instantiate().pageBuilder.instantiate()",
				"pageBuilder.instantiate().lazyLevel.instance.screenBuilder.instantiate()",
				"screenBuilder.instantiate()",
				"pageBuilder.instantiate()",
			].map { DifferentialValueProbe(name: "defaults evaluated by \($0)", expression: "{ let level = \(level); let before = DefaultCount.value; _ = level.\($0); return DefaultCount.value - before }()") },
			filesToDelete: &filesToDelete,
		)
		// 2.4.5 evaluates the defaults of no configuration of `Level`, which it never makes: each member built beneath the
		// left-out `Level` evaluates its own default alone, once per construction.
		if compileVerificationIsEnabled {
			#expect(description == """
			probe defaults evaluated by screenBuilder.instantiate().panelBuilder.instantiate().pageBuilder.instantiate()
			Int 2
			probe defaults evaluated by pageBuilder.instantiate().lazyLevel.instance.screenBuilder.instantiate()
			Int 2
			probe defaults evaluated by screenBuilder.instantiate()
			Int 1
			probe defaults evaluated by pageBuilder.instantiate()
			Int 0

			""")
		}
	}

	/// The loop of `mock_laysOutLoopFromNodeRecords_whenLevelsOfTwoTypesBuildLoopAndOnlyRootTakesDefaultWithSideEffect`
	/// with `@Sendable` builders, beside the root's child `Extra`, which takes a default-valued parameter whose default has a
	/// side effect. A loop of `@Sendable` members is handed a struct of the members' fields alone at every level, never a
	/// value of the root's overrides type whose `extra` field would take its default on every call: the records lay the
	/// root out, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLevelsOfTwoTypesBuildLoopOfSendableBuildersBesideChildTakingDefaultWithSideEffect() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, level: Level, extra: Extra) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.level = level
			        self.extra = extra
			    }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Instantiated let bBuilder: SendableInstantiator<B>
			    @Instantiated let level: Level
			    @Instantiated let extra: Extra
			}
			""",
			"Extra.swift": """
			@Instantiable
			public final class Extra: Instantiable {
			    public init(stamp: Stamp = Stamp()) {
			        self.stamp = stamp
			    }
			    let stamp: Stamp
			}
			""",
			"Level.swift": """
			@Instantiable
			public final class Level: Instantiable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Instantiated let bBuilder: SendableInstantiator<B>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable, Sendable {
			    public init(bBuilder: SendableInstantiator<B>) {
			        self.bBuilder = bBuilder
			    }
			    @Received let bBuilder: SendableInstantiator<B>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable, Sendable {
			    public init(aBuilder: SendableInstantiator<A>) {
			        self.aBuilder = aBuilder
			    }
			    @Received let aBuilder: SendableInstantiator<A>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				"Root.mock()",
				"Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()",
				"Root.mock().level.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()",
			].map { DifferentialValueProbe(name: "defaults evaluated by \($0)", expression: "{ let before = DefaultCount.value; _ = \($0); return DefaultCount.value - before }()") },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// The loop of `mock_laysOutLoopFromNodeRecords_whenLevelsOfTwoTypesBuildLoopAndOnlyRootTakesDefaultWithSideEffect`
	/// beside the root's child `Extra`, which takes a default-valued parameter whose default has a side effect. A value of
	/// the root's overrides type made of the members' fields would make `extra`'s configuration again with its default on
	/// every call, where the walk evaluates it once, so the loop's plain members are handed a struct of their fields alone,
	/// as `@Sendable` members are: the records lay the root out, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLevelsOfTwoTypesBuildLoopOfPlainBuildersBesideChildTakingDefaultWithSideEffect() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, level: Level, extra: Extra) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.level = level
			        self.extra = extra
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			    @Instantiated let level: Level
			    @Instantiated let extra: Extra
			}
			""",
			"Extra.swift": """
			@Instantiable
			public final class Extra: Instantiable {
			    public init(stamp: Stamp = Stamp()) {
			        self.stamp = stamp
			    }
			    let stamp: Stamp
			}
			""",
			"Level.swift": """
			@Instantiable
			public final class Level: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }
			    @Received let bBuilder: Instantiator<B>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }
			    @Received let aBuilder: Instantiator<A>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				"Root.mock()",
				"Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()",
				"Root.mock().level.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()",
			].map { DifferentialValueProbe(name: "defaults evaluated by \($0)", expression: "{ let before = DefaultCount.value; _ = \($0); return DefaultCount.value - before }()") },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A loop of builders that makes only `A` again, where `A`'s function also builds `B`, which builds an `A` that closes a
	/// cycle on it and takes `aBuilder` as a cycle parameter. The mock root binds `aBuilder` around `A`'s function, which
	/// cannot hand the function its own wrapper, and no `_received` function makes it again first, so `A`'s function makes
	/// itself again before it builds `B`, as the walk does: the records lay the root out, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenMemberMakesItselfAgainBeforeCallThatTakesIt() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(a: A) {
			        self.a = a
			    }
			    @Instantiated public let a: A
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			    }
			    @Instantiated public let bBuilder: Instantiator<B>
			    @Received public let aBuilder: Instantiator<A>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(a: A) {
			        self.a = a
			    }
			    @Instantiated public let a: A
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().a.aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().a.aBuilder.instantiate().bBuilder.instantiate().a.aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().a.bBuilder.instantiate().a.aBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// The mock root alone builds `aBuilder` and `bBuilder`, a loop of `@Sendable` builders whose members take no level: each
	/// makes the other again. `A` builds itself again through `C` under another label, a cycle of the mock, so `A`'s function
	/// takes the places the mock entered, and `B`'s function, which makes `A` again, hands them on: the root's override of
	/// `aBuilder`, entered beneath the places entered above it, as the walk makes `A` again there.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenMemberOnlyRootBuildsTakesPlacesEnteredAndMateMakesItAgain() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable, Sendable {
			    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>) {
			        self.bBuilder = bBuilder
			        self.cBuilder = cBuilder
			    }
			    @Received public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let cBuilder: SendableInstantiator<C>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable, Sendable {
			    public init(aBuilder: SendableInstantiator<A>) {
			        self.aBuilder = aBuilder
			    }
			    @Received public let aBuilder: SendableInstantiator<A>
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable, Sendable {
			    public init(innerABuilder: SendableInstantiator<A>) {
			        self.innerABuilder = innerABuilder
			    }
			    @Instantiated public let innerABuilder: SendableInstantiator<A>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().bBuilder.instantiate().aBuilder.instantiate().cBuilder.instantiate().innerABuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().cBuilder.instantiate().innerABuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().cBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A loop of `@Sendable` builders whose level `C` builds `A`, which closes a cycle on the mock root, beside the member `B`
	/// it builds as a member of the loop. The struct `C` hands the loop's members holds, for `A`, which `C` leaves out, the
	/// configuration the walk hands `A`'s function there: the records lay the root out, and its values equal the walk's.
	@Test
	mutating func mock_buildsTheWalksValues_whenLevelLeavesOutSendableMemberOfLoopItBuilds() async throws {
		let fixture = [
			"A.swift": """
			@Instantiable(generateMock: true)
			public final class A: Instantiable, Sendable {
			    public init(bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>) {
			        self.bBuilder = bBuilder
			        self.cBuilder = cBuilder
			    }
			    @Received public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let cBuilder: SendableInstantiator<C>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable, Sendable {
			    public init(aBuilder: SendableInstantiator<A>?) {
			        self.aBuilder = aBuilder
			        marker = "built"
			    }
			    public init(aBuilder: SendableInstantiator<A>?, marker: String) {
			        self.aBuilder = aBuilder
			        self.marker = marker
			    }
			    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?
			    public let marker: String
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable, Sendable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("A.mock()"),
				DifferentialValueProbe("A.mock().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe("A.mock().cBuilder.instantiate().aBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("A.mock().bBuilder.instantiate().aBuilder?.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "the level's member overridden", expression: "A.mock(safeDIOverrides: .init(cBuilder: .init(bBuilder: { B(aBuilder: $0, marker: \"cB\") }))).cBuilder.instantiate().bBuilder.instantiate().marker"),
				DifferentialValueProbe(name: "the level's member overridden, beneath the member left out", expression: "A.mock(safeDIOverrides: .init(cBuilder: .init(bBuilder: { B(aBuilder: $0, marker: \"cB\") }))).cBuilder.instantiate().aBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().marker"),
				DifferentialValueProbe(name: "the level's member overridden, beneath the member's mate", expression: "A.mock(safeDIOverrides: .init(cBuilder: .init(bBuilder: { B(aBuilder: $0, marker: \"cB\") }))).cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().cBuilder.instantiate().bBuilder.instantiate().marker"),
				DifferentialValueProbe(name: "the level's member overridden, beneath the member's mate, its mate", expression: "A.mock(safeDIOverrides: .init(cBuilder: .init(bBuilder: { B(aBuilder: $0, marker: \"cB\") }))).cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().marker"),
				DifferentialValueProbe(name: "the level's member overridden, two laps beneath the member left out", expression: "A.mock(safeDIOverrides: .init(cBuilder: .init(bBuilder: { B(aBuilder: $0, marker: \"cB\") }))).cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().bBuilder.instantiate().aBuilder?.instantiate().cBuilder.instantiate().bBuilder.instantiate().marker"),
				DifferentialValueProbe(name: "the root's member overridden, beneath the member left out", expression: "A.mock(safeDIOverrides: .init(bBuilder: { B(aBuilder: $0, marker: \"b\") })).cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().marker"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// `A` is on the cycle through `B`'s `SendableInstantiator`, whose component also holds `B`'s cycle through `C`, which
	/// passes no `Sendable` wrapper. The mock root `Root` builds `A` outside every `@Sendable` function, where the world
	/// cannot tell whether a cycle closing on `A` from inside `B`'s `@Sendable` function makes `A`'s builder function
	/// `@Sendable`, and `A` instantiates an `Engine` nothing fulfills. The walk also meets `A` inside `B`'s `@Sendable`
	/// function, so `mock()` takes `engine` `@Sendable` on every path, as 2.4.5's does, and the world names the root.
	@Test
	mutating func mock_takesSendableFlatParameter_whenTypeOnMixedSendableCycleReachedOutsideSendableFunctionInstantiatesUnfulfilledDependency() async throws {
		let fixture = [
			"Engine.swift": """
			public final class Engine {}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: SendableInstantiator<B>, engine: Engine) {
			        self.bBuilder = bBuilder
			        self.engine = engine
			    }
			    @Instantiated let bBuilder: SendableInstantiator<B>
			    @Instantiated let engine: Engine
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>, cBuilder: Instantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let cBuilder: Instantiator<C>
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder
		            )
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        engine: @autoclosure @escaping @Sendable () -> Engine,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_engine = engine
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let engine = __safeDI_engine()
		            let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.bBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, engine) } else { A(bBuilder: bBuilder, engine: engine) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))
		            }
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.cBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, cBuilder) } else { B(aBuilder: aBuilder, cBuilder: cBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_cBuilder(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(3, B.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder) } else { C(bBuilder: bBuilder) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder))
		        }
		        return Root(aBuilder: aBuilder)
		    }
		}
		#endif
		""")
	}

	/// `A` is on the cycle through `B`'s `SendableInstantiator`, whose component also holds `B`'s cycle through `C`, which
	/// passes no `Sendable` wrapper, and instantiates only if available a `Token` nothing fulfills. The mock root `Root`
	/// builds `A` outside every `@Sendable` function, but the cycle that closes on `A` from inside `B`'s `@Sendable` function
	/// makes `A`'s one builder function `@Sendable` on every path, so `token` is bound to `nil` inside it and `mock()` takes
	/// no override of it, as 2.4.5's does.
	@Test
	mutating func mock_bindsUnfulfilledOnlyIfAvailableDependencyToNilWithoutOverride_whenTypeOnMixedSendableCycleIsMadeSendableByClosingCallOnEveryPath() async throws {
		let fixture = [
			"Token.swift": """
			public final class Token {}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: SendableInstantiator<B>, token: Token?) {
			        self.bBuilder = bBuilder
			        self.token = token
			    }
			    @Instantiated let bBuilder: SendableInstantiator<B>
			    @Instantiated(onlyIfAvailable: true) let token: Token?
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>, cBuilder: Instantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let cBuilder: Instantiator<C>
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder
		            )
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.bBuilder, nearestOfType: true)) }
		            let token: Token? = nil
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, token) } else { A(bBuilder: bBuilder, token: token) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration()))
		            }
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.cBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, cBuilder) } else { B(aBuilder: aBuilder, cBuilder: cBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_cBuilder(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(3, B.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder) } else { C(bBuilder: bBuilder) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder))
		        }
		        return Root(aBuilder: aBuilder)
		    }
		}
		#endif
		""")
	}

	/// `A` and `S` are on a cycle passing no `Sendable` wrapper, in a component that also holds `S`'s cycle through `B`'s
	/// `SendableInstantiator`, and `A` instantiates a `Token` nothing fulfills, which `mock()` takes as a flat parameter. The
	/// mock root builds `A` outside every `@Sendable` function, a visit the world cannot place inside or outside one, but
	/// the walk also visits `A` inside `B`'s `@Sendable` function, so the parameter is `@Sendable` either way and the world
	/// names the root, as 2.4.5's tree does.
	@Test
	mutating func mock_takesSendableFlatParameter_whenTypeOnMixedSendableCycleBuiltOutsideSendableFunctionInstantiatesDependencyNothingFulfills() async throws {
		let fixture = [
			"Token.swift": """
			public final class Token {}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, sBuilder: Instantiator<S>) {
			        self.aBuilder = aBuilder
			        self.sBuilder = sBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let sBuilder: Instantiator<S>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(sBuilder: Instantiator<S>, token: Token) {
			        self.sBuilder = sBuilder
			        self.token = token
			    }
			    @Instantiated let sBuilder: Instantiator<S>
			    @Instantiated let token: Token
			}
			""",
			"S.swift": """
			@Instantiable
			public final class S: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: SendableInstantiator<B>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(sBuilder: Instantiator<S>) {
			        self.sBuilder = sBuilder
			    }
			    @Instantiated let sBuilder: Instantiator<S>
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            sBuilder: S.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder,
		                sBuilder: sBuilder
		            )
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        var sBuilder: S.SafeDIMockConfiguration { __safeDI_storage.sBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                aBuilder: A.SafeDIMockConfiguration,
		                sBuilder: S.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		                self.sBuilder = sBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		            let sBuilder: S.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        token: @autoclosure @escaping @Sendable () -> Token,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_token = token
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let token = __safeDI_token()
		            let sBuilder = Instantiator<S> { __safeDI_sBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.sBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(sBuilder, token) } else { A(sBuilder: sBuilder, token: token) }
		        }
		        @Sendable nonisolated func __safeDI_sBuilder(__safeDI_entered: __safeDI_Entered<S.SafeDIMockConfiguration>) -> S {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration())) }
		            let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.bBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { S(aBuilder: aBuilder, bBuilder: bBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let sBuilder = Instantiator<S> { __safeDI_sBuilder(__safeDI_entered: __safeDI_entered.entering(1, S.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(sBuilder) } else { B(sBuilder: sBuilder) }
		        }
		        let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder)) }
		        let sBuilder = Instantiator<S> { __safeDI_sBuilder(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.sBuilder)) }
		        return Root(aBuilder: aBuilder, sBuilder: sBuilder)
		    }
		}
		#endif
		""")
	}

	/// `A` and `S` are on a cycle passing no `Sendable` wrapper, in a component that also holds `S`’s cycle through `B`’s
	/// `SendableInstantiator`, and `A` instantiates `token` only if available, which nothing fulfills. The mock root builds
	/// `A` first and `S` second, outside every `@Sendable` function, and the world cannot tell whether a path builds `A`
	/// outside one, so its names take an override of `token`. The layout builds every `A` in `A`’s `@Sendable` builder
	/// function, which binds `token` to `nil`, so no body reads the override and `mock()` takes none, as 2.4.5’s does.
	@Test
	mutating func mock_takesNoOverrideOfUnavailableDependency_whenRootBuildsTypeOfMixedSendableCycleBeforeTypeThatClosesItsCycle() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.mixedSendableCycleFixture(rootChildren: ["A", "S"]), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            sBuilder: S.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder,
		                sBuilder: sBuilder
		            )
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        var sBuilder: S.SafeDIMockConfiguration { __safeDI_storage.sBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                aBuilder: A.SafeDIMockConfiguration,
		                sBuilder: S.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		                self.sBuilder = sBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		            let sBuilder: S.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let sBuilder = Instantiator<S> { __safeDI_sBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.sBuilder)) }
		            let token: Token? = nil
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(sBuilder, token) } else { A(sBuilder: sBuilder, token: token) }
		        }
		        @Sendable nonisolated func __safeDI_sBuilder(__safeDI_entered: __safeDI_Entered<S.SafeDIMockConfiguration>) -> S {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration())) }
		            let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.bBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { S(aBuilder: aBuilder, bBuilder: bBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let sBuilder = Instantiator<S> { __safeDI_sBuilder(__safeDI_entered: __safeDI_entered.entering(1, S.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(sBuilder) } else { B(sBuilder: sBuilder) }
		        }
		        let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder)) }
		        let sBuilder = Instantiator<S> { __safeDI_sBuilder(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.sBuilder)) }
		        return Root(aBuilder: aBuilder, sBuilder: sBuilder)
		    }
		}
		#endif
		""")
	}

	/// The graph above, with the mock root building `S` first and `A` second: `mock()` takes no override of `token` either.
	@Test
	mutating func mock_takesNoOverrideOfUnavailableDependency_whenRootBuildsTypeThatClosesCycleBeforeTypeOfMixedSendableCycle() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.mixedSendableCycleFixture(rootChildren: ["S", "A"]), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            sBuilder: S.SafeDIMockConfiguration = .init(),
		            aBuilder: A.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                sBuilder: sBuilder,
		                aBuilder: aBuilder
		            )
		        }

		        var sBuilder: S.SafeDIMockConfiguration { __safeDI_storage.sBuilder }
		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                sBuilder: S.SafeDIMockConfiguration,
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.sBuilder = sBuilder
		                self.aBuilder = aBuilder
		            }

		            let sBuilder: S.SafeDIMockConfiguration
		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_sBuilder(__safeDI_entered: __safeDI_Entered<S.SafeDIMockConfiguration>) -> S {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration())) }
		            let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.bBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { S(aBuilder: aBuilder, bBuilder: bBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let sBuilder = Instantiator<S> { __safeDI_sBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.sBuilder)) }
		            let token: Token? = nil
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(sBuilder, token) } else { A(sBuilder: sBuilder, token: token) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let sBuilder = Instantiator<S> { __safeDI_sBuilder(__safeDI_entered: __safeDI_entered.entering(0, S.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(sBuilder) } else { B(sBuilder: sBuilder) }
		        }
		        let sBuilder = Instantiator<S> { __safeDI_sBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.sBuilder)) }
		        let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.aBuilder)) }
		        return Root(sBuilder: sBuilder, aBuilder: aBuilder)
		    }
		}
		#endif
		""")
	}

	/// The graph of
	/// `mock_takesNoOverrideOfUnavailableDependency_whenRootBuildsTypeOfMixedSendableCycleBeforeTypeThatClosesItsCycle`,
	/// with `A` instantiating a `Gadget` only if available too, which nothing fulfills either. The world’s names take an
	/// override of each, no body reads either, and `mock()` takes neither.
	@Test
	mutating func mock_takesNoOverrideOfEitherUnavailableDependency_whenTypeOfMixedSendableCycleBindsTwoThatNoBodyReads() async throws {
		var fixture = Self.mixedSendableCycleFixture(rootChildren: ["A", "S"])
		fixture["Gadget.swift"] = "public final class Gadget {}"
		fixture["A.swift"] = """
		@Instantiable
		public final class A: Instantiable {
		    public init(sBuilder: Instantiator<S>, token: Token?, gadget: Gadget?) {
		        self.sBuilder = sBuilder
		        self.token = token
		        self.gadget = gadget
		    }
		    @Instantiated let sBuilder: Instantiator<S>
		    @Instantiated(onlyIfAvailable: true) let token: Token?
		    @Instantiated(onlyIfAvailable: true) let gadget: Gadget?
		}
		"""
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            sBuilder: S.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder,
		                sBuilder: sBuilder
		            )
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        var sBuilder: S.SafeDIMockConfiguration { __safeDI_storage.sBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                aBuilder: A.SafeDIMockConfiguration,
		                sBuilder: S.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		                self.sBuilder = sBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		            let sBuilder: S.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let sBuilder = Instantiator<S> { __safeDI_sBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.sBuilder)) }
		            let token: Token? = nil
		            let gadget: Gadget? = nil
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(sBuilder, token, gadget) } else { A(sBuilder: sBuilder, token: token, gadget: gadget) }
		        }
		        @Sendable nonisolated func __safeDI_sBuilder(__safeDI_entered: __safeDI_Entered<S.SafeDIMockConfiguration>) -> S {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration())) }
		            let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.bBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { S(aBuilder: aBuilder, bBuilder: bBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let sBuilder = Instantiator<S> { __safeDI_sBuilder(__safeDI_entered: __safeDI_entered.entering(1, S.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(sBuilder) } else { B(sBuilder: sBuilder) }
		        }
		        let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder)) }
		        let sBuilder = Instantiator<S> { __safeDI_sBuilder(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.sBuilder)) }
		        return Root(aBuilder: aBuilder, sBuilder: sBuilder)
		    }
		}
		#endif
		""")
	}

	/// The root builds `A`, `S` and `B` of the graph above in each of the six orders: whether the root is generated never
	/// depends on the order of its children, so every order generates a mock that compiles.
	@Test
	mutating func mock_generatesInEveryOrderOfRootsChildren_whenRootBuildsEveryTypeOfMixedSendableCycleWhereOneBindsUnavailableDependency() async throws {
		var outputs = [String?]()
		for rootChildren in Self.permutations(of: ["A", "S", "B"]) {
			let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.mixedSendableCycleFixture(rootChildren: rootChildren), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			outputs.append(output.mockFiles["Root+SafeDIMock.swift"])
		}
		#expect(outputs.count == 6)
		#expect(outputs.allSatisfy { $0 != nil })
	}

	/// `D` and `B` build each other, `B` through a `SendableInstantiator`, and `D` builds `C`, which builds `C` and `D` again
	/// and instantiates `token` only if available, which nothing fulfills. The world cannot tell whether a path builds `C`
	/// outside every `@Sendable` function; the layout builds the `C` the root’s `D` reaches in plain builder functions, which
	/// read the override `mock()` takes of `token`, and every other inside `@Sendable` ones, which bind it to `nil`. So
	/// `mock()` takes the override, defaulting to `nil`, and every `C` a plain function builds is handed the token it is set to.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideOfUnavailableDependencyToEveryTypeBuiltOutsideSendableFunction_whenWorldCannotTellWhetherPathBuildsTypeOutsideOne() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.mixedSendableCycleReadingOverrideFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let set = "Root.mock(safeDIOverrides: .init(token: Token(marker: \"set\")))"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: Self.mixedSendableCycleReadingOverrideFixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "root's C", expression: "\(set).dBuilder.instantiate().cBuilder.instantiate().token?.marker"),
				DifferentialValueProbe(name: "C's C", expression: "\(set).dBuilder.instantiate().cBuilder.instantiate().cBuilder.instantiate().token?.marker"),
				DifferentialValueProbe(name: "C's D's C", expression: "\(set).dBuilder.instantiate().cBuilder.instantiate().dBuilder.instantiate().cBuilder.instantiate().token?.marker"),
				DifferentialValueProbe(name: "B's C", expression: "\(set).bBuilder.instantiate().dBuilder.instantiate().cBuilder.instantiate().token?.marker"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe root's C
		String "set"
		probe C's C
		String "set"
		probe C's D's C
		String "set"
		probe B's C
		nil

		""")
	}

	/// The graph above, called as a caller written for 2.4.5’s mock, which took no override of `token`, calls it: naming every
	/// override that mock took, in its order. The override of `token` defaults to `nil`, so the call compiles.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesCallWrittenForMockWithoutOverride_whenMockTakesOverrideOfUnavailableDependencyOnlyUncertainVisitNames() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.mixedSendableCycleReadingOverrideFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: Self.mixedSendableCycleReadingOverrideFixture, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe(name: "2.4.5's call", expression: "Root.mock(safeDIOverrides: .init(bBuilder: .init(), dBuilder: .init())).dBuilder.instantiate().cBuilder.instantiate().token?.marker")],
			filesToDelete: &filesToDelete,
		)
		guard let description else { return }
		#expect(description == """
		probe 2.4.5's call
		nil

		""")
	}

	/// The root builds `B` itself, outside every `@Sendable` function, and `B` instantiates `token` only if available, which
	/// nothing fulfills; `D` builds `B` too, and `E` builds `B` in its `SendableInstantiator`. `D`’s function is decorated
	/// `@Sendable` only because `C`, which `E`’s closing call makes `@Sendable`, calls it, so a first layout of the views
	/// joined the root’s `B` with `D`’s and bound both to `nil`. The layout reads its views again keyed by whether each is
	/// inside a decorated function: the root’s `B` reads the override `mock()` takes of `token`, and `D`’s binds `nil`, as
	/// 2.4.5’s do.
	@Test
	mutating func mock_readsOverrideOnlyOutsideSendableFunctions_whenRootBuildsTypeThatFunctionDecoratedForItsCallsBuildsToo() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.rootBuildsTypeLayoutBuildsInSendableFunctionFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            bBuilder: ((Token?) -> B)? = nil,
		            cBuilder: C.SafeDIMockConfiguration = .init(),
		            token: Token? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder,
		                bBuilder: bBuilder,
		                cBuilder: cBuilder
		            )
		            self.token = token
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        var bBuilder: ((Token?) -> B)? { __safeDI_storage.bBuilder }
		        var cBuilder: C.SafeDIMockConfiguration { __safeDI_storage.cBuilder }
		        let token: Token?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: A.SafeDIMockConfiguration,
		                bBuilder: ((Token?) -> B)?,
		                cBuilder: C.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		                self.bBuilder = bBuilder
		                self.cBuilder = cBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		            let bBuilder: ((Token?) -> B)?
		            let cBuilder: C.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let token: Token? = safeDIOverrides.token
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let eBuilder = Instantiator<E> { __safeDI_eBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.eBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(eBuilder) } else { A(eBuilder: eBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_eBuilder(__safeDI_entered: __safeDI_Entered<E.SafeDIMockConfiguration>) -> E {
		            let __safeDI_bBuilder__safeDIBuilder = __safeDI_entered.configuration.bBuilder
		            let bBuilder = SendableInstantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_bBuilder__safeDIBuilder)
		            }
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.cBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, cBuilder) } else { E(bBuilder: bBuilder, cBuilder: cBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_cBuilder(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, A.SafeDIMockConfiguration())) }
		            let dBuilder = Instantiator<D> { __safeDI_dBuilder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.dBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, dBuilder) } else { C(aBuilder: aBuilder, dBuilder: dBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_dBuilder(__safeDI_entered: __safeDI_Entered<D.SafeDIMockConfiguration>) -> D {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder_(safeDIOverrides: __safeDI_entered.configuration.bBuilder)
		            }
		            let eBuilder = SendableInstantiator<E> { __safeDI_eBuilder_(__safeDI_entered: __safeDI_entered.entering(4, E.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, eBuilder) } else { D(bBuilder: bBuilder, eBuilder: eBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_eBuilder_(__safeDI_entered: __safeDI_Entered<E.SafeDIMockConfiguration>) -> E {
		            let __safeDI_bBuilder__safeDIBuilder = __safeDI_entered.configuration.bBuilder
		            let bBuilder = SendableInstantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_bBuilder__safeDIBuilder)
		            }
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.cBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, cBuilder) } else { E(bBuilder: bBuilder, cBuilder: cBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(safeDIOverrides: (@Sendable (Token?) -> B)?) -> B {
		            let token: Token? = nil
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(token) } else { B(token: token) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder_(safeDIOverrides: ((Token?) -> B)?) -> B {
		            let token: Token? = nil
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(token) } else { B(token: token) }
		        }
		        let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.aBuilder)) }
		        func __safeDI_bBuilder__(safeDIOverrides: ((Token?) -> B)?) -> B {
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(token) } else { B(token: token) }
		        }
		        let bBuilder = Instantiator<B> {
		            __safeDI_bBuilder__(safeDIOverrides: safeDIOverrides.bBuilder)
		        }
		        let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.cBuilder)) }
		        return Root(aBuilder: aBuilder, bBuilder: bBuilder, cBuilder: cBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: Self.rootBuildsTypeLayoutBuildsInSendableFunctionFixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "the root’s own B reads the override", expression: "{ let token = Token(); return Root.mock(safeDIOverrides: .init(token: token)).bBuilder.instantiate().token === token }()"),
				DifferentialValueProbe(name: "D’s B binds nil", expression: "Root.mock(safeDIOverrides: .init(token: Token())).cBuilder.instantiate().dBuilder.instantiate().bBuilder.instantiate().token == nil"),
			],
			filesToDelete: &filesToDelete,
		)
		guard let description else { return }
		#expect(description == """
		probe the root’s own B reads the override
		Bool true
		probe D’s B binds nil
		Bool true

		""")
	}

	/// The graph of
	/// `mock_readsOverrideOnlyOutsideSendableFunctions_whenRootBuildsTypeThatFunctionDecoratedForItsCallsBuildsToo`, with the
	/// root’s children in reverse order, so the root’s `B` is laid out before the cycle.
	@Test
	mutating func mock_readsOverrideOnlyOutsideSendableFunctions_whenRootBuildsTypeThatFunctionDecoratedForItsCallsBuildsTooBeforeCycle() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.rootBuildsTypeBeforeCycleLayoutBuildsInSendableFunctionFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cBuilder: C.SafeDIMockConfiguration = .init(),
		            bBuilder: ((Token?) -> B)? = nil,
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            token: Token? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cBuilder: cBuilder,
		                bBuilder: bBuilder,
		                aBuilder: aBuilder
		            )
		            self.token = token
		        }

		        var cBuilder: C.SafeDIMockConfiguration { __safeDI_storage.cBuilder }
		        var bBuilder: ((Token?) -> B)? { __safeDI_storage.bBuilder }
		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        let token: Token?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cBuilder: C.SafeDIMockConfiguration,
		                bBuilder: ((Token?) -> B)?,
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.cBuilder = cBuilder
		                self.bBuilder = bBuilder
		                self.aBuilder = aBuilder
		            }

		            let cBuilder: C.SafeDIMockConfiguration
		            let bBuilder: ((Token?) -> B)?
		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let token: Token? = safeDIOverrides.token
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        @Sendable nonisolated func __safeDI_cBuilder(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration())) }
		            let dBuilder = Instantiator<D> { __safeDI_dBuilder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.dBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, dBuilder) } else { C(aBuilder: aBuilder, dBuilder: dBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let eBuilder = Instantiator<E> { __safeDI_eBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.eBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(eBuilder) } else { A(eBuilder: eBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_eBuilder(__safeDI_entered: __safeDI_Entered<E.SafeDIMockConfiguration>) -> E {
		            let __safeDI_bBuilder__safeDIBuilder = __safeDI_entered.configuration.bBuilder
		            let bBuilder = SendableInstantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_bBuilder__safeDIBuilder)
		            }
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.cBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, cBuilder) } else { E(bBuilder: bBuilder, cBuilder: cBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_dBuilder(__safeDI_entered: __safeDI_Entered<D.SafeDIMockConfiguration>) -> D {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder_(safeDIOverrides: __safeDI_entered.configuration.bBuilder)
		            }
		            let eBuilder = SendableInstantiator<E> { __safeDI_eBuilder_(__safeDI_entered: __safeDI_entered.entering(4, E.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, eBuilder) } else { D(bBuilder: bBuilder, eBuilder: eBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_eBuilder_(__safeDI_entered: __safeDI_Entered<E.SafeDIMockConfiguration>) -> E {
		            let __safeDI_bBuilder__safeDIBuilder = __safeDI_entered.configuration.bBuilder
		            let bBuilder = SendableInstantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_bBuilder__safeDIBuilder)
		            }
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.cBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, cBuilder) } else { E(bBuilder: bBuilder, cBuilder: cBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(safeDIOverrides: (@Sendable (Token?) -> B)?) -> B {
		            let token: Token? = nil
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(token) } else { B(token: token) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder_(safeDIOverrides: ((Token?) -> B)?) -> B {
		            let token: Token? = nil
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(token) } else { B(token: token) }
		        }
		        let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.cBuilder)) }
		        func __safeDI_bBuilder__(safeDIOverrides: ((Token?) -> B)?) -> B {
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(token) } else { B(token: token) }
		        }
		        let bBuilder = Instantiator<B> {
		            __safeDI_bBuilder__(safeDIOverrides: safeDIOverrides.bBuilder)
		        }
		        let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.aBuilder)) }
		        return Root(cBuilder: cBuilder, bBuilder: bBuilder, aBuilder: aBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: Self.rootBuildsTypeBeforeCycleLayoutBuildsInSendableFunctionFixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "the root’s own B reads the override", expression: "{ let token = Token(); return Root.mock(safeDIOverrides: .init(token: token)).bBuilder.instantiate().token === token }()"),
				DifferentialValueProbe(name: "D’s B binds nil", expression: "Root.mock(safeDIOverrides: .init(token: Token())).cBuilder.instantiate().dBuilder.instantiate().bBuilder.instantiate().token == nil"),
			],
			filesToDelete: &filesToDelete,
		)
		guard let description else { return }
		#expect(description == """
		probe the root’s own B reads the override
		Bool true
		probe D’s B binds nil
		Bool true

		""")
	}

	/// The root builds `D` and then `B`, outside every `@Sendable` function. `D` builds `A`, which instantiates `token` only
	/// if available, which nothing fulfills; `B` builds `A` too, on a cycle through `C`’s and `E`’s `SendableInstantiator`s.
	/// `D`’s `A` reads the override `mock()` takes of `token`, and every `A` inside a `@Sendable` function binds `nil`, as
	/// 2.4.5’s do.
	@Test
	mutating func mock_readsOverrideOnlyOutsideSendableFunctions_whenRootReachesTypeOutsideSendableFunctionsBeforeCycleBuildsItInside() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.typeRootReachesOutsideSendableFunctionFirstFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            dBuilder: D.SafeDIMockConfiguration = .init(),
		            bBuilder: B.SafeDIMockConfiguration = .init(),
		            token: Token? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                dBuilder: dBuilder,
		                bBuilder: bBuilder
		            )
		            self.token = token
		        }

		        var dBuilder: D.SafeDIMockConfiguration { __safeDI_storage.dBuilder }
		        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }
		        let token: Token?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                dBuilder: D.SafeDIMockConfiguration,
		                bBuilder: B.SafeDIMockConfiguration
		            ) {
		                self.dBuilder = dBuilder
		                self.bBuilder = bBuilder
		            }

		            let dBuilder: D.SafeDIMockConfiguration
		            let bBuilder: B.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let token: Token? = safeDIOverrides.token
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_aBuilder(safeDIOverrides: ((Token?) -> A)?) -> A {
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(token) } else { A(token: token) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder_(safeDIOverrides: __safeDI_entered.configuration.aBuilder)
		            }
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, B.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let cBuilder = SendableInstantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.cBuilder, nearestOfType: true)) }
		            let eBuilder = SendableInstantiator<E> { __safeDI_eBuilder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.eBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder, cBuilder, eBuilder) } else { B(aBuilder: aBuilder, bBuilder: bBuilder, cBuilder: cBuilder, eBuilder: eBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_cBuilder(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder_(__safeDI_entered: __safeDI_entered.entering(2, B.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let eBuilder = Instantiator<E> { __safeDI_eBuilder(__safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.eBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, eBuilder) } else { C(bBuilder: bBuilder, eBuilder: eBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder_(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder__(safeDIOverrides: __safeDI_entered.configuration.aBuilder)
		            }
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, B.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let cBuilder = SendableInstantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.cBuilder, nearestOfType: true)) }
		            let eBuilder = SendableInstantiator<E> { __safeDI_eBuilder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.eBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder, cBuilder, eBuilder) } else { B(aBuilder: aBuilder, bBuilder: bBuilder, cBuilder: cBuilder, eBuilder: eBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_eBuilder(__safeDI_entered: __safeDI_Entered<E.SafeDIMockConfiguration>) -> E {
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, B.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder) } else { E(bBuilder: bBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_aBuilder_(safeDIOverrides: ((Token?) -> A)?) -> A {
		            let token: Token? = nil
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(token) } else { A(token: token) }
		        }
		        @Sendable nonisolated func __safeDI_aBuilder__(safeDIOverrides: ((Token?) -> A)?) -> A {
		            let token: Token? = nil
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(token) } else { A(token: token) }
		        }
		        func __safeDI_cBuilder_(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder_(__safeDI_entered: __safeDI_entered.entering(2, B.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let eBuilder = Instantiator<E> { __safeDI_eBuilder_(__safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.eBuilder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, eBuilder) } else { C(bBuilder: bBuilder, eBuilder: eBuilder) }
		        }
		        func __safeDI_eBuilder_(__safeDI_entered: __safeDI_Entered<E.SafeDIMockConfiguration>) -> E {
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, B.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder) } else { E(bBuilder: bBuilder) }
		        }
		        func __safeDI_dBuilder(safeDIOverrides: D.SafeDIMockConfiguration) -> D {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder)
		            }
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.bBuilder, nearestOfType: true)) }
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder_(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.cBuilder)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder, cBuilder) } else { D(aBuilder: aBuilder, bBuilder: bBuilder, cBuilder: cBuilder) }
		        }
		        let dBuilder = Instantiator<D> {
		            __safeDI_dBuilder(safeDIOverrides: safeDIOverrides.dBuilder)
		        }
		        let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.bBuilder, nearestOfType: true)) }
		        return Root(dBuilder: dBuilder, bBuilder: bBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: Self.typeRootReachesOutsideSendableFunctionFirstFixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "the root’s own A reads the override", expression: "{ let token = Token(); return Root.mock(safeDIOverrides: .init(token: token)).dBuilder.instantiate().aBuilder.instantiate().token === token }()"),
				DifferentialValueProbe(name: "A inside C’s Sendable function binds nil", expression: "Root.mock(safeDIOverrides: .init(token: Token())).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().token == nil"),
			],
			filesToDelete: &filesToDelete,
		)
		guard let description else { return }
		#expect(description == """
		probe the root’s own A reads the override
		Bool true
		probe A inside C’s Sendable function binds nil
		Bool true

		""")
	}

	/// The graph of
	/// `mock_takesNoOverrideOfUnavailableDependency_whenRootBuildsTypeOfMixedSendableCycleBeforeTypeThatClosesItsCycle`,
	/// with `Root` and `B` receiving `items: Instantiator<Value>`, which nothing builds: `B` is built in `S`’s
	/// `SendableInstantiator`, so its `@Sendable` builder function captures `items`, which is the error, as the root’s tree
	/// reported it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsCaptureError_whenRootItsWorldDoesNotNameBuildsTypeReceivingInstantiatorInSendableFunction() async throws {
		let fixture = [
			"Token.swift": """
			public final class Token {}
			""",
			"Value.swift": """
			@Instantiable
			public final class Value: Instantiable {
			    public init() {}
			}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, sBuilder: Instantiator<S>, items: Instantiator<Value>) {
			        self.aBuilder = aBuilder
			        self.sBuilder = sBuilder
			        self.items = items
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let sBuilder: Instantiator<S>
			    @Received let items: Instantiator<Value>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(sBuilder: Instantiator<S>, token: Token?) {
			        self.sBuilder = sBuilder
			        self.token = token
			    }
			    @Instantiated let sBuilder: Instantiator<S>
			    @Instantiated(onlyIfAvailable: true) let token: Token?
			}
			""",
			"S.swift": """
			@Instantiable
			public final class S: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: SendableInstantiator<B>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(sBuilder: Instantiator<S>, items: Instantiator<Value>) {
			        self.sBuilder = sBuilder
			        self.items = items
			    }
			    @Instantiated let sBuilder: Instantiator<S>
			    @Received let items: Instantiator<Value>
			}
			""",
		]
		var messages = [String]()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		} catch {
			messages = "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
		#expect(messages == ["@Received property `items: Instantiator<Value>` cannot be received inside a `@Sendable` function in chain: Root -> S -> B. SafeDI builds `sBuilder: Instantiator<S>` on `Root` in a `@Sendable` function (a `@Sendable` builder function in the tree of `S` builds it again), which cannot capture `items: Instantiator<Value>`, which the tree of `Root` receives from outside it, because `Instantiator<Value>` is not `Sendable`. Declare `items` as `SendableInstantiator<Value>` where it is declared and where it is received as `Instantiator<Value>` to fix. `SendableInstantiator<Value>` builds `Value` in a `@Sendable` function, so what the tree of `Value` receives from outside that function must be `Sendable` too."])
	}

	/// `Two`, on the cycle of `One`, `Two` and `Three`, declares `engine` as a `Toolbox`, and `One` instantiates an `Engine`
	/// under the same label that nothing fulfills. The world's bounds of whether a path from the root through `Two` reaches
	/// `One` repeating no declaration differ, and the component is small, so the world searches it: every path from `Two`
	/// to `One` repeats `Three` or `One`, as 2.4.5's tree closes them, so no builder function around `One` declares
	/// `engine`, and `mock()` takes it flat, as 2.4.5's does.
	@Test
	mutating func mock_takesFlatParameterNoDeclarationOfItsLabelHides_whenLabelDeclaredOnCycleReachesCreatorOnlyThroughDeclarationOnItsPath() async throws {
		let fixture = [
			"One.swift": """
			public final class Engine {}

			@Instantiable
			public final class One: Instantiable {
			    public init(two: Instantiator<Two>, engine: Engine) {
			        self.two = two
			        self.engine = engine
			    }

			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let engine: Engine
			}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(one: Instantiator<One>, three: Instantiator<Three>) {
			        self.one = one
			        self.three = three
			    }

			    @Instantiated let one: Instantiator<One>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"Three.swift": """
			@Instantiable
			public final class Three: Instantiable {
			    public init(one: Instantiator<One>, two: Instantiator<Two>) {
			        self.one = one
			        self.two = two
			    }

			    @Instantiated let one: Instantiator<One>
			    @Instantiated let two: Instantiator<Two>
			}
			""",
			"Toolbox.swift": """
			@Instantiable
			public final class Toolbox: Instantiable {
			    public init() {}
			}
			""",
			"Two.swift": """
			@Instantiable
			public final class Two: Instantiable {
			    public init(two: Instantiator<Two>, three: Instantiator<Three>, engine: Toolbox) {
			        self.two = two
			        self.three = three
			        self.engine = engine
			    }

			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let engine: Toolbox
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            one: One.SafeDIMockConfiguration = .init(),
		            three: Three.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                one: one,
		                three: three
		            )
		        }

		        var one: One.SafeDIMockConfiguration { __safeDI_storage.one }
		        var three: Three.SafeDIMockConfiguration { __safeDI_storage.three }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                one: One.SafeDIMockConfiguration,
		                three: Three.SafeDIMockConfiguration
		            ) {
		                self.one = one
		                self.three = three
		            }

		            let one: One.SafeDIMockConfiguration
		            let three: Three.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        engine: Engine,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_one(__safeDI_entered: __safeDI_Entered<One.SafeDIMockConfiguration>) -> One {
		            let two = Instantiator<Two> { __safeDI_two(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.two)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(two, engine) } else { One(two: two, engine: engine) }
		        }
		        func __safeDI_two(__safeDI_entered: __safeDI_Entered<Two.SafeDIMockConfiguration>) -> Two {
		            let two = Instantiator<Two> { __safeDI_two(__safeDI_entered: __safeDI_entered.entering(1, Two.SafeDIMockConfiguration())) }
		            let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.three)) }
		            let engine = if let safeDIBuilder = __safeDI_entered.configuration.engine { safeDIBuilder() } else { Toolbox() }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(two, three, engine) } else { Two(two: two, three: three, engine: engine) }
		        }
		        func __safeDI_three(__safeDI_entered: __safeDI_Entered<Three.SafeDIMockConfiguration>) -> Three {
		            let one = Instantiator<One> { __safeDI_one(__safeDI_entered: __safeDI_entered.entering(0, One.SafeDIMockConfiguration())) }
		            let two = Instantiator<Two> { __safeDI_two(__safeDI_entered: __safeDI_entered.entering(1, Two.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(one, two) } else { Three(one: one, two: two) }
		        }
		        let one = Instantiator<One> { __safeDI_one(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.one)) }
		        let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.three)) }
		        return Root(one: one, three: three)
		    }
		}
		#endif
		""")
	}

	/// As above, with `Three` also building a chain of nine types that builds `Three` again: the component holding `Two`
	/// has more declarations than the world searches exactly, but each link of the chain has one edge in and one out, so
	/// the search steps over the chain, and `mock()` takes `engine` flat, as 2.4.5's does.
	@Test
	mutating func mock_takesFlatParameterNoDeclarationOfItsLabelHides_whenChainOfTypesMakesComponentHoldingDeclarationOfLabelLarge() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(one: Instantiator<One>, three: Instantiator<Three>) {
			        self.one = one
			        self.three = three
			    }
			    @Instantiated let one: Instantiator<One>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"One.swift": """
			public final class Engine {}

			@Instantiable
			public final class One: Instantiable {
			    public init(two: Instantiator<Two>, engine: Engine) {
			        self.two = two
			        self.engine = engine
			    }
			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let engine: Engine
			}
			""",
			"Two.swift": """
			@Instantiable
			public final class Two: Instantiable {
			    public init(two: Instantiator<Two>, three: Instantiator<Three>, engine: Toolbox) {
			        self.two = two
			        self.three = three
			        self.engine = engine
			    }
			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let engine: Toolbox
			}
			""",
			"Three.swift": """
			@Instantiable
			public final class Three: Instantiable {
			    public init(one: Instantiator<One>, two: Instantiator<Two>, p1: Instantiator<P1>) {
			        self.one = one
			        self.two = two
			        self.p1 = p1
			    }
			    @Instantiated let one: Instantiator<One>
			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let p1: Instantiator<P1>
			}
			""",
			"Toolbox.swift": """
			@Instantiable
			public final class Toolbox: Instantiable {
			    public init() {}
			}
			""",
			"P1.swift": """
			@Instantiable
			public final class P1: Instantiable {
			    public init(p2: Instantiator<P2>) {
			        self.p2 = p2
			    }
			    @Instantiated let p2: Instantiator<P2>
			}
			""",
			"P2.swift": """
			@Instantiable
			public final class P2: Instantiable {
			    public init(p3: Instantiator<P3>) {
			        self.p3 = p3
			    }
			    @Instantiated let p3: Instantiator<P3>
			}
			""",
			"P3.swift": """
			@Instantiable
			public final class P3: Instantiable {
			    public init(p4: Instantiator<P4>) {
			        self.p4 = p4
			    }
			    @Instantiated let p4: Instantiator<P4>
			}
			""",
			"P4.swift": """
			@Instantiable
			public final class P4: Instantiable {
			    public init(p5: Instantiator<P5>) {
			        self.p5 = p5
			    }
			    @Instantiated let p5: Instantiator<P5>
			}
			""",
			"P5.swift": """
			@Instantiable
			public final class P5: Instantiable {
			    public init(p6: Instantiator<P6>) {
			        self.p6 = p6
			    }
			    @Instantiated let p6: Instantiator<P6>
			}
			""",
			"P6.swift": """
			@Instantiable
			public final class P6: Instantiable {
			    public init(p7: Instantiator<P7>) {
			        self.p7 = p7
			    }
			    @Instantiated let p7: Instantiator<P7>
			}
			""",
			"P7.swift": """
			@Instantiable
			public final class P7: Instantiable {
			    public init(p8: Instantiator<P8>) {
			        self.p8 = p8
			    }
			    @Instantiated let p8: Instantiator<P8>
			}
			""",
			"P8.swift": """
			@Instantiable
			public final class P8: Instantiable {
			    public init(p9: Instantiator<P9>) {
			        self.p9 = p9
			    }
			    @Instantiated let p9: Instantiator<P9>
			}
			""",
			"P9.swift": """
			@Instantiable
			public final class P9: Instantiable {
			    public init(three: Instantiator<Three>) {
			        self.three = three
			    }
			    @Instantiated let three: Instantiator<Three>
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            one: One.SafeDIMockConfiguration = .init(),
		            three: Three.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                one: one,
		                three: three
		            )
		        }

		        var one: One.SafeDIMockConfiguration { __safeDI_storage.one }
		        var three: Three.SafeDIMockConfiguration { __safeDI_storage.three }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                one: One.SafeDIMockConfiguration,
		                three: Three.SafeDIMockConfiguration
		            ) {
		                self.one = one
		                self.three = three
		            }

		            let one: One.SafeDIMockConfiguration
		            let three: Three.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        engine: Engine,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_one(__safeDI_entered: __safeDI_Entered<One.SafeDIMockConfiguration>) -> One {
		            let two = Instantiator<Two> { __safeDI_two(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.two)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(two, engine) } else { One(two: two, engine: engine) }
		        }
		        func __safeDI_two(__safeDI_entered: __safeDI_Entered<Two.SafeDIMockConfiguration>) -> Two {
		            let two = Instantiator<Two> { __safeDI_two(__safeDI_entered: __safeDI_entered.entering(1, Two.SafeDIMockConfiguration())) }
		            let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.three)) }
		            let engine = if let safeDIBuilder = __safeDI_entered.configuration.engine { safeDIBuilder() } else { Toolbox() }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(two, three, engine) } else { Two(two: two, three: three, engine: engine) }
		        }
		        func __safeDI_three(__safeDI_entered: __safeDI_Entered<Three.SafeDIMockConfiguration>) -> Three {
		            let one = Instantiator<One> { __safeDI_one(__safeDI_entered: __safeDI_entered.entering(0, One.SafeDIMockConfiguration())) }
		            let two = Instantiator<Two> { __safeDI_two(__safeDI_entered: __safeDI_entered.entering(1, Two.SafeDIMockConfiguration())) }
		            let p1 = Instantiator<P1> { __safeDI_p1(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.p1)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(one, two, p1) } else { Three(one: one, two: two, p1: p1) }
		        }
		        func __safeDI_p1(__safeDI_entered: __safeDI_Entered<P1.SafeDIMockConfiguration>) -> P1 {
		            let p2 = Instantiator<P2> { __safeDI_p2(__safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.p2)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p2) } else { P1(p2: p2) }
		        }
		        func __safeDI_p2(__safeDI_entered: __safeDI_Entered<P2.SafeDIMockConfiguration>) -> P2 {
		            let p3 = Instantiator<P3> { __safeDI_p3(__safeDI_entered: __safeDI_entered.entering(5, __safeDI_entered.configuration.p3)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p3) } else { P2(p3: p3) }
		        }
		        func __safeDI_p3(__safeDI_entered: __safeDI_Entered<P3.SafeDIMockConfiguration>) -> P3 {
		            let p4 = Instantiator<P4> { __safeDI_p4(__safeDI_entered: __safeDI_entered.entering(6, __safeDI_entered.configuration.p4)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p4) } else { P3(p4: p4) }
		        }
		        func __safeDI_p4(__safeDI_entered: __safeDI_Entered<P4.SafeDIMockConfiguration>) -> P4 {
		            let p5 = Instantiator<P5> { __safeDI_p5(__safeDI_entered: __safeDI_entered.entering(7, __safeDI_entered.configuration.p5)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p5) } else { P4(p5: p5) }
		        }
		        func __safeDI_p5(__safeDI_entered: __safeDI_Entered<P5.SafeDIMockConfiguration>) -> P5 {
		            let p6 = Instantiator<P6> { __safeDI_p6(__safeDI_entered: __safeDI_entered.entering(8, __safeDI_entered.configuration.p6)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p6) } else { P5(p6: p6) }
		        }
		        func __safeDI_p6(__safeDI_entered: __safeDI_Entered<P6.SafeDIMockConfiguration>) -> P6 {
		            let p7 = Instantiator<P7> { __safeDI_p7(__safeDI_entered: __safeDI_entered.entering(9, __safeDI_entered.configuration.p7)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p7) } else { P6(p7: p7) }
		        }
		        func __safeDI_p7(__safeDI_entered: __safeDI_Entered<P7.SafeDIMockConfiguration>) -> P7 {
		            let p8 = Instantiator<P8> { __safeDI_p8(__safeDI_entered: __safeDI_entered.entering(10, __safeDI_entered.configuration.p8)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p8) } else { P7(p8: p8) }
		        }
		        func __safeDI_p8(__safeDI_entered: __safeDI_Entered<P8.SafeDIMockConfiguration>) -> P8 {
		            let p9 = Instantiator<P9> { __safeDI_p9(__safeDI_entered: __safeDI_entered.entering(11, __safeDI_entered.configuration.p9)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p9) } else { P8(p9: p9) }
		        }
		        func __safeDI_p9(__safeDI_entered: __safeDI_Entered<P9.SafeDIMockConfiguration>) -> P9 {
		            let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, Three.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(three) } else { P9(three: three) }
		        }
		        let one = Instantiator<One> { __safeDI_one(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.one)) }
		        let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.three)) }
		        return Root(one: one, three: three)
		    }
		}
		#endif
		""")
	}

	/// As above, with each type of the chain also building `Three`: no declaration of the chain is a link, so the component
	/// holding `Two` holds more declarations than the world searches exactly (`MockTreeNamesFromWorld.exactSearchComponentLimit`),
	/// but every way into the chain and every way out of it passes `Three`, so no path that repeats no declaration takes
	/// one of its types, and the search leaves them out: `Two` is on no such path to `One`, and `mock()` takes `engine`
	/// flat, as 2.4.5's does.
	@Test
	mutating func mock_takesFlatParameterNoDeclarationOfItsLabelHides_whenLadderEveryPathEntersAndLeavesThroughOneTypeMakesComponentLarge() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(one: Instantiator<One>, three: Instantiator<Three>) {
			        self.one = one
			        self.three = three
			    }
			    @Instantiated let one: Instantiator<One>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"One.swift": """
			public final class Engine {}

			@Instantiable
			public final class One: Instantiable {
			    public init(two: Instantiator<Two>, engine: Engine) {
			        self.two = two
			        self.engine = engine
			    }
			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let engine: Engine
			}
			""",
			"Two.swift": """
			@Instantiable
			public final class Two: Instantiable {
			    public init(two: Instantiator<Two>, three: Instantiator<Three>, engine: Toolbox) {
			        self.two = two
			        self.three = three
			        self.engine = engine
			    }
			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let engine: Toolbox
			}
			""",
			"Three.swift": """
			@Instantiable
			public final class Three: Instantiable {
			    public init(one: Instantiator<One>, two: Instantiator<Two>, p1: Instantiator<P1>) {
			        self.one = one
			        self.two = two
			        self.p1 = p1
			    }
			    @Instantiated let one: Instantiator<One>
			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let p1: Instantiator<P1>
			}
			""",
			"Toolbox.swift": """
			@Instantiable
			public final class Toolbox: Instantiable {
			    public init() {}
			}
			""",
			"P1.swift": """
			@Instantiable
			public final class P1: Instantiable {
			    public init(p2: Instantiator<P2>, three: Instantiator<Three>) {
			        self.p2 = p2
			        self.three = three
			    }
			    @Instantiated let p2: Instantiator<P2>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"P2.swift": """
			@Instantiable
			public final class P2: Instantiable {
			    public init(p3: Instantiator<P3>, three: Instantiator<Three>) {
			        self.p3 = p3
			        self.three = three
			    }
			    @Instantiated let p3: Instantiator<P3>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"P3.swift": """
			@Instantiable
			public final class P3: Instantiable {
			    public init(p4: Instantiator<P4>, three: Instantiator<Three>) {
			        self.p4 = p4
			        self.three = three
			    }
			    @Instantiated let p4: Instantiator<P4>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"P4.swift": """
			@Instantiable
			public final class P4: Instantiable {
			    public init(p5: Instantiator<P5>, three: Instantiator<Three>) {
			        self.p5 = p5
			        self.three = three
			    }
			    @Instantiated let p5: Instantiator<P5>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"P5.swift": """
			@Instantiable
			public final class P5: Instantiable {
			    public init(p6: Instantiator<P6>, three: Instantiator<Three>) {
			        self.p6 = p6
			        self.three = three
			    }
			    @Instantiated let p6: Instantiator<P6>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"P6.swift": """
			@Instantiable
			public final class P6: Instantiable {
			    public init(p7: Instantiator<P7>, three: Instantiator<Three>) {
			        self.p7 = p7
			        self.three = three
			    }
			    @Instantiated let p7: Instantiator<P7>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"P7.swift": """
			@Instantiable
			public final class P7: Instantiable {
			    public init(p8: Instantiator<P8>, three: Instantiator<Three>) {
			        self.p8 = p8
			        self.three = three
			    }
			    @Instantiated let p8: Instantiator<P8>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"P8.swift": """
			@Instantiable
			public final class P8: Instantiable {
			    public init(p9: Instantiator<P9>, three: Instantiator<Three>) {
			        self.p9 = p9
			        self.three = three
			    }
			    @Instantiated let p9: Instantiator<P9>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"P9.swift": """
			@Instantiable
			public final class P9: Instantiable {
			    public init(three: Instantiator<Three>) {
			        self.three = three
			    }
			    @Instantiated let three: Instantiator<Three>
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            one: One.SafeDIMockConfiguration = .init(),
		            three: Three.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                one: one,
		                three: three
		            )
		        }

		        var one: One.SafeDIMockConfiguration { __safeDI_storage.one }
		        var three: Three.SafeDIMockConfiguration { __safeDI_storage.three }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                one: One.SafeDIMockConfiguration,
		                three: Three.SafeDIMockConfiguration
		            ) {
		                self.one = one
		                self.three = three
		            }

		            let one: One.SafeDIMockConfiguration
		            let three: Three.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        engine: Engine,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_one(__safeDI_entered: __safeDI_Entered<One.SafeDIMockConfiguration>) -> One {
		            let two = Instantiator<Two> { __safeDI_two(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.two)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(two, engine) } else { One(two: two, engine: engine) }
		        }
		        func __safeDI_two(__safeDI_entered: __safeDI_Entered<Two.SafeDIMockConfiguration>) -> Two {
		            let two = Instantiator<Two> { __safeDI_two(__safeDI_entered: __safeDI_entered.entering(1, Two.SafeDIMockConfiguration())) }
		            let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.three)) }
		            let engine = if let safeDIBuilder = __safeDI_entered.configuration.engine { safeDIBuilder() } else { Toolbox() }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(two, three, engine) } else { Two(two: two, three: three, engine: engine) }
		        }
		        func __safeDI_three(__safeDI_entered: __safeDI_Entered<Three.SafeDIMockConfiguration>) -> Three {
		            let one = Instantiator<One> { __safeDI_one(__safeDI_entered: __safeDI_entered.entering(0, One.SafeDIMockConfiguration())) }
		            let two = Instantiator<Two> { __safeDI_two(__safeDI_entered: __safeDI_entered.entering(1, Two.SafeDIMockConfiguration())) }
		            let p1 = Instantiator<P1> { __safeDI_p1(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.p1)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(one, two, p1) } else { Three(one: one, two: two, p1: p1) }
		        }
		        func __safeDI_p1(__safeDI_entered: __safeDI_Entered<P1.SafeDIMockConfiguration>) -> P1 {
		            let p2 = Instantiator<P2> { __safeDI_p2(__safeDI_entered: __safeDI_entered.entering(4, __safeDI_entered.configuration.p2)) }
		            let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, Three.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p2, three) } else { P1(p2: p2, three: three) }
		        }
		        func __safeDI_p2(__safeDI_entered: __safeDI_Entered<P2.SafeDIMockConfiguration>) -> P2 {
		            let p3 = Instantiator<P3> { __safeDI_p3(__safeDI_entered: __safeDI_entered.entering(5, __safeDI_entered.configuration.p3)) }
		            let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, Three.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p3, three) } else { P2(p3: p3, three: three) }
		        }
		        func __safeDI_p3(__safeDI_entered: __safeDI_Entered<P3.SafeDIMockConfiguration>) -> P3 {
		            let p4 = Instantiator<P4> { __safeDI_p4(__safeDI_entered: __safeDI_entered.entering(6, __safeDI_entered.configuration.p4)) }
		            let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, Three.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p4, three) } else { P3(p4: p4, three: three) }
		        }
		        func __safeDI_p4(__safeDI_entered: __safeDI_Entered<P4.SafeDIMockConfiguration>) -> P4 {
		            let p5 = Instantiator<P5> { __safeDI_p5(__safeDI_entered: __safeDI_entered.entering(7, __safeDI_entered.configuration.p5)) }
		            let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, Three.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p5, three) } else { P4(p5: p5, three: three) }
		        }
		        func __safeDI_p5(__safeDI_entered: __safeDI_Entered<P5.SafeDIMockConfiguration>) -> P5 {
		            let p6 = Instantiator<P6> { __safeDI_p6(__safeDI_entered: __safeDI_entered.entering(8, __safeDI_entered.configuration.p6)) }
		            let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, Three.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p6, three) } else { P5(p6: p6, three: three) }
		        }
		        func __safeDI_p6(__safeDI_entered: __safeDI_Entered<P6.SafeDIMockConfiguration>) -> P6 {
		            let p7 = Instantiator<P7> { __safeDI_p7(__safeDI_entered: __safeDI_entered.entering(9, __safeDI_entered.configuration.p7)) }
		            let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, Three.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p7, three) } else { P6(p7: p7, three: three) }
		        }
		        func __safeDI_p7(__safeDI_entered: __safeDI_Entered<P7.SafeDIMockConfiguration>) -> P7 {
		            let p8 = Instantiator<P8> { __safeDI_p8(__safeDI_entered: __safeDI_entered.entering(10, __safeDI_entered.configuration.p8)) }
		            let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, Three.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p8, three) } else { P7(p8: p8, three: three) }
		        }
		        func __safeDI_p8(__safeDI_entered: __safeDI_Entered<P8.SafeDIMockConfiguration>) -> P8 {
		            let p9 = Instantiator<P9> { __safeDI_p9(__safeDI_entered: __safeDI_entered.entering(11, __safeDI_entered.configuration.p9)) }
		            let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, Three.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(p9, three) } else { P8(p9: p9, three: three) }
		        }
		        func __safeDI_p9(__safeDI_entered: __safeDI_Entered<P9.SafeDIMockConfiguration>) -> P9 {
		            let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, Three.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(three) } else { P9(three: three) }
		        }
		        let one = Instantiator<One> { __safeDI_one(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.one)) }
		        let three = Instantiator<Three> { __safeDI_three(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.three)) }
		        return Root(one: one, three: three)
		    }
		}
		#endif
		""")
	}

	/// As above, with each type of the chain also building `One`: a path leaves the chain at `One` as well as at `Three`, so
	/// the search keeps its types, the component holding `Two` holds more declarations than the world searches exactly
	/// (`MockTreeNamesFromWorld.exactSearchComponentLimit`), so the world refuses to name the root
	/// (`MockTreeNamesFromWorld.Refusal.hiddenOnCycle`), and the root keeps its tree, which the generator no longer builds.
	@Test
	mutating func mock_refusesRootItsWorldDoesNotName_whenComponentTooLargeToSearchHoldsDeclarationOfLabelOnSomePathsToCreator() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(one: Instantiator<One>, three: Instantiator<Three>) {
			        self.one = one
			        self.three = three
			    }
			    @Instantiated let one: Instantiator<One>
			    @Instantiated let three: Instantiator<Three>
			}
			""",
			"One.swift": """
			public final class Engine {}

			@Instantiable
			public final class One: Instantiable {
			    public init(two: Instantiator<Two>, engine: Engine) {
			        self.two = two
			        self.engine = engine
			    }
			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let engine: Engine
			}
			""",
			"Two.swift": """
			@Instantiable
			public final class Two: Instantiable {
			    public init(two: Instantiator<Two>, three: Instantiator<Three>, engine: Toolbox) {
			        self.two = two
			        self.three = three
			        self.engine = engine
			    }
			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let engine: Toolbox
			}
			""",
			"Three.swift": """
			@Instantiable
			public final class Three: Instantiable {
			    public init(one: Instantiator<One>, two: Instantiator<Two>, p1: Instantiator<P1>) {
			        self.one = one
			        self.two = two
			        self.p1 = p1
			    }
			    @Instantiated let one: Instantiator<One>
			    @Instantiated let two: Instantiator<Two>
			    @Instantiated let p1: Instantiator<P1>
			}
			""",
			"Toolbox.swift": """
			@Instantiable
			public final class Toolbox: Instantiable {
			    public init() {}
			}
			""",
			"P1.swift": """
			@Instantiable
			public final class P1: Instantiable {
			    public init(p2: Instantiator<P2>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p2 = p2
			        self.three = three
			    }
			    @Instantiated let p2: Instantiator<P2>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P2.swift": """
			@Instantiable
			public final class P2: Instantiable {
			    public init(p3: Instantiator<P3>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p3 = p3
			        self.three = three
			    }
			    @Instantiated let p3: Instantiator<P3>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P3.swift": """
			@Instantiable
			public final class P3: Instantiable {
			    public init(p4: Instantiator<P4>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p4 = p4
			        self.three = three
			    }
			    @Instantiated let p4: Instantiator<P4>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P4.swift": """
			@Instantiable
			public final class P4: Instantiable {
			    public init(p5: Instantiator<P5>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p5 = p5
			        self.three = three
			    }
			    @Instantiated let p5: Instantiator<P5>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P5.swift": """
			@Instantiable
			public final class P5: Instantiable {
			    public init(p6: Instantiator<P6>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p6 = p6
			        self.three = three
			    }
			    @Instantiated let p6: Instantiator<P6>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P6.swift": """
			@Instantiable
			public final class P6: Instantiable {
			    public init(p7: Instantiator<P7>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p7 = p7
			        self.three = three
			    }
			    @Instantiated let p7: Instantiator<P7>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P7.swift": """
			@Instantiable
			public final class P7: Instantiable {
			    public init(p8: Instantiator<P8>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p8 = p8
			        self.three = three
			    }
			    @Instantiated let p8: Instantiator<P8>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P8.swift": """
			@Instantiable
			public final class P8: Instantiable {
			    public init(p9: Instantiator<P9>, three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.p9 = p9
			        self.three = three
			    }
			    @Instantiated let p9: Instantiator<P9>
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
			"P9.swift": """
			@Instantiable
			public final class P9: Instantiable {
			    public init(three: Instantiator<Three>, one: Instantiator<One>) {
			        self.one = one
			        self.three = three
			    }
			    @Instantiated let three: Instantiator<Three>
			    @Instantiated let one: Instantiator<One>
			}
			""",
		]
		var messages = [String]()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		} catch {
			messages = "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock keeps tree (treeNames). Please file an issue with this graph."])
	}

	/// A mock root `A` builds the loop of `aBuilder` and `bBuilder`, the second of which it receives in production and builds
	/// in `mock()`. `B` builds `A` again, a level of `A`'s configuration type rather than the root's overrides, whose
	/// configuration leaves `aBuilder` out, and that `A` receives `bBuilder`, which only the root builds. The `A` that level
	/// makes again reads the level's own configuration, the nearest of its type, every `B` reads `mock()`'s own override,
	/// and `A`'s default is evaluated once, where `mock()` makes each configuration, as 2.4.5's are: the records lay the root
	/// out, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLevelOfMembersOwnTypeReceivesMemberOnlyRootBuilds() async throws {
		let fixture = [
			"A.swift": """
			@Instantiable(generateMock: true)
			public final class A: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Received let bBuilder: Instantiator<B>
			    let stamp: Stamp
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(childBuilder: Instantiator<A>, aBuilder: Instantiator<A>) {
			        self.childBuilder = childBuilder
			        self.aBuilder = aBuilder
			    }
			    @Instantiated let childBuilder: Instantiator<A>
			    @Received let aBuilder: Instantiator<A>
			}
			""",
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let paths = [
			".aBuilder.instantiate()",
			".bBuilder.instantiate().aBuilder.instantiate()",
			".bBuilder.instantiate().childBuilder.instantiate()",
			".bBuilder.instantiate().childBuilder.instantiate().aBuilder.instantiate()",
			".bBuilder.instantiate().childBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()",
			".bBuilder.instantiate().childBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()",
			".aBuilder.instantiate().bBuilder.instantiate().childBuilder.instantiate().aBuilder.instantiate()",
		]
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: paths.flatMap { path in
				[
					// Tens count calls of the root's override of `aBuilder`, units calls of `childBuilder`'s.
					DifferentialValueProbe(name: "overrides called by \(path)", expression: "{ var rootCalls = 0; var childCalls = 0; let root = A.mock(safeDIOverrides: .init(aBuilder: .init { rootCalls += 1; return A(aBuilder: $0, bBuilder: $1, stamp: $2) }, bBuilder: .init(childBuilder: .init { childCalls += 1; return A(aBuilder: $0, bBuilder: $1, stamp: $2) }))); _ = root\(path); return rootCalls * 10 + childCalls }()"),
					DifferentialValueProbe(name: "childBuilder.stamp reaches \(path)", expression: "{ let given = Stamp(); return A.mock(safeDIOverrides: .init(bBuilder: .init(childBuilder: .init(stamp: given))))\(path).stamp === given }()"),
					DifferentialValueProbe(name: "defaults evaluated by mock and \(path)", expression: "{ let before = DefaultCount.value; _ = A.mock()\(path); return DefaultCount.value - before }()"),
				]
			},
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// 2.4.5 makes `A` beneath `childBuilder` from that level's configuration, and every other `A` from the root's; it
		// evaluates the root's own default and each configuration's once, when `mock()` is called.
		#expect(description == """
		probe overrides called by .aBuilder.instantiate()
		Int 10
		probe childBuilder.stamp reaches .aBuilder.instantiate()
		Bool false
		probe defaults evaluated by mock and .aBuilder.instantiate()
		Int 3
		probe overrides called by .bBuilder.instantiate().aBuilder.instantiate()
		Int 10
		probe childBuilder.stamp reaches .bBuilder.instantiate().aBuilder.instantiate()
		Bool false
		probe defaults evaluated by mock and .bBuilder.instantiate().aBuilder.instantiate()
		Int 3
		probe overrides called by .bBuilder.instantiate().childBuilder.instantiate()
		Int 1
		probe childBuilder.stamp reaches .bBuilder.instantiate().childBuilder.instantiate()
		Bool true
		probe defaults evaluated by mock and .bBuilder.instantiate().childBuilder.instantiate()
		Int 3
		probe overrides called by .bBuilder.instantiate().childBuilder.instantiate().aBuilder.instantiate()
		Int 2
		probe childBuilder.stamp reaches .bBuilder.instantiate().childBuilder.instantiate().aBuilder.instantiate()
		Bool true
		probe defaults evaluated by mock and .bBuilder.instantiate().childBuilder.instantiate().aBuilder.instantiate()
		Int 3
		probe overrides called by .bBuilder.instantiate().childBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()
		Int 3
		probe childBuilder.stamp reaches .bBuilder.instantiate().childBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()
		Bool true
		probe defaults evaluated by mock and .bBuilder.instantiate().childBuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()
		Int 3
		probe overrides called by .bBuilder.instantiate().childBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()
		Int 11
		probe childBuilder.stamp reaches .bBuilder.instantiate().childBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()
		Bool false
		probe defaults evaluated by mock and .bBuilder.instantiate().childBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()
		Int 3
		probe overrides called by .aBuilder.instantiate().bBuilder.instantiate().childBuilder.instantiate().aBuilder.instantiate()
		Int 12
		probe childBuilder.stamp reaches .aBuilder.instantiate().bBuilder.instantiate().childBuilder.instantiate().aBuilder.instantiate()
		Bool true
		probe defaults evaluated by mock and .aBuilder.instantiate().bBuilder.instantiate().childBuilder.instantiate().aBuilder.instantiate()
		Int 3

		""")
	}

	/// A loop of plain builders, `A` and `B`, whose level `Holder` the mock root builds in a `@Sendable` function. The members'
	/// functions read their overrides from the local that function captures, as the walk's do, and take no overrides of their
	/// own, and the level's overrides they are handed are that captured local: the records lay the root out, and its values
	/// equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLevelOfPlainLoopIsBuiltInSendableFunction() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holderBuilder: SendableInstantiator<Holder>) {
			        self.holderBuilder = holderBuilder
			    }
			    @Instantiated let holderBuilder: SendableInstantiator<Holder>
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable, @unchecked Sendable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }
			    @Received let bBuilder: Instantiator<B>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }
			    @Received let aBuilder: Instantiator<A>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().holderBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock(safeDIOverrides: .init(holderBuilder: .init(aBuilder: { A(bBuilder: $0) }))).holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A loop of `@Sendable` builders, `aBuilder` and `bBuilder`, the mock root builds, and `A`'s builder `otherABuilder`, a
	/// second level that builds `aBuilder` again inside its `@Sendable` function. That level's body reads its overrides from
	/// the local its function captures, the root's from `mock()`'s own, and each level's place of `aBuilder` hands the
	/// overrides its own body reads: the records lay the root out, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenSecondLevelOfSendableLoopReadsItsOverridesInsideSendableFunction() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Sendable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, otherABuilder: SendableInstantiator<A>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.otherABuilder = otherABuilder
			    }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Instantiated let bBuilder: SendableInstantiator<B>
			    @Instantiated let otherABuilder: SendableInstantiator<A>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable, Sendable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>?) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Received(onlyIfAvailable: true) let bBuilder: SendableInstantiator<B>?
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable, Sendable {
			    public init(aBuilder: SendableInstantiator<A>?) {
			        self.aBuilder = aBuilder
			    }
			    @Received(onlyIfAvailable: true) let aBuilder: SendableInstantiator<A>?
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().otherABuilder.instantiate().aBuilder.instantiate().bBuilder?.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe("Root.mock().bBuilder.instantiate().aBuilder?.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock(safeDIOverrides: .init(aBuilder: .init({ A(aBuilder: $0, bBuilder: $1) }), otherABuilder: .init({ A(aBuilder: $0, bBuilder: $1) }))).otherABuilder.instantiate().aBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock(safeDIOverrides: .init(aBuilder: .init({ A(aBuilder: $0, bBuilder: $1) }), bBuilder: { B(aBuilder: $0) })).aBuilder.instantiate().bBuilder?.instantiate().aBuilder?.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A mock root `Root` builds the loop of `t7Builder` and `t8Builder`, and `T9`, beneath `T7`, builds both again: a
	/// level of `T9`'s configuration type rather than the root's overrides, whose configuration leaves out the edge back to
	/// `T7`. Every path to `T9` passes a place of `t7Builder`, so the value of the root's type it hands takes `mock()`'s own
	/// field for `t7Builder`, and `T7` made again beneath the root's `T8`, which takes no places entered, takes the root's
	/// configuration, as the walk makes it, and keeps `t7Builder.t9Builder.t8Builder`'s override on every lap: the records
	/// lay the root out, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLevelOfAnotherTypeLeavesOutMemberEveryPathReachesThroughItsPlace() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(t2Builder: Instantiator<T2>, anyT1Builder: ErasedInstantiator<(), AnyT1>, t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t2Builder = t2Builder
			        self.anyT1Builder = anyT1Builder
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t2Builder: Instantiator<T2>
			    @Instantiated(fulfilledByType: "T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), AnyT1>
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			}
			""",
			"T1.swift": """
			@Instantiable
			public final class T1: Instantiable {
			    public init(anyT1Builder: ErasedInstantiator<(), AnyT1>, t2Builder: Instantiator<T2>) {
			        self.anyT1Builder = anyT1Builder
			        self.t2Builder = t2Builder
			    }
			    @Instantiated(fulfilledByType: "T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), AnyT1>
			    @Received let t2Builder: Instantiator<T2>
			}

			public final class AnyT1 {
			    public init(_ value: T1) {
			        self.value = value
			    }
			    public let value: T1
			}
			""",
			"T2.swift": """
			@Instantiable
			public final class T2: Instantiable {
			    public init(t2Builder: Instantiator<T2>) {
			        self.t2Builder = t2Builder
			    }
			    @Received let t2Builder: Instantiator<T2>
			}
			""",
			"T7.swift": """
			@Instantiable
			public final class T7: Instantiable {
			    public init(t8Builder: Instantiator<T8>, t9Builder: Instantiator<T9>) {
			        self.t8Builder = t8Builder
			        self.t9Builder = t9Builder
			    }
			    @Received let t8Builder: Instantiator<T8>
			    @Instantiated let t9Builder: Instantiator<T9>
			}
			""",
			"T8.swift": """
			@Instantiable
			public final class T8: Instantiable {
			    public init(t7Builder: Instantiator<T7>) {
			        self.t7Builder = t7Builder
			    }
			    @Received let t7Builder: Instantiator<T7>
			}
			""",
			"T9.swift": """
			@Instantiable
			public final class T9: Instantiable {
			    public init(t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate()"),
				DifferentialValueProbe("Root.mock(safeDIOverrides: .init(t7Builder: .init(t9Builder: .init(t8Builder: { T8(t7Builder: $0) })))).t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate()"),
				DifferentialValueProbe("Root.mock(safeDIOverrides: .init(t7Builder: .init(t9Builder: .init(t8Builder: { T8(t7Builder: $0) })))).t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// As above, but `Root` builds `T9` itself too, so a path reaches `T9` through no place of `t7Builder`: the walk makes
	/// `T7` again beneath the root's `T8` from the root's configuration and keeps `t7Builder.t9Builder.t8Builder`'s override
	/// on every lap, and so does the laid-out mock.
	@Test
	mutating func mock_keepsNestedOverrideOnEveryLap_whenLevelOfAnotherTypeLeavesOutMemberAndAPathReachesLevelThroughNoPlaceOfIt() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(t2Builder: Instantiator<T2>, anyT1Builder: ErasedInstantiator<(), AnyT1>, t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>, t9Builder: Instantiator<T9>) {
			        self.t2Builder = t2Builder
			        self.anyT1Builder = anyT1Builder
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			        self.t9Builder = t9Builder
			    }
			    @Instantiated let t2Builder: Instantiator<T2>
			    @Instantiated(fulfilledByType: "T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), AnyT1>
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			    @Instantiated let t9Builder: Instantiator<T9>
			}
			""",
			"T1.swift": """
			@Instantiable
			public final class T1: Instantiable {
			    public init(anyT1Builder: ErasedInstantiator<(), AnyT1>, t2Builder: Instantiator<T2>) {
			        self.anyT1Builder = anyT1Builder
			        self.t2Builder = t2Builder
			    }
			    @Instantiated(fulfilledByType: "T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), AnyT1>
			    @Received let t2Builder: Instantiator<T2>
			}

			public final class AnyT1 {
			    public init(_ value: T1) {
			        self.value = value
			    }
			    public let value: T1
			}
			""",
			"T2.swift": """
			@Instantiable
			public final class T2: Instantiable {
			    public init(t2Builder: Instantiator<T2>) {
			        self.t2Builder = t2Builder
			    }
			    @Received let t2Builder: Instantiator<T2>
			}
			""",
			"T7.swift": """
			@Instantiable
			public final class T7: Instantiable {
			    public init(t8Builder: Instantiator<T8>, t9Builder: Instantiator<T9>) {
			        self.t8Builder = t8Builder
			        self.t9Builder = t9Builder
			    }
			    @Received let t8Builder: Instantiator<T8>
			    @Instantiated let t9Builder: Instantiator<T9>
			}
			""",
			"T8.swift": """
			@Instantiable
			public final class T8: Instantiable {
			    public init(t7Builder: Instantiator<T7>) {
			        self.t7Builder = t7Builder
			    }
			    @Received let t7Builder: Instantiator<T7>
			}
			""",
			"T9.swift": """
			@Instantiable
			public final class T9: Instantiable {
			    public init(t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock(safeDIOverrides: .init(t7Builder: .init(t9Builder: .init(t8Builder: { T8(t7Builder: $0) })))).t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate()"),
				DifferentialValueProbe("Root.mock(safeDIOverrides: .init(t7Builder: .init(t9Builder: .init(t8Builder: { T8(t7Builder: $0) })))).t9Builder.instantiate().t7Builder.instantiate().t9Builder.instantiate().t8Builder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// The mock root `T7` is home to two loops of plain builders, `T7`, `T8` and `T9`, and `A` and `B`, and every member
	/// takes a default with a side effect, so each loop's members are handed one struct holding the fields of both loops.
	/// `T7` made again beneath `T9` places `A` and `B` with the struct made of its own fields: `nil` for `t8Builder` and
	/// `t7Builder`, which its configuration has none of and neither `A` nor `B` reads, and `nil` for every field where it was
	/// entered left out, where 2.4.5 makes `A` and `B` with no override on each call, so no configuration is made there.
	@Test
	mutating func mock_laysOutLoopsOfRoot_whenLevelOfRootsTypePlacesMembersOfAnotherLoopTheRootIsHomeTo() async throws {
		let fixture = [
			"Counter.swift": """
			public enum DefaultCount {
			    nonisolated(unsafe) public static var value = 0
			}

			public final class Stamp {
			    public init() {
			        DefaultCount.value += 1
			    }
			}
			""",
			"T7.swift": """
			@Instantiable(generateMock: true)
			public final class T7: Instantiable {
			    public init(t8Builder: Instantiator<T8>, t9Builder: Instantiator<T9>, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {
			        self.t8Builder = t8Builder
			        self.t9Builder = t9Builder
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.stamp = stamp
			    }
			    @Received let t8Builder: Instantiator<T8>
			    @Instantiated let t9Builder: Instantiator<T9>
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			    let stamp: Stamp
			}
			""",
			"T8.swift": """
			@Instantiable
			public final class T8: Instantiable {
			    public init(t7Builder: Instantiator<T7>, stamp: Stamp = Stamp()) {
			        self.t7Builder = t7Builder
			        self.stamp = stamp
			    }
			    @Received let t7Builder: Instantiator<T7>
			    let stamp: Stamp
			}
			""",
			"T9.swift": """
			@Instantiable
			public final class T9: Instantiable {
			    public init(t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>, stamp: Stamp = Stamp()) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			        self.stamp = stamp
			    }
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			    let stamp: Stamp
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {
			        self.bBuilder = bBuilder
			        self.stamp = stamp
			    }
			    @Received let bBuilder: Instantiator<B>
			    let stamp: Stamp
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>, stamp: Stamp = Stamp()) {
			        self.aBuilder = aBuilder
			        self.stamp = stamp
			    }
			    @Received let aBuilder: Instantiator<A>
			    let stamp: Stamp
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["T7+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension T7 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t9Builder: T9.SafeDIMockConfiguration = .init(),
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            bBuilder: B.SafeDIMockConfiguration = .init(),
		            t8Builder: T8.SafeDIMockConfiguration = .init(),
		            t7Builder: T7.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t9Builder: t9Builder,
		                aBuilder: aBuilder,
		                bBuilder: bBuilder,
		                t8Builder: t8Builder,
		                t7Builder: t7Builder
		            )
		        }

		        var t9Builder: T9.SafeDIMockConfiguration { __safeDI_storage.t9Builder }
		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }
		        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
		        var t7Builder: T7.SafeDIMockConfiguration { __safeDI_storage.t7Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t9Builder: T9.SafeDIMockConfiguration,
		                aBuilder: A.SafeDIMockConfiguration,
		                bBuilder: B.SafeDIMockConfiguration,
		                t8Builder: T8.SafeDIMockConfiguration,
		                t7Builder: T7.SafeDIMockConfiguration
		            ) {
		                self.t9Builder = t9Builder
		                self.aBuilder = aBuilder
		                self.bBuilder = bBuilder
		                self.t8Builder = t8Builder
		                self.t7Builder = t7Builder
		            }

		            let t9Builder: T9.SafeDIMockConfiguration
		            let aBuilder: A.SafeDIMockConfiguration
		            let bBuilder: B.SafeDIMockConfiguration
		            let t8Builder: T8.SafeDIMockConfiguration
		            let t7Builder: T7.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        stamp: Stamp = Stamp(),
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T7 {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_T7_LoopOverrides {
		            let aBuilder: A.SafeDIMockConfiguration?
		            let bBuilder: B.SafeDIMockConfiguration?
		            let t8Builder: T8.SafeDIMockConfiguration?
		            let t7Builder: T7.SafeDIMockConfiguration?
		        }
		        func __safeDI_t9Builder(__safeDI_entered: __safeDI_Entered<T9.SafeDIMockConfiguration>) -> T9 {
		            let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, T7.SafeDIMockConfiguration()), __safeDI_T7_loopConfiguration: __safeDI_T7_LoopOverrides(aBuilder: nil, bBuilder: nil, t8Builder: __safeDI_entered.configuration.t8Builder, t7Builder: nil)) }
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? T8.SafeDIMockConfiguration() : __safeDI_entered.configuration.t8Builder), __safeDI_T7_loopConfiguration: __safeDI_T7_LoopOverrides(aBuilder: nil, bBuilder: nil, t8Builder: __safeDI_entered.configuration.t8Builder, t7Builder: nil)) }
		            return if __safeDI_entered.isLeftOut { T9(t7Builder: t7Builder, t8Builder: t8Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t7Builder, t8Builder, __safeDI_entered.configuration.stamp) } else { T9(t7Builder: t7Builder, t8Builder: t8Builder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_t7Builder(__safeDI_entered: __safeDI_Entered<T7.SafeDIMockConfiguration>, __safeDI_T7_loopConfiguration: __safeDI_T7_LoopOverrides) -> T7 {
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_T7_loopConfiguration.t8Builder.map { __safeDI_Entered(configuration: (), top: __safeDI_entered.top).passing($0) } ?? __safeDI_Entered(configuration: (), top: __safeDI_entered.top).leavingOut.passing(T8.SafeDIMockConfiguration()), __safeDI_T7_loopConfiguration: __safeDI_T7_loopConfiguration) }
		            let t9Builder = Instantiator<T9> { __safeDI_t9Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? T9.SafeDIMockConfiguration() : __safeDI_entered.configuration.t9Builder)) }
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? A.SafeDIMockConfiguration() : __safeDI_entered.configuration.aBuilder), __safeDI_T7_loopConfiguration: __safeDI_T7_LoopOverrides(aBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.aBuilder, bBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.bBuilder, t8Builder: nil, t7Builder: nil)) }
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? B.SafeDIMockConfiguration() : __safeDI_entered.configuration.bBuilder), __safeDI_T7_loopConfiguration: __safeDI_T7_LoopOverrides(aBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.aBuilder, bBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.bBuilder, t8Builder: nil, t7Builder: nil)) }
		            return if __safeDI_entered.isLeftOut { T7(t8Builder: t8Builder, t9Builder: t9Builder, aBuilder: aBuilder, bBuilder: bBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t8Builder, t9Builder, aBuilder, bBuilder, __safeDI_entered.configuration.stamp) } else { T7(t8Builder: t8Builder, t9Builder: t9Builder, aBuilder: aBuilder, bBuilder: bBuilder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_t8Builder(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T7_loopConfiguration: __safeDI_T7_LoopOverrides) -> T8 {
		            let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_T7_loopConfiguration.t7Builder.map { __safeDI_Entered(configuration: (), top: __safeDI_entered.top).entering(1, $0) } ?? __safeDI_Entered(configuration: (), top: __safeDI_entered.top).leavingOut.entering(1, T7.SafeDIMockConfiguration()), __safeDI_T7_loopConfiguration: __safeDI_T7_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T8(t7Builder: t7Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t7Builder, __safeDI_entered.configuration.stamp) } else { T8(t7Builder: t7Builder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>, __safeDI_T7_loopConfiguration: __safeDI_T7_LoopOverrides) -> A {
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_T7_loopConfiguration.bBuilder.map { __safeDI_Entered(configuration: (), top: __safeDI_entered.top).passing($0) } ?? __safeDI_Entered(configuration: (), top: __safeDI_entered.top).leavingOut.passing(B.SafeDIMockConfiguration()), __safeDI_T7_loopConfiguration: __safeDI_T7_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { A(bBuilder: bBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, __safeDI_entered.configuration.stamp) } else { A(bBuilder: bBuilder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>, __safeDI_T7_loopConfiguration: __safeDI_T7_LoopOverrides) -> B {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_T7_loopConfiguration.aBuilder.map { __safeDI_Entered(configuration: (), top: __safeDI_entered.top).passing($0) } ?? __safeDI_Entered(configuration: (), top: __safeDI_entered.top).leavingOut.passing(A.SafeDIMockConfiguration()), __safeDI_T7_loopConfiguration: __safeDI_T7_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { B(aBuilder: aBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, __safeDI_entered.configuration.stamp) } else { B(aBuilder: aBuilder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        let t9Builder = Instantiator<T9> { __safeDI_t9Builder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t9Builder)) }
		        let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.aBuilder), __safeDI_T7_loopConfiguration: __safeDI_T7_LoopOverrides(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder, t8Builder: safeDIOverrides.t8Builder, t7Builder: safeDIOverrides.t7Builder)) }
		        let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.bBuilder), __safeDI_T7_loopConfiguration: __safeDI_T7_LoopOverrides(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder, t8Builder: safeDIOverrides.t8Builder, t7Builder: safeDIOverrides.t7Builder)) }
		        let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.t8Builder), __safeDI_T7_loopConfiguration: __safeDI_T7_LoopOverrides(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder, t8Builder: safeDIOverrides.t8Builder, t7Builder: safeDIOverrides.t7Builder)) }
		        return T7(t8Builder: t8Builder, t9Builder: t9Builder, aBuilder: aBuilder, bBuilder: bBuilder, stamp: stamp)
		    }
		}
		#endif

		#if DEBUG
		extension T7 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            t9Builder: T9.SafeDIMockConfiguration = .init(),
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            bBuilder: B.SafeDIMockConfiguration = .init(),
		            stamp: Stamp = Stamp(),
		            _ safeDIBuilder: ((Instantiator<T8>, Instantiator<T9>, Instantiator<A>, Instantiator<B>, Stamp) -> T7)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t9Builder: t9Builder,
		                aBuilder: aBuilder,
		                bBuilder: bBuilder,
		                stamp: stamp,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var t9Builder: T9.SafeDIMockConfiguration { __safeDI_storage.t9Builder }
		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }
		        var stamp: Stamp { __safeDI_storage.stamp }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<T8>, Instantiator<T9>, Instantiator<A>, Instantiator<B>, Stamp) -> T7)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t9Builder: T9.SafeDIMockConfiguration,
		                aBuilder: A.SafeDIMockConfiguration,
		                bBuilder: B.SafeDIMockConfiguration,
		                stamp: Stamp,
		                safeDIBuilder: ((Instantiator<T8>, Instantiator<T9>, Instantiator<A>, Instantiator<B>, Stamp) -> T7)?
		            ) {
		                self.t9Builder = t9Builder
		                self.aBuilder = aBuilder
		                self.bBuilder = bBuilder
		                self.stamp = stamp
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let t9Builder: T9.SafeDIMockConfiguration
		            let aBuilder: A.SafeDIMockConfiguration
		            let bBuilder: B.SafeDIMockConfiguration
		            let stamp: Stamp
		            let safeDIBuilder: ((Instantiator<T8>, Instantiator<T9>, Instantiator<A>, Instantiator<B>, Stamp) -> T7)?
		        }
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("T7.mock()"),
				DifferentialValueProbe("T7.mock().t9Builder.instantiate().t7Builder.instantiate()"),
				DifferentialValueProbe("T7.mock().t9Builder.instantiate().t7Builder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("T7.mock().t9Builder.instantiate().t7Builder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe("T7.mock().t8Builder.instantiate().t7Builder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe("T7.mock(safeDIOverrides: .init(aBuilder: .init(stamp: Stamp()))).t9Builder.instantiate().t7Builder.instantiate().aBuilder.instantiate().stamp"),
				DifferentialValueProbe("T7.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().stamp"),
				DifferentialValueProbe("DefaultCount.value"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// The loop `T3` → `T0` → `T4` → `T3` has its home at the root, whose configuration holds `t3Builder`. `T2`, a level of
	/// another type, builds `T4` under `t4Builder` while `T0` builds it under `anyT4Builder`, so `T2` leaves out the member
	/// the root's configuration holds, beside members whose functions take no entered places. The `T3` made beneath `T4`
	/// beneath the `T0` that `T2`'s `T3` builds closes on `T2`'s `T3`, the nearest of its type, as 2.4.5's mock does, so it is
	/// handed the root's `t5Builder` rather than one its own function makes again.
	@Test
	mutating func mock_closesLoopOnNearestPlaceOfMember_whenLevelOfAnotherTypeLeavesOutMemberTheRootsConfigurationHolds() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(t3Builder: Instantiator<T3>, t5Builder: Instantiator<T5>, t2Builder: Instantiator<T2>) {
			        self.t3Builder = t3Builder
			        self.t5Builder = t5Builder
			        self.t2Builder = t2Builder
			    }
			    @Instantiated let t3Builder: Instantiator<T3>
			    @Instantiated let t5Builder: Instantiator<T5>
			    @Instantiated let t2Builder: Instantiator<T2>
			}
			""",
			"T0.swift": """
			@Instantiable
			public final class T0: Instantiable {
			    public init(anyT4Builder: Instantiator<T4>) {
			        self.anyT4Builder = anyT4Builder
			    }
			    @Instantiated let anyT4Builder: Instantiator<T4>
			}
			""",
			"T2.swift": """
			@Instantiable
			public final class T2: Instantiable {
			    public init(t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>) {
			        self.t3Builder = t3Builder
			        self.t4Builder = t4Builder
			    }
			    @Instantiated let t3Builder: Instantiator<T3>
			    @Instantiated let t4Builder: Instantiator<T4>
			}
			""",
			"T3.swift": """
			@Instantiable
			public final class T3: Instantiable {
			    public init(t0Builder: Instantiator<T0>, t5Builder: Instantiator<T5>) {
			        self.t0Builder = t0Builder
			        self.t5Builder = t5Builder
			    }
			    @Instantiated let t0Builder: Instantiator<T0>
			    @Received let t5Builder: Instantiator<T5>
			}
			""",
			"T4.swift": """
			@Instantiable
			public final class T4: Instantiable {
			    public init(t3Builder: Instantiator<T3>, t5Builder: Instantiator<T5>) {
			        self.t3Builder = t3Builder
			        self.t5Builder = t5Builder
			    }
			    @Instantiated let t3Builder: Instantiator<T3>
			    @Received let t5Builder: Instantiator<T5>
			}
			""",
			"T5.swift": """
			@Instantiable
			public final class T5: Instantiable {
			    public init(t3Builder: Instantiator<T3>?) {
			        self.t3Builder = t3Builder
			    }
			    @Received(onlyIfAvailable: true) let t3Builder: Instantiator<T3>?
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t3Builder: T3.SafeDIMockConfiguration = .init(),
		            t5Builder: ((Instantiator<T3>?) -> T5)? = nil,
		            t2Builder: T2.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t3Builder: t3Builder,
		                t5Builder: t5Builder,
		                t2Builder: t2Builder
		            )
		        }

		        var t3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }
		        var t5Builder: ((Instantiator<T3>?) -> T5)? { __safeDI_storage.t5Builder }
		        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t3Builder: T3.SafeDIMockConfiguration,
		                t5Builder: ((Instantiator<T3>?) -> T5)?,
		                t2Builder: T2.SafeDIMockConfiguration
		            ) {
		                self.t3Builder = t3Builder
		                self.t5Builder = t5Builder
		                self.t2Builder = t2Builder
		            }

		            let t3Builder: T3.SafeDIMockConfiguration
		            let t5Builder: ((Instantiator<T3>?) -> T5)?
		            let t2Builder: T2.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T3 {
		            let t5Builder = Instantiator<T5> {
		                __safeDI_t5Builder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder(t5Builder: t5Builder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t0Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t5Builder) } else { T3(t0Builder: t0Builder, t5Builder: t5Builder) }
		        }
		        func __safeDI_t0Builder(t5Builder: Instantiator<T5>, __safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T0 {
		            let anyT4Builder = Instantiator<T4> { __safeDI_anyT4Builder(t5Builder: t5Builder, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.anyT4Builder, nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anyT4Builder) } else { T0(anyT4Builder: anyT4Builder) }
		        }
		        func __safeDI_anyT4Builder(t5Builder: Instantiator<T5>, __safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T4 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, T3.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t5Builder) } else { T4(t3Builder: t3Builder, t5Builder: t5Builder) }
		        }
		        func __safeDI_t5Builder(__safeDI_Root_loopConfiguration: SafeDIOverrides) -> T5 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.t3Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = safeDIOverrides.t5Builder { safeDIBuilder(t3Builder) } else { T5(t3Builder: t3Builder) }
		        }
		        let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t3Builder), __safeDI_Root_loopConfiguration: .init(t3Builder: safeDIOverrides.t3Builder)) }
		        let t5Builder = Instantiator<T5> {
		            __safeDI_t5Builder(__safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        func __safeDI_t3Builder_(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T3 {
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder_(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t0Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t5Builder) } else { T3(t0Builder: t0Builder, t5Builder: t5Builder) }
		        }
		        func __safeDI_t0Builder_(__safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T0 {
		            let anyT4Builder = Instantiator<T4> { __safeDI_anyT4Builder_(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.anyT4Builder, nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anyT4Builder) } else { T0(anyT4Builder: anyT4Builder) }
		        }
		        func __safeDI_anyT4Builder_(__safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T4 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder_(__safeDI_entered: __safeDI_entered.entering(0, T3.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t5Builder) } else { T4(t3Builder: t3Builder, t5Builder: t5Builder) }
		        }
		        func __safeDI_t4Builder(__safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>) -> T4 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder_(__safeDI_entered: __safeDI_entered.entering(0, T3.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: .init()) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t5Builder) } else { T4(t3Builder: t3Builder, t5Builder: t5Builder) }
		        }
		        func __safeDI_t2Builder(safeDIOverrides: T2.SafeDIMockConfiguration) -> T2 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder_(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t3Builder), __safeDI_Root_loopConfiguration: .init(t3Builder: safeDIOverrides.t3Builder)) }
		            let t4Builder = Instantiator<T4> { __safeDI_t4Builder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.t4Builder)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(t3Builder, t4Builder) } else { T2(t3Builder: t3Builder, t4Builder: t4Builder) }
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder(safeDIOverrides: safeDIOverrides.t2Builder)
		        }
		        return Root(t3Builder: t3Builder, t5Builder: t5Builder, t2Builder: t2Builder)
		    }
		}
		#endif
		""")
	}

	/// A loop of `@Sendable` builders the mock root declares binds each member's local before the first member, as the walk does.
	@Test
	mutating func mock_laysOutLoopAsTheWalkWritesIt_whenRootDeclaresLoopOfSendableBuilders() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Instantiated let bBuilder: SendableInstantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: SendableInstantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let bBuilder: SendableInstantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: SendableInstantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: SendableInstantiator<A>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == walkOutput.mockFiles["Root+SafeDIMock.swift"])
	}

	/// A loop at a level below the root: each member takes the level's configuration after its own and hands each member it makes again that member's field of it (approved difference 16).
	@Test
	mutating func mock_handsMembersTheirLevelsConfiguration_whenLoopIsAtLevelBelowRoot() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holder: Holder) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			    @Instantiated let cBuilder: Instantiator<C>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>, leaf: Leaf) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let bBuilder: Instantiator<B>
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>, cBuilder: Instantiator<C>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: Instantiator<A>
			    @Received let cBuilder: Instantiator<C>
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.holder = holder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_aBuilder(safeDIOverrides: A.SafeDIMockConfiguration, __safeDI_Holder_loopConfiguration: Holder.SafeDIMockConfiguration) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.bBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(bBuilder, leaf) } else { A(bBuilder: bBuilder, leaf: leaf) }
		        }
		        func __safeDI_bBuilder(safeDIOverrides: ((Instantiator<A>, Instantiator<C>) -> B)?, __safeDI_Holder_loopConfiguration: Holder.SafeDIMockConfiguration) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.aBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.cBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(aBuilder, cBuilder) } else { B(aBuilder: aBuilder, cBuilder: cBuilder) }
		        }
		        func __safeDI_cBuilder(safeDIOverrides: ((Instantiator<A>) -> C)?, __safeDI_Holder_loopConfiguration: Holder.SafeDIMockConfiguration) -> C {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.aBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(aBuilder) } else { C(aBuilder: aBuilder) }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder, __safeDI_Holder_loopConfiguration: safeDIOverrides)
		            }
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: safeDIOverrides.bBuilder, __safeDI_Holder_loopConfiguration: safeDIOverrides)
		            }
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder(safeDIOverrides: safeDIOverrides.cBuilder, __safeDI_Holder_loopConfiguration: safeDIOverrides)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder, cBuilder) } else { Holder(aBuilder: aBuilder, bBuilder: bBuilder, cBuilder: cBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(holder: holder)
		    }
		}
		#endif
		""")
	}

	/// A loop at the root with a configured member: each member that makes again a member taking overrides takes `mock()`'s, so the members' functions read them where the walk reads `mock()`'s parameter.
	@Test
	mutating func mock_handsMembersMocksOverrides_whenLoopAtRootHasConfiguredMember() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>, leaf: Leaf) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let bBuilder: Instantiator<B>
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            bBuilder: ((Instantiator<A>) -> B)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder,
		                bBuilder: bBuilder
		            )
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        var bBuilder: ((Instantiator<A>) -> B)? { __safeDI_storage.bBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: A.SafeDIMockConfiguration,
		                bBuilder: ((Instantiator<A>) -> B)?
		            ) {
		                self.aBuilder = aBuilder
		                self.bBuilder = bBuilder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		            let bBuilder: ((Instantiator<A>) -> B)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_aBuilder(safeDIOverrides: A.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(bBuilder, leaf) } else { A(bBuilder: bBuilder, leaf: leaf) }
		        }
		        func __safeDI_bBuilder(__safeDI_Root_loopConfiguration: SafeDIOverrides) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.aBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides.bBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder, __safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        let bBuilder = Instantiator<B> {
		            __safeDI_bBuilder(__safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        return Root(aBuilder: aBuilder, bBuilder: bBuilder)
		    }
		}
		#endif
		""")
	}

	/// A property whose builder function is named as the level's argument would be: the argument takes a trailing underscore.
	@Test
	mutating func mock_namesLevelArgumentApart_whenPropertyLabelMatchesItsName() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holder: Holder) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, Holder_loopConfiguration: Instantiator<Leaf>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			    @Instantiated let Holder_loopConfiguration: Instantiator<Leaf>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.holder = holder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_aBuilder(safeDIOverrides: ((Instantiator<B>) -> A)?, __safeDI_Holder_loopConfiguration_: Holder.SafeDIMockConfiguration) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration_.bBuilder, __safeDI_Holder_loopConfiguration_: __safeDI_Holder_loopConfiguration_)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
		        }
		        func __safeDI_bBuilder(safeDIOverrides: ((Instantiator<A>) -> B)?, __safeDI_Holder_loopConfiguration_: Holder.SafeDIMockConfiguration) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration_.aBuilder, __safeDI_Holder_loopConfiguration_: __safeDI_Holder_loopConfiguration_)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        func __safeDI_Holder_loopConfiguration(safeDIOverrides: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder, __safeDI_Holder_loopConfiguration_: safeDIOverrides)
		            }
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: safeDIOverrides.bBuilder, __safeDI_Holder_loopConfiguration_: safeDIOverrides)
		            }
		            let Holder_loopConfiguration = Instantiator<Leaf> {
		                __safeDI_Holder_loopConfiguration(safeDIOverrides: safeDIOverrides.Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder, Holder_loopConfiguration) } else { Holder(aBuilder: aBuilder, bBuilder: bBuilder, Holder_loopConfiguration: Holder_loopConfiguration) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(holder: holder)
		    }
		}
		#endif
		""")
	}

	/// Two levels whose types spell one identifier (`Outer.Holder`, `Outer_Holder`): the level claimed second takes a trailing underscore.
	@Test
	mutating func mock_namesLevelArgumentsApart_whenNestedTypeAndTopLevelTypeShareIdentifier() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(outerHolder: Outer.Holder, flatHolder: Outer_Holder) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let outerHolder: Outer.Holder
			    @Instantiated let flatHolder: Outer_Holder
			}
			""",
			"""
			public enum Outer {}
			extension Outer {
			@Instantiable
			public final class Holder: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			}
			""",
			"""
			@Instantiable
			public final class Outer_Holder: Instantiable {
			    public init(cBuilder: Instantiator<C>, dBuilder: Instantiator<D>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let cBuilder: Instantiator<C>
			    @Instantiated let dBuilder: Instantiator<D>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable {
			    public init(dBuilder: Instantiator<D>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let dBuilder: Instantiator<D>
			}
			""",
			"""
			@Instantiable
			public final class D: Instantiable {
			    public init(cBuilder: Instantiator<C>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let cBuilder: Instantiator<C>
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            outerHolder: Outer.Holder.SafeDIMockConfiguration = .init(),
		            flatHolder: Outer_Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                outerHolder: outerHolder,
		                flatHolder: flatHolder
		            )
		        }

		        var outerHolder: Outer.Holder.SafeDIMockConfiguration { __safeDI_storage.outerHolder }
		        var flatHolder: Outer_Holder.SafeDIMockConfiguration { __safeDI_storage.flatHolder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                outerHolder: Outer.Holder.SafeDIMockConfiguration,
		                flatHolder: Outer_Holder.SafeDIMockConfiguration
		            ) {
		                self.outerHolder = outerHolder
		                self.flatHolder = flatHolder
		            }

		            let outerHolder: Outer.Holder.SafeDIMockConfiguration
		            let flatHolder: Outer_Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_aBuilder(safeDIOverrides: ((Instantiator<B>) -> A)?, __safeDI_Outer_Holder_loopConfiguration: Outer.Holder.SafeDIMockConfiguration) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_Outer_Holder_loopConfiguration.bBuilder, __safeDI_Outer_Holder_loopConfiguration: __safeDI_Outer_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
		        }
		        func __safeDI_bBuilder(safeDIOverrides: ((Instantiator<A>) -> B)?, __safeDI_Outer_Holder_loopConfiguration: Outer.Holder.SafeDIMockConfiguration) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_Outer_Holder_loopConfiguration.aBuilder, __safeDI_Outer_Holder_loopConfiguration: __safeDI_Outer_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        func __safeDI_outerHolder(safeDIOverrides: Outer.Holder.SafeDIMockConfiguration) -> Outer.Holder {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder, __safeDI_Outer_Holder_loopConfiguration: safeDIOverrides)
		            }
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: safeDIOverrides.bBuilder, __safeDI_Outer_Holder_loopConfiguration: safeDIOverrides)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { Outer.Holder(aBuilder: aBuilder, bBuilder: bBuilder) }
		        }
		        let outerHolder: Outer.Holder = __safeDI_outerHolder(safeDIOverrides: safeDIOverrides.outerHolder)
		        func __safeDI_cBuilder(safeDIOverrides: ((Instantiator<D>) -> C)?, __safeDI_Outer_Holder_loopConfiguration_: Outer_Holder.SafeDIMockConfiguration) -> C {
		            let dBuilder = Instantiator<D> {
		                __safeDI_dBuilder(safeDIOverrides: __safeDI_Outer_Holder_loopConfiguration_.dBuilder, __safeDI_Outer_Holder_loopConfiguration_: __safeDI_Outer_Holder_loopConfiguration_)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(dBuilder) } else { C(dBuilder: dBuilder) }
		        }
		        func __safeDI_dBuilder(safeDIOverrides: ((Instantiator<C>) -> D)?, __safeDI_Outer_Holder_loopConfiguration_: Outer_Holder.SafeDIMockConfiguration) -> D {
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder(safeDIOverrides: __safeDI_Outer_Holder_loopConfiguration_.cBuilder, __safeDI_Outer_Holder_loopConfiguration_: __safeDI_Outer_Holder_loopConfiguration_)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(cBuilder) } else { D(cBuilder: cBuilder) }
		        }
		        func __safeDI_flatHolder(safeDIOverrides: Outer_Holder.SafeDIMockConfiguration) -> Outer_Holder {
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder(safeDIOverrides: safeDIOverrides.cBuilder, __safeDI_Outer_Holder_loopConfiguration_: safeDIOverrides)
		            }
		            let dBuilder = Instantiator<D> {
		                __safeDI_dBuilder(safeDIOverrides: safeDIOverrides.dBuilder, __safeDI_Outer_Holder_loopConfiguration_: safeDIOverrides)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(cBuilder, dBuilder) } else { Outer_Holder(cBuilder: cBuilder, dBuilder: dBuilder) }
		        }
		        let flatHolder: Outer_Holder = __safeDI_flatHolder(safeDIOverrides: safeDIOverrides.flatHolder)
		        return Root(outerHolder: outerHolder, flatHolder: flatHolder)
		    }
		}
		#endif
		""")
	}

	/// A loop of two members that take their level’s overrides, built at two levels of different types, is laid out: each
	/// member's one function takes the overrides of the level declared first, and the other level hands it a value of that
	/// type made of its own fields for the loop's members.
	@Test
	mutating func mock_handsOtherLevelAConfigurationOfTheFirstLevelsType_whenLoopIsBuiltAtTwoLevels() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holder: Holder, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let holder: Holder
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>, leaf: Leaf) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let bBuilder: Instantiator<B>
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>, leaf: Leaf) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: Instantiator<A>
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init(),
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            bBuilder: B.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder,
		                aBuilder: aBuilder,
		                bBuilder: bBuilder
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }
		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration,
		                aBuilder: A.SafeDIMockConfiguration,
		                bBuilder: B.SafeDIMockConfiguration
		            ) {
		                self.holder = holder
		                self.aBuilder = aBuilder
		                self.bBuilder = bBuilder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		            let aBuilder: A.SafeDIMockConfiguration
		            let bBuilder: B.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_aBuilder(safeDIOverrides: A.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.bBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(bBuilder, leaf) } else { A(bBuilder: bBuilder, leaf: leaf) }
		        }
		        func __safeDI_bBuilder(safeDIOverrides: B.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.aBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder, leaf) } else { B(aBuilder: aBuilder, leaf: leaf) }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder, __safeDI_Root_loopConfiguration: .init(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder))
		            }
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: safeDIOverrides.bBuilder, __safeDI_Root_loopConfiguration: .init(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder))
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { Holder(aBuilder: aBuilder, bBuilder: bBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder, __safeDI_Root_loopConfiguration: .init(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder))
		        }
		        let bBuilder = Instantiator<B> {
		            __safeDI_bBuilder(safeDIOverrides: safeDIOverrides.bBuilder, __safeDI_Root_loopConfiguration: .init(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder))
		        }
		        return Root(holder: holder, aBuilder: aBuilder, bBuilder: bBuilder)
		    }
		}
		#endif
		""")
	}

	/// A loop whose members one of its levels builds only some of: that level builds its member beside no other member of
	/// the loop, a variant that makes no member again and reads the wrapper above it, so its function takes no level's
	/// overrides, while the members at the loop's own level take that level's.
	@Test
	mutating func mock_laysOutLoop_whenLevelBuildsOnlySomeOfItsMembers() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, holder: Holder) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			    @Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>, leaf: Leaf) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let bBuilder: Instantiator<B>
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>, leaf: Leaf) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: Instantiator<A>
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            bBuilder: B.SafeDIMockConfiguration = .init(),
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder,
		                bBuilder: bBuilder,
		                holder: holder
		            )
		        }

		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }
		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: A.SafeDIMockConfiguration,
		                bBuilder: B.SafeDIMockConfiguration,
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		                self.bBuilder = bBuilder
		                self.holder = holder
		            }

		            let aBuilder: A.SafeDIMockConfiguration
		            let bBuilder: B.SafeDIMockConfiguration
		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_aBuilder(safeDIOverrides: A.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.bBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(bBuilder, leaf) } else { A(bBuilder: bBuilder, leaf: leaf) }
		        }
		        func __safeDI_bBuilder(safeDIOverrides: B.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.aBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder, leaf) } else { B(aBuilder: aBuilder, leaf: leaf) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder, __safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        let bBuilder = Instantiator<B> {
		            __safeDI_bBuilder(safeDIOverrides: safeDIOverrides.bBuilder, __safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        func __safeDI_aBuilder_(safeDIOverrides: A.SafeDIMockConfiguration) -> A {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(bBuilder, leaf) } else { A(bBuilder: bBuilder, leaf: leaf) }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder_(safeDIOverrides: safeDIOverrides.aBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder) } else { Holder(aBuilder: aBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(aBuilder: aBuilder, bBuilder: bBuilder, holder: holder)
		    }
		}
		#endif
		""")
	}

	/// A loop of `@Sendable` builders below the root: a configuration that is not `Sendable` cannot cross into the
	/// members' functions, so `mock()` declares a `Sendable` struct of the members' overrides, which the level makes of
	/// the locals it reads them into and each member's function hands on.
	@Test
	mutating func mock_handsMembersTheirLevelsSendableStruct_whenSendableLoopIsAtLevelBelowRoot() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holder: Holder) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Instantiated let bBuilder: SendableInstantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: SendableInstantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let bBuilder: SendableInstantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: SendableInstantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: SendableInstantiator<A>
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.holder = holder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Holder_LoopOverrides: Sendable {
		            let aBuilder: (@Sendable (SendableInstantiator<B>) -> A)?
		            let bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?
		        }
		        @Sendable nonisolated func __safeDI_aBuilder(safeDIOverrides: (@Sendable (SendableInstantiator<B>) -> A)?, __safeDI_Holder_loopConfiguration: __safeDI_Holder_LoopOverrides) -> A {
		            let bBuilder = SendableInstantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.bBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(safeDIOverrides: (@Sendable (SendableInstantiator<A>) -> B)?, __safeDI_Holder_loopConfiguration: __safeDI_Holder_LoopOverrides) -> B {
		            let aBuilder = SendableInstantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.aBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let __safeDI_aBuilder__safeDIBuilder = safeDIOverrides.aBuilder
		            let __safeDI_bBuilder__safeDIBuilder = safeDIOverrides.bBuilder
		            let __safeDI_Holder_loopConfiguration = __safeDI_Holder_LoopOverrides(aBuilder: __safeDI_aBuilder__safeDIBuilder, bBuilder: __safeDI_bBuilder__safeDIBuilder)
		            let aBuilder = SendableInstantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_aBuilder__safeDIBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            let bBuilder = SendableInstantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_bBuilder__safeDIBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { Holder(aBuilder: aBuilder, bBuilder: bBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(holder: holder)
		    }
		}
		#endif
		""")
	}

	/// A loop of `@Sendable` builders below a root on the main actor, in a module whose declarations default to the main
	/// actor, with a member on the main actor: the struct `mock()` declares is `nonisolated`, so the members' `nonisolated`
	/// functions read it, and the mock compiles in Swift 6 mode.
	@Test
	mutating func mock_compilesMembersSendableStruct_whenModuleDefaultsToMainActorAndMemberIsOnMainActor() async throws {
		let fixture = [
			"""
			@MainActor
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }
			    @Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Instantiated let bBuilder: SendableInstantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, Sendable {
			    public init(bBuilder: SendableInstantiator<B>) {
			        self.bBuilder = bBuilder
			    }
			    @Received let bBuilder: SendableInstantiator<B>
			}
			""",
			"""
			@MainActor
			@Instantiable
			public final class B: Instantiable {
			    nonisolated public init(aBuilder: SendableInstantiator<A>) {
			        self.aBuilder = aBuilder
			    }
			    @Received let aBuilder: SendableInstantiator<A>
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: fixture,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				verificationCompilerSettings: VerificationCompilerSettings(defaultIsolation: "MainActor"),
			)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.holder = holder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Holder_LoopOverrides: Sendable {
		            let aBuilder: (@Sendable (SendableInstantiator<B>) -> A)?
		            let bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?
		        }
		        @Sendable nonisolated func __safeDI_aBuilder(safeDIOverrides: (@Sendable (SendableInstantiator<B>) -> A)?, __safeDI_Holder_loopConfiguration: __safeDI_Holder_LoopOverrides) -> A {
		            let bBuilder = SendableInstantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.bBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(safeDIOverrides: (@Sendable (SendableInstantiator<A>) -> B)?, __safeDI_Holder_loopConfiguration: __safeDI_Holder_LoopOverrides) -> B {
		            let aBuilder = SendableInstantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.aBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let __safeDI_aBuilder__safeDIBuilder = safeDIOverrides.aBuilder
		            let __safeDI_bBuilder__safeDIBuilder = safeDIOverrides.bBuilder
		            let __safeDI_Holder_loopConfiguration = __safeDI_Holder_LoopOverrides(aBuilder: __safeDI_aBuilder__safeDIBuilder, bBuilder: __safeDI_bBuilder__safeDIBuilder)
		            let aBuilder = SendableInstantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_aBuilder__safeDIBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            let bBuilder = SendableInstantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_bBuilder__safeDIBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { Holder(aBuilder: aBuilder, bBuilder: bBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(holder: holder)
		    }
		}
		#endif
		""")
	}

	/// A level that builds a loop of `@Sendable` builders and a loop of plain ones hands the plain loop its configuration
	/// and the `@Sendable` loop its struct, under a name claimed apart from the configuration's.
	@Test
	mutating func mock_laysOutLoops_whenLevelBuildsSendableLoopBesidePlainLoop() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holder: Holder) { self.holder = holder }
			    @Instantiated let holder: Holder
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, cBuilder: Instantiator<C>, dBuilder: Instantiator<D>) { self.aBuilder = aBuilder; self.bBuilder = bBuilder; self.cBuilder = cBuilder; self.dBuilder = dBuilder }
			    @Instantiated let aBuilder: SendableInstantiator<A>
			    @Instantiated let bBuilder: SendableInstantiator<B>
			    @Instantiated let cBuilder: Instantiator<C>
			    @Instantiated let dBuilder: Instantiator<D>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: SendableInstantiator<B>) { self.bBuilder = bBuilder }
			    @Received let bBuilder: SendableInstantiator<B>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: SendableInstantiator<A>) { self.aBuilder = aBuilder }
			    @Received let aBuilder: SendableInstantiator<A>
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable {
			    public init(dBuilder: Instantiator<D>) { self.dBuilder = dBuilder }
			    @Received let dBuilder: Instantiator<D>
			}
			""",
			"D.swift": """
			@Instantiable
			public final class D: Instantiable {
			    public init(cBuilder: Instantiator<C>) { self.cBuilder = cBuilder }
			    @Received let cBuilder: Instantiator<C>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.holder = holder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Holder_LoopOverrides: Sendable {
		            let aBuilder: (@Sendable (SendableInstantiator<B>) -> A)?
		            let bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?
		        }
		        @Sendable nonisolated func __safeDI_aBuilder(safeDIOverrides: (@Sendable (SendableInstantiator<B>) -> A)?, __safeDI_Holder_loopConfiguration_: __safeDI_Holder_LoopOverrides) -> A {
		            let bBuilder = SendableInstantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration_.bBuilder, __safeDI_Holder_loopConfiguration_: __safeDI_Holder_loopConfiguration_)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_bBuilder(safeDIOverrides: (@Sendable (SendableInstantiator<A>) -> B)?, __safeDI_Holder_loopConfiguration_: __safeDI_Holder_LoopOverrides) -> B {
		            let aBuilder = SendableInstantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration_.aBuilder, __safeDI_Holder_loopConfiguration_: __safeDI_Holder_loopConfiguration_)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        func __safeDI_cBuilder(safeDIOverrides: ((Instantiator<D>) -> C)?, __safeDI_Holder_loopConfiguration: Holder.SafeDIMockConfiguration) -> C {
		            let dBuilder = Instantiator<D> {
		                __safeDI_dBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.dBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(dBuilder) } else { C(dBuilder: dBuilder) }
		        }
		        func __safeDI_dBuilder(safeDIOverrides: ((Instantiator<C>) -> D)?, __safeDI_Holder_loopConfiguration: Holder.SafeDIMockConfiguration) -> D {
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.cBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(cBuilder) } else { D(cBuilder: cBuilder) }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let __safeDI_aBuilder__safeDIBuilder = safeDIOverrides.aBuilder
		            let __safeDI_bBuilder__safeDIBuilder = safeDIOverrides.bBuilder
		            let __safeDI_Holder_loopConfiguration_ = __safeDI_Holder_LoopOverrides(aBuilder: __safeDI_aBuilder__safeDIBuilder, bBuilder: __safeDI_bBuilder__safeDIBuilder)
		            let aBuilder = SendableInstantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_aBuilder__safeDIBuilder, __safeDI_Holder_loopConfiguration_: __safeDI_Holder_loopConfiguration_)
		            }
		            let bBuilder = SendableInstantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_bBuilder__safeDIBuilder, __safeDI_Holder_loopConfiguration_: __safeDI_Holder_loopConfiguration_)
		            }
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder(safeDIOverrides: safeDIOverrides.cBuilder, __safeDI_Holder_loopConfiguration: safeDIOverrides)
		            }
		            let dBuilder = Instantiator<D> {
		                __safeDI_dBuilder(safeDIOverrides: safeDIOverrides.dBuilder, __safeDI_Holder_loopConfiguration: safeDIOverrides)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder, cBuilder, dBuilder) } else { Holder(aBuilder: aBuilder, bBuilder: bBuilder, cBuilder: cBuilder, dBuilder: dBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(holder: holder)
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [DifferentialValueProbe("Root.mock()")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A ring of k `@Sendable` members at a level is handed one struct of k fields: the mock's lines grow by the same
	/// count each time k grows by the same count, at 8, 16 and 32 members. This test's subject is a size, so it counts
	/// lines rather than spelling three mocks of hundreds of lines each.
	@Test
	mutating func mock_growsLinearlyInMembers_whenSendableLoopMembersTakeTheirLevelsStruct() async throws {
		var lineCounts = [Int]()
		for memberCount in [8, 16, 32] {
			var holderParameters = [String]()
			var holderProperties = [String]()
			var fixture = [String]()
			for index in 0..<memberCount {
				holderParameters.append("m\(index)Builder: SendableInstantiator<M\(index)>")
				holderProperties.append("    @Instantiated let m\(index)Builder: SendableInstantiator<M\(index)>")
				let next = (index + 1) % memberCount
				fixture.append("""
				@Instantiable
				public final class M\(index): Instantiable {
				    public init(m\(next)Builder: SendableInstantiator<M\(next)>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }
				    @Received let m\(next)Builder: SendableInstantiator<M\(next)>
				}
				""")
			}
			fixture.append("""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holder: Holder) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let holder: Holder
			}
			""")
			fixture.append("""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(\(holderParameters.joined(separator: ", "))) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			\(holderProperties.joined(separator: "\n"))
			}
			""")
			let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
			#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
			let mock = try #require(output.mockFiles["Root+SafeDIMock.swift"])
			lineCounts.append(mock.split(separator: "\n", omittingEmptySubsequences: false).count)
		}
		#expect(lineCounts.count == 3)
		#expect(lineCounts[2] - lineCounts[1] == 2 * (lineCounts[1] - lineCounts[0]), "\(lineCounts)")
	}

	/// A loop closed through a rename its level declares is laid out at the loop's level: the member that receives the rename
	/// makes again the builder the rename names, under the rename's label, with that builder's override.
	@Test
	mutating func mock_laysOutLoopAtItsLevel_whenMemberIsReceivedUnderRenameItsLevelDeclares() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holder: Holder) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, otherBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			    @Received(fulfilledByDependencyNamed: "aBuilder", ofType: Instantiator<A>.self) let otherBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(otherBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let otherBuilder: Instantiator<A>
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.holder = holder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_aBuilder(safeDIOverrides: ((Instantiator<B>) -> A)?, __safeDI_Holder_loopConfiguration: Holder.SafeDIMockConfiguration) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.bBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(bBuilder) } else { A(bBuilder: bBuilder) }
		        }
		        func __safeDI_bBuilder(safeDIOverrides: ((Instantiator<A>) -> B)?, __safeDI_Holder_loopConfiguration: Holder.SafeDIMockConfiguration) -> B {
		            let otherBuilder: Instantiator<A> = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: __safeDI_Holder_loopConfiguration.aBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(otherBuilder) } else { B(otherBuilder: otherBuilder) }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder, __safeDI_Holder_loopConfiguration: safeDIOverrides)
		            }
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: safeDIOverrides.bBuilder, __safeDI_Holder_loopConfiguration: safeDIOverrides)
		            }
		            let otherBuilder: Instantiator<A> = aBuilder // Declared as Holder.otherBuilder
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder, otherBuilder) } else { Holder(aBuilder: aBuilder, bBuilder: bBuilder, otherBuilder: otherBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(holder: holder)
		    }
		}
		#endif
		""")
	}

	/// Each member's override at a loop's level, set in turn and then all together, is read on every lap: the values
	/// equal the walk's after the loop is walked twice. In `cycle`, a type of a world with a cycle receives a builder the
	/// cycle builds, whose loop the records rebind. In `selfAtLevelOnCycle`, a member that makes only itself again is
	/// built by a level on a cycle of the mock, and each lap enters the cycle again. In `leftOutAtLevelOnCycle`, a level on
	/// a cycle of the mock builds the loop, and its configuration leaves one member out. In `sendableLevel`, the members are `@Sendable`, and are handed the
	/// `Sendable` struct their level makes of its overrides. In `sendableLevelOnCycle`, a level on a cycle of the mock, whose
	/// function takes the places entered, builds a `@Sendable` member, whose override local it binds once, of the
	/// configuration it is handed. In `rootTypeIsMemberBuiltAfterItsMate`, the mock root's type is a member that the loop's
	/// last type builds after the mate that receives it only if available: the mate's `_received` function makes the root's
	/// type again first and hands it on, where the body holds no such builder yet. In
	/// `sendableRootTypeIsMemberBuiltAfterItsMate`, the members are `@Sendable`: the root's type has no configuration, and
	/// the loop's last type, a level of another type than the root, hands the struct of the root's level made afresh. In
	/// `sendableMemberBuiltAfterItsMateBeneathRoot`, the same loop sits beneath a mock root that builds its first type: the
	/// last type hands the struct of the root's level with the root's own field that both levels keep, as its body holds it.
	/// In `sendableMateBuiltAfterMemberAtRoot`, the mock root builds a `@Sendable` member and then its mate, whose override
	/// the root's function takes with the places entered: the struct of the root's level reads that override's local. In
	/// `sendableMembersAtRootAndAtLevelOfAnotherType`, the root and a level of another type each build both `@Sendable`
	/// members: the level hands its members' builders the struct of its own `Sendable` locals, never of its overrides, which
	/// a `@Sendable` builder cannot capture.
	@Test(arguments: ["level", "sendableLevel", "root", "twoLevels", "twoTypes", "cycle", "selfAtLevelOnCycle", "leftOutAtLevelOnCycle", "sendableLevelOnCycle", "rootTypeIsMember", "rootTypeIsMemberBuiltAfterItsMate", "sendableRootTypeIsMemberBuiltAfterItsMate", "sendableMemberBuiltAfterItsMateBeneathRoot", "sendableMateBuiltAfterMemberAtRoot", "sendableMembersAtRootAndAtLevelOfAnotherType"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenEveryMemberOfLoopIsOverriddenOnEveryLap(name: String) async throws {
		let fixture = try #require(Self.valueFixtures[name])
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let (probes, markers) = try #require(Self.valueProbes[name])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
		// Every override was read: each marks the value its closure built.
		for marker in markers {
			#expect(comparison.featureDescription.contains("\"\(marker)\""), "No value is marked \(marker):\n\(comparison.featureDescription)")
		}
	}

	/// A member that makes only itself again, built by a level on a cycle of the mock, takes no level's configuration: its
	/// rebinding hands its function the places the function was handed, so the root is laid out from its records.
	@Test
	mutating func mock_handsRebindingThePlacesItsFunctionWasHanded_whenMemberMakingOnlyItselfAgainIsBuiltByLevelOnCycle() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let bBuilder: Instantiator<B>
			    @Received(onlyIfAvailable: true) let cBuilder: Instantiator<C>?
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(cBuilder: Instantiator<C>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let cBuilder: Instantiator<C>
			}
			""",
			"""
			@Instantiable
			public final class C: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["A+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension A {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            bBuilder: B.SafeDIMockConfiguration = .init(),
		            cBuilder: Instantiator<C>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                bBuilder: bBuilder
		            )
		            self.cBuilder = cBuilder
		        }

		        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }
		        let cBuilder: Instantiator<C>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                bBuilder: B.SafeDIMockConfiguration
		            ) {
		                self.bBuilder = bBuilder
		            }

		            let bBuilder: B.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> A {
		        let cBuilder: Instantiator<C>? = safeDIOverrides.cBuilder
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.cBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cBuilder) } else { B(cBuilder: cBuilder) }
		        }
		        func __safeDI_cBuilder(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered) }
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(cBuilder: cBuilder, __safeDI_entered: __safeDI_entered.entering(2, A.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder) } else { C(aBuilder: aBuilder) }
		        }
		        func __safeDI_aBuilder(cBuilder: Instantiator<C>?, __safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.bBuilder)) }
		            return A(bBuilder: bBuilder, cBuilder: cBuilder)
		        }
		        let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.bBuilder)) }
		        return A(bBuilder: bBuilder, cBuilder: cBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension A {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            bBuilder: B.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<B>, Instantiator<C>?) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                bBuilder: bBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<B>, Instantiator<C>?) -> A)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                bBuilder: B.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<B>, Instantiator<C>?) -> A)?
		            ) {
		                self.bBuilder = bBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let bBuilder: B.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<B>, Instantiator<C>?) -> A)?
		        }
		    }
		}
		#endif
		""")
	}

	/// A loop built by a level on a cycle of the mock, whose configuration leaves out its edge to a member, has one function
	/// per member: a member makes the one left out again with an empty configuration, as the walk builds it beneath such an
	/// edge, and hands it the places entered, so that its builder of the level closes on the level as the walk's does; the
	/// member that makes it again, which a closure overrides, takes that closure with the places. So the root is laid out
	/// from its records.
	@Test
	mutating func mock_makesMemberAgainWithNoOverride_whenLevelOnCycleLeavesMemberOutOfItsConfiguration() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class A: Instantiable {
			    public init(holderBuilder: Instantiator<Holder>, bBuilder: Instantiator<B>?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let holderBuilder: Instantiator<Holder>
			    @Received(onlyIfAvailable: true) let bBuilder: Instantiator<B>?
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["A+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension A {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holderBuilder: Holder.SafeDIMockConfiguration = .init(),
		            bBuilder: Instantiator<B>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holderBuilder: holderBuilder
		            )
		            self.bBuilder = bBuilder
		        }

		        var holderBuilder: Holder.SafeDIMockConfiguration { __safeDI_storage.holderBuilder }
		        let bBuilder: Instantiator<B>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holderBuilder: Holder.SafeDIMockConfiguration
		            ) {
		                self.holderBuilder = holderBuilder
		            }

		            let holderBuilder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> A {
		        let bBuilder: Instantiator<B>? = safeDIOverrides.bBuilder
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_holderBuilder(__safeDI_entered: __safeDI_Entered<Holder.SafeDIMockConfiguration>) -> Holder {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration()), __safeDI_Holder_loopConfiguration: __safeDI_entered.configuration) }
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.bBuilder), __safeDI_Holder_loopConfiguration: __safeDI_entered.configuration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { Holder(aBuilder: aBuilder, bBuilder: bBuilder) }
		        }
		        func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>, __safeDI_Holder_loopConfiguration: Holder.SafeDIMockConfiguration) -> A {
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_Holder_loopConfiguration.bBuilder), __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration) }
		            let holderBuilder = Instantiator<Holder> { __safeDI_holderBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.holderBuilder)) }
		            return A(holderBuilder: holderBuilder, bBuilder: bBuilder)
		        }
		        func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<((Instantiator<A>) -> B)?>, __safeDI_Holder_loopConfiguration: Holder.SafeDIMockConfiguration) -> B {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration()), __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        let holderBuilder = Instantiator<Holder> { __safeDI_holderBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.holderBuilder)) }
		        return A(holderBuilder: holderBuilder, bBuilder: bBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension A {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            holderBuilder: Holder.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Holder>, Instantiator<B>?) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holderBuilder: holderBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var holderBuilder: Holder.SafeDIMockConfiguration { __safeDI_storage.holderBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Holder>, Instantiator<B>?) -> A)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holderBuilder: Holder.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Holder>, Instantiator<B>?) -> A)?
		            ) {
		                self.holderBuilder = holderBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let holderBuilder: Holder.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Holder>, Instantiator<B>?) -> A)?
		        }
		    }
		}
		#endif
		""")
	}

	/// A member that makes only itself again, built at two levels whose configurations are of two types, takes no level's
	/// configuration: its rebinding hands its function the overrides the function was handed, which the walk's copy at
	/// each level reads.
	@Test
	mutating func mock_handsRebindingItsOwnOverrides_whenMemberMakingOnlyItselfAgainIsBuiltAtTwoLevels() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(holderBuilder: Instantiator<Holder>, aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let holderBuilder: Instantiator<Holder>
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(aBuilder: Instantiator<A>, leaf: Leaf) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: Instantiator<A>
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holderBuilder: Holder.SafeDIMockConfiguration = .init(),
		            aBuilder: A.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holderBuilder: holderBuilder,
		                aBuilder: aBuilder
		            )
		        }

		        var holderBuilder: Holder.SafeDIMockConfiguration { __safeDI_storage.holderBuilder }
		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holderBuilder: Holder.SafeDIMockConfiguration,
		                aBuilder: A.SafeDIMockConfiguration
		            ) {
		                self.holderBuilder = holderBuilder
		                self.aBuilder = aBuilder
		            }

		            let holderBuilder: Holder.SafeDIMockConfiguration
		            let aBuilder: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_aBuilder(safeDIOverrides: A.SafeDIMockConfiguration) -> A {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides)
		            }
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder, leaf) } else { A(aBuilder: aBuilder, leaf: leaf) }
		        }
		        func __safeDI_holderBuilder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilder) } else { Holder(aBuilder: aBuilder) }
		        }
		        let holderBuilder = Instantiator<Holder> {
		            __safeDI_holderBuilder(safeDIOverrides: safeDIOverrides.holderBuilder)
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(safeDIOverrides: safeDIOverrides.aBuilder)
		        }
		        return Root(holderBuilder: holderBuilder, aBuilder: aBuilder)
		    }
		}
		#endif
		""")
	}

	/// A member the mock root promotes only because another member's tree receives it has its function declared and its wrapper bound nowhere, as the walk writes it.
	@Test
	mutating func mock_laysOutLoopAsTheWalkWritesIt_whenMockRootPromotesMemberOnlyForItsLoop() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: Instantiator<A>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["A+SafeDIMock.swift"] == walkOutput.mockFiles["A+SafeDIMock.swift"])
	}

	/// A member promoted for an optional receive is rebound non-optional, as the walk binds it, and passed to the optional
	/// receive.
	@Test
	mutating func mock_laysOutLoop_whenMemberIsPromotedForOptionalReceive() async throws {
		let fixture = [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public struct Screen: Instantiable {
			    public init(aBuilder: Instantiator<A>?) { self.aBuilder = aBuilder }
			    @Received let aBuilder: Instantiator<A>?
			}
			""",
			"A.swift": """
			@Instantiable
			public struct A: Instantiable {
			    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"B.swift": """
			@Instantiable
			public struct B: Instantiable {
			    public init(aBuilder: Instantiator<A>?) { self.aBuilder = aBuilder }
			    @Received(onlyIfAvailable: true) let aBuilder: Instantiator<A>?
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [DifferentialValueProbe("Screen.mock()")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A rename is a leaf whose scope is the scope that declares it, but its tree receives only its fulfilling property: a
	/// rename beside a promoted tree its declarer receives, which receives the rename, is no loop of builders.
	@Test
	mutating func mock_laysOutRoot_whenPromotedTreeReceivesRenameItsDeclarerDeclares() async throws {
		let fixture = [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(leaf: Leaf, leafAlias: Leaf, promoted: Promoted) {
			        self.leaf = leaf
			        self.leafAlias = leafAlias
			        self.promoted = promoted
			    }
			    @Instantiated let leaf: Leaf
			    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let leafAlias: Leaf
			    @Received let promoted: Promoted
			}
			""",
			"Promoted.swift": """
			@Instantiable
			public final class Promoted: Instantiable {
			    public init(leafAlias: Leaf?) { self.leafAlias = leafAlias }
			    @Received let leafAlias: Leaf?
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {}
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == walkOutput.mockFiles["Screen+SafeDIMock.swift"])
	}

	/// A member erased to another type is rebound through its erased wrapper, as the walk rebinds it.
	@Test
	mutating func mock_laysOutLoop_whenMemberIsErasedToAnotherType() async throws {
		let fixture = [
			"""
			public final class AnyNode {
			    public init(_ node: Node) { self.node = node }
			    let node: Node
			}
			public struct AnyNodeFactory {
			    public init(_ builder: ErasedInstantiator<(), AnyNode>) { self.builder = builder }
			    let builder: ErasedInstantiator<(), AnyNode>
			}
			@Instantiable
			public final class Holder: Instantiable {
			    public init(nodeBuilder: ErasedInstantiator<(), AnyNode>) { self.nodeBuilder = nodeBuilder }
			    @Instantiated(fulfilledByType: "Node", erasedToConcreteExistential: true) let nodeBuilder: ErasedInstantiator<(), AnyNode>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Node: Instantiable {
			    public init(childBuilder: AnyNodeFactory) { self.childBuilder = childBuilder }
			    @Received(fulfilledByDependencyNamed: "nodeBuilder", ofType: ErasedInstantiator<(), AnyNode>.self, erasedToConcreteExistential: true) let childBuilder: AnyNodeFactory
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Node+SafeDIMock.swift"] == walkOutput.mockFiles["Node+SafeDIMock.swift"])
	}

	/// A mock root's world with no loop of builders asks no node's parents whether a sibling makes it again
	/// (`NodeRecords.isMockLoopMember(_:in:)`), however many children the root builds; one with a loop asks.
	@Test
	mutating func mock_findsNoLoopMembersByWalkingParents_whenWorldHasNoLoopOfBuilders() async throws {
		let children = (0..<20).map { "Child\($0)" }
		let root = """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(\(children.map { "child\($0.dropFirst(5)): \($0)" }.joined(separator: ", "))) {
		        fatalError("SafeDI doesn't inspect the initializer body")
		    }
		\(children.map { "    @Instantiated let child\($0.dropFirst(5)): \($0)" }.joined(separator: "\n"))
		}
		"""
		let childDeclarations = children.map { child in
			"""
			@Instantiable
			public final class \(child): Instantiable {
			    public init() {}
			}
			"""
		}
		let loop = [
			"""
			@Instantiable(generateMock: true)
			public final class LoopRoot: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let bBuilder: Instantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			    @Received let aBuilder: Instantiator<A>
			}
			""",
		]
		let withoutLoop = try await Self.loopMembersFoundByWalkingParents(fixture: [root] + childDeclarations, filesToDelete: &filesToDelete)
		let withLoop = try await Self.loopMembersFoundByWalkingParents(fixture: loop, filesToDelete: &filesToDelete)
		#expect(withoutLoop == 0)
		#expect(withLoop > 0)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsEveryLoopMembersPayloadBeforeTheLoop_whenPublicMocksLoopOfBuildersHoldsPlaces() async throws {
		// `Holder` instantiates `loopABuilder` and `loopBBuilder`, which receive each other, and each builds `gadget`, a place
		// `Outer.mock()`'s builder builds. A member's function can call the other's, so the payloads of both are bound
		// before the loop's first function, as a seam's tree binds them, and each function reads its own.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public protocol Gadget {}
				""",
				"""
				@Instantiable
				public final class Holder: Instantiable {
				    public init(gadget: any Gadget, loopABuilder: Instantiator<LoopA>, loopBBuilder: Instantiator<LoopB>) {
				        self.gadget = gadget
				        self.loopABuilder = loopABuilder
				        self.loopBBuilder = loopBBuilder
				    }
				    @Instantiated let gadget: any Gadget
				    @Instantiated let loopABuilder: Instantiator<LoopA>
				    @Instantiated let loopBBuilder: Instantiator<LoopB>
				}
				""",
				"""
				@Instantiable
				public final class LoopA: Instantiable {
				    public init(gadget: any Gadget, loopBBuilder: Instantiator<LoopB>) {
				        self.gadget = gadget
				        self.loopBBuilder = loopBBuilder
				    }
				    @Instantiated let gadget: any Gadget
				    @Received let loopBBuilder: Instantiator<LoopB>
				}
				""",
				"""
				@Instantiable
				public final class LoopB: Instantiable {
				    public init(gadget: any Gadget, loopABuilder: Instantiator<LoopA>) {
				        self.gadget = gadget
				        self.loopABuilder = loopABuilder
				    }
				    @Instantiated let gadget: any Gadget
				    @Received let loopABuilder: Instantiator<LoopA>
				}
				""",
				"""
				@Instantiable(generateMock: .public)
				public final class Outer: Instantiable {
				    public init(tag: Tag, holder: Holder) {
				        self.tag = tag
				        self.holder = holder
				    }
				    @Instantiated let tag: Tag
				    @Instantiated let holder: Holder
				}
				""",
				"""
				@Instantiable
				public final class Tag: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Outer+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Outer {
			    nonisolated public enum SafeDIMockScope_Gadget {
			        nonisolated public struct holder_Values {
			            public let tag: Tag
			        }

			        nonisolated public enum Holder_Scope {
			            nonisolated public struct gadget_Values {}

			            nonisolated public struct loopABuilder_Values {
			                public let gadget: any Gadget
			            }

			            nonisolated public struct loopBBuilder_Values {
			                public let gadget: any Gadget
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let gadget: (gadget_Values) -> __safeDI_Built
			                public let loopABuilder: (loopABuilder_Values) -> SafeDIMockScope_Gadget.LoopA_Scope.__safeDI_Builder<__safeDI_Built>
			                public let loopBBuilder: (loopBBuilder_Values) -> SafeDIMockScope_Gadget.LoopB_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built, loopABuilder: @escaping (loopABuilder_Values) -> SafeDIMockScope_Gadget.LoopA_Scope.__safeDI_Builder<__safeDI_Built>, loopBBuilder: @escaping (loopBBuilder_Values) -> SafeDIMockScope_Gadget.LoopB_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.gadget = gadget
			                    self.loopABuilder = loopABuilder
			                    self.loopBBuilder = loopBBuilder
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(gadget: { _ in __safeDI_builder() }, loopABuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, loopBBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			                }
			            }
			        }

			        nonisolated public enum LoopA_Scope {
			            nonisolated public struct gadget_Values {
			                public let loopBBuilder: Instantiator<LoopB>
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let gadget: (gadget_Values) -> __safeDI_Built

			                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
			                    self.gadget = gadget
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(gadget: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        nonisolated public enum LoopB_Scope {
			            nonisolated public struct gadget_Values {
			                public let loopABuilder: Instantiator<LoopA>
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let gadget: (gadget_Values) -> __safeDI_Built

			                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
			                    self.gadget = gadget
			                }

			                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                    self.init(gadget: { _ in __safeDI_builder() })
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let holder: (holder_Values) -> SafeDIMockScope_Gadget.Holder_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(holder: @escaping (holder_Values) -> SafeDIMockScope_Gadget.Holder_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.holder = holder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(holder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init(
			            tag: (() -> Tag)? = nil,
			            holder: __safeDI_Holder_MockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                tag: tag,
			                holder: holder
			            )
			        }

			        public var tag: (() -> Tag)? { __safeDI_storage.tag }
			        public var holder: __safeDI_Holder_MockConfiguration { __safeDI_storage.holder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                tag: (() -> Tag)?,
			                holder: __safeDI_Holder_MockConfiguration
			            ) {
			                self.tag = tag
			                self.holder = holder
			            }

			            let tag: (() -> Tag)?
			            let holder: __safeDI_Holder_MockConfiguration
			        }
			    }

			    public static func mock(
			        gadgetBuilder: @escaping () -> any Gadget,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        Outer.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        gadgetBuilder __safeDI_gadgetBuilder: Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Outer {
			        let tag = if let safeDIBuilder = safeDIOverrides.tag { safeDIBuilder() } else { Tag() }
			        let __safeDI_gadgetBuilder_holder = __safeDI_gadgetBuilder.holder(SafeDIMockScope_Gadget.holder_Values(tag: tag))
			        func __safeDI_loopABuilder(__safeDI_gadgetBuilder_loopBBuilder: SafeDIMockScope_Gadget.LoopB_Scope.__safeDI_Builder<any Gadget>, __safeDI_gadgetBuilder_loopABuilder: SafeDIMockScope_Gadget.LoopA_Scope.__safeDI_Builder<any Gadget>, safeDIOverrides: ((any Gadget, Instantiator<LoopB>) -> LoopA)?, __safeDI_Holder_loopConfiguration: __safeDI_Holder_MockConfiguration) -> LoopA {
			            let loopBBuilder = Instantiator<LoopB> {
			                __safeDI_loopBBuilder(__safeDI_gadgetBuilder_loopBBuilder: __safeDI_gadgetBuilder_loopBBuilder, __safeDI_gadgetBuilder_loopABuilder: __safeDI_gadgetBuilder_loopABuilder, safeDIOverrides: __safeDI_Holder_loopConfiguration.loopBBuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
			            }
			            let gadget: any Gadget = __safeDI_gadgetBuilder_loopABuilder.gadget(SafeDIMockScope_Gadget.LoopA_Scope.gadget_Values(loopBBuilder: loopBBuilder))
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(gadget, loopBBuilder) } else { LoopA(gadget: gadget, loopBBuilder: loopBBuilder) }
			        }
			        func __safeDI_loopBBuilder(__safeDI_gadgetBuilder_loopBBuilder: SafeDIMockScope_Gadget.LoopB_Scope.__safeDI_Builder<any Gadget>, __safeDI_gadgetBuilder_loopABuilder: SafeDIMockScope_Gadget.LoopA_Scope.__safeDI_Builder<any Gadget>, safeDIOverrides: ((any Gadget, Instantiator<LoopA>) -> LoopB)?, __safeDI_Holder_loopConfiguration: __safeDI_Holder_MockConfiguration) -> LoopB {
			            let loopABuilder = Instantiator<LoopA> {
			                __safeDI_loopABuilder(__safeDI_gadgetBuilder_loopBBuilder: __safeDI_gadgetBuilder_loopBBuilder, __safeDI_gadgetBuilder_loopABuilder: __safeDI_gadgetBuilder_loopABuilder, safeDIOverrides: __safeDI_Holder_loopConfiguration.loopABuilder, __safeDI_Holder_loopConfiguration: __safeDI_Holder_loopConfiguration)
			            }
			            let gadget: any Gadget = __safeDI_gadgetBuilder_loopBBuilder.gadget(SafeDIMockScope_Gadget.LoopB_Scope.gadget_Values(loopABuilder: loopABuilder))
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(gadget, loopABuilder) } else { LoopB(gadget: gadget, loopABuilder: loopABuilder) }
			        }
			        func __safeDI_holder(safeDIOverrides: __safeDI_Holder_MockConfiguration) -> Holder {
			            let gadget: any Gadget = __safeDI_gadgetBuilder_holder.gadget(SafeDIMockScope_Gadget.Holder_Scope.gadget_Values())
			            let __safeDI_gadgetBuilder_loopABuilder = __safeDI_gadgetBuilder_holder.loopABuilder(SafeDIMockScope_Gadget.Holder_Scope.loopABuilder_Values(gadget: gadget))
			            let __safeDI_gadgetBuilder_loopBBuilder = __safeDI_gadgetBuilder_holder.loopBBuilder(SafeDIMockScope_Gadget.Holder_Scope.loopBBuilder_Values(gadget: gadget))
			            let loopABuilder = Instantiator<LoopA> {
			                __safeDI_loopABuilder(__safeDI_gadgetBuilder_loopBBuilder: __safeDI_gadgetBuilder_loopBBuilder, __safeDI_gadgetBuilder_loopABuilder: __safeDI_gadgetBuilder_loopABuilder, safeDIOverrides: safeDIOverrides.loopABuilder, __safeDI_Holder_loopConfiguration: safeDIOverrides)
			            }
			            let loopBBuilder = Instantiator<LoopB> {
			                __safeDI_loopBBuilder(__safeDI_gadgetBuilder_loopBBuilder: __safeDI_gadgetBuilder_loopBBuilder, __safeDI_gadgetBuilder_loopABuilder: __safeDI_gadgetBuilder_loopABuilder, safeDIOverrides: safeDIOverrides.loopBBuilder, __safeDI_Holder_loopConfiguration: safeDIOverrides)
			            }
			            return Holder.__safeDI_init(gadget: gadget, loopABuilder: loopABuilder, loopBBuilder: loopBBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
			        }
			        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
			        return Outer(tag: tag, holder: holder)
			    }
			}

			extension Outer {
			    public enum __safeDI_Outer_mock_CE773D33CEC7DAD6 {}
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if DEBUG
			/// Configuration for how `Holder` is constructed within the public mock trees of this module.
			nonisolated public struct __safeDI_Holder_MockConfiguration {
			    public init(
			        loopABuilder: ((any Gadget, Instantiator<LoopB>) -> LoopA)? = nil,
			        loopBBuilder: ((any Gadget, Instantiator<LoopA>) -> LoopB)? = nil,
			        _ safeDIBuilder: ((any Gadget, Instantiator<LoopA>, Instantiator<LoopB>) -> Holder)? = nil
			    ) {
			        __safeDI_storage = __safeDI_Storage(
			            loopABuilder: loopABuilder,
			            loopBBuilder: loopBBuilder,
			            safeDIBuilder: safeDIBuilder
			        )
			    }

			    public var loopABuilder: ((any Gadget, Instantiator<LoopB>) -> LoopA)? { __safeDI_storage.loopABuilder }
			    public var loopBBuilder: ((any Gadget, Instantiator<LoopA>) -> LoopB)? { __safeDI_storage.loopBBuilder }
			    /// Overrides how `Holder` is constructed. Parameters match the type’s initializer or custom mock method.
			    public var safeDIBuilder: ((any Gadget, Instantiator<LoopA>, Instantiator<LoopB>) -> Holder)? { __safeDI_storage.safeDIBuilder }

			    private let __safeDI_storage: __safeDI_Storage

			    private final class __safeDI_Storage {
			        init(
			            loopABuilder: ((any Gadget, Instantiator<LoopB>) -> LoopA)?,
			            loopBBuilder: ((any Gadget, Instantiator<LoopA>) -> LoopB)?,
			            safeDIBuilder: ((any Gadget, Instantiator<LoopA>, Instantiator<LoopB>) -> Holder)?
			        ) {
			            self.loopABuilder = loopABuilder
			            self.loopBBuilder = loopBBuilder
			            self.safeDIBuilder = safeDIBuilder
			        }

			        let loopABuilder: ((any Gadget, Instantiator<LoopB>) -> LoopA)?
			        let loopBBuilder: ((any Gadget, Instantiator<LoopA>) -> LoopB)?
			        let safeDIBuilder: ((any Gadget, Instantiator<LoopA>, Instantiator<LoopB>) -> Holder)?
			    }
			}

			extension Holder {
			    static func __safeDI_init(gadget: any Gadget, loopABuilder: Instantiator<LoopA>, loopBBuilder: Instantiator<LoopB>, safeDIBuilder: ((any Gadget, Instantiator<LoopA>, Instantiator<LoopB>) -> Holder)?) -> Holder {
			        if let safeDIBuilder { safeDIBuilder(gadget, loopABuilder, loopBBuilder) } else { Holder(gadget: gadget, loopABuilder: loopABuilder, loopBBuilder: loopBBuilder) }
			    }
			}
			#endif

			""",
		])
	}

	/// A loop of builders inside a type that fills a called public mock's place is in no overrides tree: the fill's tree reads
	/// no override, so its members' functions take no level's configuration, and the mock is laid out as 2.4.5 writes it.
	@Test
	mutating func mock_laysOutLoopAsTwoFourFiveWritesIt_whenLoopOfBuildersIsInsideFillOfCalledPublicMocksPlace() async throws {
		let modules = [
			ModuleFixture(name: "Session", packageName: "sessionpkg", swiftFileContentByFilePath: ["Inner.swift": """
			import SafeDI

			public protocol Service: AnyObject {}

			@Instantiable(generateMock: .public)
			public final class Inner: Instantiable {
			    init(service: any Service) {
			        self.service = service
			    }

			    @Instantiated let service: any Service
			}
			"""]),
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Outer.swift": """
			import SafeDI
			import Session

			public protocol Gadget: AnyObject {}

			@Instantiable(generateMock: .public)
			public final class Outer: Instantiable {
			    init(inner: Inner) {
			        self.inner = inner
			    }

			    @Instantiated let inner: Inner
			}

			@Instantiable
			public final class LoopA: Instantiable {
			    public init(gadget: any Gadget, loopBBuilder: Instantiator<LoopB>) {
			        self.gadget = gadget
			        self.loopBBuilder = loopBBuilder
			    }

			    @Instantiated let gadget: any Gadget
			    @Received let loopBBuilder: Instantiator<LoopB>
			}

			@Instantiable
			public final class LoopB: Instantiable {
			    public init(gadget: any Gadget, loopABuilder: Instantiator<LoopA>) {
			        self.gadget = gadget
			        self.loopABuilder = loopABuilder
			    }

			    @Instantiated let gadget: any Gadget
			    @Received let loopABuilder: Instantiator<LoopA>
			}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class Default: Service, Instantiable {
			    public init(gadget: any Gadget, loopABuilder: Instantiator<LoopA>, loopBBuilder: Instantiator<LoopB>) {
			        self.gadget = gadget
			        self.loopABuilder = loopABuilder
			        self.loopBBuilder = loopBBuilder
			    }

			    @Instantiated let gadget: any Gadget
			    @Instantiated let loopABuilder: Instantiator<LoopA>
			    @Instantiated let loopBBuilder: Instantiator<LoopB>
			}
			"""], dependencies: ["Session"]),
		]
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot {
			reports.append(report)
		}
		#expect(reports.map(\.root) == ["Inner", "Outer"])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true, true])
		// The text SafeDI 2.4.5 generates for `Feed`, byte for byte: each member's function takes nothing.
		#expect(output.modules["Feed"]?.generatedFiles["Feed.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		#if DEBUG
		extension Outer {
		    nonisolated public enum SafeDIMockScope_Gadget {
		        nonisolated public struct inner_serviceBuilder_Values {}

		        nonisolated public enum Default_Scope {
		            nonisolated public struct gadget_Values {}

		            nonisolated public struct loopABuilder_Values {
		                public let gadget: any Gadget
		            }

		            nonisolated public struct loopBBuilder_Values {
		                public let gadget: any Gadget
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let gadget: (gadget_Values) -> __safeDI_Built
		                public let loopABuilder: (loopABuilder_Values) -> SafeDIMockScope_Gadget.LoopA_Scope.__safeDI_Builder<__safeDI_Built>
		                public let loopBBuilder: (loopBBuilder_Values) -> SafeDIMockScope_Gadget.LoopB_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built, loopABuilder: @escaping (loopABuilder_Values) -> SafeDIMockScope_Gadget.LoopA_Scope.__safeDI_Builder<__safeDI_Built>, loopBBuilder: @escaping (loopBBuilder_Values) -> SafeDIMockScope_Gadget.LoopB_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.gadget = gadget
		                    self.loopABuilder = loopABuilder
		                    self.loopBBuilder = loopBBuilder
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(gadget: { _ in __safeDI_builder() }, loopABuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) }, loopBBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum LoopA_Scope {
		            nonisolated public struct gadget_Values {
		                public let loopBBuilder: Instantiator<LoopB>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let gadget: (gadget_Values) -> __safeDI_Built

		                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
		                    self.gadget = gadget
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(gadget: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        nonisolated public enum LoopB_Scope {
		            nonisolated public struct gadget_Values {
		                public let loopABuilder: Instantiator<LoopA>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let gadget: (gadget_Values) -> __safeDI_Built

		                public init(gadget: @escaping (gadget_Values) -> __safeDI_Built) {
		                    self.gadget = gadget
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(gadget: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let inner_serviceBuilder: (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.Default_Scope.__safeDI_Builder<__safeDI_Built>>

		            public init(inner_serviceBuilder: @escaping (inner_serviceBuilder_Values) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.Default_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                self.inner_serviceBuilder = inner_serviceBuilder
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(inner_serviceBuilder: { _ in .init(__safeDI_noScope: { .init(__safeDI_noScope: __safeDI_builder) }) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init() {}
		    }

		    public static func mock(
		        gadgetBuilder: @escaping () -> any Gadget,
		        serviceBuilder: (() -> any Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outer {
		        Outer.__safeDI_mock(gadgetBuilder: .init(__safeDI_noScope: gadgetBuilder), serviceBuilder: serviceBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        gadgetBuilder __safeDI_gadgetBuilder: Outer.SafeDIMockScope_Gadget.__safeDI_Builder<any Gadget>,
		        serviceBuilder __safeDI_serviceBuilder: (() -> any Service)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outer {
		        let __safeDI_gadgetBuilder_inner_serviceBuilder = __safeDI_gadgetBuilder.inner_serviceBuilder(SafeDIMockScope_Gadget.inner_serviceBuilder_Values())
		        func __safeDI_inner() -> Inner {
		            func __safeDI_serviceBuilder_Inner_service(_ scope: Inner.SafeDIMockScope_Service.service_Values, __safeDI_inner_serviceBuilder: SafeDIMockScope_Gadget.Default_Scope.__safeDI_Builder<any Gadget>) -> any Service {
		                func __safeDI_service() -> Default {
		                    let gadget: any Gadget = __safeDI_inner_serviceBuilder.gadget(SafeDIMockScope_Gadget.Default_Scope.gadget_Values())
		                    let __safeDI_gadgetBuilder_loopABuilder = __safeDI_inner_serviceBuilder.loopABuilder(SafeDIMockScope_Gadget.Default_Scope.loopABuilder_Values(gadget: gadget))
		                    let __safeDI_gadgetBuilder_loopBBuilder = __safeDI_inner_serviceBuilder.loopBBuilder(SafeDIMockScope_Gadget.Default_Scope.loopBBuilder_Values(gadget: gadget))
		                    func __safeDI_loopABuilder() -> LoopA {
		                        let loopBBuilder = Instantiator<LoopB>(__safeDI_loopBBuilder)
		                        let gadget: any Gadget = __safeDI_gadgetBuilder_loopABuilder.gadget(SafeDIMockScope_Gadget.LoopA_Scope.gadget_Values(loopBBuilder: loopBBuilder))
		                        return LoopA(gadget: gadget, loopBBuilder: loopBBuilder)
		                    }
		                    let loopABuilder = Instantiator<LoopA>(__safeDI_loopABuilder)
		                    func __safeDI_loopBBuilder() -> LoopB {
		                        let loopABuilder = Instantiator<LoopA>(__safeDI_loopABuilder)
		                        let gadget: any Gadget = __safeDI_gadgetBuilder_loopBBuilder.gadget(SafeDIMockScope_Gadget.LoopB_Scope.gadget_Values(loopABuilder: loopABuilder))
		                        return LoopB(gadget: gadget, loopABuilder: loopABuilder)
		                    }
		                    let loopBBuilder = Instantiator<LoopB>(__safeDI_loopBBuilder)
		                    return Default(gadget: gadget, loopABuilder: loopABuilder, loopBBuilder: loopBBuilder)
		                }
		                let service: any Service = __safeDI_service()
		                return service
		            }
		            func __safeDI_serviceBuilder_Inner(up: Inner.SafeDIMockScope_Service.__safeDI_Builder<SafeDIMockScope_Gadget.Default_Scope.__safeDI_Builder<any Gadget>>) -> Inner.SafeDIMockScope_Service.__safeDI_Builder<any Service> {
		                .init(service: { scope in __safeDI_serviceBuilder_Inner_service(scope, __safeDI_inner_serviceBuilder: up.service(scope)) })
		            }
		            _ = Inner.__safeDI_Inner_mock_E789692848368FB8.self // If this line does not compile, compile the code SafeDI generates for module Session into Session: under Bazel, add Session’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Inner.__safeDI_mock(serviceBuilder: __safeDI_serviceBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_serviceBuilder_Inner(up: __safeDI_gadgetBuilder_inner_serviceBuilder))
		        }
		        let inner: Inner = __safeDI_inner()
		        return Outer(inner: inner)
		    }
		}

		extension Outer {
		    public enum __safeDI_Outer_mock_21094ECD82B94CE4 {}
		}
		#endif
		""")
	}

	/// A loop of builders the mock root declares (`penBuilder`, which `Drawer` receives and `Pen`’s function makes again)
	/// beside a cycle that builds `Drawer` again as `AnyDrawer` inside `Pen`. The function that builds `AnyDrawer` takes
	/// `penBuilder` as a parameter, and each call hands it the `penBuilder` its own function made again, which the walk’s
	/// nested function captures there.
	@Test
	mutating func mock_handsFunctionOnCycleTheMemberItsCallerMadeAgain_whenFunctionTakesLoopMemberAsParameter() async throws {
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Desk: Instantiable {
						public init(drawer: Drawer) {
							self.drawer = drawer
						}

						@Instantiated let drawer: Drawer
					}

					@Instantiable
					public final class Drawer: Instantiable {
						public init(trayBuilder: Instantiator<Tray>, penBuilder: Instantiator<Pen>) {
							self.trayBuilder = trayBuilder
							self.penBuilder = penBuilder
						}

						@Instantiated let trayBuilder: Instantiator<Tray>
						@Received let penBuilder: Instantiator<Pen>
					}

					@Instantiable
					public final class Tray: Instantiable {
						public init(penBuilder: Instantiator<Pen>) {
							self.penBuilder = penBuilder
						}

						@Instantiated let penBuilder: Instantiator<Pen>
					}

					@Instantiable
					public final class Pen: Instantiable {
						public init(anyDrawerBuilder: ErasedInstantiator<(), AnyDrawer>) {
							self.anyDrawerBuilder = anyDrawerBuilder
						}

						@Instantiated(fulfilledByType: "Drawer", erasedToConcreteExistential: true) let anyDrawerBuilder: ErasedInstantiator<(), AnyDrawer>
					}

					public final class AnyDrawer {
						public init(_ value: Drawer) {
							self.value = value
						}

						public let value: Drawer
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Desk+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Desk {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            penBuilder: Pen.SafeDIMockConfiguration = .init(),
		            drawer: Drawer.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                penBuilder: penBuilder,
		                drawer: drawer
		            )
		        }

		        var penBuilder: Pen.SafeDIMockConfiguration { __safeDI_storage.penBuilder }
		        var drawer: Drawer.SafeDIMockConfiguration { __safeDI_storage.drawer }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                penBuilder: Pen.SafeDIMockConfiguration,
		                drawer: Drawer.SafeDIMockConfiguration
		            ) {
		                self.penBuilder = penBuilder
		                self.drawer = drawer
		            }

		            let penBuilder: Pen.SafeDIMockConfiguration
		            let drawer: Drawer.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Desk {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_penBuilder(__safeDI_entered: __safeDI_Entered<Pen.SafeDIMockConfiguration>) -> Pen {
		            let penBuilder = Instantiator<Pen> { __safeDI_penBuilder(__safeDI_entered: __safeDI_entered) }
		            let anyDrawerBuilder = ErasedInstantiator<(), AnyDrawer> { __safeDI_anyDrawerBuilder(penBuilder: penBuilder, __safeDI_entered: __safeDI_entered.entering(2, Drawer.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anyDrawerBuilder) } else { Pen(anyDrawerBuilder: anyDrawerBuilder) }
		        }
		        func __safeDI_anyDrawerBuilder(penBuilder: Instantiator<Pen>, __safeDI_entered: __safeDI_Entered<Drawer.SafeDIMockConfiguration>) -> AnyDrawer {
		            let trayBuilder = Instantiator<Tray> { __safeDI_trayBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.trayBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyDrawer(safeDIBuilder(trayBuilder, penBuilder)) } else { AnyDrawer(Drawer(trayBuilder: trayBuilder, penBuilder: penBuilder)) }
		        }
		        func __safeDI_trayBuilder(__safeDI_entered: __safeDI_Entered<Tray.SafeDIMockConfiguration>) -> Tray {
		            let penBuilder = Instantiator<Pen> { __safeDI_penBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.penBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(penBuilder) } else { Tray(penBuilder: penBuilder) }
		        }
		        let penBuilder = Instantiator<Pen> { __safeDI_penBuilder(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.penBuilder)) }
		        func __safeDI_drawer(__safeDI_entered: __safeDI_Entered<Drawer.SafeDIMockConfiguration>) -> Drawer {
		            let trayBuilder = Instantiator<Tray> { __safeDI_trayBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.trayBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(trayBuilder, penBuilder) } else { Drawer(trayBuilder: trayBuilder, penBuilder: penBuilder) }
		        }
		        let drawer: Drawer = __safeDI_drawer(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.drawer))
		        return Desk(drawer: drawer)
		    }
		}
		#endif
		""")
	}

	/// `A` and `S` are on a cycle passing no `Sendable` wrapper, in a component that also holds `S`’s cycle through `B`’s
	/// `SendableInstantiator`, and `A` calls `Plug`’s public mock, whose `plugApi` the module fills. The mock root builds `A`
	/// first, outside every `@Sendable` function, and the world cannot tell whether every path builds the call inside one,
	/// which decides the family of the builder it fills: the world refuses to name the root
	/// (`MockTreeNamesFromWorld.Refusal.sendableCycle`).
	@Test
	mutating func mock_refusesRootItsWorldDoesNotName_whenTypeOfMixedSendableCycleCallsPublicMockThatFillsBuilder() async {
		let messages = await errorMessagesOfMixedSendableCycleCallingPublicMock(receivingItems: false)
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock keeps tree (treeNames). Please file an issue with this graph."])
	}

	/// The graph of
	/// `mock_refusesRootItsWorldDoesNotName_whenTypeOfMixedSendableCycleCallsPublicMockThatFillsBuilder`, with `Root` and `B`
	/// receiving `items: Instantiator<Value>`: `B` is built in `S`’s `SendableInstantiator`, so its `@Sendable` builder
	/// function captures `items`. The root’s world does not name its tree, and its world built whole still finds the capture,
	/// which is the error.
	@Test
	mutating func mock_throwsCaptureError_whenRootItsWorldDoesNotNameBecauseTypeOfMixedSendableCycleCallsPublicMockThatFillsBuilder() async {
		let messages = await errorMessagesOfMixedSendableCycleCallingPublicMock(receivingItems: true)
		#expect(messages == ["@Received property `items: Instantiator<Value>` cannot be received inside a `@Sendable` function in chain: Root -> S -> B. SafeDI builds `sBuilder: Instantiator<S>` on `Root` in a `@Sendable` function (a `@Sendable` builder function in the tree of `S` builds it again), which cannot capture `items: Instantiator<Value>`, which the tree of `Root` receives from outside it, because `Instantiator<Value>` is not `Sendable`. Declare `items` as `SendableInstantiator<Value>` where it is declared and where it is received as `Instantiator<Value>` to fix. `SendableInstantiator<Value>` builds `Value` in a `@Sendable` function, so what the tree of `Value` receives from outside that function must be `Sendable` too."])
	}

	/// The mock root `Screen` builds `Detail` twice, as a constant and as `detailBuilder`, and each `Detail` builds `Screen`
	/// again. `Screen` receives `openerBuilder`, which the mock builds, and `Opener` builds itself again and receives
	/// `detailBuilder` only if it is available: `detailBuilder` and `openerBuilder` are a loop of builders whose level is
	/// `Screen`, and the `Screen` beneath the constant `Detail` shares its function with the one beneath `detailBuilder`. Each
	/// declaration between the level and a call that closes a cycle on a member carries the level's overrides, from the level
	/// itself where a level is among its parents, so the records lay the root out, where they refused it, and its values
	/// equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLevelIsAmongParentsOfDeclarationCarryingItsOverrides() async throws {
		let fixture = [
			"Opener.swift": """
			@Instantiable
			public final class Opener: Instantiable {
			    public init(openerBuilder: Instantiator<Opener>, detailBuilder: Instantiator<Detail>?) {
			        self.openerBuilder = openerBuilder
			        self.detailBuilder = detailBuilder
			    }
			    @Instantiated public let openerBuilder: Instantiator<Opener>
			    @Received(onlyIfAvailable: true) public let detailBuilder: Instantiator<Detail>?
			}
			""",
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(detail: Detail, detailBuilder: Instantiator<Detail>, openerBuilder: Instantiator<Opener>) {
			        self.detail = detail
			        self.detailBuilder = detailBuilder
			        self.openerBuilder = openerBuilder
			    }
			    @Instantiated public let detail: Detail
			    @Instantiated public let detailBuilder: Instantiator<Detail>
			    @Received public let openerBuilder: Instantiator<Opener>
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }
			    @Instantiated public let screenBuilder: Instantiator<Screen>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            detailBuilder: Detail.SafeDIMockConfiguration = .init(),
		            openerBuilder: Opener.SafeDIMockConfiguration = .init(),
		            detail: Detail.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detailBuilder: detailBuilder,
		                openerBuilder: openerBuilder,
		                detail: detail
		            )
		        }

		        var detailBuilder: Detail.SafeDIMockConfiguration { __safeDI_storage.detailBuilder }
		        var openerBuilder: Opener.SafeDIMockConfiguration { __safeDI_storage.openerBuilder }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detailBuilder: Detail.SafeDIMockConfiguration,
		                openerBuilder: Opener.SafeDIMockConfiguration,
		                detail: Detail.SafeDIMockConfiguration
		            ) {
		                self.detailBuilder = detailBuilder
		                self.openerBuilder = openerBuilder
		                self.detail = detail
		            }

		            let detailBuilder: Detail.SafeDIMockConfiguration
		            let openerBuilder: Opener.SafeDIMockConfiguration
		            let detail: Detail.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_detailBuilder(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Detail {
		            let openerBuilder = Instantiator<Opener> { __safeDI_openerBuilder(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(3) == true ? __safeDI_entered.top : nil).entering(3, __safeDI_Screen_loopConfiguration.openerBuilder), __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration) }
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(openerBuilder: openerBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.screenBuilder), __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder) } else { Detail(screenBuilder: screenBuilder) }
		        }
		        func __safeDI_screenBuilder(openerBuilder: Instantiator<Opener>, __safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Screen {
		            let detail: Detail = __safeDI_detail(openerBuilder: openerBuilder, __safeDI_entered: __safeDI_entered.entering(0, Detail.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration)
		            let detailBuilder = Instantiator<Detail> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_entered.entering(2, Detail.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail, detailBuilder, openerBuilder) } else { Screen(detail: detail, detailBuilder: detailBuilder, openerBuilder: openerBuilder) }
		        }
		        func __safeDI_detail(openerBuilder: Instantiator<Opener>, __safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Detail {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(openerBuilder: openerBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.screenBuilder), __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder) } else { Detail(screenBuilder: screenBuilder) }
		        }
		        func __safeDI_openerBuilder(__safeDI_entered: __safeDI_Entered<Opener.SafeDIMockConfiguration>, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Opener {
		            let detailBuilder = Instantiator<Detail> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_Entered(configuration: (), top: nil).entering(2, __safeDI_Screen_loopConfiguration.detailBuilder, nearestOfType: true), __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration) }
		            let openerBuilder = Instantiator<Opener> { __safeDI_openerBuilder(__safeDI_entered: __safeDI_entered.entering(3, Opener.SafeDIMockConfiguration()), __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(openerBuilder, detailBuilder) } else { Opener(openerBuilder: openerBuilder, detailBuilder: detailBuilder) }
		        }
		        let detailBuilder = Instantiator<Detail> { __safeDI_detailBuilder(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.detailBuilder, nearestOfType: true), __safeDI_Screen_loopConfiguration: safeDIOverrides) }
		        let openerBuilder = Instantiator<Opener> { __safeDI_openerBuilder(__safeDI_entered: __safeDI_entered.entering(3, safeDIOverrides.openerBuilder), __safeDI_Screen_loopConfiguration: safeDIOverrides) }
		        func __safeDI_detail_(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Detail {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder_(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.screenBuilder), __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder) } else { Detail(screenBuilder: screenBuilder) }
		        }
		        func __safeDI_screenBuilder_(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Screen {
		            let detail: Detail = __safeDI_detail_(__safeDI_entered: __safeDI_entered.entering(0, Detail.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration)
		            let detailBuilder = Instantiator<Detail> { __safeDI_detail_(__safeDI_entered: __safeDI_entered.entering(2, Detail.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail, detailBuilder, openerBuilder) } else { Screen(detail: detail, detailBuilder: detailBuilder, openerBuilder: openerBuilder) }
		        }
		        let detail: Detail = __safeDI_detail_(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.detail, nearestOfType: true), __safeDI_Screen_loopConfiguration: safeDIOverrides)
		        return Screen(detail: detail, detailBuilder: detailBuilder, openerBuilder: openerBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Detail, Instantiator<Detail>, Instantiator<Opener>) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail, Instantiator<Detail>, Instantiator<Opener>) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Detail, Instantiator<Detail>, Instantiator<Opener>) -> Screen)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Detail, Instantiator<Detail>, Instantiator<Opener>) -> Screen)?
		        }
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Screen.mock()"),
				DifferentialValueProbe("Screen.mock().detail.screenBuilder.instantiate()"),
				DifferentialValueProbe("Screen.mock().openerBuilder.instantiate().detailBuilder?.instantiate()"),
				DifferentialValueProbe("Screen.mock().openerBuilder.instantiate().openerBuilder.instantiate().detailBuilder?.instantiate().screenBuilder.instantiate()"),
				DifferentialValueProbe("Screen.mock().detailBuilder.instantiate().screenBuilder.instantiate().openerBuilder.instantiate().detailBuilder?.instantiate()"),
				DifferentialValueProbe("Screen.mock().detail.screenBuilder.instantiate().openerBuilder.instantiate().openerBuilder.instantiate().detailBuilder?.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// The loop of `mock_laysOutLoopFromNodeRecords_whenLevelIsAmongParentsOfDeclarationCarryingItsOverrides` with the
	/// constant `Detail` replaced by `anyDetailBuilder`, erased to `AnyDetail`, which `Leaf`, beneath `Opener`, receives
	/// only if it is available, and with a `Theme` the root builds that `Detail` receives: the member's function takes it,
	/// so each body wraps the member through a `_received` function. A mock's function of an erased member returns the
	/// property's type (`mockErasedDecoration(of:)`), so its `_received` function returns it too and no call of it erases
	/// it again, and a variant of the member that its parent wraps through no `_received` function binds its wrapper once.
	/// The records lay the root out, where they refused it, in the walk's bytes, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenErasedMemberIsWrappedThroughItsReceivedFunction() async throws {
		let fixture = [
			"Opener.swift": """
			@Instantiable
			public final class Opener: Instantiable {
			    public init(leafBuilder: Instantiator<Leaf>) {
			        self.leafBuilder = leafBuilder
			    }
			    @Instantiated public let leafBuilder: Instantiator<Leaf>
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(openerBuilder: Instantiator<Opener>, anyDetailBuilder: ErasedInstantiator<(), AnyDetail>?) {
			        self.openerBuilder = openerBuilder
			        self.anyDetailBuilder = anyDetailBuilder
			    }
			    @Instantiated public let openerBuilder: Instantiator<Opener>
			    @Received(onlyIfAvailable: true) public let anyDetailBuilder: ErasedInstantiator<(), AnyDetail>?
			}
			""",
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(anyDetailBuilder: ErasedInstantiator<(), AnyDetail>, detailBuilder: Instantiator<Detail>, openerBuilder: Instantiator<Opener>, theme: Theme) {
			        self.anyDetailBuilder = anyDetailBuilder
			        self.detailBuilder = detailBuilder
			        self.openerBuilder = openerBuilder
			        self.theme = theme
			    }
			    @Instantiated(fulfilledByType: "Detail", erasedToConcreteExistential: true) public let anyDetailBuilder: ErasedInstantiator<(), AnyDetail>
			    @Instantiated public let detailBuilder: Instantiator<Detail>
			    @Received public let openerBuilder: Instantiator<Opener>
			    @Instantiated public let theme: Theme
			}
			""",
			"Theme.swift": """
			@Instantiable
			public final class Theme: Instantiable {
			    public init() {}
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, openerBuilder: Instantiator<Opener>, theme: Theme) {
			        self.screenBuilder = screenBuilder
			        self.openerBuilder = openerBuilder
			        self.theme = theme
			    }
			    @Instantiated public let screenBuilder: Instantiator<Screen>
			    @Received public let openerBuilder: Instantiator<Opener>
			    @Received public let theme: Theme
			}
			""",
			"AnyDetail.swift": """
			public final class AnyDetail {
			    public init(_ value: Detail) {
			        self.value = value
			    }
			    public let value: Detail
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == walkOutput.mockFiles["Screen+SafeDIMock.swift"])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Screen.mock()"),
				DifferentialValueProbe("Screen.mock().anyDetailBuilder.instantiate().value.screenBuilder.instantiate()"),
				DifferentialValueProbe("Screen.mock().detailBuilder.instantiate().screenBuilder.instantiate().anyDetailBuilder.instantiate().value"),
				DifferentialValueProbe("Screen.mock().openerBuilder.instantiate().leafBuilder.instantiate().anyDetailBuilder?.instantiate().value.theme"),
				DifferentialValueProbe("Screen.mock().openerBuilder.instantiate().leafBuilder.instantiate().openerBuilder.instantiate().leafBuilder.instantiate().anyDetailBuilder?.instantiate().value.screenBuilder.instantiate()"),
				DifferentialValueProbe("Screen.mock().anyDetailBuilder.instantiate().value.openerBuilder.instantiate().leafBuilder.instantiate().anyDetailBuilder?.instantiate().value"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// The mock root `Home` builds `Menu` through a `@Sendable` builder, `Menu` builds `Item` through one and receives `token`
	/// only if it is available, and `Item` builds `Home` again and instantiates `token`, a type the mock cannot build. So
	/// `mock()` takes `token` as a `@Sendable` autoclosure named apart from the root's optional override of it, `Item`'s
	/// function binds the autoclosure's value at its top under that name, and binds `token` again from it for the `Menu`
	/// it builds beneath: after its own binding, which it reads. The records lay the root out, where they refused it, in
	/// the walk's bytes, and its values equal the walk's.
	@Test
	mutating func mock_bindsReceiveAgainAfterNodesOwnBindingOfAutoclosure_whenSendableCycleReceivesUnbuildableDependencyOnlyIfAvailable() async throws {
		let fixture = [
			"Home.swift": """
			public final class Token: Sendable {
			    public init() {}
			}

			@Instantiable(generateMock: true)
			public final class Home: Instantiable, Sendable {
			    public init(menuBuilder: SendableInstantiator<Menu>) {
			        self.menuBuilder = menuBuilder
			    }
			    @Instantiated public let menuBuilder: SendableInstantiator<Menu>
			}
			""",
			"Menu.swift": """
			@Instantiable
			public final class Menu: Instantiable, Sendable {
			    public init(itemBuilder: SendableInstantiator<Item>, token: Token?) {
			        self.itemBuilder = itemBuilder
			        self.token = token
			    }
			    @Instantiated public let itemBuilder: SendableInstantiator<Item>
			    @Received(onlyIfAvailable: true) public let token: Token?
			}
			""",
			"Item.swift": """
			@Instantiable
			public final class Item: Instantiable, Sendable {
			    public init(homeBuilder: SendableInstantiator<Home>, token: Token) {
			        self.homeBuilder = homeBuilder
			        self.token = token
			    }
			    @Instantiated public let homeBuilder: SendableInstantiator<Home>
			    @Instantiated public let token: Token
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Home+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Home {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            menuBuilder: Menu.SafeDIMockConfiguration = .init(),
		            token: Token? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                menuBuilder: menuBuilder
		            )
		            self.token = token
		        }

		        var menuBuilder: Menu.SafeDIMockConfiguration { __safeDI_storage.menuBuilder }
		        let token: Token?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                menuBuilder: Menu.SafeDIMockConfiguration
		            ) {
		                self.menuBuilder = menuBuilder
		            }

		            let menuBuilder: Menu.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        token_Token: @autoclosure @escaping @Sendable () -> Token,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
		        let __safeDI_token_Token = token_Token
		        let token: Token? = safeDIOverrides.token
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_menuBuilder__overrides = safeDIOverrides.menuBuilder
		        @Sendable nonisolated func __safeDI_menuBuilder(token: Token?, __safeDI_entered: __safeDI_Entered<Menu.SafeDIMockConfiguration>) -> Menu {
		            let itemBuilder = SendableInstantiator<Item> { __safeDI_itemBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.itemBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(itemBuilder, token) } else { Menu(itemBuilder: itemBuilder, token: token) }
		        }
		        @Sendable nonisolated func __safeDI_itemBuilder(__safeDI_entered: __safeDI_Entered<Item.SafeDIMockConfiguration>) -> Item {
		            let token_Token = __safeDI_token_Token()
		            let token: Token = token_Token
		            let homeBuilder = SendableInstantiator<Home> { __safeDI_homeBuilder(token: token, __safeDI_entered: __safeDI_entered.entering(2, Home.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(homeBuilder, token_Token) } else { Item(homeBuilder: homeBuilder, token: token_Token) }
		        }
		        @Sendable nonisolated func __safeDI_homeBuilder(token: Token?, __safeDI_entered: __safeDI_Entered<Home.SafeDIMockConfiguration>) -> Home {
		            let menuBuilder = SendableInstantiator<Menu> {
		                __safeDI_menuBuilder(token: token, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.menuBuilder))
		            }
		            return Home(menuBuilder: menuBuilder)
		        }
		        let menuBuilder = SendableInstantiator<Menu> {
		            __safeDI_menuBuilder(token: token, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_menuBuilder__overrides))
		        }
		        return Home(menuBuilder: menuBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Home {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            menuBuilder: Menu.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<Menu>) -> Home)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                menuBuilder: menuBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var menuBuilder: Menu.SafeDIMockConfiguration { __safeDI_storage.menuBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<Menu>) -> Home)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                menuBuilder: Menu.SafeDIMockConfiguration,
		                safeDIBuilder: (@Sendable (SendableInstantiator<Menu>) -> Home)?
		            ) {
		                self.menuBuilder = menuBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let menuBuilder: Menu.SafeDIMockConfiguration
		            let safeDIBuilder: (@Sendable (SendableInstantiator<Menu>) -> Home)?
		        }
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Home.mock(token_Token: Token())"),
				DifferentialValueProbe("Home.mock(token_Token: Token()).menuBuilder.instantiate().token"),
				DifferentialValueProbe("Home.mock(token_Token: Token()).menuBuilder.instantiate().itemBuilder.instantiate().token"),
				DifferentialValueProbe("Home.mock(token_Token: Token()).menuBuilder.instantiate().itemBuilder.instantiate().homeBuilder.instantiate().menuBuilder.instantiate().token"),
				DifferentialValueProbe("Home.mock(token_Token: Token(), safeDIOverrides: .init(token: Token())).menuBuilder.instantiate().itemBuilder.instantiate().homeBuilder.instantiate().menuBuilder.instantiate().token"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The fixtures of the value cells: a loop at a level below the root, and one at the root with a configured member.
	private static let valueFixtures: [String: [String: String]] = [
		"rootTypeIsMember": [
			"A.swift": """
			@Instantiable(generateMock: true)
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Received public let bBuilder: Instantiator<B>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>?, cBuilder: Instantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?
			    @Instantiated public let cBuilder: Instantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>

			    public var marker = "built"
			}
			""",
		],
		"rootTypeIsMemberBuiltAfterItsMate": [
			"A.swift": """
			@Instantiable(generateMock: true)
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Received public let bBuilder: Instantiator<B>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>?, cBuilder: Instantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received(onlyIfAvailable: true) public let aBuilder: Instantiator<A>?
			    @Instantiated public let cBuilder: Instantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let bBuilder: Instantiator<B>
			    @Instantiated public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}
			""",
		],
		"sendableRootTypeIsMemberBuiltAfterItsMate": [
			"A.swift": """
			@Instantiable(generateMock: true)
			public struct A: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Received public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>?, cBuilder: SendableInstantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?
			    @Instantiated public let cBuilder: SendableInstantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}
			""",
		],
		"sendableMemberBuiltAfterItsMateBeneathRoot": [
			"A.swift": """
			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Received public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}
			""",
			"R.swift": """
			@Instantiable(generateMock: true)
			public struct R: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>?, cBuilder: SendableInstantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?
			    @Instantiated public let cBuilder: SendableInstantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}
			""",
		],
		"sendableMembersAtRootAndAtLevelOfAnotherType": [
			"L.swift": """
			@Instantiable
			public struct L: Instantiable, Marked, Sendable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}
			""",
			"R.swift": """
			@Instantiable(generateMock: true)
			public struct R: Instantiable, Marked {
			    public init(level: L, aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.level = level
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let level: L
			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct A: Instantiable, Marked, Sendable {
			    public init(bBuilder: SendableInstantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Received public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}

			@Instantiable
			public struct B: Instantiable, Marked, Sendable {
			    public init(aBuilder: SendableInstantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}
			""",
		],
		"sendableMateBuiltAfterMemberAtRoot": [
			"A.swift": """
			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>) {
			        self.bBuilder = bBuilder
			    }

			    @Received public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}
			""",
			"R.swift": """
			@Instantiable(generateMock: true)
			public struct R: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>?, cBuilder: SendableInstantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received(onlyIfAvailable: true) public let aBuilder: SendableInstantiator<A>?
			    @Instantiated public let cBuilder: SendableInstantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>, aBuilder: SendableInstantiator<A>) {
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}
			""",
		],
		"leftOutAtLevelOnCycle": [
			"A.swift": """
			@Instantiable(generateMock: true)
			public struct A: Instantiable, Marked {
			    public init(holderBuilder: Instantiator<Holder>, bBuilder: Instantiator<B>?) {
			        self.holderBuilder = holderBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let holderBuilder: Instantiator<Holder>
			    @Received(onlyIfAvailable: true) public let bBuilder: Instantiator<B>?

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}

			@Instantiable
			public struct Holder: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>

			    public var marker = "built"
			}
			""",
		],
		"sendableLevelOnCycle": [
			"A.swift": """
			@Instantiable(generateMock: true)
			public struct A: Instantiable, Marked, Sendable {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked, Sendable {
			    public init(bBuilder: SendableInstantiator<B>?) {
			        self.bBuilder = bBuilder
			    }

			    @Received(onlyIfAvailable: true) public let bBuilder: SendableInstantiator<B>?

			    public var marker = "built"
			}
			""",
		],
		"selfAtLevelOnCycle": [
			"A.swift": """
			@Instantiable(generateMock: true)
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>, cBuilder: Instantiator<C>?) {
			        self.bBuilder = bBuilder
			        self.cBuilder = cBuilder
			    }

			    @Instantiated public let bBuilder: Instantiator<B>
			    @Received(onlyIfAvailable: true) public let cBuilder: Instantiator<C>?

			    public var marker = "built"
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(cBuilder: Instantiator<C>) {
			        self.cBuilder = cBuilder
			    }

			    @Instantiated public let cBuilder: Instantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}
			""",
		],
		"cycle": [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated public let screenBuilder: Instantiator<Screen>
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct Screen: Instantiable, Marked {
			    public init(stepBuilder: Instantiator<Step>, detail: Detail) {
			        self.stepBuilder = stepBuilder
			        self.detail = detail
			    }

			    @Instantiated public let stepBuilder: Instantiator<Step>
			    @Instantiated public let detail: Detail

			    public var marker = "built"
			}

			@Instantiable
			public struct Detail: Instantiable, Marked {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Received public let screenBuilder: Instantiator<Screen>

			    public var marker = "built"
			}

			@Instantiable
			public struct Step: Instantiable, Marked {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated public let screenBuilder: Instantiator<Screen>

			    public var marker = "built"
			}
			""",
		],
		"level": [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated public let holder: Holder
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct Holder: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.cBuilder = cBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>
			    @Instantiated public let cBuilder: Instantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>, leaf: Leaf) {
			        self.bBuilder = bBuilder
			        self.leaf = leaf
			    }

			    @Received public let bBuilder: Instantiator<B>
			    @Instantiated public let leaf: Leaf

			    public var marker = "built"
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>, cBuilder: Instantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received public let aBuilder: Instantiator<A>
			    @Received public let cBuilder: Instantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}

			@Instantiable
			public struct Leaf: Instantiable, Marked {
			    public init() {}

			    public var marker = "built"
			}
			""",
		],
		"sendableLevel": [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated public let holder: Holder
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct Holder: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>, cBuilder: SendableInstantiator<C>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			        self.cBuilder = cBuilder
			    }

			    @Instantiated public let aBuilder: SendableInstantiator<A>
			    @Instantiated public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let cBuilder: SendableInstantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: SendableInstantiator<B>, leaf: Leaf) {
			        self.bBuilder = bBuilder
			        self.leaf = leaf
			    }

			    @Received public let bBuilder: SendableInstantiator<B>
			    @Instantiated public let leaf: Leaf

			    public var marker = "built"
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>, cBuilder: SendableInstantiator<C>) {
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }

			    @Received public let aBuilder: SendableInstantiator<A>
			    @Received public let cBuilder: SendableInstantiator<C>

			    public var marker = "built"
			}

			@Instantiable
			public struct C: Instantiable, Marked {
			    public init(aBuilder: SendableInstantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: SendableInstantiator<A>

			    public var marker = "built"
			}

			@Instantiable
			public struct Leaf: Instantiable, Marked {
			    public init() {}

			    public var marker = "built"
			}
			""",
		],
		"root": [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>, leaf: Leaf) {
			        self.bBuilder = bBuilder
			        self.leaf = leaf
			    }

			    @Received public let bBuilder: Instantiator<B>
			    @Instantiated public let leaf: Leaf

			    public var marker = "built"
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}

			@Instantiable
			public struct Leaf: Instantiable, Marked {
			    public init() {}

			    public var marker = "built"
			}
			""",
		],
		"twoLevels": [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(holder: Holder, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.holder = holder
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let holder: Holder
			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct Holder: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>
			}

			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>, leaf: Leaf) {
			        self.bBuilder = bBuilder
			        self.leaf = leaf
			    }

			    @Received public let bBuilder: Instantiator<B>
			    @Instantiated public let leaf: Leaf

			    public var marker = "built"
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}

			@Instantiable
			public struct Leaf: Instantiable, Marked {
			    public init() {}

			    public var marker = "built"
			}
			""",
		],
		"twoTypes": [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(first: First, second: Second) {
			        self.first = first
			        self.second = second
			    }

			    @Instantiated public let first: First
			    @Instantiated public let second: Second
			}
			""",
			"Types.swift": """
			public protocol Marked {
			    var marker: String { get set }
			}

			func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
			    var value = value
			    value.marker = marker
			    return value
			}

			@Instantiable
			public struct First: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }

			    @Instantiated public let aBuilder: Instantiator<A>
			    @Instantiated public let bBuilder: Instantiator<B>
			}

			@Instantiable
			public struct Second: Instantiable {
			    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) {
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			    }

			    @Instantiated public let bBuilder: Instantiator<B>
			    @Instantiated public let aBuilder: Instantiator<A>
			}

			@Instantiable
			public struct A: Instantiable, Marked {
			    public init(bBuilder: Instantiator<B>, leaf: Leaf) {
			        self.bBuilder = bBuilder
			        self.leaf = leaf
			    }

			    @Received public let bBuilder: Instantiator<B>
			    @Instantiated public let leaf: Leaf

			    public var marker = "built"
			}

			@Instantiable
			public struct B: Instantiable, Marked {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Received public let aBuilder: Instantiator<A>

			    public var marker = "built"
			}

			@Instantiable
			public struct Leaf: Instantiable, Marked {
			    public init() {}

			    public var marker = "built"
			}
			""",
		],
	]

	/// What each value cell evaluates, and the markers its overrides set.
	private static let valueProbes: [String: (probes: [DifferentialValueProbe], markers: [String])] = [
		"rootTypeIsMember": (
			[
				DifferentialValueProbe(name: "nothing overridden, the level's member", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the level's member", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(aBuilder: $0, bBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again beside it", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again beside it", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(aBuilder: $0, bBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again, its level, lap 2", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again, its level, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(aBuilder: $0, bBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again by the member, lap 2", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again by the member, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(aBuilder: $0, bBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again, lap 3", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again, lap 3", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(aBuilder: $0, bBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
			],
			["b", "c", "cA"],
		),
		"rootTypeIsMemberBuiltAfterItsMate": (
			[
				DifferentialValueProbe(name: "nothing overridden, the level's member", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the level's member", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again beside it", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again beside it", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again, its level, lap 2", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again, its level, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again by the member, lap 2", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again by the member, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again, lap 3", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again, lap 3", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
			],
			["b", "c", "cA"],
		),
		"sendableMemberBuiltAfterItsMateBeneathRoot": (
			[
				DifferentialValueProbe(name: "nothing overridden, the member", expression: "R.mock().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") }, bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).aBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the level's member", expression: "R.mock().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the level's member", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") }, bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again beside it", expression: "R.mock().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again beside it", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") }, bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again by the member, lap 2", expression: "R.mock().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again by the member, lap 2", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") }, bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the level's member, lap 2", expression: "R.mock().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the level's member, lap 2", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") }, bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
			],
			["b", "c", "cA", "rA"],
		),
		"sendableMembersAtRootAndAtLevelOfAnotherType": (
			[
				DifferentialValueProbe(name: "nothing overridden, the level's member", expression: "R.mock().level.aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "level overridden, the level's member", expression: "R.mock(safeDIOverrides: .init(level: .init(aBuilder: { marked(A(bBuilder: $0), \"lA\") }, bBuilder: { marked(B(aBuilder: $0), \"lB\") }))).level.aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "level overridden, the level's member, lap 2", expression: "R.mock(safeDIOverrides: .init(level: .init(aBuilder: { marked(A(bBuilder: $0), \"lA\") }, bBuilder: { marked(B(aBuilder: $0), \"lB\") }))).level.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "root overridden, the root's member", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") }, bBuilder: { marked(B(aBuilder: $0), \"rB\") })).aBuilder.instantiate().bBuilder.instantiate()"),
			],
			["lA", "lB", "rA", "rB"],
		),
		"sendableMateBuiltAfterMemberAtRoot": (
			[
				DifferentialValueProbe(name: "nothing overridden, the mate the member receives", expression: "R.mock().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "mate overridden, the mate the member receives", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") })).bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "mate overridden, the mate", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") })).aBuilder.instantiate()"),
				DifferentialValueProbe(name: "mate overridden, the member made again, lap 2", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") })).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "mate overridden, the level's mate", expression: "R.mock(safeDIOverrides: .init(aBuilder: { marked(A(bBuilder: $0), \"rA\") })).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
			],
			["rA"],
		),
		"sendableRootTypeIsMemberBuiltAfterItsMate": (
			[
				DifferentialValueProbe(name: "nothing overridden, the level's member", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the level's member", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again beside it", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again beside it", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member built again, its level, lap 2", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member built again, its level, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again by the member, lap 2", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again by the member, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the member made again, lap 3", expression: "A.mock().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the member made again, lap 3", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(aBuilder: { marked(A(bBuilder: $0), \"cA\") }, { marked(C(bBuilder: $0, aBuilder: $1), \"c\") }), { marked(B(aBuilder: $0, cBuilder: $1), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().aBuilder?.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate()"),
			],
			["b", "c", "cA"],
		),
		"leftOutAtLevelOnCycle": (
			[
				DifferentialValueProbe(name: "all overridden, the level", expression: "A.mock(safeDIOverrides: .init(holderBuilder: .init(bBuilder: { marked(B(aBuilder: $0), \"holderB\") }, { marked(Holder(aBuilder: $0, bBuilder: $1), \"holder\") }))).holderBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the level's member", expression: "A.mock(safeDIOverrides: .init(holderBuilder: .init(bBuilder: { marked(B(aBuilder: $0), \"holderB\") }, { marked(Holder(aBuilder: $0, bBuilder: $1), \"holder\") }))).holderBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the left-out member", expression: "A.mock().holderBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the left-out member", expression: "A.mock(safeDIOverrides: .init(holderBuilder: .init(bBuilder: { marked(B(aBuilder: $0), \"holderB\") }, { marked(Holder(aBuilder: $0, bBuilder: $1), \"holder\") }))).holderBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the left-out member's received builder", expression: "A.mock().holderBuilder.instantiate().aBuilder.instantiate().bBuilder?.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the left-out member's received builder", expression: "A.mock(safeDIOverrides: .init(holderBuilder: .init(bBuilder: { marked(B(aBuilder: $0), \"holderB\") }, { marked(Holder(aBuilder: $0, bBuilder: $1), \"holder\") }))).holderBuilder.instantiate().aBuilder.instantiate().bBuilder?.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the left-out member made again, lap 2", expression: "A.mock().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the left-out member made again, lap 2", expression: "A.mock(safeDIOverrides: .init(holderBuilder: .init(bBuilder: { marked(B(aBuilder: $0), \"holderB\") }, { marked(Holder(aBuilder: $0, bBuilder: $1), \"holder\") }))).holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "nothing overridden, the left-out member made again, its level", expression: "A.mock().holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, the left-out member made again, its level", expression: "A.mock(safeDIOverrides: .init(holderBuilder: .init(bBuilder: { marked(B(aBuilder: $0), \"holderB\") }, { marked(Holder(aBuilder: $0, bBuilder: $1), \"holder\") }))).holderBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().holderBuilder.instantiate()"),
			],
			["holder", "holderB"],
		),
		"sendableLevelOnCycle": (
			[
				DifferentialValueProbe("A.mock().aBuilder.instantiate().bBuilder.instantiate().bBuilder?.instantiate()"),
				DifferentialValueProbe(name: "b overridden at the root, its received builder", expression: "A.mock(safeDIOverrides: .init(bBuilder: { marked(B(bBuilder: $0), \"b\") })).bBuilder.instantiate().bBuilder?.instantiate()"),
				DifferentialValueProbe(name: "b overridden at the root, lap 1", expression: "A.mock(safeDIOverrides: .init(bBuilder: { marked(B(bBuilder: $0), \"b\") })).aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "b overridden at the level, lap 1", expression: "A.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: { marked(B(bBuilder: $0), \"levelB\") }))).aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "b overridden at the level, its received builder", expression: "A.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: { marked(B(bBuilder: $0), \"levelB\") }))).aBuilder.instantiate().bBuilder.instantiate().bBuilder?.instantiate()"),
				DifferentialValueProbe(name: "b overridden at the level, lap 2", expression: "A.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: { marked(B(bBuilder: $0), \"levelB\") }))).aBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "the level overridden, lap 2", expression: "A.mock(safeDIOverrides: .init(aBuilder: .init({ marked(A(aBuilder: $0, bBuilder: $1), \"a\") }))).aBuilder.instantiate().aBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 1", expression: "A.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: { marked(B(bBuilder: $0), \"levelB\") }, { marked(A(aBuilder: $0, bBuilder: $1), \"a\") }), bBuilder: { marked(B(bBuilder: $0), \"b\") })).aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 2", expression: "A.mock(safeDIOverrides: .init(aBuilder: .init(bBuilder: { marked(B(bBuilder: $0), \"levelB\") }, { marked(A(aBuilder: $0, bBuilder: $1), \"a\") }), bBuilder: { marked(B(bBuilder: $0), \"b\") })).aBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
			],
			["a", "b", "levelB"],
		),
		"selfAtLevelOnCycle": (
			[
				DifferentialValueProbe("A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().cBuilder?.instantiate()"),
				DifferentialValueProbe(name: "c overridden, rebound by itself", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init({ marked(C(aBuilder: $0), \"c\") })))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().cBuilder?.instantiate()"),
				DifferentialValueProbe(name: "b overridden, rebound by itself", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init({ marked(B(cBuilder: $0), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().cBuilder?.instantiate()"),
				DifferentialValueProbe(name: "all overridden, rebound by itself", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init({ marked(C(aBuilder: $0), \"c\") }), { marked(B(cBuilder: $0), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().cBuilder?.instantiate()"),
				DifferentialValueProbe("A.mock().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "c overridden, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init({ marked(C(aBuilder: $0), \"c\") })))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "b overridden, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init({ marked(B(cBuilder: $0), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 2", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init({ marked(C(aBuilder: $0), \"c\") }), { marked(B(cBuilder: $0), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "b overridden, .bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "A.mock(safeDIOverrides: .init(bBuilder: .init({ marked(B(cBuilder: $0), \"b\") }))).bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
			],
			["b", "c"],
		),
		"cycle": (
			[
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().detail"),
				DifferentialValueProbe(name: "detail overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init(detail: { marked(Detail(screenBuilder: $0), \"detail\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().detail"),
				DifferentialValueProbe(name: "stepBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init(stepBuilder: .init({ marked(Step(screenBuilder: $0), \"stepBuilder\") })))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().detail"),
				DifferentialValueProbe(name: "screenBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init({ marked(Screen(stepBuilder: $0, detail: $1), \"screenBuilder\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().detail"),
				DifferentialValueProbe(name: "all overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init(stepBuilder: .init({ marked(Step(screenBuilder: $0), \"stepBuilder\") }), detail: { marked(Detail(screenBuilder: $0), \"detail\") }, { marked(Screen(stepBuilder: $0, detail: $1), \"screenBuilder\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().detail.screenBuilder.instantiate().detail"),
				DifferentialValueProbe("Root.mock().screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate()"),
				DifferentialValueProbe(name: "detail overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init(detail: { marked(Detail(screenBuilder: $0), \"detail\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate()"),
				DifferentialValueProbe(name: "stepBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init(stepBuilder: .init({ marked(Step(screenBuilder: $0), \"stepBuilder\") })))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate()"),
				DifferentialValueProbe(name: "screenBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init({ marked(Screen(stepBuilder: $0, detail: $1), \"screenBuilder\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(screenBuilder: .init(stepBuilder: .init({ marked(Step(screenBuilder: $0), \"stepBuilder\") }), detail: { marked(Detail(screenBuilder: $0), \"detail\") }, { marked(Screen(stepBuilder: $0, detail: $1), \"screenBuilder\") }))).screenBuilder.instantiate().stepBuilder.instantiate().screenBuilder.instantiate().stepBuilder.instantiate()"),
			],
			["detail", "stepBuilder", "screenBuilder"],
		),
		"level": (
			[
				DifferentialValueProbe("Root.mock().holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "leaf overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "cBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }, cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "leaf overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "cBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }, cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "leaf overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") })))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") })))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "cBuilder overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "all overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }, cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
			],
			["leaf", "aBuilder", "bBuilder", "cBuilder"],
		),
		"sendableLevel": (
			[
				DifferentialValueProbe("Root.mock().holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "leaf overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "cBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }, cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "leaf overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") })))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "cBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }, cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "leaf overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") })))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") })))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "cBuilder overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "all overridden, lap 3", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0, cBuilder: $1), \"bBuilder\") }, cBuilder: { marked(C(aBuilder: $0), \"cBuilder\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
			],
			["leaf", "aBuilder", "bBuilder", "cBuilder"],
		),
		"root": (
			[
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "leaf overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(bBuilder: { marked(B(aBuilder: $0), \"bBuilder\") })).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "all overridden, lap 1", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0), \"bBuilder\") })).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "leaf overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }))).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "aBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init({ marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }))).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "bBuilder overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(bBuilder: { marked(B(aBuilder: $0), \"bBuilder\") })).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "all overridden, lap 2", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"leaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"aBuilder\") }), bBuilder: { marked(B(aBuilder: $0), \"bBuilder\") })).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
			],
			["leaf", "aBuilder", "bBuilder"],
		),
		"twoLevels": (
			[
				DifferentialValueProbe("Root.mock().holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "holder overridden, .holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }))).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "root overridden, .holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "both overridden, .holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }), aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).holder.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "holder overridden, .holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }))).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "root overridden, .holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "both overridden, .holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }), aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).holder.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe("Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "holder overridden, .aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }))).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "root overridden, .aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "both overridden, .aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }), aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "holder overridden, .bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }))).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "root overridden, .bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "both overridden, .bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(holder: .init(aBuilder: .init(leaf: { marked(Leaf(), \"holderLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"holderA\") }), bBuilder: { marked(B(aBuilder: $0), \"holderB\") }), aBuilder: .init(leaf: { marked(Leaf(), \"rootLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"rootA\") }), bBuilder: { marked(B(aBuilder: $0), \"rootB\") })).bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
			],
			["holderLeaf", "holderA", "holderB", "rootLeaf", "rootA", "rootB"],
		),
		"twoTypes": (
			[
				DifferentialValueProbe("Root.mock().first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "first overridden, .first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }))).first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "second overridden, .first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "both overridden, .first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }), second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).first.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "first overridden, .first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }))).first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "second overridden, .first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "both overridden, .first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }), second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).first.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe("Root.mock().second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "first overridden, .second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }))).second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "second overridden, .second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe(name: "both overridden, .second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }), second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).second.aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock().second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "first overridden, .second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }))).second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "second overridden, .second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
				DifferentialValueProbe(name: "both overridden, .second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf", expression: "Root.mock(safeDIOverrides: .init(first: .init(aBuilder: .init(leaf: { marked(Leaf(), \"firstLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"firstA\") }), bBuilder: { marked(B(aBuilder: $0), \"firstB\") }), second: .init(bBuilder: { marked(B(aBuilder: $0), \"secondB\") }, aBuilder: .init(leaf: { marked(Leaf(), \"secondLeaf\") }, { marked(A(bBuilder: $0, leaf: $1), \"secondA\") })))).second.bBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate().leaf"),
			],
			["firstLeaf", "firstA", "firstB", "secondLeaf", "secondA", "secondB"],
		),
	]

	/// What `body` returns with every internal mock root node records accept laid out from them, and the report of each
	/// root of the run.
	/// The nodes `generate` asks of whether a sibling makes them again (`GenerationWork.Step.findingMockLoopMembers`),
	/// laying out mock roots from node records.
	private static func loopMembersFoundByWalkingParents(fixture: [String], filesToDelete: inout [URL]) async throws -> Int {
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
		continuation.finish()
		var found = 0
		for await counted in stream where counted.step == .findingMockLoopMembers {
			found += counted.elementCount
		}
		return found
	}

	private static func layingOutMockRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await body(&filesMade)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}

	/// `T8`'s function rebinds the `t7Builder` it receives, and `T9`, which the root's `T7` builds, builds a `T7` and a `T8`
	/// of its own: the `T8` `T9` builds reads `T9`'s `t7Builder`, as 2.4.5's `T8` nested in `T9`'s function reads it, so the
	/// rebinding keeps the places `T8`'s caller entered, where the `T7` `T9` entered is found.
	@Test
	mutating func mock_keepsRebindingPlacesEntered_whenAnotherParentOfRebindingFunctionBuildsMate() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Sendable {
			    public init(t7Builder: SendableInstantiator<T7>, t8Builder: SendableInstantiator<T8>) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }

			    @Instantiated let t7Builder: SendableInstantiator<T7>
			    @Instantiated let t8Builder: SendableInstantiator<T8>
			}
			""",
			"""
			@Instantiable
			public final class T7: Instantiable, Sendable {
			    public init(t8Builder: SendableInstantiator<T8>, t9Builder: SendableInstantiator<T9>) {
			        self.t8Builder = t8Builder
			        self.t9Builder = t9Builder
			    }

			    @Received let t8Builder: SendableInstantiator<T8>
			    @Instantiated let t9Builder: SendableInstantiator<T9>
			}
			""",
			"""
			@Instantiable
			public final class T8: Instantiable, Sendable {
			    public init(t7Builder: SendableInstantiator<T7>) {
			        self.t7Builder = t7Builder
			    }

			    @Received let t7Builder: SendableInstantiator<T7>
			}
			""",
			"""
			@Instantiable
			public final class T9: Instantiable, Sendable {
			    public init(t7Builder: SendableInstantiator<T7>, t8Builder: SendableInstantiator<T8>) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }

			    @Instantiated let t7Builder: SendableInstantiator<T7>
			    @Instantiated let t8Builder: SendableInstantiator<T8>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"Root+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            t7Builder: T7.SafeDIMockConfiguration = .init(),
			            t8Builder: (@Sendable (SendableInstantiator<T7>) -> T8)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                t7Builder: t7Builder,
			                t8Builder: t8Builder
			            )
			        }

			        var t7Builder: T7.SafeDIMockConfiguration { __safeDI_storage.t7Builder }
			        var t8Builder: (@Sendable (SendableInstantiator<T7>) -> T8)? { __safeDI_storage.t8Builder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                t7Builder: T7.SafeDIMockConfiguration,
			                t8Builder: (@Sendable (SendableInstantiator<T7>) -> T8)?
			            ) {
			                self.t7Builder = t7Builder
			                self.t8Builder = t8Builder
			            }

			            let t7Builder: T7.SafeDIMockConfiguration
			            let t8Builder: (@Sendable (SendableInstantiator<T7>) -> T8)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
			            let configuration: Configuration
			        }
			        nonisolated final class __safeDI_Place: Sendable {
			            let slot: Int?
			            let isNearestOfType: Bool
			            let configured: any Sendable
			            let above: __safeDI_Place?
			            let jump: __safeDI_Place?
			            let nearestOfTypeAbove: __safeDI_Place?
			            let configuredType: ObjectIdentifier
			            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
			            let depth: Int
			            let entered0: UInt64
			            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
			                self.slot = slot
			                self.isNearestOfType = isNearestOfType
			                self.configured = configured
			                self.above = above
			                let depthAbove = above?.depth ?? 0
			                let near = above?.jump
			                let nearDepth = near?.depth ?? 0
			                depth = depthAbove + 1
			                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
			                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
			                nearestOfTypeAbove = nearestAbove
			                configuredType = ObjectIdentifier(type(of: configured))
			                if isNearestOfType, let nearestAbove {
			                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
			                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
			                    nearestOfEachTypeAbove = nearestOfEachType
			                } else {
			                    nearestOfEachTypeAbove = [:]
			                }
			                let word = slot.map { $0 >> 6 } ?? -1
			                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
			                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
			            }
			            func has(_ slot: Int) -> Bool {
			                let bit: UInt64 = 1 << UInt64(slot & 63)
			                switch slot >> 6 {
			                case 0: return entered0 & bit != 0
			                default: return false
			                }
			            }
			        }
			        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
			            let configuration: Configuration
			            var top: __safeDI_Place?
			            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
			                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
			                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
			                if let candidate = place, candidate.configuredType != type {
			                    place = candidate.nearestOfEachTypeAbove[type]
			                }
			                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
			                return found.configuration
			            }
			            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
			                if var place = top, place.has(slot) {
			                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
			                        place = next
			                    }
			                    if let found = place.configured as? __safeDI_Configured<Handed> {
			                        return .init(configuration: found.configuration, top: place)
			                    }
			                }
			                if nearestOfType, let nearest = nearest(Handed.self) {
			                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
			                }
			                let configuration = handed()
			                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
			            }
			            func passing<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
			                .init(configuration: handed, top: top)
			            }
			        }
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        nonisolated struct __safeDI_Root_LoopOverrides: Sendable {
			            let t7Builder: T7.SafeDIMockConfiguration
			            let t8Builder: (@Sendable (SendableInstantiator<T7>) -> T8)?
			        }
			        let __safeDI_t7Builder__overrides = safeDIOverrides.t7Builder
			        let __safeDI_t8Builder__overrides = safeDIOverrides.t8Builder
			        let __safeDI_Root_loopConfiguration = __safeDI_Root_LoopOverrides(t7Builder: __safeDI_t7Builder__overrides, t8Builder: __safeDI_t8Builder__overrides)
			        @Sendable nonisolated func __safeDI_t7Builder(__safeDI_entered: __safeDI_Entered<T7.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> T7 {
			            let t8Builder = SendableInstantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(__safeDI_Root_loopConfiguration.t8Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
			            let t9Builder = SendableInstantiator<T9> { __safeDI_t9Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t9Builder)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t8Builder, t9Builder) } else { T7(t8Builder: t8Builder, t9Builder: t9Builder) }
			        }
			        @Sendable nonisolated func __safeDI_t9Builder(__safeDI_entered: __safeDI_Entered<T9.SafeDIMockConfiguration>) -> T9 {
			            let t7Builder = SendableInstantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_entered.entering(0, T7.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(t7Builder: .init(), t8Builder: __safeDI_entered.configuration.t8Builder)) }
			            let t8Builder = SendableInstantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.t8Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(t7Builder: .init(), t8Builder: __safeDI_entered.configuration.t8Builder)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t7Builder, t8Builder) } else { T9(t7Builder: t7Builder, t8Builder: t8Builder) }
			        }
			        @Sendable nonisolated func __safeDI_t8Builder(__safeDI_entered: __safeDI_Entered<(@Sendable (SendableInstantiator<T7>) -> T8)?>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> T8 {
			            let t7Builder = SendableInstantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.t7Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
			            return if let safeDIBuilder = __safeDI_entered.configuration { safeDIBuilder(t7Builder) } else { T8(t7Builder: t7Builder) }
			        }
			        let t7Builder = SendableInstantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_t7Builder__overrides), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
			        let t8Builder = SendableInstantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(__safeDI_t8Builder__overrides), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
			        return Root(t7Builder: t7Builder, t8Builder: t8Builder)
			    }
			}
			#endif
			""",
		])
	}

	/// `T1`'s function rebinds the `t2Builder` it receives from the mock root, and the `T2` that builder makes builds a `T1`
	/// of its own: the rebinding hands `t2Builder`'s function no place, as the root's body binds it, so that `T1` reads
	/// `t2Builder`'s field `t1Builder`, as 2.4.5 reads it, and not the root's `t1Builder` place `T1`'s caller entered.
	@Test
	mutating func mock_handsRebindingNoPlacesEntered_whenLoopMemberRebindsMateTheMockRootBinds() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(generateMock: true)
			public final class T1: Instantiable {
			    public init(t1Builder: Instantiator<T1>, t2Builder: Instantiator<T2>, t3Builder: Instantiator<T3>) { self.t1Builder = t1Builder; self.t2Builder = t2Builder; self.t3Builder = t3Builder }
			    @Instantiated let t1Builder: Instantiator<T1>
			    @Received let t2Builder: Instantiator<T2>
			    @Received let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T2: Instantiable {
			    public init(t1Builder: Instantiator<T1>, t2Builder: Instantiator<T2>) { self.t1Builder = t1Builder; self.t2Builder = t2Builder }
			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t2Builder: Instantiator<T2>
			}
			""",
			"""
			@Instantiable
			public final class T3: Instantiable {
			    public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
			    @Received let t1Builder: Instantiator<T1>
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles == [
			"T1+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension T1 {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            t1Builder: T1.SafeDIMockConfiguration = .init(),
			            t2Builder: T2.SafeDIMockConfiguration = .init(),
			            t3Builder: ((Instantiator<T1>) -> T3)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                t1Builder: t1Builder,
			                t2Builder: t2Builder,
			                t3Builder: t3Builder
			            )
			        }

			        var t1Builder: T1.SafeDIMockConfiguration { __safeDI_storage.t1Builder }
			        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
			        var t3Builder: ((Instantiator<T1>) -> T3)? { __safeDI_storage.t3Builder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                t1Builder: T1.SafeDIMockConfiguration,
			                t2Builder: T2.SafeDIMockConfiguration,
			                t3Builder: ((Instantiator<T1>) -> T3)?
			            ) {
			                self.t1Builder = t1Builder
			                self.t2Builder = t2Builder
			                self.t3Builder = t3Builder
			            }

			            let t1Builder: T1.SafeDIMockConfiguration
			            let t2Builder: T2.SafeDIMockConfiguration
			            let t3Builder: ((Instantiator<T1>) -> T3)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> T1 {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_t1Builder(__safeDI_entered: __safeDI_Entered<T1.SafeDIMockConfiguration>, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> T1 {
			            let t2Builder = Instantiator<T2> { __safeDI_t2Builder(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top?.has(1) == true ? __safeDI_entered.top : nil).entering(1, __safeDI_T1_loopConfiguration.t2Builder), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
			            let t3Builder = Instantiator<T3> {
			                __safeDI_t3Builder(__safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration)
			            }
			            let t1Builder = Instantiator<T1> { __safeDI_t1Builder(__safeDI_entered: __safeDI_entered.entering(0, T1.SafeDIMockConfiguration()), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t1Builder, t2Builder, t3Builder) } else { T1(t1Builder: t1Builder, t2Builder: t2Builder, t3Builder: t3Builder) }
			        }
			        func __safeDI_t2Builder(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> T2 {
			            let t3Builder = Instantiator<T3> {
			                __safeDI_t3Builder(__safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration)
			            }
			            let t2Builder = Instantiator<T2> { __safeDI_t2Builder(__safeDI_entered: __safeDI_entered.entering(1, T2.SafeDIMockConfiguration()), __safeDI_T1_loopConfiguration: .init(t1Builder: safeDIOverrides.t1Builder, t2Builder: safeDIOverrides.t2Builder)) }
			            let t1Builder = Instantiator<T1> { __safeDI_t1Builder_(t2Builder: t2Builder, t3Builder: t3Builder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t1Builder), __safeDI_T1_loopConfiguration: .init(t1Builder: safeDIOverrides.t1Builder, t2Builder: safeDIOverrides.t2Builder)) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t1Builder, t2Builder) } else { T2(t1Builder: t1Builder, t2Builder: t2Builder) }
			        }
			        func __safeDI_t3Builder(__safeDI_T1_loopConfiguration: SafeDIOverrides) -> T3 {
			            let t1Builder = Instantiator<T1> { __safeDI_t1Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_T1_loopConfiguration.t1Builder), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
			            return if let safeDIBuilder = safeDIOverrides.t3Builder { safeDIBuilder(t1Builder) } else { T3(t1Builder: t1Builder) }
			        }
			        func __safeDI_t1Builder_(t2Builder: Instantiator<T2>, t3Builder: Instantiator<T3>, __safeDI_entered: __safeDI_Entered<T1.SafeDIMockConfiguration>, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> T1 {
			            let t1Builder = Instantiator<T1> { __safeDI_t1Builder_(t2Builder: t2Builder, t3Builder: t3Builder, __safeDI_entered: __safeDI_entered.entering(0, T1.SafeDIMockConfiguration()), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t1Builder, t2Builder, t3Builder) } else { T1(t1Builder: t1Builder, t2Builder: t2Builder, t3Builder: t3Builder) }
			        }
			        let t1Builder = Instantiator<T1> { __safeDI_t1Builder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t1Builder), __safeDI_T1_loopConfiguration: .init(t1Builder: safeDIOverrides.t1Builder, t2Builder: safeDIOverrides.t2Builder)) }
			        let t2Builder = Instantiator<T2> { __safeDI_t2Builder(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.t2Builder), __safeDI_T1_loopConfiguration: safeDIOverrides) }
			        let t3Builder = Instantiator<T3> {
			            __safeDI_t3Builder(__safeDI_T1_loopConfiguration: safeDIOverrides)
			        }
			        return T1(t1Builder: t1Builder, t2Builder: t2Builder, t3Builder: t3Builder)
			    }
			}
			#endif

			#if DEBUG
			extension T1 {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            _ safeDIBuilder: ((Instantiator<T1>, Instantiator<T2>, Instantiator<T3>) -> T1)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Instantiator<T1>, Instantiator<T2>, Instantiator<T3>) -> T1)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                safeDIBuilder: ((Instantiator<T1>, Instantiator<T2>, Instantiator<T3>) -> T1)?
			            ) {
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let safeDIBuilder: ((Instantiator<T1>, Instantiator<T2>, Instantiator<T3>) -> T1)?
			        }
			    }
			}
			#endif
			""",
		], "Unexpected output \(output.mockFiles)")
	}

	@Test
	mutating func mock_handsSecondBuilderOfLoopMemberTypeTheLoopConfiguration_whenRootBuildsMemberTypeTwiceInsideCycle() async throws {
		let fixture = [
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>, otherT3Builder: Instantiator<T3>) {
			        self.t1Builder = t1Builder
			        self.t3Builder = t3Builder
			        self.otherT3Builder = otherT3Builder
			    }
			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t3Builder: Instantiator<T3>
			    @Instantiated let otherT3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T0: Instantiable {
			    public init(t3Builder: Instantiator<T3>) {
			        self.t3Builder = t3Builder
			    }
			    @Instantiated let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T1: Instantiable {
			    public init(t3Builder: Instantiator<T3>) {
			        self.t3Builder = t3Builder
			    }
			    @Received let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T3: Instantiable {
			    public init(t0Builder: Instantiator<T0>, t1Builder: Instantiator<T1>) {
			        self.t0Builder = t0Builder
			        self.t1Builder = t1Builder
			    }
			    @Instantiated let t0Builder: Instantiator<T0>
			    @Received let t1Builder: Instantiator<T1>
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t1Builder: ((Instantiator<T3>) -> T1)? = nil,
		            t3Builder: T3.SafeDIMockConfiguration = .init(),
		            otherT3Builder: T3.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t1Builder: t1Builder,
		                t3Builder: t3Builder,
		                otherT3Builder: otherT3Builder
		            )
		        }

		        var t1Builder: ((Instantiator<T3>) -> T1)? { __safeDI_storage.t1Builder }
		        var t3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }
		        var otherT3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.otherT3Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t1Builder: ((Instantiator<T3>) -> T1)?,
		                t3Builder: T3.SafeDIMockConfiguration,
		                otherT3Builder: T3.SafeDIMockConfiguration
		            ) {
		                self.t1Builder = t1Builder
		                self.t3Builder = t3Builder
		                self.otherT3Builder = otherT3Builder
		            }

		            let t1Builder: ((Instantiator<T3>) -> T1)?
		            let t3Builder: T3.SafeDIMockConfiguration
		            let otherT3Builder: T3.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_t1Builder(__safeDI_Root_loopConfiguration: SafeDIOverrides) -> T1 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.t3Builder, nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = safeDIOverrides.t1Builder { safeDIBuilder(t3Builder) } else { T1(t3Builder: t3Builder) }
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T3 {
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t0Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder) }
		        }
		        func __safeDI_t0Builder(__safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T0 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, T3.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder) } else { T0(t3Builder: t3Builder) }
		        }
		        let t1Builder = Instantiator<T1> {
		            __safeDI_t1Builder(__safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t3Builder, nearestOfType: true), __safeDI_Root_loopConfiguration: safeDIOverrides) }
		        func __safeDI_otherT3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T3 {
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder_(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t0Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder) }
		        }
		        func __safeDI_t0Builder_(__safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T0 {
		            let t3Builder = Instantiator<T3> { __safeDI_otherT3Builder(__safeDI_entered: __safeDI_entered.entering(0, T3.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder) } else { T0(t3Builder: t3Builder) }
		        }
		        let otherT3Builder = Instantiator<T3> { __safeDI_otherT3Builder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.otherT3Builder), __safeDI_Root_loopConfiguration: safeDIOverrides) }
		        return Root(t1Builder: t1Builder, t3Builder: t3Builder, otherT3Builder: otherT3Builder)
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_readsLoopMateItDeclaresItself_whenSecondLoopOfBuildersSitsInsideCycleOfWorldBuiltTwoWays() async throws {
		let fixture = [
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>, otherT3Builder: Instantiator<T3>, t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t1Builder = t1Builder
			        self.t3Builder = t3Builder
			        self.otherT3Builder = otherT3Builder
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t3Builder: Instantiator<T3>
			    @Instantiated let otherT3Builder: Instantiator<T3>
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			}
			""",
			"""
			@Instantiable
			public final class T0: Instantiable {
			    public init(t3Builder: Instantiator<T3>) {
			        self.t3Builder = t3Builder
			    }
			    @Instantiated let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T1: Instantiable {
			    public init(t3Builder: Instantiator<T3>) {
			        self.t3Builder = t3Builder
			    }
			    @Received let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T3: Instantiable {
			    public init(t0Builder: Instantiator<T0>, t1Builder: Instantiator<T1>) {
			        self.t0Builder = t0Builder
			        self.t1Builder = t1Builder
			    }
			    @Instantiated let t0Builder: Instantiator<T0>
			    @Received let t1Builder: Instantiator<T1>
			}
			""",
			"""
			@Instantiable
			public final class T7: Instantiable {
			    public init(t8Builder: Instantiator<T8>, t9Builder: Instantiator<T9>) {
			        self.t8Builder = t8Builder
			        self.t9Builder = t9Builder
			    }
			    @Received let t8Builder: Instantiator<T8>
			    @Instantiated let t9Builder: Instantiator<T9>
			}
			""",
			"""
			@Instantiable
			public final class T8: Instantiable {
			    public init(t7Builder: Instantiator<T7>) {
			        self.t7Builder = t7Builder
			    }
			    @Received let t7Builder: Instantiator<T7>
			}
			""",
			"""
			@Instantiable
			public final class T9: Instantiable {
			    public init(t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t1Builder: ((Instantiator<T3>) -> T1)? = nil,
		            t3Builder: T3.SafeDIMockConfiguration = .init(),
		            otherT3Builder: T3.SafeDIMockConfiguration = .init(),
		            t7Builder: T7.SafeDIMockConfiguration = .init(),
		            t8Builder: ((Instantiator<T7>) -> T8)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t1Builder: t1Builder,
		                t3Builder: t3Builder,
		                otherT3Builder: otherT3Builder,
		                t7Builder: t7Builder,
		                t8Builder: t8Builder
		            )
		        }

		        var t1Builder: ((Instantiator<T3>) -> T1)? { __safeDI_storage.t1Builder }
		        var t3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }
		        var otherT3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.otherT3Builder }
		        var t7Builder: T7.SafeDIMockConfiguration { __safeDI_storage.t7Builder }
		        var t8Builder: ((Instantiator<T7>) -> T8)? { __safeDI_storage.t8Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t1Builder: ((Instantiator<T3>) -> T1)?,
		                t3Builder: T3.SafeDIMockConfiguration,
		                otherT3Builder: T3.SafeDIMockConfiguration,
		                t7Builder: T7.SafeDIMockConfiguration,
		                t8Builder: ((Instantiator<T7>) -> T8)?
		            ) {
		                self.t1Builder = t1Builder
		                self.t3Builder = t3Builder
		                self.otherT3Builder = otherT3Builder
		                self.t7Builder = t7Builder
		                self.t8Builder = t8Builder
		            }

		            let t1Builder: ((Instantiator<T3>) -> T1)?
		            let t3Builder: T3.SafeDIMockConfiguration
		            let otherT3Builder: T3.SafeDIMockConfiguration
		            let t7Builder: T7.SafeDIMockConfiguration
		            let t8Builder: ((Instantiator<T7>) -> T8)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_t1Builder(__safeDI_Root_loopConfiguration: SafeDIOverrides) -> T1 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.t3Builder, nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = safeDIOverrides.t1Builder { safeDIBuilder(t3Builder) } else { T1(t3Builder: t3Builder) }
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T3 {
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t0Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder) }
		        }
		        func __safeDI_t0Builder(__safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T0 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, T3.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder) } else { T0(t3Builder: t3Builder) }
		        }
		        let t1Builder = Instantiator<T1> {
		            __safeDI_t1Builder(__safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t3Builder, nearestOfType: true), __safeDI_Root_loopConfiguration: safeDIOverrides) }
		        func __safeDI_otherT3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T3 {
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder_(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t0Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder) }
		        }
		        func __safeDI_t0Builder_(__safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T0 {
		            let t3Builder = Instantiator<T3> { __safeDI_otherT3Builder(__safeDI_entered: __safeDI_entered.entering(0, T3.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder) } else { T0(t3Builder: t3Builder) }
		        }
		        let otherT3Builder = Instantiator<T3> { __safeDI_otherT3Builder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.otherT3Builder), __safeDI_Root_loopConfiguration: safeDIOverrides) }
		        func __safeDI_t7Builder(__safeDI_entered: __safeDI_Entered<T7.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T7 {
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(__safeDI_Root_loopConfiguration.t8Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let t9Builder = Instantiator<T9> { __safeDI_t9Builder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.t9Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t8Builder, t9Builder) } else { T7(t8Builder: t8Builder, t9Builder: t9Builder) }
		        }
		        func __safeDI_t9Builder(__safeDI_entered: __safeDI_Entered<T9.SafeDIMockConfiguration>) -> T9 {
		            let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_entered.entering(2, T7.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: .init(t7Builder: safeDIOverrides.t7Builder, t8Builder: __safeDI_entered.configuration.t8Builder)) }
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.t8Builder), __safeDI_Root_loopConfiguration: .init(t7Builder: safeDIOverrides.t7Builder, t8Builder: __safeDI_entered.configuration.t8Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t7Builder, t8Builder) } else { T9(t7Builder: t7Builder, t8Builder: t8Builder) }
		        }
		        func __safeDI_t8Builder(__safeDI_entered: __safeDI_Entered<((Instantiator<T7>) -> T8)?>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> T8 {
		            let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_Root_loopConfiguration.t7Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration { safeDIBuilder(t7Builder) } else { T8(t7Builder: t7Builder) }
		        }
		        let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t7Builder), __safeDI_Root_loopConfiguration: safeDIOverrides) }
		        let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.t8Builder), __safeDI_Root_loopConfiguration: .init(t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder)) }
		        return Root(t1Builder: t1Builder, t3Builder: t3Builder, otherT3Builder: otherT3Builder, t7Builder: t7Builder, t8Builder: t8Builder)
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_handsOtherLoopsFieldsTheConfigurationMockHolds_whenSecondLoopOfBuildersSitsInsideCycleAndRootHandsLoopsAStructOfFields() async throws {
		let fixture = [
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>, otherT3Builder: Instantiator<T3>, t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t1Builder = t1Builder
			        self.t3Builder = t3Builder
			        self.otherT3Builder = otherT3Builder
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t3Builder: Instantiator<T3>
			    @Instantiated let otherT3Builder: Instantiator<T3>
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			}
			""",
			"""
			@Instantiable
			public final class T0: Instantiable {
			    public init(t3Builder: Instantiator<T3>) {
			        self.t3Builder = t3Builder
			    }
			    @Instantiated let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T1: Instantiable {
			    public init(t3Builder: Instantiator<T3>) {
			        self.t3Builder = t3Builder
			    }
			    @Received let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T3: Instantiable {
			    public init(t0Builder: Instantiator<T0>, t1Builder: Instantiator<T1>, stamp: Stamp = Stamp()) {
			        self.t0Builder = t0Builder
			        self.t1Builder = t1Builder
			    }
			    @Instantiated let t0Builder: Instantiator<T0>
			    @Received let t1Builder: Instantiator<T1>
			}
			""",
			"""
			@Instantiable
			public final class T7: Instantiable {
			    public init(t8Builder: Instantiator<T8>, t9Builder: Instantiator<T9>) {
			        self.t8Builder = t8Builder
			        self.t9Builder = t9Builder
			    }
			    @Received let t8Builder: Instantiator<T8>
			    @Instantiated let t9Builder: Instantiator<T9>
			}
			""",
			"""
			@Instantiable
			public final class T8: Instantiable {
			    public init(t7Builder: Instantiator<T7>) {
			        self.t7Builder = t7Builder
			    }
			    @Received let t7Builder: Instantiator<T7>
			}
			""",
			"""
			@Instantiable
			public final class T9: Instantiable {
			    public init(t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			}
			""",
			"""
			public final class Stamp {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t1Builder: ((Instantiator<T3>) -> T1)? = nil,
		            t3Builder: T3.SafeDIMockConfiguration = .init(),
		            otherT3Builder: T3.SafeDIMockConfiguration = .init(),
		            t7Builder: T7.SafeDIMockConfiguration = .init(),
		            t8Builder: ((Instantiator<T7>) -> T8)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t1Builder: t1Builder,
		                t3Builder: t3Builder,
		                otherT3Builder: otherT3Builder,
		                t7Builder: t7Builder,
		                t8Builder: t8Builder
		            )
		        }

		        var t1Builder: ((Instantiator<T3>) -> T1)? { __safeDI_storage.t1Builder }
		        var t3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }
		        var otherT3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.otherT3Builder }
		        var t7Builder: T7.SafeDIMockConfiguration { __safeDI_storage.t7Builder }
		        var t8Builder: ((Instantiator<T7>) -> T8)? { __safeDI_storage.t8Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t1Builder: ((Instantiator<T3>) -> T1)?,
		                t3Builder: T3.SafeDIMockConfiguration,
		                otherT3Builder: T3.SafeDIMockConfiguration,
		                t7Builder: T7.SafeDIMockConfiguration,
		                t8Builder: ((Instantiator<T7>) -> T8)?
		            ) {
		                self.t1Builder = t1Builder
		                self.t3Builder = t3Builder
		                self.otherT3Builder = otherT3Builder
		                self.t7Builder = t7Builder
		                self.t8Builder = t8Builder
		            }

		            let t1Builder: ((Instantiator<T3>) -> T1)?
		            let t3Builder: T3.SafeDIMockConfiguration
		            let otherT3Builder: T3.SafeDIMockConfiguration
		            let t7Builder: T7.SafeDIMockConfiguration
		            let t8Builder: ((Instantiator<T7>) -> T8)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_Root_LoopOverrides {
		            let t3Builder: T3.SafeDIMockConfiguration
		            let t7Builder: T7.SafeDIMockConfiguration?
		            let t8Builder: ((Instantiator<T7>) -> T8)?
		        }
		        func __safeDI_t1Builder(__safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> T1 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.t3Builder, nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = safeDIOverrides.t1Builder { safeDIBuilder(t3Builder) } else { T1(t3Builder: t3Builder) }
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> T3 {
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? T0.SafeDIMockConfiguration() : __safeDI_entered.configuration.t0Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T3(t0Builder: t0Builder, t1Builder: t1Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder, __safeDI_entered.configuration.stamp) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_t0Builder(__safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> T0 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, T3.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T0(t3Builder: t3Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder) } else { T0(t3Builder: t3Builder) }
		        }
		        let t1Builder = Instantiator<T1> {
		            __safeDI_t1Builder(__safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder))
		        }
		        let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t3Builder, nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder)) }
		        func __safeDI_t0Builder_(__safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> T0 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder_(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, T3.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T0(t3Builder: t3Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder) } else { T0(t3Builder: t3Builder) }
		        }
		        func __safeDI_t3Builder_(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> T3 {
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder_(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? T0.SafeDIMockConfiguration() : __safeDI_entered.configuration.t0Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T3(t0Builder: t0Builder, t1Builder: t1Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder, __safeDI_entered.configuration.stamp) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_otherT3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> T3 {
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder_(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t0Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder, __safeDI_entered.configuration.stamp) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        let otherT3Builder = Instantiator<T3> { __safeDI_otherT3Builder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.otherT3Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder)) }
		        func __safeDI_t7Builder(__safeDI_entered: __safeDI_Entered<T7.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> T7 {
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(__safeDI_Root_loopConfiguration.t8Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let t9Builder = Instantiator<T9> { __safeDI_t9Builder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.t9Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t8Builder, t9Builder) } else { T7(t8Builder: t8Builder, t9Builder: t9Builder) }
		        }
		        func __safeDI_t9Builder(__safeDI_entered: __safeDI_Entered<T9.SafeDIMockConfiguration>) -> T9 {
		            let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_entered.entering(2, T7.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: __safeDI_entered.configuration.t8Builder)) }
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.t8Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: __safeDI_entered.configuration.t8Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t7Builder, t8Builder) } else { T9(t7Builder: t7Builder, t8Builder: t8Builder) }
		        }
		        func __safeDI_t8Builder(__safeDI_entered: __safeDI_Entered<((Instantiator<T7>) -> T8)?>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> T8 {
		            let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_Root_loopConfiguration.t7Builder.map { __safeDI_entered.entering(2, $0) } ?? __safeDI_entered.entering(2, T7.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration { safeDIBuilder(t7Builder) } else { T8(t7Builder: t7Builder) }
		        }
		        let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t7Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder)) }
		        let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.t8Builder), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder)) }
		        return Root(t1Builder: t1Builder, t3Builder: t3Builder, otherT3Builder: otherT3Builder, t7Builder: t7Builder, t8Builder: t8Builder)
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_readsRootOverrideOfMemberOnlyRootBuiltMembersMakeAgain_whenLevelOfAnotherMembersTypeHasNoFieldOfIt() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(featureBuilder: Instantiator<Feature>) {
			        self.featureBuilder = featureBuilder
			    }
			    @Instantiated let featureBuilder: Instantiator<Feature>
			}
			""",
			"""
			@Instantiable
			public final class Feature: Instantiable {
			    public init(factoryBuilder: Instantiator<Factory>, nodeBuilderAlias: Instantiator<Node>, anyNodeBuilder: ErasedInstantiator<Node?, AnyNode>) {
			        self.factoryBuilder = factoryBuilder
			        self.nodeBuilderAlias = nodeBuilderAlias
			        self.anyNodeBuilder = anyNodeBuilder
			    }
			    @Instantiated let factoryBuilder: Instantiator<Factory>
			    @Received(fulfilledByDependencyNamed: "nodeBuilder", ofType: Instantiator<Node>.self) let nodeBuilderAlias: Instantiator<Node>
			    @Received let anyNodeBuilder: ErasedInstantiator<Node?, AnyNode>
			}
			""",
			"""
			@Instantiable
			public final class Factory: Instantiable {
			    public init(anyNodeBuilder: ErasedInstantiator<Node?, AnyNode>) {
			        self.anyNodeBuilder = anyNodeBuilder
			    }
			    @Instantiated(fulfilledByType: "Node", erasedToConcreteExistential: true) let anyNodeBuilder: ErasedInstantiator<Node?, AnyNode>
			}
			""",
			"""
			@Instantiable
			public final class Node: Instantiable {
			    public init(previous: Node?, nodeBuilder: Instantiator<Node>, backBuilderAlias: Instantiator<Back>) {
			        self.previous = previous
			        self.nodeBuilder = nodeBuilder
			        self.backBuilderAlias = backBuilderAlias
			    }
			    @Forwarded let previous: Node?
			    @Instantiated let nodeBuilder: Instantiator<Node>
			    @Received(fulfilledByDependencyNamed: "backBuilder", ofType: Instantiator<Back>.self) let backBuilderAlias: Instantiator<Back>
			}

			public final class AnyNode {
			    public init(_ value: Node) {
			        self.value = value
			    }
			    public let value: Node
			}
			""",
			"""
			@Instantiable
			public final class Back: Instantiable {
			    public init(featureBuilder: Instantiator<Feature>?) {
			        self.featureBuilder = featureBuilder
			    }
			    @Received(onlyIfAvailable: true) let featureBuilder: Instantiator<Feature>?
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            featureBuilder: Feature.SafeDIMockConfiguration = .init(),
		            nodeBuilder: Node.SafeDIMockConfiguration = .init(),
		            anyNodeBuilder: Node.SafeDIMockConfiguration = .init(),
		            backBuilder: ((Instantiator<Feature>?) -> Back)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                featureBuilder: featureBuilder,
		                nodeBuilder: nodeBuilder,
		                anyNodeBuilder: anyNodeBuilder,
		                backBuilder: backBuilder
		            )
		        }

		        var featureBuilder: Feature.SafeDIMockConfiguration { __safeDI_storage.featureBuilder }
		        var nodeBuilder: Node.SafeDIMockConfiguration { __safeDI_storage.nodeBuilder }
		        var anyNodeBuilder: Node.SafeDIMockConfiguration { __safeDI_storage.anyNodeBuilder }
		        var backBuilder: ((Instantiator<Feature>?) -> Back)? { __safeDI_storage.backBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                featureBuilder: Feature.SafeDIMockConfiguration,
		                nodeBuilder: Node.SafeDIMockConfiguration,
		                anyNodeBuilder: Node.SafeDIMockConfiguration,
		                backBuilder: ((Instantiator<Feature>?) -> Back)?
		            ) {
		                self.featureBuilder = featureBuilder
		                self.nodeBuilder = nodeBuilder
		                self.anyNodeBuilder = anyNodeBuilder
		                self.backBuilder = backBuilder
		            }

		            let featureBuilder: Feature.SafeDIMockConfiguration
		            let nodeBuilder: Node.SafeDIMockConfiguration
		            let anyNodeBuilder: Node.SafeDIMockConfiguration
		            let backBuilder: ((Instantiator<Feature>?) -> Back)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_featureBuilder(safeDIOverrides: Feature.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Feature {
		            let nodeBuilder = Instantiator<Node> { __safeDI_nodeBuilder_(previous: $0, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.nodeBuilder, nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let anyNodeBuilder = ErasedInstantiator<Node?, AnyNode> { __safeDI_anyNodeBuilder_(previous: $0, __safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_Root_loopConfiguration.anyNodeBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let backBuilder = Instantiator<Back> {
		                __safeDI_backBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let factoryBuilder = Instantiator<Factory> {
		                __safeDI_factoryBuilder(backBuilder: backBuilder, safeDIOverrides: safeDIOverrides.factoryBuilder)
		            }
		            let nodeBuilderAlias: Instantiator<Node> = nodeBuilder // Declared as Feature.nodeBuilderAlias
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(factoryBuilder, nodeBuilderAlias, anyNodeBuilder) } else { Feature(factoryBuilder: factoryBuilder, nodeBuilderAlias: nodeBuilderAlias, anyNodeBuilder: anyNodeBuilder) }
		        }
		        func __safeDI_nodeBuilder_(previous: Node?, __safeDI_entered: __safeDI_Entered<Node.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Node {
		            let backBuilder = Instantiator<Back> {
		                __safeDI_backBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let nodeBuilder = Instantiator<Node> { __safeDI_nodeBuilder_(previous: $0, __safeDI_entered: __safeDI_entered.entering(0, Node.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let backBuilderAlias: Instantiator<Back> = backBuilder // Declared as Node.backBuilderAlias
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(previous, nodeBuilder, backBuilderAlias) } else { Node(previous: previous, nodeBuilder: nodeBuilder, backBuilderAlias: backBuilderAlias) }
		        }
		        func __safeDI_anyNodeBuilder_(previous: Node?, __safeDI_entered: __safeDI_Entered<Node.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> AnyNode {
		            let backBuilder = Instantiator<Back> {
		                __safeDI_backBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let nodeBuilder = Instantiator<Node> { __safeDI_nodeBuilder(previous: $0, backBuilder: backBuilder, __safeDI_entered: __safeDI_entered.entering(0, Node.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: .init(featureBuilder: safeDIOverrides.featureBuilder, nodeBuilder: __safeDI_entered.configuration, anyNodeBuilder: safeDIOverrides.anyNodeBuilder)) }
		            let backBuilderAlias: Instantiator<Back> = backBuilder // Declared as Node.backBuilderAlias
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyNode(safeDIBuilder(previous, nodeBuilder, backBuilderAlias)) } else { AnyNode(Node(previous: previous, nodeBuilder: nodeBuilder, backBuilderAlias: backBuilderAlias)) }
		        }
		        func __safeDI_backBuilder(__safeDI_Root_loopConfiguration: SafeDIOverrides) -> Back {
		            let featureBuilder = Instantiator<Feature> {
		                __safeDI_featureBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.featureBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides.backBuilder { safeDIBuilder(featureBuilder) } else { Back(featureBuilder: featureBuilder) }
		        }
		        func __safeDI_factoryBuilder(backBuilder: Instantiator<Back>, safeDIOverrides: Factory.SafeDIMockConfiguration) -> Factory {
		            let anyNodeBuilder = ErasedInstantiator<Node?, AnyNode> { __safeDI_anyNodeBuilder(previous: $0, backBuilder: backBuilder, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.anyNodeBuilder)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anyNodeBuilder) } else { Factory(anyNodeBuilder: anyNodeBuilder) }
		        }
		        func __safeDI_anyNodeBuilder(previous: Node?, backBuilder: Instantiator<Back>, __safeDI_entered: __safeDI_Entered<Node.SafeDIMockConfiguration>) -> AnyNode {
		            let nodeBuilder = Instantiator<Node> { __safeDI_nodeBuilder(previous: $0, backBuilder: backBuilder, __safeDI_entered: __safeDI_entered.entering(0, Node.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: .init(featureBuilder: safeDIOverrides.featureBuilder, nodeBuilder: __safeDI_entered.configuration, anyNodeBuilder: safeDIOverrides.anyNodeBuilder)) }
		            let backBuilderAlias: Instantiator<Back> = backBuilder // Declared as Node.backBuilderAlias
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyNode(safeDIBuilder(previous, nodeBuilder, backBuilderAlias)) } else { AnyNode(Node(previous: previous, nodeBuilder: nodeBuilder, backBuilderAlias: backBuilderAlias)) }
		        }
		        func __safeDI_nodeBuilder(previous: Node?, backBuilder: Instantiator<Back>, __safeDI_entered: __safeDI_Entered<Node.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> Node {
		            let nodeBuilder = Instantiator<Node> { __safeDI_nodeBuilder(previous: $0, backBuilder: backBuilder, __safeDI_entered: __safeDI_entered.entering(0, Node.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let backBuilderAlias: Instantiator<Back> = backBuilder // Declared as Node.backBuilderAlias
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(previous, nodeBuilder, backBuilderAlias) } else { Node(previous: previous, nodeBuilder: nodeBuilder, backBuilderAlias: backBuilderAlias) }
		        }
		        let featureBuilder = Instantiator<Feature> {
		            __safeDI_featureBuilder(safeDIOverrides: safeDIOverrides.featureBuilder, __safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        return Root(featureBuilder: featureBuilder)
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_readsRootOverrideOfMemberOnlyRootBuiltMembersMakeAgain_whenLevelOfAnotherMembersTypeHasNoFieldOfItAndLoopIsHandedStructOfFields() async throws {
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(featureBuilder: Instantiator<Feature>, stamp: Stamp = Stamp()) {
			        self.featureBuilder = featureBuilder
			    }
			    @Instantiated let featureBuilder: Instantiator<Feature>
			}
			""",
			"""
			@Instantiable
			public final class Feature: Instantiable {
			    public init(factoryBuilder: Instantiator<Factory>, nodeBuilderAlias: Instantiator<Node>, anyNodeBuilder: ErasedInstantiator<Node?, AnyNode>, stamp: Stamp = Stamp()) {
			        self.factoryBuilder = factoryBuilder
			        self.nodeBuilderAlias = nodeBuilderAlias
			        self.anyNodeBuilder = anyNodeBuilder
			    }
			    @Instantiated let factoryBuilder: Instantiator<Factory>
			    @Received(fulfilledByDependencyNamed: "nodeBuilder", ofType: Instantiator<Node>.self) let nodeBuilderAlias: Instantiator<Node>
			    @Received let anyNodeBuilder: ErasedInstantiator<Node?, AnyNode>
			}
			""",
			"""
			@Instantiable
			public final class Factory: Instantiable {
			    public init(anyNodeBuilder: ErasedInstantiator<Node?, AnyNode>, stamp: Stamp = Stamp()) {
			        self.anyNodeBuilder = anyNodeBuilder
			    }
			    @Instantiated(fulfilledByType: "Node", erasedToConcreteExistential: true) let anyNodeBuilder: ErasedInstantiator<Node?, AnyNode>
			}
			""",
			"""
			@Instantiable
			public final class Node: Instantiable {
			    public init(previous: Node?, nodeBuilder: Instantiator<Node>, backBuilderAlias: Instantiator<Back>, stamp: Stamp = Stamp()) {
			        self.previous = previous
			        self.nodeBuilder = nodeBuilder
			        self.backBuilderAlias = backBuilderAlias
			    }
			    @Forwarded let previous: Node?
			    @Instantiated let nodeBuilder: Instantiator<Node>
			    @Received(fulfilledByDependencyNamed: "backBuilder", ofType: Instantiator<Back>.self) let backBuilderAlias: Instantiator<Back>
			}

			public final class AnyNode {
			    public init(_ value: Node) {
			        self.value = value
			    }
			    public let value: Node
			}
			""",
			"""
			@Instantiable
			public final class Back: Instantiable {
			    public init(featureBuilder: Instantiator<Feature>?, stamp: Stamp = Stamp()) {
			        self.featureBuilder = featureBuilder
			    }
			    @Received(onlyIfAvailable: true) let featureBuilder: Instantiator<Feature>?
			}
			""",
			"""
			public final class Stamp {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            featureBuilder: Feature.SafeDIMockConfiguration = .init(),
		            nodeBuilder: Node.SafeDIMockConfiguration = .init(),
		            anyNodeBuilder: Node.SafeDIMockConfiguration = .init(),
		            backBuilder: Back.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                featureBuilder: featureBuilder,
		                nodeBuilder: nodeBuilder,
		                anyNodeBuilder: anyNodeBuilder,
		                backBuilder: backBuilder
		            )
		        }

		        var featureBuilder: Feature.SafeDIMockConfiguration { __safeDI_storage.featureBuilder }
		        var nodeBuilder: Node.SafeDIMockConfiguration { __safeDI_storage.nodeBuilder }
		        var anyNodeBuilder: Node.SafeDIMockConfiguration { __safeDI_storage.anyNodeBuilder }
		        var backBuilder: Back.SafeDIMockConfiguration { __safeDI_storage.backBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                featureBuilder: Feature.SafeDIMockConfiguration,
		                nodeBuilder: Node.SafeDIMockConfiguration,
		                anyNodeBuilder: Node.SafeDIMockConfiguration,
		                backBuilder: Back.SafeDIMockConfiguration
		            ) {
		                self.featureBuilder = featureBuilder
		                self.nodeBuilder = nodeBuilder
		                self.anyNodeBuilder = anyNodeBuilder
		                self.backBuilder = backBuilder
		            }

		            let featureBuilder: Feature.SafeDIMockConfiguration
		            let nodeBuilder: Node.SafeDIMockConfiguration
		            let anyNodeBuilder: Node.SafeDIMockConfiguration
		            let backBuilder: Back.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        stamp: Stamp = Stamp(),
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_Root_LoopOverrides {
		            let featureBuilder: Feature.SafeDIMockConfiguration
		            let nodeBuilder: Node.SafeDIMockConfiguration?
		            let anyNodeBuilder: Node.SafeDIMockConfiguration
		        }
		        func __safeDI_featureBuilder(safeDIOverrides: Feature.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> Feature {
		            let nodeBuilder = Instantiator<Node> { __safeDI_nodeBuilder_(previous: $0, __safeDI_entered: __safeDI_Root_loopConfiguration.nodeBuilder.map { __safeDI_entered.entering(0, $0, nearestOfType: true) } ?? __safeDI_entered.leavingOut.entering(0, Node.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let anyNodeBuilder = ErasedInstantiator<Node?, AnyNode> { __safeDI_anyNodeBuilder_(previous: $0, __safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_Root_loopConfiguration.anyNodeBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let backBuilder = Instantiator<Back> {
		                __safeDI_backBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let factoryBuilder = Instantiator<Factory> {
		                __safeDI_factoryBuilder(backBuilder: backBuilder, safeDIOverrides: safeDIOverrides.factoryBuilder)
		            }
		            let nodeBuilderAlias: Instantiator<Node> = nodeBuilder // Declared as Feature.nodeBuilderAlias
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(factoryBuilder, nodeBuilderAlias, anyNodeBuilder, safeDIOverrides.stamp) } else { Feature(factoryBuilder: factoryBuilder, nodeBuilderAlias: nodeBuilderAlias, anyNodeBuilder: anyNodeBuilder, stamp: safeDIOverrides.stamp) }
		        }
		        func __safeDI_nodeBuilder_(previous: Node?, __safeDI_entered: __safeDI_Entered<Node.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> Node {
		            let backBuilder = Instantiator<Back> {
		                __safeDI_backBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let nodeBuilder = Instantiator<Node> { __safeDI_nodeBuilder_(previous: $0, __safeDI_entered: __safeDI_entered.leavingOut.entering(0, Node.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let backBuilderAlias: Instantiator<Back> = backBuilder // Declared as Node.backBuilderAlias
		            return if __safeDI_entered.isLeftOut { Node(previous: previous, nodeBuilder: nodeBuilder, backBuilderAlias: backBuilderAlias) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(previous, nodeBuilder, backBuilderAlias, __safeDI_entered.configuration.stamp) } else { Node(previous: previous, nodeBuilder: nodeBuilder, backBuilderAlias: backBuilderAlias, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_anyNodeBuilder_(previous: Node?, __safeDI_entered: __safeDI_Entered<Node.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> AnyNode {
		            let backBuilder = Instantiator<Back> {
		                __safeDI_backBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let nodeBuilder = Instantiator<Node> { __safeDI_nodeBuilder(previous: $0, backBuilder: backBuilder, __safeDI_entered: __safeDI_entered.leavingOut.entering(0, Node.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(featureBuilder: safeDIOverrides.featureBuilder, nodeBuilder: __safeDI_entered.configuration, anyNodeBuilder: safeDIOverrides.anyNodeBuilder)) }
		            let backBuilderAlias: Instantiator<Back> = backBuilder // Declared as Node.backBuilderAlias
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyNode(safeDIBuilder(previous, nodeBuilder, backBuilderAlias, __safeDI_entered.configuration.stamp)) } else { AnyNode(Node(previous: previous, nodeBuilder: nodeBuilder, backBuilderAlias: backBuilderAlias, stamp: __safeDI_entered.configuration.stamp)) }
		        }
		        func __safeDI_backBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> Back {
		            let featureBuilder = Instantiator<Feature> {
		                __safeDI_featureBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.featureBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides.backBuilder.safeDIBuilder { safeDIBuilder(featureBuilder, safeDIOverrides.backBuilder.stamp) } else { Back(featureBuilder: featureBuilder, stamp: safeDIOverrides.backBuilder.stamp) }
		        }
		        func __safeDI_factoryBuilder(backBuilder: Instantiator<Back>, safeDIOverrides: Factory.SafeDIMockConfiguration) -> Factory {
		            let anyNodeBuilder = ErasedInstantiator<Node?, AnyNode> { __safeDI_anyNodeBuilder(previous: $0, backBuilder: backBuilder, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.anyNodeBuilder)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anyNodeBuilder, safeDIOverrides.stamp) } else { Factory(anyNodeBuilder: anyNodeBuilder, stamp: safeDIOverrides.stamp) }
		        }
		        func __safeDI_anyNodeBuilder(previous: Node?, backBuilder: Instantiator<Back>, __safeDI_entered: __safeDI_Entered<Node.SafeDIMockConfiguration>) -> AnyNode {
		            let nodeBuilder = Instantiator<Node> { __safeDI_nodeBuilder(previous: $0, backBuilder: backBuilder, __safeDI_entered: __safeDI_entered.leavingOut.entering(0, Node.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(featureBuilder: safeDIOverrides.featureBuilder, nodeBuilder: __safeDI_entered.configuration, anyNodeBuilder: safeDIOverrides.anyNodeBuilder)) }
		            let backBuilderAlias: Instantiator<Back> = backBuilder // Declared as Node.backBuilderAlias
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyNode(safeDIBuilder(previous, nodeBuilder, backBuilderAlias, __safeDI_entered.configuration.stamp)) } else { AnyNode(Node(previous: previous, nodeBuilder: nodeBuilder, backBuilderAlias: backBuilderAlias, stamp: __safeDI_entered.configuration.stamp)) }
		        }
		        func __safeDI_nodeBuilder(previous: Node?, backBuilder: Instantiator<Back>, __safeDI_entered: __safeDI_Entered<Node.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> Node {
		            let nodeBuilder = Instantiator<Node> { __safeDI_nodeBuilder(previous: $0, backBuilder: backBuilder, __safeDI_entered: __safeDI_entered.leavingOut.entering(0, Node.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let backBuilderAlias: Instantiator<Back> = backBuilder // Declared as Node.backBuilderAlias
		            return if __safeDI_entered.isLeftOut { Node(previous: previous, nodeBuilder: nodeBuilder, backBuilderAlias: backBuilderAlias) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(previous, nodeBuilder, backBuilderAlias, __safeDI_entered.configuration.stamp) } else { Node(previous: previous, nodeBuilder: nodeBuilder, backBuilderAlias: backBuilderAlias, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        let featureBuilder = Instantiator<Feature> {
		            __safeDI_featureBuilder(safeDIOverrides: safeDIOverrides.featureBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(featureBuilder: safeDIOverrides.featureBuilder, nodeBuilder: safeDIOverrides.nodeBuilder, anyNodeBuilder: safeDIOverrides.anyNodeBuilder))
		        }
		        return Root(featureBuilder: featureBuilder, stamp: stamp)
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_handsOtherLoopsFieldsNil_whenHomeOtherThanRootHoldsSecondLoopOfBuildersInsideCycle() async throws {
		let fixture = [
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(mid: Mid) {
			        self.mid = mid
			    }
			    @Instantiated let mid: Mid
			}
			""",
			"""
			@Instantiable
			public final class Mid: Instantiable {
			    public init(t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>, otherT3Builder: Instantiator<T3>, t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t1Builder = t1Builder
			        self.t3Builder = t3Builder
			        self.otherT3Builder = otherT3Builder
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t3Builder: Instantiator<T3>
			    @Instantiated let otherT3Builder: Instantiator<T3>
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			}
			""",
			"""
			@Instantiable
			public final class T0: Instantiable {
			    public init(t3Builder: Instantiator<T3>) {
			        self.t3Builder = t3Builder
			    }
			    @Instantiated let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T1: Instantiable {
			    public init(t3Builder: Instantiator<T3>, stamp: Stamp = Stamp()) {
			        self.t3Builder = t3Builder
			    }
			    @Received let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T3: Instantiable {
			    public init(t0Builder: Instantiator<T0>, t1Builder: Instantiator<T1>, stamp: Stamp = Stamp()) {
			        self.t0Builder = t0Builder
			        self.t1Builder = t1Builder
			    }
			    @Instantiated let t0Builder: Instantiator<T0>
			    @Received let t1Builder: Instantiator<T1>
			}
			""",
			"""
			@Instantiable
			public final class T7: Instantiable {
			    public init(t8Builder: Instantiator<T8>, t9Builder: Instantiator<T9>) {
			        self.t8Builder = t8Builder
			        self.t9Builder = t9Builder
			    }
			    @Received let t8Builder: Instantiator<T8>
			    @Instantiated let t9Builder: Instantiator<T9>
			}
			""",
			"""
			@Instantiable
			public final class T8: Instantiable {
			    public init(t7Builder: Instantiator<T7>) {
			        self.t7Builder = t7Builder
			    }
			    @Received let t7Builder: Instantiator<T7>
			}
			""",
			"""
			@Instantiable
			public final class T9: Instantiable {
			    public init(t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			}
			""",
			"""
			public final class Stamp {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mid: Mid.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mid: mid
		            )
		        }

		        var mid: Mid.SafeDIMockConfiguration { __safeDI_storage.mid }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mid: Mid.SafeDIMockConfiguration
		            ) {
		                self.mid = mid
		            }

		            let mid: Mid.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_Mid_LoopOverrides {
		            let t1Builder: T1.SafeDIMockConfiguration?
		            let t3Builder: T3.SafeDIMockConfiguration?
		            let t7Builder: T7.SafeDIMockConfiguration?
		            let t8Builder: ((Instantiator<T7>) -> T8)?
		        }
		        func __safeDI_t1Builder(safeDIOverrides: T1.SafeDIMockConfiguration, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T1 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_Mid_loopConfiguration.t3Builder.map { __safeDI_entered.entering(0, $0, nearestOfType: true) } ?? __safeDI_entered.leavingOut.entering(0, T3.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(t3Builder, safeDIOverrides.stamp) } else { T1(t3Builder: t3Builder, stamp: safeDIOverrides.stamp) }
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T3 {
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder(safeDIOverrides: __safeDI_Mid_loopConfiguration.t1Builder ?? .init(), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration)
		            }
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? T0.SafeDIMockConfiguration() : __safeDI_entered.configuration.t0Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T3(t0Builder: t0Builder, t1Builder: t1Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder, __safeDI_entered.configuration.stamp) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_t0Builder(__safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T0 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, T3.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T0(t3Builder: t3Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder) } else { T0(t3Builder: t3Builder) }
		        }
		        func __safeDI_otherT3Builder(t1Builder: Instantiator<T1>, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T3 {
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder_(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t0Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder, __safeDI_entered.configuration.stamp) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_t0Builder_(t1Builder: Instantiator<T1>, __safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T0 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder_(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.leavingOut.entering(0, T3.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T0(t3Builder: t3Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder) } else { T0(t3Builder: t3Builder) }
		        }
		        func __safeDI_t3Builder_(t1Builder: Instantiator<T1>, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T3 {
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder_(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? T0.SafeDIMockConfiguration() : __safeDI_entered.configuration.t0Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T3(t0Builder: t0Builder, t1Builder: t1Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder, __safeDI_entered.configuration.stamp) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_t7Builder(__safeDI_entered: __safeDI_Entered<T7.SafeDIMockConfiguration>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T7 {
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(__safeDI_Mid_loopConfiguration.t8Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            let t9Builder = Instantiator<T9> { __safeDI_t9Builder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.t9Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t8Builder, t9Builder) } else { T7(t8Builder: t8Builder, t9Builder: t9Builder) }
		        }
		        func __safeDI_t9Builder(__safeDI_entered: __safeDI_Entered<T9.SafeDIMockConfiguration>) -> T9 {
		            let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_entered.entering(2, T7.SafeDIMockConfiguration()), __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: nil, t3Builder: nil, t7Builder: nil, t8Builder: __safeDI_entered.configuration.t8Builder)) }
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.t8Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: nil, t3Builder: nil, t7Builder: nil, t8Builder: __safeDI_entered.configuration.t8Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t7Builder, t8Builder) } else { T9(t7Builder: t7Builder, t8Builder: t8Builder) }
		        }
		        func __safeDI_t8Builder(__safeDI_entered: __safeDI_Entered<((Instantiator<T7>) -> T8)?>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T8 {
		            let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_Mid_loopConfiguration.t7Builder.map { __safeDI_entered.entering(2, $0) } ?? __safeDI_entered.entering(2, T7.SafeDIMockConfiguration()), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration { safeDIBuilder(t7Builder) } else { T8(t7Builder: t7Builder) }
		        }
		        func __safeDI_mid(safeDIOverrides: Mid.SafeDIMockConfiguration) -> Mid {
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder(safeDIOverrides: safeDIOverrides.t1Builder, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: safeDIOverrides.t1Builder, t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder))
		            }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t3Builder, nearestOfType: true), __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: safeDIOverrides.t1Builder, t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder)) }
		            let otherT3Builder = Instantiator<T3> { __safeDI_otherT3Builder(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.otherT3Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: safeDIOverrides.t1Builder, t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder)) }
		            let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t7Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: safeDIOverrides.t1Builder, t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder)) }
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.t8Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: safeDIOverrides.t1Builder, t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(t1Builder, t3Builder, otherT3Builder, t7Builder, t8Builder) } else { Mid(t1Builder: t1Builder, t3Builder: t3Builder, otherT3Builder: otherT3Builder, t7Builder: t7Builder, t8Builder: t8Builder) }
		        }
		        let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		        return Root(mid: mid)
		    }
		}
		#endif
		""")
	}

	@Test
	mutating func mock_keepsOtherLoopsFieldNonOptional_whenEveryLevelOfHomesOtherLoopBuildsMemberUnderItsLabel() async throws {
		let fixture = [
			"""
			@Instantiable(isRoot: true, generateMock: true)
			public final class Root: Instantiable {
			    public init(mid: Mid) {
			        self.mid = mid
			    }
			    @Instantiated let mid: Mid
			}
			""",
			"""
			@Instantiable
			public final class Mid: Instantiable {
			    public init(t1Builder: Instantiator<T1>, t3Builder: Instantiator<T3>, otherT3Builder: Instantiator<T3>, t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t1Builder = t1Builder
			        self.t3Builder = t3Builder
			        self.otherT3Builder = otherT3Builder
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t1Builder: Instantiator<T1>
			    @Instantiated let t3Builder: Instantiator<T3>
			    @Instantiated let otherT3Builder: Instantiator<T3>
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			}
			""",
			"""
			@Instantiable
			public final class T0: Instantiable {
			    public init(t3Builder: Instantiator<T3>) {
			        self.t3Builder = t3Builder
			    }
			    @Instantiated let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T1: Instantiable {
			    public init(t3Builder: Instantiator<T3>, stamp: Stamp = Stamp()) {
			        self.t3Builder = t3Builder
			    }
			    @Received let t3Builder: Instantiator<T3>
			}
			""",
			"""
			@Instantiable
			public final class T3: Instantiable {
			    public init(t0Builder: Instantiator<T0>, t1Builder: Instantiator<T1>, stamp: Stamp = Stamp()) {
			        self.t0Builder = t0Builder
			        self.t1Builder = t1Builder
			    }
			    @Instantiated let t0Builder: Instantiator<T0>
			    @Received let t1Builder: Instantiator<T1>
			}
			""",
			"""
			@Instantiable
			public final class T7: Instantiable {
			    public init(t8Builder: Instantiator<T8>, t9Builder: Instantiator<T9>) {
			        self.t8Builder = t8Builder
			        self.t9Builder = t9Builder
			    }
			    @Received let t8Builder: Instantiator<T8>
			    @Instantiated let t9Builder: Instantiator<T9>
			}
			""",
			"""
			@Instantiable
			public final class T8: Instantiable {
			    public init(t7Builder: Instantiator<T7>, stamp: Stamp = Stamp()) {
			        self.t7Builder = t7Builder
			    }
			    @Received let t7Builder: Instantiator<T7>
			}
			""",
			"""
			@Instantiable
			public final class T9: Instantiable {
			    public init(t7Builder: Instantiator<T7>, t8Builder: Instantiator<T8>) {
			        self.t7Builder = t7Builder
			        self.t8Builder = t8Builder
			    }
			    @Instantiated let t7Builder: Instantiator<T7>
			    @Instantiated let t8Builder: Instantiator<T8>
			}
			""",
			"""
			public final class Stamp {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mid: Mid.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mid: mid
		            )
		        }

		        var mid: Mid.SafeDIMockConfiguration { __safeDI_storage.mid }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mid: Mid.SafeDIMockConfiguration
		            ) {
		                self.mid = mid
		            }

		            let mid: Mid.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_Mid_LoopOverrides {
		            let t1Builder: T1.SafeDIMockConfiguration?
		            let t3Builder: T3.SafeDIMockConfiguration?
		            let t7Builder: T7.SafeDIMockConfiguration?
		            let t8Builder: T8.SafeDIMockConfiguration
		        }
		        func __safeDI_t1Builder(safeDIOverrides: T1.SafeDIMockConfiguration, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T1 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_Mid_loopConfiguration.t3Builder.map { __safeDI_entered.entering(0, $0, nearestOfType: true) } ?? __safeDI_entered.leavingOut.entering(0, T3.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(t3Builder, safeDIOverrides.stamp) } else { T1(t3Builder: t3Builder, stamp: safeDIOverrides.stamp) }
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T3 {
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder(safeDIOverrides: __safeDI_Mid_loopConfiguration.t1Builder ?? .init(), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration)
		            }
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? T0.SafeDIMockConfiguration() : __safeDI_entered.configuration.t0Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T3(t0Builder: t0Builder, t1Builder: t1Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder, __safeDI_entered.configuration.stamp) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_t0Builder(__safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T0 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, T3.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T0(t3Builder: t3Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder) } else { T0(t3Builder: t3Builder) }
		        }
		        func __safeDI_otherT3Builder(t1Builder: Instantiator<T1>, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T3 {
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder_(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t0Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder, __safeDI_entered.configuration.stamp) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_t0Builder_(t1Builder: Instantiator<T1>, __safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T0 {
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder_(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.leavingOut.entering(0, T3.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T0(t3Builder: t3Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder) } else { T0(t3Builder: t3Builder) }
		        }
		        func __safeDI_t3Builder_(t1Builder: Instantiator<T1>, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T3 {
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder_(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.isLeftOut ? T0.SafeDIMockConfiguration() : __safeDI_entered.configuration.t0Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T3(t0Builder: t0Builder, t1Builder: t1Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder, __safeDI_entered.configuration.stamp) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_t7Builder(__safeDI_entered: __safeDI_Entered<T7.SafeDIMockConfiguration>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T7 {
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_Entered(configuration: (), top: __safeDI_entered.top).passing(__safeDI_Mid_loopConfiguration.t8Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            let t9Builder = Instantiator<T9> { __safeDI_t9Builder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.isLeftOut ? T9.SafeDIMockConfiguration() : __safeDI_entered.configuration.t9Builder)) }
		            return if __safeDI_entered.isLeftOut { T7(t8Builder: t8Builder, t9Builder: t9Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t8Builder, t9Builder) } else { T7(t8Builder: t8Builder, t9Builder: t9Builder) }
		        }
		        func __safeDI_t9Builder(__safeDI_entered: __safeDI_Entered<T9.SafeDIMockConfiguration>) -> T9 {
		            let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_entered.leavingOut.entering(2, T7.SafeDIMockConfiguration()), __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: nil, t3Builder: nil, t7Builder: nil, t8Builder: __safeDI_entered.configuration.t8Builder)) }
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? T8.SafeDIMockConfiguration() : __safeDI_entered.configuration.t8Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: nil, t3Builder: nil, t7Builder: nil, t8Builder: __safeDI_entered.configuration.t8Builder)) }
		            return if __safeDI_entered.isLeftOut { T9(t7Builder: t7Builder, t8Builder: t8Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t7Builder, t8Builder) } else { T9(t7Builder: t7Builder, t8Builder: t8Builder) }
		        }
		        func __safeDI_t8Builder(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides) -> T8 {
		            let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_Mid_loopConfiguration.t7Builder.map { __safeDI_Entered(configuration: (), top: __safeDI_entered.top).entering(2, $0) } ?? __safeDI_Entered(configuration: (), top: __safeDI_entered.top).leavingOut.entering(2, T7.SafeDIMockConfiguration()), __safeDI_Mid_loopConfiguration: __safeDI_Mid_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T8(t7Builder: t7Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t7Builder, __safeDI_entered.configuration.stamp) } else { T8(t7Builder: t7Builder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_mid(safeDIOverrides: Mid.SafeDIMockConfiguration) -> Mid {
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder(safeDIOverrides: safeDIOverrides.t1Builder, __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: safeDIOverrides.t1Builder, t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder))
		            }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t3Builder, nearestOfType: true), __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: safeDIOverrides.t1Builder, t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder)) }
		            let otherT3Builder = Instantiator<T3> { __safeDI_otherT3Builder(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.otherT3Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: safeDIOverrides.t1Builder, t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder)) }
		            let t7Builder = Instantiator<T7> { __safeDI_t7Builder(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t7Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: safeDIOverrides.t1Builder, t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder)) }
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.t8Builder), __safeDI_Mid_loopConfiguration: __safeDI_Mid_LoopOverrides(t1Builder: safeDIOverrides.t1Builder, t3Builder: safeDIOverrides.t3Builder, t7Builder: safeDIOverrides.t7Builder, t8Builder: safeDIOverrides.t8Builder)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(t1Builder, t3Builder, otherT3Builder, t7Builder, t8Builder) } else { Mid(t1Builder: t1Builder, t3Builder: t3Builder, otherT3Builder: otherT3Builder, t7Builder: t7Builder, t8Builder: t8Builder) }
		        }
		        let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		        return Root(mid: mid)
		    }
		}
		#endif
		""")
	}

	/// A loop of builders that makes only `Parent` again, through `Grandchild`'s receive of `parentBuilder` only if
	/// available, where `Parent` builds `service`, a property nothing fulfills, which `mock()` takes as a flat parameter.
	/// `mock()` binds the override before its nodes, and `Parent`'s function, which makes itself again, reads it by capture
	/// on every lap, as the walk's function reads `mock()`'s own: the records lay the root out, and its values equal the
	/// walk's.
	@Test
	mutating func mock_laysOutLoop_whenMemberMakingItselfAgainBuildsDependencyNothingFulfills() async throws {
		let fixture = [
			"Root.swift": """
			public protocol Service: AnyObject {}

			public final class ServiceStub: Service {
			    public init() {}
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(parentBuilder: Instantiator<Parent>) {
			        self.parentBuilder = parentBuilder
			    }
			    @Instantiated public let parentBuilder: Instantiator<Parent>
			}
			""",
			"Parent.swift": """
			@Instantiable
			public final class Parent: Instantiable {
			    public init(childBuilder: Instantiator<Child>, service: Service?) {
			        self.childBuilder = childBuilder
			        self.service = service
			    }
			    @Instantiated public let childBuilder: Instantiator<Child>
			    @Instantiated(onlyIfAvailable: true) public let service: Service?
			}
			""",
			"Child.swift": """
			@Instantiable
			public final class Child: Instantiable {
			    public init(grandchild: Grandchild) {
			        self.grandchild = grandchild
			    }
			    @Instantiated public let grandchild: Grandchild
			}
			""",
			"Grandchild.swift": """
			@Instantiable
			public final class Grandchild: Instantiable {
			    public init(parentBuilder: Instantiator<Parent>?) {
			        self.parentBuilder = parentBuilder
			    }
			    @Received(onlyIfAvailable: true) public let parentBuilder: Instantiator<Parent>?
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            parentBuilder: Parent.SafeDIMockConfiguration = .init(),
		            service: Service? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                parentBuilder: parentBuilder
		            )
		            self.service = service
		        }

		        var parentBuilder: Parent.SafeDIMockConfiguration { __safeDI_storage.parentBuilder }
		        let service: Service?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                parentBuilder: Parent.SafeDIMockConfiguration
		            ) {
		                self.parentBuilder = parentBuilder
		            }

		            let parentBuilder: Parent.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let service: Service? = safeDIOverrides.service
		        func __safeDI_parentBuilder(safeDIOverrides: Parent.SafeDIMockConfiguration) -> Parent {
		            let parentBuilder = Instantiator<Parent> {
		                __safeDI_parentBuilder(safeDIOverrides: safeDIOverrides)
		            }
		            let childBuilder = Instantiator<Child> {
		                __safeDI_childBuilder(parentBuilder: parentBuilder, safeDIOverrides: safeDIOverrides.childBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(childBuilder, service) } else { Parent(childBuilder: childBuilder, service: service) }
		        }
		        func __safeDI_childBuilder(parentBuilder: Instantiator<Parent>?, safeDIOverrides: Child.SafeDIMockConfiguration) -> Child {
		            let grandchild = if let safeDIBuilder = safeDIOverrides.grandchild { safeDIBuilder(parentBuilder) } else { Grandchild(parentBuilder: parentBuilder) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(grandchild) } else { Child(grandchild: grandchild) }
		        }
		        let parentBuilder = Instantiator<Parent> {
		            __safeDI_parentBuilder(safeDIOverrides: safeDIOverrides.parentBuilder)
		        }
		        return Root(parentBuilder: parentBuilder)
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().parentBuilder.instantiate().childBuilder.instantiate().grandchild.parentBuilder?.instantiate()"),
				DifferentialValueProbe("Root.mock(safeDIOverrides: .init(service: ServiceStub())).parentBuilder.instantiate().childBuilder.instantiate().grandchild.parentBuilder?.instantiate().childBuilder.instantiate().grandchild.parentBuilder?.instantiate()"),
				DifferentialValueProbe(name: "service read on every lap", expression: "{ let service = ServiceStub(); let parent = Root.mock(safeDIOverrides: .init(service: service)).parentBuilder.instantiate(); return parent.service === service && parent.childBuilder.instantiate().grandchild.parentBuilder?.instantiate().service === service }()", knownRightExpression: "true"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// The loop of builders above, whose `Grandchild` also receives `config`, which `Root` instantiates above the loop
	/// and no member of the loop is, by another label. The records do not hand such a property through the loop's
	/// rebindings and levels as 2.4.5 does yet where a member builds a property nothing fulfills, so the mock root is refused.
	@Test
	mutating func mock_refusesLoop_whenMemberBuildingDependencyNothingFulfillsReceivesPropertyFromAboveItsLoop() async throws {
		let fixture = [
			"Root.swift": """
			public protocol Service {}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(config: Config, parentBuilder: Instantiator<Parent>) {
			        self.config = config
			        self.parentBuilder = parentBuilder
			    }
			    @Instantiated let config: Config
			    @Instantiated let parentBuilder: Instantiator<Parent>
			}
			""",
			"Config.swift": """
			@Instantiable
			public final class Config: Instantiable {
			    public init() {}
			}
			""",
			"Parent.swift": """
			@Instantiable
			public final class Parent: Instantiable {
			    public init(childBuilder: Instantiator<Child>, service: Service?) {
			        self.childBuilder = childBuilder
			        self.service = service
			    }
			    @Instantiated let childBuilder: Instantiator<Child>
			    @Instantiated(onlyIfAvailable: true) let service: Service?
			}
			""",
			"Child.swift": """
			@Instantiable
			public final class Child: Instantiable {
			    public init(grandchild: Grandchild) {
			        self.grandchild = grandchild
			    }
			    @Instantiated let grandchild: Grandchild
			}
			""",
			"Grandchild.swift": """
			@Instantiable
			public final class Grandchild: Instantiable {
			    public init(parentBuilder: Instantiator<Parent>?, renamedConfig: Config) {
			        self.parentBuilder = parentBuilder
			        self.renamedConfig = renamedConfig
			    }
			    @Received(onlyIfAvailable: true) let parentBuilder: Instantiator<Parent>?
			    @Received(fulfilledByDependencyNamed: "config", ofType: Config.self) let renamedConfig: Config
			}
			""",
		]
		var messages = [String]()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
			}
		} catch {
			messages = "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock built after records refused (builderLoop). Please file an issue with this graph."])
	}

	/// The mock root `Root` receives its own builder, promoted to `mock()`, so it is a member of a loop of builders that
	/// makes only itself again, and its child `Child` builds `service`, a property nothing fulfills, which `mock()` takes
	/// as a flat parameter. `Root`'s function reads `mock()`'s binding of it by capture on every lap, as the walk's does:
	/// the records lay the root out, and its values equal the walk's.
	@Test
	mutating func mock_laysOutLoop_whenMockRootReceivingItsOwnBuilderBuildsDependencyNothingFulfillsBeneathIt() async throws {
		let fixture = [
			"Root.swift": """
			public protocol Service: AnyObject {}

			public final class ServiceStub: Service {
			    public init() {}
			}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(rootBuilder: Instantiator<Root>, child: Child) {
			        self.rootBuilder = rootBuilder
			        self.child = child
			    }
			    @Received public let rootBuilder: Instantiator<Root>
			    @Instantiated public let child: Child
			}
			""",
			"Child.swift": """
			@Instantiable
			public final class Child: Instantiable {
			    public init(service: Service?) {
			        self.service = service
			    }
			    @Instantiated(onlyIfAvailable: true) public let service: Service?
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            child: ((Service?) -> Child)? = nil,
		            rootBuilder: Root.SafeDIMockConfiguration = .init(),
		            service: Service? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                child: child,
		                rootBuilder: rootBuilder
		            )
		            self.service = service
		        }

		        var child: ((Service?) -> Child)? { __safeDI_storage.child }
		        var rootBuilder: Root.SafeDIMockConfiguration { __safeDI_storage.rootBuilder }
		        let service: Service?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                child: ((Service?) -> Child)?,
		                rootBuilder: Root.SafeDIMockConfiguration
		            ) {
		                self.child = child
		                self.rootBuilder = rootBuilder
		            }

		            let child: ((Service?) -> Child)?
		            let rootBuilder: Root.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let service: Service? = safeDIOverrides.service
		        func __safeDI_child(safeDIOverrides: ((Service?) -> Child)?) -> Child {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(service) } else { Child(service: service) }
		        }
		        let child: Child = __safeDI_child(safeDIOverrides: safeDIOverrides.child)
		        func __safeDI_rootBuilder(safeDIOverrides: Root.SafeDIMockConfiguration) -> Root {
		            let rootBuilder = Instantiator<Root> {
		                __safeDI_rootBuilder(safeDIOverrides: safeDIOverrides)
		            }
		            let child: Child = __safeDI_child(safeDIOverrides: safeDIOverrides.child)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(rootBuilder, child) } else { Root(rootBuilder: rootBuilder, child: child) }
		        }
		        let rootBuilder = Instantiator<Root> {
		            __safeDI_rootBuilder(safeDIOverrides: safeDIOverrides.rootBuilder)
		        }
		        return Root(rootBuilder: rootBuilder, child: child)
		    }
		}
		#endif

		#if DEBUG
		extension Root {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            child: ((Service?) -> Child)? = nil,
		            _ safeDIBuilder: ((Instantiator<Root>, Child) -> Root)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                child: child,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var child: ((Service?) -> Child)? { __safeDI_storage.child }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Root>, Child) -> Root)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                child: ((Service?) -> Child)?,
		                safeDIBuilder: ((Instantiator<Root>, Child) -> Root)?
		            ) {
		                self.child = child
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let child: ((Service?) -> Child)?
		            let safeDIBuilder: ((Instantiator<Root>, Child) -> Root)?
		        }
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().rootBuilder.instantiate().rootBuilder.instantiate()"),
				DifferentialValueProbe("Root.mock(safeDIOverrides: .init(service: ServiceStub())).rootBuilder.instantiate()"),
				DifferentialValueProbe(name: "service read on every lap", expression: "{ let service = ServiceStub(); let root = Root.mock(safeDIOverrides: .init(service: service)); return root.child.service === service && root.rootBuilder.instantiate().rootBuilder.instantiate().child.service === service }()", knownRightExpression: "true"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// `B` is a member of a loop of builders that `Root` and `B`'s own loop both build, so it takes its `@Sendable` autoclosure
	/// field as a parameter of its function, and the rebinding of `B` in `C`'s function hands it that field from the level's
	/// overrides as every other call does.
	@Test
	mutating func mock_handsMemberMadeAgainItsSendableAutoclosureFields_whenLoopMemberWithTwoParentsTakesSendableAutoclosure() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(b: B, cBuilder: Instantiator<C>, bBuilder: Instantiator<B>) {
			        self.b = b
			        self.cBuilder = cBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let b: B
			    @Instantiated let cBuilder: Instantiator<C>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(c: C, cBuilder: Instantiator<C>, name: @autoclosure @escaping @Sendable () -> String = "name") {
			        self.c = c
			        self.cBuilder = cBuilder
			        self.name = name()
			    }
			    @Instantiated let c: C
			    @Received let cBuilder: Instantiator<C>
			    let name: String
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }
			    @Received let bBuilder: Instantiator<B>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cBuilder: ((Instantiator<B>) -> C)? = nil,
		            bBuilder: B.SafeDIMockConfiguration = .init(),
		            b: B.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cBuilder: cBuilder,
		                bBuilder: bBuilder,
		                b: b
		            )
		        }

		        var cBuilder: ((Instantiator<B>) -> C)? { __safeDI_storage.cBuilder }
		        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }
		        var b: B.SafeDIMockConfiguration { __safeDI_storage.b }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cBuilder: ((Instantiator<B>) -> C)?,
		                bBuilder: B.SafeDIMockConfiguration,
		                b: B.SafeDIMockConfiguration
		            ) {
		                self.cBuilder = cBuilder
		                self.bBuilder = bBuilder
		                self.b = b
		            }

		            let cBuilder: ((Instantiator<B>) -> C)?
		            let bBuilder: B.SafeDIMockConfiguration
		            let b: B.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_cBuilder(__safeDI_Root_loopConfiguration: SafeDIOverrides) -> C {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.bBuilder, __safeDI_bBuilder__name: __safeDI_Root_loopConfiguration.bBuilder.name, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides.cBuilder { safeDIBuilder(bBuilder) } else { C(bBuilder: bBuilder) }
		        }
		        func __safeDI_bBuilder(safeDIOverrides: B.SafeDIMockConfiguration, __safeDI_bBuilder__name: @escaping @Sendable () -> String, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> B {
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.bBuilder, __safeDI_bBuilder__name: __safeDI_Root_loopConfiguration.bBuilder.name, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let c = if let safeDIBuilder = safeDIOverrides.c { safeDIBuilder(bBuilder) } else { C(bBuilder: bBuilder) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(c, cBuilder, __safeDI_bBuilder__name()) } else { B(c: c, cBuilder: cBuilder, name: __safeDI_bBuilder__name()) }
		        }
		        let cBuilder = Instantiator<C> {
		            __safeDI_cBuilder(__safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        let bBuilder = Instantiator<B> {
		            __safeDI_bBuilder(safeDIOverrides: safeDIOverrides.bBuilder, __safeDI_bBuilder__name: safeDIOverrides.bBuilder.name, __safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        func __safeDI_b(safeDIOverrides: B.SafeDIMockConfiguration, __safeDI_b__name: @escaping @Sendable () -> String) -> B {
		            let c = if let safeDIBuilder = safeDIOverrides.c { safeDIBuilder(bBuilder) } else { C(bBuilder: bBuilder) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(c, cBuilder, __safeDI_b__name()) } else { B(c: c, cBuilder: cBuilder, name: __safeDI_b__name()) }
		        }
		        let b: B = __safeDI_b(safeDIOverrides: safeDIOverrides.b, __safeDI_b__name: safeDIOverrides.b.name)
		        return Root(b: b, cBuilder: cBuilder, bBuilder: bBuilder)
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "probe 1", expression: "Root.mock().bBuilder.instantiate().name"),
				DifferentialValueProbe(name: "probe 2", expression: "Root.mock(safeDIOverrides: .init(bBuilder: .init(name: \"built\"))).bBuilder.instantiate().c.bBuilder.instantiate().name"),
				DifferentialValueProbe(name: "probe 3", expression: "Root.mock(safeDIOverrides: .init(bBuilder: .init(name: \"built\"))).cBuilder.instantiate().bBuilder.instantiate().name"),
				DifferentialValueProbe(name: "probe 4", expression: "Root.mock(safeDIOverrides: .init(b: .init(name: \"placed\"))).b.name"),
				DifferentialValueProbe(name: "probe 5", expression: "Root.mock(safeDIOverrides: .init(bBuilder: .init(name: \"built\"))).b.cBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().name"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// `B` has one parent and takes a `@Sendable` autoclosure, so its function reads the locals of `mock()`'s body and takes
	/// no overrides, and `D`'s rebinding of `B` hands it none.
	@Test
	mutating func mock_handsMemberMadeAgainNoOverrides_whenLoopMemberReadsAutoclosureExtractionLocals() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(dBuilder: Instantiator<D>, c: C, name: @autoclosure @escaping @Sendable () -> String = "name") {
			        self.dBuilder = dBuilder
			        self.c = c
			        self.name = name()
			    }
			    @Received let dBuilder: Instantiator<D>
			    @Instantiated let c: C
			    let name: String
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable {
			    public init() {}
			}
			""",
			"D.swift": """
			@Instantiable
			public final class D: Instantiable {
			    public init(bBuilder: Instantiator<B>) {
			        self.bBuilder = bBuilder
			    }
			    @Received let bBuilder: Instantiator<B>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            bBuilder: B.SafeDIMockConfiguration = .init(),
		            dBuilder: ((Instantiator<B>) -> D)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                bBuilder: bBuilder,
		                dBuilder: dBuilder
		            )
		        }

		        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }
		        var dBuilder: ((Instantiator<B>) -> D)? { __safeDI_storage.dBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                bBuilder: B.SafeDIMockConfiguration,
		                dBuilder: ((Instantiator<B>) -> D)?
		            ) {
		                self.bBuilder = bBuilder
		                self.dBuilder = dBuilder
		            }

		            let bBuilder: B.SafeDIMockConfiguration
		            let dBuilder: ((Instantiator<B>) -> D)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_bBuilder__bBuilder_c_safeDIBuilder = safeDIOverrides.bBuilder.c
		        let __safeDI_bBuilder__bBuilder_name = safeDIOverrides.bBuilder.name
		        let __safeDI_bBuilder__safeDIBuilder = safeDIOverrides.bBuilder.safeDIBuilder
		        func __safeDI_bBuilder(__safeDI_Root_loopConfiguration: SafeDIOverrides) -> B {
		            let dBuilder = Instantiator<D> {
		                __safeDI_dBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let c = if let safeDIBuilder = __safeDI_bBuilder__bBuilder_c_safeDIBuilder { safeDIBuilder() } else { C() }
		            return if let safeDIBuilder = __safeDI_bBuilder__safeDIBuilder { safeDIBuilder(dBuilder, c, __safeDI_bBuilder__bBuilder_name()) } else { B(dBuilder: dBuilder, c: c, name: __safeDI_bBuilder__bBuilder_name()) }
		        }
		        func __safeDI_dBuilder(__safeDI_Root_loopConfiguration: SafeDIOverrides) -> D {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides.dBuilder { safeDIBuilder(bBuilder) } else { D(bBuilder: bBuilder) }
		        }
		        let bBuilder = Instantiator<B> {
		            __safeDI_bBuilder(__safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        return Root(bBuilder: bBuilder)
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "probe 1", expression: "Root.mock().bBuilder.instantiate().name"),
				DifferentialValueProbe(name: "probe 2", expression: "Root.mock(safeDIOverrides: .init(bBuilder: .init(name: \"built\"))).bBuilder.instantiate().dBuilder.instantiate().bBuilder.instantiate().name"),
				DifferentialValueProbe(name: "probe 3", expression: "{ var count = 0; _ = Root.mock(safeDIOverrides: .init(bBuilder: .init(c: { count += 1; return C() }))).bBuilder.instantiate().dBuilder.instantiate().bBuilder.instantiate(); return count }()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A public mock whose loop's home level takes an optional configuration, which a level that leaves the loop out hands
	/// as `nil`: a member only the root builds that `A` makes again reads the root's overrides then, and `C`'s copy nested in
	/// `A` closes on `A`'s binding, never on the builder `mock()` takes.
	@Test
	mutating func mock_readsRootOverridesOfMemberMadeAgain_whenOptionalLoopConfigurationIsLeftOut() async throws {
		let fixture = [
			"Counter.swift": """
			public enum Counter {
			    nonisolated(unsafe) static var count = 0
			    public static func next() -> Int {
			        count += 1
			        return count
			    }
			}
			""",
			"Root.swift": """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(a: A) {
			        self.a = a
			    }
			    @Instantiated let a: A
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(bBuilder: Instantiator<B>, aBuilder: Instantiator<A>, cBuilder: Instantiator<C>, tag: Int = Counter.next()) {
			        self.tag = tag
			        self.bBuilder = bBuilder
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }
			    @Received let bBuilder: Instantiator<B>
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let cBuilder: Instantiator<C>
			    let tag: Int
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(c: C, tag: Int = Counter.next()) {
			        self.tag = tag
			        self.c = c
			    }
			    @Instantiated let c: C
			    let tag: Int
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable {
			    public init(aBuilder: Instantiator<A>, cBuilder: Instantiator<C>, tag: Int = Counter.next()) {
			        self.tag = tag
			        self.aBuilder = aBuilder
			        self.cBuilder = cBuilder
			    }
			    @Received let aBuilder: Instantiator<A>
			    @Received let cBuilder: Instantiator<C>
			    let tag: Int
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            bBuilder: __safeDI_B_MockConfiguration = .init(),
		            aBuilder: __safeDI_A_MockConfiguration = .init(),
		            cBuilder: __safeDI_C_MockConfiguration = .init(),
		            a: __safeDI_A_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                bBuilder: bBuilder,
		                aBuilder: aBuilder,
		                cBuilder: cBuilder,
		                a: a
		            )
		        }

		        public var bBuilder: __safeDI_B_MockConfiguration { __safeDI_storage.bBuilder }
		        public var aBuilder: __safeDI_A_MockConfiguration { __safeDI_storage.aBuilder }
		        public var cBuilder: __safeDI_C_MockConfiguration { __safeDI_storage.cBuilder }
		        public var a: __safeDI_A_MockConfiguration { __safeDI_storage.a }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                bBuilder: __safeDI_B_MockConfiguration,
		                aBuilder: __safeDI_A_MockConfiguration,
		                cBuilder: __safeDI_C_MockConfiguration,
		                a: __safeDI_A_MockConfiguration
		            ) {
		                self.bBuilder = bBuilder
		                self.aBuilder = aBuilder
		                self.cBuilder = cBuilder
		                self.a = a
		            }

		            let bBuilder: __safeDI_B_MockConfiguration
		            let aBuilder: __safeDI_A_MockConfiguration
		            let cBuilder: __safeDI_C_MockConfiguration
		            let a: __safeDI_A_MockConfiguration
		        }
		    }

		    public static func mock(
		        aBuilder: Instantiator<A>? = nil,
		        bBuilder: Instantiator<B>? = nil,
		        cBuilder: Instantiator<C>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(aBuilder: aBuilder, bBuilder: bBuilder, cBuilder: cBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        aBuilder: Instantiator<A>? = nil,
		        bBuilder: Instantiator<B>? = nil,
		        cBuilder: Instantiator<C>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        final class __safeDI_Made<Configuration> {
		            init(_ make: @escaping () -> Configuration) {
		                self.make = make
		            }
		            lazy var configuration: Configuration = make()
		            let make: () -> Configuration
		        }
		        struct __safeDI_Configured<Configuration> {
		            let made: __safeDI_Made<Configuration>
		        }
		        final class __safeDI_Place {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: Any
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        struct __safeDI_Entered<Configuration> {
		            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		                self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		            }
		            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		                self.made = made
		                self.top = top
		                self.isLeftOut = isLeftOut
		            }
		            let made: __safeDI_Made<Configuration>
		            var configuration: Configuration { made.configuration }
		            let top: __safeDI_Place?
		            let isLeftOut: Bool
		            var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		                return found.made
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		                }
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		                .init(made: __safeDI_Made(handed), top: top, isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_bBuilder(safeDIOverrides: __safeDI_B_MockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides?) -> B {
		            let aBuilder = if let aBuilder { aBuilder } else { Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_Root_loopConfiguration.map { __safeDI_entered.entering(0, $0.aBuilder, nearestOfType: true) } ?? __safeDI_entered.leavingOut.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) } }
		            let cBuilder = if let cBuilder { cBuilder } else { Instantiator<C> { __safeDI_cBuilder_(__safeDI_entered: __safeDI_Root_loopConfiguration.map { __safeDI_entered.passing($0.cBuilder) } ?? __safeDI_entered.leavingOut.passing(__safeDI_C_MockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) } }
		            let c: C = __safeDI_c(aBuilder: aBuilder, cBuilder: cBuilder, safeDIOverrides: safeDIOverrides.c)
		            return B.__safeDI_init(c: c, tag: safeDIOverrides.tag, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides?) -> A {
		            let bBuilder = if let bBuilder { bBuilder } else { Instantiator<B> {
		                __safeDI_bBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration?.bBuilder ?? safeDIOverrides.bBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            } }
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_entered.isLeftOut ? nil : .init(bBuilder: safeDIOverrides.bBuilder, aBuilder: safeDIOverrides.aBuilder, cBuilder: safeDIOverrides.cBuilder)) }
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(aBuilder: aBuilder, __safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? __safeDI_C_MockConfiguration() : __safeDI_entered.configuration.cBuilder)) }
		            return A.__safeDI_init(bBuilder: bBuilder, aBuilder: aBuilder, cBuilder: cBuilder, tag: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.tag, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_cBuilder_(__safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides?) -> C {
		            let aBuilder = if let aBuilder { aBuilder } else { Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_Root_loopConfiguration.map { __safeDI_Entered(configuration: (), top: __safeDI_entered.top).entering(0, $0.aBuilder, nearestOfType: true) } ?? __safeDI_Entered(configuration: (), top: __safeDI_entered.top).leavingOut.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) } }
		            let cBuilder = if let cBuilder { cBuilder } else { Instantiator<C> { __safeDI_cBuilder_(__safeDI_entered: __safeDI_Root_loopConfiguration.map { __safeDI_Entered(configuration: (), top: __safeDI_entered.top).passing($0.cBuilder) } ?? __safeDI_Entered(configuration: (), top: __safeDI_entered.top).leavingOut.passing(__safeDI_C_MockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) } }
		            return C.__safeDI_init(aBuilder: aBuilder, cBuilder: cBuilder, tag: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.tag, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_c(aBuilder: Instantiator<A>, cBuilder: Instantiator<C>, safeDIOverrides: __safeDI_C_MockConfiguration) -> C {
		            return C.__safeDI_init(aBuilder: aBuilder, cBuilder: cBuilder, tag: safeDIOverrides.tag, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        func __safeDI_cBuilder(aBuilder: Instantiator<A>, __safeDI_entered: __safeDI_Entered<__safeDI_C_MockConfiguration>) -> C {
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(aBuilder: aBuilder, __safeDI_entered: __safeDI_entered) }
		            return C.__safeDI_init(aBuilder: aBuilder, cBuilder: cBuilder, tag: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.tag, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let bBuilder = if let bBuilder { bBuilder } else { Instantiator<B> {
		            __safeDI_bBuilder(safeDIOverrides: safeDIOverrides.bBuilder, __safeDI_Root_loopConfiguration: __safeDI_entered.isLeftOut ? nil : safeDIOverrides)
		        } }
		        func __safeDI_aBuilder_(__safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides?) -> A {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder_(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: __safeDI_entered.isLeftOut ? nil : .init(bBuilder: safeDIOverrides.bBuilder, aBuilder: safeDIOverrides.aBuilder, cBuilder: safeDIOverrides.cBuilder)) }
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(aBuilder: aBuilder, __safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? __safeDI_C_MockConfiguration() : __safeDI_entered.configuration.cBuilder)) }
		            return A.__safeDI_init(bBuilder: bBuilder, aBuilder: aBuilder, cBuilder: cBuilder, tag: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.tag, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_a(__safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>) -> A {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder_(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, __safeDI_A_MockConfiguration(), nearestOfType: true), __safeDI_Root_loopConfiguration: .init(bBuilder: safeDIOverrides.bBuilder, aBuilder: __safeDI_entered.configuration, cBuilder: safeDIOverrides.cBuilder)) }
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(aBuilder: aBuilder, __safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.cBuilder)) }
		            return A.__safeDI_init(bBuilder: bBuilder, aBuilder: aBuilder, cBuilder: cBuilder, tag: __safeDI_entered.configuration.tag, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let a: A = __safeDI_a(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.a))
		        return Root(a: a)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_DEF21268EA2F1B54 {}
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "probe 1", expression: "Root.mock().a.cBuilder.instantiate().cBuilder.instantiate().tag"),
				DifferentialValueProbe(name: "probe 2", expression: "Root.mock().a.aBuilder.instantiate().bBuilder.instantiate().c.tag"),
				DifferentialValueProbe(name: "probe 3", expression: "Root.mock().a.cBuilder.instantiate().aBuilder.instantiate().bBuilder.instantiate().tag"),
				DifferentialValueProbe(name: "probe 4", expression: "Root.mock(cBuilder: Instantiator<C> { C(aBuilder: Instantiator<A> { preconditionFailure() }, cBuilder: Instantiator<C> { preconditionFailure() }, tag: -1) }).a.cBuilder.instantiate().cBuilder.instantiate().tag"),
				DifferentialValueProbe(name: "probe 5", expression: "Root.mock(cBuilder: Instantiator<C> { C(aBuilder: Instantiator<A> { preconditionFailure() }, cBuilder: Instantiator<C> { preconditionFailure() }, tag: -1) }).a.aBuilder.instantiate().cBuilder.instantiate().aBuilder.instantiate().cBuilder.instantiate().tag"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// `C` makes only itself again, and its copy that `E` builds takes no level of the loop, so its rebinding of itself hands
	/// it the overrides its own function was handed.
	@Test
	mutating func mock_handsMemberMakingOnlyItselfAgainItsOverrides_whenItsVariantTakesNoLevel() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable {
			    public init(cBuilder: Instantiator<C>, dBuilder: Instantiator<D>) {
			        self.cBuilder = cBuilder
			        self.dBuilder = dBuilder
			    }
			    @Instantiated let cBuilder: Instantiator<C>
			    @Instantiated let dBuilder: Instantiator<D>
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable {
			    public init(dBuilder: Instantiator<D>, cBuilder: Instantiator<C>) {
			        self.dBuilder = dBuilder
			        self.cBuilder = cBuilder
			    }
			    @Received let dBuilder: Instantiator<D>
			    @Received let cBuilder: Instantiator<C>
			}
			""",
			"D.swift": """
			@Instantiable
			public final class D: Instantiable {
			    public init(e: E, cBuilder: Instantiator<C>) {
			        self.e = e
			        self.cBuilder = cBuilder
			    }
			    @Instantiated let e: E
			    @Received let cBuilder: Instantiator<C>
			}
			""",
			"E.swift": """
			@Instantiable
			public final class E: Instantiable {
			    public init(cBuilder: Instantiator<C>) {
			        self.cBuilder = cBuilder
			    }
			    @Instantiated let cBuilder: Instantiator<C>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            cBuilder: ((Instantiator<D>, Instantiator<C>) -> C)? = nil,
		            dBuilder: __safeDI_D_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cBuilder: cBuilder,
		                dBuilder: dBuilder
		            )
		        }

		        public var cBuilder: ((Instantiator<D>, Instantiator<C>) -> C)? { __safeDI_storage.cBuilder }
		        public var dBuilder: __safeDI_D_MockConfiguration { __safeDI_storage.dBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cBuilder: ((Instantiator<D>, Instantiator<C>) -> C)?,
		                dBuilder: __safeDI_D_MockConfiguration
		            ) {
		                self.cBuilder = cBuilder
		                self.dBuilder = dBuilder
		            }

		            let cBuilder: ((Instantiator<D>, Instantiator<C>) -> C)?
		            let dBuilder: __safeDI_D_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_cBuilder(safeDIOverrides: ((Instantiator<D>, Instantiator<C>) -> C)?, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> C {
		            let dBuilder = Instantiator<D> {
		                __safeDI_dBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.dBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.cBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(dBuilder, cBuilder) } else { C(dBuilder: dBuilder, cBuilder: cBuilder) }
		        }
		        func __safeDI_dBuilder(safeDIOverrides: __safeDI_D_MockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> D {
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.cBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let dBuilder = Instantiator<D> {
		                __safeDI_dBuilder(safeDIOverrides: __safeDI_Root_loopConfiguration.dBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let e: E = __safeDI_e(dBuilder: dBuilder, safeDIOverrides: safeDIOverrides.e)
		            return D.__safeDI_init(e: e, cBuilder: cBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        func __safeDI_e(dBuilder: Instantiator<D>, safeDIOverrides: __safeDI_E_MockConfiguration) -> E {
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder_(dBuilder: dBuilder, safeDIOverrides: safeDIOverrides.cBuilder)
		            }
		            return E.__safeDI_init(cBuilder: cBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        func __safeDI_cBuilder_(dBuilder: Instantiator<D>, safeDIOverrides: ((Instantiator<D>, Instantiator<C>) -> C)?) -> C {
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder_(dBuilder: dBuilder, safeDIOverrides: safeDIOverrides)
		            }
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(dBuilder, cBuilder) } else { C(dBuilder: dBuilder, cBuilder: cBuilder) }
		        }
		        let cBuilder = Instantiator<C> {
		            __safeDI_cBuilder(safeDIOverrides: safeDIOverrides.cBuilder, __safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        let dBuilder = Instantiator<D> {
		            __safeDI_dBuilder(safeDIOverrides: safeDIOverrides.dBuilder, __safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        return Root(cBuilder: cBuilder, dBuilder: dBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "probe 1", expression: "{ var count = 0; _ = Root.mock(safeDIOverrides: .init(cBuilder: { d, c in count += 1; return C(dBuilder: d, cBuilder: c) })).dBuilder.instantiate().e.cBuilder.instantiate().cBuilder.instantiate().dBuilder.instantiate(); return count }()"),
				DifferentialValueProbe(name: "probe 2", expression: "{ var count = 0; _ = Root.mock(safeDIOverrides: .init(cBuilder: { d, c in count += 1; return C(dBuilder: d, cBuilder: c) })).cBuilder.instantiate().cBuilder.instantiate().dBuilder.instantiate().e.cBuilder.instantiate(); return count }()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// `C` makes only itself again beneath `B`, whose level reaches `C`'s function through a carrier, so its rebinding of
	/// itself hands that carried level on.
	@Test
	mutating func mock_handsMemberMakingOnlyItselfAgainItsCarriedLevel_whenLevelReachesItThroughCarrier() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(cBuilder: Instantiator<C>) {
			        self.cBuilder = cBuilder
			    }
			    @Instantiated let cBuilder: Instantiator<C>
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable {
			    public init(bBuilder: Instantiator<B>, a: A, cBuilder: Instantiator<C>) {
			        self.bBuilder = bBuilder
			        self.a = a
			        self.cBuilder = cBuilder
			    }
			    @Instantiated let bBuilder: Instantiator<B>
			    @Instantiated let a: A
			    @Received let cBuilder: Instantiator<C>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
			        self.aBuilder = aBuilder
			        self.bBuilder = bBuilder
			    }
			    @Received let aBuilder: Instantiator<A>
			    @Received let bBuilder: Instantiator<B>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            aBuilder: ((Instantiator<A>, Instantiator<B>) -> A)? = nil,
		            bBuilder: B.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                aBuilder: aBuilder,
		                bBuilder: bBuilder
		            )
		        }

		        var aBuilder: ((Instantiator<A>, Instantiator<B>) -> A)? { __safeDI_storage.aBuilder }
		        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                aBuilder: ((Instantiator<A>, Instantiator<B>) -> A)?,
		                bBuilder: B.SafeDIMockConfiguration
		            ) {
		                self.aBuilder = aBuilder
		                self.bBuilder = bBuilder
		            }

		            let aBuilder: ((Instantiator<A>, Instantiator<B>) -> A)?
		            let bBuilder: B.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_aBuilder(__safeDI_Root_loopConfiguration: SafeDIOverrides) -> A {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.bBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = safeDIOverrides.aBuilder { safeDIBuilder(aBuilder, bBuilder) } else { A(aBuilder: aBuilder, bBuilder: bBuilder) }
		        }
		        func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(__safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(aBuilder: aBuilder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.cBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cBuilder) } else { B(cBuilder: cBuilder) }
		        }
		        func __safeDI_cBuilder(aBuilder: Instantiator<A>, __safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> C {
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(aBuilder: aBuilder, __safeDI_entered: __safeDI_entered, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, B.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let a = if let safeDIBuilder = __safeDI_entered.configuration.a { safeDIBuilder(aBuilder, bBuilder) } else { A(aBuilder: aBuilder, bBuilder: bBuilder) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder, a, cBuilder) } else { C(bBuilder: bBuilder, a: a, cBuilder: cBuilder) }
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(__safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        let bBuilder = Instantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.bBuilder), __safeDI_Root_loopConfiguration: safeDIOverrides) }
		        return Root(aBuilder: aBuilder, bBuilder: bBuilder)
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "probe 1", expression: "{ var count = 0; _ = Root.mock(safeDIOverrides: .init(aBuilder: { a, b in count += 1; return A(aBuilder: a, bBuilder: b) })).bBuilder.instantiate().cBuilder.instantiate().cBuilder.instantiate().a.bBuilder.instantiate().cBuilder.instantiate().a; return count }()"),
				DifferentialValueProbe(name: "probe 2", expression: "{ var count = 0; _ = Root.mock(safeDIOverrides: .init(bBuilder: .init(cBuilder: .init(a: nil) { b, a, c in count += 1; return C(bBuilder: b, a: a, cBuilder: c) }))).bBuilder.instantiate().cBuilder.instantiate().cBuilder.instantiate().bBuilder.instantiate().cBuilder.instantiate(); return count }()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A level of the loop reads a field only `mock()`'s own overrides hold, inside a function whose own `safeDIOverrides`
	/// parameter shadows them, so `mock()` binds its overrides to a reserved local that the level reads.
	@Test
	mutating func mock_readsMockOverridesThroughLocal_whenLevelOfAnotherTypeShadowsThemWithItsOwn() async throws {
		let fixture = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(cBuilder: Instantiator<C>, eBuilder: Instantiator<E>, bBuilder: Instantiator<B>) {
			        self.cBuilder = cBuilder
			        self.eBuilder = eBuilder
			        self.bBuilder = bBuilder
			    }
			    @Instantiated let cBuilder: Instantiator<C>
			    @Instantiated let eBuilder: Instantiator<E>
			    @Instantiated let bBuilder: Instantiator<B>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(dBuilder: Instantiator<D>) {
			        self.dBuilder = dBuilder
			    }
			    @Instantiated let dBuilder: Instantiator<D>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(cBuilder: Instantiator<C>, dBuilder: Instantiator<D>) {
			        self.cBuilder = cBuilder
			        self.dBuilder = dBuilder
			    }
			    @Instantiated let cBuilder: Instantiator<C>
			    @Instantiated let dBuilder: Instantiator<D>
			}
			""",
			"C.swift": """
			@Instantiable
			public final class C: Instantiable {
			    public init(aBuilder: Instantiator<A>, eBuilder: Instantiator<E>) {
			        self.aBuilder = aBuilder
			        self.eBuilder = eBuilder
			    }
			    @Instantiated let aBuilder: Instantiator<A>
			    @Received let eBuilder: Instantiator<E>
			}
			""",
			"D.swift": """
			@Instantiable
			public final class D: Instantiable {
			    public init(cBuilder: Instantiator<C>, eBuilder: Instantiator<E>) {
			        self.cBuilder = cBuilder
			        self.eBuilder = eBuilder
			    }
			    @Instantiated let cBuilder: Instantiator<C>
			    @Received let eBuilder: Instantiator<E>
			}
			""",
			"E.swift": """
			@Instantiable
			public final class E: Instantiable {
			    public init(cBuilder: Instantiator<C>?, fBuilder: Instantiator<F>) {
			        self.cBuilder = cBuilder
			        self.fBuilder = fBuilder
			    }
			    @Received(onlyIfAvailable: true) let cBuilder: Instantiator<C>?
			    @Instantiated let fBuilder: Instantiator<F>
			}
			""",
			"F.swift": """
			@Instantiable
			public final class F: Instantiable {
			    public init() {}
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cBuilder: C.SafeDIMockConfiguration = .init(),
		            eBuilder: E.SafeDIMockConfiguration = .init(),
		            bBuilder: B.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cBuilder: cBuilder,
		                eBuilder: eBuilder,
		                bBuilder: bBuilder
		            )
		        }

		        var cBuilder: C.SafeDIMockConfiguration { __safeDI_storage.cBuilder }
		        var eBuilder: E.SafeDIMockConfiguration { __safeDI_storage.eBuilder }
		        var bBuilder: B.SafeDIMockConfiguration { __safeDI_storage.bBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cBuilder: C.SafeDIMockConfiguration,
		                eBuilder: E.SafeDIMockConfiguration,
		                bBuilder: B.SafeDIMockConfiguration
		            ) {
		                self.cBuilder = cBuilder
		                self.eBuilder = eBuilder
		                self.bBuilder = bBuilder
		            }

		            let cBuilder: C.SafeDIMockConfiguration
		            let eBuilder: E.SafeDIMockConfiguration
		            let bBuilder: B.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_mockOverrides = safeDIOverrides
		        func __safeDI_cBuilder_received(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> C {
		            __safeDI_cBuilder(__safeDI_entered: __safeDI_entered, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		        }
		        func __safeDI_cBuilder(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> C {
		            let eBuilder = Instantiator<E> {
		                __safeDI_eBuilder_received(safeDIOverrides: __safeDI_Root_loopConfiguration.eBuilder, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(eBuilder: eBuilder, __safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, eBuilder) } else { C(aBuilder: aBuilder, eBuilder: eBuilder) }
		        }
		        func __safeDI_aBuilder(eBuilder: Instantiator<E>, __safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> A {
		            let dBuilder = Instantiator<D> { __safeDI_dBuilder(eBuilder: eBuilder, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.dBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return A(dBuilder: dBuilder)
		        }
		        func __safeDI_dBuilder(eBuilder: Instantiator<E>, __safeDI_entered: __safeDI_Entered<D.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> D {
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder_received(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.cBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cBuilder, eBuilder) } else { D(cBuilder: cBuilder, eBuilder: eBuilder) }
		        }
		        func __safeDI_eBuilder(safeDIOverrides: E.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> E {
		            let cBuilder = Instantiator<C> {
		                __safeDI_cBuilder_received(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Root_loopConfiguration.cBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            }
		            let fBuilder = Instantiator<F> {
		                __safeDI_fBuilder(safeDIOverrides: safeDIOverrides.fBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(cBuilder, fBuilder) } else { E(cBuilder: cBuilder, fBuilder: fBuilder) }
		        }
		        func __safeDI_eBuilder_received(safeDIOverrides: E.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> E {
		            __safeDI_eBuilder(safeDIOverrides: safeDIOverrides, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		        }
		        func __safeDI_fBuilder(safeDIOverrides: (() -> F)?) -> F {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { F() }
		        }
		        let cBuilder = Instantiator<C> {
		            __safeDI_cBuilder_received(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.cBuilder), __safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        let eBuilder = Instantiator<E> {
		            __safeDI_eBuilder_received(safeDIOverrides: safeDIOverrides.eBuilder, __safeDI_Root_loopConfiguration: safeDIOverrides)
		        }
		        func __safeDI_cBuilder_(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> C {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder_(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, eBuilder) } else { C(aBuilder: aBuilder, eBuilder: eBuilder) }
		        }
		        func __safeDI_aBuilder_(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> A {
		            let dBuilder = Instantiator<D> { __safeDI_dBuilder_(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.dBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return A(dBuilder: dBuilder)
		        }
		        func __safeDI_dBuilder_(__safeDI_entered: __safeDI_Entered<D.SafeDIMockConfiguration>, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> D {
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder_(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.cBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cBuilder, eBuilder) } else { D(cBuilder: cBuilder, eBuilder: eBuilder) }
		        }
		        func __safeDI_bBuilder(safeDIOverrides: B.SafeDIMockConfiguration, __safeDI_Root_loopConfiguration: SafeDIOverrides) -> B {
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder_(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.cBuilder), __safeDI_Root_loopConfiguration: .init(cBuilder: __safeDI_mockOverrides.cBuilder, eBuilder: __safeDI_mockOverrides.eBuilder)) }
		            let dBuilder = Instantiator<D> { __safeDI_dBuilder_(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.dBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(cBuilder, dBuilder) } else { B(cBuilder: cBuilder, dBuilder: dBuilder) }
		        }
		        let bBuilder = Instantiator<B> {
		            __safeDI_bBuilder(safeDIOverrides: safeDIOverrides.bBuilder, __safeDI_Root_loopConfiguration: .init(cBuilder: __safeDI_mockOverrides.cBuilder, eBuilder: __safeDI_mockOverrides.eBuilder))
		        }
		        return Root(cBuilder: cBuilder, eBuilder: eBuilder, bBuilder: bBuilder)
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "probe 1", expression: "{ var count = 0; _ = Root.mock(safeDIOverrides: .init(eBuilder: .init(fBuilder: nil) { c, f in count += 1; return E(cBuilder: c, fBuilder: f) })).bBuilder.instantiate().dBuilder.instantiate().cBuilder.instantiate().eBuilder.instantiate().cBuilder?.instantiate().aBuilder.instantiate().dBuilder.instantiate().eBuilder.instantiate(); return count }()"),
				DifferentialValueProbe(name: "probe 2", expression: "{ var count = 0; _ = Root.mock(safeDIOverrides: .init(cBuilder: .init { a, e in count += 1; return C(aBuilder: a, eBuilder: e) })).eBuilder.instantiate().cBuilder?.instantiate().aBuilder.instantiate().dBuilder.instantiate().cBuilder.instantiate(); return count }()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// A member that takes no places entered reads its field of a loop's struct that a level which may be entered left
	/// out hands `nil`, falling back to an empty configuration, as 2.4.5 makes the member of the empty configuration that
	/// level was entered with.
	@Test
	mutating func mock_readsOptionalStructFieldWithEmptyFallback_whenMemberTakingNoPlacesIsBesideLevelEnteredLeftOut() async throws {
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public final class Stamp {
					    public init() {}
					}

					@Instantiable(generateMock: true)
					public final class Root: Instantiable {
					    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, dBuilder: Instantiator<D>, xBuilder: Instantiator<X>, lBuilder: Instantiator<L>, stamp: Stamp = Stamp()) {
					        self.lBuilder = lBuilder
					        self.cBuilder = cBuilder
					        self.dBuilder = dBuilder
					        self.aBuilder = aBuilder
					        self.bBuilder = bBuilder
					        self.xBuilder = xBuilder
					        self.stamp = stamp
					    }
					    @Instantiated let aBuilder: Instantiator<A>
					    @Instantiated let bBuilder: Instantiator<B>
					    @Instantiated let cBuilder: Instantiator<C>
					    @Instantiated let dBuilder: Instantiator<D>
					    @Instantiated let xBuilder: Instantiator<X>
					    @Instantiated let lBuilder: Instantiator<L>
					    let stamp: Stamp
					}

					@Instantiable
					public final class A: Instantiable {
					    public init(bBuilder: Instantiator<B>, stamp: Stamp = Stamp()) {
					        self.bBuilder = bBuilder
					        self.stamp = stamp
					    }
					    @Received let bBuilder: Instantiator<B>
					    let stamp: Stamp
					}

					@Instantiable
					public final class B: Instantiable {
					    public init(aBuilder: Instantiator<A>) {
					        self.aBuilder = aBuilder
					    }
					    @Received let aBuilder: Instantiator<A>
					}

					@Instantiable
					public final class L: Instantiable {
					    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, dBuilder: Instantiator<D>, xBuilder: Instantiator<X>, stamp: Stamp = Stamp()) {
					        self.cBuilder = cBuilder
					        self.dBuilder = dBuilder
					        self.aBuilder = aBuilder
					        self.bBuilder = bBuilder
					        self.xBuilder = xBuilder
					        self.stamp = stamp
					    }
					    @Instantiated let aBuilder: Instantiator<A>
					    @Instantiated let bBuilder: Instantiator<B>
					    @Instantiated let cBuilder: Instantiator<C>
					    @Instantiated let dBuilder: Instantiator<D>
					    @Instantiated let xBuilder: Instantiator<X>
					    let stamp: Stamp
					}

					@Instantiable
					public final class X: Instantiable {
					    public init(lBuilder: Instantiator<L>) {
					        self.lBuilder = lBuilder
					    }
					    @Instantiated let lBuilder: Instantiator<L>
					}

					@Instantiable
					public final class C: Instantiable {
					    public init(dBuilder: Instantiator<D>?, q: Q) {
					        self.dBuilder = dBuilder
					        self.q = q
					    }
					    @Instantiated let q: Q
					    @Received(onlyIfAvailable: true) let dBuilder: Instantiator<D>?
					}

					@Instantiable
					public final class D: Instantiable {
					    public init(cBuilder: Instantiator<C>) {
					        self.cBuilder = cBuilder
					    }
					    @Received let cBuilder: Instantiator<C>
					}
					@Instantiable
					public final class Q: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		""")
	}

	/// `T3` places `T4`, a member of the loop that takes a level, in a body that is neither a level of the loop nor one of
	/// `T4`'s type, so that body carries the level it was handed on to `T4`.
	@Test
	mutating func mock_handsPlacedMemberItsCarriedLevel_whenBodyOfAnotherTypeIsNoLevelOfTheLoop() async throws {
		let fixture = [
			"Token.swift": """
			public final class Token {}
			""",
			"T1.swift": """
			@Instantiable(generateMock: true)
			public final class T1: Instantiable {
			    public init(t6Builder: Instantiator<T6>, t4Builder: Instantiator<T4>) {
			        self.t6Builder = t6Builder
			        self.t4Builder = t4Builder
			    }
			    @Instantiated let t6Builder: Instantiator<T6>
			    @Instantiated let t4Builder: Instantiator<T4>
			}
			""",
			"T2.swift": """
			@Instantiable
			public final class T2: Instantiable {
			    public init(anyT2Builder: ErasedInstantiator<(), AnyT2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			        self.anyT2Builder = anyT2Builder
			        self.anyT3Builder = anyT3Builder
			    }
			    @Instantiated(fulfilledByType: "T2", erasedToConcreteExistential: true) let anyT2Builder: ErasedInstantiator<(), AnyT2>
			    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
			}
			""",
			"AnyT2.swift": """
			public final class AnyT2 {
			    public init(_ value: T2) {
			        self.value = value
			    }
			    public let value: T2
			}
			""",
			"T3.swift": """
			@Instantiable
			public final class T3: Instantiable {
			    public init(t2Builder: Instantiator<T2>, t4BuilderAlias: Instantiator<T4>?, t1: Token, t4: T4) {
			        self.t2Builder = t2Builder
			        self.t4BuilderAlias = t4BuilderAlias
			        self.t1 = t1
			        self.t4 = t4
			    }
			    @Instantiated let t2Builder: Instantiator<T2>
			    @Received(fulfilledByDependencyNamed: "t4Builder", ofType: Instantiator<T4>.self, onlyIfAvailable: true) let t4BuilderAlias: Instantiator<T4>?
			    @Instantiated let t1: Token
			    @Received let t4: T4
			}
			""",
			"AnyT3.swift": """
			public final class AnyT3 {
			    public init(_ value: T3) {
			        self.value = value
			    }
			    public let value: T3
			}
			""",
			"T4.swift": """
			@Instantiable
			public final class T4: Instantiable {
			    public init(t6Builder: Instantiator<T6>?, t1: LazilyInstantiated<Token>) {
			        self.t6Builder = t6Builder
			        self.t1 = t1
			    }
			    @Received(onlyIfAvailable: true) let t6Builder: Instantiator<T6>?
			    @Received let t1: LazilyInstantiated<Token>
			}
			""",
			"T6.swift": """
			@Instantiable
			public final class T6: Instantiable {
			    public init(anyT2Builder: ErasedInstantiator<(), AnyT2>) {
			        self.anyT2Builder = anyT2Builder
			    }
			    @Received let anyT2Builder: ErasedInstantiator<(), AnyT2>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["T1+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension T1 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t4: ((Instantiator<T6>?, LazilyInstantiated<Token>) -> T4)? = nil,
		            t6Builder: ((ErasedInstantiator<(), AnyT2>) -> T6)? = nil,
		            t4Builder: ((Instantiator<T6>?, LazilyInstantiated<Token>) -> T4)? = nil,
		            anyT2Builder: T2.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t4: t4,
		                t6Builder: t6Builder,
		                t4Builder: t4Builder,
		                anyT2Builder: anyT2Builder
		            )
		        }

		        var t4: ((Instantiator<T6>?, LazilyInstantiated<Token>) -> T4)? { __safeDI_storage.t4 }
		        var t6Builder: ((ErasedInstantiator<(), AnyT2>) -> T6)? { __safeDI_storage.t6Builder }
		        var t4Builder: ((Instantiator<T6>?, LazilyInstantiated<Token>) -> T4)? { __safeDI_storage.t4Builder }
		        var anyT2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.anyT2Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t4: ((Instantiator<T6>?, LazilyInstantiated<Token>) -> T4)?,
		                t6Builder: ((ErasedInstantiator<(), AnyT2>) -> T6)?,
		                t4Builder: ((Instantiator<T6>?, LazilyInstantiated<Token>) -> T4)?,
		                anyT2Builder: T2.SafeDIMockConfiguration
		            ) {
		                self.t4 = t4
		                self.t6Builder = t6Builder
		                self.t4Builder = t4Builder
		                self.anyT2Builder = anyT2Builder
		            }

		            let t4: ((Instantiator<T6>?, LazilyInstantiated<Token>) -> T4)?
		            let t6Builder: ((ErasedInstantiator<(), AnyT2>) -> T6)?
		            let t4Builder: ((Instantiator<T6>?, LazilyInstantiated<Token>) -> T4)?
		            let anyT2Builder: T2.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        t1_Token: Token,
		        t1: Token,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T1 {
		        let t1_lazilyInstantiated = LazilyInstantiated<Token> { t1_Token }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let t4 = if let safeDIBuilder = safeDIOverrides.t4 { safeDIBuilder(nil, t1_lazilyInstantiated) } else { T4(t6Builder: nil, t1: t1_lazilyInstantiated) }
		        func __safeDI_t6Builder(__safeDI_T1_loopConfiguration: SafeDIOverrides) -> T6 {
		            let anyT2Builder = ErasedInstantiator<(), AnyT2> { __safeDI_anyT2Builder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_T1_loopConfiguration.anyT2Builder), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
		            return if let safeDIBuilder = safeDIOverrides.t6Builder { safeDIBuilder(anyT2Builder) } else { T6(anyT2Builder: anyT2Builder) }
		        }
		        func __safeDI_t4Builder(__safeDI_T1_loopConfiguration: SafeDIOverrides) -> T4 {
		            let t6Builder = Instantiator<T6> {
		                __safeDI_t6Builder(__safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides.t4Builder { safeDIBuilder(t6Builder, t1_lazilyInstantiated) } else { T4(t6Builder: t6Builder, t1: t1_lazilyInstantiated) }
		        }
		        func __safeDI_anyT2Builder(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> AnyT2 {
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(__safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration)
		            }
		            let anyT2Builder = ErasedInstantiator<(), AnyT2> { __safeDI_anyT2Builder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(0, T2.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
		            let anyT3Builder = ErasedInstantiator<(), AnyT3> { __safeDI_anyT3Builder(t4Builder: t4Builder, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? T3.SafeDIMockConfiguration() : __safeDI_entered.configuration.anyT3Builder), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { AnyT2(T2(anyT2Builder: anyT2Builder, anyT3Builder: anyT3Builder)) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyT2(safeDIBuilder(anyT2Builder, anyT3Builder)) } else { AnyT2(T2(anyT2Builder: anyT2Builder, anyT3Builder: anyT3Builder)) }
		        }
		        func __safeDI_anyT3Builder(t4Builder: Instantiator<T4>, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> AnyT3 {
		            let t2Builder = Instantiator<T2> { __safeDI_t2Builder(t4Builder: t4Builder, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, T2.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
		            let t4BuilderAlias: Instantiator<T4>? = t4Builder // Declared as T3.t4BuilderAlias
		            return if __safeDI_entered.isLeftOut { AnyT3(T3(t2Builder: t2Builder, t4BuilderAlias: t4BuilderAlias, t1: t1, t4: t4)) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyT3(safeDIBuilder(t2Builder, t4BuilderAlias, t1, t4)) } else { AnyT3(T3(t2Builder: t2Builder, t4BuilderAlias: t4BuilderAlias, t1: t1, t4: t4)) }
		        }
		        func __safeDI_t2Builder(t4Builder: Instantiator<T4>, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> T2 {
		            let anyT2Builder = ErasedInstantiator<(), AnyT2> { __safeDI_anyT2Builder_(t4Builder: t4Builder, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(0, T2.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
		            let anyT3Builder = ErasedInstantiator<(), AnyT3> { __safeDI_anyT3Builder(t4Builder: t4Builder, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? T3.SafeDIMockConfiguration() : __safeDI_entered.configuration.anyT3Builder), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { T2(anyT2Builder: anyT2Builder, anyT3Builder: anyT3Builder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anyT2Builder, anyT3Builder) } else { T2(anyT2Builder: anyT2Builder, anyT3Builder: anyT3Builder) }
		        }
		        func __safeDI_anyT2Builder_(t4Builder: Instantiator<T4>, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> AnyT2 {
		            let anyT2Builder = ErasedInstantiator<(), AnyT2> { __safeDI_anyT2Builder_(t4Builder: t4Builder, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(0, T2.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
		            let anyT3Builder = ErasedInstantiator<(), AnyT3> { __safeDI_anyT3Builder(t4Builder: t4Builder, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? T3.SafeDIMockConfiguration() : __safeDI_entered.configuration.anyT3Builder), __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { AnyT2(T2(anyT2Builder: anyT2Builder, anyT3Builder: anyT3Builder)) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyT2(safeDIBuilder(anyT2Builder, anyT3Builder)) } else { AnyT2(T2(anyT2Builder: anyT2Builder, anyT3Builder: anyT3Builder)) }
		        }
		        let t6Builder = Instantiator<T6> {
		            __safeDI_t6Builder(__safeDI_T1_loopConfiguration: safeDIOverrides)
		        }
		        let t4Builder = Instantiator<T4> {
		            __safeDI_t4Builder(__safeDI_T1_loopConfiguration: safeDIOverrides)
		        }
		        return T1(t6Builder: t6Builder, t4Builder: t4Builder)
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "probe 1", expression: "{ var count = 0; _ = T1.mock(t1_Token: Token(), t1: Token(), safeDIOverrides: .init(t4Builder: { t6, t1 in count += 1; return T4(t6Builder: t6, t1: t1) })).t4Builder.instantiate().t6Builder?.instantiate().anyT2Builder.instantiate().value.anyT3Builder.instantiate().value.t4; return count }()"),
				DifferentialValueProbe(name: "probe 2", expression: "{ var count = 0; _ = T1.mock(t1_Token: Token(), t1: Token(), safeDIOverrides: .init(t4: { t6, t1 in count += 1; return T4(t6Builder: t6, t1: t1) })).t6Builder.instantiate().anyT2Builder.instantiate().value.anyT3Builder.instantiate().value.t4; return count }()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// `T0`, which only the root's tree builds, is made again through its `_received` function in `T4`'s function: the
	/// rebinding hands `T0`'s function the overrides it takes, read of the level, as every call of it does.
	@Test
	mutating func mock_handsMemberOnlyRootBuildsItsOverrides_whenItsReceivedFunctionMakesItAgain() async throws {
		let fixture = [
			"T1.swift": """
			@Instantiable(generateMock: true)
			public final class T1: Instantiable {
			    public init(t5: T5, t2Builder: Instantiator<T2>) {
			        self.t5 = t5
			        self.t2Builder = t2Builder
			    }

			    @Instantiated let t5: T5
			    @Instantiated let t2Builder: Instantiator<T2>
			}
			""",
			"Graph.swift": """
			@Instantiable
			public final class T0: Instantiable {
			    public init(anyT3: AnyT3, t2BuilderAlias: Instantiator<T2>?) {
			        self.anyT3 = anyT3
			        self.t2BuilderAlias = t2BuilderAlias
			    }

			    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3: AnyT3
			    @Received(fulfilledByDependencyNamed: "t2Builder", ofType: Instantiator<T2>.self, onlyIfAvailable: true) let t2BuilderAlias: Instantiator<T2>?
			}

			@Instantiable
			public final class T2: Instantiable {
			    public init(anyT2Builder: ErasedInstantiator<(), AnyT2>, t5Builder: Instantiator<T5>) {
			        self.anyT2Builder = anyT2Builder
			        self.t5Builder = t5Builder
			    }

			    @Instantiated(fulfilledByType: "T2", erasedToConcreteExistential: true) let anyT2Builder: ErasedInstantiator<(), AnyT2>
			    @Instantiated let t5Builder: Instantiator<T5>
			}

			public final class AnyT2 {
			    public init(_ value: T2) {
			        self.value = value
			    }

			    public let value: T2
			}

			@Instantiable
			public final class T3: Instantiable {
			    public init() {
			    }

			}

			public final class AnyT3 {
			    public init(_ value: T3) {
			        self.value = value
			    }

			    public let value: T3
			}

			@Instantiable
			public final class T4: Instantiable {
			    public init(t5Builder: Instantiator<T5>, t0BuilderAlias: Instantiator<T0>) {
			        self.t5Builder = t5Builder
			        self.t0BuilderAlias = t0BuilderAlias
			    }

			    @Instantiated let t5Builder: Instantiator<T5>
			    @Received(fulfilledByDependencyNamed: "t0Builder", ofType: Instantiator<T0>.self) let t0BuilderAlias: Instantiator<T0>
			}

			@Instantiable
			public final class T5: Instantiable {
			    public init(t4Builder: Instantiator<T4>) {
			        self.t4Builder = t4Builder
			    }

			    @Instantiated let t4Builder: Instantiator<T4>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords).allSatisfy { $0 })
		#expect(output.mockFiles["T1+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension T1 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t2Builder: T2.SafeDIMockConfiguration = .init(),
		            t0Builder: T0.SafeDIMockConfiguration = .init(),
		            t5: T5.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t2Builder: t2Builder,
		                t0Builder: t0Builder,
		                t5: t5
		            )
		        }

		        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
		        var t0Builder: T0.SafeDIMockConfiguration { __safeDI_storage.t0Builder }
		        var t5: T5.SafeDIMockConfiguration { __safeDI_storage.t5 }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t2Builder: T2.SafeDIMockConfiguration,
		                t0Builder: T0.SafeDIMockConfiguration,
		                t5: T5.SafeDIMockConfiguration
		            ) {
		                self.t2Builder = t2Builder
		                self.t0Builder = t0Builder
		                self.t5 = t5
		            }

		            let t2Builder: T2.SafeDIMockConfiguration
		            let t0Builder: T0.SafeDIMockConfiguration
		            let t5: T5.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T1 {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_t2Builder(t0Builder: Instantiator<T0>, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T2 {
		            let anyT2Builder = ErasedInstantiator<(), AnyT2> { __safeDI_anyT2Builder(t0Builder: t0Builder, __safeDI_entered: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let t5Builder = Instantiator<T5> { __safeDI_t5Builder(t0Builder: t0Builder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t5Builder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anyT2Builder, t5Builder) } else { T2(anyT2Builder: anyT2Builder, t5Builder: t5Builder) }
		        }
		        func __safeDI_anyT2Builder(t0Builder: Instantiator<T0>, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> AnyT2 {
		            let anyT2Builder = ErasedInstantiator<(), AnyT2> { __safeDI_anyT2Builder(t0Builder: t0Builder, __safeDI_entered: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let t5Builder = Instantiator<T5> { __safeDI_t5Builder(t0Builder: t0Builder, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t5Builder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyT2(safeDIBuilder(anyT2Builder, t5Builder)) } else { AnyT2(T2(anyT2Builder: anyT2Builder, t5Builder: t5Builder)) }
		        }
		        func __safeDI_t5Builder(t0Builder: Instantiator<T0>, __safeDI_entered: __safeDI_Entered<T5.SafeDIMockConfiguration>) -> T5 {
		            let t4Builder = Instantiator<T4> { __safeDI_t4Builder(t0Builder: t0Builder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t4Builder, nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4Builder) } else { T5(t4Builder: t4Builder) }
		        }
		        func __safeDI_t4Builder(t0Builder: Instantiator<T0>, __safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>) -> T4 {
		            let t5Builder = Instantiator<T5> { __safeDI_t5Builder(t0Builder: t0Builder, __safeDI_entered: __safeDI_entered.entering(1, T5.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let t0BuilderAlias: Instantiator<T0> = t0Builder // Declared as T4.t0BuilderAlias
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t5Builder, t0BuilderAlias) } else { T4(t5Builder: t5Builder, t0BuilderAlias: t0BuilderAlias) }
		        }
		        func __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, safeDIOverrides_t0Builder: T0.SafeDIMockConfiguration, __safeDI_T1_loopConfiguration_t0Builder: SafeDIOverrides) -> T2 {
		            let t0Builder = Instantiator<T0> {
		                __safeDI_t0Builder_received(safeDIOverrides: safeDIOverrides_t0Builder, __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration_t0Builder)
		            }
		            return __safeDI_t2Builder(t0Builder: t0Builder, __safeDI_entered: __safeDI_entered)
		        }
		        func __safeDI_t0Builder(safeDIOverrides: T0.SafeDIMockConfiguration, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> T0 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_T1_loopConfiguration.t2Builder), safeDIOverrides_t0Builder: safeDIOverrides, __safeDI_T1_loopConfiguration_t0Builder: __safeDI_T1_loopConfiguration)
		            }
		            let anyT3 = if let safeDIBuilder = safeDIOverrides.anyT3 { safeDIBuilder() } else { AnyT3(T3()) }
		            let t2BuilderAlias: Instantiator<T2>? = t2Builder // Declared as T0.t2BuilderAlias
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(anyT3, t2BuilderAlias) } else { T0(anyT3: anyT3, t2BuilderAlias: t2BuilderAlias) }
		        }
		        func __safeDI_t0Builder_received(safeDIOverrides: T0.SafeDIMockConfiguration, __safeDI_T1_loopConfiguration: SafeDIOverrides) -> T0 {
		            __safeDI_t0Builder(safeDIOverrides: safeDIOverrides, __safeDI_T1_loopConfiguration: __safeDI_T1_loopConfiguration)
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.t2Builder), safeDIOverrides_t0Builder: safeDIOverrides.t0Builder, __safeDI_T1_loopConfiguration_t0Builder: safeDIOverrides)
		        }
		        let t0Builder = Instantiator<T0> {
		            __safeDI_t0Builder_received(safeDIOverrides: safeDIOverrides.t0Builder, __safeDI_T1_loopConfiguration: safeDIOverrides)
		        }
		        let t5: T5 = __safeDI_t5Builder(t0Builder: t0Builder, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.t5))
		        return T1(t5: t5, t2Builder: t2Builder)
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "probe 1", expression: "T1.mock().t2Builder.instantiate().t5Builder.instantiate().t4Builder.instantiate().t0BuilderAlias.instantiate().t2BuilderAlias != nil"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// `T3`, which only the root's tree builds, is a member of a loop of `@Sendable` builders whose struct has no field of
	/// it: its rebinding reads the local the root binds its override to, as the root's own place of it does.
	@Test
	mutating func mock_readsOverridesLocalOfMemberOnlyRootBuilds_whenSendableLoopStructHasNoFieldOfIt() async throws {
		let fixture = [
			"T6.swift": """
			@Instantiable(generateMock: true)
			public final class T6: Instantiable, Sendable {
			    public init(anyT6Builder: SendableErasedInstantiator<(), AnyT6>, t3Builder: SendableInstantiator<T3>) {
			        self.anyT6Builder = anyT6Builder
			        self.t3Builder = t3Builder
			    }

			    @Instantiated(fulfilledByType: "T6", erasedToConcreteExistential: true) let anyT6Builder: SendableErasedInstantiator<(), AnyT6>
			    @Received let t3Builder: SendableInstantiator<T3>
			}
			""",
			"Graph.swift": """
			@Instantiable(generateMock: true)
			public final class T1: Instantiable, Sendable {
			    public init(t5Builder: SendableInstantiator<T5>) {
			        self.t5Builder = t5Builder
			    }

			    @Instantiated let t5Builder: SendableInstantiator<T5>
			}

			public final class AnyT1: Sendable {
			    public init(_ value: T1) {
			        self.value = value
			    }

			    public let value: T1
			}

			@Instantiable
			public final class T2: Instantiable, Sendable {
			    public init(anyT6Builder: SendableErasedInstantiator<(), AnyT6>?) {
			        self.anyT6Builder = anyT6Builder
			    }

			    @Received(onlyIfAvailable: true) let anyT6Builder: SendableErasedInstantiator<(), AnyT6>?
			}

			@Instantiable
			public final class T3: Instantiable, Sendable {
			    public init(anyT1Builder: SendableErasedInstantiator<(), AnyT1>, t1Builder: SendableInstantiator<T1>) {
			        self.anyT1Builder = anyT1Builder
			        self.t1Builder = t1Builder
			    }

			    @Forwarded let anyT1Builder: SendableErasedInstantiator<(), AnyT1>
			    @Instantiated let t1Builder: SendableInstantiator<T1>
			}

			public final class AnyT3: Sendable {
			    public init(_ value: T3) {
			        self.value = value
			    }

			    public let value: T3
			}

			@Instantiable
			public final class T5: Instantiable, Sendable {
			    public init(anyT3Builder: SendableErasedInstantiator<SendableErasedInstantiator<(), AnyT1>, AnyT3>, t2BuilderAlias: SendableInstantiator<T2>) {
			        self.anyT3Builder = anyT3Builder
			        self.t2BuilderAlias = t2BuilderAlias
			    }

			    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: SendableErasedInstantiator<SendableErasedInstantiator<(), AnyT1>, AnyT3>
			    @Received(fulfilledByDependencyNamed: "t2Builder", ofType: SendableInstantiator<T2>.self) let t2BuilderAlias: SendableInstantiator<T2>
			}

			public final class AnyT6: Sendable {
			    public init(_ value: T6) {
			        self.value = value
			    }

			    public let value: T6
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords).allSatisfy { $0 })
		#expect(output.mockFiles["T6+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension T6 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            anyT6Builder: T6.SafeDIMockConfiguration = .init(),
		            t3Builder: T3.SafeDIMockConfiguration = .init(),
		            t2Builder: (@Sendable (SendableErasedInstantiator<(), AnyT6>?) -> T2)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                anyT6Builder: anyT6Builder,
		                t3Builder: t3Builder,
		                t2Builder: t2Builder
		            )
		        }

		        var anyT6Builder: T6.SafeDIMockConfiguration { __safeDI_storage.anyT6Builder }
		        var t3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }
		        var t2Builder: (@Sendable (SendableErasedInstantiator<(), AnyT6>?) -> T2)? { __safeDI_storage.t2Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                anyT6Builder: T6.SafeDIMockConfiguration,
		                t3Builder: T3.SafeDIMockConfiguration,
		                t2Builder: (@Sendable (SendableErasedInstantiator<(), AnyT6>?) -> T2)?
		            ) {
		                self.anyT6Builder = anyT6Builder
		                self.t3Builder = t3Builder
		                self.t2Builder = t2Builder
		            }

		            let anyT6Builder: T6.SafeDIMockConfiguration
		            let t3Builder: T3.SafeDIMockConfiguration
		            let t2Builder: (@Sendable (SendableErasedInstantiator<(), AnyT6>?) -> T2)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T6 {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_T6_LoopOverrides: Sendable {
		            let anyT6Builder: T6.SafeDIMockConfiguration
		        }
		        let __safeDI_anyT6Builder__overrides = safeDIOverrides.anyT6Builder
		        let __safeDI_t3Builder__overrides = safeDIOverrides.t3Builder
		        let __safeDI_t2Builder__safeDIBuilder = safeDIOverrides.t2Builder
		        let __safeDI_T6_loopConfiguration = __safeDI_T6_LoopOverrides(anyT6Builder: __safeDI_anyT6Builder__overrides)
		        @Sendable nonisolated func __safeDI_anyT6Builder(__safeDI_entered: __safeDI_Entered<T6.SafeDIMockConfiguration>, __safeDI_T6_loopConfiguration: __safeDI_T6_LoopOverrides) -> AnyT6 {
		            let t3Builder = SendableInstantiator<T3> { __safeDI_t3Builder(anyT1Builder: $0, __safeDI_entered: __safeDI_Entered(configuration: (), top: nil).enteringNearest(__safeDI_t3Builder__overrides), __safeDI_T6_loopConfiguration: __safeDI_T6_loopConfiguration) }
		            let anyT6Builder = SendableErasedInstantiator<(), AnyT6> { __safeDI_anyT6Builder(__safeDI_entered: __safeDI_entered.entering(0, T6.SafeDIMockConfiguration()), __safeDI_T6_loopConfiguration: __safeDI_T6_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyT6(safeDIBuilder(anyT6Builder, t3Builder)) } else { AnyT6(T6(anyT6Builder: anyT6Builder, t3Builder: t3Builder)) }
		        }
		        @Sendable nonisolated func __safeDI_t3Builder(anyT1Builder: SendableErasedInstantiator<(), AnyT1>, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T6_loopConfiguration: __safeDI_T6_LoopOverrides) -> T3 {
		            let t2Builder = SendableInstantiator<T2> {
		                __safeDI_t2Builder(__safeDI_T6_loopConfiguration: __safeDI_T6_loopConfiguration)
		            }
		            let t1Builder = SendableInstantiator<T1> { __safeDI_t1Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(1, T1.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anyT1Builder, t1Builder) } else { T3(anyT1Builder: anyT1Builder, t1Builder: t1Builder) }
		        }
		        @Sendable nonisolated func __safeDI_t2Builder(__safeDI_T6_loopConfiguration: __safeDI_T6_LoopOverrides) -> T2 {
		            let anyT6Builder = SendableErasedInstantiator<(), AnyT6> { __safeDI_anyT6Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_T6_loopConfiguration.anyT6Builder), __safeDI_T6_loopConfiguration: __safeDI_T6_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_t2Builder__safeDIBuilder { safeDIBuilder(anyT6Builder) } else { T2(anyT6Builder: anyT6Builder) }
		        }
		        @Sendable nonisolated func __safeDI_t1Builder(t2Builder: SendableInstantiator<T2>, __safeDI_entered: __safeDI_Entered<T1.SafeDIMockConfiguration>) -> T1 {
		            let t5Builder = SendableInstantiator<T5> { __safeDI_t5Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.t5Builder, nearestOfType: true)) }
		            return T1(t5Builder: t5Builder)
		        }
		        @Sendable nonisolated func __safeDI_t5Builder(t2Builder: SendableInstantiator<T2>, __safeDI_entered: __safeDI_Entered<T5.SafeDIMockConfiguration>) -> T5 {
		            let anyT3Builder = SendableErasedInstantiator<SendableErasedInstantiator<(), AnyT1>, AnyT3> { __safeDI_anyT3Builder(anyT1Builder: $0, t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.anyT3Builder, nearestOfType: true)) }
		            let t2BuilderAlias: SendableInstantiator<T2> = t2Builder // Declared as T5.t2BuilderAlias
		            return T5(anyT3Builder: anyT3Builder, t2BuilderAlias: t2BuilderAlias)
		        }
		        @Sendable nonisolated func __safeDI_anyT3Builder(anyT1Builder: SendableErasedInstantiator<(), AnyT1>, t2Builder: SendableInstantiator<T2>, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>) -> AnyT3 {
		            let t1Builder = SendableInstantiator<T1> { __safeDI_t1Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(1, T1.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyT3(safeDIBuilder(anyT1Builder, t1Builder)) } else { AnyT3(T3(anyT1Builder: anyT1Builder, t1Builder: t1Builder)) }
		        }
		        let anyT6Builder = SendableErasedInstantiator<(), AnyT6> { __safeDI_anyT6Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_anyT6Builder__overrides), __safeDI_T6_loopConfiguration: __safeDI_T6_loopConfiguration) }
		        let t3Builder = SendableInstantiator<T3> { __safeDI_t3Builder(anyT1Builder: $0, __safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_t3Builder__overrides), __safeDI_T6_loopConfiguration: __safeDI_T6_loopConfiguration) }
		        return T6(anyT6Builder: anyT6Builder, t3Builder: t3Builder)
		    }
		}
		#endif

		#if DEBUG
		extension T6 {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            _ safeDIBuilder: (@Sendable (SendableErasedInstantiator<(), AnyT6>, SendableInstantiator<T3>) -> T6)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableErasedInstantiator<(), AnyT6>, SendableInstantiator<T3>) -> T6)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                safeDIBuilder: (@Sendable (SendableErasedInstantiator<(), AnyT6>, SendableInstantiator<T3>) -> T6)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: (@Sendable (SendableErasedInstantiator<(), AnyT6>, SendableInstantiator<T3>) -> T6)?
		        }
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "probe 1", expression: "T6.mock().t3Builder.instantiate(SendableErasedInstantiator<(), AnyT1> { AnyT1(T1.mock()) }).t1Builder.instantiate().t5Builder.instantiate().t2BuilderAlias.instantiate().anyT6Builder != nil"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// `T1` makes itself again under the label `t6Builder`, which names `T6`'s function too, so `T1`'s own function is
	/// named apart: the rebinding calls that function, not the one the label names.
	@Test
	mutating func mock_callsOwnFunctionNamedApart_whenMemberMakesItselfAgainUnderLabelOfAnotherFunction() async throws {
		let fixture = [
			"T3.swift": """
			@Instantiable(generateMock: true)
			public final class T3: Instantiable, Sendable {
			    public init(t6Builder: SendableInstantiator<T6>) {
			        self.t6Builder = t6Builder
			    }

			    @Instantiated let t6Builder: SendableInstantiator<T6>
			}
			""",
			"Graph.swift": """
			@Instantiable
			public final class T1: Instantiable, Sendable {
			    public init(anyT3Builder: SendableErasedInstantiator<(), AnyT3>, t6Builder: SendableInstantiator<T1>) {
			        self.anyT3Builder = anyT3Builder
			        self.t6Builder = t6Builder
			    }

			    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: SendableErasedInstantiator<(), AnyT3>
			    @Received let t6Builder: SendableInstantiator<T1>
			}

			public final class AnyT3: Sendable {
			    public init(_ value: T3) {
			        self.value = value
			    }

			    public let value: T3
			}

			@Instantiable
			public final class T6: Instantiable, Sendable {
			    public init(t6Builder: SendableInstantiator<T1>) {
			        self.t6Builder = t6Builder
			    }

			    @Instantiated let t6Builder: SendableInstantiator<T1>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords).allSatisfy { $0 })
		#expect(output.mockFiles["T3+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension T3 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t6Builder: T6.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t6Builder: t6Builder
		            )
		        }

		        var t6Builder: T6.SafeDIMockConfiguration { __safeDI_storage.t6Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                t6Builder: T6.SafeDIMockConfiguration
		            ) {
		                self.t6Builder = t6Builder
		            }

		            let t6Builder: T6.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T3 {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_t6Builder__overrides = safeDIOverrides.t6Builder
		        @Sendable nonisolated func __safeDI_t6Builder(__safeDI_entered: __safeDI_Entered<T6.SafeDIMockConfiguration>) -> T6 {
		            let t6Builder = SendableInstantiator<T1> {
		                __safeDI_t6Builder_(__safeDI_entered: __safeDI_entered.entering(1, T1.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t6Builder) } else { T6(t6Builder: t6Builder) }
		        }
		        @Sendable nonisolated func __safeDI_t6Builder_(__safeDI_entered: __safeDI_Entered<T1.SafeDIMockConfiguration>) -> T1 {
		            let t6Builder = SendableInstantiator<T1> {
		                __safeDI_t6Builder_(__safeDI_entered: __safeDI_entered)
		            }
		            let anyT3Builder = SendableErasedInstantiator<(), AnyT3> { __safeDI_anyT3Builder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.anyT3Builder)) }
		            return T1(anyT3Builder: anyT3Builder, t6Builder: t6Builder)
		        }
		        @Sendable nonisolated func __safeDI_anyT3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>) -> AnyT3 {
		            let t6Builder = SendableInstantiator<T6> { __safeDI_t6Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t6Builder)) }
		            return AnyT3(T3(t6Builder: t6Builder))
		        }
		        let t6Builder = SendableInstantiator<T6> { __safeDI_t6Builder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_t6Builder__overrides)) }
		        return T3(t6Builder: t6Builder)
		    }
		}
		#endif

		#if DEBUG
		extension T3 {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            t6Builder: T6.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<T6>) -> T3)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t6Builder: t6Builder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var t6Builder: T6.SafeDIMockConfiguration { __safeDI_storage.t6Builder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<T6>) -> T3)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                t6Builder: T6.SafeDIMockConfiguration,
		                safeDIBuilder: (@Sendable (SendableInstantiator<T6>) -> T3)?
		            ) {
		                self.t6Builder = t6Builder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let t6Builder: T6.SafeDIMockConfiguration
		            let safeDIBuilder: (@Sendable (SendableInstantiator<T6>) -> T3)?
		        }
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "probe 1", expression: "{ _ = T3.mock().t6Builder.instantiate().t6Builder.instantiate().anyT3Builder.instantiate().value.t6Builder.instantiate().t6Builder.instantiate().t6Builder.instantiate(); return 1 }()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	@Test
	mutating func mock_handsMembersFunctionValueMadeOfItsOwnFields_whenParentOfAnotherTypeOnTheMembersCyclePlacesIt() async throws {
		// `Flow`'s public mock builds the loop of `screenBuilder` and `peerBuilder`, whose functions take `Flow`'s overrides.
		// `Hub`, built by `hubBuilder`, places both again, and is on `screenBuilder`'s cycle (`Screen` builds `Flow`, which
		// builds `Hub`), so it is no level of that loop, and `screenBuilder`'s own value is the overrides a level of `Flow`'s
		// type hands its children. `Hub`'s place calls the same function, and hands a value made of its own fields, as it
		// does `peerBuilder`'s.
		let fixture = [
			"Stamp.swift": """
			public final class Stamp {
			    public init() {}
			}
			""",
			"Flow.swift": """
			@Instantiable(generateMock: .public)
			public final class Flow: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, peerBuilder: Instantiator<Peer>, hubBuilder: Instantiator<Hub>, stamp: Stamp = Stamp()) {
			        self.screenBuilder = screenBuilder
			        self.peerBuilder = peerBuilder
			        self.hubBuilder = hubBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    @Instantiated let peerBuilder: Instantiator<Peer>
			    @Instantiated let hubBuilder: Instantiator<Hub>
			    let stamp: Stamp
			}
			""",
			"Peer.swift": """
			@Instantiable
			public final class Peer: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, stamp: Stamp = Stamp()) {
			        self.screenBuilder = screenBuilder
			        self.stamp = stamp
			    }
			    @Received let screenBuilder: Instantiator<Screen>
			    let stamp: Stamp
			}
			""",
			"Hub.swift": """
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, peerBuilder: Instantiator<Peer>, flowBuilder: Instantiator<Flow>, stamp: Stamp = Stamp()) {
			        self.screenBuilder = screenBuilder
			        self.peerBuilder = peerBuilder
			        self.flowBuilder = flowBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    @Instantiated let peerBuilder: Instantiator<Peer>
			    @Instantiated let flowBuilder: Instantiator<Flow>
			    let stamp: Stamp
			}
			""",
			"Screen.swift": """
			@Instantiable
			public final class Screen: Instantiable {
			    public init(peerBuilder: Instantiator<Peer>?, flowBuilder: Instantiator<Flow>, stamp: Stamp = Stamp()) {
			        self.peerBuilder = peerBuilder
			        self.flowBuilder = flowBuilder
			        self.stamp = stamp
			    }
			    @Received(onlyIfAvailable: true) let peerBuilder: Instantiator<Peer>?
			    @Instantiated let flowBuilder: Instantiator<Flow>
			    let stamp: Stamp
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords).allSatisfy { $0 })
		#expect(output.mockFiles["Flow+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Flow {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            screenBuilder: __safeDI_Screen_MockConfiguration = .init(),
		            peerBuilder: __safeDI_Peer_MockConfiguration = .init(),
		            hubBuilder: __safeDI_Hub_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                peerBuilder: peerBuilder,
		                hubBuilder: hubBuilder
		            )
		        }

		        public var screenBuilder: __safeDI_Screen_MockConfiguration { __safeDI_storage.screenBuilder }
		        public var peerBuilder: __safeDI_Peer_MockConfiguration { __safeDI_storage.peerBuilder }
		        public var hubBuilder: __safeDI_Hub_MockConfiguration { __safeDI_storage.hubBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: __safeDI_Screen_MockConfiguration,
		                peerBuilder: __safeDI_Peer_MockConfiguration,
		                hubBuilder: __safeDI_Hub_MockConfiguration
		            ) {
		                self.screenBuilder = screenBuilder
		                self.peerBuilder = peerBuilder
		                self.hubBuilder = hubBuilder
		            }

		            let screenBuilder: __safeDI_Screen_MockConfiguration
		            let peerBuilder: __safeDI_Peer_MockConfiguration
		            let hubBuilder: __safeDI_Hub_MockConfiguration
		        }
		    }

		    public static func mock(
		        stamp: Stamp? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Flow {
		        Flow.__safeDI_mock(stamp: stamp, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        stamp: Stamp? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Flow {
		        let stamp = stamp ?? (Stamp())
		        final class __safeDI_Made<Configuration> {
		            init(_ make: @escaping () -> Configuration) {
		                self.make = make
		            }
		            lazy var configuration: Configuration = make()
		            let make: () -> Configuration
		        }
		        struct __safeDI_Configured<Configuration> {
		            let made: __safeDI_Made<Configuration>
		        }
		        final class __safeDI_Place {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: Any
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        struct __safeDI_Entered<Configuration> {
		            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		                self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		            }
		            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		                self.made = made
		                self.top = top
		                self.isLeftOut = isLeftOut
		            }
		            let made: __safeDI_Made<Configuration>
		            var configuration: Configuration { made.configuration }
		            let top: __safeDI_Place?
		            let isLeftOut: Bool
		            var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		                return found.made
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		                }
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		                .init(made: __safeDI_Made(handed), top: top, isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_Screen_MockConfiguration>, __safeDI_Flow_loopConfiguration: SafeDIOverrides?) -> Screen {
		            let peerBuilder = Instantiator<Peer> { __safeDI_peerBuilder(__safeDI_entered: __safeDI_Flow_loopConfiguration.map { __safeDI_Entered(configuration: (), top: __safeDI_entered.top).passing($0.peerBuilder) } ?? __safeDI_Entered(configuration: (), top: __safeDI_entered.top).leavingOut.passing(__safeDI_Peer_MockConfiguration()), __safeDI_Flow_loopConfiguration: __safeDI_Flow_loopConfiguration) }
		            let flowBuilder = Instantiator<Flow> { __safeDI_flowBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, __safeDI_Flow_MockConfiguration())) }
		            return Screen.__safeDI_init(peerBuilder: peerBuilder, flowBuilder: flowBuilder, stamp: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.stamp, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_flowBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_Flow_MockConfiguration>) -> Flow {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Screen_MockConfiguration()), __safeDI_Flow_loopConfiguration: __safeDI_entered.isLeftOut ? nil : .init(screenBuilder: __safeDI_entered.configuration.screenBuilder, peerBuilder: __safeDI_entered.configuration.peerBuilder)) }
		            let peerBuilder = Instantiator<Peer> { __safeDI_peerBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_Peer_MockConfiguration()), __safeDI_Flow_loopConfiguration: __safeDI_entered.isLeftOut ? nil : .init(screenBuilder: __safeDI_entered.configuration.screenBuilder, peerBuilder: __safeDI_entered.configuration.peerBuilder)) }
		            let hubBuilder = Instantiator<Hub> { __safeDI_hubBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_Hub_MockConfiguration())) }
		            return Flow.__safeDI_init(screenBuilder: screenBuilder, peerBuilder: peerBuilder, hubBuilder: hubBuilder, stamp: nil, safeDIBuilder: nil)
		        }
		        func __safeDI_peerBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_Peer_MockConfiguration>, __safeDI_Flow_loopConfiguration: SafeDIOverrides?) -> Peer {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_Flow_loopConfiguration.map { __safeDI_Entered(configuration: (), top: __safeDI_entered.top).entering(0, $0.screenBuilder) } ?? __safeDI_Entered(configuration: (), top: __safeDI_entered.top).leavingOut.entering(0, __safeDI_Screen_MockConfiguration()), __safeDI_Flow_loopConfiguration: __safeDI_Flow_loopConfiguration) }
		            return Peer.__safeDI_init(screenBuilder: screenBuilder, stamp: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.stamp, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_hubBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_Hub_MockConfiguration>) -> Hub {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? __safeDI_Screen_MockConfiguration() : __safeDI_entered.configuration.screenBuilder), __safeDI_Flow_loopConfiguration: __safeDI_entered.isLeftOut ? nil : .init(screenBuilder: __safeDI_entered.configuration.screenBuilder, peerBuilder: __safeDI_entered.configuration.peerBuilder)) }
		            let peerBuilder = Instantiator<Peer> { __safeDI_peerBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? __safeDI_Peer_MockConfiguration() : __safeDI_entered.configuration.peerBuilder), __safeDI_Flow_loopConfiguration: __safeDI_entered.isLeftOut ? nil : .init(screenBuilder: __safeDI_entered.configuration.screenBuilder, peerBuilder: __safeDI_entered.configuration.peerBuilder)) }
		            let flowBuilder = Instantiator<Flow> { __safeDI_flowBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, __safeDI_Flow_MockConfiguration())) }
		            return Hub.__safeDI_init(screenBuilder: screenBuilder, peerBuilder: peerBuilder, flowBuilder: flowBuilder, stamp: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.stamp, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screenBuilder), __safeDI_Flow_loopConfiguration: __safeDI_entered.isLeftOut ? nil : safeDIOverrides) }
		        let peerBuilder = Instantiator<Peer> { __safeDI_peerBuilder(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.peerBuilder), __safeDI_Flow_loopConfiguration: __safeDI_entered.isLeftOut ? nil : .init(screenBuilder: safeDIOverrides.screenBuilder, peerBuilder: safeDIOverrides.peerBuilder)) }
		        let hubBuilder = Instantiator<Hub> { __safeDI_hubBuilder(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.hubBuilder)) }
		        return Flow(screenBuilder: screenBuilder, peerBuilder: peerBuilder, hubBuilder: hubBuilder, stamp: stamp)
		    }
		}

		extension Flow {
		    public enum __safeDI_Flow_mock_6FD7FE5A95F775ED {}
		}
		#endif

		#if DEBUG
		extension Flow {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screenBuilder: Screen.SafeDIMockConfiguration = .init(),
		            peerBuilder: Peer.SafeDIMockConfiguration = .init(),
		            hubBuilder: Hub.SafeDIMockConfiguration = .init(),
		            stamp: Stamp = Stamp(),
		            _ safeDIBuilder: ((Instantiator<Screen>, Instantiator<Peer>, Instantiator<Hub>, Stamp) -> Flow)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                peerBuilder: peerBuilder,
		                hubBuilder: hubBuilder,
		                stamp: stamp,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }
		        var peerBuilder: Peer.SafeDIMockConfiguration { __safeDI_storage.peerBuilder }
		        var hubBuilder: Hub.SafeDIMockConfiguration { __safeDI_storage.hubBuilder }
		        var stamp: Stamp { __safeDI_storage.stamp }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Screen>, Instantiator<Peer>, Instantiator<Hub>, Stamp) -> Flow)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: Screen.SafeDIMockConfiguration,
		                peerBuilder: Peer.SafeDIMockConfiguration,
		                hubBuilder: Hub.SafeDIMockConfiguration,
		                stamp: Stamp,
		                safeDIBuilder: ((Instantiator<Screen>, Instantiator<Peer>, Instantiator<Hub>, Stamp) -> Flow)?
		            ) {
		                self.screenBuilder = screenBuilder
		                self.peerBuilder = peerBuilder
		                self.hubBuilder = hubBuilder
		                self.stamp = stamp
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screenBuilder: Screen.SafeDIMockConfiguration
		            let peerBuilder: Peer.SafeDIMockConfiguration
		            let hubBuilder: Hub.SafeDIMockConfiguration
		            let stamp: Stamp
		            let safeDIBuilder: ((Instantiator<Screen>, Instantiator<Peer>, Instantiator<Hub>, Stamp) -> Flow)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Flow+SafeDIMock.swift"] ?? "")")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "whether hub's screen reads its override", expression: "{ let given = Stamp(); return Flow.mock(safeDIOverrides: .init(hubBuilder: .init(screenBuilder: .init(stamp: given)))).hubBuilder.instantiate().screenBuilder.instantiate().stamp === given }()"),
				DifferentialValueProbe(name: "whether hub's screen's peer reads hub's override", expression: "{ let given = Stamp(); return Flow.mock(safeDIOverrides: .init(hubBuilder: .init(peerBuilder: .init(stamp: given)))).hubBuilder.instantiate().screenBuilder.instantiate().peerBuilder?.instantiate().stamp === given }()"),
				DifferentialValueProbe(name: "whether screen's peer reads the root's override", expression: "{ let given = Stamp(); return Flow.mock(safeDIOverrides: .init(peerBuilder: .init(stamp: given))).screenBuilder.instantiate().peerBuilder?.instantiate().stamp === given }()"),
				DifferentialValueProbe(name: "whether peers rebound beneath a screen's flow share a stamp", expression: "{ let peerBuilder = Flow.mock().screenBuilder.instantiate().flowBuilder.instantiate().screenBuilder.instantiate().peerBuilder!; return peerBuilder.instantiate().stamp === peerBuilder.instantiate().stamp }()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	@Test
	mutating func mock_makesMembersAgainWithNoOverride_whenLevelOfAnotherTypeHandingLoopsStructIsEnteredLeftOut() async throws {
		// `Hub`'s mock is home to the loop of `screenBuilder` and `peerBuilder`, and hands its members a struct of their
		// fields, which `Flow`, a level of another type, hands made of its own. `Screen`'s configuration has no field of
		// `flowBuilder`, so the `Flow` a `Screen` builds is entered left out: the struct it hands is `nil` in every field, and
		// the `Peer`s that `Screen`s beneath it rebind are made with no override, a new `Stamp` each, as 2.4.5's walk makes
		// them beneath the edge left out, never from the empty configuration `Flow` was entered with, whose `stamp` is made once.
		let fixture = [
			"Stamp.swift": """
			public final class Stamp {
			    public init() {}
			}
			""",
			"Flow.swift": """
			@Instantiable
			public final class Flow: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, peerBuilder: Instantiator<Peer>, hubBuilder: Instantiator<Hub>, stamp: Stamp = Stamp()) {
			        self.screenBuilder = screenBuilder
			        self.peerBuilder = peerBuilder
			        self.hubBuilder = hubBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    @Instantiated let peerBuilder: Instantiator<Peer>
			    @Instantiated let hubBuilder: Instantiator<Hub>
			    let stamp: Stamp
			}
			""",
			"Peer.swift": """
			@Instantiable
			public final class Peer: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, stamp: Stamp = Stamp()) {
			        self.screenBuilder = screenBuilder
			        self.stamp = stamp
			    }
			    @Received let screenBuilder: Instantiator<Screen>
			    let stamp: Stamp
			}
			""",
			"Hub.swift": """
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, peerBuilder: Instantiator<Peer>, flowBuilder: Instantiator<Flow>, stamp: Stamp = Stamp()) {
			        self.screenBuilder = screenBuilder
			        self.peerBuilder = peerBuilder
			        self.flowBuilder = flowBuilder
			        self.stamp = stamp
			    }
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    @Instantiated let peerBuilder: Instantiator<Peer>
			    @Instantiated let flowBuilder: Instantiator<Flow>
			    let stamp: Stamp
			}
			""",
			"Screen.swift": """
			@Instantiable
			public final class Screen: Instantiable {
			    public init(peerBuilder: Instantiator<Peer>?, flowBuilder: Instantiator<Flow>, stamp: Stamp = Stamp()) {
			        self.peerBuilder = peerBuilder
			        self.flowBuilder = flowBuilder
			        self.stamp = stamp
			    }
			    @Received(onlyIfAvailable: true) let peerBuilder: Instantiator<Peer>?
			    @Instantiated let flowBuilder: Instantiator<Flow>
			    let stamp: Stamp
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords).allSatisfy { $0 })
		#expect(output.mockFiles["Hub+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Hub {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screenBuilder: Screen.SafeDIMockConfiguration = .init(),
		            peerBuilder: Peer.SafeDIMockConfiguration = .init(),
		            flowBuilder: Flow.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                peerBuilder: peerBuilder,
		                flowBuilder: flowBuilder
		            )
		        }

		        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }
		        var peerBuilder: Peer.SafeDIMockConfiguration { __safeDI_storage.peerBuilder }
		        var flowBuilder: Flow.SafeDIMockConfiguration { __safeDI_storage.flowBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: Screen.SafeDIMockConfiguration,
		                peerBuilder: Peer.SafeDIMockConfiguration,
		                flowBuilder: Flow.SafeDIMockConfiguration
		            ) {
		                self.screenBuilder = screenBuilder
		                self.peerBuilder = peerBuilder
		                self.flowBuilder = flowBuilder
		            }

		            let screenBuilder: Screen.SafeDIMockConfiguration
		            let peerBuilder: Peer.SafeDIMockConfiguration
		            let flowBuilder: Flow.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        stamp: Stamp = Stamp(),
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Hub {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_Hub_LoopOverrides {
		            let screenBuilder: Screen.SafeDIMockConfiguration?
		            let peerBuilder: Peer.SafeDIMockConfiguration?
		        }
		        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Screen {
		            let peerBuilder = Instantiator<Peer> { __safeDI_peerBuilder(__safeDI_entered: __safeDI_Hub_loopConfiguration.peerBuilder.map { __safeDI_Entered(configuration: (), top: __safeDI_entered.top).passing($0) } ?? __safeDI_Entered(configuration: (), top: __safeDI_entered.top).leavingOut.passing(Peer.SafeDIMockConfiguration()), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            let flowBuilder = Instantiator<Flow> { __safeDI_flowBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Flow.SafeDIMockConfiguration())) }
		            return if __safeDI_entered.isLeftOut { Screen(peerBuilder: peerBuilder, flowBuilder: flowBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(peerBuilder, flowBuilder, __safeDI_entered.configuration.stamp) } else { Screen(peerBuilder: peerBuilder, flowBuilder: flowBuilder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_flowBuilder(__safeDI_entered: __safeDI_Entered<Flow.SafeDIMockConfiguration>) -> Flow {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? Screen.SafeDIMockConfiguration() : __safeDI_entered.configuration.screenBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides(screenBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.screenBuilder, peerBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.peerBuilder)) }
		            let peerBuilder = Instantiator<Peer> { __safeDI_peerBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? Peer.SafeDIMockConfiguration() : __safeDI_entered.configuration.peerBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides(screenBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.screenBuilder, peerBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.peerBuilder)) }
		            let hubBuilder = Instantiator<Hub> { __safeDI_hubBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.isLeftOut ? Hub.SafeDIMockConfiguration() : __safeDI_entered.configuration.hubBuilder)) }
		            return if __safeDI_entered.isLeftOut { Flow(screenBuilder: screenBuilder, peerBuilder: peerBuilder, hubBuilder: hubBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder, peerBuilder, hubBuilder, __safeDI_entered.configuration.stamp) } else { Flow(screenBuilder: screenBuilder, peerBuilder: peerBuilder, hubBuilder: hubBuilder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_peerBuilder(__safeDI_entered: __safeDI_Entered<Peer.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Peer {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_Hub_loopConfiguration.screenBuilder.map { __safeDI_Entered(configuration: (), top: __safeDI_entered.top).entering(0, $0) } ?? __safeDI_Entered(configuration: (), top: __safeDI_entered.top).leavingOut.entering(0, Screen.SafeDIMockConfiguration()), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Peer(screenBuilder: screenBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder, __safeDI_entered.configuration.stamp) } else { Peer(screenBuilder: screenBuilder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        func __safeDI_hubBuilder(__safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>) -> Hub {
		            let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.isLeftOut ? Screen.SafeDIMockConfiguration() : __safeDI_entered.configuration.screenBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides(screenBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.screenBuilder, peerBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.peerBuilder)) }
		            let peerBuilder = Instantiator<Peer> { __safeDI_peerBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? Peer.SafeDIMockConfiguration() : __safeDI_entered.configuration.peerBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides(screenBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.screenBuilder, peerBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.peerBuilder)) }
		            let flowBuilder = Instantiator<Flow> { __safeDI_flowBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Flow.SafeDIMockConfiguration())) }
		            return if __safeDI_entered.isLeftOut { Hub(screenBuilder: screenBuilder, peerBuilder: peerBuilder, flowBuilder: flowBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(screenBuilder, peerBuilder, flowBuilder, __safeDI_entered.configuration.stamp) } else { Hub(screenBuilder: screenBuilder, peerBuilder: peerBuilder, flowBuilder: flowBuilder, stamp: __safeDI_entered.configuration.stamp) }
		        }
		        let screenBuilder = Instantiator<Screen> { __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.screenBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides(screenBuilder: safeDIOverrides.screenBuilder, peerBuilder: safeDIOverrides.peerBuilder)) }
		        let peerBuilder = Instantiator<Peer> { __safeDI_peerBuilder(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.peerBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides(screenBuilder: safeDIOverrides.screenBuilder, peerBuilder: safeDIOverrides.peerBuilder)) }
		        let flowBuilder = Instantiator<Flow> { __safeDI_flowBuilder(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.flowBuilder)) }
		        return Hub(screenBuilder: screenBuilder, peerBuilder: peerBuilder, flowBuilder: flowBuilder, stamp: stamp)
		    }
		}
		#endif

		#if DEBUG
		extension Hub {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screenBuilder: Screen.SafeDIMockConfiguration = .init(),
		            peerBuilder: Peer.SafeDIMockConfiguration = .init(),
		            stamp: Stamp = Stamp(),
		            _ safeDIBuilder: ((Instantiator<Screen>, Instantiator<Peer>, Instantiator<Flow>, Stamp) -> Hub)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screenBuilder: screenBuilder,
		                peerBuilder: peerBuilder,
		                stamp: stamp,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screenBuilder: Screen.SafeDIMockConfiguration { __safeDI_storage.screenBuilder }
		        var peerBuilder: Peer.SafeDIMockConfiguration { __safeDI_storage.peerBuilder }
		        var stamp: Stamp { __safeDI_storage.stamp }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Screen>, Instantiator<Peer>, Instantiator<Flow>, Stamp) -> Hub)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screenBuilder: Screen.SafeDIMockConfiguration,
		                peerBuilder: Peer.SafeDIMockConfiguration,
		                stamp: Stamp,
		                safeDIBuilder: ((Instantiator<Screen>, Instantiator<Peer>, Instantiator<Flow>, Stamp) -> Hub)?
		            ) {
		                self.screenBuilder = screenBuilder
		                self.peerBuilder = peerBuilder
		                self.stamp = stamp
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screenBuilder: Screen.SafeDIMockConfiguration
		            let peerBuilder: Peer.SafeDIMockConfiguration
		            let stamp: Stamp
		            let safeDIBuilder: ((Instantiator<Screen>, Instantiator<Peer>, Instantiator<Flow>, Stamp) -> Hub)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Hub+SafeDIMock.swift"] ?? "")")
		let leftOutFlow = "Hub.mock().screenBuilder.instantiate().flowBuilder.instantiate()"
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "whether screen's peer reads the root's override", expression: "{ let given = Stamp(); return Hub.mock(safeDIOverrides: .init(peerBuilder: .init(stamp: given))).screenBuilder.instantiate().peerBuilder?.instantiate().stamp === given }()"),
				DifferentialValueProbe(name: "whether peers rebound beneath a screen's flow share a stamp", expression: "{ let peerBuilder = \(leftOutFlow).screenBuilder.instantiate().peerBuilder!; return peerBuilder.instantiate().stamp === peerBuilder.instantiate().stamp }()"),
				DifferentialValueProbe(name: "whether peers rebound beneath a screen's flow's peer share a stamp", expression: "{ let peerBuilder = \(leftOutFlow).peerBuilder.instantiate().screenBuilder.instantiate().peerBuilder!; return peerBuilder.instantiate().stamp === peerBuilder.instantiate().stamp }()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// The message of each error generating the mixed `Sendable` cycle of
	/// `mock_refusesRootItsWorldDoesNotName_whenTypeOfMixedSendableCycleCallsPublicMockThatFillsBuilder`, after its location,
	/// with `Root` and `B` receiving `items: Instantiator<Value>` where `receivingItems` holds.
	private mutating func errorMessagesOfMixedSendableCycleCallingPublicMock(receivingItems: Bool) async -> [String] {
		let rootItems = receivingItems ? (parameter: ", items: Instantiator<Value>", assignment: "\n        self.items = items", declaration: "\n    @Received let items: Instantiator<Value>") : (parameter: "", assignment: "", declaration: "")
		let modules = [
			ModuleFixture(name: "Lib", packageName: "Lib", swiftFileContentByFilePath: [
				"LibTypes.swift": """
				import SafeDI

				public protocol PlugApi: Sendable {}

				@Instantiable(generateMock: .public)
				public final class Plug: Instantiable, Sendable {
				    init(plugApi: any PlugApi) {
				        self.plugApi = plugApi
				    }

				    @Instantiated let plugApi: any PlugApi
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Lib
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [PlugApi.self])
				public final class PlugImpl: Instantiable, PlugApi, Sendable {
				    public init() {}
				}

				@Instantiable
				public final class Value: Instantiable {
				    public init() {}
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(aBuilder: Instantiator<A>, sBuilder: Instantiator<S>\(rootItems.parameter)) {
				        self.aBuilder = aBuilder
				        self.sBuilder = sBuilder\(rootItems.assignment)
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let sBuilder: Instantiator<S>\(rootItems.declaration)
				}

				@Instantiable
				public final class A: Instantiable {
				    public init(sBuilder: Instantiator<S>, plug: Plug) {
				        self.sBuilder = sBuilder
				        self.plug = plug
				    }

				    @Instantiated let sBuilder: Instantiator<S>
				    @Instantiated let plug: Plug
				}

				@Instantiable
				public final class S: Instantiable {
				    public init(aBuilder: Instantiator<A>, bBuilder: SendableInstantiator<B>) {
				        self.aBuilder = aBuilder
				        self.bBuilder = bBuilder
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let bBuilder: SendableInstantiator<B>
				}

				@Instantiable
				public final class B: Instantiable {
				    public init(sBuilder: Instantiator<S>\(rootItems.parameter)) {
				        self.sBuilder = sBuilder\(rootItems.assignment)
				    }

				    @Instantiated let sBuilder: Instantiator<S>\(rootItems.declaration)
				}
				""",
			], dependencies: ["Lib"]),
		]
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
			return []
		} catch {
			return "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
	}

	/// The graph of a type `A` and a type `S` on a cycle passing no `Sendable` wrapper, beside `S`'s cycle through `B`'s
	/// `SendableInstantiator`, where `A` instantiates only if available a `Token` nothing fulfills. The mock root builds the
	/// types named in `rootChildren`, in that order, and `S` builds a chain of `chainLength` types whose last builds `A`.
	private static func mixedSendableCycleFixture(rootChildren: [String], chainLength: Int = 0) -> [String: String] {
		func builder(_ type: String) -> String {
			let label = type.prefix(1).lowercased() + type.dropFirst() + "Builder"
			let wrapper = type == "B" ? "SendableInstantiator" : "Instantiator"
			return "\(label): \(wrapper)<\(type)>"
		}
		func declaration(_ type: String, generateMock: Bool = false, children: [String], extraParameters: [String] = [], extraDeclarations: [String] = []) -> String {
			let parameters = (children.map(builder) + extraParameters).joined(separator: ", ")
			let assignments = (children.map { builder($0).components(separatedBy: ":")[0] } + extraParameters.map { $0.components(separatedBy: ":")[0] })
				.map { "        self.\($0) = \($0)" }
				.joined(separator: "\n")
			let properties = (children.map { "    @Instantiated let \(builder($0))" } + extraDeclarations).joined(separator: "\n")
			return """
			@Instantiable\(generateMock ? "(generateMock: true)" : "")
			public final class \(type): Instantiable {
			    public init(\(parameters)) {
			\(assignments)
			    }
			\(properties)
			}
			"""
		}
		let chain = (0..<chainLength).map { "C\($0 + 1)" }
		var fixture = [
			"Token.swift": "public final class Token {}",
			"Root.swift": declaration("Root", generateMock: true, children: rootChildren),
			"A.swift": declaration("A", children: ["S"], extraParameters: ["token: Token?"], extraDeclarations: ["    @Instantiated(onlyIfAvailable: true) let token: Token?"]),
			"S.swift": declaration("S", children: ["A", "B"] + chain.prefix(1)),
			"B.swift": declaration("B", children: ["S"]),
		]
		for (index, type) in chain.enumerated() {
			fixture["\(type).swift"] = declaration(type, children: [index + 1 < chain.count ? chain[index + 1] : "A"])
		}
		return fixture
	}

	private static func permutations(of elements: [String]) -> [[String]] {
		guard elements.count > 1 else { return [elements] }
		var result = [[String]]()
		for (index, element) in elements.enumerated() {
			var rest = elements
			rest.remove(at: index)
			for tail in permutations(of: rest) {
				result.append([element] + tail)
			}
		}
		return result
	}

	/// The graph of `mock_handsOverrideOfUnavailableDependencyToEveryTypeBuiltOutsideSendableFunction_whenWorldCannotTellWhetherPathBuildsTypeOutsideOne`,
	/// whose `Token` carries a marker.
	private static let mixedSendableCycleReadingOverrideFixture = [
		"Token.swift": """
		public final class Token {
		    public init(marker: String) { self.marker = marker }
		    public let marker: String
		}
		""",
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(bBuilder: Instantiator<B>, dBuilder: Instantiator<D>) { self.bBuilder = bBuilder; self.dBuilder = dBuilder; }
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let dBuilder: Instantiator<D>
		}
		""",
		"A.swift": """
		@Instantiable
		public final class A: Instantiable {
		    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder; }
		    @Instantiated let bBuilder: Instantiator<B>
		}
		""",
		"B.swift": """
		@Instantiable
		public final class B: Instantiable {
		    public init(dBuilder: SendableInstantiator<D>) { self.dBuilder = dBuilder; }
		    @Instantiated let dBuilder: SendableInstantiator<D>
		}
		""",
		"C.swift": """
		@Instantiable
		public final class C: Instantiable {
		    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>, dBuilder: Instantiator<D>, token: Token?) { self.aBuilder = aBuilder; self.bBuilder = bBuilder; self.cBuilder = cBuilder; self.dBuilder = dBuilder; self.token = token; }
		    @Instantiated let aBuilder: Instantiator<A>
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let cBuilder: Instantiator<C>
		    @Instantiated let dBuilder: Instantiator<D>
		    @Instantiated(onlyIfAvailable: true) let token: Token?
		}
		""",
		"D.swift": """
		@Instantiable
		public final class D: Instantiable {
		    public init(bBuilder: SendableInstantiator<B>, cBuilder: Instantiator<C>) { self.bBuilder = bBuilder; self.cBuilder = cBuilder; }
		    @Instantiated let bBuilder: SendableInstantiator<B>
		    @Instantiated let cBuilder: Instantiator<C>
		}
		""",
	]

	/// The graph of `mock_readsOverrideOnlyOutsideSendableFunctions_whenRootBuildsTypeThatFunctionDecoratedForItsCallsBuildsToo`.
	private static let rootBuildsTypeLayoutBuildsInSendableFunctionFixture = [
		"Token.swift": """
		public final class Token {}
		""",
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) { self.aBuilder = aBuilder; self.bBuilder = bBuilder; self.cBuilder = cBuilder; }
		    @Instantiated let aBuilder: Instantiator<A>
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let cBuilder: Instantiator<C>
		}
		""",
		"A.swift": """
		@Instantiable
		public final class A: Instantiable {
		    public init(eBuilder: Instantiator<E>) { self.eBuilder = eBuilder; }
		    @Instantiated let eBuilder: Instantiator<E>
		}
		""",
		"B.swift": """
		@Instantiable
		public final class B: Instantiable {
		    public init(token: Token?) { self.token = token; }
		    @Instantiated(onlyIfAvailable: true) let token: Token?
		}
		""",
		"C.swift": """
		@Instantiable
		public final class C: Instantiable {
		    public init(aBuilder: Instantiator<A>, dBuilder: Instantiator<D>) { self.aBuilder = aBuilder; self.dBuilder = dBuilder; }
		    @Instantiated let aBuilder: Instantiator<A>
		    @Instantiated let dBuilder: Instantiator<D>
		}
		""",
		"D.swift": """
		@Instantiable
		public final class D: Instantiable {
		    public init(bBuilder: Instantiator<B>, eBuilder: SendableInstantiator<E>) { self.bBuilder = bBuilder; self.eBuilder = eBuilder; }
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let eBuilder: SendableInstantiator<E>
		}
		""",
		"E.swift": """
		@Instantiable
		public final class E: Instantiable {
		    public init(bBuilder: SendableInstantiator<B>, cBuilder: Instantiator<C>) { self.bBuilder = bBuilder; self.cBuilder = cBuilder; }
		    @Instantiated let bBuilder: SendableInstantiator<B>
		    @Instantiated let cBuilder: Instantiator<C>
		}
		""",
	]

	/// The graph of
	/// `mock_readsOverrideOnlyOutsideSendableFunctions_whenRootBuildsTypeThatFunctionDecoratedForItsCallsBuildsTooBeforeCycle`.
	private static var rootBuildsTypeBeforeCycleLayoutBuildsInSendableFunctionFixture: [String: String] {
		var fixture = rootBuildsTypeLayoutBuildsInSendableFunctionFixture
		fixture["Root.swift"] = """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(cBuilder: Instantiator<C>, bBuilder: Instantiator<B>, aBuilder: Instantiator<A>) { self.cBuilder = cBuilder; self.bBuilder = bBuilder; self.aBuilder = aBuilder; }
		    @Instantiated let cBuilder: Instantiator<C>
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let aBuilder: Instantiator<A>
		}
		"""
		return fixture
	}

	/// The graph of
	/// `mock_readsOverrideOnlyOutsideSendableFunctions_whenRootReachesTypeOutsideSendableFunctionsBeforeCycleBuildsItInside`.
	private static let typeRootReachesOutsideSendableFunctionFirstFixture = [
		"Token.swift": """
		public final class Token {}
		""",
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(dBuilder: Instantiator<D>, bBuilder: Instantiator<B>) { self.dBuilder = dBuilder; self.bBuilder = bBuilder; }
		    @Instantiated let dBuilder: Instantiator<D>
		    @Instantiated let bBuilder: Instantiator<B>
		}
		""",
		"A.swift": """
		@Instantiable
		public final class A: Instantiable {
		    public init(token: Token?) { self.token = token; }
		    @Instantiated(onlyIfAvailable: true) let token: Token?
		}
		""",
		"B.swift": """
		@Instantiable
		public final class B: Instantiable {
		    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: SendableInstantiator<C>, eBuilder: SendableInstantiator<E>) { self.aBuilder = aBuilder; self.bBuilder = bBuilder; self.cBuilder = cBuilder; self.eBuilder = eBuilder; }
		    @Instantiated let aBuilder: Instantiator<A>
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let cBuilder: SendableInstantiator<C>
		    @Instantiated let eBuilder: SendableInstantiator<E>
		}
		""",
		"C.swift": """
		@Instantiable
		public final class C: Instantiable {
		    public init(bBuilder: SendableInstantiator<B>, eBuilder: Instantiator<E>) { self.bBuilder = bBuilder; self.eBuilder = eBuilder; }
		    @Instantiated let bBuilder: SendableInstantiator<B>
		    @Instantiated let eBuilder: Instantiator<E>
		}
		""",
		"D.swift": """
		@Instantiable
		public final class D: Instantiable {
		    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, cBuilder: Instantiator<C>) { self.aBuilder = aBuilder; self.bBuilder = bBuilder; self.cBuilder = cBuilder; }
		    @Instantiated let aBuilder: Instantiator<A>
		    @Instantiated let bBuilder: Instantiator<B>
		    @Instantiated let cBuilder: Instantiator<C>
		}
		""",
		"E.swift": """
		@Instantiable
		public final class E: Instantiable {
		    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder; }
		    @Instantiated let bBuilder: Instantiator<B>
		}
		""",
	]

	/// A loop of `@Sendable` builders whose home is the mock root `Hub`: `Panel` receives `badgeBuilder`, which the root
	/// builds and whose `Badge` receives `panelBuilder` only if available, and `Hub` is built again beneath `Card`'s erased
	/// builder of `Panel`. A closer beneath the loop hands on the struct of the loop's overrides the root binds, which carries
	/// to the loop function, and the root binds `Badge`'s override local and the struct before `Panel`'s function, which
	/// reaches `Badge`'s: the records lay the root out.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenSendableLoopMemberReceivesBuilderOfTypeReceivingItOnlyIfAvailable() async throws {
		let fixture = [
			"Hub.swift": """
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable, Sendable {
			    public init(panelBuilder: SendableInstantiator<Panel>, cardBuilder: SendableInstantiator<Card>, card: Card?) {
			        self.panelBuilder = panelBuilder
			        self.cardBuilder = cardBuilder
			        self.card = card
			    }
			    @Instantiated let panelBuilder: SendableInstantiator<Panel>
			    @Instantiated let cardBuilder: SendableInstantiator<Card>
			    @Received(onlyIfAvailable: true) let card: Card?
			}
			""",
			"Panel.swift": """
			@Instantiable
			public final class Panel: Instantiable, Sendable {
			    public init(hubBuilder: SendableInstantiator<Hub>, badgeBuilder: SendableInstantiator<Badge>) {
			        self.hubBuilder = hubBuilder
			        self.badgeBuilder = badgeBuilder
			    }
			    @Instantiated let hubBuilder: SendableInstantiator<Hub>
			    @Received let badgeBuilder: SendableInstantiator<Badge>
			}

			public final class AnyPanel: Sendable {
			    public init(_ value: Panel) {
			        self.value = value
			    }
			    public let value: Panel
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable, Sendable {
			    public init(panelBuilder: SendableInstantiator<Panel>?) {
			        self.panelBuilder = panelBuilder
			    }
			    @Received(onlyIfAvailable: true) let panelBuilder: SendableInstantiator<Panel>?
			}
			""",
			"Card.swift": """
			@Instantiable
			public final class Card: Instantiable, Sendable {
			    public init(card: SendableLazilyInstantiated<Card>, anyPanelBuilder: SendableErasedInstantiator<(), AnyPanel>) {
			        self.card = card
			        self.anyPanelBuilder = anyPanelBuilder
			    }
			    @Forwarded let card: SendableLazilyInstantiated<Card>
			    @Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true) let anyPanelBuilder: SendableErasedInstantiator<(), AnyPanel>
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Hub+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Hub {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            badgeBuilder: (@Sendable (SendableInstantiator<Panel>?) -> Badge)? = nil,
		            cardBuilder: Card.SafeDIMockConfiguration = .init(),
		            card: Card? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panelBuilder: panelBuilder,
		                badgeBuilder: badgeBuilder,
		                cardBuilder: cardBuilder
		            )
		            self.card = card
		        }

		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        var badgeBuilder: (@Sendable (SendableInstantiator<Panel>?) -> Badge)? { __safeDI_storage.badgeBuilder }
		        var cardBuilder: Card.SafeDIMockConfiguration { __safeDI_storage.cardBuilder }
		        let card: Card?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                badgeBuilder: (@Sendable (SendableInstantiator<Panel>?) -> Badge)?,
		                cardBuilder: Card.SafeDIMockConfiguration
		            ) {
		                self.panelBuilder = panelBuilder
		                self.badgeBuilder = badgeBuilder
		                self.cardBuilder = cardBuilder
		            }

		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let badgeBuilder: (@Sendable (SendableInstantiator<Panel>?) -> Badge)?
		            let cardBuilder: Card.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Hub {
		        let card: Card? = safeDIOverrides.card
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            var isLeftOut = false
		            var leavingOut: __safeDI_Entered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: place.isLeftOut && isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func enteringFieldFirst<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, ownFieldLeftOut: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: place.isLeftOut && isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                let leftOut = ownFieldLeftOut || self.isLeftOut
		                if leftOut, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: !leftOut, configured: __safeDI_Configured(configuration: configuration), isLeftOut: leftOut, above: top), isLeftOut: leftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_Hub_LoopOverrides: Sendable {
		            let panelBuilder: Panel.SafeDIMockConfiguration
		        }
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        let __safeDI_badgeBuilder__safeDIBuilder = safeDIOverrides.badgeBuilder
		        let __safeDI_Hub_loopConfiguration = __safeDI_Hub_LoopOverrides(panelBuilder: __safeDI_panelBuilder__overrides)
		        @Sendable nonisolated func __safeDI_panelBuilder_received(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Panel {
		            __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered, __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Panel {
		            let badgeBuilder = SendableInstantiator<Badge> {
		                __safeDI_badgeBuilder_received(__safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		            }
		            let hubBuilder = SendableInstantiator<Hub> { __safeDI_hubBuilder(badgeBuilder: badgeBuilder, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Hub.SafeDIMockConfiguration() : __safeDI_entered.configuration.hubBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(hubBuilder, badgeBuilder) } else { Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_hubBuilder(badgeBuilder: SendableInstantiator<Badge>, __safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Hub {
		            let panelBuilder = SendableInstantiator<Panel> {
		                __safeDI_panelBuilder_received(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(0, Panel.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		            }
		            let cardBuilder = SendableInstantiator<Card> { __safeDI_cardBuilder(card: $0, badgeBuilder: badgeBuilder, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, Card.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, cardBuilder, card) } else { Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card) }
		        }
		        @Sendable nonisolated func __safeDI_badgeBuilder(__safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Badge {
		            let panelBuilder = SendableInstantiator<Panel> {
		                __safeDI_panelBuilder_received(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_Hub_loopConfiguration.panelBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		            }
		            return if let safeDIBuilder = __safeDI_badgeBuilder__safeDIBuilder { safeDIBuilder(panelBuilder) } else { Badge(panelBuilder: panelBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_badgeBuilder_received(__safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Badge {
		            __safeDI_badgeBuilder(__safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		        }
		        @Sendable nonisolated func __safeDI_cardBuilder(card: SendableLazilyInstantiated<Card>, badgeBuilder: SendableInstantiator<Badge>, __safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Card {
		            let anyPanelBuilder = SendableErasedInstantiator<(), AnyPanel> { __safeDI_anyPanelBuilder(badgeBuilder: badgeBuilder, card: card, __safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.isLeftOut ? Panel.SafeDIMockConfiguration() : __safeDI_entered.configuration.anyPanelBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Card(card: card, anyPanelBuilder: anyPanelBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(card, anyPanelBuilder) } else { Card(card: card, anyPanelBuilder: anyPanelBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_anyPanelBuilder(badgeBuilder: SendableInstantiator<Badge>, card: SendableLazilyInstantiated<Card>, __safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> AnyPanel {
		            let hubBuilder = SendableInstantiator<Hub> { __safeDI_hubBuilder_(card: card, badgeBuilder: badgeBuilder, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Hub.SafeDIMockConfiguration() : __safeDI_entered.configuration.hubBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { AnyPanel(Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder)) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyPanel(safeDIBuilder(hubBuilder, badgeBuilder)) } else { AnyPanel(Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder)) }
		        }
		        @Sendable nonisolated func __safeDI_hubBuilder_(card: SendableLazilyInstantiated<Card>, badgeBuilder: SendableInstantiator<Badge>, __safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Hub {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder_(badgeBuilder: badgeBuilder, card: card, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(0, Panel.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            let cardBuilder = SendableInstantiator<Card> { __safeDI_cardBuilder(card: $0, badgeBuilder: badgeBuilder, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, Card.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card.instance) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, cardBuilder, card.instance) } else { Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card.instance) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder_(badgeBuilder: SendableInstantiator<Badge>, card: SendableLazilyInstantiated<Card>, __safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Panel {
		            let hubBuilder = SendableInstantiator<Hub> { __safeDI_hubBuilder_(card: card, badgeBuilder: badgeBuilder, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Hub.SafeDIMockConfiguration() : __safeDI_entered.configuration.hubBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(hubBuilder, badgeBuilder) } else { Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder) }
		        }
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder_received(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_panelBuilder__overrides), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		        }
		        let badgeBuilder = SendableInstantiator<Badge> {
		            __safeDI_badgeBuilder_received(__safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		        }
		        let __safeDI_cardBuilder__overrides = safeDIOverrides.cardBuilder
		        @Sendable nonisolated func __safeDI_cardBuilder_(card: SendableLazilyInstantiated<Card>, __safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Card {
		            let anyPanelBuilder = SendableErasedInstantiator<(), AnyPanel> { __safeDI_anyPanelBuilder_(card: card, __safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.isLeftOut ? Panel.SafeDIMockConfiguration() : __safeDI_entered.configuration.anyPanelBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Card(card: card, anyPanelBuilder: anyPanelBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(card, anyPanelBuilder) } else { Card(card: card, anyPanelBuilder: anyPanelBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_anyPanelBuilder_(card: SendableLazilyInstantiated<Card>, __safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> AnyPanel {
		            let hubBuilder = SendableInstantiator<Hub> { __safeDI_hubBuilder__(card: card, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Hub.SafeDIMockConfiguration() : __safeDI_entered.configuration.hubBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { AnyPanel(Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder)) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyPanel(safeDIBuilder(hubBuilder, badgeBuilder)) } else { AnyPanel(Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder)) }
		        }
		        @Sendable nonisolated func __safeDI_hubBuilder__(card: SendableLazilyInstantiated<Card>, __safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Hub {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder_(badgeBuilder: badgeBuilder, card: card, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(0, Panel.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            let cardBuilder = SendableInstantiator<Card> { __safeDI_cardBuilder_(card: $0, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, Card.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card.instance) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, cardBuilder, card.instance) } else { Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card.instance) }
		        }
		        let cardBuilder = SendableInstantiator<Card> { __safeDI_cardBuilder_(card: $0, __safeDI_entered: __safeDI_entered.enteringFieldFirst(2, __safeDI_cardBuilder__overrides), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		        return Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card)
		    }
		}
		#endif

		#if DEBUG
		extension Hub {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, SendableInstantiator<Card>, Card?) -> Hub)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, SendableInstantiator<Card>, Card?) -> Hub)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, SendableInstantiator<Card>, Card?) -> Hub)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, SendableInstantiator<Card>, Card?) -> Hub)?
		        }
		    }
		}
		#endif
		""")
	}

	/// The loop of `mock_laysOutLoopFromNodeRecords_whenSendableLoopMemberReceivesBuilderOfTypeReceivingItOnlyIfAvailable`:
	/// its values, overrides of the loop's members and of `Badge` included, equal the walk's.
	@Test
	mutating func mock_buildsTheWalksValues_whenSendableLoopMemberReceivesBuilderOfTypeReceivingItOnlyIfAvailable() async throws {
		let fixture = [
			"Hub.swift": """
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable, Sendable {
			    public init(panelBuilder: SendableInstantiator<Panel>, cardBuilder: SendableInstantiator<Card>, card: Card?) {
			        self.panelBuilder = panelBuilder
			        self.cardBuilder = cardBuilder
			        self.card = card
			    }
			    @Instantiated let panelBuilder: SendableInstantiator<Panel>
			    @Instantiated let cardBuilder: SendableInstantiator<Card>
			    @Received(onlyIfAvailable: true) let card: Card?
			}
			""",
			"Panel.swift": """
			@Instantiable
			public final class Panel: Instantiable, Sendable {
			    public init(hubBuilder: SendableInstantiator<Hub>, badgeBuilder: SendableInstantiator<Badge>) {
			        self.hubBuilder = hubBuilder
			        self.badgeBuilder = badgeBuilder
			    }
			    @Instantiated let hubBuilder: SendableInstantiator<Hub>
			    @Received let badgeBuilder: SendableInstantiator<Badge>
			}

			public final class AnyPanel: Sendable {
			    public init(_ value: Panel) {
			        self.value = value
			    }
			    public let value: Panel
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable, Sendable {
			    public init(panelBuilder: SendableInstantiator<Panel>?) {
			        self.panelBuilder = panelBuilder
			    }
			    @Received(onlyIfAvailable: true) let panelBuilder: SendableInstantiator<Panel>?
			}
			""",
			"Card.swift": """
			@Instantiable
			public final class Card: Instantiable, Sendable {
			    public init(card: SendableLazilyInstantiated<Card>, anyPanelBuilder: SendableErasedInstantiator<(), AnyPanel>) {
			        self.card = card
			        self.anyPanelBuilder = anyPanelBuilder
			    }
			    @Forwarded let card: SendableLazilyInstantiated<Card>
			    @Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true) let anyPanelBuilder: SendableErasedInstantiator<(), AnyPanel>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Hub.mock()"),
				DifferentialValueProbe("Hub.mock().panelBuilder.instantiate().badgeBuilder.instantiate().panelBuilder?.instantiate()"),
				DifferentialValueProbe("Hub.mock().panelBuilder.instantiate().hubBuilder.instantiate().panelBuilder.instantiate().badgeBuilder.instantiate()"),
				DifferentialValueProbe(name: "Badge overridden, beneath the loop", expression: "Hub.mock(safeDIOverrides: .init(badgeBuilder: { Badge(panelBuilder: $0) })).panelBuilder.instantiate().hubBuilder.instantiate().panelBuilder.instantiate().badgeBuilder.instantiate()"),
				DifferentialValueProbe(name: "Panel overridden, beneath Badge", expression: "Hub.mock(safeDIOverrides: .init(panelBuilder: .init({ Panel(hubBuilder: $0, badgeBuilder: $1) }))).panelBuilder.instantiate().badgeBuilder.instantiate().panelBuilder?.instantiate().hubBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// The loop of `mock_laysOutLoopFromNodeRecords_whenSendableLoopMemberReceivesBuilderOfTypeReceivingItOnlyIfAvailable`
	/// of plain builders: the root, the loop's home, hands the closer beneath the loop that carries its level its own
	/// overrides, as it hands a member its own, rather than a level its body takes none of: the records lay the root out.
	@Test
	mutating func mock_laysOutLoopFromNodeRecords_whenLoopMemberReceivesBuilderOfTypeReceivingItOnlyIfAvailable() async throws {
		let fixture = [
			"Hub.swift": """
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable {
			    public init(panelBuilder: Instantiator<Panel>, cardBuilder: Instantiator<Card>, card: Card?) {
			        self.panelBuilder = panelBuilder
			        self.cardBuilder = cardBuilder
			        self.card = card
			    }
			    @Instantiated let panelBuilder: Instantiator<Panel>
			    @Instantiated let cardBuilder: Instantiator<Card>
			    @Received(onlyIfAvailable: true) let card: Card?
			}
			""",
			"Panel.swift": """
			@Instantiable
			public final class Panel: Instantiable {
			    public init(hubBuilder: Instantiator<Hub>, badgeBuilder: Instantiator<Badge>) {
			        self.hubBuilder = hubBuilder
			        self.badgeBuilder = badgeBuilder
			    }
			    @Instantiated let hubBuilder: Instantiator<Hub>
			    @Received let badgeBuilder: Instantiator<Badge>
			}

			public final class AnyPanel {
			    public init(_ value: Panel) {
			        self.value = value
			    }
			    public let value: Panel
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable {
			    public init(panelBuilder: Instantiator<Panel>?) {
			        self.panelBuilder = panelBuilder
			    }
			    @Received(onlyIfAvailable: true) let panelBuilder: Instantiator<Panel>?
			}
			""",
			"Card.swift": """
			@Instantiable
			public final class Card: Instantiable {
			    public init(card: LazilyInstantiated<Card>, anyPanelBuilder: ErasedInstantiator<(), AnyPanel>) {
			        self.card = card
			        self.anyPanelBuilder = anyPanelBuilder
			    }
			    @Forwarded let card: LazilyInstantiated<Card>
			    @Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true) let anyPanelBuilder: ErasedInstantiator<(), AnyPanel>
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Hub+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Hub {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
		            badgeBuilder: ((Instantiator<Panel>?) -> Badge)? = nil,
		            cardBuilder: Card.SafeDIMockConfiguration = .init(),
		            card: Card? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panelBuilder: panelBuilder,
		                badgeBuilder: badgeBuilder,
		                cardBuilder: cardBuilder
		            )
		            self.card = card
		        }

		        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
		        var badgeBuilder: ((Instantiator<Panel>?) -> Badge)? { __safeDI_storage.badgeBuilder }
		        var cardBuilder: Card.SafeDIMockConfiguration { __safeDI_storage.cardBuilder }
		        let card: Card?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panelBuilder: Panel.SafeDIMockConfiguration,
		                badgeBuilder: ((Instantiator<Panel>?) -> Badge)?,
		                cardBuilder: Card.SafeDIMockConfiguration
		            ) {
		                self.panelBuilder = panelBuilder
		                self.badgeBuilder = badgeBuilder
		                self.cardBuilder = cardBuilder
		            }

		            let panelBuilder: Panel.SafeDIMockConfiguration
		            let badgeBuilder: ((Instantiator<Panel>?) -> Badge)?
		            let cardBuilder: Card.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Hub {
		        let card: Card? = safeDIOverrides.card
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_panelBuilder_received(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: SafeDIOverrides) -> Panel {
		            __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered, __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		        }
		        func __safeDI_panelBuilder(__safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: SafeDIOverrides) -> Panel {
		            let badgeBuilder = Instantiator<Badge> {
		                __safeDI_badgeBuilder_received(__safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		            }
		            let hubBuilder = Instantiator<Hub> { __safeDI_hubBuilder(badgeBuilder: badgeBuilder, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Hub.SafeDIMockConfiguration() : __safeDI_entered.configuration.hubBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(hubBuilder, badgeBuilder) } else { Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder) }
		        }
		        func __safeDI_hubBuilder(badgeBuilder: Instantiator<Badge>, __safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: SafeDIOverrides) -> Hub {
		            let panelBuilder = Instantiator<Panel> {
		                __safeDI_panelBuilder_received(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(0, Panel.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		            }
		            let cardBuilder = Instantiator<Card> { __safeDI_cardBuilder(card: $0, badgeBuilder: badgeBuilder, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, Card.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, cardBuilder, card) } else { Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card) }
		        }
		        func __safeDI_badgeBuilder(__safeDI_Hub_loopConfiguration: SafeDIOverrides) -> Badge {
		            let panelBuilder = Instantiator<Panel> {
		                __safeDI_panelBuilder_received(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, __safeDI_Hub_loopConfiguration.panelBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		            }
		            return if let safeDIBuilder = safeDIOverrides.badgeBuilder { safeDIBuilder(panelBuilder) } else { Badge(panelBuilder: panelBuilder) }
		        }
		        func __safeDI_badgeBuilder_received(__safeDI_Hub_loopConfiguration: SafeDIOverrides) -> Badge {
		            __safeDI_badgeBuilder(__safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		        }
		        func __safeDI_cardBuilder(card: LazilyInstantiated<Card>, badgeBuilder: Instantiator<Badge>, __safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: SafeDIOverrides) -> Card {
		            let anyPanelBuilder = ErasedInstantiator<(), AnyPanel> { __safeDI_anyPanelBuilder(badgeBuilder: badgeBuilder, card: card, __safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.isLeftOut ? Panel.SafeDIMockConfiguration() : __safeDI_entered.configuration.anyPanelBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Card(card: card, anyPanelBuilder: anyPanelBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(card, anyPanelBuilder) } else { Card(card: card, anyPanelBuilder: anyPanelBuilder) }
		        }
		        func __safeDI_anyPanelBuilder(badgeBuilder: Instantiator<Badge>, card: LazilyInstantiated<Card>, __safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: SafeDIOverrides) -> AnyPanel {
		            let hubBuilder = Instantiator<Hub> { __safeDI_hubBuilder_(card: card, badgeBuilder: badgeBuilder, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Hub.SafeDIMockConfiguration() : __safeDI_entered.configuration.hubBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { AnyPanel(Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder)) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyPanel(safeDIBuilder(hubBuilder, badgeBuilder)) } else { AnyPanel(Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder)) }
		        }
		        func __safeDI_hubBuilder_(card: LazilyInstantiated<Card>, badgeBuilder: Instantiator<Badge>, __safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: SafeDIOverrides) -> Hub {
		            let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder_(badgeBuilder: badgeBuilder, card: card, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(0, Panel.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            let cardBuilder = Instantiator<Card> { __safeDI_cardBuilder(card: $0, badgeBuilder: badgeBuilder, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, Card.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card.instance) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, cardBuilder, card.instance) } else { Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card.instance) }
		        }
		        func __safeDI_panelBuilder_(badgeBuilder: Instantiator<Badge>, card: LazilyInstantiated<Card>, __safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: SafeDIOverrides) -> Panel {
		            let hubBuilder = Instantiator<Hub> { __safeDI_hubBuilder_(card: card, badgeBuilder: badgeBuilder, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Hub.SafeDIMockConfiguration() : __safeDI_entered.configuration.hubBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(hubBuilder, badgeBuilder) } else { Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder) }
		        }
		        let panelBuilder = Instantiator<Panel> {
		            __safeDI_panelBuilder_received(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, safeDIOverrides.panelBuilder), __safeDI_Hub_loopConfiguration: safeDIOverrides)
		        }
		        let badgeBuilder = Instantiator<Badge> {
		            __safeDI_badgeBuilder_received(__safeDI_Hub_loopConfiguration: safeDIOverrides)
		        }
		        func __safeDI_cardBuilder_(card: LazilyInstantiated<Card>, __safeDI_entered: __safeDI_Entered<Card.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: SafeDIOverrides) -> Card {
		            let anyPanelBuilder = ErasedInstantiator<(), AnyPanel> { __safeDI_anyPanelBuilder_(card: card, __safeDI_entered: __safeDI_entered.enteringFieldFirst(3, __safeDI_entered.isLeftOut ? Panel.SafeDIMockConfiguration() : __safeDI_entered.configuration.anyPanelBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Card(card: card, anyPanelBuilder: anyPanelBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(card, anyPanelBuilder) } else { Card(card: card, anyPanelBuilder: anyPanelBuilder) }
		        }
		        func __safeDI_anyPanelBuilder_(card: LazilyInstantiated<Card>, __safeDI_entered: __safeDI_Entered<Panel.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: SafeDIOverrides) -> AnyPanel {
		            let hubBuilder = Instantiator<Hub> { __safeDI_hubBuilder__(card: card, __safeDI_entered: __safeDI_entered.enteringFieldFirst(1, __safeDI_entered.isLeftOut ? Hub.SafeDIMockConfiguration() : __safeDI_entered.configuration.hubBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { AnyPanel(Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder)) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyPanel(safeDIBuilder(hubBuilder, badgeBuilder)) } else { AnyPanel(Panel(hubBuilder: hubBuilder, badgeBuilder: badgeBuilder)) }
		        }
		        func __safeDI_hubBuilder__(card: LazilyInstantiated<Card>, __safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: SafeDIOverrides) -> Hub {
		            let panelBuilder = Instantiator<Panel> { __safeDI_panelBuilder_(badgeBuilder: badgeBuilder, card: card, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(0, Panel.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            let cardBuilder = Instantiator<Card> { __safeDI_cardBuilder_(card: $0, __safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(2, Card.SafeDIMockConfiguration(), ownFieldLeftOut: true), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if __safeDI_entered.isLeftOut { Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card.instance) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder, cardBuilder, card.instance) } else { Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card.instance) }
		        }
		        let cardBuilder = Instantiator<Card> { __safeDI_cardBuilder_(card: $0, __safeDI_entered: __safeDI_entered.enteringFieldFirst(2, safeDIOverrides.cardBuilder), __safeDI_Hub_loopConfiguration: safeDIOverrides) }
		        return Hub(panelBuilder: panelBuilder, cardBuilder: cardBuilder, card: card)
		    }
		}
		#endif

		#if DEBUG
		extension Hub {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Instantiator<Panel>, Instantiator<Card>, Card?) -> Hub)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Panel>, Instantiator<Card>, Card?) -> Hub)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Instantiator<Panel>, Instantiator<Card>, Card?) -> Hub)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Instantiator<Panel>, Instantiator<Card>, Card?) -> Hub)?
		        }
		    }
		}
		#endif
		""")
	}
}
