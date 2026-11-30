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

/// The tasks a dependency tree's scopes generate their code on. A task holds the async frames of its code, about 5 KB
/// each, until the task is released: when every scope's finished task stayed in its generator's cache, and every scope
/// started one, `generate` held about 13 KB for each line it generated, three times 2.2.0's peak memory. The tasks are
/// counted, not the memory, so that the checks are the same on every machine and every run.
struct SafeDIToolCodeTaskTests: ~Copyable {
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
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsNoFinishedCodeTask_whenSeveralRootsBuildTreesOfSeveralLevels() async throws {
		// Two roots, each building four levels of three types, the two deepest through instantiators: 121 scopes each.
		// With the release reverted, the trees hold one task for each scope, 121 each. Node records lay the two seams out
		// without their trees, so the run draws the DOT graph, which reads every tree, to build them.
		let fixture = Self.ternaryTree(depth: 4, beneath: ["FirstRoot", "SecondRoot"], rootDeclarations: [], instantiatesLayer: 3)
		let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
		_ = try await HeldCodeTasks.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: fixture,
				buildSwiftOutputDirectory: true,
				buildDOTFileOutput: true,
				filesToDelete: &filesToDelete,
				// The trees' code is what every other test of their shapes compares; this one counts how it is generated.
				skipCompileVerification: true,
			)
		}
		continuation.finish()
		var heldTaskCounts = [Int]()
		for await heldTaskCount in stream {
			heldTaskCounts.append(heldTaskCount)
		}
		// One count for each root's tree.
		#expect(heldTaskCounts == [0, 0])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_holdsNoFinishedCodeTask_whenRootIsLaidOutFromItsPlan() async throws {
		// Past the limit, a root that reaches a cycle is laid out from the bodies of its plan, with no tree built per
		// path: each body's tree is counted as a root's tree is. `Folder`, built by value and holding an instantiator of
		// its own type, keeps the root from node records (`cycleReentersTypeAsAnotherProperty`), so the plan lays it out.
		let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
		_ = try await RootTreeChoiceObservation.$scopeGeneratorLimitOverride.withValue(0) {
			try await HeldCodeTasks.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(
					swiftFileContent: [
						"""
						@Instantiable(isRoot: true) public final class Root: Instantiable {
						    @Instantiated let screenBuilder: Instantiator<Screen>
						    @Instantiated let folder: Folder
						    public init(screenBuilder: Instantiator<Screen>, folder: Folder) { self.screenBuilder = screenBuilder; self.folder = folder }
						}

						@Instantiable public final class Folder: Instantiable {
						    @Instantiated let subfolderBuilder: Instantiator<Folder>
						    public init(subfolderBuilder: Instantiator<Folder>) { self.subfolderBuilder = subfolderBuilder }
						}

						@Instantiable public final class Screen: Instantiable {
						    @Instantiated let detailBuilder: Instantiator<Detail>
						    public init(detailBuilder: Instantiator<Detail>) { self.detailBuilder = detailBuilder }
						}

						@Instantiable public final class Detail: Instantiable {
						    @Instantiated let screenBuilder: Instantiator<Screen>
						    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
						}
						""",
					],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// The root's code is what the tests of its shape compare; this one counts how it is generated.
					skipCompileVerification: true,
				)
			}
		}
		continuation.finish()
		var heldTaskCounts = [Int]()
		for await heldTaskCount in stream {
			heldTaskCounts.append(heldTaskCount)
		}
		// One count for each body of the plan, at least the root's, and none holds a task.
		#expect(!heldTaskCounts.isEmpty)
		#expect(heldTaskCounts.allSatisfy { $0 == 0 })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesChildrenInTheirDeclarationOrder_whenTheirCodeIsPlannedAtOnce() async throws {
		// The root's six children are planned at once, four in flight at a time, and the larger ones are declared first, so
		// that their tasks tend to finish last. The body writes them in the order the root declares them, on every run,
		// whichever task finishes first.
		let fixture = Self.sixChildrenDeclaredLargestFirst
		for iteration in 0..<20 {
			let output = try await executeSafeDIToolTest(
				swiftFileContent: fixture,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// One compile of the code checks it; every other run checks only the order.
				skipCompileVerification: iteration > 0,
			)
			#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			extension Root {
			    public convenience init() {
			        func __safeDI_child5() -> Child5 {
			            let leaf0 = Leaf0()
			            let leaf1 = Leaf1()
			            let leaf2 = Leaf2()
			            let leaf3 = Leaf3()
			            let leaf4 = Leaf4()
			            let leaf5 = Leaf5()
			            return Child5(leaf0: leaf0, leaf1: leaf1, leaf2: leaf2, leaf3: leaf3, leaf4: leaf4, leaf5: leaf5)
			        }
			        let child5: Child5 = __safeDI_child5()
			        func __safeDI_child2() -> Child2 {
			            let leaf0 = Leaf0()
			            let leaf1 = Leaf1()
			            let leaf2 = Leaf2()
			            return Child2(leaf0: leaf0, leaf1: leaf1, leaf2: leaf2)
			        }
			        let child2: Child2 = __safeDI_child2()
			        func __safeDI_child4() -> Child4 {
			            let leaf0 = Leaf0()
			            let leaf1 = Leaf1()
			            let leaf2 = Leaf2()
			            let leaf3 = Leaf3()
			            let leaf4 = Leaf4()
			            return Child4(leaf0: leaf0, leaf1: leaf1, leaf2: leaf2, leaf3: leaf3, leaf4: leaf4)
			        }
			        let child4: Child4 = __safeDI_child4()
			        func __safeDI_child0() -> Child0 {
			            let leaf0 = Leaf0()
			            return Child0(leaf0: leaf0)
			        }
			        let child0: Child0 = __safeDI_child0()
			        func __safeDI_child3() -> Child3 {
			            let leaf0 = Leaf0()
			            let leaf1 = Leaf1()
			            let leaf2 = Leaf2()
			            let leaf3 = Leaf3()
			            return Child3(leaf0: leaf0, leaf1: leaf1, leaf2: leaf2, leaf3: leaf3)
			        }
			        let child3: Child3 = __safeDI_child3()
			        func __safeDI_child1() -> Child1 {
			            let leaf0 = Leaf0()
			            let leaf1 = Leaf1()
			            return Child1(leaf0: leaf0, leaf1: leaf1)
			        }
			        let child1: Child1 = __safeDI_child1()
			        self.init(child5: child5, child2: child2, child4: child4, child0: child0, child3: child3, child1: child1)
			    }
			}
			""", "Unexpected output on run \(iteration) \(output.dependencyTreeFiles["Root+SafeDI.swift"] ?? "")")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_plansOnlyTheRootsChildrenAtOnce_whenTypeKeyLaysOutTheRoot() async throws {
		// The root's six children are planned at once, at most four in flight. Each child plans its leaves one after another, so only the root's body reports.
		let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
		_ = try await ConcurrentChildCode.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: Self.sixChildrenDeclaredLargestFirst,
				buildSwiftOutputDirectory: true,
				// A root laid out from its node records plans no code task; the DOT graph reads every root's tree, which
				// then writes the code.
				buildDOTFileOutput: true,
				filesToDelete: &filesToDelete,
				// `generate_writesChildrenInTheirDeclarationOrder_whenTheirCodeIsPlannedAtOnce` compiles this tree's code.
				skipCompileVerification: true,
			)
		}
		continuation.finish()
		var childCounts = [Int]()
		for await childCount in stream {
			childCounts.append(childCount)
		}
		#expect(childCounts == [6])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_plansSeamRootsChildrenAtOnce_whenModuleGeneratesSeam() async throws {
		// The seam is a root of its own module's generation, so its body plans its three children at once, as a root of the
		// dependency tree does; each child plans its leaf alone. With the seam's body planning one child after another, no
		// body reports.
		let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
		_ = try await ConcurrentChildCode.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: Self.seamWithThreeChildren,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				moduleMembershipArguments: ["--module-name", "App"],
			)
		}
		continuation.finish()
		var childCounts = [Int]()
		for await childCount in stream {
			childCounts.append(childCount)
		}
		#expect(childCounts == [3])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_plansSeamRootsChildrenOneAfterAnother_whenModuleGeneratesMoreTreesThanBodyPlansAtOnce() async throws {
		// Five seams, one more than a body plans children at once, each planned on a task of its own: each seam's body
		// plans its two children one after another, so no body reports.
		let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
		_ = try await ConcurrentChildCode.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: Self.fiveSeamsOfTwoChildren,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				moduleMembershipArguments: ["--module-name", "App"],
			)
		}
		continuation.finish()
		var childCounts = [Int]()
		for await childCount in stream {
			childCounts.append(childCount)
		}
		#expect(childCounts == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesChildrenInTheirDeclarationOrder_whenTwentyChildrenFinishOutOfOrder() async throws {
		// The root's 20 children are planned four at a time, and the task of the child started last finishes first each time,
		// so they finish 3, 4, …, 19, then 2, 1, 0. Each child's code is written at its own child, in declaration order.
		let ordering = LatestStartedChildCodeFinishesFirst(childrenInFlight: 4)
		let output = try await ConcurrentChildCode.$ordering.withValue(ordering) {
			try await executeSafeDIToolTest(
				swiftFileContent: Self.twentyChildren,
				buildSwiftOutputDirectory: true,
				// A root laid out from its node records plans no code task; the DOT graph reads every root's tree, which
				// then writes the code.
				buildDOTFileOutput: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(await ordering.finishingOrder() == Array(3..<20) + [2, 1, 0])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        let child00 = Child00()
		        let child01 = Child01()
		        let child02 = Child02()
		        let child03 = Child03()
		        let child04 = Child04()
		        let child05 = Child05()
		        let child06 = Child06()
		        let child07 = Child07()
		        let child08 = Child08()
		        let child09 = Child09()
		        let child10 = Child10()
		        let child11 = Child11()
		        let child12 = Child12()
		        let child13 = Child13()
		        let child14 = Child14()
		        let child15 = Child15()
		        let child16 = Child16()
		        let child17 = Child17()
		        let child18 = Child18()
		        let child19 = Child19()
		        self.init(child00: child00, child01: child01, child02: child02, child03: child03, child04: child04, child05: child05, child06: child06, child07: child07, child08: child08, child09: child09, child10: child10, child11: child11, child12: child12, child13: child13, child14: child14, child15: child15, child16: child16, child17: child17, child18: child18, child19: child19)
		    }
		}
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A root of the dependency tree that instantiates 20 children, `Child00` to `Child19`, in that order.
	private static let twentyChildren = [
		"""
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(child00: Child00, child01: Child01, child02: Child02, child03: Child03, child04: Child04, child05: Child05, child06: Child06, child07: Child07, child08: Child08, child09: Child09, child10: Child10, child11: Child11, child12: Child12, child13: Child13, child14: Child14, child15: Child15, child16: Child16, child17: Child17, child18: Child18, child19: Child19) {
		        self.child00 = child00
		        self.child01 = child01
		        self.child02 = child02
		        self.child03 = child03
		        self.child04 = child04
		        self.child05 = child05
		        self.child06 = child06
		        self.child07 = child07
		        self.child08 = child08
		        self.child09 = child09
		        self.child10 = child10
		        self.child11 = child11
		        self.child12 = child12
		        self.child13 = child13
		        self.child14 = child14
		        self.child15 = child15
		        self.child16 = child16
		        self.child17 = child17
		        self.child18 = child18
		        self.child19 = child19
		    }

		    @Instantiated let child00: Child00
		    @Instantiated let child01: Child01
		    @Instantiated let child02: Child02
		    @Instantiated let child03: Child03
		    @Instantiated let child04: Child04
		    @Instantiated let child05: Child05
		    @Instantiated let child06: Child06
		    @Instantiated let child07: Child07
		    @Instantiated let child08: Child08
		    @Instantiated let child09: Child09
		    @Instantiated let child10: Child10
		    @Instantiated let child11: Child11
		    @Instantiated let child12: Child12
		    @Instantiated let child13: Child13
		    @Instantiated let child14: Child14
		    @Instantiated let child15: Child15
		    @Instantiated let child16: Child16
		    @Instantiated let child17: Child17
		    @Instantiated let child18: Child18
		    @Instantiated let child19: Child19
		}
		""",
	] + (0..<20).map { index in
		let name = index < 10 ? "Child0\(index)" : "Child\(index)"
		return """
		@Instantiable
		public final class \(name): Instantiable {
		    public init() {}
		}
		"""
	}

	/// A root of the dependency tree whose six children, `Child0` to `Child5`, receive one to six leaves, declared in the
	/// order 5, 2, 4, 0, 3, 1.
	private static let fiveSeamsOfTwoChildren = [
		"""
		@Instantiable(generateDependencyTree: true)
		public final class Screen0: Instantiable {
		    public init(first: First, second: Second) {
		        self.first = first
		        self.second = second
		    }

		    @Instantiated let first: First
		    @Instantiated let second: Second
		}
		""",
		"""
		@Instantiable(generateDependencyTree: true)
		public final class Screen1: Instantiable {
		    public init(first: First, second: Second) {
		        self.first = first
		        self.second = second
		    }

		    @Instantiated let first: First
		    @Instantiated let second: Second
		}
		""",
		"""
		@Instantiable(generateDependencyTree: true)
		public final class Screen2: Instantiable {
		    public init(first: First, second: Second) {
		        self.first = first
		        self.second = second
		    }

		    @Instantiated let first: First
		    @Instantiated let second: Second
		}
		""",
		"""
		@Instantiable(generateDependencyTree: true)
		public final class Screen3: Instantiable {
		    public init(first: First, second: Second) {
		        self.first = first
		        self.second = second
		    }

		    @Instantiated let first: First
		    @Instantiated let second: Second
		}
		""",
		"""
		@Instantiable(generateDependencyTree: true)
		public final class Screen4: Instantiable {
		    public init(first: First, second: Second) {
		        self.first = first
		        self.second = second
		    }

		    @Instantiated let first: First
		    @Instantiated let second: Second
		}
		""",
		"""
		@Instantiable
		public final class First: Instantiable {
		    public init() {}
		}
		""",
		"""
		@Instantiable
		public final class Second: Instantiable {
		    public init() {}
		}
		""",
	]

	private static let seamWithThreeChildren = [
		"""
		@Instantiable(generateDependencyTree: true)
		public final class Screen: Instantiable {
		    public init(first: First, second: Second, third: Third) {
		        self.first = first
		        self.second = second
		        self.third = third
		    }

		    @Instantiated let first: First
		    @Instantiated let second: Second
		    @Instantiated let third: Third
		}
		""",
		"""
		@Instantiable
		public final class First: Instantiable {
		    public init(leaf: Leaf) {
		        self.leaf = leaf
		    }

		    @Instantiated let leaf: Leaf
		}
		""",
		"""
		@Instantiable
		public final class Second: Instantiable {
		    public init(leaf: Leaf) {
		        self.leaf = leaf
		    }

		    @Instantiated let leaf: Leaf
		}
		""",
		"""
		@Instantiable
		public final class Third: Instantiable {
		    public init(leaf: Leaf) {
		        self.leaf = leaf
		    }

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

	private static let sixChildrenDeclaredLargestFirst = [
		"""
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(child5: Child5, child2: Child2, child4: Child4, child0: Child0, child3: Child3, child1: Child1) {
		        self.child5 = child5
		        self.child2 = child2
		        self.child4 = child4
		        self.child0 = child0
		        self.child3 = child3
		        self.child1 = child1
		    }

		    @Instantiated let child5: Child5
		    @Instantiated let child2: Child2
		    @Instantiated let child4: Child4
		    @Instantiated let child0: Child0
		    @Instantiated let child3: Child3
		    @Instantiated let child1: Child1
		}
		""",
		"""
		@Instantiable
		public final class Child0: Instantiable {
		    public init(leaf0: Leaf0) {
		        self.leaf0 = leaf0
		    }

		    @Instantiated let leaf0: Leaf0
		}
		""",
		"""
		@Instantiable
		public final class Child1: Instantiable {
		    public init(leaf0: Leaf0, leaf1: Leaf1) {
		        self.leaf0 = leaf0
		        self.leaf1 = leaf1
		    }

		    @Instantiated let leaf0: Leaf0
		    @Instantiated let leaf1: Leaf1
		}
		""",
		"""
		@Instantiable
		public final class Child2: Instantiable {
		    public init(leaf0: Leaf0, leaf1: Leaf1, leaf2: Leaf2) {
		        self.leaf0 = leaf0
		        self.leaf1 = leaf1
		        self.leaf2 = leaf2
		    }

		    @Instantiated let leaf0: Leaf0
		    @Instantiated let leaf1: Leaf1
		    @Instantiated let leaf2: Leaf2
		}
		""",
		"""
		@Instantiable
		public final class Child3: Instantiable {
		    public init(leaf0: Leaf0, leaf1: Leaf1, leaf2: Leaf2, leaf3: Leaf3) {
		        self.leaf0 = leaf0
		        self.leaf1 = leaf1
		        self.leaf2 = leaf2
		        self.leaf3 = leaf3
		    }

		    @Instantiated let leaf0: Leaf0
		    @Instantiated let leaf1: Leaf1
		    @Instantiated let leaf2: Leaf2
		    @Instantiated let leaf3: Leaf3
		}
		""",
		"""
		@Instantiable
		public final class Child4: Instantiable {
		    public init(leaf0: Leaf0, leaf1: Leaf1, leaf2: Leaf2, leaf3: Leaf3, leaf4: Leaf4) {
		        self.leaf0 = leaf0
		        self.leaf1 = leaf1
		        self.leaf2 = leaf2
		        self.leaf3 = leaf3
		        self.leaf4 = leaf4
		    }

		    @Instantiated let leaf0: Leaf0
		    @Instantiated let leaf1: Leaf1
		    @Instantiated let leaf2: Leaf2
		    @Instantiated let leaf3: Leaf3
		    @Instantiated let leaf4: Leaf4
		}
		""",
		"""
		@Instantiable
		public final class Child5: Instantiable {
		    public init(leaf0: Leaf0, leaf1: Leaf1, leaf2: Leaf2, leaf3: Leaf3, leaf4: Leaf4, leaf5: Leaf5) {
		        self.leaf0 = leaf0
		        self.leaf1 = leaf1
		        self.leaf2 = leaf2
		        self.leaf3 = leaf3
		        self.leaf4 = leaf4
		        self.leaf5 = leaf5
		    }

		    @Instantiated let leaf0: Leaf0
		    @Instantiated let leaf1: Leaf1
		    @Instantiated let leaf2: Leaf2
		    @Instantiated let leaf3: Leaf3
		    @Instantiated let leaf4: Leaf4
		    @Instantiated let leaf5: Leaf5
		}
		""",
		"""
		@Instantiable
		public final class Leaf0: Instantiable {
		    public init() {}
		}
		""",
		"""
		@Instantiable
		public final class Leaf1: Instantiable {
		    public init() {}
		}
		""",
		"""
		@Instantiable
		public final class Leaf2: Instantiable {
		    public init() {}
		}
		""",
		"""
		@Instantiable
		public final class Leaf3: Instantiable {
		    public init() {}
		}
		""",
		"""
		@Instantiable
		public final class Leaf4: Instantiable {
		    public init() {}
		}
		""",
		"""
		@Instantiable
		public final class Leaf5: Instantiable {
		    public init() {}
		}
		""",
	]

	/// `roots`, each a seam, and `depth`
	/// layers of three types each, `L<layer>A` to `L<layer>C`, each instantiating the three types of
	/// the layer beneath it, so that each root's tree has a scope for each of `3^layer` paths to each layer. The types of
	/// layer `instantiatesLayer` and below are instantiated through an `Instantiator`.
	private static func ternaryTree(depth: Int, beneath roots: [String], rootDeclarations: [String], instantiatesLayer: Int? = nil) -> [String] {
		let letters = ["A", "B", "C"]
		func declarations(instantiatingLayer layer: Int) -> [String] {
			guard layer <= depth else { return [] }
			return letters.map { letter in
				if let instantiatesLayer, layer >= instantiatesLayer {
					"@Instantiated let l\(layer)\(letter.lowercased())Builder: Instantiator<L\(layer)\(letter)>"
				} else {
					"@Instantiated let l\(layer)\(letter.lowercased()): L\(layer)\(letter)"
				}
			}
		}
		var files = roots.map { root in
			seamFixtureType(named: root, isSeam: true, isFinalClass: true, declarations: rootDeclarations + declarations(instantiatingLayer: 1))
		}
		for layer in 1...depth {
			for letter in letters {
				files.append(seamFixtureType(named: "L\(layer)\(letter)", isFinalClass: true, declarations: declarations(instantiatingLayer: layer + 1)))
			}
		}
		return files
	}
}
