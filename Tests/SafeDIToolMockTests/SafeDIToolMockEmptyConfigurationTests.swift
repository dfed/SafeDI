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
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// What an empty configuration, `lamp: .init()`, says to a mock that asks whether a test set the configuration.
///
/// It is the same as none. Where a type has a parameter with a default value, Swift can’t tell `.init()` from a configuration
/// that sets the parameter to that value, so the mock compares the value with the default, and one that it can’t compare
/// counts as set.
///
/// The tests compile a fixture and its generated mock with a program that prints what the readers hold, in both Swift
/// language modes. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled, and the tests by value pass without judging.
struct SafeDIToolMockEmptyConfigurationTests: ~Copyable {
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

	@Test(arguments: ["5", "6"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_treatsEmptyConfigurationAsLeftOut_whenEveryFieldIsNilUnlessSet(swiftLanguageMode: String) async throws {
		try await expectPrint(
			ofLamp: """
			@Instantiable public final class Lamp: Instantiable {
			    public init(bulb: Bulb) { self.bulb = bulb }
			    @Instantiated let bulb: Bulb
			}
			""",
			swiftLanguageMode: swiftLanguageMode,
			running: """
			tell("nothing", .init())
			tell("empty", .init(lamp: .init()))
			tell("bulb", .init(lamp: .init(bulb: { Bulb() })))
			tell("builder", .init(lamp: .init({ _ in mine })))
			""",
			printed: """
			nothing: nil
			empty: nil
			bulb: the mock’s own
			builder: the test’s
			""",
		)
	}

	/// 2.4.6 and later releases write one initializer for a configuration, so `Lamp.SafeDIMockConfiguration.init`, kept
	/// without a type, has to go on naming one.
	@Test(arguments: ["5", "6"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_treatsConfigurationThatSetsNothingAsLeftOut_whenTypeHasDefaultValuedParameter(swiftLanguageMode: String) async throws {
		try await expectPrint(
			ofLamp: Self.lampWithDefaultValuedParameter,
			swiftLanguageMode: swiftLanguageMode,
			running: """
			let make = Lamp.SafeDIMockConfiguration.init
			tell("nothing", .init())
			tell("empty", .init(lamp: .init()))
			tell("empty, by reference", .init(lamp: make(nil, 5, nil)))
			tell("default written out", .init(lamp: .init(watts: 5)))
			tell("watts", .init(lamp: .init(watts: 7)))
			tell("builder", .init(lamp: .init({ _, _ in mine })))
			""",
			printed: """
			nothing: nil
			empty: nil
			empty, by reference: nil
			default written out: nil
			watts: the mock’s own
			builder: the test’s
			""",
		)
	}

	/// `Motor` stands inside the configuration of `Lamp`, which sets something only where that of `Motor` does.
	@Test(arguments: ["5", "6"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_treatsConfigurationInsideAnotherAsLeftOut_whenItOnlyWritesOutDefault(swiftLanguageMode: String) async throws {
		try await expectPrint(
			ofLamp: """
			@Instantiable public final class Motor: Instantiable {
			    public init(bulb: Bulb, name: String = "diesel") { self.bulb = bulb }
			    @Instantiated let bulb: Bulb
			}

			@Instantiable public final class Lamp: Instantiable {
			    public init(motor: Motor) { self.motor = motor }
			    @Instantiated let motor: Motor
			}
			""",
			swiftLanguageMode: swiftLanguageMode,
			running: """
			tell("nothing", .init())
			tell("empty", .init(lamp: .init(motor: .init())))
			tell("default written out", .init(lamp: .init(motor: .init(name: "diesel"))))
			tell("name", .init(lamp: .init(motor: .init(name: "steam"))))
			tell("bulb", .init(lamp: .init(motor: .init(bulb: { Bulb() }))))
			""",
			printed: """
			nothing: nil
			empty: nil
			default written out: nil
			name: the mock’s own
			bulb: the mock’s own
			""",
		)
	}

	/// The mock compares no value by the project’s own code, and evaluates no default a second time.
	@Test(arguments: ["5", "6"], ["Gauge = Gauge()", "Gauge = 5"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_treatsEmptyConfigurationAsSet_whenOnlyCodeOfProjectCanCompareDefault(swiftLanguageMode: String, parameter: String) async throws {
		try await expectPrint(
			ofLamp: """
			public struct Gauge: Equatable, ExpressibleByIntegerLiteral {
			    public init() {}
			    public init(integerLiteral _: Int) {}
			    public static func == (_: Gauge, _: Gauge) -> Bool { fatalError("No mock compares it") }
			}

			@Instantiable public final class Lamp: Instantiable {
			    public init(bulb: Bulb, watts: Int = 5, gauge: \(parameter)) { self.bulb = bulb }
			    @Instantiated let bulb: Bulb
			}
			""",
			swiftLanguageMode: swiftLanguageMode,
			running: """
			tell("nothing", .init())
			tell("empty", .init(lamp: .init()))
			""",
			printed: """
			nothing: nil
			empty: the mock’s own
			""",
		)
	}

	/// The mock of `Home` builds `Step` itself and hands its builder to the mock of `Screen`. What the test sets for `Step`
	/// beneath `Screen` comes before that builder, and an empty configuration sets nothing. Neither does one that only
	/// writes out a default, which Swift can’t tell from an empty one: a test that wants the default there builds the type.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_prefersBuilderOfCallingMockToConfigurationThatSetsNothing_whenTypeHasDefaultValuedParameter(swiftLanguageMode: String, instantiatesStepFirst: Bool) async throws {
		try await expectPrint(
			ofStepWith: "watts: Int? = 5, volts: Double? = -0.5, isOn: Bool? = true, name: String? = \"step\"",
			instantiatesStepFirst: instantiatesStepFirst,
			swiftLanguageMode: swiftLanguageMode,
			running: """
			tell("nothing", .init())
			tell("empty", .init(stepBuilder: .init()))
			tell("defaults", .init(stepBuilder: .init(watts: 5, volts: -0.5, isOn: true, name: "step")))
			tell("nil", .init(stepBuilder: .init(watts: nil)))
			tell("watts", .init(stepBuilder: .init(watts: 7)))
			tell("volts", .init(stepBuilder: .init(volts: 0.5)))
			tell("isOn", .init(stepBuilder: .init(isOn: false)))
			tell("name", .init(stepBuilder: .init(name: "stair")))
			tell("bulb", .init(stepBuilder: .init(bulb: { Bulb() })))
			tell("builder", .init(stepBuilder: .init({ bulb, screenBuilder, _, _, _, _ in Step(bulb: bulb, screenBuilder: screenBuilder, watts: 5) })))
			""",
			printed: """
			nothing: 100
			empty: 100
			defaults: 100
			nil: nil
			watts: 7
			volts: 5
			isOn: 5
			name: 5
			bulb: 5
			builder: 5
			""",
		)
	}

	/// Swift declares each of these types and its `==`, so comparing one with its default runs no code of the project’s.
	@Test(arguments: ["5", "6"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_prefersBuilderOfCallingMockToDefaultWrittenOut_whenParameterIsOfAnyNumberTypeOfSwift(swiftLanguageMode: String) async throws {
		try await expectPrint(
			ofStepWith: "watts: Int? = 5, tiny: Int8? = 5, short: Int16? = 5, medium: Int32? = 5, long: Int64? = 5, count: UInt? = 5, byte: UInt8? = 5, port: Swift.UInt16? = 5, color: UInt32? = 5, size: UInt64? = 5, ratio: Float? = 5, weight: Double? = 5, part: Float? = 0.5",
			instantiatesStepFirst: false,
			swiftLanguageMode: swiftLanguageMode,
			running: """
			tell("nothing", .init())
			tell("empty", .init(stepBuilder: .init()))
			tell("defaults", .init(stepBuilder: .init(tiny: 5, short: 5, medium: 5, long: 5, count: 5, byte: 5, port: 5, color: 5, size: 5, ratio: 5, weight: 5, part: 0.5)))
			tell("tiny", .init(stepBuilder: .init(tiny: 6)))
			tell("short", .init(stepBuilder: .init(short: 6)))
			tell("medium", .init(stepBuilder: .init(medium: 6)))
			tell("long", .init(stepBuilder: .init(long: 6)))
			tell("count", .init(stepBuilder: .init(count: 6)))
			tell("byte", .init(stepBuilder: .init(byte: 6)))
			tell("port", .init(stepBuilder: .init(port: 6)))
			tell("color", .init(stepBuilder: .init(color: 6)))
			tell("size", .init(stepBuilder: .init(size: 6)))
			tell("ratio", .init(stepBuilder: .init(ratio: 6)))
			tell("weight", .init(stepBuilder: .init(weight: 6)))
			tell("part", .init(stepBuilder: .init(part: 0.25)))
			""",
			printed: """
			nothing: 100
			empty: 100
			defaults: 100
			tiny: 5
			short: 5
			medium: 5
			long: 5
			count: 5
			byte: 5
			port: 5
			color: 5
			size: 5
			ratio: 5
			weight: 5
			part: 5
			""",
		)
	}

	/// The mock runs no code of the project’s to find out whether a test set a value, neither a default once more nor an
	/// `==`. So where a type has a default that only such code can compare, a configuration that a test writes counts as set.
	@Test(arguments: ["5", "6"], ["Label? = \"calm\"", "Counted? = Counted()", "(() -> Void)? = {}", "Namespace.Int64? = 5", "Namespace.String? = \"calm\"", "String? = \"calm\\(1)\""])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_prefersEmptyConfigurationToBuilderOfCallingMock_whenOnlyCodeOfProjectCanCompareDefault(swiftLanguageMode: String, parameter: String) async throws {
		try await expectPrint(
			ofStepWith: "watts: Int? = 5, other: \(parameter)",
			instantiatesStepFirst: false,
			swiftLanguageMode: swiftLanguageMode,
			running: """
			tell("nothing", .init())
			tell("empty", .init(stepBuilder: .init()))
			print("defaults made: \\(Counted.made)")
			""",
			printed: """
			nothing: 100
			empty: 5
			defaults made: \(parameter.hasPrefix("Counted") ? 4 : 0)
			""",
		)
	}

	/// The same where the value’s default is `nil`, beside what a configuration holds without closures: the configuration of an
	/// `Anchor`, or the overrides of one whose own module’s mock builds it. Only a value that isn’t `nil` counts as set.
	@Test(arguments: ["5", "6"], [(anchorIsPublic: true, isReversed: false), (true, true), (false, false), (false, true)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesValueOnceForEachInstance_whenThreadSafeLoopAsksWhetherItIsNotNil(swiftLanguageMode: String, order: (anchorIsPublic: Bool, isReversed: Bool)) async throws {
		let boatProperties = ["@Instantiated public let anchor: Anchor", "@Received let crewBuilder: SendableInstantiator<Crew>"]
		let modules = [
			ModuleFixture(name: "Tools", packageName: "Shop", swiftFileContentByFilePath: ["Tools.swift": """
			import SafeDI

			@Instantiable public struct Rope: Instantiable, Sendable {
			    public init() { isSpare = false }
			    public init(isSpare: Bool) { self.isSpare = isSpare }
			    public let isSpare: Bool
			}

			@Instantiable(generateMock: .public) public struct Anchor: Instantiable, Sendable {
			    \(order.anchorIsPublic ? "public " : "")init(rope: Rope) {
			        self.rope = rope
			    }

			    @Instantiated public let rope: Rope
			}
			"""], compilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode)),
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContentByFilePath: ["Kit.swift": """
			import SafeDI
			import Tools

			@Instantiable public final class Boat: Instantiable, Sendable {
			    public init(anchor: Anchor, crewBuilder: SendableInstantiator<Crew>, note: String? = nil) {
			        self.anchor = anchor
			        self.crewBuilder = crewBuilder
			        self.note = note
			    }

			    \((order.isReversed ? boatProperties.reversed() : boatProperties).joined(separator: "\n    "))
			    public let note: String?
			}

			/// Its initializer isn’t public, so another module’s mock calls its mock.
			@Instantiable(generateMock: .public) public final class Crew: Instantiable, Sendable {
			    init(boatBuilder: SendableInstantiator<Boat>) {
			        self.boatBuilder = boatBuilder
			    }

			    @Received public let boatBuilder: SendableInstantiator<Boat>
			}
			"""], dependencies: ["Tools"], compilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode)),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContentByFilePath: ["Feature.swift": """
			import Kit
			import SafeDI

			@Instantiable(generateMock: true) public final class Fleet: Instantiable {
			    public init(boatBuilder: SendableInstantiator<Boat>, crewBuilder: SendableInstantiator<Crew>) {
			        self.boatBuilder = boatBuilder
			        self.crewBuilder = crewBuilder
			    }

			    @Instantiated let boatBuilder: SendableInstantiator<Boat>
			    @Instantiated let crewBuilder: SendableInstantiator<Crew>
			}
			"""], dependencies: ["Kit", "Tools"], compilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode)),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		let spareAnchor = order.anchorIsPublic ? ".init(rope: { Rope(isSpare: true) })" : "{ .init(rope: { Rope(isSpare: true) }) }"
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: #"""
			nonisolated(unsafe) var calls = 0
			@Sendable nonisolated func next(_ note: String?) -> String? {
			    calls += 1
			    return note
			}
			@MainActor func tell(_ name: String, _ overrides: @escaping @Sendable () -> Crew.SafeDIOverrides) {
			    calls = 0
			    let crew = Fleet.mock(safeDIOverrides: .init(boatBuilder: .init(note: "far"), crewBuilder: overrides)).crewBuilder.instantiate()
			    let boats = [crew.boatBuilder.instantiate(), crew.boatBuilder.instantiate()]
			    print("\(name): \(boats.map { $0.note ?? "nil" }) \(boats.map(\.anchor.rope.isSpare)), calls: \(calls)")
			}
			tell("empty", { .init(boatBuilder: .init()) })
			tell("nil", { .init(boatBuilder: .init(note: next(nil))) })
			tell("note", { .init(boatBuilder: .init(note: next("near"))) })
			tell("rope", { .init(boatBuilder: .init(anchor: \#(spareAnchor))) })
			"""#,
			filesToDelete: &filesToDelete,
		)
		guard let printed else { return }
		#expect(printed == """
		empty: ["far", "far"] [false, false], calls: 0
		nil: ["far", "far"] [false, false], calls: 2
		note: ["near", "near"] [false, false], calls: 2
		rope: ["nil", "nil"] [true, true], calls: 0

		""")
	}

	/// A configuration that a `@Sendable` function reads holds each value as a closure, which runs once for each instance
	/// that the test’s builder makes, also where the mock first asks whether the value is the default.
	@Test(arguments: ["5", "6"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_evaluatesValueOnceForEachInstance_whenThreadSafeLoopAsksWhetherItIsSet(swiftLanguageMode: String) async throws {
		let modules = [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContentByFilePath: ["Kit.swift": """
			import SafeDI

			@Instantiable public final class Boat: Instantiable {
			    public init(crewBuilder: SendableInstantiator<Crew>, flag: String = "white", note: String? = "calm") {
			        self.crewBuilder = crewBuilder
			        self.flag = flag
			        self.note = note
			    }

			    @Received let crewBuilder: SendableInstantiator<Crew>
			    public let flag: String
			    public let note: String?
			}

			/// Its initializer isn’t public, so another module’s mock calls its mock.
			@Instantiable(generateMock: .public) public final class Crew: Instantiable {
			    init(boatBuilder: SendableInstantiator<Boat>) {
			        self.boatBuilder = boatBuilder
			    }

			    @Received public let boatBuilder: SendableInstantiator<Boat>
			}
			"""], compilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode)),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContentByFilePath: ["Feature.swift": """
			import Kit
			import SafeDI

			@Instantiable(generateMock: true) public final class Fleet: Instantiable {
			    public init(boatBuilder: SendableInstantiator<Boat>, crewBuilder: SendableInstantiator<Crew>) {
			        self.boatBuilder = boatBuilder
			        self.crewBuilder = crewBuilder
			    }

			    @Instantiated let boatBuilder: SendableInstantiator<Boat>
			    @Instantiated let crewBuilder: SendableInstantiator<Crew>
			}
			"""], dependencies: ["Kit"], compilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode)),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: #"""
			nonisolated(unsafe) var calls = 0
			@Sendable nonisolated func next(_ note: String?) -> String? {
			    calls += 1
			    return note
			}
			@MainActor func tell(_ name: String, _ overrides: @escaping @Sendable () -> Crew.SafeDIOverrides) {
			    calls = 0
			    let crew = Fleet.mock(safeDIOverrides: .init(boatBuilder: .init(flag: "red"), crewBuilder: overrides)).crewBuilder.instantiate()
			    let boats = [crew.boatBuilder.instantiate(), crew.boatBuilder.instantiate()]
			    print("\(name): \(boats.map(\.flag)) \(boats.map { $0.note ?? "nil" }), calls: \(calls)")
			}
			tell("empty", { .init(boatBuilder: .init()) })
			tell("default", { .init(boatBuilder: .init(note: next("calm"))) })
			tell("note", { .init(boatBuilder: .init(note: next("rough"))) })
			tell("flag", { .init(boatBuilder: .init(flag: next("blue"))) })
			tell("no flag", { .init(boatBuilder: .init(flag: next(nil))) })
			"""#,
			filesToDelete: &filesToDelete,
		)
		guard let printed else { return }
		#expect(printed == """
		empty: ["red", "red"] ["calm", "calm"], calls: 0
		default: ["red", "red"] ["calm", "calm"], calls: 2
		note: ["white", "white"] ["rough", "rough"], calls: 2
		flag: ["blue", "blue"] ["calm", "calm"], calls: 2
		no flag: ["red", "red"] ["calm", "calm"], calls: 2

		""")
	}

	@Test(arguments: ["5", "6"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_prefersBuilderThatTestPassesToEmptyConfiguration_whenTypeHasDefaultValuedParameter(swiftLanguageMode: String) async throws {
		let modules = [
			ModuleFixture(name: "Lib", packageName: "Shop", swiftFileContentByFilePath: ["Lib.swift": Self.libraryWithPublicMock], compilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode)),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: #"""
			func tell(_ name: String, _ overrides: Screen.SafeDIOverrides) {
			    let passed = Instantiator<Step> {
			        Step(bulb: Bulb(), screenBuilder: Instantiator<Screen> { fatalError("No test opens it") }, watts: 100)
			    }
			    let screen = Screen.mock(screenBuilder: nil, stepBuilder: passed, safeDIOverrides: overrides)
			    print("\(name): \(screen.stepBuilder.instantiate().watts ?? 0)")
			}
			let make = __safeDI_Lib_Step_MockConfiguration.init
			tell("nothing", .init())
			tell("empty", .init(stepBuilder: .init()))
			tell("empty, by reference", .init(stepBuilder: make(nil, 5, nil)))
			tell("watts", .init(stepBuilder: .init(watts: 7)))
			"""#,
			filesToDelete: &filesToDelete,
		)
		guard let printed else { return }
		#expect(printed == """
		nothing: 100
		empty: 100
		empty, by reference: 100
		watts: 100

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let lampWithDefaultValuedParameter = """
	@Instantiable public final class Lamp: Instantiable {
	    public init(bulb: Bulb, watts: Int = 5) {
	        self.bulb = bulb
	        self.watts = watts
	    }

	    @Instantiated let bulb: Bulb
	    let watts: Int
	}
	"""

	/// A public mock that asks the configuration of `Step` whether a test set it, since another mock may pass it a builder.
	/// The parameter with a default value is optional, so it stands in the mock’s signature.
	private static let libraryWithPublicMock = """
	import SafeDI

	@Instantiable public final class Bulb: Instantiable {
	    public init() {}
	}

	/// Its initializer is internal, so another module’s mock of `Home` calls the mock of `Screen`.
	@Instantiable public final class Gear: Instantiable {
	    init() {}
	}

	@Instantiable(generateMock: .public) public final class Screen: Instantiable {
	    public init(gear: Gear, stepBuilder: Instantiator<Step>, screenBuilder: Instantiator<Screen>) {
	        self.gear = gear
	        self.stepBuilder = stepBuilder
	        self.screenBuilder = screenBuilder
	    }

	    @Instantiated let gear: Gear
	    @Received public let stepBuilder: Instantiator<Step>
	    @Received public let screenBuilder: Instantiator<Screen>
	}

	@Instantiable public final class Step: Instantiable {
	    public init(bulb: Bulb, screenBuilder: Instantiator<Screen>, watts: Int? = 5) {
	        self.bulb = bulb
	        self.screenBuilder = screenBuilder
	        self.watts = watts
	    }

	    @Instantiated public let bulb: Bulb
	    @Received public let screenBuilder: Instantiator<Screen>
	    public let watts: Int?
	}
	"""

	/// Compiles the mock of `Home`, which hands the mock of `Screen` a builder of a `Step` of 100 watts, runs `program`, and
	/// expects it to print `expected`. `parameters` are those of `Step` with a default.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectPrint(ofStepWith parameters: String, instantiatesStepFirst: Bool, swiftLanguageMode: String, running program: String, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let instantiated = ["screenBuilder: Instantiator<Screen>", "stepBuilder: Instantiator<Step>"]
		let modules = [
			ModuleFixture(name: "Lib", packageName: "Shop", swiftFileContentByFilePath: ["Lib.swift": """
			import SafeDI

			/// A type that takes a string literal too, whose `==` no mock may call.
			public struct Label: Equatable, ExpressibleByStringLiteral, Sendable {
			    public init(stringLiteral _: String) {}
			    public static func == (_: Label, _: Label) -> Bool { fatalError("No mock compares it") }
			}

			public enum Namespace {
			    public struct Int64: Equatable, ExpressibleByIntegerLiteral, Sendable {
			        public init(integerLiteral _: Int) {}
			        public static func == (_: Self, _: Self) -> Bool { fatalError("No mock compares it") }
			    }

			    public struct String: Equatable, ExpressibleByStringLiteral, Sendable {
			        public init(stringLiteral _: Swift.String) {}
			        public static func == (_: Self, _: Self) -> Bool { fatalError("No mock compares it") }
			    }
			}

			public final class Counted: Sendable {
			    nonisolated(unsafe) public static var made = 0
			    public init() { Counted.made += 1 }
			}

			@Instantiable public final class Bulb: Instantiable {
			    public init() {}
			}

			/// Its initializer is internal, so another module’s mock of `Home` calls the mock of `Screen`.
			@Instantiable public final class Gear: Instantiable {
			    init() {}
			}

			@Instantiable(generateMock: .public) public final class Screen: Instantiable {
			    public init(gear: Gear, stepBuilder: Instantiator<Step>, screenBuilder: Instantiator<Screen>) {
			        self.gear = gear
			        self.stepBuilder = stepBuilder
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let gear: Gear
			    @Received public let stepBuilder: Instantiator<Step>
			    @Received public let screenBuilder: Instantiator<Screen>
			}

			@Instantiable public final class Step: Instantiable {
			    public init(bulb: Bulb, screenBuilder: Instantiator<Screen>, \(parameters)) {
			        self.bulb = bulb
			        self.screenBuilder = screenBuilder
			        self.watts = watts
			    }

			    @Instantiated public let bulb: Bulb
			    @Received public let screenBuilder: Instantiator<Screen>
			    public let watts: Int?
			}
			"""], compilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode)),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": """
			import Lib
			import SafeDI

			@Instantiable(generateMock: true) public final class Home: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, stepBuilder: Instantiator<Step>) {
			        self.screenBuilder = screenBuilder
			        self.stepBuilder = stepBuilder
			    }

			    @Instantiated let \(instantiated[instantiatesStepFirst ? 1 : 0])
			    @Instantiated let \(instantiated[instantiatesStepFirst ? 0 : 1])
			}
			"""], dependencies: ["Lib"], compilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode)),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let overrides = instantiatesStepFirst ? "stepBuilder: .init(watts: 100), screenBuilder: overrides" : "screenBuilder: overrides, stepBuilder: .init(watts: 100)"
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: """
			@MainActor func tell(_ name: String, _ overrides: Screen.SafeDIOverrides) {
			    let home = Home.mock(safeDIOverrides: .init(\(overrides)))
			    let watts = home.screenBuilder.instantiate().stepBuilder.instantiate().watts
			    print("\\(name): \\(watts.map { "\\($0)" } ?? "nil")")
			}

			""" + program,
			filesToDelete: &filesToDelete,
		)
		guard let printed else { return }
		#expect(printed == expected + "\n", sourceLocation: sourceLocation)
	}

	/// Compiles the mock of `Porch`, whose `nook` reads the lamp only if available while `room` holds it lazily, runs
	/// `program`, and expects it to print `expected`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectPrint(ofLamp lamp: String, swiftLanguageMode: String, running program: String, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let fixtureFiles = ["Types.swift": """
		import SafeDI

		@Instantiable public final class Bulb: Instantiable {
		    public init() {}
		}

		\(lamp)

		@Instantiable public final class Room: Instantiable {
		    public init(lamp: LazilyInstantiated<Lamp>?) { self.lamp = lamp }
		    @Received let lamp: LazilyInstantiated<Lamp>?
		}

		@Instantiable public final class Nook: Instantiable {
		    public init(lamp: Lamp?) { self.lamp = lamp }
		    @Received(onlyIfAvailable: true) let lamp: Lamp?
		}

		@Instantiable public final class Shed: Instantiable {
		    public init(lamp: Lamp, nook: Nook) {
		        self.lamp = lamp
		        self.nook = nook
		    }

		    @Instantiated let lamp: Lamp
		    @Instantiated let nook: Nook
		}

		@Instantiable(generateMock: true) public final class Porch: Instantiable {
		    public init(room: Room, nook: Nook, shed: Shed) {
		        self.room = room
		        self.nook = nook
		        self.shed = shed
		    }

		    @Instantiated let room: Room
		    @Instantiated let nook: Nook
		    @Instantiated let shed: Shed
		}
		"""]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: fixtureFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			verificationCompilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode),
		)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles, sourceLocation: sourceLocation), swiftLanguageMode: swiftLanguageMode),
			running: #"""
			let mine = Porch.mock().shed.lamp
			@MainActor func tell(_ name: String, _ overrides: Porch.SafeDIOverrides) {
			    let porch = Porch.mock(safeDIOverrides: overrides)
			    let lamp = porch.nook.lamp
			    print("\(name): \(lamp == nil ? "nil" : lamp === mine ? "the test’s" : lamp === porch.room.lamp?.instance ? "the mock’s own" : "another")")
			}

			"""# + program,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == expected + "\n", sourceLocation: sourceLocation)
	}
}
