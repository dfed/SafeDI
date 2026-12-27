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

/// The work of generating a public mock whose tree holds a dependency loop: `Member0` to `Member<n - 1>`, each of which
/// holds an `Instantiator` of the next two, so the routes through the ring grow by a factor with each member while its
/// declarations grow by three. Each member also instantiates an `Engine` no type of the module fulfills, so each is a
/// place of the mock's builder.
struct SafeDIToolPublicMockOverLoopWorkTests: ~Copyable {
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
	mutating func mock_findsPlacesSendableBuilderFillsInLineWithLoops_whenMockedTypeHoldsBothTypesOfEachLoop() async throws {
		// Each loop adds the edges to its types and the members of its own levels, which are read once for the mock and once
		// for the plain builder: 23 steps for each loop, and 3 for the mocked type and its own place.
		var workByLoopCount = [Int: Int]()
		for loopCount in [2, 4, 8] {
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.estateOverLoops(count: loopCount)],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// Only the counted work is checked.
					skipCompileVerification: true,
				)
			}
			workByLoopCount[loopCount] = workTotals.recorded.filter { $0.step == .findingPlacesSendableBuildersFill }.map(\.elementCount).reduce(0, +)
		}
		#expect(workByLoopCount == [2: 49, 4: 95, 8: 187])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_findsPlacesSendableBuilderFillsInLineWithLoops_whenEachLoopLeadsBackToMockedType() async throws {
		// The mocked type is in one loop with every type here, so each of its children is matched with its `Sendable` member:
		// 19 steps for each loop.
		var workByLoopCount = [Int: Int]()
		for loopCount in [2, 4, 8] {
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.houseInLoops(count: loopCount)],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// Only the counted work is checked.
					skipCompileVerification: true,
				)
			}
			workByLoopCount[loopCount] = workTotals.recorded.filter { $0.step == .findingPlacesSendableBuildersFill }.map(\.elementCount).reduce(0, +)
		}
		#expect(workByLoopCount == [2: 38, 4: 76, 8: 152])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_walksNoCycleFunctionBody_whenNoLoopMemberReceivesLabelLoopDeclares() async throws {
		// No function the loop closes on can take a parameter, so no place of one is kept apart, however many routes lead to
		// it. Walked, the places counted one per route.
		let work = try await work(of: .walkingCycleFunctionBodies, memberCounts: [4, 6, 8], receivesMark: false)
		#expect(work == [4: 0, 6: 0, 8: 0])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_walksEachCycleFunctionBodyOnce_whenLoopMemberReceivesLabelLoopDeclares() async throws {
		// Every other member receives `mark`, which the members between declare again, so the loop's functions are solved for
		// their parameters: once for the mock root. Solved apart for the root's builders and for the places they are read in,
		// each count doubled. That the count follows the routes is known growth, which one hole per case of a public mock removes.
		let work = try await work(of: .walkingCycleFunctionBodies, memberCounts: [4, 6, 8], receivesMark: true)
		#expect(work == [4: 116, 6: 419, 8: 1_352])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_shapesBuildersOnce_whenNoParameterHasBuildersLabel() async throws {
		// Four names the builders are claimed apart from are taken each time the builders are shaped: shaped again with
		// nothing to name them apart from, the count was 13. Each level the builders pass is named once, however many ways lead
		// to it.
		let work = try await work(of: .namingSeamBuilders, memberCounts: [4], receivesMark: false)
		#expect(work == [4: 9])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_findsLabelsReceivedInLoopsInLineWithTypesAndMockRoots_whenLoopsGrow() async throws {
		// Each declaration on a loop is read once for all of the module’s public mocks, with the labels its subtree receives,
		// whatever the routes.
		var workByRootCount = [Int: [Int: Int]]()
		for rootCount in [1, 2, 4] {
			workByRootCount[rootCount] = try await work(of: .findingLabelsReceivedInCycles, memberCounts: [4, 6, 8], receivesMark: true, ringCount: rootCount)
		}
		#expect(workByRootCount == [1: [4: 8, 6: 11, 8: 14], 2: [4: 13, 6: 19, 8: 25], 4: [4: 23, 6: 35, 8: 47]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_findsLabelsReceivedInSharedLoopOnce_whenMockRootsAboveLoopGrow() async throws {
		// The mocks read one world, so the loop’s parameters are solved once however many mocks stand above it, and the loop’s
		// labels are read with them.
		var workByRootCount = [Int: [Int: Int]]()
		for rootCount in [1, 2, 4] {
			workByRootCount[rootCount] = try await work(of: .findingLabelsReceivedInCycles, memberCounts: [4, 6], receivesMark: true, mockedRoots: .aboveEveryRing(count: rootCount))
		}
		#expect(workByRootCount == [1: [4: 8, 6: 11], 2: [4: 8, 6: 11], 4: [4: 8, 6: 11]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_sizesClosableCyclesInLineWithSeparateLoops_whenLoopsBeneathOneMockDouble() async throws {
		// Which members of its loop a type can close on takes one word for each 64 types of that loop. With a word for each 64
		// types of every loop beneath the mock, the count grew with the loops times the types: 33, 66 and 132 types take one, two
		// and three such words each.
		var workByRingCount = [Int: Int]()
		for ringCount in [11, 22, 44] {
			workByRingCount[ringCount] = try await work(of: .sizingClosableCycles, memberCounts: [3], receivesMark: false, ringCount: ringCount, mockedRoots: .aboveEveryRing(count: 1))[3]
		}
		#expect(workByRingCount == [11: 33, 22: 66, 44: 132])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_collectsWhatLoopHandsOnOncePerPlaceClosedOn_whenLoopGrows() async throws {
		// Collected once for each way to a place a cycle closes on, the counts were 28, 148, 590 and 2,072.
		let work = try await work(of: .collectingCycleReentriesFromFacts, memberCounts: [4, 6, 8, 10], receivesMark: true)
		#expect(work == [4: 24, 6: 54, 8: 96, 10: 150])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_findsTypesOfLoopOncePerPlaceClosedOn_whenLoopGrows() async throws {
		// The calls between the loop's members are read once for each loop that is left when members built above are taken out,
		// not once for each way to a place a cycle closes on.
		let work = try await work(of: .findingSeamReentrySteps, memberCounts: [4, 6, 8, 10], receivesMark: true)
		#expect(work == [4: 103, 6: 226, 8: 397, 10: 616])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_findsStepsToReenteringCallsOfEachLoopApart_whenFillOfAnotherMockBuildsLoopAgain() async throws {
		// `Menu`'s mock builds the loop of `Home` and `Feed`, and calls `Showcase`'s mock, whose `playerBuilder` `Player` fills,
		// which builds the loop again. The two loops hold the same properties and no call of one closes on the other. With a
		// type of the outer loop taken to stop the walk of the inner one, a place of the inner loop forgot a type its calls
		// close on, and the steps beneath it never ended.
		let workTotals = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(
						name: "Library",
						packageName: "Package",
						swiftFileContent: [
							"""
							public protocol Screening {}
							""",
							"""
							public final class Engine {
							    public init() {}
							}
							""",
							"""
							@Instantiable
							public final class Home: Instantiable {
							    public init(menuBuilder: ErasedInstantiator<(), any Screening>, settingsBuilder: ErasedInstantiator<(), any Screening>, feed: Feed) {
							        self.menuBuilder = menuBuilder
							        self.settingsBuilder = settingsBuilder
							        self.feed = feed
							    }

							    @Instantiated(fulfilledByType: "Menu") let menuBuilder: ErasedInstantiator<(), any Screening>
							    @Instantiated(fulfilledByType: "Settings") let settingsBuilder: ErasedInstantiator<(), any Screening>
							    @Instantiated let feed: Feed
							}
							""",
							"""
							@Instantiable
							public final class Feed: Instantiable {
							    public init(engine: Engine, homeBuilder: Instantiator<Home>) {
							        self.engine = engine
							        self.homeBuilder = homeBuilder
							    }

							    @Instantiated let engine: Engine
							    @Instantiated let homeBuilder: Instantiator<Home>
							}
							""",
							"""
							@Instantiable(generateMock: .public)
							public struct Showcase: Instantiable {
							    public init(playerBuilder: SendableErasedInstantiator<(), any Sendable>) {
							        self.playerBuilder = playerBuilder
							    }

							    @Instantiated(fulfilledByType: "Player") let playerBuilder: SendableErasedInstantiator<(), any Sendable>
							}
							""",
						],
					),
					ModuleFixture(
						name: "Media",
						packageName: "Package",
						swiftFileContent: [
							"""
							import Library

							@Instantiable
							public actor Player: Instantiable {
							    public init(feedBuilder: SendableInstantiator<Feed>) {
							        self.feedBuilder = feedBuilder
							    }

							    @Instantiated let feedBuilder: SendableInstantiator<Feed>
							}
							""",
						],
						dependencies: ["Library"],
					),
					ModuleFixture(
						name: "App",
						packageName: "Package",
						swiftFileContent: [
							"""
							import Library

							@Instantiable
							public struct Settings: Screening, Instantiable {
							    public init(showcase: Showcase) {
							        self.showcase = showcase
							    }

							    @Instantiated let showcase: Showcase
							}
							""",
							"""
							import Library

							@Instantiable(generateMock: .public)
							public struct Menu: Screening, Instantiable, Sendable {
							    init(startBuilder: SendableInstantiator<Home>) {
							        self.startBuilder = startBuilder
							    }

							    @Instantiated let startBuilder: SendableInstantiator<Home>
							}
							""",
						],
						dependencies: ["Library", "Media"],
					),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		// Counted once: the readers of the places share one table.
		#expect(workTotals.recorded.filter { $0.step == .findingSeamReentrySteps }.map(\.elementCount).reduce(0, +) == 89)
	}

	@Test(.mocksFromNodeRecords)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_walksCycleFunctionBodies_whenOnlyFillThatCalledMockBindsReceivesLabelLoopDeclares() async throws {
		// `Root`'s mock calls `Feed`'s public mock of `Screen`, whose `service` `DefaultService` fills. Beneath the fill are two
		// loops, of `First` with `Second` and with `Third`, which both declare `tag`, and `First` calls the mock again, whose
		// fill receives `tag`. That call enters the fill it is beneath again, so no type of the loops has `tag` among what its
		// subtree receives, yet a body of a loop reads it, so the bodies are walked.
		let workTotals = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(
						name: "Feed",
						packageName: "Feed",
						swiftFileContent: [
							"""
							public protocol Service {}
							""",
							"""
							@Instantiable(generateMock: .public)
							public final class Screen: Instantiable {
							    init(service: Service) {
							        self.service = service
							    }

							    @Instantiated let service: Service
							}
							""",
						],
					),
					ModuleFixture(
						name: "App",
						packageName: "App",
						swiftFileContent: [
							"""
							import Feed

							@Instantiable(generateMock: true)
							public final class Root: Instantiable {
							    public init(tag: Tag, screen: Screen) {
							        self.tag = tag
							        self.screen = screen
							    }

							    @Instantiated let tag: Tag
							    @Instantiated let screen: Screen
							}
							""",
							"""
							@Instantiable
							public final class Tag: Instantiable {
							    public init() {}
							}
							""",
							"""
							import Feed

							@Instantiable(fulfillingAdditionalTypes: [Service.self])
							public final class DefaultService: Service, Instantiable {
							    public init(first: First, secondBuilder: Instantiator<Second>, renamedTag: Tag?) {
							        self.first = first
							        self.secondBuilder = secondBuilder
							        self.renamedTag = renamedTag
							    }

							    @Instantiated let first: First
							    @Instantiated let secondBuilder: Instantiator<Second>
							    @Received(fulfilledByDependencyNamed: "tag", ofType: Tag.self, onlyIfAvailable: true) let renamedTag: Tag?
							}
							""",
							"""
							import Feed

							@Instantiable
							public final class First: Instantiable {
							    public init(thirdBuilder: Instantiator<Third>, secondBuilder: Instantiator<Second>, screenBuilder: Instantiator<Screen>) {
							        self.thirdBuilder = thirdBuilder
							        self.secondBuilder = secondBuilder
							        self.screenBuilder = screenBuilder
							    }

							    @Instantiated let thirdBuilder: Instantiator<Third>
							    @Instantiated let secondBuilder: Instantiator<Second>
							    @Instantiated let screenBuilder: Instantiator<Screen>
							}
							""",
							"""
							@Instantiable
							public final class Second: Instantiable {
							    public init(first: First, tag: Tag) {
							        self.first = first
							        self.tag = tag
							    }

							    @Instantiated let first: First
							    @Instantiated let tag: Tag
							}
							""",
							"""
							@Instantiable
							public final class Third: Instantiable {
							    public init(first: First, tag: Tag) {
							        self.first = first
							        self.tag = tag
							    }

							    @Instantiated let first: First
							    @Instantiated let tag: Tag
							}
							""",
						],
						dependencies: ["Feed"],
					),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(workTotals.recorded.filter { $0.step == .walkingCycleFunctionBodies }.map(\.elementCount).reduce(0, +) == 34)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_writesPlacesInWorkLinearInTypes_whenEveryTypeOfItsChainHoldsPlace() async throws {
		// Each type's function takes the level it stands in and opens the next one, however many places lie beneath it.
		try await TypeBodyWork.expectLinear(inSizes: (4, 8, 16), filesToDelete: &filesToDelete) { screenCount in
			[Self.sharedDeclarations, Self.chain(screenCount: screenCount)]
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_writesPlacesInWorkLinearInMocks_whenMocksShareChainWhoseTypesHoldPlaces() async throws {
		// The levels are each mock's own types, so each mock writes the functions that take them; no mock reads another's.
		try await TypeBodyWork.expectLinear(inSizes: (2, 4, 8), filesToDelete: &filesToDelete) { rootCount in
			[Self.sharedDeclarations, Self.chain(screenCount: 4, mockAboveCount: rootCount)]
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_findsLoopsEnteredWithSendableWayInLineWithLoops_whenEachScreenOfChainIsInLoop() async throws {
		// Each screen is in a loop with a `Sendable` way around. Every type and every call is read once: 26 steps for
		// each loop, whatever number of other loops the chain holds.
		var workByLoopCount = [Int: Int]()
		for loopCount in [2, 4, 8] {
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.sharedDeclarations, Self.screensInLoopsWithTheirLoaders(count: loopCount)],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// Only the counted work is checked.
					skipCompileVerification: true,
				)
			}
			workByLoopCount[loopCount] = workTotals.recorded.filter { $0.step == .findingLoopsEnteredWithSendableWay }.map(\.elementCount).reduce(0, +)
		}
		#expect(workByLoopCount == [2: 44, 4: 96, 8: 200])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_findsWaysToLevelsInLineWithLoops_whenEachScreenOfChainIsInLoop() async throws {
		// The mock reads the level that a loop closes on along a way from what `mock()` takes. Each loop's reads are answered
		// once, whatever number of other loops the chain holds: 121 steps for each loop, a chain of twice the loops adding
		// twice the steps.
		var workByLoopCount = [Int: Int]()
		for loopCount in [2, 4, 8] {
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.sharedDeclarations, Self.screensInLoopsWithTheirLoaders(count: loopCount)],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// Only the counted work is checked.
					skipCompileVerification: true,
				)
			}
			workByLoopCount[loopCount] = workTotals.recorded.filter { $0.step == .answeringReadsFromAbove }.map(\.elementCount).reduce(0, +)
		}
		#expect(workByLoopCount == [2: 54, 4: 108, 8: 216])
		let ofTwo = try #require(workByLoopCount[2])
		let ofFour = try #require(workByLoopCount[4])
		let ofEight = try #require(workByLoopCount[8])
		#expect(ofEight - ofFour <= 2 * (ofFour - ofTwo))
	}

	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_foldsFillSendabilityInLineWithLoops_whenFillsOfCalledMocksFormChainOfLoops(isReversed: Bool) async throws {
		// `Root` calls `Screen0`, a public mock of `Feature` whose stock `Depot0` fills. `Depot0` builds `Screen0` again and enters
		// the next loop, both at its screen and at its depot. What a loop’s fills refer to is worked out once per loop, and a
		// place goes no higher than the last call that fills it, so each loop adds the same steps in either order of the
		// properties. SafeDI 2.4.6 walks every way through this chain, and doesn’t finish eight loops in 20 seconds.
		var workByLoopCount = [Int: Int]()
		for loopCount in [2, 4, 8] {
			let feature = (0..<loopCount).map { index in
				"""
				public protocol Stock\(index): Sendable {}

				@Instantiable(generateMock: .public)
				public final class Screen\(index): Instantiable, @unchecked Sendable {
				    init(stock\(index): any Stock\(index)) {
				        self.stock\(index) = stock\(index)
				    }

				    @Instantiated public let stock\(index): any Stock\(index)
				}
				"""
			}
			let depots = (0..<loopCount).map { index in
				let nextLoop = index + 1 < loopCount ? [("screen\(index + 1)", "Screen\(index + 1)"), ("depot\(index + 1)Builder", "Instantiator<Depot\(index + 1)>")] : []
				let declared = [("screen\(index)Builder", "SendableInstantiator<Screen\(index)>")] + nextLoop
				let properties = isReversed ? declared.reversed() : declared
				return """
				@Instantiable(fulfillingAdditionalTypes: [Stock\(index).self])
				public final class Depot\(index): Instantiable, Stock\(index), @unchecked Sendable {
				    public init(\(properties.map { "\($0.0): \($0.1)" }.joined(separator: ", "))) {
				\(properties.map { "        self.\($0.0) = \($0.0)" }.joined(separator: "\n"))
				    }

				\(properties.map { "    @Instantiated public let \($0.0): \($0.1)" }.joined(separator: "\n"))
				}
				"""
			}
			let root = """
			@Instantiable(generateMock: .public)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(screen0: Screen0, depot0Builder: Instantiator<Depot0>) {
			        self.screen0 = screen0
			        self.depot0Builder = depot0Builder
			    }

			    @Instantiated public let screen0: Screen0
			    @Instantiated public let depot0Builder: Instantiator<Depot0>
			}
			"""
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await executeSafeDIToolMultiModuleTest(
					modules: [
						ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
						ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: (depots + [root]).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
					],
					integration: .moduleInfo,
					// Only the counted work is checked.
					compileVerification: .skipped,
					filesToDelete: &filesToDelete,
				)
			}
			workByLoopCount[loopCount] = workTotals.recorded.filter { $0.step == .foldingFillSendability }.map(\.elementCount).reduce(0, +)
		}
		#expect(workByLoopCount == (isReversed ? [2: 562, 4: 1_302, 8: 2_782] : [2: 568, 4: 1_320, 8: 2_824]))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_findsLoopsEnteredWithSendableWayOnceForAllMocks_whenMocksShareLoopAndTypesBeneathIt() async throws {
		// Each `Root` has a public mock and enters the loop of `Screen0` and its `Loader0`, beneath which a chain of screens
		// stands. The loop and the chain are read once for the module, whatever number of mocks builds them: a mock and a
		// screen add their own steps, never their product.
		var workByCount = [Int: Int]()
		for count in [4, 8, 16] {
			let roots = (0..<count).map { Self.declaration(of: "Root\($0)", isMocked: true, properties: [("@Instantiated", "screenBuilder", "Instantiator<Screen>")]) }
			let loop = [
				Self.declaration(of: "Screen", isMocked: false, properties: [("@Instantiated", "loaderBuilder", "SendableInstantiator<Loader>")]),
				Self.declaration(of: "Loader", isMocked: false, properties: [("@Instantiated", "screenBuilder", "Instantiator<Screen>"), ("@Instantiated", "step0", "Step0"), ("@Instantiated", "engine", "any Engine")]),
			]
			let steps = (0..<count).map { index in
				Self.declaration(of: "Step\(index)", isMocked: false, properties: index + 1 < count ? [("@Instantiated", "step\(index + 1)", "Step\(index + 1)")] : [])
			}
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.sharedDeclarations] + roots + loop + steps,
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// Only the counted work is checked.
					skipCompileVerification: true,
				)
			}
			workByCount[count] = workTotals.recorded.filter { $0.step == .findingLoopsEnteredWithSendableWay }.map(\.elementCount).reduce(0, +)
		}
		#expect(workByCount == [4: 24, 8: 40, 16: 72])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Which types of a run have a public mock.
	private enum MockedRoots {
		/// The first member of each ring.
		case firstMemberOfEachRing
		/// `count` types that each hold the first member of every ring.
		case aboveEveryRing(count: Int)
	}

	/// The elements counted of `step` in a run over `ringCount` rings of each of `memberCounts` members.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(of step: GenerationWork.Step, memberCounts: [Int], receivesMark: Bool, ringCount: Int = 1, mockedRoots: MockedRoots = .firstMemberOfEachRing) async throws -> [Int: Int] {
		let rootsAboveRings: [String]
		let isFirstMemberMocked: Bool
		switch mockedRoots {
		case .firstMemberOfEachRing:
			rootsAboveRings = []
			isFirstMemberMocked = true
		case let .aboveEveryRing(count):
			rootsAboveRings = (0..<count).map { Self.root($0, aboveRingCount: ringCount) }
			isFirstMemberMocked = false
		}
		var workByMemberCount = [Int: Int]()
		for memberCount in memberCounts {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: [Self.sharedDeclarations] + (0..<ringCount).map { Self.ring($0, memberCount: memberCount, receivesMark: receivesMark, isFirstMemberMocked: isFirstMemberMocked) } + rootsAboveRings,
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// Only the counted work is checked.
					skipCompileVerification: true,
				)
			}
			workByMemberCount[memberCount] = workTotals.recorded.filter { $0.step == step }.map(\.elementCount).reduce(0, +)
		}
		return workByMemberCount
	}

	private static let sharedDeclarations = """
	public final class Engine {
	    public init() {}
	}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}
	"""

	/// The type numbered `root`, with a public mock, that holds the first member of each of `ringCount` rings.
	private static func root(_ root: Int, aboveRingCount ringCount: Int) -> String {
		"""
		@Instantiable(generateMock: .public)
		public final class Root\(root): Instantiable {
		    public init(\((0..<ringCount).map { "ring\($0)Builder: Instantiator<Ring\($0)Member0>" }.joined(separator: ", "))) {
		\((0..<ringCount).map { "        self.ring\($0)Builder = ring\($0)Builder" }.joined(separator: "\n"))
		    }

		\((0..<ringCount).map { "    @Instantiated let ring\($0)Builder: Instantiator<Ring\($0)Member0>" }.joined(separator: "\n"))
		}
		"""
	}

	/// The type `type`, with a public mock where `isMocked`, and its `properties`.
	private static func declaration(of type: String, isMocked: Bool, properties: [(attribute: String, label: String, type: String)]) -> String {
		"""
		@Instantiable\(isMocked ? "(generateMock: .public)" : "")
		public final class \(type): Instantiable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    \($0.attribute) let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		"""
	}

	/// A public mock's type that holds a place and both types of `count` loops, `Garden0` and `Shed0` to `Garden<count - 1>`
	/// and `Shed<count - 1>`, each closed by a `Sendable` builder and holding the same kind of place, so that the plain and
	/// the `Sendable` builder of the place both lead through every loop.
	private static func estateOverLoops(count: Int) -> String {
		let properties = (0..<count).flatMap { ["garden\($0): Garden\($0)", "shed\($0): Shed\($0)"] }
		let loops = (0..<count).map { index in
			"""
			@Instantiable
			public final class Garden\(index): Instantiable {
			    public init(shed\(index)Builder: SendableInstantiator<Shed\(index)>, gnome: (any Gnome)?) {
			        self.shed\(index)Builder = shed\(index)Builder
			        self.gnome = gnome
			    }
			    @Instantiated let shed\(index)Builder: SendableInstantiator<Shed\(index)>
			    @Instantiated(onlyIfAvailable: true) let gnome: (any Gnome)?
			}
			@Instantiable
			public final class Shed\(index): Instantiable {
			    public init(garden\(index)Builder: Instantiator<Garden\(index)>) {
			        self.garden\(index)Builder = garden\(index)Builder
			    }
			    @Instantiated let garden\(index)Builder: Instantiator<Garden\(index)>
			}
			"""
		}
		return """
		public protocol Gnome: Sendable {}
		@Instantiable(generateMock: .public)
		public final class Estate: Instantiable {
		    public init(\(properties.joined(separator: ", ")), mascot: (any Gnome)?) {
		        \((0..<count).map { "self.garden\($0) = garden\($0); self.shed\($0) = shed\($0)" }.joined(separator: "\n        "))
		        self.mascot = mascot
		    }
		    \(properties.map { "@Instantiated let \($0)" }.joined(separator: "\n    "))
		    @Instantiated(onlyIfAvailable: true) let mascot: (any Gnome)?
		}
		\(loops.joined(separator: "\n"))
		"""
	}

	/// A public mock's type that opens `count` gardens, `Garden0` to `Garden<count - 1>`. Each holds a place and opens a shed
	/// with a `Sendable` builder, and the shed holds the mocked type again.
	private static func houseInLoops(count: Int) -> String {
		let loops = (0..<count).flatMap { index in
			[
				declaration(of: "Garden\(index)", isMocked: false, properties: [("@Instantiated", "shed\(index)Builder", "SendableInstantiator<Shed\(index)>"), ("@Instantiated(onlyIfAvailable: true)", "gnome", "(any Gnome)?")]),
				declaration(of: "Shed\(index)", isMocked: false, properties: [("@Instantiated", "house", "House")]),
			]
		}
		let house = declaration(of: "House", isMocked: true, properties: (0..<count).map { ("@Instantiated", "garden\($0)Builder", "Instantiator<Garden\($0)>") })
		return (["public protocol Gnome: Sendable {}", house] + loops).joined(separator: "\n\n")
	}

	/// `Root`, which has a public mock and holds the first of `count` screens. Each screen holds the next one and a
	/// `SendableInstantiator` of its `Loader`, which holds an `Instantiator` of the screen, so each screen is in a loop, and
	/// instantiates an `Engine` no type fulfills, a place of the mock's builder.
	private static func screensInLoopsWithTheirLoaders(count: Int) -> String {
		let root = declaration(of: "Root", isMocked: true, properties: [("@Instantiated", "screen0", "Screen0")])
		let loops = (0..<count).flatMap { screen in
			[
				declaration(
					of: "Screen\(screen)",
					isMocked: false,
					properties: (screen + 1 < count ? [("@Instantiated", "screen\(screen + 1)", "Screen\(screen + 1)")] : []) + [("@Instantiated", "loaderBuilder", "SendableInstantiator<Loader\(screen)>")],
				),
				declaration(of: "Loader\(screen)", isMocked: false, properties: [("@Instantiated", "screenBuilder", "Instantiator<Screen\(screen)>"), ("@Instantiated", "engine", "Engine")]),
			]
		}
		return ([root] + loops).joined(separator: "\n\n")
	}

	/// `screenCount` screens, each of which instantiates an `Engine` no type fulfills, a place of the mock's builder, receives
	/// `mark` and holds an `Instantiator` of the next. The first instantiates `mark` and has a public mock, or, where
	/// `mockAboveCount` isn't `nil`, that many types do that each hold an `Instantiator` of the first screen.
	private static func chain(screenCount: Int, mockAboveCount: Int? = nil) -> String {
		let screens = (0..<screenCount).map { screen in
			declaration(
				of: "Screen\(screen)",
				isMocked: screen == 0 && mockAboveCount == nil,
				properties: [
					("@Instantiated", "engine", "Engine"),
					(screen == 0 && mockAboveCount == nil ? "@Instantiated" : "@Received", "mark", "Mark"),
				] + (screen + 1 < screenCount ? [("@Instantiated", "screen\(screen + 1)Builder", "Instantiator<Screen\(screen + 1)>")] : []),
			)
		}
		let roots = (0..<(mockAboveCount ?? 0)).map { root in
			declaration(of: "Root\(root)", isMocked: true, properties: [("@Instantiated", "mark", "Mark"), ("@Instantiated", "screen0Builder", "Instantiator<Screen0>")])
		}
		return (screens + roots).joined(separator: "\n\n")
	}

	/// The ring numbered `ring`, of `memberCount` members, the first with a public mock where `isFirstMemberMocked`. With `receivesMark`, each also
	/// holds `mark`, which the first and every odd member instantiates and the others receive.
	private static func ring(_ ring: Int, memberCount: Int, receivesMark: Bool, isFirstMemberMocked: Bool) -> String {
		var source = ""
		for index in 0..<memberCount {
			var properties = [(attribute: "@Instantiated", label: "engine", type: "Engine")]
			if receivesMark {
				properties.append((attribute: index == 0 || index % 2 == 1 ? "@Instantiated" : "@Received", label: "mark", type: "Mark"))
			}
			for offset in 1...2 {
				let next = (index + offset) % memberCount
				properties.append((attribute: "@Instantiated", label: "member\(next)Builder", type: "Instantiator<Ring\(ring)Member\(next)>"))
			}
			source += """
			@Instantiable\(index == 0 && isFirstMemberMocked ? "(generateMock: .public)" : "")
			public final class Ring\(ring)Member\(index): Instantiable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}


			"""
		}
		return source
	}
}
