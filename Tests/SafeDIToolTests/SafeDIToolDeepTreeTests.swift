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

/// Dependency trees and chains of received dependencies far deeper than a concurrency thread's stack holds
/// recursion for. Tests run on such threads, half a megabyte on Apple platforms, and a debug build spends kilobytes
/// of stack on a level of a recursive walk, so these chains are deeper than any walk, build, or release of a tree
/// could go while it recursed per level.
struct SafeDIToolDeepTreeTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Dependency Tree Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesDependencyTree_whenTwoHundredFeaturesEachInstantiateTheNextThroughAnInstantiator() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.featureChain(depth: 200, rootAttribute: "@Instantiable(isRoot: true)", featuresAreConstant: false),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// The time the compiler takes for nested builder functions grows exponentially with their depth, so the chain of twenty below is compiled instead.
			skipCompileVerification: true,
		)

		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == Self.instantiatorChainDependencyTree(depth: 200))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesDependencyTree_whenFifteenHundredFeaturesEachInstantiateTheNextThroughAnInstantiator() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.featureChain(depth: 1_500, rootAttribute: "@Instantiable(isRoot: true)", featuresAreConstant: false),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// The time the compiler takes for nested builder functions grows exponentially with their depth, so the chain of twenty below is compiled instead.
			skipCompileVerification: true,
		)

		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == Self.instantiatorChainDependencyTree(depth: 1_500))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesDependencyTreeThatCompiles_whenTwentyFeaturesEachInstantiateTheNextThroughAnInstantiator() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.featureChain(depth: 20, rootAttribute: "@Instantiable(isRoot: true)", featuresAreConstant: false),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == Self.instantiatorChainDependencyTree(depth: 20))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesDependencyTree_whenTwoHundredFeaturesEachInstantiateTheNextBesideALazilyInstantiatedDependency() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.featureChain(depth: 200, rootAttribute: "@Instantiable(isRoot: true)", featuresAreConstant: true),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// The time the compiler takes for nested builder functions grows exponentially with their depth, so only the chains of twenty are compiled.
			skipCompileVerification: true,
		)

		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == Self.constantChainDependencyTree(depth: 200))
		// The lazily instantiated dependency has every scope analyzed for the warning it has none of.
		#expect(output.warnings.isEmpty)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesDependencyTree_whenFunctionALazyCycleClosesOnBuildsAChainOfOneHundredTwentyFeatures() async throws {
		// The tree walks this function's body, the whole chain: deeper than the 81 to 106 levels at which a recursive walk
		// overflowed a concurrency thread's stack on a Mac. The tree's own build of this shape grows faster than the chain
		// (45 s at 200 features, 8 s at 100), so the chain is not longer.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.chainInsideLazyCycle(depth: 120),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// The time the compiler takes for nested builder functions grows exponentially with their depth.
			skipCompileVerification: true,
		)

		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == Self.chainInsideLazyCycleDependencyTree(depth: 120))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_closesCycleOnLazilyInstantiatedDeclaration_whenDeclarationIsDeeperThanStacksWalkedWithoutIndex() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.chainEndingInLazyCycle(depth: 40),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == Self.chainEndingInLazyCycleDependencyTree(depth: 40))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesDependencyTree_whenEachOfTwoHundredSiblingsReceivesTheNext() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.receivedChain(length: 200),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		let services = (0..<200).map { "service\($0)" }
		var lines = [
			"extension Root {",
			"    public init() {",
			"        let service199 = Service199()",
		]
		for index in (0..<199).reversed() {
			lines.append("        let service\(index) = Service\(index)(service\(index + 1): service\(index + 1))")
		}
		lines += [
			"        self.init(\(services.map { "\($0): \($0)" }.joined(separator: ", ")))",
			"    }",
			"}",
		]
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == Self.fileHeader + lines.joined(separator: "\n"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesDependencyTree_whenTwoHundredFeaturesEachReceiveTheInstantiatorThatBuildsThem() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.selfReceivingFeatureChain(depth: 200),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// The time the compiler takes for nested builder functions grows exponentially with their depth, so the chain of twenty below is compiled instead.
			skipCompileVerification: true,
		)

		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == Self.selfReceivingChainDependencyTree(depth: 200))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesDependencyTreeThatCompiles_whenTwentyFeaturesEachReceiveTheInstantiatorThatBuildsThem() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.selfReceivingFeatureChain(depth: 20),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == Self.selfReceivingChainDependencyTree(depth: 20))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesDependencyTree_whenEachOfTwoHundredSiblingInstantiatorsReceivesTheNextInALoop() async throws {
		let length = 200
		let builders = (0..<length).map { (label: "builder\($0)", type: "Instantiator<Screen\($0)>") }
		var swiftFileContent = [
			"""
			@Instantiable(isRoot: true)
			public struct Root: Instantiable {
			    public init(\(builders.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			\(builders.map { "    @Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			""",
		]
		for index in 0..<length {
			let next = (index + 1) % length
			swiftFileContent.append("""
			@Instantiable
			public struct Screen\(index): Instantiable {
			    public init(builder\(next): Instantiator<Screen\(next)>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let builder\(next): Instantiator<Screen\(next)>
			}
			""")
		}
		let output = try await executeSafeDIToolTest(
			swiftFileContent: swiftFileContent,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		var lines = [
			"extension Root {",
			"    public init() {",
		]
		for index in 0..<length {
			let next = (index + 1) % length
			lines += [
				"        func __safeDI_builder\(index)() -> Screen\(index) {",
				"            let builder\(next) = Instantiator<Screen\(next)>(__safeDI_builder\(next))",
				"            return Screen\(index)(builder\(next): builder\(next))",
				"        }",
				"        let builder\(index) = Instantiator<Screen\(index)>(__safeDI_builder\(index))",
			]
		}
		lines += [
			"        self.init(\(builders.map { "\($0.label): \($0.label)" }.joined(separator: ", ")))",
			"    }",
			"}",
		]
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == Self.fileHeader + lines.joined(separator: "\n"))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_ordersEachSiblingAgainstOnlyTheSiblingsItReceives_whenEachOfManySiblingsReceivesThePreviousOnlyIfAvailable() async throws {
		// The root orders its children once: each child once, and the one sibling its receive only if available names,
		// which the child looks up by property. Testing every sibling for each child grew with the square of the children.
		var steps = [Int: Int]()
		for length in [100, 200, 400] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.onlyIfAvailableReceivedChain(length: length),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
			for work in workTotals.recorded where work.step == .orderingSiblings {
				steps[length, default: 0] += work.elementCount
			}
		}
		#expect(steps == [100: 2 * 100 - 1, 200: 2 * 200 - 1, 400: 2 * 400 - 1])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_collectsEachChildsReceivesWithWorkLinearInTheChildren_whenMockedRootInstantiatesManySiblingsEachReceivingThePrevious() async throws {
		// The walk of received properties looks each receive of a child up in the root's declarations. Subtracting the
		// root's declarations for each child read every one of them each time, which grew with the square of the children.
		// The walk may run more than once a tree, so the work is checked to grow by the same amount for each added hundred
		// children, which a count that grows with the square does not.
		let steps = try await countedWork(of: .collectingReceivedPropertiesOfChild, forChainsOfLengths: [100, 200, 300])
		#expect(steps[100, default: 0] > 0)
		#expect(steps[300, default: 0] - steps[200, default: 0] == steps[200, default: 0] - steps[100, default: 0])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_checksForwardedPropertiesWithWorkLinearInTheChildren_whenMockedRootInstantiatesManySiblingsEachReceivingThePrevious() async throws {
		// The check of the forwarded properties of what the mock's tree builds finds each child's dependency by property in
		// an index of the root's dependencies. Scanning the dependencies for each child grew with the square of the children.
		let steps = try await countedWork(of: .checkingForwardedPropertiesOfMockTree, forChainsOfLengths: [100, 200, 300])
		#expect(steps == [100: 2 * 100, 200: 2 * 200, 300: 2 * 300])
	}

	// MARK: Mock Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesMock_whenTypeWhoseMockIsGeneratedStartsAChainOfFifteenHundredFeaturesEachInstantiatingTheNext() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.featureChain(depth: 1_500, rootAttribute: "@Instantiable(generateMock: true)", featuresAreConstant: false),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// The time the compiler takes for nested builder functions grows exponentially with their depth, so the chain of twenty below is compiled instead.
			skipCompileVerification: true,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == Self.instantiatorChainMock(depth: 1_500))
		#expect(output.mockConfigurationFile == Self.instantiatorChainMockConfiguration(depth: 1_500))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesMockThatCompiles_whenTypeWhoseMockIsGeneratedStartsAChainOfTwentyFeaturesEachInstantiatingTheNext() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.featureChain(depth: 20, rootAttribute: "@Instantiable(generateMock: true)", featuresAreConstant: false),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == Self.instantiatorChainMock(depth: 20))
		#expect(output.mockConfigurationFile == Self.instantiatorChainMockConfiguration(depth: 20))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_writesMock_whenTypeWhoseMockIsGeneratedStartsAChainOfOneThousandFeaturesEachInstantiatingTheNextThroughASendableInstantiatorOnAHalfMegabyteStack() async throws {
		// Each feature's function reads its override as a member of its parent's, a path as deep as the feature, which the
		// generator compares, hashes and spells once per feature: on a half-megabyte stack, as on Apple platforms, a walk
		// that recursed per member overflowed it.
		let output = try await withHalfMegabyteStack {
			try await executeSafeDIToolTest(
				swiftFileContent: Self.sendableFeatureChain(depth: 1_000),
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// The chain of five below is compiled instead: the mock spells a path as deep as each feature, so its code grows with the square of the depth.
				skipCompileVerification: true,
			)
		}

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == Self.sendableInstantiatorChainMock(depth: 1_000))
		#expect(output.mockConfigurationFile == Self.sendableInstantiatorChainMockConfiguration(depth: 1_000))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_writesMockThatCompiles_whenTypeWhoseMockIsGeneratedStartsAChainOfFiveFeaturesEachInstantiatingTheNextThroughASendableInstantiator() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: Self.sendableFeatureChain(depth: 5),
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == Self.sendableInstantiatorChainMock(depth: 5))
		#expect(output.mockConfigurationFile == Self.sendableInstantiatorChainMockConfiguration(depth: 5))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_readsEachNodesParentChainOnce_whenTypeWhoseMockIsGeneratedStartsAChainOfFeaturesEachInstantiatingTheNext() async throws {
		// Whether each node of the root's world reads its overrides beneath a child of a `@Sendable` function that captures
		// the local is answered once per node, folding each one-parent chain from the root down: one step per node, the root,
		// `service`, and each feature. Asking each node again walked its chain up to the root, so the steps grew with the
		// square of the depth.
		var steps = [Int: Int]()
		for depth in [100, 200, 400] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.featureChain(depth: depth, rootAttribute: "@Instantiable(generateMock: true)", featuresAreConstant: false),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// The chain of twenty above is compiled: the compiler's time grows exponentially with the depth of nested builder functions.
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where work.step == .readingOverridesLocalParentChain {
				steps[depth, default: 0] += work.elementCount
			}
		}
		#expect(steps == [100: 2 + 100, 200: 2 + 200, 400: 2 + 400])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_climbsEachNodesParentChainToSendableNodeOnce_whenTypeWhoseMockIsGeneratedStartsAChainOfFeaturesEachInstantiatingTheNext() async throws {
		// Whether each node of the root's world lies beneath a node built in a `@Sendable` function that is handed its
		// configuration is answered once per node, climbing each one-parent chain once. Asking each node again climbed its
		// chain up to the root, so the steps grew with the square of the depth.
		var steps = [Int: Int]()
		for depth in [100, 200, 400] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.featureChain(depth: depth, rootAttribute: "@Instantiable(generateMock: true)", featuresAreConstant: false),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// The chain of twenty above is compiled: the compiler's time grows exponentially with the depth of nested builder functions.
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where work.step == .climbingToSendableNodeHandedItsConfiguration {
				steps[depth, default: 0] += work.elementCount
			}
		}
		#expect(steps == [100: 2 + 100, 200: 2 + 200, 400: 2 + 400])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_findsEachNodesAncestorsBuiltInSendableFunctionOnce_whenTypeWhoseMockIsGeneratedStartsAChainOfFeaturesEachDeclaringAPropertyNothingFulfills() async throws {
		// Whether a property nothing fulfills, declared by each feature of the chain, is built in a `@Sendable` function or
		// beneath one is answered once per node of the root's world, folded ahead of its walk. Asking each such node walked
		// every ancestor up to the root, so the steps grew with the square of the depth.
		var steps = [Int: Int]()
		for depth in [100, 200, 400] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.featureChainDeclaringPropertiesNothingFulfills(depth: depth),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// The compiler's time grows exponentially with the depth of nested builder functions.
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where work.step == .findingAncestorsBuiltInSendableFunction {
				steps[depth, default: 0] += work.elementCount
			}
		}
		// One step per declaration of the world (the root, `helper`, and each feature with its `missing` property) and one per
		// parent edge; `helper` has no child to hand itself down to.
		#expect(steps == [100: 3 + 4 * 100, 200: 3 + 4 * 200, 400: 3 + 4 * 400])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_findsCapturedOverridesLocalsOncePerWorld_whenTypeWhoseMockIsGeneratedBuildsManySendableBuilders() async throws {
		// The locals of the mock root's children that capture their own overrides local are found once per world, each child
		// once, so the steps grow with the number of children, not with its square.
		var steps = [Int: Int]()
		for width in [100, 200, 400] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.rootBuildingSendableBuilders(width: width),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// The output's size grows with the width; its compiling is checked by the mock suites' small graphs.
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where work.step == .findingCapturedOverridesLocals {
				steps[width, default: 0] += work.elementCount
			}
		}
		#expect(steps == [100: 100, 200: 200, 400: 400])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_answersEachPublicMockNodesExtractionStartOnce_whenPublicMockBuildsAChainOfSendableBuildersEachBuildingTheNext() async throws {
		// Where each node of a public mock's world starts the extraction its overrides are read in is answered once per
		// world, each walk up the parents read by every node beneath it. Asking each node, and each parent of a node, again
		// climbed its chain up to the root, so the steps grew with the square of the depth.
		var steps = [Int: Int]()
		for depth in [100, 200, 400] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.sendableBuilderChain(depth: depth, rootAttribute: "@Instantiable(generateMock: .public)", rootDeclaration: "public struct Root: Instantiable", tagParameter: nil),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// The output's size grows with the depth; its compiling is checked by the mock suites' small graphs.
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where work.step == .answeringPublicMockActorExtractionStarts {
				steps[depth, default: 0] += work.elementCount
			}
		}
		let (shallow, middle, deep) = try (#require(steps[100]), #require(steps[200]), #require(steps[400]))
		#expect(shallow > 0)
		#expect(deep - middle == 2 * (middle - shallow))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_climbsToActorArgumentOncePerNode_whenActorWhoseMockIsGeneratedIsSentAChainOfTypesEachTakingSendableAutoclosureDefault() async throws {
		// Whether each node of an internal mock's world is built for an actor's argument is answered once per node, every
		// node a walk up the first parents climbs answered with it. Asking each node again climbed its chain up to the actor,
		// so the steps grew with the square of the depth.
		var steps = [Int: Int]()
		for depth in [100, 200, 400] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.sendableBuilderChain(depth: depth, rootAttribute: "@Instantiable(generateMock: true)", rootDeclaration: "public actor Root: Instantiable", tagParameter: "tag: @autoclosure @escaping @Sendable () -> String = \"tag\""),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// The output's size grows with the depth; its compiling is checked by the mock suites' small graphs.
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where work.step == .climbingToActorArgument {
				steps[depth, default: 0] += work.elementCount
			}
		}
		#expect(steps == [100: 100, 200: 200, 400: 400])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let fileHeader = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.


	"""

	/// The source of `Root`, which instantiates the first of `depth` features, each of which instantiates the next but
	/// the last, which instantiates a `LazilyInstantiated<LazyService>`. `LazyService` holds an `Instantiator` of `Back`,
	/// which instantiates `lazyService: LazyService` again and so closes a cycle on the lazily instantiated declaration's
	/// instance, deeper in the stack than a stack walked without an index holds entries.
	private static func chainEndingInLazyCycle(depth: Int) -> [String] {
		var swiftFileContent = [
			"""
			@Instantiable(isRoot: true)
			public struct Root: Instantiable {
			    public init(feature0: Feature0) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let feature0: Feature0
			}
			""",
			"""
			@Instantiable
			public struct LazyService: Instantiable {
			    public init(backBuilder: Instantiator<Back>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let backBuilder: Instantiator<Back>
			}
			""",
			"""
			@Instantiable
			public struct Back: Instantiable {
			    public init(lazyService: LazyService) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let lazyService: LazyService
			}
			""",
		]
		for index in 0..<depth {
			let (label, type) = index + 1 < depth ? ("feature\(index + 1)", "Feature\(index + 1)") : ("lazyService", "LazilyInstantiated<LazyService>")
			swiftFileContent.append("""
			@Instantiable
			public struct Feature\(index): Instantiable {
			    public init(\(label): \(type)) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let \(label): \(type)
			}
			""")
		}
		return swiftFileContent
	}

	/// The dependency tree of `chainEndingInLazyCycle(depth:)`.
	private static func chainEndingInLazyCycleDependencyTree(depth: Int) -> String {
		var lines = [
			"extension Root {",
			"    public init() {",
		]
		// Every builder function is declared in the root's body, and `Back` closes the cycle by calling the lazily
		// instantiated declaration's builder function.
		for index in 1..<depth {
			lines.append("        func __safeDI_feature\(index)() -> Feature\(index) {")
			if index == depth - 1 {
				lines.append("            let lazyService = LazilyInstantiated<LazyService>(__safeDI_lazyService)")
				lines.append("            return Feature\(index)(lazyService: lazyService)")
			} else {
				lines.append("            let feature\(index + 1): Feature\(index + 1) = __safeDI_feature\(index + 1)()")
				lines.append("            return Feature\(index)(feature\(index + 1): feature\(index + 1))")
			}
			lines.append("        }")
		}
		lines += [
			"        func __safeDI_lazyService() -> LazyService {",
			"            let backBuilder = Instantiator<Back>(__safeDI_backBuilder)",
			"            return LazyService(backBuilder: backBuilder)",
			"        }",
			"        func __safeDI_backBuilder() -> Back {",
			"            let lazyService: LazyService = __safeDI_lazyService()",
			"            return Back(lazyService: lazyService)",
			"        }",
			"        func __safeDI_feature0() -> Feature0 {",
			"            let feature1: Feature1 = __safeDI_feature1()",
			"            return Feature0(feature1: feature1)",
			"        }",
			"        let feature0: Feature0 = __safeDI_feature0()",
			"        self.init(feature0: feature0)",
			"    }",
			"}",
		]
		return fileHeader + lines.joined(separator: "\n")
	}

	/// Four spaces for each of `level` levels of indentation.
	private static func indentation(_ level: Int) -> String {
		String(repeating: "    ", count: level)
	}

	/// The source of `Root`, whose generated mock builds `width` children, each a `SendableInstantiator<Leaf>` built in a
	/// `@Sendable` function that captures its overrides local, and of `Leaf`, which builds a `Detail`.
	/// The source of `Root`, declared as `rootDeclaration` with `rootAttribute`, which instantiates `Worker0`, and of
	/// `depth` workers, `Sendable` classes each of which instantiates the next but the last, taking `tagParameter`, where given, first.
	/// Under a root that is a struct, each worker is built through a `SendableInstantiator`, in a `@Sendable` function;
	/// under an actor, in line, for the actor's argument.
	private static func sendableBuilderChain(depth: Int, rootAttribute: String, rootDeclaration: String, tagParameter: String?) -> [String] {
		let isActor = rootDeclaration.contains("actor")
		func propertyType(ofWorker index: Int) -> String {
			isActor ? "Worker\(index)" : "SendableInstantiator<Worker\(index)>"
		}
		var swiftFileContent = [
			"""
			\(rootAttribute)
			\(rootDeclaration) {
			    public init(worker0: \(propertyType(ofWorker: 0))) {
			        self.worker0 = worker0
			    }

			    @Instantiated let worker0: \(propertyType(ofWorker: 0))
			}
			""",
		]
		for index in 0..<depth {
			let parameters = [tagParameter, index + 1 < depth ? "worker\(index + 1): \(propertyType(ofWorker: index + 1))" : nil].compactMap(\.self).joined(separator: ", ")
			let nextWorkerDeclaration = index + 1 < depth ? "\n    @Instantiated let worker\(index + 1): \(propertyType(ofWorker: index + 1))" : ""
			swiftFileContent.append("""
			@Instantiable
			public final class Worker\(index): Instantiable, Sendable {
			    public init(\(parameters)) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }
			\(nextWorkerDeclaration)
			}
			""")
		}
		return swiftFileContent
	}

	private static func rootBuildingSendableBuilders(width: Int) -> [String] {
		let labels = (0..<width).map { "leafBuilder\($0)" }
		return [
			"""
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(\(labels.map { "\($0): SendableInstantiator<Leaf>" }.joined(separator: ", "))) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			\(labels.map { "    @Instantiated let \($0): SendableInstantiator<Leaf>" }.joined(separator: "\n"))
			}
			""",
			"""
			@Instantiable
			public struct Leaf: Instantiable, Sendable {
			    public init(detail: Detail) {}

			    @Instantiated let detail: Detail
			}
			""",
			"""
			@Instantiable
			public struct Detail: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
	}

	/// The source of `Root`, which instantiates `Service` and `Feature0`, of `Service`, and of `depth` features, each of
	/// which receives `Service` and instantiates the next feature but the last. A root of constant features also
	/// instantiates a `LazilyInstantiated<LazyService>`. Features are instantiated through an `Instantiator` otherwise.
	private static func featureChain(depth: Int, rootAttribute: String, featuresAreConstant: Bool) -> [String] {
		func propertyType(ofFeature index: Int) -> String {
			featuresAreConstant ? "Feature\(index)" : "Instantiator<Feature\(index)>"
		}
		let lazyServiceParameter = featuresAreConstant ? ", lazyService: LazilyInstantiated<LazyService>" : ""
		let lazyServiceDeclaration = featuresAreConstant ? "\n    @Instantiated let lazyService: LazilyInstantiated<LazyService>" : ""
		var swiftFileContent = [
			"""
			\(rootAttribute)
			public struct Root: Instantiable {
			    public init(service: Service, feature0: \(propertyType(ofFeature: 0))\(lazyServiceParameter)) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let service: Service
			    @Instantiated let feature0: \(propertyType(ofFeature: 0))\(lazyServiceDeclaration)
			}
			""",
			"""
			@Instantiable
			public struct Service: Instantiable {
			    public init() {}
			}
			""",
		]
		if featuresAreConstant {
			swiftFileContent.append("""
			@Instantiable
			public struct LazyService: Instantiable {
			    public init() {}
			}
			""")
		}
		for index in 0..<depth {
			let nextFeatureParameter = index + 1 < depth ? ", feature\(index + 1): \(propertyType(ofFeature: index + 1))" : ""
			let nextFeatureDeclaration = index + 1 < depth ? "\n    @Instantiated let feature\(index + 1): \(propertyType(ofFeature: index + 1))" : ""
			swiftFileContent.append("""
			@Instantiable
			public struct Feature\(index): Instantiable {
			    public init(service: Service\(nextFeatureParameter)) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let service: Service\(nextFeatureDeclaration)
			}
			""")
		}
		return swiftFileContent
	}

	/// The source of `Root`, whose mock is generated and which instantiates `Service` and a `SendableInstantiator` of the
	/// first of `depth` features, each of which receives `Service` and instantiates a `SendableInstantiator` of the next
	/// but the last. Every type is `Sendable`.
	private static func sendableFeatureChain(depth: Int) -> [String] {
		var swiftFileContent = [
			"""
			@Instantiable(generateMock: true)
			public struct Root: Instantiable, Sendable {
			    public init(service: Service, feature0: SendableInstantiator<Feature0>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let service: Service
			    @Instantiated let feature0: SendableInstantiator<Feature0>
			}
			""",
			"""
			@Instantiable
			public struct Service: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		for index in 0..<depth {
			let nextFeatureParameter = index + 1 < depth ? ", feature\(index + 1): SendableInstantiator<Feature\(index + 1)>" : ""
			let nextFeatureDeclaration = index + 1 < depth ? "\n    @Instantiated let feature\(index + 1): SendableInstantiator<Feature\(index + 1)>" : ""
			swiftFileContent.append("""
			@Instantiable
			public struct Feature\(index): Instantiable, Sendable {
			    public init(service: Service\(nextFeatureParameter)) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let service: Service\(nextFeatureDeclaration)
			}
			""")
		}
		return swiftFileContent
	}

	/// The mock of `Root` in a chain of `depth` features instantiated through a `SendableInstantiator`: each feature's
	/// `@Sendable` function captures the local `Feature0`'s overrides are read into, and reads its own as a member of its
	/// parent's, so each path is as deep as its feature. The output grows with the square of the depth, so it is built
	/// line by line rather than spelled.
	private static func sendableInstantiatorChainMock(depth: Int) -> String {
		var lines = [
			"#if DEBUG",
			"extension Root {",
			"    /// Overrides for the mock dependency tree.",
			"    struct SafeDIOverrides {",
			"        init(",
			"            service: (() -> Service)? = nil,",
			"            feature0: Feature0.SafeDIMockConfiguration = .init()",
			"        ) {",
			"            __safeDI_storage = __safeDI_Storage(",
			"                service: service,",
			"                feature0: feature0",
			"            )",
			"        }",
			"",
			"        var service: (() -> Service)? { __safeDI_storage.service }",
			"        var feature0: Feature0.SafeDIMockConfiguration { __safeDI_storage.feature0 }",
			"",
			"        private let __safeDI_storage: __safeDI_Storage",
			"",
			"        private final class __safeDI_Storage {",
			"            init(",
			"                service: (() -> Service)?,",
			"                feature0: Feature0.SafeDIMockConfiguration",
			"            ) {",
			"                self.service = service",
			"                self.feature0 = feature0",
			"            }",
			"",
			"            let service: (() -> Service)?",
			"            let feature0: Feature0.SafeDIMockConfiguration",
			"        }",
			"    }",
			"",
			"    static func mock(",
			"        safeDIOverrides: SafeDIOverrides = .init()",
			"    ) -> Root {",
			"        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { Service() }",
			"        let __safeDI_feature0__overrides = safeDIOverrides.feature0",
		]
		// Laid out from node records, each feature but the first is a `@Sendable` function at the mock's top level, the
		// last reading its override closure, and `Feature0`'s comes last.
		var overrides = "__safeDI_feature0__overrides"
		for index in 1..<(depth - 1) {
			overrides += ".feature\(index)"
			lines += [
				"        @Sendable nonisolated func __safeDI_feature\(index)() -> Feature\(index) {",
				"            let feature\(index + 1) = SendableInstantiator<Feature\(index + 1)>(__safeDI_feature\(index + 1))",
				"            return if let safeDIBuilder = \(overrides).safeDIBuilder { safeDIBuilder(service, feature\(index + 1)) } else { Feature\(index)(service: service, feature\(index + 1): feature\(index + 1)) }",
				"        }",
			]
		}
		overrides += ".feature\(depth - 1)"
		lines += [
			"        @Sendable nonisolated func __safeDI_feature\(depth - 1)() -> Feature\(depth - 1) {",
			"            if let safeDIBuilder = \(overrides) { safeDIBuilder(service) } else { Feature\(depth - 1)(service: service) }",
			"        }",
			"        @Sendable nonisolated func __safeDI_feature0() -> Feature0 {",
			"            let feature1 = SendableInstantiator<Feature1>(__safeDI_feature1)",
			"            return if let safeDIBuilder = __safeDI_feature0__overrides.safeDIBuilder { safeDIBuilder(service, feature1) } else { Feature0(service: service, feature1: feature1) }",
			"        }",
			"        let feature0 = SendableInstantiator<Feature0>(__safeDI_feature0)",
			"        return Root(service: service, feature0: feature0)",
			"    }",
			"}",
			"#endif",
		]
		return fileHeader + lines.joined(separator: "\n")
	}

	/// The configurations of the features in a chain of `depth` features instantiated through a `SendableInstantiator`:
	/// one for each feature that instantiates another, the deepest first.
	private static func sendableInstantiatorChainMockConfiguration(depth: Int) -> String {
		let extensions = (0..<(depth - 1)).reversed().map { index in
			let nextFeature = "feature\(index + 1)"
			let nextFeatureType = index + 2 < depth
				? "Feature\(index + 1).SafeDIMockConfiguration"
				: "(@Sendable (Service) -> Feature\(index + 1))?"
			let nextFeatureDefault = index + 2 < depth ? ".init()" : "nil"
			let builderType = "(@Sendable (Service, SendableInstantiator<Feature\(index + 1)>) -> Feature\(index))?"
			return """
			extension Feature\(index) {
			    /// Configuration for how this type is constructed within a mock tree.
			    nonisolated struct SafeDIMockConfiguration: Sendable {
			        init(
			            \(nextFeature): \(nextFeatureType) = \(nextFeatureDefault),
			            _ safeDIBuilder: \(builderType) = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                \(nextFeature): \(nextFeature),
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var \(nextFeature): \(nextFeatureType) { __safeDI_storage.\(nextFeature) }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: \(builderType) { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage: Sendable {
			            init(
			                \(nextFeature): \(nextFeatureType),
			                safeDIBuilder: \(builderType)
			            ) {
			                self.\(nextFeature) = \(nextFeature)
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let \(nextFeature): \(nextFeatureType)
			            let safeDIBuilder: \(builderType)
			        }
			    }
			}
			"""
		}
		return fileHeader + "#if DEBUG\n" + extensions.joined(separator: "\n\n") + "\n#endif\n"
	}

	/// The source of `Root`, whose mock is generated and which instantiates a `SendableInstantiator` of `Helper`, so that
	/// its world folds which nodes are built in a `@Sendable` function, and an `Instantiator` of the first of `depth`
	/// features, each of which instantiates an `Instantiator` of the next but the last, and declares a `Missing?` only if
	/// available that nothing fulfills, which the mock binds from an override.
	private static func featureChainDeclaringPropertiesNothingFulfills(depth: Int) -> [String] {
		var swiftFileContent = [
			"""
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(feature0: Instantiator<Feature0>, helper: SendableInstantiator<Helper>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let feature0: Instantiator<Feature0>
			    @Instantiated let helper: SendableInstantiator<Helper>
			}
			""",
			"""
			@Instantiable
			public struct Helper: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			public struct Missing {}
			""",
		]
		for index in 0..<depth {
			let nextFeatureParameter = index + 1 < depth ? ", feature\(index + 1): Instantiator<Feature\(index + 1)>" : ""
			let nextFeatureDeclaration = index + 1 < depth ? "\n    @Instantiated let feature\(index + 1): Instantiator<Feature\(index + 1)>" : ""
			swiftFileContent.append("""
			@Instantiable
			public struct Feature\(index): Instantiable {
			    public init(missing\(index): Missing?\(nextFeatureParameter)) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated(onlyIfAvailable: true) let missing\(index): Missing?\(nextFeatureDeclaration)
			}
			""")
		}
		return swiftFileContent
	}

	/// The source of `Root`, which instantiates `Cycle`, of `Cycle`, which instantiates `Feature0` and an
	/// `Instantiator<Reopener>`, of `Reopener`, which instantiates `Cycle` again, closing a lazy cycle on its function, and
	/// of `depth` features, each of which instantiates the next but the last.
	private static func chainInsideLazyCycle(depth: Int) -> [String] {
		var swiftFileContent = [
			"""
			@Instantiable(isRoot: true)
			public struct Root: Instantiable {
			    public init(cycle: Cycle) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let cycle: Cycle
			}
			""",
			"""
			@Instantiable
			public struct Cycle: Instantiable {
			    public init(feature0: Feature0, reopenerBuilder: Instantiator<Reopener>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let feature0: Feature0
			    @Instantiated let reopenerBuilder: Instantiator<Reopener>
			}
			""",
			"""
			@Instantiable
			public struct Reopener: Instantiable {
			    public init(cycle: Cycle) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let cycle: Cycle
			}
			""",
		]
		for index in 0..<depth {
			let nextFeatureParameter = index + 1 < depth ? "feature\(index + 1): Feature\(index + 1)" : ""
			let nextFeatureDeclaration = index + 1 < depth ? "\n\n    @Instantiated let feature\(index + 1): Feature\(index + 1)" : ""
			swiftFileContent.append("""
			@Instantiable
			public struct Feature\(index): Instantiable {
			    public init(\(nextFeatureParameter)) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }\(nextFeatureDeclaration)
			}
			""")
		}
		return swiftFileContent
	}

	/// The tree `chainInsideLazyCycle(depth:)` generates: every builder function at the root's level, as the type key lays
	/// the functions out.
	private static func chainInsideLazyCycleDependencyTree(depth: Int) -> String {
		var lines = [
			"extension Root {",
			"    public init() {",
			"        func __safeDI_cycle() -> Cycle {",
			"            let feature0: Feature0 = __safeDI_feature0()",
			"            let reopenerBuilder = Instantiator<Reopener>(__safeDI_reopenerBuilder)",
			"            return Cycle(feature0: feature0, reopenerBuilder: reopenerBuilder)",
			"        }",
			"        func __safeDI_reopenerBuilder() -> Reopener {",
			"            let cycle: Cycle = __safeDI_cycle()",
			"            return Reopener(cycle: cycle)",
			"        }",
		]
		for index in 0..<(depth - 1) {
			lines.append("        func __safeDI_feature\(index)() -> Feature\(index) {")
			if index + 2 < depth {
				lines.append("            let feature\(index + 1): Feature\(index + 1) = __safeDI_feature\(index + 1)()")
			} else {
				lines.append("            let feature\(index + 1) = Feature\(index + 1)()")
			}
			lines.append("            return Feature\(index)(feature\(index + 1): feature\(index + 1))")
			lines.append("        }")
		}
		lines.append("        let cycle: Cycle = __safeDI_cycle()")
		lines.append("        self.init(cycle: cycle)")
		lines.append("    }")
		lines.append("}")
		return fileHeader + lines.joined(separator: "\n")
	}

	/// The source of `Root`, which instantiates `Feature0` through an `Instantiator`, and of `depth` features, each of which
	/// receives the instantiator that builds it and instantiates the next feature but the last through an `Instantiator`.
	private static func selfReceivingFeatureChain(depth: Int) -> [String] {
		var swiftFileContent = [
			"""
			@Instantiable(isRoot: true)
			public struct Root: Instantiable {
			    public init(feature0: Instantiator<Feature0>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let feature0: Instantiator<Feature0>
			}
			""",
		]
		for index in 0..<depth {
			let nextFeatureParameter = index + 1 < depth ? ", feature\(index + 1): Instantiator<Feature\(index + 1)>" : ""
			let nextFeatureDeclaration = index + 1 < depth ? "\n    @Instantiated let feature\(index + 1): Instantiator<Feature\(index + 1)>" : ""
			swiftFileContent.append("""
			@Instantiable
			public struct Feature\(index): Instantiable {
			    public init(feature\(index): Instantiator<Feature\(index)>\(nextFeatureParameter)) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let feature\(index): Instantiator<Feature\(index)>\(nextFeatureDeclaration)
			}
			""")
		}
		return swiftFileContent
	}

	/// The dependency tree of `selfReceivingFeatureChain(depth:)`: a builder function for each feature, nested in the
	/// function that builds the feature before it, which starts by wrapping itself again for the feature it builds.
	private static func selfReceivingChainDependencyTree(depth: Int) -> String {
		var lines = [
			"extension Root {",
			"    public init() {",
		]
		for index in 0..<depth {
			lines.append("\(indentation(2 + index))func __safeDI_feature\(index)() -> Feature\(index) {")
			lines.append("\(indentation(3 + index))let feature\(index) = Instantiator<Feature\(index)>(__safeDI_feature\(index))")
		}
		lines.append("\(indentation(2 + depth))return Feature\(depth - 1)(feature\(depth - 1): feature\(depth - 1))")
		for index in (0..<depth).reversed() {
			lines.append("\(indentation(2 + index))}")
			lines.append("\(indentation(2 + index))let feature\(index) = Instantiator<Feature\(index)>(__safeDI_feature\(index))")
			if index > 0 {
				lines.append("\(indentation(2 + index))return Feature\(index - 1)(feature\(index - 1): feature\(index - 1), feature\(index): feature\(index))")
			}
		}
		lines += [
			"        self.init(feature0: feature0)",
			"    }",
			"}",
		]
		return fileHeader + lines.joined(separator: "\n")
	}

	/// The source of `Root`, which instantiates `length` services, each of which but the last receives the next.
	private static func receivedChain(length: Int) -> [String] {
		let services = (0..<length).map { (label: "service\($0)", type: "Service\($0)") }
		var swiftFileContent = [
			"""
			@Instantiable(isRoot: true)
			public struct Root: Instantiable {
			    public init(\(services.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			\(services.map { "    @Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			""",
		]
		for index in 0..<length {
			if index + 1 < length {
				swiftFileContent.append("""
				@Instantiable
				public struct Service\(index): Instantiable {
				    public init(service\(index + 1): Service\(index + 1)) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let service\(index + 1): Service\(index + 1)
				}
				""")
			} else {
				swiftFileContent.append("""
				@Instantiable
				public struct Service\(index): Instantiable {
				    public init() {}
				}
				""")
			}
		}
		return swiftFileContent
	}

	/// A root that instantiates `length` services, each receiving the one before it only if available.
	private static func onlyIfAvailableReceivedChain(length: Int) -> [String] {
		let services = (0..<length).map { (label: "service\($0)", type: "Service\($0)") }
		var swiftFileContent = [
			"""
			@Instantiable(isRoot: true)
			public struct Root: Instantiable {
			    public init(\(services.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			\(services.map { "    @Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			""",
		]
		for index in 0..<length {
			if index > 0 {
				swiftFileContent.append("""
				@Instantiable
				public struct Service\(index): Instantiable {
				    public init(service\(index - 1): Service\(index - 1)?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received(onlyIfAvailable: true) let service\(index - 1): Service\(index - 1)?
				}
				""")
			} else {
				swiftFileContent.append("""
				@Instantiable
				public struct Service\(index): Instantiable {
				    public init() {}
				}
				""")
			}
		}
		return swiftFileContent
	}

	/// The work of `step` in a run over `receivedSiblingChain(length:)` for each of `lengths`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func countedWork(of step: GenerationWork.Step, forChainsOfLengths lengths: [Int]) async throws -> [Int: Int] {
		var steps = [Int: Int]()
		for length in lengths {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: Self.receivedSiblingChain(length: length),
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// Only the counted work is checked.
					skipCompileVerification: true,
				)
			}
			for work in workTotals.recorded where work.step == step {
				steps[length, default: 0] += work.elementCount
			}
		}
		return steps
	}

	/// A root whose mock is generated, instantiating `length` siblings, each of which after the first receives the one
	/// before it.
	private static func receivedSiblingChain(length: Int) -> [String] {
		let services = (0..<length).map { (label: "service\($0)", type: "Service\($0)") }
		var swiftFileContent = [
			"""
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(\(services.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			\(services.map { "    @Instantiated let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			""",
		]
		for index in 0..<length {
			if index > 0 {
				swiftFileContent.append("""
				@Instantiable
				public struct Service\(index): Instantiable {
				    public init(service\(index - 1): Service\(index - 1)) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let service\(index - 1): Service\(index - 1)
				}
				""")
			} else {
				swiftFileContent.append("""
				@Instantiable
				public struct Service\(index): Instantiable {
				    public init() {}
				}
				""")
			}
		}
		return swiftFileContent
	}

	/// The dependency tree of a chain of `depth` features instantiated through an `Instantiator`: a builder function
	/// for each feature, each declared in the root's body.
	private static func instantiatorChainDependencyTree(depth: Int) -> String {
		var lines = [
			"extension Root {",
			"    public init() {",
			"        let service = Service()",
		]
		// Every builder function is declared in the root's body, the one each feature's own wrapper calls first.
		for index in Array(1..<depth) + [0] {
			lines.append("        func __safeDI_feature\(index)() -> Feature\(index) {")
			if index == depth - 1 {
				lines.append("            Feature\(index)(service: service)")
			} else {
				lines.append("            let feature\(index + 1) = Instantiator<Feature\(index + 1)>(__safeDI_feature\(index + 1))")
				lines.append("            return Feature\(index)(service: service, feature\(index + 1): feature\(index + 1))")
			}
			lines.append("        }")
		}
		lines += [
			"        let feature0 = Instantiator<Feature0>(__safeDI_feature0)",
			"        self.init(service: service, feature0: feature0)",
			"    }",
			"}",
		]
		return fileHeader + lines.joined(separator: "\n")
	}

	/// The dependency tree of a chain of `depth` constant features beside a lazily instantiated `LazyService`: a builder
	/// function for each feature that instantiates another, each declared in the root's body.
	private static func constantChainDependencyTree(depth: Int) -> String {
		var lines = [
			"extension Root {",
			"    public init() {",
			"        let service = Service()",
		]
		// Every builder function is declared in the root's body; the last feature is built in place by the one before it.
		for index in Array(1..<(depth - 1)) + [0] {
			lines.append("        func __safeDI_feature\(index)() -> Feature\(index) {")
			if index == depth - 2 {
				lines.append("            let feature\(index + 1) = Feature\(index + 1)(service: service)")
			} else {
				lines.append("            let feature\(index + 1): Feature\(index + 1) = __safeDI_feature\(index + 1)()")
			}
			lines.append("            return Feature\(index)(service: service, feature\(index + 1): feature\(index + 1))")
			lines.append("        }")
		}
		lines += [
			"        let feature0: Feature0 = __safeDI_feature0()",
			"        func __safeDI_lazyService() -> LazyService {",
			"            LazyService()",
			"        }",
			"        let lazyService = LazilyInstantiated<LazyService>(__safeDI_lazyService)",
			"        self.init(service: service, feature0: feature0, lazyService: lazyService)",
			"    }",
			"}",
		]
		return fileHeader + lines.joined(separator: "\n")
	}

	/// The mock of `Root` for a chain of `depth` features instantiated through an `Instantiator`.
	private static func instantiatorChainMock(depth: Int) -> String {
		var lines = [
			"#if DEBUG",
			"extension Root {",
			"    /// Overrides for the mock dependency tree.",
			"    struct SafeDIOverrides {",
			"        init(",
			"            service: (() -> Service)? = nil,",
			"            feature0: Feature0.SafeDIMockConfiguration = .init()",
			"        ) {",
			"            __safeDI_storage = __safeDI_Storage(",
			"                service: service,",
			"                feature0: feature0",
			"            )",
			"        }",
			"",
			"        var service: (() -> Service)? { __safeDI_storage.service }",
			"        var feature0: Feature0.SafeDIMockConfiguration { __safeDI_storage.feature0 }",
			"",
			"        private let __safeDI_storage: __safeDI_Storage",
			"",
			"        private final class __safeDI_Storage {",
			"            init(",
			"                service: (() -> Service)?,",
			"                feature0: Feature0.SafeDIMockConfiguration",
			"            ) {",
			"                self.service = service",
			"                self.feature0 = feature0",
			"            }",
			"",
			"            let service: (() -> Service)?",
			"            let feature0: Feature0.SafeDIMockConfiguration",
			"        }",
			"    }",
			"",
			"    static func mock(",
			"        safeDIOverrides: SafeDIOverrides = .init()",
			"    ) -> Root {",
			"        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { Service() }",
		]
		// Laid out from node records, each feature but the last is a function at the mock's top level that builds the next
		// feature's `Instantiator`, the last feature's function reads its override closure, and `Feature0`'s comes last.
		for index in 1..<(depth - 1) {
			lines += [
				"        func __safeDI_feature\(index)(safeDIOverrides: Feature\(index).SafeDIMockConfiguration) -> Feature\(index) {",
				"            let feature\(index + 1) = Instantiator<Feature\(index + 1)> {",
				"                __safeDI_feature\(index + 1)(safeDIOverrides: safeDIOverrides.feature\(index + 1))",
				"            }",
				"            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(service, feature\(index + 1)) } else { Feature\(index)(service: service, feature\(index + 1): feature\(index + 1)) }",
				"        }",
			]
		}
		lines += [
			"        func __safeDI_feature\(depth - 1)(safeDIOverrides: ((Service) -> Feature\(depth - 1))?) -> Feature\(depth - 1) {",
			"            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(service) } else { Feature\(depth - 1)(service: service) }",
			"        }",
			"        func __safeDI_feature0(safeDIOverrides: Feature0.SafeDIMockConfiguration) -> Feature0 {",
			"            let feature1 = Instantiator<Feature1> {",
			"                __safeDI_feature1(safeDIOverrides: safeDIOverrides.feature1)",
			"            }",
			"            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(service, feature1) } else { Feature0(service: service, feature1: feature1) }",
			"        }",
			"        let feature0 = Instantiator<Feature0> {",
			"            __safeDI_feature0(safeDIOverrides: safeDIOverrides.feature0)",
			"        }",
		]
		lines += [
			"        return Root(service: service, feature0: feature0)",
			"    }",
			"}",
			"#endif",
		]
		return fileHeader + lines.joined(separator: "\n")
	}

	/// The configurations of the features in a chain of `depth` features instantiated through an `Instantiator`: one
	/// for each feature that instantiates another, the deepest first.
	private static func instantiatorChainMockConfiguration(depth: Int) -> String {
		let extensions = (0..<(depth - 1)).reversed().map { index in
			let nextFeature = "feature\(index + 1)"
			let nextFeatureType = index + 2 < depth
				? "Feature\(index + 1).SafeDIMockConfiguration"
				: "((Service) -> Feature\(index + 1))?"
			let nextFeatureDefault = index + 2 < depth ? ".init()" : "nil"
			let builderType = "((Service, Instantiator<Feature\(index + 1)>) -> Feature\(index))?"
			return """
			extension Feature\(index) {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            \(nextFeature): \(nextFeatureType) = \(nextFeatureDefault),
			            _ safeDIBuilder: \(builderType) = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                \(nextFeature): \(nextFeature),
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var \(nextFeature): \(nextFeatureType) { __safeDI_storage.\(nextFeature) }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: \(builderType) { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                \(nextFeature): \(nextFeatureType),
			                safeDIBuilder: \(builderType)
			            ) {
			                self.\(nextFeature) = \(nextFeature)
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let \(nextFeature): \(nextFeatureType)
			            let safeDIBuilder: \(builderType)
			        }
			    }
			}
			"""
		}
		return fileHeader + "#if DEBUG\n" + extensions.joined(separator: "\n\n") + "\n#endif\n"
	}
}
