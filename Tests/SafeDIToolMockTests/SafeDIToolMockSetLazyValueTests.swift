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

/// What a type that reads `Lamp?` only if available gets in a mock that makes a `LazilyInstantiated<Lamp>?` for another type:
/// `nil`, as in an app, until a test sets how the lamp is built. `GraphFuzzerSetLazyMockValueDraw` lists how the reader may be
/// built; these are the language modes, a loop, the functions that get `nil` all the same, and the work.
struct SafeDIToolMockSetLazyValueTests: ~Copyable {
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

	@Test(arguments: ["5", "6"], variants)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderSetLampOnly_whenAnotherTypeRequiresItLazily(swiftLanguageMode: String, variant: Variant) async throws {
		let printed = try await output(
			ofTypes: [
				("Shed", ["@Instantiated lamp: Lamp", "@Instantiated nook: Nook"]),
				("Porch", ["@Instantiated room: Room", "@Instantiated nook: Nook", "@Instantiated shed: Shed"]),
			],
			variant: variant,
			swiftLanguageMode: swiftLanguageMode,
			running: """
			let mine = Lamp()
			for porch in [Porch.mock(), Porch.mock(safeDIOverrides: .init(lamp: { mine }))] {
				print(porch.nook.lamp != nil, porch.nook.lamp === mine, porch.room.lamp?.instance === mine, porch.shed.nook.lamp === porch.shed.lamp)
			}
			""",
		)
		guard let printed else { return }
		#expect(printed == """
		false false false true
		true true true true

		""")
	}

	/// The first `Hall` gets what the test sets, and one that `Nook` opens again gets the lamp that `Nook` instantiates.
	@Test(arguments: variants)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderSetLampOnly_whenLoopBuildsReaderAgain(variant: Variant) async throws {
		let printed = try await output(
			ofTypes: [
				("Hall", ["@Instantiated deskBuilder: Instantiator<Desk>"]),
				("Desk", ["@Received(onlyIfAvailable: true) lamp: Lamp?", "@Instantiated shed: Shed"]),
				("Shed", ["@Instantiated lamp: LazilyInstantiated<Lamp>", "@Instantiated hallBuilder: Instantiator<Hall>"]),
				("Porch", ["@Instantiated room: Room", "@Instantiated hall: Hall", "@Instantiated otherHall: Hall"]),
			],
			variant: variant,
			running: """
			let mine = Lamp()
			for porch in [Porch.mock(), Porch.mock(safeDIOverrides: .init(lamp: { mine }))] {
				let desk = porch.hall.deskBuilder.instantiate()
				let laterDesk = desk.shed.hallBuilder.instantiate().deskBuilder.instantiate()
				print(desk.lamp != nil, desk.lamp === mine, laterDesk.lamp === desk.shed.lamp.instance)
			}
			""",
		)
		guard let printed else { return }
		#expect(printed == """
		false false true
		true true true

		""")
	}

	/// `Yard` leads into the loop through two properties, and `PorchOfHall` through its own beside that of `Gate`. SafeDI 2.4.6
	/// gives a reader behind `Gate` alone `nil`, except in a public mock.
	@Test(arguments: variants)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderOnLoopSetLamp_whenTypesOutsideLoopLeadToItThroughTwoProperties(variant: Variant) async throws {
		let printed = try await output(
			ofTypes: [
				("Hall", ["@Instantiated deskBuilder: Instantiator<Desk>"]),
				("Desk", ["@Received(onlyIfAvailable: true) lamp: Lamp?", "@Instantiated shed: Shed"]),
				("Shed", ["@Instantiated hallBuilder: Instantiator<Hall>"]),
				("Gate", ["@Instantiated hall: Hall"]),
				("Yard", ["@Instantiated hall: Hall", "@Instantiated otherHall: Hall"]),
				("PorchOfGate", ["@Instantiated room: Room", "@Instantiated gate: Gate"]),
				("PorchOfYard", ["@Instantiated room: Room", "@Instantiated yard: Yard"]),
				("PorchOfHall", ["@Instantiated room: Room", "@Instantiated gate: Gate", "@Instantiated hall: Hall"]),
			],
			variant: variant,
			running: """
			let mine = Lamp()
			let ofGate = PorchOfGate.mock(safeDIOverrides: .init(lamp: { mine }))
			let ofYard = PorchOfYard.mock(safeDIOverrides: .init(lamp: { mine }))
			let ofHall = PorchOfHall.mock(safeDIOverrides: .init(lamp: { mine }))
			for hall in [ofGate.gate.hall, ofYard.yard.hall, ofYard.yard.otherHall, ofHall.gate.hall, ofHall.hall] {
				print(hall.deskBuilder.instantiate().lamp === mine)
			}
			""",
		)
		guard let printed else { return }
		#expect(printed == """
		\(variant.isPublic)
		true
		true
		true
		true

		""")
	}

	/// `Shed`, which makes a lamp for a `Nook`, is built only by the other mock, so `Porch`’s reader gets `nil` as on SafeDI 2.4.6,
	/// except in a public mock.
	@Test(arguments: variants)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesReaderNil_whenOnlyAnotherMockBuildsTypeThatMakesLampForIt(variant: Variant) async throws {
		let printed = try await output(
			ofTypes: [
				("Shed", ["@Instantiated lamp: Lamp", "@Instantiated nook: Nook"]),
				("Porch", ["@Instantiated room: Room", "@Instantiated nook: Nook"]),
				("PorchWithShed", ["@Instantiated room: Room", "@Instantiated nook: Nook", "@Instantiated shed: Shed"]),
			],
			variant: variant,
			running: """
			let mine = Lamp()
			let porch = Porch.mock(safeDIOverrides: .init(lamp: { mine }))
			let porchWithShed = PorchWithShed.mock(safeDIOverrides: .init(lamp: { mine }))
			print(porch.room.lamp?.instance === mine, porch.nook.lamp === mine, porch.nook.lamp != nil, porchWithShed.nook.lamp === mine)
			""",
		)
		guard let printed else { return }
		#expect(printed == "true \(variant.isPublic) \(variant.isPublic) true\n")
	}

	/// `Porch` enters the loop through two properties and both types on it read the lamp, so a test’s lamp reaches each of them on
	/// both ways and on every round, as in SafeDI 2.4.6.
	@Test(arguments: variants)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEveryReaderSetLampOnly_whenTwoPropertiesEnterLoopOfTwoReaders(variant: Variant) async throws {
		let printed = try await output(
			ofTypes: [
				("Hall", ["@Received(onlyIfAvailable: true) lamp: Lamp?", "@Instantiated deskBuilder: Instantiator<Desk>"]),
				("Desk", ["@Received(onlyIfAvailable: true) lamp: Lamp?", "@Instantiated hallBuilder: Instantiator<Hall>"]),
				("Porch", ["@Instantiated room: Room", "@Instantiated hallBuilder: Instantiator<Hall>", "@Instantiated otherHallBuilder: Instantiator<Hall>"]),
			],
			variant: variant,
			running: """
			let mine = Lamp()
			for porch in [Porch.mock(), Porch.mock(safeDIOverrides: .init(lamp: { mine }))] {
				for hall in [porch.hallBuilder.instantiate(), porch.otherHallBuilder.instantiate()] {
					let desk = hall.deskBuilder.instantiate()
					let laterHall = desk.hallBuilder.instantiate()
					let laterDesk = laterHall.deskBuilder.instantiate()
					let lamps = [hall.lamp, desk.lamp, laterHall.lamp, laterDesk.lamp]
					print(lamps.map { $0 != nil }, lamps.map { $0 === mine })
				}
			}
			""",
		)
		guard let printed else { return }
		#expect(printed == """
		[false, false, false, false] [false, false, false, false]
		[false, false, false, false] [false, false, false, false]
		[true, true, true, true] [true, true, true, true]
		[true, true, true, true] [true, true, true, true]

		""")
	}

	/// Whatever a test sets of the lamp counts: its builder, a default-valued parameter, or what builds its bulb’s wire.
	@Test(arguments: variants)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderSetLampOnly_whenTestSetsPartOfLampsConfiguration(variant: Variant) async throws {
		let printed = try await output(
			ofTypes: [
				("Wire", []),
				("Bulb", ["@Instantiated wire: Wire"]),
				("Shed", ["@Instantiated lamp: Lamp", "@Instantiated nook: Nook"]),
				("Porch", ["@Instantiated room: Room", "@Instantiated nook: Nook", "@Instantiated shed: Shed"]),
			],
			otherDeclarations: """
			@Instantiable
			public final class Lamp: Instantiable {
				public init(bulb: Bulb, watts: Int = 5) { self.bulb = bulb; self.watts = watts }
				@Instantiated let bulb: Bulb
				public let watts: Int
			}
			""",
			variant: variant,
			running: """
			let mine = Lamp(bulb: Bulb(wire: Wire()))
			let wire = Wire()
			let overrides: [Porch.SafeDIOverrides] = [
				.init(),
				.init(lamp: .init()),
				.init(lamp: .init({ _, _ in mine })),
				.init(lamp: .init(watts: 7)),
				.init(lamp: .init(bulb: .init(wire: { wire }))),
			]
			for porch in overrides.map({ Porch.mock(safeDIOverrides: $0) }) {
				let lamp = porch.nook.lamp
				print(lamp === porch.room.lamp?.instance, lamp === mine, lamp?.watts ?? 0, lamp?.bulb.wire === wire, porch.room.lamp?.instance.watts ?? 0)
			}
			""",
		)
		guard let printed else { return }
		#expect(printed == """
		false false 0 false 5
		false false 0 false 5
		true true 5 false 5
		true false 7 false 7
		true false 5 true 5

		""")
	}

	/// `Lamp` isn’t `Sendable`, so the mock compiles only if neither the builder’s function nor the `actor` is handed it.
	@Test(arguments: variants)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesReaderNil_whenSendableBuilderOrActorBuildsIt(variant: Variant) async throws {
		let printed = try await output(
			ofTypes: [
				("Vault", ["@Instantiated nookBuilder: SendableInstantiator<Nook>"]),
				("Shed", ["@Instantiated lamp: Lamp", "@Instantiated nook: Nook"]),
				("Porch", ["@Instantiated room: Room", "@Instantiated shed: Shed", "@Instantiated nook: Nook", "@Instantiated nookBuilder: SendableInstantiator<Nook>", "@Instantiated vault: Vault", "@Instantiated guardhouse: Guardhouse"]),
			],
			otherDeclarations: """
			@Instantiable
			public actor Guardhouse: Instantiable {
				public init(lamp: Lamp?) { hasLamp = lamp != nil; self.lamp = lamp }
				@Received(onlyIfAvailable: true) let lamp: Lamp?
				public nonisolated let hasLamp: Bool
			}
			""",
			variant: variant,
			running: """
			let mine = Lamp()
			let porch = Porch.mock(safeDIOverrides: .init(lamp: { mine }))
			print(porch.nook.lamp === mine, porch.nookBuilder.instantiate().lamp != nil, porch.vault.nookBuilder.instantiate().lamp != nil, porch.guardhouse.hasLamp)
			""",
		)
		guard let printed else { return }
		#expect(printed == "true false false false\n")
	}

	/// The parameter stands for a wrapper from above the mocked type, which gives the reader `nil` in an app too. Where a test
	/// also sets the entry, the reader gets the lamp that `Room` gets, which is the parameter’s, as in SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_givesReaderNilAsAppDoes_whenPassedWrapperAlone(reversed: Bool) async throws {
		let printed = try await output(
			ofTypes: [
				("Porch", ["@Instantiated room: Room", "@Instantiated nook: Nook"]),
				("House", ["@Forwarded lamp: LazilyInstantiated<Lamp>?", "@Instantiated porch: Porch"]),
			],
			otherDeclarations: """
			@Instantiable(isRoot: true)
			public final class Street: Instantiable {
				public init(houseBuilder: Instantiator<House>) { self.houseBuilder = houseBuilder }
				@Instantiated let houseBuilder: Instantiator<House>
			}
			""",
			variant: Variant(isPublic: true, isReversed: reversed),
			running: """
			let mine = Lamp()
			let other = Lamp()
			for porch in [
				Street().houseBuilder.instantiate(LazilyInstantiated { mine }).porch,
				Porch.mock(lamp: LazilyInstantiated { mine }),
				Porch.mock(lamp: LazilyInstantiated { mine }, safeDIOverrides: .init(lamp: { other })),
			] {
				print(porch.room.lamp?.instance === mine, porch.nook.lamp != nil, porch.nook.lamp === porch.room.lamp?.instance)
			}
			""",
		)
		guard let printed else { return }
		#expect(printed == """
		true false false
		true false false
		true true true

		""")
	}

	/// Another module’s mock makes `Lamp`, so a test sets what that mock builds and no lamp. `Nook` gets `nil`, as in an app,
	/// unless the test builds the `Nook` itself.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesReaderNil_whenMockOfOtherModuleMakesLampOfWhatTestSets(isPublic: Bool, isReversed: Bool) async throws {
		let ownFiles = Self.fixtureFiles(ofTypes: [("Porch", ["@Instantiated room: Room", "@Instantiated nook: Nook"])], declaresLamp: false, variant: Variant(isPublic: isPublic, isReversed: isReversed))
		let modules = [
			ModuleFixture(name: "Lamps", packageName: "Shop", swiftFileContentByFilePath: ["Lamps.swift": """
			import SafeDI

			@Instantiable
			public final class Bulb: Instantiable {
				public init() {}
			}

			/// Its initializer isn’t public, so another module’s mock calls its mock.
			@Instantiable(generateMock: .public)
			public final class Lamp: Instantiable {
				init(bulb: Bulb) {
					self.bulb = bulb
				}

				@Instantiated public let bulb: Bulb
			}
			"""]),
			ModuleFixture(name: "Porches", packageName: "Shop", swiftFileContentByFilePath: ownFiles.mapValues { "import Lamps\n" + $0 }, dependencies: ["Lamps"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: """
			let mine = Bulb()
			let lamp = Lamp.mock()
			for porch in [
				Porch.mock(),
				Porch.mock(safeDIOverrides: .init(lamp: .init(bulb: { mine }))),
				Porch.mock(safeDIOverrides: .init(lamp: .init(bulb: { mine }), nook: { _ in Nook(lamp: lamp) })),
			] {
				print(porch.room.lamp?.instance.bulb === mine, porch.nook.lamp != nil, porch.nook.lamp === lamp)
			}
			""",
			filesToDelete: &filesToDelete,
		)
		guard let printed else { return }
		#expect(printed == """
		false false false
		true false false
		true true true

		""")
	}

	/// `Street`’s mock takes the lamp from the test and passes it to the mock of `Porch` it calls.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func publicMock_handsReaderSetLampOnly_whenMockThatCallsItIsGivenLamp(reversed: Bool) async throws {
		let printed = try await output(
			ofTypes: [
				("Porch", ["@Instantiated room: Room", "@Instantiated nook: Nook"]),
				("PorchStreet", ["@Instantiated porch: Porch"]),
			],
			variant: Variant(isPublic: true, isReversed: reversed),
			running: """
			let mine = Lamp()
			for street in [PorchStreet.mock(), PorchStreet.mock(safeDIOverrides: .init(lamp: { mine }))] {
				print(street.porch.room.lamp?.instance === mine, street.porch.nook.lamp != nil, street.porch.nook.lamp === mine)
			}
			""",
		)
		guard let printed else { return }
		#expect(printed == """
		false false false
		true true true

		""")
	}

	/// More mocks make a lamp, and each builds more types that build the next, down to the reader.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadersInWorkThatGrowsWithTheTypes_whenMocksMakeLazyLampForTypesBeneath(isPublic: Bool) async throws {
		var steps = [Int]()
		for count in [10, 20, 40] {
			let types = (0..<count).map { ("Hall\(100 + $0)", [$0 + 1 < count ? "@Instantiated next: Hall\(101 + $0)" : "@Instantiated nook: Nook"]) }
				+ (0..<count).map { ("Porch\(100 + $0)", ["@Instantiated room: Room", "@Instantiated hall: Hall100"]) }
			let files = Self.fixtureFiles(ofTypes: types, variant: Variant(isPublic: isPublic, isReversed: false))
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolTest(
					swiftFileContent: [],
					swiftFileContentByFilePath: files,
					buildCombinedOutput: true,
					filesToDelete: &filesToDelete,
					skipCompileVerification: true,
					activeCompilationConditions: ["DEBUG"],
				)
			}
			steps.append(workTotals.recorded.first { $0.step == .answeringReadsFromAbove }?.elementCount ?? 0)
		}
		#expect(steps[0] > 0)
		#expect(steps[2] - steps[1] == 2 * (steps[1] - steps[0]), "\(steps)")
	}

	// MARK: Private

	/// How a fixture declares its mocks, and whether every type declares its properties in reverse.
	struct Variant {
		let isPublic: Bool
		let isReversed: Bool
	}

	private static let variants = [
		Variant(isPublic: false, isReversed: false),
		Variant(isPublic: false, isReversed: true),
		Variant(isPublic: true, isReversed: false),
		Variant(isPublic: true, isReversed: true),
	]

	private typealias DeclaredType = (name: String, properties: [String])

	private var filesToDelete: [URL]

	/// What `running` prints, or `nil` where compile verification is off.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func output(ofTypes types: [DeclaredType], otherDeclarations: String = "", variant: Variant, swiftLanguageMode: String = "6", running: String) async throws -> String? {
		var fixtureFiles = Self.fixtureFiles(ofTypes: types, declaresLamp: !otherDeclarations.contains("class Lamp:"), variant: variant)
		if !otherDeclarations.isEmpty {
			fixtureFiles["Other.swift"] = "import SafeDI\n\n\(otherDeclarations)\n"
		}
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: fixtureFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			verificationCompilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode),
		)
		return try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles), swiftLanguageMode: swiftLanguageMode),
			running: running,
			filesToDelete: &filesToDelete,
		)
	}

	/// `types` beside `Lamp`, where `declaresLamp`, `Room`, which requires it lazily, and `Nook`, which reads it. A type whose name starts with `Porch`
	/// has a mock.
	private static func fixtureFiles(ofTypes types: [DeclaredType], declaresLamp: Bool = true, variant: Variant) -> [String: String] {
		let types: [DeclaredType] = (declaresLamp ? [("Lamp", [])] : []) + [
			("Room", ["@Received lamp: LazilyInstantiated<Lamp>?"]),
			("Nook", ["@Received(onlyIfAvailable: true) lamp: Lamp?"]),
		] + types
		return Dictionary(uniqueKeysWithValues: types.map { type in
			let members = (variant.isReversed ? type.properties.reversed() : type.properties).map { property in
				let parts = property.split(separator: "@", maxSplits: 1)[0].components(separatedBy: ": ")
				let typeName = parts[parts.count - 1]
				let labelAndAttribute = parts.dropLast().joined(separator: ": ")
				let space = labelAndAttribute.lastIndex(of: " ") ?? labelAndAttribute.startIndex
				return (attribute: "@" + labelAndAttribute[..<space], label: labelAndAttribute[space...].dropFirst(), type: typeName)
			}
			return ("\(type.name).swift", """
			import SafeDI

			@Instantiable\(type.name.hasPrefix("Porch") ? "(generateMock: \(variant.isPublic ? ".public" : "true"))" : "")
			public final class \(type.name): Instantiable {
				public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "\t\tself.\($0.label) = \($0.label)\n" }.joined())\t}

			\(members.map { "\t\($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			""")
		})
	}
}
