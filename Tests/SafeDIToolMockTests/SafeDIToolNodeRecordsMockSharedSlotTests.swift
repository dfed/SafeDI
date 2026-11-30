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

/// A module that mocks several types on one cycle of builders: every mock's tree holds the same places of the cycle, so
/// what the mocks could share is each place's function. Each cell lays every mock root out from node records and holds
/// the values it builds, lap by lap around the cycle and with an override, to those the mock's walk builds
/// (`MockKindsAcceptance`), whichever of the mocks a place's function is written for.
struct SafeDIToolNodeRecordsMockSharedSlotTests: ~Copyable {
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

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenBothTypesOfCycleAreMocked() async throws {
		let names = ["Alpha", "Bravo"]
		try await MockKindsAcceptance.expectLaidOutValues(
			fixtureFiles: Self.ring(names),
			probes: Self.probes(aroundRing: names, laps: 5),
			// The values run to 921 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 53d147b3b1cb14a5ffa430b2b11b04e75ddb1b583800bfcfb84e3482969f40c4, 921 lines",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenEveryTypeOfCycleOfThreeIsMocked() async throws {
		let names = ["Alpha", "Bravo", "Charlie"]
		try await MockKindsAcceptance.expectLaidOutValues(
			fixtureFiles: Self.ring(names),
			probes: Self.probes(aroundRing: names, laps: 7),
			// The values run to 3571 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 71daf01517286b26b3276411b1ce16059db7e075a4d8786442aad2addf396ccc, 3571 lines",
			filesToDelete: &filesToDelete,
		)
	}

	/// Which edge of a cycle the configurations leave out follows the types' names, so each order of three names around
	/// the cycle leaves out another edge, and every mock must hold in each.
	@Test(.mockEndState, arguments: [
		["Alpha", "Bravo", "Charlie"],
		["Alpha", "Charlie", "Bravo"],
		["Bravo", "Alpha", "Charlie"],
		["Bravo", "Charlie", "Alpha"],
		["Charlie", "Alpha", "Bravo"],
		["Charlie", "Bravo", "Alpha"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenCycleOfThreeMockedTypesIsNamedInEveryOrder(names: [String]) async throws {
		// A type off the cycle enters it too, so a mock whose root is on no cycle holds the same places.
		var fixtureFiles = Self.ring(names)
		fixtureFiles["Entry.swift"] = Self.type("Entry", building: [names[1]])
		let pinnedValues: [String: String] = [
			// The values run to 2891 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			"Alpha Bravo Charlie": "sha256 8facbf33de3e7a9bba807132d4587fd580775286ea4f447b2b0047dc308db84a, 2891 lines",
			// The values run to 2891 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			"Alpha Charlie Bravo": "sha256 89ae530e70e6c46b6fb85ae9f250e07a6ada9dacc1b1356ee0d25b1afd360586, 2891 lines",
			// The values run to 2891 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			"Bravo Alpha Charlie": "sha256 12bef0da5e04eeb5b7dc36a44e17f9a000013e6b9f16a099702d45bdbb7e71cd, 2891 lines",
			// The values run to 2891 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			"Bravo Charlie Alpha": "sha256 cd0e225d34b257d6adfcae710e832959c19d12ae9b16d4922e1833619b648a04, 2891 lines",
			// The values run to 2891 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			"Charlie Alpha Bravo": "sha256 63f94c7c7661f882ef5236f97f0c74af873db1511707af8059ed542b8ae2afa3, 2891 lines",
			// The values run to 2891 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			"Charlie Bravo Alpha": "sha256 5639e9ff7734828b7107a2be329bb1faa8df413dc6dab3c2fa181f6bd063ab46, 2891 lines",
		]
		let values = try #require(pinnedValues[names.joined(separator: " ")])
		try await MockKindsAcceptance.expectLaidOutValues(
			fixtureFiles: fixtureFiles,
			probes: Self.probes(aroundRing: names, laps: 4)
				+ Self.probes(from: "Entry", path: [names[1]] + Self.path(aroundRing: names, from: 2, steps: 4), graph: Self.graph(ofRing: names)),
			values: values,
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenTwoMockedCyclesShareAType() async throws {
		// `Hub` builds `Left`, which builds `Hub`, and `Right`, which builds `Hub`: two cycles through one type.
		let fixtureFiles = [
			"Marked.swift": Self.markedFile,
			"Hub.swift": Self.type("Hub", building: ["Left", "Right"]),
			"Left.swift": Self.type("Left", building: ["Hub"]),
			"Right.swift": Self.type("Right", building: ["Hub"]),
		]
		let paths = [
			["Left", "Hub", "Right", "Hub", "Left", "Hub"],
			["Right", "Hub", "Left", "Hub", "Right", "Hub"],
		]
		let graph = ["Hub": ["Left", "Right"], "Left": ["Hub"], "Right": ["Hub"]]
		try await MockKindsAcceptance.expectLaidOutValues(
			fixtureFiles: fixtureFiles,
			probes: paths.flatMap { Self.probes(from: "Hub", path: $0, graph: graph) }
				+ Self.probes(from: "Left", path: ["Hub", "Right", "Hub", "Left", "Hub"], graph: graph)
				+ Self.probes(from: "Right", path: ["Hub", "Left", "Hub", "Right", "Hub"], graph: graph),
			// The values run to 28841 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 22f355259d084b24435b0243cafd785601f9f160aea688870d0b8192c9ec3be5, 28841 lines",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenRootOffCycleEntersItAtTwoMockedTypes() async throws {
		let names = ["Alpha", "Bravo", "Charlie"]
		var fixtureFiles = Self.ring(names)
		fixtureFiles["Entry.swift"] = Self.type("Entry", building: ["Alpha", "Charlie"])
		try await MockKindsAcceptance.expectLaidOutValues(
			fixtureFiles: fixtureFiles,
			probes: Self.probes(aroundRing: names, laps: 4)
				+ Self.probes(from: "Entry", path: ["Alpha"] + Self.path(aroundRing: names, from: 1, steps: 5), graph: Self.graph(ofRing: names))
				+ Self.probes(from: "Entry", path: ["Charlie"] + Self.path(aroundRing: names, from: 0, steps: 5), graph: Self.graph(ofRing: names)),
			// The values run to 4081 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 8ec7abaef985d140c6003201cb5eabc709f18ebdd5ee279c1278f1f73f1ea997, 4081 lines",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenEveryTypeOfSendableCycleIsMocked() async throws {
		let names = ["Alpha", "Bravo", "Charlie"]
		try await MockKindsAcceptance.expectLaidOutValues(
			fixtureFiles: Self.ring(names, wrapper: "SendableInstantiator"),
			probes: names.indices.flatMap { index in
				Self.probes(from: names[index], path: Self.path(aroundRing: names, from: index + 1, steps: 7))
			},
			// The values run to 1198 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 4d520163b14c58cedbaf715dd36a16fb44f3a55ad5a7197dd640fc5836248685, 1198 lines",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenMockedCycleMemberReceivesValueInstantiatedAboveCycle() async throws {
		// `Top` builds `token` and enters the cycle; `Bravo`, on the cycle, receives `token`. From `Top`'s mock every lap's
		// `Bravo` holds `Top`'s token; a mock whose root is on the cycle promotes one token for every lap.
		let fixtureFiles = [
			"Marked.swift": Self.markedFile,
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
			"Top.swift": """
			@Instantiable(generateMock: true)
			public final class Top: Instantiable {
			    public init(token: Token, alphaBuilder: Instantiator<Alpha>) {
			        self.token = token
			        self.alphaBuilder = alphaBuilder
			    }

			    @Instantiated let token: Token
			    @Instantiated let alphaBuilder: Instantiator<Alpha>
			}
			""",
			"Alpha.swift": Self.type("Alpha", building: ["Bravo"]),
			"Bravo.swift": """
			@Instantiable(generateMock: true)
			public final class Bravo: Instantiable {
			    public init(token: Token, alphaBuilder: Instantiator<Alpha>) {
			        self.token = token
			        self.alphaBuilder = alphaBuilder
			    }

			    @Received let token: Token
			    @Instantiated let alphaBuilder: Instantiator<Alpha>
			}
			""",
		]
		let graph = ["Alpha": ["Bravo"]]
		try await MockKindsAcceptance.expectLaidOutValues(
			fixtureFiles: fixtureFiles,
			probes: Self.probes(from: "Top", path: ["Alpha", "Bravo", "Alpha", "Bravo", "Alpha"], graph: graph)
				+ Self.probes(from: "Alpha", path: ["Bravo", "Alpha", "Bravo", "Alpha", "Bravo"])
				+ Self.probes(from: "Bravo", path: ["Alpha", "Bravo", "Alpha", "Bravo", "Alpha"], graph: graph),
			// The values run to 1151 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 231fd0bf59df2abe542949fd3b296b4eb357e5f487c55401efb352cee02a0558, 1151 lines",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenMockedCycleMemberReceivesValueTheMockTakesAsParameter() async throws {
		// Nothing builds a `String`, so every mock takes `name` as a parameter, which each lap's `Bravo` reads from
		// `mock()`'s own scope.
		let fixtureFiles = [
			"Marked.swift": Self.markedFile,
			"Alpha.swift": Self.type("Alpha", building: ["Bravo"]),
			"Bravo.swift": """
			@Instantiable(generateMock: true)
			public final class Bravo: Instantiable {
			    public init(name: String, charlieBuilder: Instantiator<Charlie>) {
			        self.name = name
			        self.charlieBuilder = charlieBuilder
			    }

			    @Received let name: String
			    @Instantiated let charlieBuilder: Instantiator<Charlie>
			}
			""",
			"Charlie.swift": Self.type("Charlie", building: ["Alpha"]),
		]
		let names = ["Alpha", "Bravo", "Charlie"]
		let graph = ["Alpha": ["Bravo"], "Charlie": ["Alpha"]]
		try await MockKindsAcceptance.expectLaidOutValues(
			fixtureFiles: fixtureFiles,
			probes: Self.probes(from: "Alpha", path: Self.path(aroundRing: names, from: 1, steps: 7), arguments: "name: \"given\"")
				+ Self.probes(from: "Bravo", path: Self.path(aroundRing: names, from: 2, steps: 7), graph: graph, arguments: "name: \"given\"")
				+ Self.probes(from: "Charlie", path: Self.path(aroundRing: names, from: 0, steps: 7), graph: graph, arguments: "name: \"given\""),
			// The values run to 2976 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
			values: "sha256 f73d0262cb8bcb70b6dc22eec809ca6805c0a376457c8d4f40d595ff89fd157a, 2976 lines",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenMockedCycleHoldsMainActorTypeAndNonisolatedType() async throws {
		// A function that builds `Alpha` is the main actor's, and one that builds `Bravo` is not: a function shared by
		// every mock of the module would be declared outside both. `Entry` is a main actor type off the cycle.
		let fixtureFiles = [
			"Unchecked.swift": Self.uncheckedFile,
			"Entry.swift": Self.type("Entry", building: ["Alpha"], attribute: "@MainActor"),
			"Alpha.swift": Self.type("Alpha", building: ["Bravo"], attribute: "@MainActor"),
			"Bravo.swift": Self.type("Bravo", building: ["Alpha"], mockAttributes: "@MainActor"),
		]
		let onMainActor: (String) -> String = { "MainActor.assumeIsolated { Unchecked(\($0)) }.value" }
		try await MockKindsAcceptance.expectLaidOutValues(
			fixtureFiles: fixtureFiles,
			probes: Self.probes(from: "Entry", path: ["Alpha", "Bravo", "Alpha", "Bravo", "Alpha"], wrapping: onMainActor)
				+ Self.probes(from: "Alpha", path: ["Bravo", "Alpha", "Bravo", "Alpha", "Bravo"], wrapping: onMainActor)
				+ Self.probes(from: "Bravo", path: ["Alpha", "Bravo", "Alpha", "Bravo", "Alpha"], wrapping: onMainActor),
			values: """
			probe Entry step 0 to Alpha
			<1> Alpha
			  bravoBuilder: <2> Instantiator<Bravo>
			    instantiate(): <3> Bravo
			      alphaBuilder: <4> Instantiator<Alpha>
			        instantiate(): <5> Alpha
			          bravoBuilder: <6> Instantiator<Bravo>
			            instantiate(): <7> Bravo
			              alphaBuilder: <8> Instantiator<Alpha>
			                instantiate(): <9> Alpha
			                  bravoBuilder: <10> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			                instantiate() again: <11> Alpha
			                  bravoBuilder: <12> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			            instantiate() again: <13> Bravo
			              alphaBuilder: <14> Instantiator<Alpha>
			                instantiate(): <15> Alpha
			                  bravoBuilder: <16> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			        instantiate() again: <17> Alpha
			          bravoBuilder: <18> Instantiator<Bravo>
			            instantiate(): <19> Bravo
			              alphaBuilder: <20> Instantiator<Alpha>
			                instantiate(): <21> Alpha
			                  bravoBuilder: <22> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			    instantiate() again: <23> Bravo
			      alphaBuilder: <24> Instantiator<Alpha>
			        instantiate(): <25> Alpha
			          bravoBuilder: <26> Instantiator<Bravo>
			            instantiate(): <27> Bravo
			              alphaBuilder: <28> Instantiator<Alpha>
			                instantiate(): <29> Alpha
			                  bravoBuilder: <30> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			probe Entry step 1 to Bravo
			<1> Bravo
			  alphaBuilder: <2> Instantiator<Alpha>
			    instantiate(): <3> Alpha
			      bravoBuilder: <4> Instantiator<Bravo>
			        instantiate(): <5> Bravo
			          alphaBuilder: <6> Instantiator<Alpha>
			            instantiate(): <7> Alpha
			              bravoBuilder: <8> Instantiator<Bravo>
			                instantiate(): <9> Bravo
			                  alphaBuilder: <10> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                instantiate() again: <11> Bravo
			                  alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			            instantiate() again: <13> Alpha
			              bravoBuilder: <14> Instantiator<Bravo>
			                instantiate(): <15> Bravo
			                  alphaBuilder: <16> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			        instantiate() again: <17> Bravo
			          alphaBuilder: <18> Instantiator<Alpha>
			            instantiate(): <19> Alpha
			              bravoBuilder: <20> Instantiator<Bravo>
			                instantiate(): <21> Bravo
			                  alphaBuilder: <22> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			    instantiate() again: <23> Alpha
			      bravoBuilder: <24> Instantiator<Bravo>
			        instantiate(): <25> Bravo
			          alphaBuilder: <26> Instantiator<Alpha>
			            instantiate(): <27> Alpha
			              bravoBuilder: <28> Instantiator<Bravo>
			                instantiate(): <29> Bravo
			                  alphaBuilder: <30> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			probe Entry step 2 to Alpha
			<1> Alpha
			  bravoBuilder: <2> Instantiator<Bravo>
			    instantiate(): <3> Bravo
			      alphaBuilder: <4> Instantiator<Alpha>
			        instantiate(): <5> Alpha
			          bravoBuilder: <6> Instantiator<Bravo>
			            instantiate(): <7> Bravo
			              alphaBuilder: <8> Instantiator<Alpha>
			                instantiate(): <9> Alpha
			                  bravoBuilder: <10> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			                instantiate() again: <11> Alpha
			                  bravoBuilder: <12> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			            instantiate() again: <13> Bravo
			              alphaBuilder: <14> Instantiator<Alpha>
			                instantiate(): <15> Alpha
			                  bravoBuilder: <16> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			        instantiate() again: <17> Alpha
			          bravoBuilder: <18> Instantiator<Bravo>
			            instantiate(): <19> Bravo
			              alphaBuilder: <20> Instantiator<Alpha>
			                instantiate(): <21> Alpha
			                  bravoBuilder: <22> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			    instantiate() again: <23> Bravo
			      alphaBuilder: <24> Instantiator<Alpha>
			        instantiate(): <25> Alpha
			          bravoBuilder: <26> Instantiator<Bravo>
			            instantiate(): <27> Bravo
			              alphaBuilder: <28> Instantiator<Alpha>
			                instantiate(): <29> Alpha
			                  bravoBuilder: <30> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			probe Entry step 3 to Bravo
			<1> Bravo
			  alphaBuilder: <2> Instantiator<Alpha>
			    instantiate(): <3> Alpha
			      bravoBuilder: <4> Instantiator<Bravo>
			        instantiate(): <5> Bravo
			          alphaBuilder: <6> Instantiator<Alpha>
			            instantiate(): <7> Alpha
			              bravoBuilder: <8> Instantiator<Bravo>
			                instantiate(): <9> Bravo
			                  alphaBuilder: <10> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                instantiate() again: <11> Bravo
			                  alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			            instantiate() again: <13> Alpha
			              bravoBuilder: <14> Instantiator<Bravo>
			                instantiate(): <15> Bravo
			                  alphaBuilder: <16> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			        instantiate() again: <17> Bravo
			          alphaBuilder: <18> Instantiator<Alpha>
			            instantiate(): <19> Alpha
			              bravoBuilder: <20> Instantiator<Bravo>
			                instantiate(): <21> Bravo
			                  alphaBuilder: <22> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			    instantiate() again: <23> Alpha
			      bravoBuilder: <24> Instantiator<Bravo>
			        instantiate(): <25> Bravo
			          alphaBuilder: <26> Instantiator<Alpha>
			            instantiate(): <27> Alpha
			              bravoBuilder: <28> Instantiator<Bravo>
			                instantiate(): <29> Bravo
			                  alphaBuilder: <30> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			probe Entry step 4 to Alpha
			<1> Alpha
			  bravoBuilder: <2> Instantiator<Bravo>
			    instantiate(): <3> Bravo
			      alphaBuilder: <4> Instantiator<Alpha>
			        instantiate(): <5> Alpha
			          bravoBuilder: <6> Instantiator<Bravo>
			            instantiate(): <7> Bravo
			              alphaBuilder: <8> Instantiator<Alpha>
			                instantiate(): <9> Alpha
			                  bravoBuilder: <10> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			                instantiate() again: <11> Alpha
			                  bravoBuilder: <12> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			            instantiate() again: <13> Bravo
			              alphaBuilder: <14> Instantiator<Alpha>
			                instantiate(): <15> Alpha
			                  bravoBuilder: <16> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			        instantiate() again: <17> Alpha
			          bravoBuilder: <18> Instantiator<Bravo>
			            instantiate(): <19> Bravo
			              alphaBuilder: <20> Instantiator<Alpha>
			                instantiate(): <21> Alpha
			                  bravoBuilder: <22> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			    instantiate() again: <23> Bravo
			      alphaBuilder: <24> Instantiator<Alpha>
			        instantiate(): <25> Alpha
			          bravoBuilder: <26> Instantiator<Bravo>
			            instantiate(): <27> Bravo
			              alphaBuilder: <28> Instantiator<Alpha>
			                instantiate(): <29> Alpha
			                  bravoBuilder: <30> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			probe Alpha step 0 to Bravo
			<1> Bravo
			  alphaBuilder: <2> Instantiator<Alpha>
			    instantiate(): <3> Alpha
			      bravoBuilder: <4> Instantiator<Bravo>
			        instantiate(): <5> Bravo
			          alphaBuilder: <6> Instantiator<Alpha>
			            instantiate(): <7> Alpha
			              bravoBuilder: <8> Instantiator<Bravo>
			                instantiate(): <9> Bravo
			                  alphaBuilder: <10> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                instantiate() again: <11> Bravo
			                  alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			            instantiate() again: <13> Alpha
			              bravoBuilder: <14> Instantiator<Bravo>
			                instantiate(): <15> Bravo
			                  alphaBuilder: <16> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			        instantiate() again: <17> Bravo
			          alphaBuilder: <18> Instantiator<Alpha>
			            instantiate(): <19> Alpha
			              bravoBuilder: <20> Instantiator<Bravo>
			                instantiate(): <21> Bravo
			                  alphaBuilder: <22> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			    instantiate() again: <23> Alpha
			      bravoBuilder: <24> Instantiator<Bravo>
			        instantiate(): <25> Bravo
			          alphaBuilder: <26> Instantiator<Alpha>
			            instantiate(): <27> Alpha
			              bravoBuilder: <28> Instantiator<Bravo>
			                instantiate(): <29> Bravo
			                  alphaBuilder: <30> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			probe Alpha step 1 to Alpha
			<1> Alpha
			  bravoBuilder: <2> Instantiator<Bravo>
			    instantiate(): <3> Bravo
			      alphaBuilder: <4> Instantiator<Alpha>
			        instantiate(): <5> Alpha
			          bravoBuilder: <6> Instantiator<Bravo>
			            instantiate(): <7> Bravo
			              alphaBuilder: <8> Instantiator<Alpha>
			                instantiate(): <9> Alpha
			                  bravoBuilder: <10> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			                instantiate() again: <11> Alpha
			                  bravoBuilder: <12> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			            instantiate() again: <13> Bravo
			              alphaBuilder: <14> Instantiator<Alpha>
			                instantiate(): <15> Alpha
			                  bravoBuilder: <16> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			        instantiate() again: <17> Alpha
			          bravoBuilder: <18> Instantiator<Bravo>
			            instantiate(): <19> Bravo
			              alphaBuilder: <20> Instantiator<Alpha>
			                instantiate(): <21> Alpha
			                  bravoBuilder: <22> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			    instantiate() again: <23> Bravo
			      alphaBuilder: <24> Instantiator<Alpha>
			        instantiate(): <25> Alpha
			          bravoBuilder: <26> Instantiator<Bravo>
			            instantiate(): <27> Bravo
			              alphaBuilder: <28> Instantiator<Alpha>
			                instantiate(): <29> Alpha
			                  bravoBuilder: <30> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			probe Alpha step 2 to Bravo
			<1> Bravo
			  alphaBuilder: <2> Instantiator<Alpha>
			    instantiate(): <3> Alpha
			      bravoBuilder: <4> Instantiator<Bravo>
			        instantiate(): <5> Bravo
			          alphaBuilder: <6> Instantiator<Alpha>
			            instantiate(): <7> Alpha
			              bravoBuilder: <8> Instantiator<Bravo>
			                instantiate(): <9> Bravo
			                  alphaBuilder: <10> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                instantiate() again: <11> Bravo
			                  alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			            instantiate() again: <13> Alpha
			              bravoBuilder: <14> Instantiator<Bravo>
			                instantiate(): <15> Bravo
			                  alphaBuilder: <16> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			        instantiate() again: <17> Bravo
			          alphaBuilder: <18> Instantiator<Alpha>
			            instantiate(): <19> Alpha
			              bravoBuilder: <20> Instantiator<Bravo>
			                instantiate(): <21> Bravo
			                  alphaBuilder: <22> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			    instantiate() again: <23> Alpha
			      bravoBuilder: <24> Instantiator<Bravo>
			        instantiate(): <25> Bravo
			          alphaBuilder: <26> Instantiator<Alpha>
			            instantiate(): <27> Alpha
			              bravoBuilder: <28> Instantiator<Bravo>
			                instantiate(): <29> Bravo
			                  alphaBuilder: <30> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			probe Alpha step 3 to Alpha
			<1> Alpha
			  bravoBuilder: <2> Instantiator<Bravo>
			    instantiate(): <3> Bravo
			      alphaBuilder: <4> Instantiator<Alpha>
			        instantiate(): <5> Alpha
			          bravoBuilder: <6> Instantiator<Bravo>
			            instantiate(): <7> Bravo
			              alphaBuilder: <8> Instantiator<Alpha>
			                instantiate(): <9> Alpha
			                  bravoBuilder: <10> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			                instantiate() again: <11> Alpha
			                  bravoBuilder: <12> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			            instantiate() again: <13> Bravo
			              alphaBuilder: <14> Instantiator<Alpha>
			                instantiate(): <15> Alpha
			                  bravoBuilder: <16> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			        instantiate() again: <17> Alpha
			          bravoBuilder: <18> Instantiator<Bravo>
			            instantiate(): <19> Bravo
			              alphaBuilder: <20> Instantiator<Alpha>
			                instantiate(): <21> Alpha
			                  bravoBuilder: <22> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			    instantiate() again: <23> Bravo
			      alphaBuilder: <24> Instantiator<Alpha>
			        instantiate(): <25> Alpha
			          bravoBuilder: <26> Instantiator<Bravo>
			            instantiate(): <27> Bravo
			              alphaBuilder: <28> Instantiator<Alpha>
			                instantiate(): <29> Alpha
			                  bravoBuilder: <30> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			probe Alpha step 4 to Bravo
			<1> Bravo
			  alphaBuilder: <2> Instantiator<Alpha>
			    instantiate(): <3> Alpha
			      bravoBuilder: <4> Instantiator<Bravo>
			        instantiate(): <5> Bravo
			          alphaBuilder: <6> Instantiator<Alpha>
			            instantiate(): <7> Alpha
			              bravoBuilder: <8> Instantiator<Bravo>
			                instantiate(): <9> Bravo
			                  alphaBuilder: <10> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                instantiate() again: <11> Bravo
			                  alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			            instantiate() again: <13> Alpha
			              bravoBuilder: <14> Instantiator<Bravo>
			                instantiate(): <15> Bravo
			                  alphaBuilder: <16> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			        instantiate() again: <17> Bravo
			          alphaBuilder: <18> Instantiator<Alpha>
			            instantiate(): <19> Alpha
			              bravoBuilder: <20> Instantiator<Bravo>
			                instantiate(): <21> Bravo
			                  alphaBuilder: <22> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			    instantiate() again: <23> Alpha
			      bravoBuilder: <24> Instantiator<Bravo>
			        instantiate(): <25> Bravo
			          alphaBuilder: <26> Instantiator<Alpha>
			            instantiate(): <27> Alpha
			              bravoBuilder: <28> Instantiator<Bravo>
			                instantiate(): <29> Bravo
			                  alphaBuilder: <30> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			probe Bravo step 0 to Alpha
			<1> Alpha
			  bravoBuilder: <2> Instantiator<Bravo>
			    instantiate(): <3> Bravo
			      alphaBuilder: <4> Instantiator<Alpha>
			        instantiate(): <5> Alpha
			          bravoBuilder: <6> Instantiator<Bravo>
			            instantiate(): <7> Bravo
			              alphaBuilder: <8> Instantiator<Alpha>
			                instantiate(): <9> Alpha
			                  bravoBuilder: <10> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			                instantiate() again: <11> Alpha
			                  bravoBuilder: <12> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			            instantiate() again: <13> Bravo
			              alphaBuilder: <14> Instantiator<Alpha>
			                instantiate(): <15> Alpha
			                  bravoBuilder: <16> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			        instantiate() again: <17> Alpha
			          bravoBuilder: <18> Instantiator<Bravo>
			            instantiate(): <19> Bravo
			              alphaBuilder: <20> Instantiator<Alpha>
			                instantiate(): <21> Alpha
			                  bravoBuilder: <22> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			    instantiate() again: <23> Bravo
			      alphaBuilder: <24> Instantiator<Alpha>
			        instantiate(): <25> Alpha
			          bravoBuilder: <26> Instantiator<Bravo>
			            instantiate(): <27> Bravo
			              alphaBuilder: <28> Instantiator<Alpha>
			                instantiate(): <29> Alpha
			                  bravoBuilder: <30> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			probe Bravo step 1 to Bravo
			<1> Bravo
			  alphaBuilder: <2> Instantiator<Alpha>
			    instantiate(): <3> Alpha
			      bravoBuilder: <4> Instantiator<Bravo>
			        instantiate(): <5> Bravo
			          alphaBuilder: <6> Instantiator<Alpha>
			            instantiate(): <7> Alpha
			              bravoBuilder: <8> Instantiator<Bravo>
			                instantiate(): <9> Bravo
			                  alphaBuilder: <10> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                instantiate() again: <11> Bravo
			                  alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			            instantiate() again: <13> Alpha
			              bravoBuilder: <14> Instantiator<Bravo>
			                instantiate(): <15> Bravo
			                  alphaBuilder: <16> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			        instantiate() again: <17> Bravo
			          alphaBuilder: <18> Instantiator<Alpha>
			            instantiate(): <19> Alpha
			              bravoBuilder: <20> Instantiator<Bravo>
			                instantiate(): <21> Bravo
			                  alphaBuilder: <22> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			    instantiate() again: <23> Alpha
			      bravoBuilder: <24> Instantiator<Bravo>
			        instantiate(): <25> Bravo
			          alphaBuilder: <26> Instantiator<Alpha>
			            instantiate(): <27> Alpha
			              bravoBuilder: <28> Instantiator<Bravo>
			                instantiate(): <29> Bravo
			                  alphaBuilder: <30> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			probe Bravo step 2 to Alpha
			<1> Alpha
			  bravoBuilder: <2> Instantiator<Bravo>
			    instantiate(): <3> Bravo
			      alphaBuilder: <4> Instantiator<Alpha>
			        instantiate(): <5> Alpha
			          bravoBuilder: <6> Instantiator<Bravo>
			            instantiate(): <7> Bravo
			              alphaBuilder: <8> Instantiator<Alpha>
			                instantiate(): <9> Alpha
			                  bravoBuilder: <10> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			                instantiate() again: <11> Alpha
			                  bravoBuilder: <12> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			            instantiate() again: <13> Bravo
			              alphaBuilder: <14> Instantiator<Alpha>
			                instantiate(): <15> Alpha
			                  bravoBuilder: <16> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			        instantiate() again: <17> Alpha
			          bravoBuilder: <18> Instantiator<Bravo>
			            instantiate(): <19> Bravo
			              alphaBuilder: <20> Instantiator<Alpha>
			                instantiate(): <21> Alpha
			                  bravoBuilder: <22> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			    instantiate() again: <23> Bravo
			      alphaBuilder: <24> Instantiator<Alpha>
			        instantiate(): <25> Alpha
			          bravoBuilder: <26> Instantiator<Bravo>
			            instantiate(): <27> Bravo
			              alphaBuilder: <28> Instantiator<Alpha>
			                instantiate(): <29> Alpha
			                  bravoBuilder: <30> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			probe Bravo step 3 to Bravo
			<1> Bravo
			  alphaBuilder: <2> Instantiator<Alpha>
			    instantiate(): <3> Alpha
			      bravoBuilder: <4> Instantiator<Bravo>
			        instantiate(): <5> Bravo
			          alphaBuilder: <6> Instantiator<Alpha>
			            instantiate(): <7> Alpha
			              bravoBuilder: <8> Instantiator<Bravo>
			                instantiate(): <9> Bravo
			                  alphaBuilder: <10> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                instantiate() again: <11> Bravo
			                  alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			            instantiate() again: <13> Alpha
			              bravoBuilder: <14> Instantiator<Bravo>
			                instantiate(): <15> Bravo
			                  alphaBuilder: <16> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			        instantiate() again: <17> Bravo
			          alphaBuilder: <18> Instantiator<Alpha>
			            instantiate(): <19> Alpha
			              bravoBuilder: <20> Instantiator<Bravo>
			                instantiate(): <21> Bravo
			                  alphaBuilder: <22> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			    instantiate() again: <23> Alpha
			      bravoBuilder: <24> Instantiator<Bravo>
			        instantiate(): <25> Bravo
			          alphaBuilder: <26> Instantiator<Alpha>
			            instantiate(): <27> Alpha
			              bravoBuilder: <28> Instantiator<Bravo>
			                instantiate(): <29> Bravo
			                  alphaBuilder: <30> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			probe Bravo step 4 to Alpha
			<1> Alpha
			  bravoBuilder: <2> Instantiator<Bravo>
			    instantiate(): <3> Bravo
			      alphaBuilder: <4> Instantiator<Alpha>
			        instantiate(): <5> Alpha
			          bravoBuilder: <6> Instantiator<Bravo>
			            instantiate(): <7> Bravo
			              alphaBuilder: <8> Instantiator<Alpha>
			                instantiate(): <9> Alpha
			                  bravoBuilder: <10> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			                instantiate() again: <11> Alpha
			                  bravoBuilder: <12> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			            instantiate() again: <13> Bravo
			              alphaBuilder: <14> Instantiator<Alpha>
			                instantiate(): <15> Alpha
			                  bravoBuilder: <16> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			        instantiate() again: <17> Alpha
			          bravoBuilder: <18> Instantiator<Bravo>
			            instantiate(): <19> Bravo
			              alphaBuilder: <20> Instantiator<Alpha>
			                instantiate(): <21> Alpha
			                  bravoBuilder: <22> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			    instantiate() again: <23> Bravo
			      alphaBuilder: <24> Instantiator<Alpha>
			        instantiate(): <25> Alpha
			          bravoBuilder: <26> Instantiator<Bravo>
			            instantiate(): <27> Bravo
			              alphaBuilder: <28> Instantiator<Alpha>
			                instantiate(): <29> Alpha
			                  bravoBuilder: <30> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)

			""",
			filesToDelete: &filesToDelete,
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compiles_whenEveryTypeOfCycleIsMockedInModuleDefaultingToMainActor() async throws {
		let names = ["Alpha", "Bravo", "Charlie"]
		let fixtureFiles = Self.ring(names)
		_ = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: fixtureFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			verificationCompilerSettings: VerificationCompilerSettings(defaultIsolation: "MainActor"),
		)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenMockedCycleHoldsActor() async throws {
		// An actor is sent a value a cycle's function builds, so the places entered are declared `Sendable`: with every
		// type of the cycle mocked, what the other mocks share must leave it compiling and building the walk's values.
		let fixtureFiles = [
			"Marked.swift": Self.markedFile,
			"Alpha.swift": """
			@Instantiable(generateMock: true)
			public actor Alpha: Instantiable {
			    public init(bravo: Bravo) {
			        self.bravo = bravo
			    }

			    @Instantiated let bravo: Bravo
			}
			""",
			"Bravo.swift": Self.type("Bravo", building: ["Alpha"]),
		]
		_ = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		try await MockKindsAcceptance.expectLaidOutValues(fixtureFiles: fixtureFiles, probes: [
			DifferentialValueProbe("Alpha.mock()"),
			DifferentialValueProbe("Bravo.mock()"),
			DifferentialValueProbe("Bravo.mock().alphaBuilder.instantiate()"),
		], values: """
		probe Alpha.mock()
		<1> Alpha
		  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		  bravo: <2> Bravo
		    alphaBuilder: <3> Instantiator<Alpha>
		      instantiate(): <4> Alpha
		        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		        bravo: <5> Bravo
		          alphaBuilder: <6> Instantiator<Alpha>
		            instantiate(): <7> Alpha
		              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		              bravo: <8> Bravo
		                alphaBuilder: <9> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
		                marker: String ""
		            instantiate() again: <10> Alpha
		              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		              bravo: <11> Bravo
		                alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
		                marker: String ""
		          marker: String ""
		      instantiate() again: <13> Alpha
		        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		        bravo: <14> Bravo
		          alphaBuilder: <15> Instantiator<Alpha>
		            instantiate(): <16> Alpha
		              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		              bravo: <17> Bravo
		                alphaBuilder: <18> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
		                marker: String ""
		          marker: String ""
		    marker: String ""
		probe Bravo.mock()
		<1> Bravo
		  alphaBuilder: <2> Instantiator<Alpha>
		    instantiate(): <3> Alpha
		      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		      bravo: <4> Bravo
		        alphaBuilder: <5> Instantiator<Alpha>
		          instantiate(): <6> Alpha
		            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		            bravo: <7> Bravo
		              alphaBuilder: <8> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
		              marker: String ""
		          instantiate() again: <9> Alpha
		            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		            bravo: <10> Bravo
		              alphaBuilder: <11> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
		              marker: String ""
		        marker: String ""
		    instantiate() again: <12> Alpha
		      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		      bravo: <13> Bravo
		        alphaBuilder: <14> Instantiator<Alpha>
		          instantiate(): <15> Alpha
		            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		            bravo: <16> Bravo
		              alphaBuilder: <17> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
		              marker: String ""
		        marker: String ""
		  marker: String ""
		probe Bravo.mock().alphaBuilder.instantiate()
		<1> Alpha
		  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		  bravo: <2> Bravo
		    alphaBuilder: <3> Instantiator<Alpha>
		      instantiate(): <4> Alpha
		        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		        bravo: <5> Bravo
		          alphaBuilder: <6> Instantiator<Alpha>
		            instantiate(): <7> Alpha
		              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		              bravo: <8> Bravo
		                alphaBuilder: <9> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
		                marker: String ""
		            instantiate() again: <10> Alpha
		              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		              bravo: <11> Bravo
		                alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
		                marker: String ""
		          marker: String ""
		      instantiate() again: <13> Alpha
		        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		        bravo: <14> Bravo
		          alphaBuilder: <15> Instantiator<Alpha>
		            instantiate(): <16> Alpha
		              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		              bravo: <17> Bravo
		                alphaBuilder: <18> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
		                marker: String ""
		          marker: String ""
		    marker: String ""

		""", filesToDelete: &filesToDelete)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_releasesWhatOverrideCaptures_whenValuesBuiltAroundMockedCycleAreReleased() async throws {
		// The places a mock's functions enter hold the configurations, whose overrides capture what the caller's closures
		// capture. Once every value the mock built is released, nothing may keep a place alive.
		// It fails where the generated `mock()` is made to keep its overrides in an object that holds itself (the three
		// lines then read `retained`).
		let names = ["Alpha", "Bravo", "Charlie"]
		let fixtureFiles = Self.ring(names)
		let laidOut = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(laidOut.generatedFiles)),
			running: """
			final class Captured {}

			func build(_ root: String, _ make: (Captured) -> Void) {
			    weak var weakCaptured: Captured?
			    do {
			        let captured = Captured()
			        weakCaptured = captured
			        make(captured)
			    }
			    print(root, weakCaptured == nil ? "released" : "retained")
			}

			build("Alpha") { captured in
			    let alpha = Alpha.mock(safeDIOverrides: .init(bravoBuilder: .init({ _ = captured; return Bravo(charlieBuilder: $0) })))
			    _ = alpha.bravoBuilder.instantiate().charlieBuilder.instantiate().alphaBuilder.instantiate().bravoBuilder.instantiate()
			}
			build("Bravo") { captured in
			    let bravo = Bravo.mock(safeDIOverrides: .init(charlieBuilder: .init({ _ = captured; return Charlie(alphaBuilder: $0) })))
			    _ = bravo.charlieBuilder.instantiate().alphaBuilder.instantiate().bravoBuilder.instantiate().charlieBuilder.instantiate()
			}
			build("Charlie") { captured in
			    let charlie = Charlie.mock(safeDIOverrides: .init(alphaBuilder: .init({ _ = captured; return Alpha(bravoBuilder: $0) })))
			    _ = charlie.alphaBuilder.instantiate().bravoBuilder.instantiate().charlieBuilder.instantiate().alphaBuilder.instantiate()
			}
			""",
			filesToDelete: &filesToDelete,
		)

		// Nothing is printed where compile verification is disabled.
		#expect(printed ?? "Alpha released\nBravo released\nCharlie released\n" == "Alpha released\nBravo released\nCharlie released\n")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenMockedCycleMemberCallsAnotherModulesPublicMock() async throws {
		// `Bravo`, on the cycle, holds `Feed`'s `Screen`, which `App` cannot build, so each lap's function of `Bravo` calls
		// `Screen`'s public mock, in whichever mock of `App` the function is written.
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: [
				"Screen.swift": """
				import SafeDI

				@Instantiable
				public final class Analytics: Instantiable {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    init(analytics: Analytics) {
				        self.analytics = analytics
				    }

				    @Instantiated let analytics: Analytics
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: [
				"Marked.swift": Self.markedFile,
				"Alpha.swift": "import SafeDI\n\n" + Self.type("Alpha", building: ["Bravo"]),
				"Bravo.swift": """
				import Feed
				import SafeDI

				@Instantiable(generateMock: true)
				public final class Bravo: Instantiable, Marked {
				    public init(screen: Screen, charlieBuilder: Instantiator<Charlie>) {
				        self.screen = screen
				        self.charlieBuilder = charlieBuilder
				    }

				    @Instantiated let screen: Screen
				    @Instantiated let charlieBuilder: Instantiator<Charlie>
				    public var marker = ""
				}
				""",
				"Charlie.swift": "import SafeDI\n\n" + Self.type("Charlie", building: ["Alpha"]),
			], dependencies: ["Feed"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		// In `Bravo`'s mock, the `Bravo` that `Alpha` builds again is reached only beneath `Charlie` -> `Alpha`, the edge the
		// configurations leave out, so no node that builds its `Screen` has a configuration: its call of `Screen`'s public
		// mock hands no overrides.
		#expect(Self.publicMockCallsHandingNoOverrides(of: "Screen", in: output) == [false, false, false, true, false])
		let names = ["Alpha", "Bravo", "Charlie"]
		let graph = ["Alpha": ["Bravo"], "Charlie": ["Alpha"]]
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: Self.probes(from: "Alpha", path: Self.path(aroundRing: names, from: 1, steps: 7))
				+ Self.probes(from: "Bravo", path: Self.path(aroundRing: names, from: 2, steps: 7), graph: graph)
				+ Self.probes(from: "Charlie", path: Self.path(aroundRing: names, from: 0, steps: 7), graph: graph),
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// The values run to 3624 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
		MockEndState.expectValues(description, "sha256 2045ecf15ed4f21526cfda9880a725d1c3fa0fef754015d4f2dd14ed751b2a5d, 3624 lines")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValues_whenTypeBuiltBeneathEdgeConfigurationsLeaveOutCallsAnotherModulesPublicMock() async throws {
		// In `Alpha`'s mock, the `Alpha` that `Bravo` builds again is built only beneath `Bravo` -> `Alpha`, the edge the
		// configurations leave out, where the walk calls `Screen`'s public mock with no overrides, and so does the laid-out
		// mock's function of `Alpha`, which only that edge reaches. In `Bravo`'s mock one function of `Alpha` serves the call
		// along a kept edge and the lap's, and both hand the call its configuration's field.
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: [
				"Screen.swift": """
				import SafeDI

				@Instantiable
				public final class Analytics: Instantiable {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
				    init(analytics: Analytics) {
				        self.analytics = analytics
				    }

				    @Instantiated let analytics: Analytics
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: [
				"Marked.swift": Self.markedFile,
				"Alpha.swift": """
				import Feed
				import SafeDI

				@Instantiable(generateMock: true)
				public final class Alpha: Instantiable, Marked {
				    public init(screen: Screen, bravoBuilder: Instantiator<Bravo>) {
				        self.screen = screen
				        self.bravoBuilder = bravoBuilder
				    }

				    @Instantiated let screen: Screen
				    @Instantiated let bravoBuilder: Instantiator<Bravo>
				    public var marker = ""
				}
				""",
				"Bravo.swift": "import SafeDI\n\n" + Self.type("Bravo", building: ["Alpha"]),
			], dependencies: ["Feed"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		#expect(Self.publicMockCallsHandingNoOverrides(of: "Screen", in: output) == [false, false, true, false])
		let names = ["Alpha", "Bravo"]
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(output: output, modules: modules),
			probes: Self.probes(from: "Alpha", path: Self.path(aroundRing: names, from: 1, steps: 5))
				+ Self.probes(from: "Bravo", path: Self.path(aroundRing: names, from: 0, steps: 5), graph: ["Bravo": ["Alpha"]]),
			filesToDelete: &filesToDelete,
		)

		// Nothing is described where compile verification is off.
		guard let description else { return }
		// The values run to 611 lines, so their SHA-256 and line count stand in for them; a failure prints them whole.
		MockEndState.expectValues(description, "sha256 2cc6b18a3a9f9bdc76999a17c4934df766c01734751f76724031d87e6a289e3c, 611 lines")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesAtMostFourLinesPerTypePerMock_whenEveryTypeOfCycleIsMocked() async throws {
		// Every mock of a cycle of n types declares a function per type, so the mocks' lines grow as a·n² + b·n + c, and
		// three sizes ten apart give a: lines(30) − 2·lines(20) + lines(10) = 200·a. A function may cost a mock no more
		// than the four lines the mock's walk wrote for it.
		var lineCounts = [Int]()
		for size in [10, 20, 30] {
			let names = (0..<size).map { "Ring\($0)" }
			let fixtureFiles = Self.ring(names)
			let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			lineCounts.append(Self.lineCount(of: try #require(output.generatedFiles)))
		}
		let linesPerTypePerMock = (lineCounts[2] - 2 * lineCounts[1] + lineCounts[0]) / 200

		#expect(linesPerTypePerMock <= 4, "lines of the mocks: \(lineCounts)")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachFunctionOfCycleThePlacesEntered_whenBothTypesOfCycleAreMocked() async throws {
		// `Alpha`'s mock declares a function for each type of the cycle, its own included, since `Bravo` builds `Alpha`
		// again. Each is the walk's four lines: it takes the places entered with its own configuration, and hands the
		// next the places with that function's slot entered, so a second lap returns to the first lap's configuration.
		let fixtureFiles = Self.ring(["Alpha", "Bravo"])
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.mockFiles["Alpha+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Alpha {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            bravoBuilder: Bravo.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                bravoBuilder: bravoBuilder
		            )
		        }

		        var bravoBuilder: Bravo.SafeDIMockConfiguration { __safeDI_storage.bravoBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                bravoBuilder: Bravo.SafeDIMockConfiguration
		            ) {
		                self.bravoBuilder = bravoBuilder
		            }

		            let bravoBuilder: Bravo.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Alpha {
		        struct __safeDI_Configured<Configuration> {
		            let configuration: Configuration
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
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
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
		        struct __safeDI_Entered<Configuration> {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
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
		        func __safeDI_bravoBuilder(__safeDI_entered: __safeDI_Entered<Bravo.SafeDIMockConfiguration>) -> Bravo {
		            let alphaBuilder = Instantiator<Alpha> { __safeDI_alphaBuilder(__safeDI_entered: __safeDI_entered.entering(1, Alpha.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(alphaBuilder) } else { Bravo(alphaBuilder: alphaBuilder) }
		        }
		        func __safeDI_alphaBuilder(__safeDI_entered: __safeDI_Entered<Alpha.SafeDIMockConfiguration>) -> Alpha {
		            let bravoBuilder = Instantiator<Bravo> { __safeDI_bravoBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.bravoBuilder)) }
		            return Alpha(bravoBuilder: bravoBuilder)
		        }
		        let bravoBuilder = Instantiator<Bravo> { __safeDI_bravoBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.bravoBuilder)) }
		        return Alpha(bravoBuilder: bravoBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Alpha {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            bravoBuilder: Bravo.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Bravo>) -> Alpha)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                bravoBuilder: bravoBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var bravoBuilder: Bravo.SafeDIMockConfiguration { __safeDI_storage.bravoBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Bravo>) -> Alpha)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                bravoBuilder: Bravo.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Bravo>) -> Alpha)?
		            ) {
		                self.bravoBuilder = bravoBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let bravoBuilder: Bravo.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Bravo>) -> Alpha)?
		        }
		    }
		}
		#endif
		""")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenCycleIsEnteredFromInsideSendableBuilder() async throws {
		// `Alpha` holds a `SendableInstantiator` of `Bravo`, so `Bravo`'s function is `@Sendable` and is handed the places
		// from inside it; `Bravo` holds an `Instantiator` of `Alpha`.
		let fixtureFiles = [
			"Marked.swift": Self.markedFile,
			"Alpha.swift": Self.type("Alpha", building: ["Bravo"], wrapper: "SendableInstantiator"),
			"Bravo.swift": Self.type("Bravo", building: ["Alpha"]),
		]
		try await MockKindsAcceptance.expectLaidOutValues(
			fixtureFiles: fixtureFiles,
			probes: Self.probes(from: "Alpha", path: ["Bravo", "Alpha", "Bravo", "Alpha", "Bravo"])
				+ Self.probes(from: "Bravo", path: ["Alpha", "Bravo", "Alpha", "Bravo", "Alpha"]),
			values: """
			probe Alpha step 0 to Bravo
			<1> Bravo
			  alphaBuilder: <2> Instantiator<Alpha>
			    instantiate(): <3> Alpha
			      bravoBuilder: <4> SendableInstantiator<Bravo>
			        instantiate(): <5> Bravo
			          alphaBuilder: <6> Instantiator<Alpha>
			            instantiate(): <7> Alpha
			              bravoBuilder: <8> SendableInstantiator<Bravo>
			                instantiate(): <9> Bravo
			                  alphaBuilder: <10> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> Bravo
			                  alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			            instantiate() again: <13> Alpha
			              bravoBuilder: <14> SendableInstantiator<Bravo>
			                instantiate(): <15> Bravo
			                  alphaBuilder: <16> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			        instantiate() again: <17> Bravo
			          alphaBuilder: <18> Instantiator<Alpha>
			            instantiate(): <19> Alpha
			              bravoBuilder: <20> SendableInstantiator<Bravo>
			                instantiate(): <21> Bravo
			                  alphaBuilder: <22> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			    instantiate() again: <23> Alpha
			      bravoBuilder: <24> SendableInstantiator<Bravo>
			        instantiate(): <25> Bravo
			          alphaBuilder: <26> Instantiator<Alpha>
			            instantiate(): <27> Alpha
			              bravoBuilder: <28> SendableInstantiator<Bravo>
			                instantiate(): <29> Bravo
			                  alphaBuilder: <30> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			  marker: String ""
			probe Alpha step 1 to Alpha
			<1> Alpha
			  bravoBuilder: <2> SendableInstantiator<Bravo>
			    instantiate(): <3> Bravo
			      alphaBuilder: <4> Instantiator<Alpha>
			        instantiate(): <5> Alpha
			          bravoBuilder: <6> SendableInstantiator<Bravo>
			            instantiate(): <7> Bravo
			              alphaBuilder: <8> Instantiator<Alpha>
			                instantiate(): <9> Alpha
			                  bravoBuilder: <10> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			                instantiate() again: <11> Alpha
			                  bravoBuilder: <12> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			            instantiate() again: <13> Bravo
			              alphaBuilder: <14> Instantiator<Alpha>
			                instantiate(): <15> Alpha
			                  bravoBuilder: <16> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			        instantiate() again: <17> Alpha
			          bravoBuilder: <18> SendableInstantiator<Bravo>
			            instantiate(): <19> Bravo
			              alphaBuilder: <20> Instantiator<Alpha>
			                instantiate(): <21> Alpha
			                  bravoBuilder: <22> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			      marker: String ""
			    instantiate() again: <23> Bravo
			      alphaBuilder: <24> Instantiator<Alpha>
			        instantiate(): <25> Alpha
			          bravoBuilder: <26> SendableInstantiator<Bravo>
			            instantiate(): <27> Bravo
			              alphaBuilder: <28> Instantiator<Alpha>
			                instantiate(): <29> Alpha
			                  bravoBuilder: <30> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			      marker: String ""
			probe Alpha step 2 to Bravo
			<1> Bravo
			  alphaBuilder: <2> Instantiator<Alpha>
			    instantiate(): <3> Alpha
			      bravoBuilder: <4> SendableInstantiator<Bravo>
			        instantiate(): <5> Bravo
			          alphaBuilder: <6> Instantiator<Alpha>
			            instantiate(): <7> Alpha
			              bravoBuilder: <8> SendableInstantiator<Bravo>
			                instantiate(): <9> Bravo
			                  alphaBuilder: <10> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> Bravo
			                  alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			            instantiate() again: <13> Alpha
			              bravoBuilder: <14> SendableInstantiator<Bravo>
			                instantiate(): <15> Bravo
			                  alphaBuilder: <16> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			        instantiate() again: <17> Bravo
			          alphaBuilder: <18> Instantiator<Alpha>
			            instantiate(): <19> Alpha
			              bravoBuilder: <20> SendableInstantiator<Bravo>
			                instantiate(): <21> Bravo
			                  alphaBuilder: <22> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			    instantiate() again: <23> Alpha
			      bravoBuilder: <24> SendableInstantiator<Bravo>
			        instantiate(): <25> Bravo
			          alphaBuilder: <26> Instantiator<Alpha>
			            instantiate(): <27> Alpha
			              bravoBuilder: <28> SendableInstantiator<Bravo>
			                instantiate(): <29> Bravo
			                  alphaBuilder: <30> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			  marker: String ""
			probe Alpha step 3 to Alpha
			<1> Alpha
			  bravoBuilder: <2> SendableInstantiator<Bravo>
			    instantiate(): <3> Bravo
			      alphaBuilder: <4> Instantiator<Alpha>
			        instantiate(): <5> Alpha
			          bravoBuilder: <6> SendableInstantiator<Bravo>
			            instantiate(): <7> Bravo
			              alphaBuilder: <8> Instantiator<Alpha>
			                instantiate(): <9> Alpha
			                  bravoBuilder: <10> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			                instantiate() again: <11> Alpha
			                  bravoBuilder: <12> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			            instantiate() again: <13> Bravo
			              alphaBuilder: <14> Instantiator<Alpha>
			                instantiate(): <15> Alpha
			                  bravoBuilder: <16> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			        instantiate() again: <17> Alpha
			          bravoBuilder: <18> SendableInstantiator<Bravo>
			            instantiate(): <19> Bravo
			              alphaBuilder: <20> Instantiator<Alpha>
			                instantiate(): <21> Alpha
			                  bravoBuilder: <22> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			      marker: String ""
			    instantiate() again: <23> Bravo
			      alphaBuilder: <24> Instantiator<Alpha>
			        instantiate(): <25> Alpha
			          bravoBuilder: <26> SendableInstantiator<Bravo>
			            instantiate(): <27> Bravo
			              alphaBuilder: <28> Instantiator<Alpha>
			                instantiate(): <29> Alpha
			                  bravoBuilder: <30> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			      marker: String ""
			probe Alpha step 4 to Bravo
			<1> Bravo
			  alphaBuilder: <2> Instantiator<Alpha>
			    instantiate(): <3> Alpha
			      bravoBuilder: <4> SendableInstantiator<Bravo>
			        instantiate(): <5> Bravo
			          alphaBuilder: <6> Instantiator<Alpha>
			            instantiate(): <7> Alpha
			              bravoBuilder: <8> SendableInstantiator<Bravo>
			                instantiate(): <9> Bravo
			                  alphaBuilder: <10> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> Bravo
			                  alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			            instantiate() again: <13> Alpha
			              bravoBuilder: <14> SendableInstantiator<Bravo>
			                instantiate(): <15> Bravo
			                  alphaBuilder: <16> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			        instantiate() again: <17> Bravo
			          alphaBuilder: <18> Instantiator<Alpha>
			            instantiate(): <19> Alpha
			              bravoBuilder: <20> SendableInstantiator<Bravo>
			                instantiate(): <21> Bravo
			                  alphaBuilder: <22> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			    instantiate() again: <23> Alpha
			      bravoBuilder: <24> SendableInstantiator<Bravo>
			        instantiate(): <25> Bravo
			          alphaBuilder: <26> Instantiator<Alpha>
			            instantiate(): <27> Alpha
			              bravoBuilder: <28> SendableInstantiator<Bravo>
			                instantiate(): <29> Bravo
			                  alphaBuilder: <30> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			  marker: String ""
			probe Bravo step 0 to Alpha
			<1> Alpha
			  bravoBuilder: <2> SendableInstantiator<Bravo>
			    instantiate(): <3> Bravo
			      alphaBuilder: <4> Instantiator<Alpha>
			        instantiate(): <5> Alpha
			          bravoBuilder: <6> SendableInstantiator<Bravo>
			            instantiate(): <7> Bravo
			              alphaBuilder: <8> Instantiator<Alpha>
			                instantiate(): <9> Alpha
			                  bravoBuilder: <10> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			                instantiate() again: <11> Alpha
			                  bravoBuilder: <12> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			            instantiate() again: <13> Bravo
			              alphaBuilder: <14> Instantiator<Alpha>
			                instantiate(): <15> Alpha
			                  bravoBuilder: <16> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			        instantiate() again: <17> Alpha
			          bravoBuilder: <18> SendableInstantiator<Bravo>
			            instantiate(): <19> Bravo
			              alphaBuilder: <20> Instantiator<Alpha>
			                instantiate(): <21> Alpha
			                  bravoBuilder: <22> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			      marker: String ""
			    instantiate() again: <23> Bravo
			      alphaBuilder: <24> Instantiator<Alpha>
			        instantiate(): <25> Alpha
			          bravoBuilder: <26> SendableInstantiator<Bravo>
			            instantiate(): <27> Bravo
			              alphaBuilder: <28> Instantiator<Alpha>
			                instantiate(): <29> Alpha
			                  bravoBuilder: <30> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			      marker: String ""
			probe Bravo step 1 to Bravo
			<1> Bravo
			  alphaBuilder: <2> Instantiator<Alpha>
			    instantiate(): <3> Alpha
			      bravoBuilder: <4> SendableInstantiator<Bravo>
			        instantiate(): <5> Bravo
			          alphaBuilder: <6> Instantiator<Alpha>
			            instantiate(): <7> Alpha
			              bravoBuilder: <8> SendableInstantiator<Bravo>
			                instantiate(): <9> Bravo
			                  alphaBuilder: <10> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> Bravo
			                  alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			            instantiate() again: <13> Alpha
			              bravoBuilder: <14> SendableInstantiator<Bravo>
			                instantiate(): <15> Bravo
			                  alphaBuilder: <16> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			        instantiate() again: <17> Bravo
			          alphaBuilder: <18> Instantiator<Alpha>
			            instantiate(): <19> Alpha
			              bravoBuilder: <20> SendableInstantiator<Bravo>
			                instantiate(): <21> Bravo
			                  alphaBuilder: <22> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			    instantiate() again: <23> Alpha
			      bravoBuilder: <24> SendableInstantiator<Bravo>
			        instantiate(): <25> Bravo
			          alphaBuilder: <26> Instantiator<Alpha>
			            instantiate(): <27> Alpha
			              bravoBuilder: <28> SendableInstantiator<Bravo>
			                instantiate(): <29> Bravo
			                  alphaBuilder: <30> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			  marker: String ""
			probe Bravo step 2 to Alpha
			<1> Alpha
			  bravoBuilder: <2> SendableInstantiator<Bravo>
			    instantiate(): <3> Bravo
			      alphaBuilder: <4> Instantiator<Alpha>
			        instantiate(): <5> Alpha
			          bravoBuilder: <6> SendableInstantiator<Bravo>
			            instantiate(): <7> Bravo
			              alphaBuilder: <8> Instantiator<Alpha>
			                instantiate(): <9> Alpha
			                  bravoBuilder: <10> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			                instantiate() again: <11> Alpha
			                  bravoBuilder: <12> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			            instantiate() again: <13> Bravo
			              alphaBuilder: <14> Instantiator<Alpha>
			                instantiate(): <15> Alpha
			                  bravoBuilder: <16> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			        instantiate() again: <17> Alpha
			          bravoBuilder: <18> SendableInstantiator<Bravo>
			            instantiate(): <19> Bravo
			              alphaBuilder: <20> Instantiator<Alpha>
			                instantiate(): <21> Alpha
			                  bravoBuilder: <22> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			      marker: String ""
			    instantiate() again: <23> Bravo
			      alphaBuilder: <24> Instantiator<Alpha>
			        instantiate(): <25> Alpha
			          bravoBuilder: <26> SendableInstantiator<Bravo>
			            instantiate(): <27> Bravo
			              alphaBuilder: <28> Instantiator<Alpha>
			                instantiate(): <29> Alpha
			                  bravoBuilder: <30> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			      marker: String ""
			probe Bravo step 3 to Bravo
			<1> Bravo
			  alphaBuilder: <2> Instantiator<Alpha>
			    instantiate(): <3> Alpha
			      bravoBuilder: <4> SendableInstantiator<Bravo>
			        instantiate(): <5> Bravo
			          alphaBuilder: <6> Instantiator<Alpha>
			            instantiate(): <7> Alpha
			              bravoBuilder: <8> SendableInstantiator<Bravo>
			                instantiate(): <9> Bravo
			                  alphaBuilder: <10> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			                instantiate() again: <11> Bravo
			                  alphaBuilder: <12> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			            instantiate() again: <13> Alpha
			              bravoBuilder: <14> SendableInstantiator<Bravo>
			                instantiate(): <15> Bravo
			                  alphaBuilder: <16> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			        instantiate() again: <17> Bravo
			          alphaBuilder: <18> Instantiator<Alpha>
			            instantiate(): <19> Alpha
			              bravoBuilder: <20> SendableInstantiator<Bravo>
			                instantiate(): <21> Bravo
			                  alphaBuilder: <22> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			    instantiate() again: <23> Alpha
			      bravoBuilder: <24> SendableInstantiator<Bravo>
			        instantiate(): <25> Bravo
			          alphaBuilder: <26> Instantiator<Alpha>
			            instantiate(): <27> Alpha
			              bravoBuilder: <28> SendableInstantiator<Bravo>
			                instantiate(): <29> Bravo
			                  alphaBuilder: <30> Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                  marker: String ""
			          marker: String ""
			  marker: String ""
			probe Bravo step 4 to Alpha
			<1> Alpha
			  bravoBuilder: <2> SendableInstantiator<Bravo>
			    instantiate(): <3> Bravo
			      alphaBuilder: <4> Instantiator<Alpha>
			        instantiate(): <5> Alpha
			          bravoBuilder: <6> SendableInstantiator<Bravo>
			            instantiate(): <7> Bravo
			              alphaBuilder: <8> Instantiator<Alpha>
			                instantiate(): <9> Alpha
			                  bravoBuilder: <10> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			                instantiate() again: <11> Alpha
			                  bravoBuilder: <12> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			            instantiate() again: <13> Bravo
			              alphaBuilder: <14> Instantiator<Alpha>
			                instantiate(): <15> Alpha
			                  bravoBuilder: <16> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			        instantiate() again: <17> Alpha
			          bravoBuilder: <18> SendableInstantiator<Bravo>
			            instantiate(): <19> Bravo
			              alphaBuilder: <20> Instantiator<Alpha>
			                instantiate(): <21> Alpha
			                  bravoBuilder: <22> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			      marker: String ""
			    instantiate() again: <23> Bravo
			      alphaBuilder: <24> Instantiator<Alpha>
			        instantiate(): <25> Alpha
			          bravoBuilder: <26> SendableInstantiator<Bravo>
			            instantiate(): <27> Bravo
			              alphaBuilder: <28> Instantiator<Alpha>
			                instantiate(): <29> Alpha
			                  bravoBuilder: <30> SendableInstantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
			              marker: String ""
			      marker: String ""

			""",
			filesToDelete: &filesToDelete,
		)
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		#expect(output.mockFiles["Alpha+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Alpha {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            bravoBuilder: Bravo.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                bravoBuilder: bravoBuilder
		            )
		        }

		        var bravoBuilder: Bravo.SafeDIMockConfiguration { __safeDI_storage.bravoBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                bravoBuilder: Bravo.SafeDIMockConfiguration
		            ) {
		                self.bravoBuilder = bravoBuilder
		            }

		            let bravoBuilder: Bravo.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Alpha {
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
		        let __safeDI_bravoBuilder__overrides = safeDIOverrides.bravoBuilder
		        @Sendable nonisolated func __safeDI_bravoBuilder(__safeDI_entered: __safeDI_Entered<Bravo.SafeDIMockConfiguration>) -> Bravo {
		            let alphaBuilder = Instantiator<Alpha> { __safeDI_alphaBuilder(__safeDI_entered: __safeDI_entered.entering(1, Alpha.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(alphaBuilder) } else { Bravo(alphaBuilder: alphaBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_alphaBuilder(__safeDI_entered: __safeDI_Entered<Alpha.SafeDIMockConfiguration>) -> Alpha {
		            let bravoBuilder = SendableInstantiator<Bravo> { __safeDI_bravoBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.bravoBuilder)) }
		            return Alpha(bravoBuilder: bravoBuilder)
		        }
		        let bravoBuilder = SendableInstantiator<Bravo> { __safeDI_bravoBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_bravoBuilder__overrides)) }
		        return Alpha(bravoBuilder: bravoBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Alpha {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            bravoBuilder: Bravo.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<Bravo>) -> Alpha)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                bravoBuilder: bravoBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var bravoBuilder: Bravo.SafeDIMockConfiguration { __safeDI_storage.bravoBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<Bravo>) -> Alpha)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                bravoBuilder: Bravo.SafeDIMockConfiguration,
		                safeDIBuilder: (@Sendable (SendableInstantiator<Bravo>) -> Alpha)?
		            ) {
		                self.bravoBuilder = bravoBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let bravoBuilder: Bravo.SafeDIMockConfiguration
		            let safeDIBuilder: (@Sendable (SendableInstantiator<Bravo>) -> Alpha)?
		        }
		    }
		}
		#endif
		""")
		#expect(output.mockFiles["Bravo+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Bravo {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            alphaBuilder: Alpha.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                alphaBuilder: alphaBuilder
		            )
		        }

		        var alphaBuilder: Alpha.SafeDIMockConfiguration { __safeDI_storage.alphaBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                alphaBuilder: Alpha.SafeDIMockConfiguration
		            ) {
		                self.alphaBuilder = alphaBuilder
		            }

		            let alphaBuilder: Alpha.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Bravo {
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
		        @Sendable nonisolated func __safeDI_alphaBuilder(__safeDI_entered: __safeDI_Entered<Alpha.SafeDIMockConfiguration>) -> Alpha {
		            let bravoBuilder = SendableInstantiator<Bravo> { __safeDI_bravoBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.bravoBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bravoBuilder) } else { Alpha(bravoBuilder: bravoBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_bravoBuilder(__safeDI_entered: __safeDI_Entered<Bravo.SafeDIMockConfiguration>) -> Bravo {
		            let alphaBuilder = Instantiator<Alpha> {
		                __safeDI_alphaBuilder(__safeDI_entered: __safeDI_entered.entering(0, Alpha.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(alphaBuilder) } else { Bravo(alphaBuilder: alphaBuilder) }
		        }
		        let alphaBuilder = Instantiator<Alpha> {
		            __safeDI_alphaBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.alphaBuilder))
		        }
		        return Bravo(alphaBuilder: alphaBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Bravo {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            _ safeDIBuilder: (@Sendable (Instantiator<Alpha>) -> Bravo)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Instantiator<Alpha>) -> Bravo)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                safeDIBuilder: (@Sendable (Instantiator<Alpha>) -> Bravo)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: (@Sendable (Instantiator<Alpha>) -> Bravo)?
		        }
		    }
		}
		#endif
		""")
		#expect(output.mockFiles.count == 2)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The label of the builder of the type named `name`.
	private static func label(_ name: String) -> String {
		name.prefix(1).lowercased() + name.dropFirst() + "Builder"
	}

	/// A mocked type that builds each of `built` through a builder. A type built through an `Instantiator` carries a
	/// marker an override's closure sets; one built through a `Sendable` wrapper holds only constants.
	private static func type(
		_ name: String,
		building built: [String],
		wrapper: String = "Instantiator",
		attribute: String? = nil,
		mockAttributes: String? = nil,
		kind: String = "final class",
	) -> String {
		let isSendable = wrapper != "Instantiator"
		let isMarked = !isSendable && kind == "final class" && attribute == nil && mockAttributes == nil
		let parameters = built.map { "\(label($0)): \(wrapper)<\($0)>" }.joined(separator: ", ")
		let assignments = built.map { "        self.\(label($0)) = \(label($0))" }.joined(separator: "\n")
		let properties = built.map { "    @Instantiated let \(label($0)): \(wrapper)<\($0)>" }.joined(separator: "\n")
		return """
		\(attribute.map { $0 + "\n" } ?? "")@Instantiable(\(mockAttributes.map { "mockAttributes: \"\($0)\", " } ?? "")generateMock: true)
		public \(kind) \(name): Instantiable\(isMarked ? ", Marked" : isSendable ? ", Sendable" : "") {
		    public init(\(parameters)) {
		\(assignments)
		    }

		\(properties)
		\(isMarked ? "    public var marker = \"\"" : "")
		}
		"""
	}

	/// A cycle of builders through the types named `names`, each of which builds the next and the last the first, every
	/// one of them mocked.
	private static func ring(_ names: [String], wrapper: String = "Instantiator") -> [String: String] {
		var files = ["Marked.swift": markedFile]
		for (index, name) in names.enumerated() {
			files["\(name).swift"] = type(name, building: [names[(index + 1) % names.count]], wrapper: wrapper)
		}
		return files
	}

	/// The types `steps` builders around the cycle of `names` build in turn, the first of them the one at `start`.
	private static func path(aroundRing names: [String], from start: Int, steps: Int) -> [String] {
		(0..<steps).map { names[(start + $0) % names.count] }
	}

	/// For each prefix of `path`, the types the builders from the mock of `root` build in turn, the value at its end: from
	/// the mock as it is, and, where `graph` says what each type builds, from the mock whose override of the first builder
	/// marks what it builds.
	private static func probes(
		from root: String,
		path: [String],
		graph: [String: [String]]? = nil,
		arguments mockArguments: String = "",
		wrapping wrap: (String) -> String = { $0 },
	) -> [DifferentialValueProbe] {
		var probes = [DifferentialValueProbe]()
		var expression = ""
		for (step, name) in path.enumerated() {
			expression += ".\(label(name)).instantiate()"
			probes.append(DifferentialValueProbe(name: "\(root) step \(step) to \(name)", expression: wrap("\(root).mock(\(mockArguments))\(expression)")))
			if let built = graph?[path[0]] {
				let arguments = built.enumerated().map { "\(label($1)): $\($0)" }.joined(separator: ", ")
				probes.append(DifferentialValueProbe(
					name: "\(root) overriding \(path[0]) step \(step) to \(name)",
					expression: "\(root).mock(\(mockArguments.isEmpty ? "" : mockArguments + ", ")safeDIOverrides: .init(\(label(path[0])): .init({ marked(\(path[0])(\(arguments)), \"\(root).\(path[0])\") })))\(expression)",
				))
			}
		}
		return probes
	}

	/// The probes from the mock of each type on the cycle of `names`, `laps` builders around it.
	private static func probes(aroundRing names: [String], laps: Int) -> [DifferentialValueProbe] {
		names.indices.flatMap { index in
			probes(from: names[index], path: path(aroundRing: names, from: index + 1, steps: laps), graph: graph(ofRing: names))
		}
	}

	/// What each type on the cycle of `names` builds: the next.
	private static func graph(ofRing names: [String]) -> [String: [String]] {
		var graph = [String: [String]]()
		for (index, name) in names.enumerated() {
			graph[name] = [names[(index + 1) % names.count]]
		}
		return graph
	}

	/// For each call of `type`'s public mock in the mocks `output` generates, in order, whether it hands the mock no
	/// overrides.
	private static func publicMockCallsHandingNoOverrides(of type: String, in output: MultiModuleTestOutput) -> [Bool] {
		output.moduleNames.flatMap { moduleName in
			(output.modules[moduleName]?.generatedFiles ?? [:]).sorted { $0.key < $1.key }.flatMap { _, text in
				text.split(separator: "\n").filter { $0.contains("\(type).__safeDI_mock(") }.map { $0.hasSuffix("\(type).__safeDI_mock()") }
			}
		}
	}

	/// Runs `body` with mock roots laid out from their worlds' node records, and returns what it returns with the report of
	/// each root, sorted by root.
	private static func layingOutMockRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports.sorted { $0.root < $1.root })
	}

	/// The lines of every generated file together.
	private static func lineCount(of generatedFiles: [String: String]) -> Int {
		generatedFiles.values.reduce(0) { $0 + $1.utf8.count(where: { $0 == UInt8(ascii: "\n") }) }
	}

	/// A box that carries a probe's value out of the main actor, which the probes' program runs on.
	private static let uncheckedFile = """
	public struct Unchecked: @unchecked Sendable {
	    public init(_ value: Any) {
	        self.value = value
	    }

	    public let value: Any
	}
	"""

	private static let markedFile = """
	public protocol Marked: AnyObject {
	    var marker: String { get set }
	}

	func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
	    value.marker = marker
	    return value
	}
	"""
}
