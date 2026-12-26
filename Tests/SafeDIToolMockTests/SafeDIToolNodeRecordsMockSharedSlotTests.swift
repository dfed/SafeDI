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
/// the values it builds, lap by lap around the cycle and with an override, to those the mock's walk builds,
/// whichever of the mocks a place's function is written for.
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsReleasedValuesFromEveryRoot_whenBothTypesOfCycleAreMocked() async throws {
		let names = ["Alpha", "Bravo"]
		try await RecordedMockValues.expect(
			.digest("b1bc4f4daefd080e"),
			ofMocksIn: Self.ring(names),
			probes: Self.probes(aroundRing: names, laps: 5),
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenEveryTypeOfCycleOfThreeIsMocked() async throws {
		let names = ["Alpha", "Bravo", "Charlie"]
		try await RecordedMockValues.expect(
			.digest("57ab2fe41eda8351"),
			ofMocksIn: Self.ring(names),
			probes: Self.probes(aroundRing: names, laps: 7),
			filesToDelete: &filesToDelete,
		)
	}

	/// Which edge of a cycle the configurations leave out follows the types' names, so each order of three names around
	/// the cycle leaves out another edge, and every mock must hold in each.
	@Test(arguments: [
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
		try await RecordedMockValues.expect(
			.digest(of: names.joined(separator: " "), in: [
				"Alpha Bravo Charlie": "a9850957f14f19a9",
				"Alpha Charlie Bravo": "4e049a0d2ed24dc5",
				"Bravo Alpha Charlie": "b6560770b6591cd1",
				"Bravo Charlie Alpha": "2dba0a099ba7a1ed",
				"Charlie Alpha Bravo": "1c671659aa412fa9",
				"Charlie Bravo Alpha": "de619628923d6ce1",
			]),
			ofMocksIn: fixtureFiles,
			probes: Self.probes(aroundRing: names, laps: 4)
				+ Self.probes(from: "Entry", path: [names[1]] + Self.path(aroundRing: names, from: 2, steps: 4), graph: Self.graph(ofRing: names)),
			filesToDelete: &filesToDelete,
		)
	}

	@Test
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
		try await RecordedMockValues.expect(
			.digest("8cafc9c2d4d8974a"),
			ofMocksIn: fixtureFiles,
			probes: paths.flatMap { Self.probes(from: "Hub", path: $0, graph: graph) }
				+ Self.probes(from: "Left", path: ["Hub", "Right", "Hub", "Left", "Hub"], graph: graph)
				+ Self.probes(from: "Right", path: ["Hub", "Left", "Hub", "Right", "Hub"], graph: graph),
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootWhoseCycleMemberIsBuiltTwoWays_whenTwoMockedCyclesShareAType() async throws {
		// In `Hub`'s mock, `Left` and `Right` each build `Hub` again beneath the root's `Hub`, which no step returns to: two
		// variants of `Hub`'s world build one concrete type. A mock's place serves every place of its variant, the nearest
		// place of a type read from the entered slots, so the records lay the root out, writing the cycle's functions in the
		// mock root's body where the walk nests them (approved difference 63), and build the walk's values.
		let fixtureFiles = [
			"Marked.swift": Self.markedFile,
			"Hub.swift": Self.type("Hub", building: ["Left", "Right"]),
			"Left.swift": Self.type("Left", building: ["Hub"]),
			"Right.swift": Self.type("Right", building: ["Hub"]),
		]
		_ = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		let graph = ["Hub": ["Left", "Right"], "Left": ["Hub"], "Right": ["Hub"]]
		try await RecordedMockValues.expect(
			.digest("5c2677398f30707b"),
			ofMocksIn: fixtureFiles,
			probes: Self.probes(from: "Hub", path: ["Left", "Hub", "Right", "Hub", "Left", "Hub"], graph: graph)
				+ Self.probes(from: "Hub", path: ["Right", "Hub", "Left", "Hub", "Right", "Hub"], graph: graph),
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenRootOffCycleEntersItAtTwoMockedTypes() async throws {
		let names = ["Alpha", "Bravo", "Charlie"]
		var fixtureFiles = Self.ring(names)
		fixtureFiles["Entry.swift"] = Self.type("Entry", building: ["Alpha", "Charlie"])
		try await RecordedMockValues.expect(
			.digest("e6c2edcd55fb26e0"),
			ofMocksIn: fixtureFiles,
			probes: Self.probes(aroundRing: names, laps: 4)
				+ Self.probes(from: "Entry", path: ["Alpha"] + Self.path(aroundRing: names, from: 1, steps: 5), graph: Self.graph(ofRing: names))
				+ Self.probes(from: "Entry", path: ["Charlie"] + Self.path(aroundRing: names, from: 0, steps: 5), graph: Self.graph(ofRing: names)),
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenEveryTypeOfSendableCycleIsMocked() async throws {
		let names = ["Alpha", "Bravo", "Charlie"]
		try await RecordedMockValues.expect(
			.digest("ee125a63cd0cd0cd"),
			ofMocksIn: Self.ring(names, wrapper: "SendableInstantiator"),
			probes: names.indices.flatMap { index in
				Self.probes(from: names[index], path: Self.path(aroundRing: names, from: index + 1, steps: 7))
			},
			filesToDelete: &filesToDelete,
		)
	}

	@Test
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
		try await RecordedMockValues.expect(
			.digest("f2edfc8b01bf028a"),
			ofMocksIn: fixtureFiles,
			probes: Self.probes(from: "Top", path: ["Alpha", "Bravo", "Alpha", "Bravo", "Alpha"], graph: graph)
				+ Self.probes(from: "Alpha", path: ["Bravo", "Alpha", "Bravo", "Alpha", "Bravo"])
				+ Self.probes(from: "Bravo", path: ["Alpha", "Bravo", "Alpha", "Bravo", "Alpha"], graph: graph),
			filesToDelete: &filesToDelete,
		)
	}

	@Test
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
		try await RecordedMockValues.expect(
			.digest("f001882690d59363"),
			ofMocksIn: fixtureFiles,
			probes: Self.probes(from: "Alpha", path: Self.path(aroundRing: names, from: 1, steps: 7), arguments: "name: \"given\"")
				+ Self.probes(from: "Bravo", path: Self.path(aroundRing: names, from: 2, steps: 7), graph: graph, arguments: "name: \"given\"")
				+ Self.probes(from: "Charlie", path: Self.path(aroundRing: names, from: 0, steps: 7), graph: graph, arguments: "name: \"given\""),
			filesToDelete: &filesToDelete,
		)
	}

	@Test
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
		try await RecordedMockValues.expect(
			.digest("37a495641dd7fbd6"),
			ofMocksIn: fixtureFiles,
			probes: Self.probes(from: "Entry", path: ["Alpha", "Bravo", "Alpha", "Bravo", "Alpha"], wrapping: onMainActor)
				+ Self.probes(from: "Alpha", path: ["Bravo", "Alpha", "Bravo", "Alpha", "Bravo"], wrapping: onMainActor)
				+ Self.probes(from: "Bravo", path: ["Alpha", "Bravo", "Alpha", "Bravo", "Alpha"], wrapping: onMainActor),
			filesToDelete: &filesToDelete,
		)
	}

	@Test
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

	@Test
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

		try await RecordedMockValues.expect(
			.text("""
			probe Alpha.mock()
			<1> Alpha
			  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			  bravo: <2> Bravo
			    alphaBuilder: Instantiator<Alpha>
			      instantiate(): <3> Alpha
			        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			        bravo: <4> Bravo
			          alphaBuilder: Instantiator<Alpha>
			            instantiate(): <5> Alpha
			              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			              bravo: <6> Bravo
			                alphaBuilder: Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                marker: String ""
			            instantiate() again: <7> Alpha
			              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			              bravo: <8> Bravo
			                alphaBuilder: Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                marker: String ""
			          marker: String ""
			      instantiate() again: <9> Alpha
			        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			        bravo: <10> Bravo
			          alphaBuilder: Instantiator<Alpha>
			            instantiate(): <11> Alpha
			              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			              bravo: <12> Bravo
			                alphaBuilder: Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                marker: String ""
			          marker: String ""
			    marker: String ""
			probe Bravo.mock()
			<1> Bravo
			  alphaBuilder: Instantiator<Alpha>
			    instantiate(): <2> Alpha
			      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			      bravo: <3> Bravo
			        alphaBuilder: Instantiator<Alpha>
			          instantiate(): <4> Alpha
			            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			            bravo: <5> Bravo
			              alphaBuilder: Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			              marker: String ""
			          instantiate() again: <6> Alpha
			            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			            bravo: <7> Bravo
			              alphaBuilder: Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			              marker: String ""
			        marker: String ""
			    instantiate() again: <8> Alpha
			      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			      bravo: <9> Bravo
			        alphaBuilder: Instantiator<Alpha>
			          instantiate(): <10> Alpha
			            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			            bravo: <11> Bravo
			              alphaBuilder: Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			              marker: String ""
			        marker: String ""
			  marker: String ""
			probe Bravo.mock().alphaBuilder.instantiate()
			<1> Alpha
			  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			  bravo: <2> Bravo
			    alphaBuilder: Instantiator<Alpha>
			      instantiate(): <3> Alpha
			        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			        bravo: <4> Bravo
			          alphaBuilder: Instantiator<Alpha>
			            instantiate(): <5> Alpha
			              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			              bravo: <6> Bravo
			                alphaBuilder: Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                marker: String ""
			            instantiate() again: <7> Alpha
			              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			              bravo: <8> Bravo
			                alphaBuilder: Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                marker: String ""
			          marker: String ""
			      instantiate() again: <9> Alpha
			        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			        bravo: <10> Bravo
			          alphaBuilder: Instantiator<Alpha>
			            instantiate(): <11> Alpha
			              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			              bravo: <12> Bravo
			                alphaBuilder: Instantiator<Alpha> (not called: Bravo.alphaBuilder is being called twice on this path)
			                marker: String ""
			          marker: String ""
			    marker: String ""

			"""),
			ofMocksIn: fixtureFiles,
			probes: [
				DifferentialValueProbe("Alpha.mock()"),
				DifferentialValueProbe("Bravo.mock()"),
				DifferentialValueProbe("Bravo.mock().alphaBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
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

	@Test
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
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_bravoBuilder(__safeDI_entered: __safeDI_Entered<Bravo.SafeDIMockConfiguration>) -> Bravo {
		            let alphaBuilder = Instantiator<Alpha> {
		                __safeDI_alphaBuilder(__safeDI_entered: __safeDI_entered.entering(1, Alpha.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(alphaBuilder) } else { Bravo(alphaBuilder: alphaBuilder) }
		        }
		        func __safeDI_alphaBuilder(__safeDI_entered: __safeDI_Entered<Alpha.SafeDIMockConfiguration>) -> Alpha {
		            let bravoBuilder = Instantiator<Bravo> {
		                __safeDI_bravoBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.bravoBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bravoBuilder) } else { Alpha(bravoBuilder: bravoBuilder) }
		        }
		        let bravoBuilder = Instantiator<Bravo> {
		            __safeDI_bravoBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.bravoBuilder))
		        }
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
		#expect(output.mockConfigurationFile == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		nonisolated final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    var configuration: Configuration {
		        if let kept { return kept }
		        let made = make()
		        kept = made
		        return made
		    }
		    private var kept: Configuration?
		    let make: () -> Configuration
		}
		nonisolated final class __safeDI_Place {
		    let slot: Int
		    let configured: AnyObject
		    let above: __safeDI_Place?
		    init(slot: Int, configured: AnyObject, above: __safeDI_Place?) {
		        self.slot = slot
		        self.configured = configured
		        self.above = above
		    }
		}
		nonisolated struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration) {
		        self.init(made: __safeDI_Made<Configuration>(configuration), top: nil)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func place(of slot: Int) -> __safeDI_Place? {
		        var next = top
		        while let place = next, place.slot != slot {
		            next = place.above
		        }
		        return next
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        if let place = place(of: slot), let found = place.configured as? __safeDI_Made<Handed> {
		            return __safeDI_Entered<Handed>(made: found, top: place)
		        }
		        let made = __safeDI_Made<Handed>(handed)
		        return __safeDI_Entered<Handed>(made: made, top: __safeDI_Place(slot: slot, configured: made, above: top))
		    }
		}
		#endif

		""", "Unexpected output \(output.mockConfigurationFile ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWalksValuesFromEveryRoot_whenCycleIsEnteredFromInsideSendableBuilder() async throws {
		// `Alpha` holds a `SendableInstantiator` of `Bravo`, so `Bravo`'s function is `@Sendable` and is handed the places
		// from inside it; `Bravo` holds an `Instantiator` of `Alpha`.
		let fixtureFiles = [
			"Marked.swift": Self.markedFile,
			"Alpha.swift": Self.type("Alpha", building: ["Bravo"], wrapper: "SendableInstantiator"),
			"Bravo.swift": Self.type("Bravo", building: ["Alpha"]),
		]
		try await RecordedMockValues.expect(
			.digest("727b517e95dc128f"),
			ofMocksIn: fixtureFiles,
			probes: Self.probes(from: "Alpha", path: ["Bravo", "Alpha", "Bravo", "Alpha", "Bravo"])
				+ Self.probes(from: "Bravo", path: ["Alpha", "Bravo", "Alpha", "Bravo", "Alpha"]),
			filesToDelete: &filesToDelete,
		)
		_ = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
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
