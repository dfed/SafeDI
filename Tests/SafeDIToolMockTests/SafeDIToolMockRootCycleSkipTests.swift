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

/// A mock root's cycle check skips each subtree in which no error can arise beneath its stack: no entry above carries a
/// label the subtree may close a cycle on with a value that is not a builder, and no such entry inside it carries one the
/// subtree beneath it closes on (`MockRootCycleSubtrees.ErrorReach`, folded once per module). Layers of screens that open
/// one another through instantiators form one cycle of records per layer, which the check walked once per path through
/// the layer, for every mock root.
struct SafeDIToolMockRootCycleSkipTests: ~Copyable {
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
	mutating func generate_walksEachRecordOfLinkedLayersOncePerMockRoot_whenScreensOpenEachOtherThroughInstantiators() async throws {
		let oneLayer = try await work(of: Self.linkedLayers(layerCount: 1))
		let twoLayers = try await work(of: Self.linkedLayers(layerCount: 2))
		// Each screen is a mock root, whose cycle check walks nothing: no record its walk can reach is on a cycle of constant
		// instantiations or receives a value an entry above it holds, since the screens hold one another only through
		// instantiators, and the only value entry, `context`, builds a leaf. The rest of the step is the promotion's other
		// walks, which read each screen's own children. Walking every path through the layers, the step counted 2,818 at two
		// layers and 40,276 at three; walking each screen's root, 85 and 193. A second layer now adds 103, and the fold,
		// which counts each record once for the module, 19.
		#expect(oneLayer == [
			.promotingMockRoot: 80,
			.foldingMockRootCycleErrorReach: 15,
		])
		#expect(twoLayers == [
			.promotingMockRoot: 183,
			.foldingMockRootCycleErrorReach: 34,
		])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_reportsFirstErroringChildInDeclarationOrder_whenTwentyErroringChildrenInterleaveWithInstantiatorRings() async {
		// `Screen` receives twenty `Hub<i>`s, in a permuted order, each after an instantiator of a ring of five types that open
		// one another. Its mock promotes each hub, whose `Leaf<i>` receives the hub still being built: a cycle only the mock's
		// tree has, so only the mock root's cycle check finds it. The check skips each ring, in which no error can arise, and
		// reports the cycle of the hub received first, as the walk of every ring's paths did.
		let workTotals = GenerationWorkTotals()
		var fixtures = [String]()
		var screenProperties = [String]()
		for (position, hub) in Self.hubOrder.enumerated() {
			screenProperties.append("@Instantiated let ring\(position)Builder: Instantiator<Ring\(position)x0>")
			screenProperties.append("@Received let hub\(hub): Hub\(hub)")
			for member in 0..<Self.ringSize {
				let others = (0..<Self.ringSize).filter { $0 != member }
				fixtures.append(Self.declaration(
					"@Instantiable",
					named: "Ring\(position)x\(member)",
					properties: others.map { "@Instantiated let ring\(position)x\($0)Builder: Instantiator<Ring\(position)x\($0)>" },
				))
			}
		}
		for hub in 0..<Self.hubOrder.count {
			fixtures.append(Self.declaration("@Instantiable", named: "Hub\(hub)", properties: ["@Instantiated let leaf\(hub): Leaf\(hub)"]))
			fixtures.append(Self.declaration("@Instantiable", named: "Leaf\(hub)", properties: ["@Received let hub\(hub): Hub\(hub)"]))
		}
		fixtures.append(Self.declaration("@Instantiable(generateMock: true)", named: "Screen", properties: screenProperties))
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Leaf13.swift"]):4:5: error: Dependency cycle: `Hub13` -> `Leaf13` -> `Hub13`. `Leaf13` receives `hub13: Hub13`, which is still being built when `Leaf13` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["Hub13.swift"]):1:1: note: `Hub13` is part of the cycle
				\(fixtures["Leaf13.swift"]):1:1: note: `Leaf13` is part of the cycle
				"""
			},
		) { [fixtures] in
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: fixtures,
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
		}
		var promotingMockRoot = 0
		for work in workTotals.recorded where work.step == .promotingMockRoot {
			promotingMockRoot += work.elementCount
		}
		// The promotion's walks of `Screen`'s tree, with each ring skipped where the cycle check meets it and the first hub's
		// subtree walked. Walking every path through each ring before the first hub, the step counted 5,445.
		#expect(promotingMockRoot == 225)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksNoSubtreeOfBackLinkedLayers_whenNoMockRootReachesThem() async throws {
		let work = try await work(
			of: Self.backLinkedLayers(layerCount: 3) + [
				Self.declaration("@Instantiable(isRoot: true)", named: "App", properties: ["@Instantiated let top: Layer0x0"]),
				Self.declaration("@Instantiable(generateMock: true)", named: "Service", properties: []),
			],
			steps: [.walkingMockRootCycleSubtrees, .findingRecordsMockRootCycleWalksReach],
		)
		// The one mock root, `Service`, is a leaf, so its cycle check reaches no record, and the module decides what the walk
		// finds in no record's subtree. Deciding it for every record on no cycle, the module walked the subtree of
		// `Layer0x1`, the layers' one cycle of records, once for each path through it: a number that grew exponentially with
		// the layers.
		#expect(work == [
			.walkingMockRootCycleSubtrees: 0,
			.findingRecordsMockRootCycleWalksReach: 0,
		])
	}

	@Test
	mutating func mock_reportsCycleThroughBackLinkedLayers_whenMockRootReachesThemThroughPromotedDependency() async {
		// `Screen` builds `Layer0x1`, whose layers link back up through builders, and receives `hub`, which its mock promotes;
		// `Hub` builds `Layer0x1` too, and every type of the last layer receives `hub`: a cycle only the mock's tree has,
		// through the record its mock promotes, which the module reaches through that promotion alone.
		var fixtures = Self.backLinkedLayers(layerCount: 2, lastLayerReceivesHub: true)
		fixtures.append(Self.declaration("@Instantiable", named: "Hub", properties: ["@Instantiated let layer: Layer0x1"]))
		fixtures.append(Self.declaration("@Instantiable(generateMock: true)", named: "Screen", properties: ["@Instantiated let entry: Layer0x1", "@Received let hub: Hub"]))
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Layer1x0.swift"]):4:5: error: Dependency cycle: `Hub` -> `Layer0x1` -> `Layer1x0` -> `Hub`. `Layer1x0` receives `hub: Hub`, which is still being built when `Layer1x0` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["Hub.swift"]):1:1: note: `Hub` is part of the cycle
				\(fixtures["Layer0x1.swift"]):1:1: note: `Layer0x1` is part of the cycle
				\(fixtures["Layer1x0.swift"]):1:1: note: `Layer1x0` is part of the cycle
				"""
			},
		) { [fixtures] in
			try await executeSafeDIToolTest(
				swiftFileContent: fixtures,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_walksNoRecordOfBackLinkedLayers_whenMockedRootReachesThemAndNoErrorCanArise() async throws {
		let steps: [GenerationWork.Step] = [.promotingMockRoot, .walkingMockRootCycleSubtrees, .findingMockRootCycleErrorSites]
		let fourLayers = try await work(of: Self.backLinkedLayers(layerCount: 4, topAttribute: "@Instantiable(isRoot: true, generateMock: true)"), steps: steps)
		let fiveLayers = try await work(of: Self.backLinkedLayers(layerCount: 5, topAttribute: "@Instantiable(isRoot: true, generateMock: true)"), steps: steps)
		// `Layer0x0`'s mock builds every layer, and no record the walk can reach is on a cycle of constant instantiations or
		// receives a value still being built, so the cycle check walks nothing, and the search counts each layer's records
		// and edges, and each label a mock root's child may have, once. Walking every path through the layers, the step
		// counted 255 at four layers and 1,329 at five.
		#expect(fourLayers == [
			.promotingMockRoot: 12,
			.walkingMockRootCycleSubtrees: 0,
			.findingMockRootCycleErrorSites: 25,
		])
		#expect(fiveLayers == [
			.promotingMockRoot: 14,
			.walkingMockRootCycleSubtrees: 0,
			.findingMockRootCycleErrorSites: 33,
		])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_reportsCycleAfterBackLinkedLayers_whenOnlyPromotedDependencyDeclaredAfterThemClosesIt() async {
		// `Root`'s mock promotes `layer0`, whose layers link back up through builders, then `tail`, whose `Tail` and
		// `TailPeer` build each other: the walk meets the cycle only after the layers, which reach no record at which it can
		// find an error, so it skips them.
		var fixtures = Self.backLinkedLayers(layerCount: 5)
		fixtures.append(Self.declaration("@Instantiable", named: "Tail", properties: ["@Instantiated let peer: TailPeer"]))
		fixtures.append(Self.declaration("@Instantiable", named: "TailPeer", properties: ["@Instantiated let peer: Tail"]))
		fixtures.append(Self.declaration("@Instantiable(generateMock: true)", named: "Root", properties: ["@Received let layer0: Layer0x0", "@Received let tail: Tail"]))
		let workTotals = GenerationWorkTotals()
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Tail.swift"]):4:5: error: Dependency cycle: `TailPeer` -> `Tail` -> `TailPeer`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `peer: TailPeer`, `peer: Tail` to an instantiator.
				\(fixtures["TailPeer.swift"]):1:1: note: `TailPeer` is part of the cycle
				\(fixtures["Tail.swift"]):1:1: note: `Tail` is part of the cycle
				"""
			},
		) { [fixtures] in
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: fixtures,
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
		}
		var promotingMockRoot = 0
		for work in workTotals.recorded where work.step == .promotingMockRoot {
			promotingMockRoot += work.elementCount
		}
		// The promotion's walks of `Root`'s tree, with the layers skipped where the cycle check meets them. Walking every path
		// through the layers before it reached `tail`, the step counted 1,336.
		#expect(promotingMockRoot == 21)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_searchesForErrorsInLinearWork_whenCallsIntoALoopAndTheValuesItsTypeReceivesDouble() async throws {
		// `Hub` receives each value and builds each caller, which builds `Hub` again. No value's subtree receives anything, so
		// no value is searched for through the loop: each adds the same, and so does each caller. A search per value that read
		// `Hub`'s declarations at each caller's edge up to it grew with the calls times the values times both together.
		var workByShape = [[Int]: Int]()
		for shape in [[10, 10], [20, 10], [40, 10], [10, 20], [10, 40], [20, 20], [40, 40]] {
			workByShape[shape] = try await work(of: Self.callsIntoLoop(callCount: shape[0], valueCount: shape[1]), steps: [.findingMockRootCycleErrorSites])[.findingMockRootCycleErrorSites]
		}
		#expect(workByShape == [
			[10, 10]: 114, [20, 10]: 144, [40, 10]: 204,
			[10, 20]: 194, [10, 40]: 354,
			[20, 20]: 224, [40, 40]: 444,
		], "Four, three for each caller and eight for each value")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_readsEachTypesDeclarationsOnceInTheSearchForErrors_whenEachValueOpensAPageThatForwardsTheValuesToTheLoop() async throws {
		// The shape above, where each value also opens a `Page`, which is forwarded the values and opens `Hub`: a path leads
		// from each value's entry to its receiver, so each is searched for, over each edge of the loop, and `Page`'s
		// declaration, the nearest, settles it. Each type's declarations are read once for all of them.
		var workByShape = [[Int]: Int]()
		for shape in [[10, 10], [20, 10], [10, 20], [20, 20]] {
			workByShape[shape] = try await work(of: Self.callsIntoLoop(callCount: shape[0], valueCount: shape[1], valuesOpenPage: true), steps: [.findingMockRootCycleErrorSites])[.findingMockRootCycleErrorSites]
		}
		#expect(workByShape == [[10, 10]: 486, [20, 10]: 856, [10, 20]: 896, [20, 20]: 1_566])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_searchesForErrorsInLinearWork_whenScreensOfAChainAndTheServicesBeneathTheirValuesDouble() async throws {
		// Each `Screen` builds a value, a child that receives it and the next screen, and every value builds the same chain of
		// services. The screen's own declaration settles the receive one edge up, so neither the screens above it nor the
		// services beneath the value are walked for it.
		var workByShape = [[Int]: Int]()
		for shape in [[10, 10], [20, 10], [40, 10], [10, 20], [10, 40], [20, 20], [40, 40]] {
			workByShape[shape] = try await work(of: Self.chainOfScreens(screenCount: shape[0], serviceCount: shape[1]), steps: [.findingMockRootCycleErrorSites])[.findingMockRootCycleErrorSites]
		}
		#expect(workByShape == [
			[10, 10]: 177, [20, 10]: 347, [40, 10]: 687,
			[10, 20]: 197, [10, 40]: 237,
			[20, 20]: 367, [40, 40]: 747,
		], "Seventeen for each screen and two for each service, less thirteen")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_searchesForErrorsInLinearWork_whenMockedScreensThatPassDownATypeOfTheirOwnUnderOneLabelDouble() async throws {
		// Each mocked `Screen` builds a model of its own as `model` and a row that receives it, so every model is a child some
		// mock root may have under the label each search asks for. A search reads only as many of them as it follows edges.
		var workByScreenCount = [Int: Int]()
		for screenCount in [10, 20, 40] {
			workByScreenCount[screenCount] = try await work(of: Self.screensOfOneLabel(screenCount: screenCount), steps: [.findingMockRootCycleErrorSites])[.findingMockRootCycleErrorSites]
		}
		#expect(workByScreenCount == [10: 60, 20: 120, 40: 240])
	}

	@Test
	mutating func mock_reportsConstantCycle_whenPromotedTypeInstantiatesItself() async {
		// `Screen`'s mock promotes `loop`, whose `Loop` builds another `Loop` by value: a cycle of one record, which only
		// the mock's tree builds.
		let fixtures = [
			Self.declaration("@Instantiable", named: "Loop", properties: ["@Instantiated let inner: Loop"]),
			Self.declaration("@Instantiable(generateMock: true)", named: "Screen", properties: ["@Received let loop: Loop"]),
		]
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Loop.swift"]):4:5: error: Dependency cycle: `Loop` -> `Loop`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change `inner: Loop` to an instantiator.
				\(fixtures["Loop.swift"]):1:1: note: `Loop` is part of the cycle
				"""
			},
		) { [fixtures] in
			try await executeSafeDIToolTest(
				swiftFileContent: fixtures,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	mutating func mock_reportsReceivedCycle_whenNearestDeclarationOfLabelHasAnotherTypeAndFartherOneProvidesIt() async {
		// `Screen`'s mock promotes `p: Target`, which builds `Middle`, which forwards `p: Target`, which builds `Inner`, which
		// forwards `p: Other`, which builds `Receiver`, which receives `p: Target`.
		let fixtures = [
			Self.declaration("@Instantiable", named: "Other", properties: []),
			Self.declaration("@Instantiable", named: "Target", properties: ["@Instantiated let middleBuilder: Instantiator<Middle>"]),
			Self.declaration("@Instantiable", named: "Middle", properties: ["@Forwarded let p: Target", "@Instantiated let innerBuilder: Instantiator<Inner>"]),
			Self.declaration("@Instantiable", named: "Inner", properties: ["@Forwarded let p: Other", "@Instantiated let receiver: Receiver"]),
			Self.declaration("@Instantiable", named: "Receiver", properties: ["@Received let p: Target"]),
			Self.declaration("@Instantiable(generateMock: true)", named: "Screen", properties: ["@Received let p: Target"]),
		]
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Receiver.swift"]):4:5: error: Dependency cycle: `Target` -> `Instantiator<Middle>` -> `Instantiator<Inner>` -> `Receiver` -> `Target`. `Receiver` receives `p: Target`, which is still being built when `Receiver` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["Target.swift"]):1:1: note: `Target` is part of the cycle
				\(fixtures["Middle.swift"]):1:1: note: `Middle` is part of the cycle
				\(fixtures["Inner.swift"]):1:1: note: `Inner` is part of the cycle
				\(fixtures["Receiver.swift"]):1:1: note: `Receiver` is part of the cycle
				"""
			},
		) { [fixtures] in
			try await executeSafeDIToolTest(
				swiftFileContent: fixtures,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_foldsPlacesBeneathSendableBuilderByKey_whenLevelsOfCyclesNestThroughSendableBuilders() async throws {
		// The shape above: every type is one key of one component, whose declarations build alike, and each `Inner` beneath
		// another is built for a `Sendable` wrapper, so every place beneath it is inside a `Sendable` scope. Laid out per
		// path, the places beneath it grew 2.6 times with each level, 707, 2,000 and 5,344 at four, five and six levels;
		// folded by key, each such place reaches each key once.
		var work = [Int: Int]()
		for levelCount in [4, 5, 6] {
			work[levelCount] = try await self.work(of: Self.nestedCycles(levelCount: levelCount), steps: [.layingOutMockWorldsSendableNamesPerPath])[.layingOutMockWorldsSendableNamesPerPath]
		}
		#expect(work == [4: 260, 5: 472, 6: 771])
	}

	@Test
	mutating func mock_refusesRoot_whenPlacesOfSixtyFourLevelsOfNestedCyclesCountMoreThanAnIntHolds() async throws {
		// The shape above with only `Root` generating a mock, at sixty-four levels: the walk of `Root`'s configurations
		// orders its places once per path, a count that doubles with each level, so it is more than an `Int` holds. An
		// order that wrapped would sort the constructions wrongly, so the mock is refused, where the tool trapped before.
		let messages = try await errorMessagesOfUnobservedGenerate(of: Self.nestedCycles(levelCount: 64, everyTypeGeneratesMock: false))
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."])
	}

	@Test
	mutating func mock_refusesRoot_whenPlacesOfSixtyThreeLayersOfTypesThatEachBuildBothTypesOfTheNextCountMoreThanAnIntHolds() async throws {
		// Sixty-three layers of two plain types that each generate a mock and build both types of the next layer: the mocks
		// share the rows of their worlds, and the places each row's subtree enters double with each layer, so `Root`'s,
		// above the first layer, are more than an `Int` holds, while each first-layer type's are just within it.
		let messages = try await errorMessagesOfUnobservedGenerate(of: Self.doublingLayers(layerCount: 63))
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."])
	}

	@Test
	mutating func mock_refusesRoot_whenReadOnlyIfAvailableBeneathCycleMemberBuiltTwoWaysIsAnsweredApart() async throws {
		// `T1` builds `X`, which reads `v2` only if available, and closes a cycle through `T5`'s lazy `T1`, so `T1` is built
		// two ways; `Root`'s mock builds `T1` beneath `C`, where nothing provides `v2`, and `H` provides it beside, where `T2`
		// builds `T5` and so `T1` again. The calls of `T1` answer `v2` apart, and a member built two ways takes no parameter for a
		// label so answered, so the mock is refused rather than built with one call's answer for all.
		let messages = try await errorMessagesOfUnobservedGenerate(of: [
			Self.declaration("@Instantiable(isRoot: true, generateMock: true)", named: "Root", properties: ["@Instantiated let h: H", "@Instantiated let c: C"]),
			Self.declaration("@Instantiable", named: "C", properties: ["@Instantiated let v1: T1"]),
			Self.declaration("@Instantiable", named: "H", properties: ["@Instantiated let v2: T2"]),
			Self.declaration("@Instantiable", named: "T1", properties: ["@Instantiated let x: X", "@Instantiated let v5Builder: Instantiator<T5>"]),
			Self.declaration("@Instantiable", named: "T5", properties: ["@Instantiated let v1: LazilyInstantiated<T1>"]),
			Self.declaration("@Instantiable", named: "T2", properties: ["@Instantiated let v5Builder: Instantiator<T5>"]),
			Self.declaration("@Instantiable", named: "X", properties: ["@Received(onlyIfAvailable: true) let v2: T2?"]),
		])
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: mock built after records refused (onlyIfAvailableAnsweredApart). Please file an issue with this graph."])
	}

	@Test
	mutating func mock_generatesRoot_whenPlacesOfSixtyFourLevelsOfNestedCyclesCountMoreThanAnIntHolds() async throws {
		// The shape above with only `Root` generating a mock, at sixty-four levels: the paths to its places
		// double with each level, so there are more of them than an `Int` holds, and nothing may count them.
		let messages = try await errorMessagesOfUnobservedGenerate(of: Self.nestedCycles(levelCount: 64, everyTypeGeneratesMock: false))
		#expect(messages == [])
	}

	@Test
	mutating func mock_generatesRoot_whenPlacesOfSixtyThreeLayersOfTypesThatEachBuildBothTypesOfTheNextCountMoreThanAnIntHolds() async throws {
		// Sixty-three layers of two plain types that each generate a mock and build both types of the next layer: the places
		// beneath a type double with each layer, so those beneath `Root` are more than an `Int` holds, and nothing may count them.
		let messages = try await errorMessagesOfUnobservedGenerate(of: Self.doublingLayers(layerCount: 63))
		#expect(messages == [])
	}

	@Test
	mutating func mock_generatesRoot_whenReadOnlyIfAvailableBeneathCycleMemberBuiltTwoWaysIsAnsweredApart() async throws {
		// `T1` builds `X`, which reads `v2` only if available, and closes a cycle through `T5`'s lazy `T1`, so `T1` is built
		// two ways; `Root`'s mock builds `T1` beneath `C`, where nothing provides `v2`, and `H` provides it beside, where `T2`
		// builds `T5` and so `T1` again. The calls of `T1` answer `v2` apart, each with its own value.
		let messages = try await errorMessagesOfUnobservedGenerate(of: [
			Self.declaration("@Instantiable(isRoot: true, generateMock: true)", named: "Root", properties: ["@Instantiated let h: H", "@Instantiated let c: C"]),
			Self.declaration("@Instantiable", named: "C", properties: ["@Instantiated let v1: T1"]),
			Self.declaration("@Instantiable", named: "H", properties: ["@Instantiated let v2: T2"]),
			Self.declaration("@Instantiable", named: "T1", properties: ["@Instantiated let x: X", "@Instantiated let v5Builder: Instantiator<T5>"]),
			Self.declaration("@Instantiable", named: "T5", properties: ["@Instantiated let v1: LazilyInstantiated<T1>"]),
			Self.declaration("@Instantiable", named: "T2", properties: ["@Instantiated let v5Builder: Instantiator<T5>"]),
			Self.declaration("@Instantiable", named: "X", properties: ["@Received(onlyIfAvailable: true) let v2: T2?"]),
		])
		#expect(messages == [])
	}

	private static let hubOrder = (0..<20).map { ($0 * 7 + 13) % 20 }
	private static let ringSize = 5
	/// The screens of a layer.
	private static let layerWidth = 5

	/// The work of `steps`, by default the two steps the cycle check counts in, generating `fixtures`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(of fixtures: [String], steps: [GenerationWork.Step] = [.promotingMockRoot, .foldingMockRootCycleErrorReach]) async throws -> [GenerationWork.Step: Int] {
		let workTotals = GenerationWorkTotals()
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolTest(swiftFileContent: fixtures, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		var work = [GenerationWork.Step: Int]()
		for step in steps {
			work[step] = 0
		}
		for counted in workTotals.recorded where work[counted.step] != nil {
			work[counted.step, default: 0] += counted.elementCount
		}
		return work
	}

	/// `layerCount` layers of `layerWidth` screens that each generate a mock: each screen opens the next two of its layer
	/// and its twin in the next layer through instantiators, receives `service`, and declares `context` or receives it,
	/// required or only if available, by its position. A root declares `service` and `context` and opens the first screen.
	private static func linkedLayers(layerCount: Int) -> [String] {
		var fixtures = [String]()
		for layer in 0..<layerCount {
			for screen in 0..<layerWidth {
				var properties = ["@Received let service: Service"]
				switch screen % 3 {
				case 0: properties.append("@Instantiated let context: Context")
				case 1: properties.append("@Received let context: Context")
				default: properties.append("@Received(onlyIfAvailable: true) let context: Context?")
				}
				for offset in 1...2 {
					let target = (screen + offset) % layerWidth
					properties.append("@Instantiated let screen\(layer)x\(target)Builder: Instantiator<Screen\(layer)x\(target)>")
				}
				if layer + 1 < layerCount {
					properties.append("@Instantiated let screen\(layer + 1)x\(screen)Builder: Instantiator<Screen\(layer + 1)x\(screen)>")
				}
				fixtures.append(declaration("@Instantiable(generateMock: true)", named: "Screen\(layer)x\(screen)", properties: properties))
			}
		}
		fixtures.append(declaration("@Instantiable(isRoot: true)", named: "Root", properties: [
			"@Instantiated let service: Service",
			"@Instantiated let context: Context",
			"@Instantiated let screen0x0Builder: Instantiator<Screen0x0>",
		]))
		fixtures.append(declaration("@Instantiable", named: "Service", properties: []))
		fixtures.append(declaration("@Instantiable", named: "Context", properties: []))
		return fixtures
	}

	/// `layerCount` layers of two types, as an app's navigation links screens: each type of a layer but the last builds
	/// both types of the next layer, `next0` and `next1`, and each type of a layer but the first holds a builder of the
	/// first type of the layer above, `upBuilder`; each type of the last layer receives `hub` where
	/// `lastLayerReceivesHub`; `Layer0x0` is declared with `topAttribute`. The builders make the layers one cycle of records,
	/// which `Layer0x1` builds and is not on.
	private static func backLinkedLayers(layerCount: Int, lastLayerReceivesHub: Bool = false, topAttribute: String = "@Instantiable") -> [String] {
		var fixtures = [String]()
		for layer in 0..<layerCount {
			var properties = [String]()
			if layer + 1 < layerCount {
				properties.append("@Instantiated let next0: Layer\(layer + 1)x0")
				properties.append("@Instantiated let next1: Layer\(layer + 1)x1")
			} else if lastLayerReceivesHub {
				properties.append("@Received let hub: Hub")
			}
			if layer > 0 {
				properties.append("@Instantiated let upBuilder: Instantiator<Layer\(layer - 1)x0>")
			}
			for index in 0..<2 {
				fixtures.append(declaration(layer == 0 && index == 0 ? topAttribute : "@Instantiable", named: "Layer\(layer)x\(index)", properties: properties))
			}
		}
		return fixtures
	}

	/// `Screen`, which generates a mock and builds `Hub` and `valueCount` values; `Hub`, which receives each value and builds
	/// `callCount` callers; and the callers, each of which holds a builder of `Hub`. Where `valuesOpenPage`, each value holds
	/// a builder of `Page`, which is forwarded each value and holds a builder of `Hub`.
	private static func callsIntoLoop(callCount: Int, valueCount: Int, valuesOpenPage: Bool = false) -> [String] {
		let hubBuilder = "@Instantiated let hubBuilder: Instantiator<Hub>"
		let pageBuilders = valuesOpenPage ? ["@Instantiated let pageBuilder: Instantiator<Page>"] : []
		var screenProperties = ["@Instantiated let hub: Hub"]
		var hubProperties = [String]()
		var pageProperties = [hubBuilder]
		var fixtures = [String]()
		for value in 0..<valueCount {
			screenProperties.append("@Instantiated let value\(value): Value\(value)")
			hubProperties.append("@Received let value\(value): Value\(value)")
			pageProperties.append("@Forwarded let value\(value): Value\(value)")
			fixtures.append(declaration("@Instantiable", named: "Value\(value)", properties: pageBuilders))
		}
		for caller in 0..<callCount {
			hubProperties.append("@Instantiated let caller\(caller): Caller\(caller)")
			fixtures.append(declaration("@Instantiable", named: "Caller\(caller)", properties: [hubBuilder]))
		}
		if valuesOpenPage {
			fixtures.append(declaration("@Instantiable", named: "Page", properties: pageProperties))
		}
		fixtures.append(declaration("@Instantiable(generateMock: true)", named: "Screen", properties: screenProperties))
		fixtures.append(declaration("@Instantiable", named: "Hub", properties: hubProperties))
		return fixtures
	}

	/// `screenCount` screens, each of which builds the next one, a value of its own and a child that receives the value; and
	/// `serviceCount` services, each of which builds the next one, and the first of which every value builds. The first screen
	/// generates a mock.
	private static func chainOfScreens(screenCount: Int, serviceCount: Int) -> [String] {
		var fixtures = [String]()
		for screen in 0..<screenCount {
			var properties = ["@Instantiated let value\(screen): Value\(screen)", "@Instantiated let child\(screen): Child\(screen)"]
			if screen + 1 < screenCount {
				properties.append("@Instantiated let screen\(screen + 1): Screen\(screen + 1)")
			}
			fixtures.append(declaration(screen == 0 ? "@Instantiable(generateMock: true)" : "@Instantiable", named: "Screen\(screen)", properties: properties))
			fixtures.append(declaration("@Instantiable", named: "Value\(screen)", properties: ["@Instantiated let service0: Service0"]))
			fixtures.append(declaration("@Instantiable", named: "Child\(screen)", properties: ["@Received let value\(screen): Value\(screen)"]))
		}
		for service in 0..<serviceCount {
			fixtures.append(declaration("@Instantiable", named: "Service\(service)", properties: service + 1 < serviceCount ? ["@Instantiated let service\(service + 1): Service\(service + 1)"] : []))
		}
		return fixtures
	}

	/// `screenCount` screens, which each generate a mock and build a model type of their own as `model` and a row that
	/// receives it.
	private static func screensOfOneLabel(screenCount: Int) -> [String] {
		(0..<screenCount).flatMap { screen in
			[
				declaration("@Instantiable(generateMock: true)", named: "Screen\(screen)", properties: ["@Instantiated let model: Model\(screen)", "@Instantiated let row: Row\(screen)"]),
				declaration("@Instantiable", named: "Model\(screen)", properties: []),
				declaration("@Instantiable", named: "Row\(screen)", properties: ["@Received let model: Model\(screen)"]),
			]
		}
	}

	/// The messages of the error `generate` throws for a module of `fixtures`, run as a build runs it. The test harness's
	/// checks of a run walk each path through a mock's tree, and the graphs that need this have more paths than an `Int`
	/// counts, so `generate` runs here under no observer, from a file of the fixtures `scan` would list.
	private mutating func errorMessagesOfUnobservedGenerate(of fixtures: [String]) async throws -> [String] {
		let directory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		filesToDelete.append(directory)
		let sourceFile = directory.appendingPathComponent("Types.swift")
		try ("import SafeDI\n\n" + fixtures.joined(separator: "\n\n") + "\n").write(to: sourceFile, atomically: true, encoding: .utf8)
		let swiftFileCSV = directory.appendingPathComponent("Types.csv")
		try sourceFile.path.write(to: swiftFileCSV, atomically: true, encoding: .utf8)
		do {
			_ = try await Generate.parse([
				swiftFileCSV.path,
				"--combined-output", directory.appendingPathComponent("App.generated.swift").path,
				"--module-name", "App",
				"--active-compilation-conditions", "DEBUG",
			]).generate()
			return []
		} catch {
			return "\(error)".split(separator: "\n").map { $0.components(separatedBy: ": error: ").last ?? String($0) }
		}
	}

	/// `levelCount` levels of an `Outer` and an `Inner`, which each generate a mock where `everyTypeGeneratesMock`: `Outer` builds its level's `Inner` and,
	/// through instantiators, the next level's `Outer` and the level above's; `Inner` builds its level's `Outer` through an
	/// instantiator and the next level's `Inner` through a `SendableInstantiator`. A root, which generates a mock, builds the first `Outer`.
	private static func nestedCycles(levelCount: Int, everyTypeGeneratesMock: Bool = true) -> [String] {
		let attribute = everyTypeGeneratesMock ? "@Instantiable(generateMock: true)" : "@Instantiable"
		var fixtures = [declaration("@Instantiable(isRoot: true, generateMock: true)", named: "Root", properties: ["@Instantiated let outer0Builder: Instantiator<Outer0>"])]
		for level in 0..<levelCount {
			var outerProperties = ["@Instantiated let inner\(level)Builder: Instantiator<Inner\(level)>"]
			var innerProperties = ["@Instantiated let outer\(level)Builder: Instantiator<Outer\(level)>"]
			if level + 1 < levelCount {
				outerProperties.append("@Instantiated let outer\(level + 1)Builder: Instantiator<Outer\(level + 1)>")
				innerProperties.append("@Instantiated let inner\(level + 1)Builder: SendableInstantiator<Inner\(level + 1)>")
			}
			if level > 0 {
				outerProperties.append("@Instantiated let outer\(level - 1)Builder: Instantiator<Outer\(level - 1)>")
			}
			fixtures.append(declaration(attribute, named: "Outer\(level)", properties: outerProperties))
			fixtures.append(declaration(attribute, named: "Inner\(level)", properties: innerProperties))
		}
		return fixtures
	}

	/// `layerCount` layers of an `A` and a `B`, which each generate a mock and, but in the last layer, build both types of
	/// the next layer. A root, which generates a mock, builds both types of the first layer.
	private static func doublingLayers(layerCount: Int) -> [String] {
		var fixtures = [declaration("@Instantiable(isRoot: true, generateMock: true)", named: "Root", properties: ["@Instantiated let a0: A0", "@Instantiated let b0: B0"])]
		for layer in 0..<layerCount {
			let properties = layer + 1 < layerCount ? ["@Instantiated let a\(layer + 1): A\(layer + 1)", "@Instantiated let b\(layer + 1): B\(layer + 1)"] : []
			fixtures.append(declaration("@Instantiable(generateMock: true)", named: "A\(layer)", properties: properties))
			fixtures.append(declaration("@Instantiable(generateMock: true)", named: "B\(layer)", properties: properties))
		}
		return fixtures
	}

	/// A final class named `name` with `attribute`, whose initializer takes each of `properties` (`@Attribute let label: Type`).
	private static func declaration(_ attribute: String, named name: String, properties: [String]) -> String {
		let parameters = properties.map { $0.components(separatedBy: "let ").last ?? $0 }
		let assignments = parameters.map { "self.\($0.components(separatedBy: ":")[0]) = \($0.components(separatedBy: ":")[0])" }
		return """
		\(attribute)
		public final class \(name): Instantiable {
		    public init(\(parameters.joined(separator: ", "))) {\(assignments.isEmpty ? "" : " " + assignments.joined(separator: "; ") + " ")}
		\(properties.map { "    \($0)" }.joined(separator: "\n"))
		}
		"""
	}
}
