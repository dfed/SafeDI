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

/// What generating the mocks of an ordinary app costs, counted, so that the answer is the same on every machine. The
/// time and memory against the newest release are `Scripts/mock-speed-check.py`'s, on the same apps.
///
/// The app has features of ten screens (`files(screenCount:closesLoop:)`). A mock's tree is the same size however many
/// features there are, so each feature more has to add the same work and the same text: names have a fixed width, which
/// makes the text comparable to the byte. Every step of `GenerationWork` is held to that, also one that is added later.
struct SafeDIToolOrdinaryMockWorkTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	/// An `actor` stands above a chain of types that leads into a loop with a way round through a `Sendable` builder, another
	/// beneath each type of the loop. What the actors take of `lamp`, which nothing builds, is found once for the module.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInWorkThatGrowsWithTheTypes_whenActorsStandAboveAndBeneathTypesOfLoop() async throws {
		var steps = [Int]()
		for linkCount in [10, 20, 40] {
			let last = 99 + linkCount
			let types = [
				Self.type("Screen", ["@Instantiated(onlyIfAvailable:true) lamp: Int?", "@Instantiated lobby: Lobby"], hasMock: true),
				Self.type("Lobby", ["@Instantiated link100: Link100"]).replacingOccurrences(of: "final class", with: "actor"),
			] + (100...last).flatMap { link in
				[
					Self.type("Link\(link)", [link == last ? "@Instantiated door100: Door100" : "@Instantiated link\(link + 1): Link\(link + 1)"]),
					Self.type("Door\(link)", [
						"@Instantiated(onlyIfAvailable:true) lamp: Int?",
						"@Instantiated vault\(link): Vault\(link)",
						link == last ? "@Instantiated doorBuilder: SendableInstantiator<Door100>" : "@Instantiated door\(link + 1): Door\(link + 1)",
					]),
					Self.type("Vault\(link)", ["@Received(onlyIfAvailable:true) lamp: Int?"]).replacingOccurrences(of: "final class", with: "actor"),
				]
			}
			try await steps.append(cost(ofFiles: ["Doors.swift": Self.file(types)]).work[.answeringReadsFromAbove, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	// MARK: Tests

	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_doesSameWorkForEachFeatureAdded_whenOrdinaryAppsMocksDouble(closesLoop: Bool) async throws {
		let costs = try await costs(closesLoop: closesLoop)
		var stepsThatGrowFaster = [String]()
		for step in GenerationWork.Step.allCases {
			let counts = costs.map { $0.work[step, default: 0] }
			// From 20 to 40 screens two features are added, and from 40 to 80 four. One part in a hundred is left for a table
			// that grows by whole blocks.
			if 100 * (counts[2] - counts[1]) > 202 * (counts[1] - counts[0]) {
				stepsThatGrowFaster.append("\(step.rawValue): \(counts)")
			}
		}
		#expect(stepsThatGrowFaster == [])
		// The mocks were generated, and from the types' bodies: without this, a run that counts nothing would pass. Only a
		// loop has places to enter.
		let stepsOfOrdinaryMocks: [GenerationWork.Step] = [.promotingMockRoot, .findingHomesOfMockTypes, .recordingConfigurationsOfMockTypes]
			+ (closesLoop ? [.findingPlacesOfMockTypes] : [])
		#expect(stepsOfOrdinaryMocks.filter { step in costs.contains { $0.work[step, default: 0] == 0 } } == [])
	}

	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesSameTextForEachFeatureAdded_whenOrdinaryAppsMocksDouble(closesLoop: Bool) async throws {
		let texts = try await costs(closesLoop: closesLoop).map(\.text)
		#expect(texts[2].bytes - texts[1].bytes == 2 * (texts[1].bytes - texts[0].bytes))
		#expect(texts[2].sharedFunctions - texts[1].sharedFunctions == 2 * (texts[1].sharedFunctions - texts[0].sharedFunctions))
		#expect(texts[2].localFunctions - texts[1].localFunctions == 2 * (texts[1].localFunctions - texts[0].localFunctions))
	}

	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesNoMoreFunctionsInsideMocksThanRelease246_whenAppIsOrdinary(closesLoop: Bool) async throws {
		let text = try await cost(screenCount: 80, closesLoop: closesLoop).text
		#expect(text.localFunctions <= Self.released(closesLoop: closesLoop).localFunctions)
	}

	/// Mock code may be a little larger than 2.4.6's where a function takes more parameters: by a tenth in one module, and
	/// by 4% over the apps together.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesLittleMoreMockCodeThanRelease246_whenAppsAreOrdinary() async throws {
		var bytes = 0
		var releasedBytes = 0
		for closesLoop in [false, true] {
			let text = try await cost(screenCount: 80, closesLoop: closesLoop).text
			let released = Self.released(closesLoop: closesLoop)
			#expect(100 * text.bytes <= 110 * released.bytes)
			bytes += text.bytes
			releasedBytes += released.bytes
		}
		#expect(100 * bytes <= 104 * releasedBytes)
	}

	/// Each mocked type of the chain builds the next, and the last leads to a loop that hands a lazy wrapper to a `Sendable`
	/// builder, which SafeDI leaves to the compiler to report: the module is asked for its captures, and none stops it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsCapturesInWorkThatGrowsWithTheTypes_whenChainOfMockedTypesBuildsLoopThatReadsLazyValue() async throws {
		var steps = [Int]()
		for length in [10, 20, 40] {
			let chain = (0..<length).map { link in
				Self.type("Link\(link)", [link + 1 < length ? "@Instantiated next: Link\(link + 1)" : "@Instantiated opener: Opener"], hasMock: true)
			}
			let loop = [
				Self.type("Opener", ["@Instantiated leaf: LazilyInstantiated<Leaf>", "@Instantiated hub: Hub"]),
				Self.type("Hub", ["@Instantiated readerBuilder: SendableInstantiator<Reader>"]),
				Self.type("Reader", ["@Received leaf: Leaf", "@Instantiated openerBuilder: Instantiator<Opener>"]),
				Self.type("Leaf"),
			]
			try await steps.append(cost(ofFiles: ["Chain.swift": Self.file(chain + loop)]).work[.findingCapturesOfRoot, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// Each mocked type of the chain builds the next and a lamp only if available, which nothing builds: the functions of a mock
	/// read its lamp, and none binds it again. A mock has a function for each type further down the chain, so a line more in
	/// each function is 780 more at 40 types. The lines and bytes are those of published SafeDI 2.4.6’s
	/// `SafeDITool generate --combined-output` over the same file, which this one may stay below in bytes.
	@Test(arguments: [(10, 750, 34_131), (20, 1_970, 106_536), (40, 5_610, 364_356)])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesAsManyLinesAsRelease246_whenEachMockedTypeOfChainHoldsOptionalValueNothingBuilds(length: Int, releasedLines: Int, releasedBytes: Int) async throws {
		let chain = (0..<length).map { link in
			Self.type(
				"Screen\(link)",
				(link + 1 < length ? ["@Instantiated next: Screen\(link + 1)"] : []) + ["@Instantiated(onlyIfAvailable:true) lamp: Lamp?"],
				hasMock: true,
			)
		}
		let cost = try await cost(ofFiles: ["Chain.swift": Self.file(chain + ["public final class Lamp {}\n"])])
		#expect(cost.lineCount == releasedLines)
		#expect(cost.text.bytes <= releasedBytes)
	}

	/// Each type of the ring opens the next through a builder, and each but the last has a mock. An override reaches the types a
	/// mock builds up to the ring's end, and no type that is built again beneath the end, so only the functions before it ask
	/// whether a test replaces their type. Published SafeDI 2.4.6 asks twice more over the same file: where the mock of `Link0`
	/// comes round to `Link0` again, which its own call hands no override.
	@Test(arguments: [(8, 37), (16, 137), (32, 529)])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksForOverridesOnlyWhereOneArrives_whenTypesOfRingOfBuildersAreMocked(length: Int, questions: Int) async throws {
		let ring = (0..<length).map { link in
			Self.type(
				"Link\(link)",
				["@Instantiated next\(link)Builder: Instantiator<Link\((link + 1) % length)>"]
					+ (link == 0 ? ["@Instantiated plainReader: PlainReader", "@Instantiated lazyReader: LazyReader"] : [])
					+ (link + 1 == length ? ["@Instantiated tag: LazilyInstantiated<Tag>"] : []),
				hasMock: link + 1 < length,
			)
		}
		let read = [
			Self.type("Tag", []),
			Self.type("PlainReader", ["@Received tag: Tag"]),
			Self.type("LazyReader", ["@Received(onlyIfAvailable:true) tag: LazilyInstantiated<Tag>?"]),
		]
		let cost = try await cost(ofFiles: ["Ring.swift": Self.file(ring + read)])
		#expect(cost.overrideQuestions == questions)
	}

	/// Each mocked type of the chain builds the next, a value only if available, which nothing provides, and a type in a
	/// thread-safe builder. `Peek` reads the value of each, and `Vault`’s. Whether a mock’s types get the value from the mock
	/// here and from one another there is found for all the mocks at once, although each reaches every type further down the
	/// chain. Each mock also walks its own functions, of which it has some for every type further down, so that work grows with
	/// the square of the chain’s length, and no faster.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesUnprovidedValuesInWorkThatGrowsWithTheMocks_whenEachMockedTypeOfChainHasThreadSafeBuilderBesideOne() async throws {
		let vault = [
			Self.type("Vault", ["@Instantiated(onlyIfAvailable:true) lamp: Int?", "@Instantiated peek: Peek"]),
			Self.type("Peek", ["@Received(onlyIfAvailable:true) lamp: Int?"]),
			Self.type("Leaf", ["@Instantiated(onlyIfAvailable:true) lamp: Int?"]),
		]
		var costs = [Cost]()
		for length in [10, 20, 30, 40] {
			let chain = (0..<length).map { link in
				Self.type(
					"Link\(link)",
					(link + 1 < length ? ["@Instantiated next: Link\(link + 1)"] : ["@Instantiated vault: Vault"])
						+ ["@Instantiated(onlyIfAvailable:true) lamp: Int?", "@Instantiated peek: Peek", "@Instantiated leafBuilder: SendableInstantiator<Leaf>"],
					hasMock: true,
				)
			}
			try await costs.append(cost(ofFiles: ["Chain.swift": Self.file(chain + vault)]))
		}
		let onceForTheModule = costs.map { $0.work[.findingMockValuesAnsweredApart, default: 0] }
		#expect(onceForTheModule[0] > 0)
		#expect(onceForTheModule[1] - onceForTheModule[0] == onceForTheModule[2] - onceForTheModule[1], "\(onceForTheModule)")
		#expect(onceForTheModule[2] - onceForTheModule[1] == onceForTheModule[3] - onceForTheModule[2], "\(onceForTheModule)")
		let onceForEachMock = costs.map { $0.work[.settlingReadsOfMock, default: 0] }
		#expect(onceForEachMock[0] > 0)
		// The square of the length, and no higher power, has equal second differences.
		#expect(onceForEachMock[3] - 2 * onceForEachMock[2] + onceForEachMock[1] == onceForEachMock[2] - 2 * onceForEachMock[1] + onceForEachMock[0], "\(onceForEachMock)")
	}

	/// Each mocked type has a value of its own label that `Peek` reads of it and of `Vault`. Which mocks do so is kept in sets of
	/// 64 such reads, so each body, row and call takes one more step for every 64 mocks, however many there are.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsValuesAnsweredApartInOneMoreStepForEach64_whenEachMockedTypeHasValueOfItsOwnLabel() async throws {
		var slopes = [Int]()
		for mockCounts in [[40, 60], [80, 120], [140, 180]] {
			var steps = [Int]()
			for mockCount in mockCounts {
				let types = (0..<mockCount).flatMap { mock in
					[
						Self.type("Screen\(mock)", [
							"@Instantiated(onlyIfAvailable:true) lamp\(mock): Int?",
							"@Instantiated peek: Peek\(mock)",
							"@Instantiated vault: Vault\(mock)",
							"@Instantiated leafBuilder: SendableInstantiator<Leaf\(mock)>",
						], hasMock: true),
						Self.type("Vault\(mock)", ["@Instantiated(onlyIfAvailable:true) lamp\(mock): Int?", "@Instantiated peek: Peek\(mock)"]),
						Self.type("Peek\(mock)", ["@Received(onlyIfAvailable:true) lamp\(mock): Int?"]),
						Self.type("Leaf\(mock)", ["@Instantiated(onlyIfAvailable:true) lamp\(mock): Int?"]),
					]
				}
				try await steps.append(cost(ofFiles: ["Screens.swift": Self.file(types)]).work[.findingMockValuesAnsweredApart, default: 0])
			}
			#expect((steps[1] - steps[0]).isMultiple(of: mockCounts[1] - mockCounts[0]), "\(steps)")
			slopes.append((steps[1] - steps[0]) / (mockCounts[1] - mockCounts[0]))
		}
		#expect(slopes[1] > slopes[0], "\(slopes)")
		#expect(slopes[2] - slopes[1] == slopes[1] - slopes[0], "\(slopes)")
	}

	/// The mock takes each engine, which nothing builds, as a plain value, and makes a closure of it. Whether the mock evaluates
	/// another value in a function it runs several times is asked of each closure once, a fourth of the steps an engine adds.
	/// The others visit the property that holds the engine.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachValueMockTakesPlainlyOnce_whenMockHasThreadSafeBuilderBesideValuesNothingBuilds() async throws {
		var steps = [Int]()
		for engineCount in [10, 20, 40] {
			let types = (0..<engineCount).map { "public final class Engine\($0) {}\n" } + [
				Self.type("Yard", [
					"@Instantiated garageBuilder: SendableInstantiator<Garage>",
					"@Instantiated spare: Garage",
					"@Instantiated shed: Shed",
				], hasMock: true),
				Self.type("Garage", ["@Instantiated(onlyIfAvailable:true) lamp: Int?"]),
				Self.type("Shed", (0..<engineCount).map { "@Instantiated engine\($0): Engine\($0)" }),
			]
			try await steps.append(cost(ofFiles: ["Yard.swift": Self.file(types)]).work[.findingMockValuesAnsweredApart, default: 0])
		}
		#expect(steps[1] - steps[0] == 40, "\(steps)")
		#expect(steps[2] - steps[1] == 80, "\(steps)")
	}

	/// The mocks share the functions of layers of types that each build every type of the next layer, and each has a
	/// thread-safe builder of a type that declares a value nothing provides, or none. No mock looks at the shared functions
	/// itself, so more layers add the same work however many mocks there are.
	@Test(arguments: [false, true], [1, 3])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesReadsOfMocksApartFromSharedFunctions_whenMocksShareLayers(hasThreadSafeBuilder: Bool, typesInLayer: Int) async throws {
		var workOfLayers = [Int]()
		for mockCount in [4, 8, 12] {
			try await workOfLayers.append(workOfMoreSharedLayers(.settlingReadsOfMock, mockCount: mockCount, typesInLayer: typesInLayer, hasThreadSafeBuilder: hasThreadSafeBuilder))
		}
		#expect(workOfLayers[0] > 0)
		#expect(workOfLayers == [Int](repeating: workOfLayers[0], count: 3))
	}

	/// The same mocks, each with a thread-safe builder. What the shared functions build is found for 64 mocks at once.
	@Test(arguments: [1, 3])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsSharedFunctionsOnceForEach64Mocks_whenMocksWithThreadSafeBuildersShareLayers(typesInLayer: Int) async throws {
		var workOfLayers = [Int]()
		for mockCount in [32, 64, 128, 192] {
			try await workOfLayers.append(workOfMoreSharedLayers(.findingMockValuesAnsweredApart, mockCount: mockCount, typesInLayer: typesInLayer, hasThreadSafeBuilder: true))
		}
		#expect(workOfLayers[0] > 0)
		#expect(workOfLayers[1] == workOfLayers[0], "\(workOfLayers)")
		#expect(workOfLayers[2] > workOfLayers[1], "\(workOfLayers)")
		#expect(workOfLayers[3] - workOfLayers[2] == workOfLayers[2] - workOfLayers[1], "\(workOfLayers)")
	}

	/// Each mocked type opens a loop of its own that builds one type both as itself and as a protocol, so each mock asks which
	/// loops its functions are in.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsLoopsInWorkThatGrowsWithTheMocks_whenLoopOfEachMockBuildsTypeAsTwoTypes() async throws {
		var steps = [Int]()
		for mockCount in [5, 10, 20] {
			let types = (0..<mockCount).flatMap { mock in
				[
					"public protocol Pairing\(mock) {}\n",
					Self.type("Hall\(mock)", ["@Instantiated pairBuilder: Instantiator<Pair\(mock)>"], hasMock: true),
					Self.type("Pair\(mock)", ["@Instantiated sideBuilder: Instantiator<Side\(mock)>"], fulfilling: "Pairing\(mock)"),
					Self.type("Side\(mock)", [
						"@Instantiated pairBuilder: Instantiator<Pair\(mock)>",
						"@Instantiated pairingBuilder: Instantiator<any Pairing\(mock)>",
					]),
				]
			}
			try await steps.append(cost(ofFiles: ["Halls.swift": Self.file(types)]).work[.findingLoopsOfMock, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// `Side` makes a `Tone` of its own after its `panel`, which leads back to `Harbor`, so the loop hides each `Tone` that `Home`
	/// forwards from what it builds there. Each step of a longer loop adds the same work. More values bring calls of their own,
	/// and each value is followed through the calls, so that work grows with both and no more.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_hidesValuesInWorkThatGrowsWithTheLoop_whenTypeOfLoopMakesItsOwnLater(growsValues: Bool) async throws {
		var steps = [Int]()
		for count in [5, 10, 20] {
			let tones = 0..<(growsValues ? count : 1)
			let stepCount = growsValues ? 1 : count
			var types = [
				Self.type("Home", tones.map { "@Forwarded tone\($0): Tone\($0)" } + ["@Instantiated harborBuilder: Instantiator<Harbor>"], hasMock: true),
				Self.type("Harbor", tones.map { "@Instantiated live\($0): Live\($0)" } + ["@Instantiated sideBuilder: Instantiator<Side>"]),
				Self.type("Side", ["@Instantiated panel: Panel"] + tones.map { "@Instantiated tone\($0): Tone\($0)" }),
				Self.type("Panel", ["@Instantiated step0Builder: Instantiator<Step0>"]),
			]
			types += tones.flatMap { tone in
				[
					Self.type("Tone\(tone)", ["@Received panel: Panel"]),
					Self.type("Live\(tone)", ["@Received(onlyIfAvailable:true) tone\(tone): Tone\(tone)?"]),
				]
			}
			types += (0..<stepCount).map { step in
				Self.type("Step\(step)", [step == stepCount - 1 ? "@Instantiated harborBuilder: Instantiator<Harbor>" : "@Instantiated step\(step + 1)Builder: Instantiator<Step\(step + 1)>"])
			}
			try await steps.append(cost(ofFiles: ["Home.swift": Self.file(types)]).work[.findingLoopsOfMock, default: 0])
		}
		#expect(steps[0] > 0)
		if growsValues {
			#expect(steps[2] - steps[1] <= 4 * (steps[1] - steps[0]), "\(steps)")
		} else {
			#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
		}
	}

	/// `Screen`’s public mock takes each `Tone`, which needs the `Desk` that the mock makes for it, and each `Desk` builds a
	/// `Live` that receives the `Tone` only if available. More tones bring more labels, and each is asked against what its item
	/// needs. Longer chains between a `Tone` and its `Desk` add the same work for each link.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksWhatPassedValuesNeedInWorkThatGrowsWithTheirNeeds_whenPublicMockTakesValuesItOtherwiseMakes(growsValues: Bool) async throws {
		var steps = [Int]()
		for count in [5, 10, 20] {
			let tones = 0..<(growsValues ? count : 1)
			let links = 0..<(growsValues ? 1 : count)
			var types = [
				Self.type("Screen", tones.map { "@Received tone\($0): Tone\($0)" })
					.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n"),
			]
			types += tones.flatMap { tone in
				[
					Self.type("Tone\(tone)", ["@Received link\(tone)x\(links.count - 1): Link\(tone)x\(links.count - 1)"]),
					Self.type("Desk\(tone)", ["@Instantiated live\(tone): Live\(tone)"]),
					Self.type("Live\(tone)", ["@Received(onlyIfAvailable:true) tone\(tone): Tone\(tone)?"]),
				] + links.map { link in
					Self.type("Link\(tone)x\(link)", [link == 0 ? "@Received desk\(tone): Desk\(tone)" : "@Received link\(tone)x\(link - 1): Link\(tone)x\(link - 1)"])
				}
			}
			try await steps.append(cost(ofFiles: ["Screen.swift": Self.file(types)]).work[.answeringReadsFromAbove, default: 0])
		}
		#expect(steps[0] > 0)
		if growsValues {
			#expect(steps[2] - steps[1] <= 4 * (steps[1] - steps[0]), "\(steps)")
		} else {
			#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
		}
	}

	/// Each mocked type opens a loop of its own, so each mock enters places, and what the module declares for them is asked of
	/// all the module’s calls.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsPlacesInWorkThatGrowsWithTheMocks_whenEachMockEntersLoopOfItsOwn() async throws {
		var steps = [Int]()
		for mockCount in [5, 10, 20] {
			let types = (0..<mockCount).flatMap { mock in
				[
					Self.type("Hall\(mock)", ["@Instantiated pairBuilder: Instantiator<Pair\(mock)>"], hasMock: true),
					Self.type("Pair\(mock)", ["@Instantiated sideBuilder: Instantiator<Side\(mock)>"]),
					Self.type("Side\(mock)", ["@Instantiated pairBuilder: Instantiator<Pair\(mock)>"]),
				]
			}
			try await steps.append(cost(ofFiles: ["Halls.swift": Self.file(types)]).work[.findingPlacesOfMockTypes, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// Each mocked type opens a loop whose configurations are `Sendable`, which builds an actor where they end, so which bodies
	/// the configurations reach is asked too. More mocks add loops, and `Side` types make each loop longer.
	@Test(arguments: [(loops: [5, 10, 20], sides: [4, 4, 4]), (loops: [2, 2, 2], sides: [10, 20, 40])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsPlacesInWorkThatGrowsWithTheLoops_whenLoopsOfSendableConfigurationsBuildActorsWhereOverridesEnd(loops: [Int], sides: [Int]) async throws {
		var steps = [Int]()
		for (loopCount, sideCount) in zip(loops, sides) {
			let types = (0..<loopCount).flatMap { Self.loopThatBuildsActor(number: $0, sideCount: sideCount) }
			try await steps.append(cost(ofFiles: ["Caches.swift": Self.file(types)]).work[.findingPlacesOfMockTypes, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// Each mocked type builds an actor that opens a loop through a chain of types in no loop, so which types build what an
	/// actor is sent is asked down that chain. More mocks add chains, and more types make each longer.
	@Test(arguments: [(mocks: [5, 10, 20], types: [4, 4, 4]), (mocks: [2, 2, 2], types: [10, 20, 40])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsPlacesInWorkThatGrowsWithTheTypes_whenActorsOpenLoopsThroughTypesInNoLoop(mocks: [Int], types: [Int]) async throws {
		var steps = [Int]()
		for (mockCount, typeCount) in zip(mocks, types) {
			let types = (0..<mockCount).flatMap { mock in
				[
					Self.type("Hall\(mock)", ["@Instantiated clerk: Clerk\(mock)"], hasMock: true),
					Self.type("Clerk\(mock)", ["@Instantiated stepBuilder: Instantiator<Step\(mock)_0>"]).replacingOccurrences(of: "public final class", with: "public actor"),
					Self.type("Pair\(mock)", ["@Instantiated sideBuilder: Instantiator<Side\(mock)>"]),
					Self.type("Side\(mock)", ["@Instantiated pairBuilder: Instantiator<Pair\(mock)>"]),
				] + (0..<typeCount).map { step in
					Self.type("Step\(mock)_\(step)", ["@Instantiated next: \(step + 1 < typeCount ? "Step\(mock)_\(step + 1)" : "Pair\(mock)")"])
				}
			}
			try await steps.append(cost(ofFiles: ["Clerks.swift": Self.file(types)]).work[.findingPlacesOfMockTypes, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// A public mock’s loop builds one type through many others, and that type builds many readers of the value `mock()` takes:
	/// what a later round hands on is asked once of each caller, not once for each reader.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksWhatLoopHandsOnInWorkThatGrowsWithCallersPlusReaders_whenTypeOfPublicMocksLoopHasManyOfBoth() async throws {
		var steps = [Int]()
		for count in [10, 20, 40] {
			let types = Self.publicMocksLoop(sideCount: count, readerCount: count)
			try await steps.append(cost(ofFiles: ["Screens.swift": Self.file(types)]).work[.answeringReadsFromAbove, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// Each type a hub builds builds the hub again, so as many calls enter the hub as it makes itself: what the hub calls is
	/// handed on once, not once for each call that enters it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsPlacesInWorkThatGrowsWithTheTypes_whenEachTypeOfHubBuildsHubAgain() async throws {
		var steps = [Int]()
		for sideCount in [10, 20, 40] {
			try await steps.append(cost(ofFiles: ["Hub.swift": Self.file(Self.hub(sideCount: sideCount))]).work[.findingPlacesOfMockTypes, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// Each type a hub builds builds the hub again, so the hub is built by as many properties as it builds types itself.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksConfigurationFieldsInWorkThatGrowsWithTheTypes_whenEachTypeOfHubBuildsHubAgain() async throws {
		var steps = [Int]()
		for sideCount in [10, 20, 40] {
			try await steps.append(cost(ofFiles: ["Hub.swift": Self.file(Self.hub(sideCount: sideCount))]).work[.askingConfigurationFieldArgument, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// Each pair of mocks takes a value that nothing builds, one plainly and one as a `@Sendable` autoclosure, so each mock
	/// that takes it plainly asks which closures its functions evaluate.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsClosuresOfValuesInWorkThatGrowsWithTheMocks_whenOneOfEachPairOfMocksTakesValueAsSendableAutoclosure() async throws {
		var steps = [Int]()
		for pairCount in [10, 20, 40] {
			let types = ["public final class Outside {}\n"] + (0..<pairCount).flatMap { pair in
				[
					Self.type("Plain\(pair)", ["@Instantiated leaf: Leaf\(pair)"], hasMock: true),
					Self.type("ThreadSafe\(pair)", ["@Instantiated leafBuilder: SendableInstantiator<Leaf\(pair)>"], hasMock: true),
					Self.type("Leaf\(pair)", ["@Instantiated outside: Outside"]),
				]
			}
			try await steps.append(cost(ofFiles: ["Pairs.swift": Self.file(types)]).work[.findingClosuresOfValues, default: 0])
		}
		#expect(steps == [40, 80, 160])
	}

	/// The leaf that both mocks build takes more values, so the functions the mocks write bind more, and each is asked once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsClosuresOfValuesInWorkThatGrowsWithTheValues_whenFunctionsOfMockBindMore() async throws {
		var steps = [Int]()
		for partCount in [10, 20, 40] {
			let parts = 0..<partCount
			let types = ["public final class Outside {}\n"] + parts.map { Self.type("Part\($0)") } + [
				Self.type("Plain", ["@Instantiated leaf: Leaf"], hasMock: true),
				Self.type("ThreadSafe", ["@Instantiated leafBuilder: SendableInstantiator<Leaf>"], hasMock: true),
				Self.type("Leaf", ["@Instantiated outside: Outside"] + parts.map { "@Instantiated part\($0): Part\($0)" }),
			]
			try await steps.append(cost(ofFiles: ["Leaf.swift": Self.file(types)]).work[.findingClosuresOfValues, default: 0])
		}
		#expect(steps == [14, 24, 44])
	}

	/// The mocked type forwards more optional values, and a type beneath renames each only if available, so the mock offers an
	/// override in front of each.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsForwardedValuesInWorkThatGrowsWithThem_whenMockOffersOverrideInFrontOfEach() async throws {
		var steps = [Int]()
		for lampCount in [10, 20, 40] {
			let lamps = 0..<lampCount
			let types = lamps.map { Self.type("Lamp\($0)") } + [
				Self.type("Room", lamps.map { "@Forwarded lamp\($0): Lamp\($0)?" } + ["@Instantiated desk: Desk"], hasMock: true),
				Self.type("Desk", lamps.map { "@Received(fulfilledByDependencyNamed:\"lamp\($0)\",ofType:Lamp\($0).self,onlyIfAvailable:true) reading\($0): Lamp\($0)?" }),
			]
			try await steps.append(cost(ofFiles: ["Room.swift": Self.file(types)]).work[.readingForwardedValuesOfOverrides, default: 0])
		}
		// Each lamp is one forwarded value and one override. A mock is asked twice: for its bodies and for its text.
		#expect(steps == [40, 80, 160])
	}

	/// Each cabinet reads the lamp, builds a type that needs the label as another type, and builds the next cabinet, so
	/// `Screen`'s mock leaves each cabinet without a lamp and hands one to the holder in it. Each has a shelf of its own that
	/// reads the cabinet’s own badge.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInWorkThatGrowsWithTheTypes_whenEachTypeNeedsTheLabelsInAnotherForm(closesLoop: Bool) async throws {
		var costs = [Cost]()
		for cabinetCount in [20, 40, 80] {
			let cabinets = 100..<100 + cabinetCount
			let types = [
				Self.type("Lamp"),
				Self.type("Badge"),
				Self.type("Gauge", ["@Received lamp: Instantiator<Lamp>"]),
				Self.type("Meter", ["@Received(onlyIfAvailable:true) badge: Lamp?"]),
				Self.type("Holder", ["@Received(onlyIfAvailable:true) lamp: Lamp?"]),
				Self.type("Shelf", ["@Received(onlyIfAvailable:true) badge: Badge?"]),
				Self.type("Screen", ["@Instantiated cabinet: Cabinet100", "@Instantiated holder: Holder", "@Instantiated shelf: Shelf", "@Instantiated meter: Meter"], hasMock: true),
			] + cabinets.map { cabinet in
				Self.type("Cabinet\(cabinet)", [
					"@Received(onlyIfAvailable:true) lamp: Lamp?",
					"@Instantiated(onlyIfAvailable:true) badge: Badge?",
					"@Instantiated gauge: Gauge",
					"@Instantiated holder: Holder",
					"@Instantiated shelf: Shelf",
				] + (cabinet + 1 < cabinets.upperBound ? ["@Instantiated next: Cabinet\(cabinet + 1)"] : closesLoop ? ["@Instantiated next: Instantiator<Cabinet100>"] : []))
			}
			try await costs.append(cost(ofFiles: ["Screen.swift": Self.file(types)]))
		}
		let stepsThatGrowFaster = GenerationWork.Step.allCases.filter { step in
			let counts = costs.map { $0.work[step, default: 0] }
			return 100 * (counts[2] - counts[1]) > 202 * (counts[1] - counts[0])
		}
		#expect(stepsThatGrowFaster.map { step in "\(step.rawValue): \(costs.map { $0.work[step, default: 0] })" } == [])
		// A number that tells names of one label apart gains a digit now and then.
		#expect(100 * (costs[2].text.bytes - costs[1].text.bytes) <= 202 * (costs[1].text.bytes - costs[0].text.bytes))
		#expect(costs[0].work[.answeringReadsFromAbove, default: 0] > 0)
	}

	/// Each vault builds a lamp only if available, which nothing builds, reads one past it, and builds the next vault, so each
	/// function would be handed two lamps. `Screen`’s mock also takes a lamp for `Need` in one of the two modules.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInWorkThatGrowsWithTheTypes_whenEachTypeCannotBuildTheValueReadPastIt(takesLamp: Bool) async throws {
		var steps = [Int]()
		for vaultCount in [20, 40, 80] {
			let vaults = 100..<100 + vaultCount
			let types = [
				Self.type("Need", ["@Received lamp: Lamp"]),
				Self.type("Alarm", ["@Received(onlyIfAvailable:true) lamp: Int?"]),
				Self.type("Peek", ["@Received(onlyIfAvailable:true) lamp: Lamp?"]),
				Self.type("Screen", ["@Instantiated vault: Vault100"] + (takesLamp ? ["@Instantiated need: Need", "@Instantiated alarm: Alarm"] : []), hasMock: true),
			] + vaults.map { vault in
				Self.type("Vault\(vault)", [
					"@Instantiated(onlyIfAvailable:true) lamp: Lamp?",
					"@Instantiated peek: Peek",
				] + (vault + 1 < vaults.upperBound ? ["@Instantiated next: Vault\(vault + 1)"] : []))
			}
			try await steps.append(cost(ofFiles: ["Screen.swift": Self.file(types)]).work[.answeringReadsFromAbove, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// The label of each value also names the `Sendable` builder of a type that reads the value itself and builds one that needs
	/// the builder. Whether that type gets the mock’s override is asked for each mock, or for each type that hands the value on.
	@Test(arguments: [(mocks: 1, links: 0), (mocks: 0, links: 1)])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInWorkThatGrowsWithTheTypes_whenSendableBuilderOfSameLabelMakesReadersOwner(growing: (mocks: Int, links: Int)) async throws {
		var steps = [Int]()
		for size in [16, 32, 64] {
			let mocks = 100..<100 + (growing.mocks == 0 ? 1 : size)
			let links = 100..<100 + (growing.links == 0 ? 1 : size)
			var types = ["public final class Lamp {}\n"]
			for mock in mocks {
				types.append(Self.type("Screen\(mock)", ["@Instantiated owner: Owner\(mock)", "@Instantiated otherBuilder: SendableInstantiator<Other\(mock)>"], hasMock: true))
				types.append(Self.type("Owner\(mock)", ["@Instantiated link: Link\(mock)N100", "@Instantiated pinned: Pinned\(mock)"]))
				types.append(Self.type("Pinned\(mock)", ["@Received lamp\(mock): SendableInstantiator<Owner\(mock)>"]))
				types.append(Self.type("Other\(mock)", ["@Instantiated link: Link\(mock)N100"]))
				for link in links {
					let next = link + 1 < links.upperBound ? ["@Instantiated link\(link + 1): Link\(mock)N\(link + 1)"] : []
					types.append(Self.type("Link\(mock)N\(link)", ["@Received(onlyIfAvailable:true) lamp\(mock): Lamp?"] + next))
				}
			}
			try await steps.append(cost(ofFiles: ["Screens.swift": Self.file(types)]).work[.answeringReadsFromAbove, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// Mocks that share the types beneath them ask for each mock whether a type gets the mock’s override, and go through the
	/// shared types once for all of them. Every 64 mocks take one more step a call, so no size here holds more than 64.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInWorkThatGrowsWithTheTypes_whenMocksShareReadersOwnerOfSendableBuilderOfSameLabel() async throws {
		var steps = [Int]()
		for size in [16, 32, 64] {
			let positions = 100..<100 + size
			let types = [
				"public final class Lamp {}\n",
				Self.type("Owner", positions.map { "@Instantiated reader\($0): Reader\($0)" } + ["@Instantiated pinned: Pinned"]),
				Self.type("Pinned", ["@Received lamp: SendableInstantiator<Owner>"]),
				Self.type("Other", ["@Instantiated reader100: Reader100"]),
			] + positions.flatMap { position in
				[
					Self.type("Screen\(position)", ["@Instantiated owner: Owner", "@Instantiated otherBuilder: SendableInstantiator<Other>"], hasMock: true),
					Self.type("Reader\(position)", ["@Received(onlyIfAvailable:true) lamp: Lamp?"]),
				]
			}
			try await steps.append(cost(ofFiles: ["Screens.swift": Self.file(types)]).work[.answeringReadsFromAbove, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// As above, for mocked types that need the builder themselves, over one chain of links that ends in the reader or leads back
	/// to the builder’s type.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInWorkThatGrowsWithTheTypes_whenMocksShareChainBeneathSendableBuilderOfSameLabel(closesLoop: Bool) async throws {
		var steps = [Int]()
		for size in [16, 32, 64] {
			let positions = 100..<100 + size
			let types = [
				"public final class Lamp {}\n",
				Self.type("Card", ["@Instantiated link100: Link100"]),
			] + positions.flatMap { position in
				let isLast = position + 1 == positions.upperBound
				let next = isLast
					? ["@Received(onlyIfAvailable:true) lamp: Lamp?"] + (closesLoop ? ["@Instantiated cardBuilder: SendableInstantiator<Card>"] : [])
					: ["@Instantiated link\(position + 1): Link\(position + 1)"]
				return [
					Self.type("Screen\(position)", ["@Received lamp: SendableInstantiator<Card>", "@Instantiated linkBuilder: SendableInstantiator<Link100>"], hasMock: true),
					Self.type("Link\(position)", next),
				]
			}
			try await steps.append(cost(ofFiles: ["Screens.swift": Self.file(types)]).work[.answeringReadsFromAbove, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// One mocked type builds many types that a `Sendable` builder of a value’s own label makes again. Each value is found among
	/// what the mock’s calls hand in one look.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInWorkThatGrowsWithTheTypes_whenOneMockHasManySendableBuildersOfValuesLabels() async throws {
		var steps = [Int]()
		for size in [16, 32, 64] {
			let positions = 100..<100 + size
			let types = [
				Self.type("Screen", positions.flatMap { ["@Instantiated owner\($0): Owner\($0)", "@Instantiated otherBuilder\($0): SendableInstantiator<Other\($0)>"] }, hasMock: true),
			] + positions.flatMap { position in
				[
					"public final class Lamp\(position) {}\n",
					Self.type("Owner\(position)", ["@Instantiated reader: Reader\(position)", "@Instantiated pinned: Pinned\(position)"]),
					Self.type("Pinned\(position)", ["@Received lamp\(position): SendableInstantiator<Owner\(position)>"]),
					Self.type("Other\(position)", ["@Instantiated reader: Reader\(position)"]),
					Self.type("Reader\(position)", ["@Received(onlyIfAvailable:true) lamp\(position): Lamp\(position)?"]),
				]
			}
			try await steps.append(cost(ofFiles: ["Screen.swift": Self.file(types)]).work[.answeringReadsFromAbove, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// Public mocks that are each forwarded an optional lamp share a loop whose every type renames it, as the optional and as a lamp.
	/// Marking the renames goes once over the bodies. Each public mock writes the loop’s functions itself, as
	/// many as in 2.4.6, so the mocks and the types grow apart here.
	@Test(arguments: [(mocks: 1, links: 0), (mocks: 0, links: 1)])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInWorkThatGrowsWithTheTypes_whenPublicMocksShareLoopThatRenamesForwardedOptional(growing: (mocks: Int, links: Int)) async throws {
		var steps = [Int]()
		for size in [16, 32, 64] {
			let mocks = 100..<100 + (growing.mocks == 0 ? 16 : size)
			let links = 100..<100 + (growing.links == 0 ? 16 : size)
			let types = [
				"public final class Lamp {}\n",
			] + mocks.map { mock in
				Self.type("Screen\(mock)", ["@Forwarded lamp: Lamp?", "@Instantiated linkBuilder: Instantiator<Link100>"], hasMock: true)
					.replacing("generateMock: true", with: "generateMock: .public")
			} + links.map { link in
				Self.type("Link\(link)", [
					"@Received(fulfilledByDependencyNamed:\"lamp\",ofType:Lamp?.self,onlyIfAvailable:true) outerLamp\(link): Lamp?",
					"@Received(fulfilledByDependencyNamed:\"lamp\",ofType:Lamp.self,onlyIfAvailable:true) readingLamp\(link): Lamp?",
					link + 1 < links.upperBound ? "@Instantiated linkBuilder: Instantiator<Link\(link + 1)>" : "@Instantiated backBuilder: Instantiator<Back>",
				])
			} + [
				Self.type("Back", ["@Instantiated(onlyIfAvailable:true) lamp: Lamp?", "@Instantiated linkBuilder: Instantiator<Link100>"]),
			]
			try await steps.append(cost(ofFiles: ["Screens.swift": Self.file(types)]).work[.answeringReadsFromAbove, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// Each link receives a value of its own, as an app’s own root builds them too. What a mock may leave without a value is
	/// looked for only where a type reads something only if available, as the last link does in one of the two modules.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForNoValuesLeftOut_whenNoTypeOfMockReadsAnythingOnlyIfAvailable() async throws {
		var steps = [[Int]]()
		for readsOnlyIfAvailable in [false, true] {
			var stepsByLinkCount = [Int]()
			for linkCount in [10, 20] {
				var types = [String]()
				for link in 0..<linkCount {
					let isLast = link + 1 == linkCount
					var properties = [
						readsOnlyIfAvailable && isLast
							? "@Received(onlyIfAvailable:true) value\(link): Value\(link)?"
							: "@Received value\(link): Value\(link)",
					]
					if !isLast {
						properties.append("@Instantiated next: Link\(link + 1)")
					}
					types.append(Self.type("Value\(link)", []))
					types.append(Self.type("Link\(link)", properties, hasMock: link == 0))
				}
				try await stepsByLinkCount.append(cost(ofFiles: ["Links.swift": Self.file(types)]).work[.answeringReadsFromAbove, default: 0])
			}
			steps.append(stepsByLinkCount)
		}
		#expect(steps == [[235, 875], [1_311, 4_661]])
	}

	/// `Page` builds values only if available that nothing builds, in a loop of `Stop`s with one way round through a `Sendable`
	/// builder, so that the mock offers an override for none of them. No `Stop` is asked for them.
	@Test(arguments: [(stops: 1, values: 1), (stops: 1, values: 0), (stops: 0, values: 1)])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInWorkThatGrowsWithTheTypesAndValues_whenLoopBuildsValuesNothingProvides(growing: (stops: Int, values: Int)) async throws {
		var costs = [Cost]()
		for size in [20, 40, 80] {
			let stops = 100..<100 + (growing.stops == 0 ? 20 : size)
			let values = 100..<100 + (growing.values == 0 ? 20 : size)
			let types = [
				Self.type("Screen", ["@Instantiated pageBuilder: Instantiator<Page>", "@Instantiated menuBuilder: Instantiator<Menu>"], hasMock: true),
				Self.type("Page", ["@Instantiated menuBuilder: Instantiator<Menu>"] + values.map { "@Instantiated(onlyIfAvailable:true) value\($0): Value\($0)?" }),
				Self.type("Menu", ["@Instantiated pageBuilder: Instantiator<Page>", "@Instantiated rowBuilder: SendableInstantiator<Row>", "@Instantiated stopBuilder: Instantiator<Stop100>"]),
				Self.type("Row", ["@Instantiated menuBuilder: Instantiator<Menu>"]),
			] + stops.map { stop in
				Self.type("Stop\(stop)", [stop + 1 < stops.upperBound ? "@Instantiated stopBuilder: Instantiator<Stop\(stop + 1)>" : "@Instantiated pageBuilder: Instantiator<Page>"])
			} + values.map { "public final class Value\($0) {}\n" }
			try await costs.append(cost(ofFiles: ["Screen.swift": Self.file(types)]))
		}
		let steps = costs.map { $0.work[.answeringReadsFromAbove, default: 0] }
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// Whether a loop’s thread-safe functions get what nothing provides is found once for the loop, however long it is.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesReadsInWorkThatGrowsWithTheTypes_whenEachTypeOfLoopReadsValueNothingProvides() async throws {
		var costs = [Cost]()
		for doorCount in [10, 20, 40] {
			let types = [
				Self.type("Leaf", ["@Instantiated(onlyIfAvailable:true) lamp: Int?"]),
				Self.type("Screen", ["@Instantiated(onlyIfAvailable:true) lamp: Int?", "@Instantiated door100: Door100"], hasMock: true),
			] + (100..<100 + doorCount).map { door in
				Self.type("Door\(door)", [
					"@Received(onlyIfAvailable:true) lamp: Int?",
					"@Instantiated leafBuilder: SendableInstantiator<Leaf>",
					door + 1 < 100 + doorCount ? "@Instantiated door\(door + 1): Door\(door + 1)" : "@Instantiated screenBuilder: Instantiator<Screen>",
				])
			}
			try await costs.append(cost(ofFiles: ["Doors.swift": Self.file(types)]))
		}
		for step in [GenerationWork.Step.answeringReadsFromAbove, .settlingReadsOfMock] {
			let steps = costs.map { $0.work[step, default: 0] }
			#expect(steps[0] > 0)
			#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(step): \(steps)")
		}
	}

	/// Each screen builds the actor itself and a store that builds it, so each mock is asked whether the store’s is its own.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsHomesInWorkThatGrowsWithTheMocks_whenEachMockBuildsActorWithHandWrittenMockTwice() async throws {
		let session = """
		@Instantiable(generateMock: true, customMockName: "preview")
		public actor Session: Instantiable {
			public init(client: Client) {
				self.client = client
			}

			public static func preview(client: Client) -> Session {
				Session(client: client)
			}

			@Instantiated let client: Client
		}

		"""
		var steps = [Int]()
		for screenCount in [10, 20, 40] {
			let types = [session, Self.type("Client"), Self.type("Store", ["@Instantiated session: Session"], hasMock: true)] + (0..<screenCount).map { screen in
				Self.type("Screen\(screen)", ["@Instantiated session: Session", "@Instantiated store: Store"], hasMock: true)
			}
			try await steps.append(cost(ofFiles: ["Screens.swift": Self.file(types)]).work[.findingHomesOfMockTypes, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// Every mock builds every `Store` and every `Shelf` itself, and each `Store` every `Shelf`, so the mocks that build the one
	/// and the other are compared at as many edges as the stores have, and are the same every time.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsHomesInWorkThatGrowsWithWhatTheTypesBuild_whenMocksAndSharedTypesDouble() async throws {
		let session = """
		@Instantiable(generateMock: true, customMockName: "preview")
		public actor Session: Instantiable {
			public init(client: Client) {
				self.client = client
			}

			public static func preview(client: Client) -> Session {
				Session(client: client)
			}

			@Instantiated let client: Client
		}

		"""
		var stepsByBuiltProperty = [Double]()
		for size in [10, 20, 40] {
			let types = [session, Self.type("Client")] + (0..<size).flatMap { number in
				[
					Self.type("Shelf\(number)", ["@Instantiated session: Session"]),
					Self.type("Store\(number)", ["@Instantiated session: Session"] + (0..<size).map { "@Instantiated shelf\($0): Shelf\($0)" }),
					Self.type("Screen\(number)", ["@Instantiated session: Session"] + (0..<size).flatMap { ["@Instantiated store\($0): Store\($0)", "@Instantiated shelf\($0): Shelf\($0)"] }, hasMock: true),
				]
			}
			let builtProperties = 1 + size + size * (size + 1) + size * (2 * size + 1)
			try await stepsByBuiltProperty.append(Double(cost(ofFiles: ["Screens.swift": Self.file(types)]).work[.findingHomesOfMockTypes, default: 0]) / Double(builtProperties))
		}
		#expect(stepsByBuiltProperty[0] > 0)
		#expect(stepsByBuiltProperty[2] < 1.2 * stepsByBuiltProperty[0], "\(stepsByBuiltProperty)")
	}

	/// No two mocks share `Store`, whose `Badge` reads a `Theme` that only `Page` has, so the mocks that lead to it are looked for.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsHomesInWorkThatGrowsWithTheMocks_whenMocksBuildActorInTypeTheyDoNotShare() async throws {
		let session = """
		@Instantiable(generateMock: true, customMockName: "preview")
		public actor Session: Instantiable {
			public init(client: Client) {
				self.client = client
			}

			public static func preview(client: Client) -> Session {
				Session(client: client)
			}

			@Instantiated let client: Client
		}

		"""
		let badge = """
		@Instantiable
		public final class Badge: Instantiable {
			public init(theme: Theme?) {
				self.theme = theme
			}

			@Received(onlyIfAvailable: true) let theme: Theme?
		}

		"""
		var steps = [Int]()
		for screenCount in [10, 20, 40] {
			let types = [session, Self.type("Client"), Self.type("Theme"), badge, Self.type("Footer", ["@Received theme: Theme"]), Self.type("Page", ["@Instantiated theme: Theme", "@Instantiated footer: Footer"], hasMock: true), Self.type("Store", ["@Instantiated session: Session", "@Instantiated badge: Badge"]), Self.type("Panel", ["@Instantiated store: Store"])] + (0..<screenCount).map { screen in
				Self.type("Screen\(screen)", ["@Instantiated session: Session", "@Instantiated store: Store", "@Instantiated panel: Panel"], hasMock: true)
			}
			try await steps.append(cost(ofFiles: ["Screens.swift": Self.file(types)]).work[.findingHomesOfMockTypes, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// `Side` builds `Pair` again under more labels, and once as a protocol, so an override set at any of those places holds
	/// for the others too. A call of the loop names that once and never lists the places.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesTextThatGrowsWithTheLabels_whenLoopBuildsOneTypeUnderMoreLabels() async throws {
		var bytes = [Int]()
		for labelCount in [20, 40, 80] {
			let types = [
				"public protocol Pairing {}\n",
				Self.type("Hall", ["@Instantiated pairBuilder: Instantiator<Pair>"], hasMock: true),
				Self.type("Pair", ["@Instantiated sideBuilder: Instantiator<Side>"], fulfilling: "Pairing"),
				Self.type("Side", (100..<100 + labelCount).map { "@Instantiated pair\($0)Builder: Instantiator<Pair>" } + ["@Instantiated pairingBuilder: Instantiator<any Pairing>"]),
			]
			try await bytes.append(cost(ofFiles: ["Hall.swift": Self.file(types)]).text.bytes)
		}
		// The places are numbered, so a few names take a digit more.
		#expect(Double(bytes[2] - bytes[1]) < 2.1 * Double(bytes[1] - bytes[0]), "\(bytes)")
	}

	/// More types read one label, each as a type of its own, so the mock binds the label once for each. A read looks only at
	/// the binding of its type.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInWorkThatGrowsWithTheTypes_whenTypesReadOneLabelAsTypesOfTheirOwn() async throws {
		for (attribute, suffix) in [("@Received", ""), ("@Received(onlyIfAvailable:true)", "?")] {
			var steps = [Int]()
			for readerCount in [20, 40, 80] {
				let readers = 0..<readerCount
				let types = readers.map { "public final class Token\($0) {}\n" }
					+ [Self.type("Hall", readers.map { "@Instantiated reader\($0): Reader\($0)" }, hasMock: true)]
					+ readers.map { Self.type("Reader\($0)", ["\(attribute) token: Token\($0)\(suffix)"]) }
				try await steps.append(cost(ofFiles: ["Hall.swift": Self.file(types)]).work[.answeringReadsFromAbove, default: 0])
			}
			#expect(steps[0] > 0)
			#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(attribute): \(steps)")
		}
	}

	/// `Screen`, which the public mock binds first, builds readers that each receive a `holder` of a type of its own only if
	/// available. Each holder receives the `Screen`, so the mock binds it later, and a read gets the parameter that takes it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsInWorkThatGrowsWithTheTypes_whenPublicMockTakesValuesOfOneLabelItBindsLater() async throws {
		var steps = [Int]()
		for readerCount in [10, 20, 40] {
			let readers = 0..<readerCount
			let types = [
				Self.type("Hall", ["@Instantiated screen: Screen"] + readers.map { "@Instantiated user\($0): User\($0)" }, hasMock: true)
					.replacingOccurrences(of: "generateMock: true", with: "generateMock: .public"),
				Self.type("Screen", readers.map { "@Instantiated reader\($0): Reader\($0)" }),
			] + readers.flatMap { reader in
				[
					Self.type("Reader\(reader)", ["@Received(onlyIfAvailable:true) holder: Holder\(reader)?"]),
					Self.type("User\(reader)", ["@Received holder: Holder\(reader)"]),
					Self.type("Holder\(reader)", ["@Received screen: Screen"]),
				]
			}
			try await steps.append(cost(ofFiles: ["Hall.swift": Self.file(types)]).work[.answeringReadsFromAbove, default: 0])
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// Each type has a public mock and builds the next, so each mock writes the functions of the whole chain beneath it, as many
	/// as in 2.4.6. The mocks don’t share them yet, and settling them takes one step for each type a mock builds beneath itself.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesPublicMocksInWorkThatGrowsWithTheFunctionsReleasedWrites_whenMockedTypesBuildEachOther() async throws {
		var functions = [Int]()
		var steps = [Int]()
		for typeCount in [10, 20, 40] {
			let types = (0..<typeCount).map { number in
				Self.type("Link\(number)", number + 1 < typeCount ? ["@Instantiated next: Link\(number + 1)"] : [], hasMock: true)
					.replacingOccurrences(of: "generateMock: true", with: "generateMock: .public")
			}
			let cost = try await cost(ofFiles: ["Links.swift": Self.file(types)])
			functions.append(cost.text.sharedFunctions + cost.text.localFunctions)
			steps.append(cost.work[.settlingReadsOfMock, default: 0])
		}
		#expect(functions == [54, 209, 819])
		#expect(steps == [45, 190, 780])
	}

	/// No two mocks share a link, whose `Badge` reads a `Theme` that only `Page` has. `Hall` alone leads to the chain of links,
	/// whose every link builds a part that `Catalog` builds too.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsHomesInWorkThatGrowsWithTheTypes_whenEachTypeOfAChainBuildsASharedType() async throws {
		var steps = [Int]()
		for linkCount in [10, 20, 40] {
			let mocks = [
				Self.type("Hall", ["@Instantiated lounge: Lounge", "@Instantiated link0: Link0"], hasMock: true),
				Self.type("Catalog", ["@Instantiated session: Session"] + (0..<linkCount).map { "@Instantiated part\($0): Part\($0)" }, hasMock: true),
			]
			try await steps.append(stepsFindingHomes(of: mocks + Self.chainOfTypesNoMocksShare(linkCount: linkCount)))
			#expect(try await steps[steps.count - 1] > stepsFindingHomes(of: mocks + Self.chainOfTypesNoMocksShare(linkCount: linkCount, loungeBuildsActor: false)) + linkCount)
		}
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// `Hall` alone leads to the chain of links and builds every link’s part itself, and each part has a screen of its own too.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsHomesInWorkThatGrowsWithTheTypes_whenEachTypeOfAChainBuildsATypeOfAnotherMock() async throws {
		var steps = [Int]()
		for linkCount in [10, 20, 40] {
			let mocks = [Self.type("Hall", ["@Instantiated lounge: Lounge", "@Instantiated link0: Link0"] + (0..<linkCount).map { "@Instantiated part\($0): Part\($0)" }, hasMock: true)] + (0..<linkCount).map { screen in
				Self.type("Screen\(screen)", ["@Instantiated session: Session", "@Instantiated part\(screen): Part\(screen)"], hasMock: true)
			}
			try await steps.append(stepsFindingHomes(of: mocks + Self.chainOfTypesNoMocksShare(linkCount: linkCount)))
			#expect(try await steps[steps.count - 1] > stepsFindingHomes(of: mocks + Self.chainOfTypesNoMocksShare(linkCount: linkCount, loungeBuildsActor: false)) + linkCount)
		}
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	/// Every screen leads to the chain of links: a mock more costs the same whatever the length of the chain.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsHomesInWorkOfTheMocksPlusWorkOfTheTypes_whenEachMockLeadsToChainOfTypesNoMocksShare(entersChainApart: Bool) async throws {
		var stepsByScreenCount = [[Int]]()
		for screenCount in [10, 20] {
			var steps = [Int]()
			for linkCount in [20, 40] {
				let screens = (0..<screenCount).map { screen in
					let link = entersChainApart ? screen : 0
					return Self.type("Screen\(screen)", ["@Instantiated lounge: Lounge", "@Instantiated link\(link): Link\(link)", "@Instantiated part0: Part0"], hasMock: true)
				}
				try await steps.append(stepsFindingHomes(of: screens + Self.chainOfTypesNoMocksShare(linkCount: linkCount)))
			}
			stepsByScreenCount.append(steps)
		}
		let (few, many) = (stepsByScreenCount[0], stepsByScreenCount[1])
		#expect(few[1] > few[0])
		#expect(many[0] > few[0])
		#expect(many[1] - many[0] == few[1] - few[0], "\(stepsByScreenCount)")
	}

	// MARK: Private

	/// The steps that finding the shared functions of an app of `types` takes.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsFindingHomes(of types: [String]) async throws -> Int {
		try await cost(ofFiles: ["Screens.swift": Self.file(types)]).work[.findingHomesOfMockTypes, default: 0]
	}

	/// A chain of links, each with a part of its own and a `Badge`, whose `Theme` only `Page` has, so that no two mocks share a
	/// link. `Lounge`, which has no mock, builds an actor with a hand-written mock, so the children built without a mocked type
	/// are looked for.
	private static func chainOfTypesNoMocksShare(linkCount: Int, loungeBuildsActor: Bool = true) -> [String] {
		var types = [
			"""
			@Instantiable(generateMock: true, customMockName: "preview")
			public actor Session: Instantiable {
				public init(client: Client) {
					self.client = client
				}

				public static func preview(client: Client) -> Session {
					Session(client: client)
				}

				@Instantiated let client: Client
			}

			""",
			"""
			@Instantiable
			public final class Badge: Instantiable {
				public init(theme: Theme?) {
					self.theme = theme
				}

				@Received(onlyIfAvailable: true) let theme: Theme?
			}

			""",
			type("Client"),
			type("Theme"),
			type("Footer", ["@Received theme: Theme"]),
			type("Page", ["@Instantiated theme: Theme", "@Instantiated footer: Footer"], hasMock: true),
			type("Lounge", loungeBuildsActor ? ["@Instantiated session: Session"] : []),
		]
		for link in 0..<linkCount {
			var properties = ["@Instantiated badge: Badge", "@Instantiated part\(link): Part\(link)"]
			if link + 1 < linkCount {
				properties.append("@Instantiated link\(link + 1): Link\(link + 1)")
			}
			types.append(type("Part\(link)"))
			types.append(type("Link\(link)", properties))
		}
		return types
	}

	struct Text: Equatable, Sendable {
		let bytes: Int
		/// The functions written once for the module, in a type's extension.
		let sharedFunctions: Int
		/// The functions written inside another function, once for each mock that needs them.
		let localFunctions: Int
	}

	private struct Cost {
		let work: [GenerationWork.Step: Int]
		let text: Text
		/// The lines that aren’t empty.
		let lineCount: Int
		/// The lines that ask whether a test replaced a type.
		let overrideQuestions: Int
	}

	private var filesToDelete: [URL]

	/// The text SafeDI 2.4.6 wrote for the app at 80 screens: its published `SafeDITool generate --combined-output`, over the
	/// files `mock-speed-check.py --write-shape ordinary-80` and `loop-80` write, which are these.
	private static func released(closesLoop: Bool) -> Text {
		if closesLoop {
			Text(bytes: 1_005_029, sharedFunctions: 63, localFunctions: 488)
		} else {
			Text(bytes: 874_177, sharedFunctions: 126, localFunctions: 216)
		}
	}

	/// The steps by which six layers take more than three, of types that each build every type of the next layer and that
	/// `mockCount` mocks share.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func workOfMoreSharedLayers(_ step: GenerationWork.Step, mockCount: Int, typesInLayer: Int, hasThreadSafeBuilder: Bool) async throws -> Int {
		let mocks = (0..<mockCount).map {
			Self.type(
				"Screen\($0)",
				["@Instantiated plain: Leaf", "@Instantiated link0x0: Link0x0"] + (hasThreadSafeBuilder ? ["@Instantiated leafBuilder: SendableInstantiator<Leaf>"] : []),
				hasMock: true,
			)
		}
		let leaf = Self.type("Leaf", ["@Instantiated(onlyIfAvailable:true) lamp: Int?"])
		var steps = [Int]()
		for layerCount in [3, 6] {
			let layers = (0..<layerCount).flatMap { layer in
				(0..<typesInLayer).map { type in
					Self.type(
						"Link\(layer)x\(type)",
						layer + 1 < layerCount ? (0..<typesInLayer).map { "@Instantiated link\(layer + 1)x\($0): Link\(layer + 1)x\($0)" } : [],
						hasMock: true,
					)
				}
			}
			try await steps.append(cost(ofFiles: ["Screens.swift": Self.file(mocks + layers + [leaf])]).work[step, default: 0])
		}
		return steps[1] - steps[0]
	}

	/// The costs at 20, 40 and 80 screens.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func costs(closesLoop: Bool) async throws -> [Cost] {
		var costs = [Cost]()
		for screenCount in [20, 40, 80] {
			try await costs.append(cost(screenCount: screenCount, closesLoop: closesLoop))
		}
		return costs
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func cost(screenCount: Int, closesLoop: Bool) async throws -> Cost {
		try await cost(ofFiles: Self.files(screenCount: screenCount, closesLoop: closesLoop))
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func cost(ofFiles files: [String: String]) async throws -> Cost {
		let workTotals = GenerationWorkTotals()
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await GenerationWork.$observer.withValue(workTotals.observer) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: files,
				buildCombinedOutput: true,
				filesToDelete: &filesMade,
				skipCompileVerification: true,
				activeCompilationConditions: ["DEBUG"],
			)
		}
		var work = [GenerationWork.Step: Int]()
		for counted in workTotals.recorded {
			work[counted.step] = counted.elementCount
		}
		let generated = try #require(output.combinedOutput)
		let lines = generated.split(separator: "\n")
		return Cost(
			work: work,
			text: Text(
				bytes: generated.utf8.count,
				sharedFunctions: lines.count { $0.contains("static func __safeDI_") },
				localFunctions: lines.count { $0.contains("func __safeDI_") && !$0.contains("static func __safeDI_") },
			),
			lineCount: lines.count,
			overrideQuestions: lines.count { $0.contains("if let safeDIBuilder") },
		)
	}

	/// The app's source files by path, those `shape_ordinary` of `Scripts/mock-speed-check.py` writes. Every screen and every
	/// second view model has a mock. A feature's entry screen opens three screens, which open two each; with `closesLoop`
	/// the first feature's last screen opens its entry screen again. The features share three services, an avatar, a
	/// player whose initializer takes defaults and a catalog of twelve types without mocks.
	private static func files(screenCount: Int, closesLoop: Bool) -> [String: String] {
		let services = ["network: Network", "database: Database", "imageCache: ImageCache"]
		var shared = ["Network", "Database", "ImageCache"].map { type($0) }
		shared.append(type("ImageLoader", ["@Received imageCache: ImageCache"]))
		shared.append(type("Avatar", ["@Instantiated imageLoader: ImageLoader"]))
		shared.append(type("Player", ["@Received network: Network"], defaults: ["volume: Double = 0.5", "isMuted: Bool = false"], hasMock: true))
		for index in 0..<12 {
			let children = (3 * index + 1...3 * index + 3).filter { $0 < 12 }.map { "@Instantiated catalog\($0): Catalog\($0)" }
			shared.append(type("Catalog\(index)", children + ["@Received \(services[index % 3])"]))
		}
		var files = ["Shared.swift": file(shared)]
		for screen in 0..<screenCount {
			let position = screen % 10
			let entry = screen - position
			let opened = switch position {
			case 0: [1, 2, 3]
			case 1: [4, 5]
			case 2: [6, 7]
			case 3: [8, 9]
			case 9 where closesLoop && entry == 0: [0]
			default: [Int]()
			}
			let name = padded(screen)
			let viewModel = ["@Received id: Int", "@Instantiated repository: Repository\(name)", "@Instantiated formatter: Formatter\(name)"]
			let properties = ["@Forwarded id: Int", "@Instantiated viewModel: ViewModel\(name)"]
				+ (position % 3 == 0 ? ["@Instantiated avatar: Avatar"] : [])
				+ (position % 4 == 0 ? ["@Instantiated player: Player"] : [])
				+ opened.map { padded(entry + $0) }.map { "@Instantiated screen\($0)Builder: Instantiator<Screen\($0)>" }
			files["Screen\(name).swift"] = file([
				type("Repository\(name)", ["@Received database: Database", "@Received network: Network"]),
				type("Formatter\(name)"),
				type(
					"ViewModel\(name)",
					viewModel + (position % 5 == 0 ? ["@Instantiated catalog0: Catalog0"] : []),
					defaults: position % 3 == 0 ? ["title: String = \"Untitled\"", "pageSize: Int = 20"] : [],
					hasMock: position % 2 == 0,
				),
				type("Screen\(name)", properties, hasMock: true),
			])
		}
		return files
	}

	private static func padded(_ screen: Int) -> String {
		let digits = String(screen)
		return String(repeating: "0", count: 3 - digits.count) + digits
	}

	/// A mocked type and the loop it opens: `Cache` builds a `Feed` through a `SendableInstantiator`, and an actor whose chain
	/// of `Side` types builds a `Cache` again.
	private static func loopThatBuildsActor(number: Int, sideCount: Int) -> [String] {
		var types = [
			type("Root\(number)", ["@Instantiated cacheBuilder: Instantiator<Cache\(number)>"], hasMock: true),
			type("Cache\(number)", ["@Instantiated feedBuilder: SendableInstantiator<Feed\(number)>", "@Instantiated banner: Banner\(number)"]),
			type("Feed\(number)", ["@Instantiated feedBuilder: Instantiator<Feed\(number)>"]),
			type("Banner\(number)", ["@Instantiated router: Router\(number)"]),
			type("Router\(number)", ["@Instantiated side: Side\(number)_0"]).replacingOccurrences(of: "public final class", with: "public actor"),
		]
		for side in 0..<sideCount {
			let next = side + 1 < sideCount ? "side: Side\(number)_\(side + 1)" : "cacheBuilder: Instantiator<Cache\(number)>"
			types.append(type("Side\(number)_\(side)", ["@Instantiated \(next)"]))
		}
		return types
	}

	/// A type with a public mock and its loop: `Ring`, which needs `mark` as a builder, builds `Side` types that each build
	/// `Hub`, which builds the `Reader` types and the mocked type again. The mocked type builds `Hub` itself too, and so hands
	/// it the value in the first round.
	private static func publicMocksLoop(sideCount: Int, readerCount: Int) -> [String] {
		let sides = (0..<sideCount).map { "@Instantiated side\($0): Side\($0)" }
		let readers = (0..<readerCount).map { "@Instantiated reader\($0): Reader\($0)" }
		var types = [
			type("Screen", ["@Instantiated reader: Reader0", "@Instantiated hub: Hub", "@Instantiated ring: Ring"], hasMock: true).replacingOccurrences(of: "generateMock: true", with: "generateMock: .public"),
			type("Ring", ["@Received mark: Instantiator<Mark>"] + sides),
			type("Hub", readers + ["@Instantiated againBuilder: Instantiator<Screen>"]),
			type("Mark"),
		]
		types += (0..<sideCount).map { type("Side\($0)", ["@Instantiated hub: Hub"]) }
		types += (0..<readerCount).map { type("Reader\($0)", ["@Received(onlyIfAvailable:true) mark: Mark?"]) }
		return types
	}

	/// A mocked type that opens `Hub`, which builds `Side` types that each build `Hub` again.
	private static func hub(sideCount: Int) -> [String] {
		[
			type("Root", ["@Instantiated hubBuilder: Instantiator<Hub>"], hasMock: true),
			type("Hub", (0..<sideCount).map { "@Instantiated side\($0)Builder: Instantiator<Side\($0)>" }),
		] + (0..<sideCount).map { type("Side\($0)", ["@Instantiated hubBuilder: Instantiator<Hub>"]) }
	}

	private static func file(_ types: [String]) -> String {
		"import SafeDI\n\n" + types.joined(separator: "\n")
	}

	/// A class with `properties`, each spelled `@Macro label: Type`, and `defaults`, each an initializer parameter with its
	/// default value. `fulfilling` is a protocol that the type is declared to fulfill.
	private static func type(
		_ name: String,
		_ properties: [String] = [],
		defaults: [String] = [],
		hasMock: Bool = false,
		fulfilling additionalType: String? = nil,
	) -> String {
		let declared = properties.map { property in
			let words = property.split(separator: " ", maxSplits: 1)
			return (macro: words[0], declaration: words[1])
		}
		let parameters = declared.map { String($0.declaration) } + defaults
		let labels = parameters.map { $0.prefix { $0 != ":" } }
		let arguments = (additionalType.map { ["fulfillingAdditionalTypes: [\($0).self]"] } ?? []) + (hasMock ? ["generateMock: true"] : [])
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
		public final class \(name): Instantiable\(additionalType.map { ", " + $0 } ?? "") {
			public init(\(parameters.joined(separator: ", "))) {
		\(labels.map { "\t\tself.\($0) = \($0)\n" }.joined())\t}

		\(declared.map { "\t\($0.macro) public let \($0.declaration)\n" }.joined())\(defaults.map { "\tpublic let \($0.prefix { $0 != "=" }.dropLast())\n" }.joined())}

		"""
	}
}
