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
/// Where every field is `nil` unless a test sets it, an empty configuration is the same as none. Where a type has a
/// parameter with a default value, Swift can’t tell `.init()` from a configuration that sets the parameter to that value, so
/// one that a test writes counts as set.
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
	mutating func mock_treatsEmptyConfigurationAsSet_whenTypeHasDefaultValuedParameter(swiftLanguageMode: String) async throws {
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
			empty: the mock’s own
			empty, by reference: the mock’s own
			default written out: the mock’s own
			watts: the mock’s own
			builder: the test’s
			""",
		)
	}

	/// The mock of `Home` builds `Step` itself and hands its builder to the mock of `Screen`. What the test writes for
	/// `Screen` comes before that builder, even an empty configuration.
	@Test(arguments: ["5", "6"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_prefersEmptyConfigurationToBuilderOfCallingMock_whenTypeHasDefaultValuedParameter(swiftLanguageMode: String) async throws {
		let modules = [
			ModuleFixture(name: "Lib", packageName: "Shop", swiftFileContentByFilePath: ["Lib.swift": Self.libraryWithPublicMock], compilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode)),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": """
			import Lib
			import SafeDI

			@Instantiable(generateMock: true) public final class Home: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, stepBuilder: Instantiator<Step>) {
			        self.screenBuilder = screenBuilder
			        self.stepBuilder = stepBuilder
			    }

			    @Instantiated let screenBuilder: Instantiator<Screen>
			    @Instantiated let stepBuilder: Instantiator<Step>
			}
			"""], dependencies: ["Lib"], compilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode)),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: #"""
			func tell(_ name: String, _ overrides: Screen.SafeDIOverrides) {
			    let home = Home.mock(safeDIOverrides: .init(screenBuilder: overrides, stepBuilder: .init(watts: 100)))
			    print("\(name): \(home.screenBuilder.instantiate().stepBuilder.instantiate().watts ?? 0)")
			}
			tell("nothing", .init())
			tell("empty", .init(stepBuilder: .init()))
			tell("watts", .init(stepBuilder: .init(watts: 7)))
			tell("bulb", .init(stepBuilder: .init(bulb: { Bulb() })))
			"""#,
			filesToDelete: &filesToDelete,
		)
		guard let printed else { return }
		#expect(printed == """
		nothing: 100
		empty: 5
		watts: 7
		bulb: 5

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
