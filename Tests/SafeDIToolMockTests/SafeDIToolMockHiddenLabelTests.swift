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

/// Every receive of a label in a mock's tree that no type in that tree declares gets one and the same declaration in
/// production: in the mocked type's own tree, the declaration above the mocked type, and in the tree of a dependency the
/// mock promotes, which stands for one built above the mocked type, the declaration above that tree. Two types in either
/// tree that require a label as two types are therefore rejected, whether one stands above the other or beside it, as
/// production rejects the pair wherever the tree is built. Where one of the two receives is only if available,
/// production always passes it `nil`, and so does the mock (issue #718).
struct SafeDIToolMockHiddenLabelTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Error Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTypeBuiltInsidePromotedDependencyAliasesLabelThatPromotedDependencyReceivesAsAnotherType() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `leaf: Leaf` is hidden in chain: Promoted -> Child. In the mock of `Screen`, `Promoted` stands for a dependency built above `Screen`, and `Promoted` receives `leaf: Unbuildable` with the same label, so the types below `Promoted` receive `leaf: Unbuildable` instead, as they do wherever `Promoted` is built. Receive `leaf: Leaf` and `leaf: Unbuildable` under different labels to fix.
				\(fixtures["Promoted.swift"]):4:5: note: `leaf: Unbuildable` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(leaf: Leaf, promoted: Promoted) { self.leaf = leaf; self.promoted = promoted }
					    @Instantiated let leaf: Leaf
					    @Received let promoted: Promoted
					}
					""",
					"""
					@Instantiable
					public final class Promoted: Instantiable {
					    public init(leaf: Unbuildable, child: Child) { self.leaf = leaf; self.child = child }
					    @Received let leaf: Unbuildable
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(renamedLeaf: Leaf) { self.renamedLeaf = renamedLeaf }
					    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let renamedLeaf: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}

					public final class Unbuildable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenPromotedDependencyTreeOfMockBuildsInProductionWithTheSamePair() async {
		// The production twin: `Host` forwards `leaf: Unbuildable` above `Promoted`, so `Child`'s alias of `leaf: Leaf`,
		// which `Root` declares further up, is hidden.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `leaf: Leaf` is hidden in chain: Root -> Instantiator<Host> -> Promoted -> Child. `Host` declares `leaf: Unbuildable` with the same label, so the types below `Host` receive `leaf: Unbuildable` instead. Give `leaf: Unbuildable` on `Host` a different label to fix.
				\(fixtures["Host.swift"]):4:5: note: `leaf: Unbuildable` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(leaf: Leaf, hostBuilder: Instantiator<Host>) { self.leaf = leaf; self.hostBuilder = hostBuilder }
					    @Instantiated let leaf: Leaf
					    @Instantiated let hostBuilder: Instantiator<Host>
					}
					""",
					"""
					@Instantiable
					public final class Host: Instantiable {
					    public init(leaf: Unbuildable, promoted: Promoted) { self.leaf = leaf; self.promoted = promoted }
					    @Forwarded let leaf: Unbuildable
					    @Instantiated let promoted: Promoted
					}
					""",
					"""
					@Instantiable
					public final class Promoted: Instantiable {
					    public init(leaf: Unbuildable, child: Child) { self.leaf = leaf; self.child = child }
					    @Received let leaf: Unbuildable
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(renamedLeaf: Leaf) { self.renamedLeaf = renamedLeaf }
					    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let renamedLeaf: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}

					public final class Unbuildable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTypeBuiltInsidePromotedDependencyReceivesLabelThatPromotedDependencyReceivesAsAnotherType() async {
		// The mock promotes `leaf: Leaf` under its label and takes `leaf: Unbuildable` as `leaf_Unbuildable`, which it
		// passes `Promoted` under the label inside the function that also builds `Child`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `leaf: Leaf` is hidden in chain: Promoted -> Child. In the mock of `Screen`, `Promoted` stands for a dependency built above `Screen`, and `Promoted` receives `leaf: Unbuildable` with the same label, so the types below `Promoted` receive `leaf: Unbuildable` instead, as they do wherever `Promoted` is built. Receive `leaf: Leaf` and `leaf: Unbuildable` under different labels to fix.
				\(fixtures["Promoted.swift"]):4:5: note: `leaf: Unbuildable` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(promoted: Promoted) { self.promoted = promoted }
					    @Received let promoted: Promoted
					}
					""",
					"""
					@Instantiable
					public final class Promoted: Instantiable {
					    public init(leaf: Unbuildable, child: Child) { self.leaf = leaf; self.child = child }
					    @Received let leaf: Unbuildable
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(leaf: Leaf) { self.leaf = leaf }
					    @Received let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}

					public final class Unbuildable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTypeBuiltInsidePromotedDependencyReceivesInstanceOfLabelThatPromotedDependencyReceivesAsInstantiator() async {
		// The mock promotes both forms under names of their own, so its code would compile, but no production tree can
		// build `Promoted`'s tree.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `leaf: Leaf` is hidden in chain: Promoted -> Child. In the mock of `Screen`, `Promoted` stands for a dependency built above `Screen`, and `Promoted` receives `leaf: Instantiator<Leaf>` with the same label, so the types below `Promoted` receive `leaf: Instantiator<Leaf>` instead, as they do wherever `Promoted` is built. Receive `leaf: Leaf` and `leaf: Instantiator<Leaf>` under different labels to fix.
				\(fixtures["Promoted.swift"]):4:5: note: `leaf: Instantiator<Leaf>` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(promoted: Promoted) { self.promoted = promoted }
					    @Received let promoted: Promoted
					}
					""",
					"""
					@Instantiable
					public final class Promoted: Instantiable {
					    public init(leaf: Instantiator<Leaf>, child: Child) { self.leaf = leaf; self.child = child }
					    @Received let leaf: Instantiator<Leaf>
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(leaf: Leaf) { self.leaf = leaf }
					    @Received let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTypeBuiltInsidePromotedDependencyReceivesLabelAsTypeTheMockCannotBuild() async {
		// The mock binds the `leaf: Leaf` it promotes under its label and passes `Child` the parameter it takes for
		// `leaf: Unbuildable` by name, so its code would compile, but no production tree can build `Promoted`'s tree.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `leaf: Unbuildable` is hidden in chain: Promoted -> Child. In the mock of `Screen`, `Promoted` stands for a dependency built above `Screen`, and `Promoted` receives `leaf: Leaf` with the same label, so the types below `Promoted` receive `leaf: Leaf` instead, as they do wherever `Promoted` is built. Receive `leaf: Unbuildable` and `leaf: Leaf` under different labels to fix.
				\(fixtures["Promoted.swift"]):4:5: note: `leaf: Leaf` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(promoted: Promoted) { self.promoted = promoted }
					    @Received let promoted: Promoted
					}
					""",
					"""
					@Instantiable
					public final class Promoted: Instantiable {
					    public init(leaf: Leaf, child: Child) { self.leaf = leaf; self.child = child }
					    @Received let leaf: Leaf
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(leaf: Unbuildable) { self.leaf = leaf }
					    @Received let leaf: Unbuildable
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}

					public final class Unbuildable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenPromotedDependencyReceivesLabelAsLazilyInstantiatedTypeTheMockCannotBuildAboveTypeThatReceivesItAsAnotherType() async {
		// The mock passes `Promoted` the parameter it takes for the wrapper by name, so its code would compile, but no
		// production tree can build `Promoted`'s tree.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `leaf: Leaf` is hidden in chain: Promoted -> Child. In the mock of `Screen`, `Promoted` stands for a dependency built above `Screen`, and `Promoted` receives `leaf: LazilyInstantiated<Unbuildable>` with the same label, so the types below `Promoted` receive `leaf: LazilyInstantiated<Unbuildable>` instead, as they do wherever `Promoted` is built. Receive `leaf: Leaf` and `leaf: LazilyInstantiated<Unbuildable>` under different labels to fix.
				\(fixtures["Promoted.swift"]):4:5: note: `leaf: LazilyInstantiated<Unbuildable>` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(promoted: Promoted) { self.promoted = promoted }
					    @Received let promoted: Promoted
					}
					""",
					"""
					@Instantiable
					public final class Promoted: Instantiable {
					    public init(leaf: LazilyInstantiated<Unbuildable>, child: Child) { self.leaf = leaf; self.child = child }
					    @Received let leaf: LazilyInstantiated<Unbuildable>
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(leaf: Leaf) { self.leaf = leaf }
					    @Received let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}

					public final class Unbuildable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenPromotedDependencyAliasesLabelAboveTypeThatReceivesItAsAnotherType() async {
		// `Promoted` receives `leaf: Leaf` through its alias, so the alias's label does not matter.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `leaf: Unbuildable` is hidden in chain: Promoted -> Child. In the mock of `Screen`, `Promoted` stands for a dependency built above `Screen`, and `Promoted` receives `leaf: Leaf` with the same label, so the types below `Promoted` receive `leaf: Leaf` instead, as they do wherever `Promoted` is built. Receive `leaf: Unbuildable` and `leaf: Leaf` under different labels to fix.
				\(fixtures["Promoted.swift"]):4:5: note: `leaf: Leaf` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(promoted: Promoted) { self.promoted = promoted }
					    @Received let promoted: Promoted
					}
					""",
					"""
					@Instantiable
					public final class Promoted: Instantiable {
					    public init(renamedLeaf: Leaf, child: Child) { self.renamedLeaf = renamedLeaf; self.child = child }
					    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let renamedLeaf: Leaf
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(leaf: Unbuildable) { self.leaf = leaf }
					    @Received let leaf: Unbuildable
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}

					public final class Unbuildable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenPromotedDependencyAliasesLabelItReceivesAsAnotherType() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Promoted.swift"]):5:5: error: @Received property `leaf: Leaf` is hidden in chain: Promoted. In the mock of `Screen`, `Promoted` stands for a dependency built above `Screen`, and `Promoted` receives `leaf: Unbuildable` with the same label, so `Promoted` and the types below it receive `leaf: Unbuildable` instead, as they do wherever `Promoted` is built. Receive `leaf: Leaf` and `leaf: Unbuildable` under different labels to fix.
				\(fixtures["Promoted.swift"]):4:5: note: `leaf: Unbuildable` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(leaf: Leaf, promoted: Promoted) { self.leaf = leaf; self.promoted = promoted }
					    @Instantiated let leaf: Leaf
					    @Received let promoted: Promoted
					}
					""",
					"""
					@Instantiable
					public final class Promoted: Instantiable {
					    public init(leaf: Unbuildable, renamedLeaf: Leaf) { self.leaf = leaf; self.renamedLeaf = renamedLeaf }
					    @Received let leaf: Unbuildable
					    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let renamedLeaf: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}

					public final class Unbuildable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenTypeAliasesLabelItReceivesAsAnotherTypeInProduction() async {
		// The production twin of a promoted dependency that aliases a label it receives as another type.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Promoted.swift"]):5:5: error: @Received property `leaf: Leaf` is hidden in chain: Root -> Instantiator<Host> -> Promoted. `Host` declares `leaf: Unbuildable` with the same label, so the types below `Host` receive `leaf: Unbuildable` instead. Give `leaf: Unbuildable` on `Host` a different label to fix.
				\(fixtures["Host.swift"]):4:5: note: `leaf: Unbuildable` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(leaf: Leaf, hostBuilder: Instantiator<Host>) { self.leaf = leaf; self.hostBuilder = hostBuilder }
					    @Instantiated let leaf: Leaf
					    @Instantiated let hostBuilder: Instantiator<Host>
					}
					""",
					"""
					@Instantiable
					public final class Host: Instantiable {
					    public init(leaf: Unbuildable, promoted: Promoted) { self.leaf = leaf; self.promoted = promoted }
					    @Forwarded let leaf: Unbuildable
					    @Instantiated let promoted: Promoted
					}
					""",
					"""
					@Instantiable
					public final class Promoted: Instantiable {
					    public init(leaf: Unbuildable, renamedLeaf: Leaf) { self.leaf = leaf; self.renamedLeaf = renamedLeaf }
					    @Received let leaf: Unbuildable
					    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let renamedLeaf: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}

					public final class Unbuildable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenPromotedDependencyAliasesLabelItReceivesAsTypeTheMockBuilds() async {
		// The mock binds the `leaf: Leaf` it promotes under its label and passes the alias the parameter it takes for
		// `leaf: Unbuildable` by name, so its code would compile, but no production tree can build `Promoted`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Promoted.swift"]):5:5: error: @Received property `leaf: Unbuildable` is hidden in chain: Promoted. In the mock of `Screen`, `Promoted` stands for a dependency built above `Screen`, and `Promoted` receives `leaf: Leaf` with the same label, so `Promoted` and the types below it receive `leaf: Leaf` instead, as they do wherever `Promoted` is built. Receive `leaf: Unbuildable` and `leaf: Leaf` under different labels to fix.
				\(fixtures["Promoted.swift"]):4:5: note: `leaf: Leaf` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(promoted: Promoted) { self.promoted = promoted }
					    @Received let promoted: Promoted
					}
					""",
					"""
					@Instantiable
					public final class Promoted: Instantiable {
					    public init(leaf: Leaf, renamedLeaf: Unbuildable) { self.leaf = leaf; self.renamedLeaf = renamedLeaf }
					    @Received let leaf: Leaf
					    @Received(fulfilledByDependencyNamed: "leaf", ofType: Unbuildable.self) let renamedLeaf: Unbuildable
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}

					public final class Unbuildable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenPromotedDependencyAliasesLabelTwiceAsTwoTypes() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Promoted.swift"]):5:5: error: @Received property `leaf: Unbuildable` is hidden in chain: Promoted. In the mock of `Screen`, `Promoted` stands for a dependency built above `Screen`, and `Promoted` receives `leaf: Leaf` with the same label, so `Promoted` and the types below it receive `leaf: Leaf` instead, as they do wherever `Promoted` is built. Receive `leaf: Unbuildable` and `leaf: Leaf` under different labels to fix.
				\(fixtures["Promoted.swift"]):4:5: note: `leaf: Leaf` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(promoted: Promoted) { self.promoted = promoted }
					    @Received let promoted: Promoted
					}
					""",
					"""
					@Instantiable
					public final class Promoted: Instantiable {
					    public init(renamedA: Leaf, renamedB: Unbuildable) { self.renamedA = renamedA; self.renamedB = renamedB }
					    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let renamedA: Leaf
					    @Received(fulfilledByDependencyNamed: "leaf", ofType: Unbuildable.self) let renamedB: Unbuildable
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}

					public final class Unbuildable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTypeBuiltInsidePromotedDependencyRetypesLabelUnderItThatPromotedDependencyReceivesAsAnotherType() async {
		// An alias that keeps the label it retypes declares the label and receives it from above.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Middle.swift"]):4:5: error: @Received property `leaf: Leaf` is hidden in chain: Promoted -> Middle. In the mock of `Screen`, `Promoted` stands for a dependency built above `Screen`, and `Promoted` receives `leaf: Unbuildable` with the same label, so the types below `Promoted` receive `leaf: Unbuildable` instead, as they do wherever `Promoted` is built. Receive `leaf: Leaf` and `leaf: Unbuildable` under different labels to fix.
				\(fixtures["Promoted.swift"]):4:5: note: `leaf: Unbuildable` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(promoted: Promoted) { self.promoted = promoted }
					    @Received let promoted: Promoted
					}
					""",
					"""
					@Instantiable
					public final class Promoted: Instantiable {
					    public init(leaf: Unbuildable, middle: Middle) { self.leaf = leaf; self.middle = middle }
					    @Received let leaf: Unbuildable
					    @Instantiated let middle: Middle
					}
					""",
					"""
					@Instantiable
					public final class Middle: Instantiable {
					    public init(leaf: any LeafProtocol) { self.leaf = leaf }
					    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let leaf: any LeafProtocol
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable, LeafProtocol {
					    public init() {}
					}

					public protocol LeafProtocol {}

					public final class Unbuildable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenMockedTypeReceivesLabelAboveTypeItBuildsThatReceivesItAsAnotherType() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `count: Bool` is hidden in chain: Screen -> Child. In the mock of `Screen`, `Screen` receives `count: String` with the same label, so the types below `Screen` receive `count: String` instead, as they do wherever `Screen` is built. Receive `count: Bool` and `count: String` under different labels to fix.
				\(fixtures["Screen.swift"]):4:5: note: `count: String` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(count: String, child: Child) { self.count = count; self.child = child }
					    @Received let count: String
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(count: Bool) { self.count = count }
					    @Received let count: Bool
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenMockedTypeReceivesLabelAboveTypeItBuildsThatReceivesItAsTypeTheMockBuilds() async {
		// Production rejects the pair wherever `Screen` is built, and the mock rejects it as it does in a promoted
		// dependency's tree.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `count: Leaf` is hidden in chain: Screen -> Child. In the mock of `Screen`, `Screen` receives `count: String` with the same label, so the types below `Screen` receive `count: String` instead, as they do wherever `Screen` is built. Receive `count: Leaf` and `count: String` under different labels to fix.
				\(fixtures["Screen.swift"]):4:5: note: `count: String` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(count: String, child: Child) { self.count = count; self.child = child }
					    @Received let count: String
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(count: Leaf) { self.count = count }
					    @Received let count: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenMockedTypeReceivesLabelAboveLazilyInstantiatedTypeItBuildsThatReceivesItAsAnotherType() async {
		// Reduced from graph fuzzer seed 106445, which a 2.2.0 mock accepted. The sibling form is accepted
		// (`mock_passesMockedTypeItsReceivedDependencyByItsSiblingName_whenPromotedLazilyInstantiatedDependencyReceivesItsLabelAsAnotherType`).
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["A.swift"]):4:5: error: @Received property `x: B` is hidden in chain: Mocked -> A. In the mock of `Mocked`, `Mocked` receives `x: A` with the same label, so the types below `Mocked` receive `x: A` instead, as they do wherever `Mocked` is built. Receive `x: B` and `x: A` under different labels to fix.
				\(fixtures["Mocked.swift"]):8:5: note: `x: A` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Mocked: Instantiable {
					    public init(lazyX: LazilyInstantiated<A>, x: A) {
					        self.lazyX = lazyX
					        self.x = x
					    }
					    @Instantiated let lazyX: LazilyInstantiated<A>
					    @Received let x: A
					}
					""",
					"""
					@Instantiable
					public final class A: Instantiable {
					    public init(x: B) { self.x = x }
					    @Received let x: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenMockedTypeReceivesInstantiatorBuildingADependencyCycleAboveTypeItBuildsThatReceivesItsLabelAsAnotherType() async {
		// A 2.2.0 mock accepted this. The sibling form is accepted
		// (`mock_passesMockedTypeItsReceivedInstantiatorByItsSiblingName_whenItBuildsADependencyCycleAndAPromotedDependencyReceivesItsLabelAsAnotherType`).
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Other.swift"]):4:5: error: @Received property `nodeBuilder: Instantiator<Leaf>` is hidden in chain: Mocked -> Other. In the mock of `Mocked`, `Mocked` receives `nodeBuilder: Instantiator<Node>` with the same label, so the types below `Mocked` receive `nodeBuilder: Instantiator<Node>` instead, as they do wherever `Mocked` is built. Receive `nodeBuilder: Instantiator<Leaf>` and `nodeBuilder: Instantiator<Node>` under different labels to fix.
				\(fixtures["Mocked.swift"]):7:5: note: `nodeBuilder: Instantiator<Node>` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Mocked: Instantiable {
					    public init(nodeBuilder: Instantiator<Node>, other: Other) {
					        self.nodeBuilder = nodeBuilder
					        self.other = other
					    }
					    @Received let nodeBuilder: Instantiator<Node>
					    @Instantiated let other: Other
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Other: Instantiable {
					    public init(nodeBuilder: Instantiator<Leaf>) { self.nodeBuilder = nodeBuilder }
					    @Received let nodeBuilder: Instantiator<Leaf>
					}
					""",
					"""
					@Instantiable
					public final class Node: Instantiable {
					    public init(childBuilder: Instantiator<Child>) { self.childBuilder = childBuilder }
					    @Instantiated let childBuilder: Instantiator<Child>
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(nodeBuilder: Instantiator<Node>) { self.nodeBuilder = nodeBuilder }
					    @Instantiated let nodeBuilder: Instantiator<Node>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTypeInMockedTypesTreeReceivesLabelAboveTypeItBuildsThatReceivesItAsAnotherType() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `count: Bool` is hidden in chain: Screen -> Middle -> Child. In the mock of `Screen`, `Middle` receives `count: String` with the same label, so the types below `Middle` receive `count: String` instead, as they do wherever `Screen` is built. Receive `count: Bool` and `count: String` under different labels to fix.
				\(fixtures["Middle.swift"]):4:5: note: `count: String` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(middle: Middle) { self.middle = middle }
					    @Instantiated let middle: Middle
					}
					""",
					"""
					@Instantiable
					public final class Middle: Instantiable {
					    public init(count: String, child: Child) { self.count = count; self.child = child }
					    @Received let count: String
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(count: Bool) { self.count = count }
					    @Received let count: Bool
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTypeInMockedTypesTreeReceivesLabelAboveTypeItBuildsThatReceivesItAsTypeTheMockBuilds() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `count: Leaf` is hidden in chain: Screen -> Middle -> Child. In the mock of `Screen`, `Middle` receives `count: String` with the same label, so the types below `Middle` receive `count: String` instead, as they do wherever `Screen` is built. Receive `count: Leaf` and `count: String` under different labels to fix.
				\(fixtures["Middle.swift"]):4:5: note: `count: String` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(middle: Middle) { self.middle = middle }
					    @Instantiated let middle: Middle
					}
					""",
					"""
					@Instantiable
					public final class Middle: Instantiable {
					    public init(count: String, child: Child) { self.count = count; self.child = child }
					    @Received let count: String
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(count: Leaf) { self.count = count }
					    @Received let count: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenMockedTypeForwardsLabelAboveTypeItBuildsThatReceivesItAsAnotherType() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `count: Bool` is hidden in chain: Screen -> Child. `Screen` declares `count: String` with the same label, so the types below `Screen` receive `count: String` instead. Give `count: String` on `Screen` a different label to fix.
				\(fixtures["Screen.swift"]):4:5: note: `count: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(count: String, child: Child) { self.count = count; self.child = child }
					    @Forwarded let count: String
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(count: Bool) { self.count = count }
					    @Received let count: Bool
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenMockedTypeRequiresLabelAboveReceiveOnlyIfAvailableAboveTypeThatRequiresItAsAnotherType() async {
		// `Middle`'s receive only if available pins nothing, so `Child`'s required `token: Token` meets `Screen`'s required
		// `token: Instantiator<Token>`, which no one declaration provides with it: production cannot build `Child`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `token: Token` is hidden in chain: Screen -> Middle -> Child. In the mock of `Screen`, `Screen` receives `token: Instantiator<Token>` with the same label, so the types below `Screen` receive `token: Instantiator<Token>` instead, as they do wherever `Screen` is built. Receive `token: Token` and `token: Instantiator<Token>` under different labels to fix.
				\(fixtures["Screen.swift"]):4:5: note: `token: Instantiator<Token>` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(token: Instantiator<Token>, middle: Middle) { self.token = token; self.middle = middle }
					    @Received let token: Instantiator<Token>
					    @Instantiated let middle: Middle
					}
					""",
					"""
					@Instantiable
					public final class Middle: Instantiable {
					    public init(token: Token?, child: Child) { self.token = token; self.child = child }
					    @Received(onlyIfAvailable: true) let token: Token?
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(token: Token) { self.token = token }
					    @Received let token: Token
					}
					""",
					"""
					@Instantiable
					public final class Token: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTwoTypesBesideEachOtherInMockedTypesTreeReceiveLabelAsTwoTypes() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):4:5: error: @Received property `items: Set<String>` cannot be provided in chain: Screen -> Settings. In the mock of `Screen`, `Home` receives `items: [String]` with the same label, and no type above `Screen` can provide both. Receive `items: Set<String>` and `items: [String]` under different labels to fix.
				\(fixtures["Home.swift"]):4:5: note: `items: [String]` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(home: Home, settings: Settings) { self.home = home; self.settings = settings }
					    @Instantiated let home: Home
					    @Instantiated let settings: Settings
					}
					""",
					"""
					@Instantiable
					public final class Home: Instantiable {
					    public init(items: [String]) { self.items = items }
					    @Received let items: [String]
					}
					""",
					"""
					@Instantiable
					public final class Settings: Instantiable {
					    public init(items: Set<String>) { self.items = items }
					    @Received let items: Set<String>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsErrorAtLaterReceive_whenTypesBesideEachOtherThatReceiveLabelAsTwoTypesAreDeclaredInReverse() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Home.swift"]):4:5: error: @Received property `items: [String]` cannot be provided in chain: Screen -> Home. In the mock of `Screen`, `Settings` receives `items: Set<String>` with the same label, and no type above `Screen` can provide both. Receive `items: [String]` and `items: Set<String>` under different labels to fix.
				\(fixtures["Settings.swift"]):4:5: note: `items: Set<String>` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(settings: Settings, home: Home) { self.settings = settings; self.home = home }
					    @Instantiated let settings: Settings
					    @Instantiated let home: Home
					}
					""",
					"""
					@Instantiable
					public final class Home: Instantiable {
					    public init(items: [String]) { self.items = items }
					    @Received let items: [String]
					}
					""",
					"""
					@Instantiable
					public final class Settings: Instantiable {
					    public init(items: Set<String>) { self.items = items }
					    @Received let items: Set<String>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTypesInDifferentBranchesOfPromotedDependencysTreeReceiveLabelAsTwoTypes() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):4:5: error: @Received property `items: Set<String>` cannot be provided in chain: Shell -> Drawer -> Settings. In the mock of `Screen`, `Shell` stands for a dependency built above `Screen`, and `Home` receives `items: [String]` with the same label, and no type above `Shell` can provide both. Receive `items: Set<String>` and `items: [String]` under different labels to fix.
				\(fixtures["Home.swift"]):4:5: note: `items: [String]` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(shell: Shell) { self.shell = shell }
					    @Received let shell: Shell
					}
					""",
					"""
					@Instantiable
					public final class Shell: Instantiable {
					    public init(home: Home, drawer: Drawer) { self.home = home; self.drawer = drawer }
					    @Instantiated let home: Home
					    @Instantiated let drawer: Drawer
					}
					""",
					"""
					@Instantiable
					public final class Drawer: Instantiable {
					    public init(settings: Settings) { self.settings = settings }
					    @Instantiated let settings: Settings
					}
					""",
					"""
					@Instantiable
					public final class Home: Instantiable {
					    public init(items: [String]) { self.items = items }
					    @Received let items: [String]
					}
					""",
					"""
					@Instantiable
					public final class Settings: Instantiable {
					    public init(items: Set<String>) { self.items = items }
					    @Received let items: Set<String>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTypeAliasesLabelThatTypeBesideItReceivesAsAnotherType() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):4:5: error: @Received property `items: Set<String>` cannot be provided in chain: Screen -> Settings. In the mock of `Screen`, `Home` receives `items: [String]` with the same label, and no type above `Screen` can provide both. Receive `items: Set<String>` and `items: [String]` under different labels to fix.
				\(fixtures["Home.swift"]):4:5: note: `items: [String]` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(home: Home, settings: Settings) { self.home = home; self.settings = settings }
					    @Instantiated let home: Home
					    @Instantiated let settings: Settings
					}
					""",
					"""
					@Instantiable
					public final class Home: Instantiable {
					    public init(items: [String]) { self.items = items }
					    @Received let items: [String]
					}
					""",
					"""
					@Instantiable
					public final class Settings: Instantiable {
					    public init(choices: Set<String>) { self.choices = choices }
					    @Received(fulfilledByDependencyNamed: "items", ofType: Set<String>.self) let choices: Set<String>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTypeReceivesInstantiatorOfLabelThatTypeBesideItReceivesAsInstance() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):4:5: error: @Received property `token: Instantiator<Token>` cannot be provided in chain: Screen -> Settings. In the mock of `Screen`, `Home` receives `token: Token` with the same label, and no type above `Screen` can provide both. Receive `token: Instantiator<Token>` and `token: Token` under different labels to fix.
				\(fixtures["Home.swift"]):4:5: note: `token: Token` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(home: Home, settings: Settings) { self.home = home; self.settings = settings }
					    @Instantiated let home: Home
					    @Instantiated let settings: Settings
					}
					""",
					"""
					@Instantiable
					public final class Home: Instantiable {
					    public init(token: Token) { self.token = token }
					    @Received let token: Token
					}
					""",
					"""
					@Instantiable
					public final class Settings: Instantiable {
					    public init(token: Instantiator<Token>) { self.token = token }
					    @Received let token: Instantiator<Token>
					}
					""",
					"""
					@Instantiable
					public final class Token: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTwoTypesBesideEachOtherInPublicMockedTypesTreeReceiveLabelAsTwoTypes() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):4:5: error: @Received property `items: Set<String>` cannot be provided in chain: Screen -> Settings. In the mock of `Screen`, `Home` receives `items: [String]` with the same label, and no type above `Screen` can provide both. Receive `items: Set<String>` and `items: [String]` under different labels to fix.
				\(fixtures["Home.swift"]):4:5: note: `items: [String]` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: .public)
					public final class Screen: Instantiable {
					    public init(home: Home, settings: Settings) { self.home = home; self.settings = settings }
					    @Instantiated let home: Home
					    @Instantiated let settings: Settings
					}
					""",
					"""
					@Instantiable
					public final class Home: Instantiable {
					    public init(items: [String]) { self.items = items }
					    @Received let items: [String]
					}
					""",
					"""
					@Instantiable
					public final class Settings: Instantiable {
					    public init(items: Set<String>) { self.items = items }
					    @Received let items: Set<String>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTypesInsideLoopBesideEachOtherReceiveLabelAsTwoTypes() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["List.swift"]):4:5: error: @Received property `items: [String]` cannot be provided in chain: Screen -> Home -> List. In the mock of `Screen`, `Settings` receives `items: Set<String>` with the same label, and no type above `Screen` can provide both. Receive `items: [String]` and `items: Set<String>` under different labels to fix.
				\(fixtures["Settings.swift"]):4:5: note: `items: Set<String>` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(home: Home) { self.home = home }
					    @Instantiated let home: Home
					}
					""",
					"""
					@Instantiable
					public final class Home: Instantiable {
					    public init(settingsBuilder: Instantiator<Settings>, list: List) { self.settingsBuilder = settingsBuilder; self.list = list }
					    @Instantiated let settingsBuilder: Instantiator<Settings>
					    @Instantiated let list: List
					}
					""",
					"""
					@Instantiable
					public final class List: Instantiable {
					    public init(items: [String]) { self.items = items }
					    @Received let items: [String]
					}
					""",
					"""
					@Instantiable
					public final class Settings: Instantiable {
					    public init(items: Set<String>, homeBuilder: Instantiator<Home>) { self.items = items; self.homeBuilder = homeBuilder }
					    @Received let items: Set<String>
					    @Instantiated let homeBuilder: Instantiator<Home>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Generation Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsMockedTypesTree_whenTypeBesideReceiveOfLabelDeclaresLabelAsAnotherTypeForTypeItBuilds() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(home: Home, settings: Settings) { self.home = home; self.settings = settings }
				    @Instantiated let home: Home
				    @Instantiated let settings: Settings
				}
				""",
				"""
				@Instantiable
				public final class Home: Instantiable {
				    public init(token: String) { self.token = token }
				    @Received let token: String
				}
				""",
				"""
				@Instantiable
				public final class Settings: Instantiable {
				    public init(token: Token, footer: Footer) { self.token = token; self.footer = footer }
				    @Instantiated let token: Token
				    @Instantiated let footer: Footer
				}
				""",
				"""
				@Instantiable
				public final class Footer: Instantiable {
				    public init(token: Token) { self.token = token }
				    @Received let token: Token
				}
				""",
				"""
				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            home: ((String) -> Home)? = nil,
		            settings: Settings.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                home: home,
		                settings: settings
		            )
		        }

		        var home: ((String) -> Home)? { __safeDI_storage.home }
		        var settings: Settings.SafeDIMockConfiguration { __safeDI_storage.settings }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                home: ((String) -> Home)?,
		                settings: Settings.SafeDIMockConfiguration
		            ) {
		                self.home = home
		                self.settings = settings
		            }

		            let home: ((String) -> Home)?
		            let settings: Settings.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        token: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let home = if let safeDIBuilder = safeDIOverrides.home { safeDIBuilder(token) } else { Home(token: token) }
		        func __safeDI_settings(safeDIOverrides: Settings.SafeDIMockConfiguration) -> Settings {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let footer = if let safeDIBuilder = safeDIOverrides.footer { safeDIBuilder(token) } else { Footer(token: token) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, footer) } else { Settings(token: token, footer: footer) }
		        }
		        let settings: Settings = __safeDI_settings(safeDIOverrides: safeDIOverrides.settings)
		        return Screen(home: home, settings: settings)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenTypeItBuildsReceivesLabelAsAnotherForm() async throws {
		// Issue #718. `Screen` receives `token: Token?` only if available and `Child`, which it builds, requires
		// `token: Instantiator<Token>`, which no one declaration provides with it. Production always passes `Screen` `nil`,
		// since `Child`'s required receive pins the declaration above `Screen` to the instantiator, so the mock passes `nil`
		// too and offers no override for it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(token: Instantiator<Token>) {
				        self.token = token
				    }

				    @Received let token: Instantiator<Token>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(token: Token?, child: Child) {
				        self.token = token
				        self.child = child
				    }

				    @Received(onlyIfAvailable: true) let token: Token?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable(isRoot: true)
				public final class Parent: Instantiable {
				    public init(token: Instantiator<Token>, screen: Screen) {
				        self.token = token
				        self.screen = screen
				    }

				    @Instantiated let token: Instantiator<Token>
				    @Instantiated let screen: Screen
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.dependencyTreeFiles["Parent+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Parent {
		    public convenience init() {
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        let token = Instantiator<Token>(__safeDI_token)
		        func __safeDI_screen() -> Screen {
		            let child = Child(token: token)
		            return Screen(token: nil, child: child)
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(token: token, screen: screen)
		    }
		}
		""", "Unexpected output \(output.dependencyTreeFiles["Parent+SafeDI.swift"] ?? "")")
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            child: ((Instantiator<Token>) -> Child)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                child: child
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var child: ((Instantiator<Token>) -> Child)? { __safeDI_storage.child }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                child: ((Instantiator<Token>) -> Child)?
		            ) {
		                self.token = token
		                self.child = child
		            }

		            let token: (() -> Token)?
		            let child: ((Instantiator<Token>) -> Child)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_token(safeDIBuilder: (() -> Token)?) -> Token {
		            if let safeDIBuilder { safeDIBuilder() } else { Token() }
		        }
		        let token = Instantiator<Token> {
		            __safeDI_token(safeDIBuilder: safeDIOverrides.token)
		        }
		        let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(token) } else { Child(token: token) }
		        return Screen(token: nil, child: child)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsAliasToNil_whenTypeBuiltInsidePromotedDependencyAliasesLabelOnlyIfAvailableThatPromotedDependencyReceivesAsAnotherType() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(leaf: Leaf, promoted: Promoted) { self.leaf = leaf; self.promoted = promoted }
				    @Instantiated let leaf: Leaf
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(leaf: Unbuildable, child: Child) { self.leaf = leaf; self.child = child }
				    @Received let leaf: Unbuildable
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(renamedLeaf: Leaf?) { self.renamedLeaf = renamedLeaf }
				    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let renamedLeaf: Leaf?
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}

				public final class Unbuildable {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                promoted: promoted
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.leaf = leaf
		                self.promoted = promoted
		            }

		            let leaf: (() -> Leaf)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        leaf_Unbuildable: Unbuildable,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        func __safeDI_child(safeDIBuilder: ((Leaf?) -> Child)?) -> Child {
		            let renamedLeaf: Leaf? = nil // Declared as Child.renamedLeaf
		            return if let safeDIBuilder { safeDIBuilder(renamedLeaf) } else { Child(renamedLeaf: renamedLeaf) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let child: Child = __safeDI_child(safeDIBuilder: safeDIOverrides.child)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf_Unbuildable, child) } else { Promoted(leaf: leaf_Unbuildable, child: child) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(leaf: leaf, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenPromotedDependencyReceivesLabelOnlyIfAvailableAsAnotherTypeThanTypeBuiltInsideIt() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(leaf: Leaf, promoted: Promoted) { self.leaf = leaf; self.promoted = promoted }
				    @Instantiated let leaf: Leaf
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(leaf: Unbuildable?, child: Child) { self.leaf = leaf; self.child = child }
				    @Received(onlyIfAvailable: true) let leaf: Unbuildable?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(renamedLeaf: Leaf) { self.renamedLeaf = renamedLeaf }
				    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let renamedLeaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}

				public final class Unbuildable {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                promoted: promoted
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.leaf = leaf
		                self.promoted = promoted
		            }

		            let leaf: (() -> Leaf)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        func __safeDI_child(safeDIBuilder: ((Leaf) -> Child)?) -> Child {
		            let renamedLeaf: Leaf = leaf // Declared as Child.renamedLeaf
		            return if let safeDIBuilder { safeDIBuilder(renamedLeaf) } else { Child(renamedLeaf: renamedLeaf) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let child: Child = __safeDI_child(safeDIBuilder: safeDIOverrides.child)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(nil, child) } else { Promoted(leaf: nil, child: child) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(leaf: leaf, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsAliasToNil_whenPromotedDependencyAliasesLabelOnlyIfAvailableThatItReceivesAsAnotherType() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(leaf: Leaf, promoted: Promoted) { self.leaf = leaf; self.promoted = promoted }
				    @Instantiated let leaf: Leaf
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(leaf: Unbuildable, renamedLeaf: Leaf?) { self.leaf = leaf; self.renamedLeaf = renamedLeaf }
				    @Received let leaf: Unbuildable
				    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let renamedLeaf: Leaf?
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}

				public final class Unbuildable {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            promoted: ((Unbuildable, Leaf?) -> Promoted)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                promoted: promoted
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var promoted: ((Unbuildable, Leaf?) -> Promoted)? { __safeDI_storage.promoted }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                promoted: ((Unbuildable, Leaf?) -> Promoted)?
		            ) {
		                self.leaf = leaf
		                self.promoted = promoted
		            }

		            let leaf: (() -> Leaf)?
		            let promoted: ((Unbuildable, Leaf?) -> Promoted)?
		        }
		    }

		    static func mock(
		        leaf_Unbuildable: Unbuildable,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        func __safeDI_promoted(safeDIBuilder: ((Unbuildable, Leaf?) -> Promoted)?) -> Promoted {
		            let renamedLeaf: Leaf? = nil // Declared as Promoted.renamedLeaf
		            return if let safeDIBuilder { safeDIBuilder(leaf_Unbuildable, renamedLeaf) } else { Promoted(leaf: leaf_Unbuildable, renamedLeaf: renamedLeaf) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIBuilder: safeDIOverrides.promoted)
		        return Screen(leaf: leaf, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsAliasToOverride_whenMockedTypeAliasesLabelOnlyIfAvailableThatPromotedDependencyReceivesAsAnotherType() async throws {
		// `Promoted`, which the mock promotes, requires `leaf` as an `Unbuildable`, which `mock()` takes. That pins no place of
		// `Screen`: production can build `Screen` beneath a `leaf: Leaf` nearer than the declaration `Promoted` reads, so
		// `Screen`'s own rename of `leaf` as a `Leaf`, received only if available, reads an override of its own, `nil` by
		// default, as the sibling test's `Promoted`, which pins its own rename, does not.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(promoted: Promoted, renamedLeaf: Leaf?) { self.promoted = promoted; self.renamedLeaf = renamedLeaf }
				    @Received let promoted: Promoted
				    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let renamedLeaf: Leaf?
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(leaf: Unbuildable) { self.leaf = leaf }
				    @Received let leaf: Unbuildable
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}

				public final class Unbuildable {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            promoted: ((Unbuildable) -> Promoted)? = nil,
		            leaf: Leaf? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                promoted: promoted
		            )
		            self.leaf = leaf
		        }

		        var promoted: ((Unbuildable) -> Promoted)? { __safeDI_storage.promoted }
		        let leaf: Leaf?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                promoted: ((Unbuildable) -> Promoted)?
		            ) {
		                self.promoted = promoted
		            }

		            let promoted: ((Unbuildable) -> Promoted)?
		        }
		    }

		    static func mock(
		        leaf_Unbuildable: Unbuildable,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let leaf: Leaf? = safeDIOverrides.leaf
		        let renamedLeaf: Leaf? = leaf // Declared as Screen.renamedLeaf
		        let promoted = if let safeDIBuilder = safeDIOverrides.promoted { safeDIBuilder(leaf_Unbuildable) } else { Promoted(leaf: leaf_Unbuildable) }
		        return Screen(promoted: promoted, renamedLeaf: renamedLeaf)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenMockedTypeReceivesLabelAboveTypeItBuildsThatReceivesItOnlyIfAvailableAsAnotherType() async throws {
		// `Screen`'s required receive pins the declaration above `Screen` to `count: String`, so production always passes
		// `Child` `nil`. So does the mock, which offers no `count: Bool?` override.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(count: String, child: Child) { self.count = count; self.child = child }
				    @Received let count: String
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(count: Bool?) { self.count = count }
				    @Received(onlyIfAvailable: true) let count: Bool?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            child: ((Bool?) -> Child)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                child: child
		            )
		        }

		        var child: ((Bool?) -> Child)? { __safeDI_storage.child }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                child: ((Bool?) -> Child)?
		            ) {
		                self.child = child
		            }

		            let child: ((Bool?) -> Child)?
		        }
		    }

		    static func mock(
		        count: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(nil) } else { Child(count: nil) }
		        return Screen(count: count, child: child)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenMockedTypeReceivesLabelOnlyIfAvailableAboveTypeItBuildsThatReceivesItAsAnotherType() async throws {
		// `Child`'s required receive pins the declaration above `Screen` to `count: Bool`, so production always passes
		// `Screen` `nil`. So does the mock, which offers no `count: String?` override.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(count: String?, child: Child) { self.count = count; self.child = child }
				    @Received(onlyIfAvailable: true) let count: String?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(count: Bool) { self.count = count }
				    @Received let count: Bool
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            child: ((Bool) -> Child)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                child: child
		            )
		        }

		        var child: ((Bool) -> Child)? { __safeDI_storage.child }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                child: ((Bool) -> Child)?
		            ) {
		                self.child = child
		            }

		            let child: ((Bool) -> Child)?
		        }
		    }

		    static func mock(
		        count: Bool,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(count) } else { Child(count: count) }
		        return Screen(count: nil, child: child)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenTypeInMockedTypesTreeReceivesLabelAboveTypeItBuildsThatReceivesItOnlyIfAvailableAsAnotherType() async throws {
		// `Middle`'s required receive pins the declaration above `Screen` to `count: String`, so production always passes
		// `Child` `nil`. So does the mock, which binds no `count: Bool?` (public fuzzer seed 574).
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(count: String, child: Child) { self.count = count; self.child = child }
				    @Received let count: String
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(count: Bool?) { self.count = count }
				    @Received(onlyIfAvailable: true) let count: Bool?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            middle: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middle: middle
		            )
		        }

		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                middle: Middle.SafeDIMockConfiguration
		            ) {
		                self.middle = middle
		            }

		            let middle: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        count: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(nil) } else { Child(count: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(count, child) } else { Middle(count: count, child: child) }
		        }
		        let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		        return Screen(middle: middle)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenTypeInMockedTypesTreeReceivesLabelOnlyIfAvailableAboveTypeItBuildsThatReceivesItAsAnotherType() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(count: String?, child: Child) { self.count = count; self.child = child }
				    @Received(onlyIfAvailable: true) let count: String?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(count: Bool) { self.count = count }
				    @Received let count: Bool
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            middle: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middle: middle
		            )
		        }

		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                middle: Middle.SafeDIMockConfiguration
		            ) {
		                self.middle = middle
		            }

		            let middle: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        count: Bool,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(count) } else { Child(count: count) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(nil, child) } else { Middle(count: nil, child: child) }
		        }
		        let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		        return Screen(middle: middle)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenTypeInPromotedDependencysTreeReceivesLabelOnlyIfAvailableAboveTypeItBuildsThatReceivesItAsAnotherType() async throws {
		// `Child`'s required receive pins the declaration above `Promoted` to `count: Bool`, so production always passes
		// `Middle` `nil`. So does the mock, which offers no `count: String?` override.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(promoted: Promoted) { self.promoted = promoted }
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(count: String?, child: Child) { self.count = count; self.child = child }
				    @Received(onlyIfAvailable: true) let count: String?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(count: Bool) { self.count = count }
				    @Received let count: Bool
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            promoted: Promoted.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                promoted: promoted
		            )
		        }

		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.promoted = promoted
		            }

		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        count: Bool,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(count) } else { Child(count: count) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(nil, child) } else { Middle(count: nil, child: child) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middle) } else { Promoted(middle: middle) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenPublicMockedTypesTreeReceivesLabelAboveTypeThatReceivesItOnlyIfAvailableAsAnotherType() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(count: String, child: Child) { self.count = count; self.child = child }
				    @Received let count: String
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(count: Bool?) { self.count = count }
				    @Received(onlyIfAvailable: true) let count: Bool?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            middle: __safeDI_Middle_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middle: middle
		            )
		        }

		        public var middle: __safeDI_Middle_MockConfiguration { __safeDI_storage.middle }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                middle: __safeDI_Middle_MockConfiguration
		            ) {
		                self.middle = middle
		            }

		            let middle: __safeDI_Middle_MockConfiguration
		        }
		    }

		    public static func mock(
		        count: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(count: count, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        count: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_middle(safeDIOverrides: __safeDI_Middle_MockConfiguration) -> Middle {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(nil) } else { Child(count: nil) }
		            return Middle.__safeDI_init(count: count, child: child, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		        return Screen(middle: middle)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_mock_4F5A40BF3DA5309D {}
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenMockedTypeRequiresInstantiatorAboveTypeItBuildsThatReceivesInstanceOnlyIfAvailable() async throws {
		// `Screen` requires `token: Instantiator<Token>`, which pins the declaration above it to the instantiator, so
		// production always passes `Child` `nil` for its `token: Token?`. The mock builds the instantiator for `Screen`
		// and passes `Child` `nil`, with no override for it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(token: Token?) {
				        self.token = token
				    }

				    @Received(onlyIfAvailable: true) let token: Token?
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(token: Instantiator<Token>, child: Child) {
				        self.token = token
				        self.child = child
				    }

				    @Received let token: Instantiator<Token>
				    @Instantiated let child: Child
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            child: ((Token?) -> Child)? = nil,
		            token: (() -> Token)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                child: child,
		                token: token
		            )
		        }

		        var child: ((Token?) -> Child)? { __safeDI_storage.child }
		        var token: (() -> Token)? { __safeDI_storage.token }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                child: ((Token?) -> Child)?,
		                token: (() -> Token)?
		            ) {
		                self.child = child
		                self.token = token
		            }

		            let child: ((Token?) -> Child)?
		            let token: (() -> Token)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(nil) } else { Child(token: nil) }
		        func __safeDI_token(safeDIBuilder: (() -> Token)?) -> Token {
		            if let safeDIBuilder { safeDIBuilder() } else { Token() }
		        }
		        let token = Instantiator<Token> {
		            __safeDI_token(safeDIBuilder: safeDIOverrides.token)
		        }
		        return Screen(token: token, child: child)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenItsTypeAliasesLabelAsAnotherForm() async throws {
		// `Child` receives `token: Token?` only if available and aliases `token` as `Instantiator<Token>`, which it requires,
		// so production always passes its receive `nil`. The mock does too, and offers it nothing.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(token: Token?, tokenBuilder: Instantiator<Token>) {
				        self.token = token
				        self.tokenBuilder = tokenBuilder
				    }

				    @Received(onlyIfAvailable: true) let token: Token?
				    @Received(fulfilledByDependencyNamed: "token", ofType: Instantiator<Token>.self) let tokenBuilder: Instantiator<Token>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(child: Child) {
				        self.child = child
				    }

				    @Instantiated let child: Child
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            child: ((Token?, Instantiator<Token>) -> Child)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                child: child
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var child: ((Token?, Instantiator<Token>) -> Child)? { __safeDI_storage.child }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                child: ((Token?, Instantiator<Token>) -> Child)?
		            ) {
		                self.token = token
		                self.child = child
		            }

		            let token: (() -> Token)?
		            let child: ((Token?, Instantiator<Token>) -> Child)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_token(safeDIBuilder: (() -> Token)?) -> Token {
		            if let safeDIBuilder { safeDIBuilder() } else { Token() }
		        }
		        let token = Instantiator<Token> {
		            __safeDI_token(safeDIBuilder: safeDIOverrides.token)
		        }
		        func __safeDI_child(safeDIBuilder: ((Token?, Instantiator<Token>) -> Child)?) -> Child {
		            let tokenBuilder: Instantiator<Token> = token // Declared as Child.tokenBuilder
		            return if let safeDIBuilder { safeDIBuilder(nil, tokenBuilder) } else { Child(token: nil, tokenBuilder: tokenBuilder) }
		        }
		        let child: Child = __safeDI_child(safeDIBuilder: safeDIOverrides.child)
		        return Screen(child: child)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesDeclarationToReceiveOnlyIfAvailable_whenTypeBetweenDeclaresLabelBeneathReceivePassedNil() async throws {
		// `Child`'s required `token: Instantiator<Token>` pins the declaration above `Screen`, so `Screen` is passed `nil`,
		// but `Leaf` receives `token: Token?` beneath `Holder`, which declares `token: Token`, so it is passed `Holder`'s.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(token: Instantiator<Token>) {
				        self.token = token
				    }

				    @Received let token: Instantiator<Token>
				}
				""",
				"""
				@Instantiable
				public final class Holder: Instantiable {
				    public init(token: Token, leaf: Leaf) {
				        self.token = token
				        self.leaf = leaf
				    }

				    @Instantiated let token: Token
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init(token: Token?) {
				        self.token = token
				    }

				    @Received(onlyIfAvailable: true) let token: Token?
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(token: Token?, child: Child, holder: Holder) {
				        self.token = token
				        self.child = child
				        self.holder = holder
				    }

				    @Received(onlyIfAvailable: true) let token: Token?
				    @Instantiated let child: Child
				    @Instantiated let holder: Holder
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            child: ((Instantiator<Token>) -> Child)? = nil,
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                child: child,
		                holder: holder
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var child: ((Instantiator<Token>) -> Child)? { __safeDI_storage.child }
		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                child: ((Instantiator<Token>) -> Child)?,
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.child = child
		                self.holder = holder
		            }

		            let token: (() -> Token)?
		            let child: ((Instantiator<Token>) -> Child)?
		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_token(safeDIBuilder: (() -> Token)?) -> Token {
		            if let safeDIBuilder { safeDIBuilder() } else { Token() }
		        }
		        let token = Instantiator<Token> {
		            __safeDI_token(safeDIBuilder: safeDIOverrides.token)
		        }
		        let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(token) } else { Child(token: token) }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder(token) } else { Leaf(token: token) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Holder(token: token, leaf: leaf) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Screen(token: nil, child: child, holder: holder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersOverrideToPromotedDependency_whenMockedTypesTreePassesItsReceiveOfThatFormNil() async throws {
		// `Child`'s required `token: Instantiator<Token>` pins the declaration above `Screen`, so `Screen` is passed `nil`.
		// `Promoted` stands for a dependency built above `Screen`, where nothing pins the declaration above it, so the mock
		// binds `token: Token?` for `Promoted` alone and offers it an override.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(token: Instantiator<Token>) {
				        self.token = token
				    }

				    @Received let token: Instantiator<Token>
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(token: Token?) {
				        self.token = token
				    }

				    @Received(onlyIfAvailable: true) let token: Token?
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(token: Token?, child: Child, promoted: Promoted) {
				        self.token = token
				        self.child = child
				        self.promoted = promoted
				    }

				    @Received(onlyIfAvailable: true) let token: Token?
				    @Instantiated let child: Child
				    @Received let promoted: Promoted
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            child: ((Instantiator<Token>) -> Child)? = nil,
		            promoted: ((Token?) -> Promoted)? = nil,
		            token_Token: Token? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                child: child,
		                promoted: promoted
		            )
		            self.token_Token = token_Token
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var child: ((Instantiator<Token>) -> Child)? { __safeDI_storage.child }
		        var promoted: ((Token?) -> Promoted)? { __safeDI_storage.promoted }
		        /// Not passed to `Screen` or anything it builds, which always get `nil` for it in an app.
		        let token_Token: Token?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                child: ((Instantiator<Token>) -> Child)?,
		                promoted: ((Token?) -> Promoted)?
		            ) {
		                self.token = token
		                self.child = child
		                self.promoted = promoted
		            }

		            let token: (() -> Token)?
		            let child: ((Instantiator<Token>) -> Child)?
		            let promoted: ((Token?) -> Promoted)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let token_Token: Token? = safeDIOverrides.token_Token
		        func __safeDI_token(safeDIBuilder: (() -> Token)?) -> Token {
		            if let safeDIBuilder { safeDIBuilder() } else { Token() }
		        }
		        let token = Instantiator<Token> {
		            __safeDI_token(safeDIBuilder: safeDIOverrides.token)
		        }
		        let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(token) } else { Child(token: token) }
		        let promoted = if let safeDIBuilder = safeDIOverrides.promoted { safeDIBuilder(token_Token) } else { Promoted(token: token_Token) }
		        return Screen(token: nil, child: child, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenTypeThatPinsItBuildsItselfAgainThroughInstantiator() async throws {
		// `A` requires `token: Instantiator<Token>` and builds itself again through `B`, so the walk meets `A` beneath its
		// own required receive, which it carries once: the walk ends, and `Screen` is passed `nil`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class A: Instantiable {
				    public init(token: Instantiator<Token>, bBuilder: Instantiator<B>) {
				        self.token = token
				        self.bBuilder = bBuilder
				    }

				    @Received let token: Instantiator<Token>
				    @Instantiated let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(aBuilder: Instantiator<A>) {
				        self.aBuilder = aBuilder
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(token: Token?, a: A) {
				        self.token = token
				        self.a = a
				    }

				    @Received(onlyIfAvailable: true) let token: Token?
				    @Instantiated let a: A
				}
				""",
				"""
				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            a: A.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                a: a
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var a: A.SafeDIMockConfiguration { __safeDI_storage.a }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                a: A.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.a = a
		            }

		            let token: (() -> Token)?
		            let a: A.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_token(safeDIBuilder: (() -> Token)?) -> Token {
		            if let safeDIBuilder { safeDIBuilder() } else { Token() }
		        }
		        let token = Instantiator<Token> {
		            __safeDI_token(safeDIBuilder: safeDIOverrides.token)
		        }
		        func __safeDI_a(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.bBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(token, bBuilder) } else { A(token: token, bBuilder: bBuilder) }
		        }
		        func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<B.SafeDIMockConfiguration>) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_a(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        let a: A = __safeDI_a(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.a))
		        return Screen(token: nil, a: a)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesNoParameterForReceivePassedNil_whenPublicMockIsCalledFromAnotherModule() async throws {
		// Issue #718's shape with a public mock: `Child`'s required `token: Instantiator<Token>` pins the declaration above
		// `Screen`, so `Screen`'s public mock passes it `nil` and takes no parameter for it. `Host`'s mock, in another
		// package, calls it.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"""
					@Instantiable
					public final class Token: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(token: Instantiator<Token>) {
					        self.token = token
					    }

					    @Received public let token: Instantiator<Token>
					}
					""",
					"""
					@Instantiable(generateMock: .public)
					public final class Screen: Instantiable {
					    init(token: Token?, child: Child) {
					        self.token = token
					        self.child = child
					    }

					    @Received(onlyIfAvailable: true) public let token: Token?
					    @Instantiated public let child: Child
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					"""
					import Feature

					@Instantiable(generateMock: true)
					public final class Host: Instantiable {
					    public init(screen: Screen) {
					        self.screen = screen
					    }

					    @Instantiated let screen: Screen
					}

					func tokenOfScreen() -> Token? {
					    Screen.mock().token
					}
					""",
				], dependencies: ["Feature"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            token: (() -> Token)? = nil,
		            child: ((Instantiator<Token>) -> Child)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                child: child
		            )
		        }

		        public var token: (() -> Token)? { __safeDI_storage.token }
		        public var child: ((Instantiator<Token>) -> Child)? { __safeDI_storage.child }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                child: ((Instantiator<Token>) -> Child)?
		            ) {
		                self.token = token
		                self.child = child
		            }

		            let token: (() -> Token)?
		            let child: ((Instantiator<Token>) -> Child)?
		        }
		    }

		    public static func mock(
		        token: Instantiator<Token>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(token: token, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        token: Instantiator<Token>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_token(safeDIBuilder: (() -> Token)?) -> Token {
		            if let safeDIBuilder { safeDIBuilder() } else { Token() }
		        }
		        let token = if let token { token } else { Instantiator<Token> {
		            __safeDI_token(safeDIBuilder: safeDIOverrides.token)
		        } }
		        let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(token) } else { Child(token: token) }
		        return Screen(token: nil, child: child)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_mock_65AF11639C4ED97D {}
		}
		#endif
		"""])
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Feature)
		import Feature
		#endif

		#if DEBUG
		extension Host {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            screen: Screen.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var screen: Screen.SafeDIOverrides { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                screen: Screen.SafeDIOverrides
		            ) {
		                self.token = token
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let screen: Screen.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Host {
		        func __safeDI_token(safeDIBuilder: (() -> Token)?) -> Token {
		            if let safeDIBuilder { safeDIBuilder() } else { Token() }
		        }
		        let token: Instantiator<Token>? = Instantiator<Token> {
		            __safeDI_token(safeDIBuilder: safeDIOverrides.token)
		        }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIOverrides) -> Screen {
		            _ = Screen.__safeDI_Screen_mock_65AF11639C4ED97D.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen.__safeDI_mock(token: token, safeDIOverrides: safeDIOverrides)
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return Host(screen: screen)
		    }
		}
		#endif
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsPromotedDependency_whenTypeBuiltInsideItAliasesLazilyInstantiatedPropertyOfLabelItReceivesByValue() async throws {
		// One `leaf: LazilyInstantiated<Leaf>` above `Promoted` provides both receives, in production and in the mock.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(promoted: Promoted) { self.promoted = promoted }
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(leaf: Leaf, child: Child) { self.leaf = leaf; self.child = child }
				    @Received let leaf: Leaf
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(lazyLeaf: LazilyInstantiated<Leaf>) { self.lazyLeaf = lazyLeaf }
				    @Received(fulfilledByDependencyNamed: "leaf", ofType: LazilyInstantiated<Leaf>.self) let lazyLeaf: LazilyInstantiated<Leaf>
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                promoted: promoted
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.leaf = leaf
		                self.promoted = promoted
		            }

		            let leaf: (() -> Leaf)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_leaf(safeDIBuilder: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder { safeDIBuilder() } else { Leaf() }
		        }
		        let leaf = LazilyInstantiated<Leaf> {
		            __safeDI_leaf(safeDIBuilder: safeDIOverrides.leaf)
		        }
		        func __safeDI_child(safeDIBuilder: ((LazilyInstantiated<Leaf>) -> Child)?) -> Child {
		            let lazyLeaf: LazilyInstantiated<Leaf> = leaf // Declared as Child.lazyLeaf
		            return if let safeDIBuilder { safeDIBuilder(lazyLeaf) } else { Child(lazyLeaf: lazyLeaf) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let child: Child = __safeDI_child(safeDIBuilder: safeDIOverrides.child)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf.instance, child) } else { Promoted(leaf: leaf.instance, child: child) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsPromotedDependency_whenTypeInItsTreeDeclaresLabelAboveTypeThatReceivesItAsAnotherType() async throws {
		// `Middle` declares `leaf: Leaf` between `Promoted`'s receive of `leaf: Unbuildable` and `Child`'s of `leaf: Leaf`,
		// so `Child` receives `Middle`'s, as in production.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(promoted: Promoted) { self.promoted = promoted }
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(leaf: Unbuildable, middle: Middle) { self.leaf = leaf; self.middle = middle }
				    @Received let leaf: Unbuildable
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(leaf: Leaf, child: Child) { self.leaf = leaf; self.child = child }
				    @Instantiated let leaf: Leaf
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(leaf: Leaf) { self.leaf = leaf }
				    @Received let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}

				public final class Unbuildable {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            promoted: Promoted.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                promoted: promoted
		            )
		        }

		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.promoted = promoted
		            }

		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        leaf: Unbuildable,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(leaf) } else { Child(leaf: leaf) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf, child) } else { Middle(leaf: leaf, child: child) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf, middle) } else { Promoted(leaf: leaf, middle: middle) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsMockedTypesTree_whenTypeBetweenDeclaresLabelThatMockedTypeReceivesAsAnotherType() async throws {
		// `Middle` declares `count: Leaf` between `Screen`'s receive of `count: String` and `Child`'s of `count: Leaf`, so
		// `Child` receives `Middle`'s, as in production.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(count: String, middle: Middle) { self.count = count; self.middle = middle }
				    @Received let count: String
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(count: Leaf, child: Child) { self.count = count; self.child = child }
				    @Instantiated let count: Leaf
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(count: Leaf) { self.count = count }
				    @Received let count: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            middle: Middle.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middle: middle
		            )
		        }

		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                middle: Middle.SafeDIMockConfiguration
		            ) {
		                self.middle = middle
		            }

		            let middle: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        count: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let count = if let safeDIBuilder = safeDIOverrides.count { safeDIBuilder() } else { Leaf() }
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(count) } else { Child(count: count) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(count, child) } else { Middle(count: count, child: child) }
		        }
		        let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		        return Screen(count: count, middle: middle)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsPromotedDependency_whenTypeInItsTreeAliasesLabelItInstantiatesBeneathReceiveOfAnotherType() async throws {
		// `Middle`'s alias renames the `leaf: Leaf` `Middle` instantiates, not the `leaf: Unbuildable` `Promoted` receives.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(leaf: Leaf, promoted: Promoted) { self.leaf = leaf; self.promoted = promoted }
				    @Instantiated let leaf: Leaf
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(leaf: Unbuildable, middle: Middle) { self.leaf = leaf; self.middle = middle }
				    @Received let leaf: Unbuildable
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(leaf: Leaf, renamedLeaf: Leaf) { self.leaf = leaf; self.renamedLeaf = renamedLeaf }
				    @Instantiated let leaf: Leaf
				    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let renamedLeaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}

				public final class Unbuildable {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                promoted: promoted
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.leaf = leaf
		                self.promoted = promoted
		            }

		            let leaf: (() -> Leaf)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        leaf_Unbuildable: Unbuildable,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            let renamedLeaf: Leaf = leaf // Declared as Middle.renamedLeaf
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf, renamedLeaf) } else { Middle(leaf: leaf, renamedLeaf: renamedLeaf) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf_Unbuildable, middle) } else { Promoted(leaf: leaf_Unbuildable, middle: middle) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(leaf: leaf, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersEachFormItsOwnOverride_whenMockedTypeReceivesLabelOnlyIfAvailableAboveTypeItBuildsThatReceivesItOnlyIfAvailableAsAnotherType() async throws {
		// Neither receive pins the declaration above them, so production fulfills each where it is built beneath a
		// declaration of its type, and the mock offers each its own override, as it does for siblings.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(count: String?, child: Child) { self.count = count; self.child = child }
				    @Received(onlyIfAvailable: true) let count: String?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(count: Bool?) { self.count = count }
				    @Received(onlyIfAvailable: true) let count: Bool?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            child: ((Bool?) -> Child)? = nil,
		            count_Bool: Bool? = nil,
		            count_String: String? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                child: child
		            )
		            self.count_Bool = count_Bool
		            self.count_String = count_String
		        }

		        var child: ((Bool?) -> Child)? { __safeDI_storage.child }
		        let count_Bool: Bool?
		        let count_String: String?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                child: ((Bool?) -> Child)?
		            ) {
		                self.child = child
		            }

		            let child: ((Bool?) -> Child)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let count_Bool: Bool? = safeDIOverrides.count_Bool
		        let count_String: String? = safeDIOverrides.count_String
		        let count: String? = count_String
		        let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(count_Bool) } else { Child(count: count_Bool) }
		        return Screen(count: count, child: child)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersEachFormItsOwnOverride_whenTypeInMockedTypesTreeReceivesLabelOnlyIfAvailableAboveTypeItBuildsThatReceivesItOnlyIfAvailableAsAnotherType() async throws {
		// Neither receive pins the declaration above them, so production fulfills each where it is built beneath a
		// declaration of its type, and the mock offers each its own override, as it does for siblings.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(count: String?, child: Child) { self.count = count; self.child = child }
				    @Received(onlyIfAvailable: true) let count: String?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(count: Bool?) { self.count = count }
				    @Received(onlyIfAvailable: true) let count: Bool?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            middle: Middle.SafeDIMockConfiguration = .init(),
		            count_Bool: Bool? = nil,
		            count_String: String? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middle: middle
		            )
		            self.count_Bool = count_Bool
		            self.count_String = count_String
		        }

		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }
		        let count_Bool: Bool?
		        let count_String: String?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                middle: Middle.SafeDIMockConfiguration
		            ) {
		                self.middle = middle
		            }

		            let middle: Middle.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let count_Bool: Bool? = safeDIOverrides.count_Bool
		        let count_String: String? = safeDIOverrides.count_String
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(count_Bool) } else { Child(count: count_Bool) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(count_String, child) } else { Middle(count: count_String, child: child) }
		        }
		        let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		        return Screen(middle: middle)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersEachFormItsOwnOverride_whenPromotedDependencyReceivesLabelOnlyIfAvailableAboveTypeItBuildsThatReceivesItOnlyIfAvailableAsAnotherType() async throws {
		// Neither receive pins the declaration above them, so production fulfills each where it is built beneath a
		// declaration of its type, and the mock offers each its own override, as it does for siblings.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(promoted: Promoted) { self.promoted = promoted }
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(count: String?, child: Child) { self.count = count; self.child = child }
				    @Received(onlyIfAvailable: true) let count: String?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(count: Bool?) { self.count = count }
				    @Received(onlyIfAvailable: true) let count: Bool?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            promoted: Promoted.SafeDIMockConfiguration = .init(),
		            count_Bool: Bool? = nil,
		            count_String: String? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                promoted: promoted
		            )
		            self.count_Bool = count_Bool
		            self.count_String = count_String
		        }

		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }
		        let count_Bool: Bool?
		        let count_String: String?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.promoted = promoted
		            }

		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let count_Bool: Bool? = safeDIOverrides.count_Bool
		        let count_String: String? = safeDIOverrides.count_String
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(count_Bool) } else { Child(count: count_Bool) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(count_String, child) } else { Promoted(count: count_String, child: child) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesEachFormAsItsOwnParameter_whenTypeInPublicMocksPromotedDependencysTreeReceivesLabelOnlyIfAvailableAboveTypeItBuildsThatReceivesItOnlyIfAvailableAsAnotherType() async throws {
		// Neither receive pins the declaration above them, so production fulfills each where it is built beneath a
		// declaration of its type, and the public mock takes each as its own parameter, as it does for siblings.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    public init(promoted: Promoted) { self.promoted = promoted }
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(count: String?, child: Child) { self.count = count; self.child = child }
				    @Received(onlyIfAvailable: true) let count: String?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(count: Bool?) { self.count = count }
				    @Received(onlyIfAvailable: true) let count: Bool?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            promoted: __safeDI_Promoted_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                promoted: promoted
		            )
		        }

		        public var promoted: __safeDI_Promoted_MockConfiguration { __safeDI_storage.promoted }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                promoted: __safeDI_Promoted_MockConfiguration
		            ) {
		                self.promoted = promoted
		            }

		            let promoted: __safeDI_Promoted_MockConfiguration
		        }
		    }

		    public static func mock(
		        count_Bool: Bool? = nil,
		        count_String: String? = nil,
		        promoted: Promoted? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(count_Bool: count_Bool, count_String: count_String, promoted: promoted, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        count_Bool: Bool? = nil,
		        count_String: String? = nil,
		        promoted: Promoted? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_middle(safeDIOverrides: __safeDI_Middle_MockConfiguration) -> Middle {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(count_Bool) } else { Child(count: count_Bool) }
		            return Middle.__safeDI_init(count: count_String, child: child, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        func __safeDI_promoted(safeDIOverrides: __safeDI_Promoted_MockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		            return Promoted.__safeDI_init(middle: middle, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let promoted: Promoted = if let promoted { promoted } else { __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted) }
		        return Screen(promoted: promoted)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_mock_970F432B205C8AA5 {}
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_offersLowerReceiveItsOwnOverride_whenTypeInPromotedDependencysTreeReceivesLabelOnlyIfAvailableAsTypeTheMockBindsAboveTypeItBuildsThatReceivesItOnlyIfAvailableAsAnotherType() async throws {
		// `Middle` reads the `user: User` the mock binds for `Screen`, and `Child` its own override, bound inside the
		// function that builds `Child`, where nothing else reads the label. Production beneath a `user: User` passes
		// `Middle` the user and `Child` `nil`, as the mock does by default.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(user: User, promoted: Promoted) { self.user = user; self.promoted = promoted }
				    @Received let user: User
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(user: User?, child: Child) { self.user = user; self.child = child }
				    @Received(onlyIfAvailable: true) let user: User?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(user: Draft?) { self.user = user }
				    @Received(onlyIfAvailable: true) let user: Draft?
				}
				""",
				"""
				@Instantiable
				public final class User: Instantiable {
				    public init() {}
				}

				public final class Draft {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            user: (() -> User)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init(),
		            user_Draft: Draft? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user: user,
		                promoted: promoted
		            )
		            self.user_Draft = user_Draft
		        }

		        var user: (() -> User)? { __safeDI_storage.user }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }
		        let user_Draft: Draft?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user: (() -> User)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.user = user
		                self.promoted = promoted
		            }

		            let user: (() -> User)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let user_Draft: Draft? = safeDIOverrides.user_Draft
		        let user = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { User() }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(user_Draft) } else { Child(user: user_Draft) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(user, child) } else { Middle(user: user, child: child) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middle) } else { Promoted(middle: middle) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(user: user, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesBothReceivesTheBindingOfTheMock_whenTypeInPromotedDependencysTreeReceivesLabelOnlyIfAvailableAboveTypeItBuildsThatReceivesItTheSameWay() async throws {
		// One `user: User` fulfills both receives, in production and in the mock.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(user: User, promoted: Promoted) { self.user = user; self.promoted = promoted }
				    @Received let user: User
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(user: User?, child: Child) { self.user = user; self.child = child }
				    @Received(onlyIfAvailable: true) let user: User?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(user: User?) { self.user = user }
				    @Received(onlyIfAvailable: true) let user: User?
				}
				""",
				"""
				@Instantiable
				public final class User: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            user: (() -> User)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user: user,
		                promoted: promoted
		            )
		        }

		        var user: (() -> User)? { __safeDI_storage.user }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user: (() -> User)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.user = user
		                self.promoted = promoted
		            }

		            let user: (() -> User)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let user = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { User() }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(user) } else { Child(user: user) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(user, child) } else { Middle(user: user, child: child) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middle) } else { Promoted(middle: middle) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(user: user, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesLowerReceiveTheBindingOfTheMock_whenTypeInPromotedDependencysTreeReceivesLabelOnlyIfAvailableAboveTypeItBuildsThatReceivesItOnlyIfAvailableAsTypeTheMockBinds() async throws {
		// Production beneath a `user: User` passes `Middle` `nil` and `Child` the user. The mock offers `Middle` its own
		// override, which defaults to `nil`, and passes it by name, so `Child` reads the `user: User` the mock binds.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(user: User, promoted: Promoted) { self.user = user; self.promoted = promoted }
				    @Received let user: User
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(user: Draft?, child: Child) { self.user = user; self.child = child }
				    @Received(onlyIfAvailable: true) let user: Draft?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(user: User?) { self.user = user }
				    @Received(onlyIfAvailable: true) let user: User?
				}
				""",
				"""
				@Instantiable
				public final class User: Instantiable {
				    public init() {}
				}

				public final class Draft {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            user: (() -> User)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init(),
		            user_Draft: Draft? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user: user,
		                promoted: promoted
		            )
		            self.user_Draft = user_Draft
		        }

		        var user: (() -> User)? { __safeDI_storage.user }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }
		        let user_Draft: Draft?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user: (() -> User)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.user = user
		                self.promoted = promoted
		            }

		            let user: (() -> User)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let user_Draft: Draft? = safeDIOverrides.user_Draft
		        let user = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { User() }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(user) } else { Child(user: user) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(user_Draft, child) } else { Middle(user: user_Draft, child: child) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middle) } else { Promoted(middle: middle) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(user: user, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesLowerReceiveTheBindingOfTheMock_whenTypeTwoScopesAboveItReceivesLabelOnlyIfAvailableAsAnotherType() async throws {
		// `Child` is built two scopes beneath `Middle`, inside the function that builds `Inner`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(user: User, promoted: Promoted) { self.user = user; self.promoted = promoted }
				    @Received let user: User
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(user: Draft?, inner: Inner) { self.user = user; self.inner = inner }
				    @Received(onlyIfAvailable: true) let user: Draft?
				    @Instantiated let inner: Inner
				}
				""",
				"""
				@Instantiable
				public final class Inner: Instantiable {
				    public init(child: Child) { self.child = child }
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(user: User?) { self.user = user }
				    @Received(onlyIfAvailable: true) let user: User?
				}
				""",
				"""
				@Instantiable
				public final class User: Instantiable {
				    public init() {}
				}

				public final class Draft {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            user: (() -> User)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init(),
		            user_Draft: Draft? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user: user,
		                promoted: promoted
		            )
		            self.user_Draft = user_Draft
		        }

		        var user: (() -> User)? { __safeDI_storage.user }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }
		        let user_Draft: Draft?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user: (() -> User)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.user = user
		                self.promoted = promoted
		            }

		            let user: (() -> User)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let user_Draft: Draft? = safeDIOverrides.user_Draft
		        let user = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { User() }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let inner: Inner = __safeDI_inner(safeDIOverrides: safeDIOverrides.inner)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(user_Draft, inner) } else { Middle(user: user_Draft, inner: inner) }
		        }
		        func __safeDI_inner(safeDIOverrides: Inner.SafeDIMockConfiguration) -> Inner {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(user) } else { Child(user: user) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(child) } else { Inner(child: child) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middle) } else { Promoted(middle: middle) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(user: user, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsUpperReceive_whenTypeItBuildsDeclaresLabelAboveTypeThatReceivesItOnlyIfAvailableAsAnotherType() async throws {
		// `Inner` declares `user: User`, which is what `Child` reads, so `Middle`'s override is rebound under the label
		// inside the function that builds `Middle`, as for any receive whose form the mock renames.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(user: User, promoted: Promoted) { self.user = user; self.promoted = promoted }
				    @Received let user: User
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(user: Draft?, inner: Inner) { self.user = user; self.inner = inner }
				    @Received(onlyIfAvailable: true) let user: Draft?
				    @Instantiated let inner: Inner
				}
				""",
				"""
				@Instantiable
				public final class Inner: Instantiable {
				    public init(user: User, child: Child) { self.user = user; self.child = child }
				    @Instantiated let user: User
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(user: User?) { self.user = user }
				    @Received(onlyIfAvailable: true) let user: User?
				}
				""",
				"""
				@Instantiable
				public final class User: Instantiable {
				    public init() {}
				}

				public final class Draft {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            user: (() -> User)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init(),
		            user_Draft: Draft? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user: user,
		                promoted: promoted
		            )
		            self.user_Draft = user_Draft
		        }

		        var user: (() -> User)? { __safeDI_storage.user }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }
		        let user_Draft: Draft?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user: (() -> User)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.user = user
		                self.promoted = promoted
		            }

		            let user: (() -> User)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let user_Draft: Draft? = safeDIOverrides.user_Draft
		        let user = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { User() }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let inner: Inner = __safeDI_inner(safeDIOverrides: safeDIOverrides.inner)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(user_Draft, inner) } else { Middle(user: user_Draft, inner: inner) }
		        }
		        func __safeDI_inner(safeDIOverrides: Inner.SafeDIMockConfiguration) -> Inner {
		            let user = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { User() }
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(user) } else { Child(user: user) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(user, child) } else { Inner(user: user, child: child) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middle) } else { Promoted(middle: middle) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(user: user, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesLowerReceiveTheBindingOfTheMock_whenTypeInMockedTypesTreeReceivesLabelOnlyIfAvailableAboveTypeItBuildsThatReceivesItOnlyIfAvailableAsTypeTheMockBinds() async throws {
		// The mock binds the `user: User` that `Promoted` requires beside `Screen`'s own tree, which `Child` reads.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(middle: Middle, promoted: Promoted) { self.middle = middle; self.promoted = promoted }
				    @Instantiated let middle: Middle
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(user: User) { self.user = user }
				    @Received let user: User
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(user: Draft?, child: Child) { self.user = user; self.child = child }
				    @Received(onlyIfAvailable: true) let user: Draft?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(user: User?) { self.user = user }
				    @Received(onlyIfAvailable: true) let user: User?
				}
				""",
				"""
				@Instantiable
				public final class User: Instantiable {
				    public init() {}
				}

				public final class Draft {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            user: (() -> User)? = nil,
		            middle: Middle.SafeDIMockConfiguration = .init(),
		            promoted: ((User) -> Promoted)? = nil,
		            user_Draft: Draft? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user: user,
		                middle: middle,
		                promoted: promoted
		            )
		            self.user_Draft = user_Draft
		        }

		        var user: (() -> User)? { __safeDI_storage.user }
		        var middle: Middle.SafeDIMockConfiguration { __safeDI_storage.middle }
		        var promoted: ((User) -> Promoted)? { __safeDI_storage.promoted }
		        let user_Draft: Draft?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user: (() -> User)?,
		                middle: Middle.SafeDIMockConfiguration,
		                promoted: ((User) -> Promoted)?
		            ) {
		                self.user = user
		                self.middle = middle
		                self.promoted = promoted
		            }

		            let user: (() -> User)?
		            let middle: Middle.SafeDIMockConfiguration
		            let promoted: ((User) -> Promoted)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let user_Draft: Draft? = safeDIOverrides.user_Draft
		        let user = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { User() }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(user) } else { Child(user: user) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(user_Draft, child) } else { Middle(user: user_Draft, child: child) }
		        }
		        let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		        let promoted = if let safeDIBuilder = safeDIOverrides.promoted { safeDIBuilder(user) } else { Promoted(user: user) }
		        return Screen(middle: middle, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesAliasTheBindingOfTheMock_whenTypeInPromotedDependencysTreeAliasesLabelOnlyIfAvailableAsTypeTheMockBindsBesideReceivingItOnlyIfAvailableAsAnotherType() async throws {
		// `Middle`'s alias reads the `user: User` the mock binds, and its receive of `user: Draft?` its own override.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(user: User, promoted: Promoted) { self.user = user; self.promoted = promoted }
				    @Received let user: User
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(currentUser: User?, user: Draft?) { self.currentUser = currentUser; self.user = user }
				    @Received(fulfilledByDependencyNamed: "user", ofType: User.self, onlyIfAvailable: true) let currentUser: User?
				    @Received(onlyIfAvailable: true) let user: Draft?
				}
				""",
				"""
				@Instantiable
				public final class User: Instantiable {
				    public init() {}
				}

				public final class Draft {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            user: (() -> User)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init(),
		            user_Draft: Draft? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user: user,
		                promoted: promoted
		            )
		            self.user_Draft = user_Draft
		        }

		        var user: (() -> User)? { __safeDI_storage.user }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }
		        let user_Draft: Draft?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user: (() -> User)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.user = user
		                self.promoted = promoted
		            }

		            let user: (() -> User)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let user_Draft: Draft? = safeDIOverrides.user_Draft
		        let user = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { User() }
		        func __safeDI_middle(safeDIBuilder: ((User?, Draft?) -> Middle)?) -> Middle {
		            let currentUser: User? = user // Declared as Middle.currentUser
		            return if let safeDIBuilder { safeDIBuilder(currentUser, user_Draft) } else { Middle(currentUser: currentUser, user: user_Draft) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIBuilder: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middle) } else { Promoted(middle: middle) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(user: user, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesLowerReceiveTheBindingOfTheMock_whenInstantiatedTypeReceivesLabelOnlyIfAvailableAboveTypeItBuildsThatReceivesItOnlyIfAvailableAsTypeTheMockBinds() async throws {
		// `Middle` is built by an `Instantiator`, whose builder function passes it its override by name.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(user: User, promoted: Promoted) { self.user = user; self.promoted = promoted }
				    @Received let user: User
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(middleBuilder: Instantiator<Middle>) { self.middleBuilder = middleBuilder }
				    @Instantiated let middleBuilder: Instantiator<Middle>
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(user: Draft?, child: Child) { self.user = user; self.child = child }
				    @Received(onlyIfAvailable: true) let user: Draft?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(user: User?) { self.user = user }
				    @Received(onlyIfAvailable: true) let user: User?
				}
				""",
				"""
				@Instantiable
				public final class User: Instantiable {
				    public init() {}
				}

				public final class Draft {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            user: (() -> User)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init(),
		            user_Draft: Draft? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user: user,
		                promoted: promoted
		            )
		            self.user_Draft = user_Draft
		        }

		        var user: (() -> User)? { __safeDI_storage.user }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }
		        let user_Draft: Draft?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user: (() -> User)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.user = user
		                self.promoted = promoted
		            }

		            let user: (() -> User)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let user_Draft: Draft? = safeDIOverrides.user_Draft
		        let user = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { User() }
		        func __safeDI_middleBuilder(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(user) } else { Child(user: user) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(user_Draft, child) } else { Middle(user: user_Draft, child: child) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let middleBuilder = Instantiator<Middle> {
		                __safeDI_middleBuilder(safeDIOverrides: safeDIOverrides.middleBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middleBuilder) } else { Promoted(middleBuilder: middleBuilder) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(user: user, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesLowerReceiveTheBindingOfTheMock_whenTypeInPublicMocksPromotedDependencysTreeReceivesLabelOnlyIfAvailableAboveTypeItBuildsThatReceivesItOnlyIfAvailableAsTypeTheMockBinds() async throws {
		// A public mock takes `Middle`'s `user: Draft?` as a parameter, which it passes `Middle` by name.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    public init(user: User, promoted: Promoted) { self.user = user; self.promoted = promoted }
				    @Received public let user: User
				    @Received public let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated public let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(user: Draft?, child: Child) { self.user = user; self.child = child }
				    @Received(onlyIfAvailable: true) public let user: Draft?
				    @Instantiated public let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(user: User?) { self.user = user }
				    @Received(onlyIfAvailable: true) public let user: User?
				}
				""",
				"""
				@Instantiable
				public final class User: Instantiable {
				    public init() {}
				}

				public final class Draft {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            user: (() -> User)? = nil,
		            promoted: __safeDI_Promoted_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user: user,
		                promoted: promoted
		            )
		        }

		        public var user: (() -> User)? { __safeDI_storage.user }
		        public var promoted: __safeDI_Promoted_MockConfiguration { __safeDI_storage.promoted }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user: (() -> User)?,
		                promoted: __safeDI_Promoted_MockConfiguration
		            ) {
		                self.user = user
		                self.promoted = promoted
		            }

		            let user: (() -> User)?
		            let promoted: __safeDI_Promoted_MockConfiguration
		        }
		    }

		    public static func mock(
		        promoted: Promoted? = nil,
		        user: User? = nil,
		        user_Draft: Draft? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        Screen.__safeDI_mock(promoted: promoted, user: user, user_Draft: user_Draft, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        promoted: Promoted? = nil,
		        user: User? = nil,
		        user_Draft: Draft? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let user = if let user { user } else { if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { User() } }
		        func __safeDI_middle(safeDIOverrides: __safeDI_Middle_MockConfiguration) -> Middle {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(user) } else { Child(user: user) }
		            return Middle.__safeDI_init(user: user_Draft, child: child, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        func __safeDI_promoted(safeDIOverrides: __safeDI_Promoted_MockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		            return Promoted.__safeDI_init(middle: middle, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let promoted: Promoted = if let promoted { promoted } else { __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted) }
		        return Screen(user: user, promoted: promoted)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_mock_23867305D587FCE5 {}
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesLowerReceiveTheInstanceOfTheMocksWrapper_whenTypeInPromotedDependencysTreeReceivesLabelOnlyIfAvailableAboveTypeItBuildsThatReceivesInstanceOfLabelOnlyIfAvailable() async throws {
		// `Child` reads the instance of the `LazilyInstantiated<User>` the mock binds as `user`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(user: LazilyInstantiated<User>, promoted: Promoted) { self.user = user; self.promoted = promoted }
				    @Received let user: LazilyInstantiated<User>
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(user: Draft?, child: Child) { self.user = user; self.child = child }
				    @Received(onlyIfAvailable: true) let user: Draft?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(user: User?) { self.user = user }
				    @Received(onlyIfAvailable: true) let user: User?
				}
				""",
				"""
				@Instantiable
				public final class User: Instantiable {
				    public init() {}
				}

				public final class Draft {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            user: (() -> User)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init(),
		            user_Draft: Draft? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user: user,
		                promoted: promoted
		            )
		            self.user_Draft = user_Draft
		        }

		        var user: (() -> User)? { __safeDI_storage.user }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }
		        let user_Draft: Draft?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user: (() -> User)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.user = user
		                self.promoted = promoted
		            }

		            let user: (() -> User)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let user_Draft: Draft? = safeDIOverrides.user_Draft
		        func __safeDI_user(safeDIBuilder: (() -> User)?) -> User {
		            if let safeDIBuilder { safeDIBuilder() } else { User() }
		        }
		        let user = LazilyInstantiated<User> {
		            __safeDI_user(safeDIBuilder: safeDIOverrides.user)
		        }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(user.instance) } else { Child(user: user.instance) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(user_Draft, child) } else { Middle(user: user_Draft, child: child) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middle) } else { Promoted(middle: middle) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(user: user, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_rebindsUpperReceive_whenTypeItBuildsAliasesLabelOnlyIfAvailableAsTheTypeItReceives() async throws {
		// `Child`'s alias reads the override `Middle` reads, by its name, so nothing beneath `Middle` reads the label by
		// name, and `Middle`'s override is rebound under the label inside the function that builds `Middle`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(user: User, promoted: Promoted) { self.user = user; self.promoted = promoted }
				    @Received let user: User
				    @Received let promoted: Promoted
				}
				""",
				"""
				@Instantiable
				public final class Promoted: Instantiable {
				    public init(middle: Middle) { self.middle = middle }
				    @Instantiated let middle: Middle
				}
				""",
				"""
				@Instantiable
				public final class Middle: Instantiable {
				    public init(user: Draft?, child: Child) { self.user = user; self.child = child }
				    @Received(onlyIfAvailable: true) let user: Draft?
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(draft: Draft?) { self.draft = draft }
				    @Received(fulfilledByDependencyNamed: "user", ofType: Draft.self, onlyIfAvailable: true) let draft: Draft?
				}
				""",
				"""
				@Instantiable
				public final class User: Instantiable {
				    public init() {}
				}

				public final class Draft {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            user: (() -> User)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init(),
		            user_Draft: Draft? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user: user,
		                promoted: promoted
		            )
		            self.user_Draft = user_Draft
		        }

		        var user: (() -> User)? { __safeDI_storage.user }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }
		        let user_Draft: Draft?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user: (() -> User)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.user = user
		                self.promoted = promoted
		            }

		            let user: (() -> User)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let user_Draft: Draft? = safeDIOverrides.user_Draft
		        let user = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { User() }
		        func __safeDI_middle(safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let child: Child = __safeDI_child(safeDIBuilder: safeDIOverrides.child)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(user_Draft, child) } else { Middle(user: user_Draft, child: child) }
		        }
		        func __safeDI_child(safeDIBuilder: ((Draft?) -> Child)?) -> Child {
		            let draft: Draft? = user_Draft // Declared as Child.draft
		            return if let safeDIBuilder { safeDIBuilder(draft) } else { Child(draft: draft) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middle) } else { Promoted(middle: middle) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(user: user, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilBeneathChildBeingBuilt_whenAnotherCallOfItsTypeSeesTheMockRootsBinding() async throws {
		// `Holder` is built by `First`’s builder, where `Badge` reads the mock root’s `holder`, and by `Second` as `holder`,
		// which hides the mock root’s from `Badge` while it is being built: `Badge` is passed `nil` there. `Second` declares
		// the label again, so the facts’ reads of `Second` hold none of it, though its call decides what `Badge` sees.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(first: First, second: Second) { self.first = first; self.second = second }
				    @Instantiated let first: First
				    @Instantiated let second: Second
				}
				""",
				"""
				@Instantiable
				public final class First: Instantiable {
				    public init(holderBuilder: Instantiator<Holder>) { self.holderBuilder = holderBuilder }
				    @Instantiated let holderBuilder: Instantiator<Holder>
				}
				""",
				"""
				@Instantiable
				public final class Second: Instantiable {
				    public init(holder: Holder) { self.holder = holder }
				    @Instantiated let holder: Holder
				}
				""",
				"""
				@Instantiable
				public final class Holder: Instantiable {
				    public init(badgeBuilder: Instantiator<Badge>) { self.badgeBuilder = badgeBuilder }
				    @Instantiated let badgeBuilder: Instantiator<Badge>
				}
				""",
				"""
				@Instantiable
				public final class Badge: Instantiable {
				    public init(holder: Holder?) { self.holder = holder }
				    @Received(onlyIfAvailable: true) let holder: Holder?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            first: First.SafeDIMockConfiguration = .init(),
		            second: Second.SafeDIMockConfiguration = .init(),
		            holder: Holder? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                first: first,
		                second: second
		            )
		            self.holder = holder
		        }

		        var first: First.SafeDIMockConfiguration { __safeDI_storage.first }
		        var second: Second.SafeDIMockConfiguration { __safeDI_storage.second }
		        let holder: Holder?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                first: First.SafeDIMockConfiguration,
		                second: Second.SafeDIMockConfiguration
		            ) {
		                self.first = first
		                self.second = second
		            }

		            let first: First.SafeDIMockConfiguration
		            let second: Second.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let holder: Holder? = safeDIOverrides.holder
		        func __safeDI_holderBuilder(holder: Holder?, safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let badgeBuilder = Instantiator<Badge> {
		                __safeDI_badgeBuilder(holder: holder, safeDIBuilder: safeDIOverrides.badgeBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(badgeBuilder) } else { Holder(badgeBuilder: badgeBuilder) }
		        }
		        func __safeDI_badgeBuilder(holder: Holder?, safeDIBuilder: ((Holder?) -> Badge)?) -> Badge {
		            if let safeDIBuilder { safeDIBuilder(holder) } else { Badge(holder: holder) }
		        }
		        func __safeDI_first(safeDIOverrides: First.SafeDIMockConfiguration) -> First {
		            let holderBuilder = Instantiator<Holder> {
		                __safeDI_holderBuilder(holder: holder, safeDIOverrides: safeDIOverrides.holderBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holderBuilder) } else { First(holderBuilder: holderBuilder) }
		        }
		        let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		        func __safeDI_second(safeDIOverrides: Second.SafeDIMockConfiguration) -> Second {
		            let holder: Holder = __safeDI_holderBuilder(holder: nil, safeDIOverrides: safeDIOverrides.holder)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holder) } else { Second(holder: holder) }
		        }
		        let second: Second = __safeDI_second(safeDIOverrides: safeDIOverrides.second)
		        return Root(first: first, second: second)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNil_whenRenameOnlyIfAvailableUnderItsOwnLabelIsBeneathDeclarationOfTheLabelWithAnotherType() async throws {
		// `Step` declares `service` as another type, which hides any `service` above it from `Home`. No type requires that one, so an
		// app passes `Home` `nil`, and the mock does too, with no override for it.
		let fixture = wrappedServiceFixtureTypes + [
			"""
			@Instantiable(generateMock: true)
			public final class Step: Instantiable {
			    public init(service: OtherService, home: Home) {
			        self.service = service
			        self.home = home
			    }

			    @Instantiated let service: OtherService
			    @Instantiated let home: Home
			}
			""",
			seamFixtureType(named: "Home", isFinalClass: true, declarations: [ownLabelRenameDeclaration]),
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.mockFiles["Step+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Step {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            service: (() -> OtherService)? = nil,
		            home: ((AnyService?) -> Home)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service,
		                home: home
		            )
		        }

		        var service: (() -> OtherService)? { __safeDI_storage.service }
		        var home: ((AnyService?) -> Home)? { __safeDI_storage.home }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: (() -> OtherService)?,
		                home: ((AnyService?) -> Home)?
		            ) {
		                self.service = service
		                self.home = home
		            }

		            let service: (() -> OtherService)?
		            let home: ((AnyService?) -> Home)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Step {
		        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { OtherService() }
		        func __safeDI_home(safeDIBuilder: ((AnyService?) -> Home)?) -> Home {
		            let service: AnyService? = nil // Declared as Home.service
		            return if let safeDIBuilder { safeDIBuilder(service) } else { Home(service: service) }
		        }
		        let home: Home = __safeDI_home(safeDIBuilder: safeDIOverrides.home)
		        return Step(service: service, home: home)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Step+SafeDIMock.swift"] ?? "")")
	}

	@Test
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenTypeThatBuildsItDeclaresLabelAsAnotherType() async throws {
		// `Panel` declares `analytics` as another type above `Chart`, so an app gives that `Chart` `nil` whatever stands above
		// `Screen`. The `Chart` of `Header` has nothing between, and a test can set what it receives.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(panel: Panel, header: Header) { self.panel = panel; self.header = header }
				    @Instantiated let panel: Panel
				    @Instantiated let header: Header
				}
				""",
				"""
				@Instantiable
				public final class Panel: Instantiable {
				    public init(analytics: DraftAnalytics, chart: Chart) { self.analytics = analytics; self.chart = chart }
				    @Instantiated let analytics: DraftAnalytics
				    @Instantiated let chart: Chart
				}
				""",
				"""
				@Instantiable
				public final class Header: Instantiable {
				    public init(chart: Chart) { self.chart = chart }
				    @Instantiated let chart: Chart
				}
				""",
				"""
				@Instantiable
				public final class Chart: Instantiable {
				    public init(analytics: Analytics?) { self.analytics = analytics }
				    @Received(onlyIfAvailable: true) let analytics: Analytics?
				}
				""",
				"""
				@Instantiable
				public final class Analytics: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class DraftAnalytics: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            header: Header.SafeDIMockConfiguration = .init(),
		            analytics: Analytics? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                header: header
		            )
		            self.analytics = analytics
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        var header: Header.SafeDIMockConfiguration { __safeDI_storage.header }
		        let analytics: Analytics?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                header: Header.SafeDIMockConfiguration
		            ) {
		                self.panel = panel
		                self.header = header
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let header: Header.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let analytics: Analytics? = safeDIOverrides.analytics
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let analytics = if let safeDIBuilder = safeDIOverrides.analytics { safeDIBuilder() } else { DraftAnalytics() }
		            let chart = if let safeDIBuilder = safeDIOverrides.chart { safeDIBuilder(nil) } else { Chart(analytics: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(analytics, chart) } else { Panel(analytics: analytics, chart: chart) }
		        }
		        let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		        func __safeDI_header(safeDIOverrides: Header.SafeDIMockConfiguration) -> Header {
		            let chart = if let safeDIBuilder = safeDIOverrides.chart { safeDIBuilder(analytics) } else { Chart(analytics: analytics) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(chart) } else { Header(chart: chart) }
		        }
		        let header: Header = __safeDI_header(safeDIOverrides: safeDIOverrides.header)
		        return Screen(panel: panel, header: header)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenItsFormIsOnlyForwardedToMockedTypeThatReceivesTypeAboveIt() async throws {
		// An app builds `Panel` above `Profile`, with a `user: Draft` there, so the `Row` of `Panel` gets `nil` and not the `User` that
		// `Profile` forwards.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public final class User { public init() {} }
				""",
				"""
				public final class Draft { public init() {} }
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Profile: Instantiable {
				    public init(user: User, panel: Panel) { self.user = user; self.panel = panel }
				    @Forwarded let user: User
				    @Received let panel: Panel
				}
				""",
				"""
				@Instantiable
				public final class Panel: Instantiable {
				    public init(user: Draft, row: Row) { self.user = user; self.row = row }
				    @Received let user: Draft
				    @Instantiated let row: Row
				}
				""",
				"""
				@Instantiable
				public final class Row: Instantiable {
				    public init(user: User?) { self.user = user }
				    @Received(onlyIfAvailable: true) let user: User?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Profile+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Profile {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration
		            ) {
		                self.panel = panel
		            }

		            let panel: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        user: User,
		        user_Draft: Draft,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Profile {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let row = if let safeDIBuilder = safeDIOverrides.row { safeDIBuilder(nil) } else { Row(user: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(user_Draft, row) } else { Panel(user: user_Draft, row: row) }
		        }
		        let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		        return Profile(user: user, panel: panel)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Profile+SafeDIMock.swift"] ?? "")")
	}

	@Test
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenLoopBuildsMockedTypeBeneathItsDeclarationOfAnotherType() async throws {
		// Each `Screen` that `Row` builds stands beneath `Row`’s own `token`, which is no `Draft`, so it gets `nil`, as in an app. The first
		// `Screen` gets what a test sets.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public final class Draft { public init() {} }
				""",
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(rowBuilder: Instantiator<Row>, token: Draft?) { self.rowBuilder = rowBuilder; self.token = token }
				    @Instantiated let rowBuilder: Instantiator<Row>
				    @Received(onlyIfAvailable: true) let token: Draft?
				}
				""",
				"""
				@Instantiable
				public final class Row: Instantiable {
				    public init(token: Token, store: Store, screenBuilder: Instantiator<Screen>) { self.token = token; self.store = store; self.screenBuilder = screenBuilder }
				    @Instantiated let token: Token
				    @Instantiated let store: Store
				    @Instantiated let screenBuilder: Instantiator<Screen>
				}
				""",
				"""
				@Instantiable
				public final class Store: Instantiable {
				    public init(token: Token?) { self.token = token }
				    @Received(onlyIfAvailable: true) let token: Token?
				}
				""",
				"""
				@Instantiable
				public final class Token: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            rowBuilder: Row.SafeDIMockConfiguration = .init(),
		            token: Draft? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                rowBuilder: rowBuilder
		            )
		            self.token = token
		        }

		        var rowBuilder: Row.SafeDIMockConfiguration { __safeDI_storage.rowBuilder }
		        let token: Draft?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                rowBuilder: Row.SafeDIMockConfiguration
		            ) {
		                self.rowBuilder = rowBuilder
		            }

		            let rowBuilder: Row.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let token: Draft? = safeDIOverrides.token
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_rowBuilder(__safeDI_entered: __safeDI_Entered<Row.SafeDIMockConfiguration>) -> Row {
		            let token = if let safeDIBuilder = __safeDI_entered.configuration.token { safeDIBuilder() } else { Token() }
		            let store = if let safeDIBuilder = __safeDI_entered.configuration.store { safeDIBuilder(token) } else { Store(token: token) }
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.screenBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(token, store, screenBuilder) } else { Row(token: token, store: store, screenBuilder: screenBuilder) }
		        }
		        func __safeDI_screenBuilder(__safeDI_entered: __safeDI_Entered<Screen.SafeDIMockConfiguration>) -> Screen {
		            let rowBuilder = Instantiator<Row> {
		                __safeDI_rowBuilder(__safeDI_entered: __safeDI_entered.entering(0, Row.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(rowBuilder, nil) } else { Screen(rowBuilder: rowBuilder, token: nil) }
		        }
		        let rowBuilder = Instantiator<Row> {
		            __safeDI_rowBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.rowBuilder))
		        }
		        return Screen(rowBuilder: rowBuilder, token: token)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Instantiator<Row>, Draft?) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Row>, Draft?) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Instantiator<Row>, Draft?) -> Screen)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Instantiator<Row>, Draft?) -> Screen)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	mutating func mock_passesInstanceOfSendableLazyValue_whenRenameAndReceiveOnlyIfAvailableInReceivedDependencysTreeReadWhatMockedTypeForwards() async throws {
		// An app builds `Feed` above `Screen`, where `session` is the `SendableLazilyInstantiated<Session>` that `Feed` requires. `Row` reads
		// its instance under another name and `Footer` only if available, and neither gets the `session` that `Screen` forwards. `Header`,
		// which `Screen` builds, does.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(session: Session, feed: Feed, header: Header) { self.session = session; self.feed = feed; self.header = header }
				    @Forwarded let session: Session
				    @Received let feed: Feed
				    @Instantiated let header: Header
				}
				""",
				"""
				@Instantiable
				public final class Feed: Instantiable {
				    public init(session: SendableLazilyInstantiated<Session>, row: Row, footer: Footer) { self.session = session; self.row = row; self.footer = footer }
				    @Received let session: SendableLazilyInstantiated<Session>
				    @Instantiated let row: Row
				    @Instantiated let footer: Footer
				}
				""",
				"""
				@Instantiable
				public final class Row: Instantiable {
				    public init(current: Session) { self.current = current }
				    @Received(fulfilledByDependencyNamed: "session", ofType: Session.self) let current: Session
				}
				""",
				"""
				@Instantiable
				public final class Footer: Instantiable {
				    public init(session: Session?) { self.session = session }
				    @Received(onlyIfAvailable: true) let session: Session?
				}
				""",
				"""
				@Instantiable
				public final class Header: Instantiable {
				    public init(session: Session) { self.session = session }
				    @Received let session: Session
				}
				""",
				"""
				@Instantiable
				public final class Session: Instantiable, Sendable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session_SendableLazilyInstantiated__Session: (@Sendable () -> Session)? = nil,
		            header: ((Session) -> Header)? = nil,
		            feed: Feed.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session_SendableLazilyInstantiated__Session: session_SendableLazilyInstantiated__Session,
		                header: header,
		                feed: feed
		            )
		        }

		        var session_SendableLazilyInstantiated__Session: (@Sendable () -> Session)? { __safeDI_storage.session_SendableLazilyInstantiated__Session }
		        var header: ((Session) -> Header)? { __safeDI_storage.header }
		        var feed: Feed.SafeDIMockConfiguration { __safeDI_storage.feed }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session_SendableLazilyInstantiated__Session: (@Sendable () -> Session)?,
		                header: ((Session) -> Header)?,
		                feed: Feed.SafeDIMockConfiguration
		            ) {
		                self.session_SendableLazilyInstantiated__Session = session_SendableLazilyInstantiated__Session
		                self.header = header
		                self.feed = feed
		            }

		            let session_SendableLazilyInstantiated__Session: (@Sendable () -> Session)?
		            let header: ((Session) -> Header)?
		            let feed: Feed.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        @Sendable nonisolated func __safeDI_session(safeDIBuilder: (() -> Session)?) -> Session {
		            if let safeDIBuilder { safeDIBuilder() } else { Session() }
		        }
		        let __safeDI_session_SendableLazilyInstantiated__Session__overrides = safeDIOverrides.session_SendableLazilyInstantiated__Session
		        let session_SendableLazilyInstantiated__Session = SendableLazilyInstantiated<Session> {
		            __safeDI_session(safeDIBuilder: __safeDI_session_SendableLazilyInstantiated__Session__overrides)
		        }
		        let header = if let safeDIBuilder = safeDIOverrides.header { safeDIBuilder(session) } else { Header(session: session) }
		        func __safeDI_row(safeDIBuilder: ((Session) -> Row)?) -> Row {
		            let current: Session = session_SendableLazilyInstantiated__Session.instance // Declared as Row.current
		            return if let safeDIBuilder { safeDIBuilder(current) } else { Row(current: current) }
		        }
		        func __safeDI_feed(safeDIOverrides: Feed.SafeDIMockConfiguration) -> Feed {
		            let row: Row = __safeDI_row(safeDIBuilder: safeDIOverrides.row)
		            let footer = if let safeDIBuilder = safeDIOverrides.footer { safeDIBuilder(session_SendableLazilyInstantiated__Session.instance) } else { Footer(session: session_SendableLazilyInstantiated__Session.instance) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session_SendableLazilyInstantiated__Session, row, footer) } else { Feed(session: session_SendableLazilyInstantiated__Session, row: row, footer: footer) }
		        }
		        let feed: Feed = __safeDI_feed(safeDIOverrides: safeDIOverrides.feed)
		        return Screen(session: session, feed: feed, header: header)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	// MARK: Growth Tests

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_collectsRequiredFormsWithWorkLinearInTheLayers_whenEachTypeOfALayerBuildsEveryTypeOfTheNext() async throws {
		// Two types in each layer build both types of the next, so the ways to the last layer double with each layer. Every
		// type is read once, and the one form that the last layer requires crosses every instantiation once.
		var counts = [Int: Int]()
		for layerCount in [5, 10, 20] {
			var swiftFileContent = [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(title: Int?, left0: Left0, right0: Right0) { self.title = title; self.left0 = left0; self.right0 = right0 }
				    @Received(onlyIfAvailable: true) let title: Int?
				    @Instantiated let left0: Left0
				    @Instantiated let right0: Right0
				}
				""",
			]
			for layer in 0..<layerCount {
				for side in ["Left", "Right"] {
					swiftFileContent.append(layer == layerCount - 1
						? """
						@Instantiable
						public final class \(side)\(layer): Instantiable {
						    public init(title: String) { self.title = title }
						    @Received let title: String
						}
						"""
						: """
						@Instantiable
						public final class \(side)\(layer): Instantiable {
						    public init(left\(layer + 1): Left\(layer + 1), right\(layer + 1): Right\(layer + 1)) { self.left\(layer + 1) = left\(layer + 1); self.right\(layer + 1) = right\(layer + 1) }
						    @Instantiated let left\(layer + 1): Left\(layer + 1)
						    @Instantiated let right\(layer + 1): Right\(layer + 1)
						}
						""")
				}
			}
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: swiftFileContent,
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where work.step == .collectingRequiredFormsOfMockTree {
				counts[layerCount, default: 0] += work.elementCount
			}
		}
		#expect(counts == [5: 6 * 5 - 1, 10: 6 * 10 - 1, 20: 6 * 20 - 1])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_answersWithInstancesOfWrappersWithWorkLinearInReceivedDependencies_whenEachRequiresLazyValueOfForwardedLabel() async throws {
		// Each `Feed` that `Screen` receives reads the two forms of `session` that its own tree holds, so one more costs as much as
		// the one before.
		var counts = [Int: Int]()
		for feedCount in [5, 10, 20] {
			let feeds = 0..<feedCount
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: [
						"""
						@Instantiable(generateMock: true)
						public final class Screen: Instantiable {
						    public init(session: Session, \(feeds.map { "feed\($0): Feed\($0)" }.joined(separator: ", "))) { fatalError() }
						    @Forwarded let session: Session
						    \(feeds.map { "@Received let feed\($0): Feed\($0)" }.joined(separator: "\n    "))
						}
						""",
						"""
						@Instantiable
						public final class Row: Instantiable {
						    public init(session: Session) { self.session = session }
						    @Received let session: Session
						}
						""",
						"""
						@Instantiable
						public final class Session: Instantiable {
						    public init() {}
						}
						""",
					] + feeds.map { feed in
						"""
						@Instantiable
						public final class Feed\(feed): Instantiable {
						    public init(session: LazilyInstantiated<Session>, row: Row) { self.session = session; self.row = row }
						    @Received let session: LazilyInstantiated<Session>
						    @Instantiated let row: Row
						}
						"""
					},
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where work.step == .answeringReadsFromAbove {
				counts[feedCount, default: 0] += work.elementCount
			}
		}
		#expect(counts == [5: 18 * 5 + 8, 10: 18 * 10 + 8, 20: 18 * 20 + 8])
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
