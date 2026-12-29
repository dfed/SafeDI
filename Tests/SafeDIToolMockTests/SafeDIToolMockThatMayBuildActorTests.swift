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
@testable import SafeDIToolTestSupport

/// What a test’s value reaches in a mock that builds an `actor`, or a type of which SafeDI can’t tell. An app shares no lamp
/// there, so the mock gives `nil` to the types that every other mock hands the lamp beside its receivers: one that declares a
/// lamp nothing builds, and one that reads the instance of another type’s `LazilyInstantiated<Lamp>?`. The value could else
/// be inside the `actor` and outside it, which Swift 6 refuses for the `Lamp` here and Swift 5 lets race.
struct SafeDIToolMockThatMayBuildActorTests: ~Copyable {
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

	/// How `Porch` leads to the `actor` that holds a `Vault`.
	enum WayToVault: CaseIterable {
		case actorBuildsIt
		case actorBuildsItInBuilder
		case actorReceivesIt
		case actorReceivesObjectThatHoldsIt
		case actorDeclaresLampItself
		case actorOfExtensionBuildsIt
		case actorOfOtherModulesPublicMockBuildsIt

		/// Swift 6 refuses to send an `actor` a `Vault` that something else made, with a lamp or without one.
		var swiftLanguageMode: String {
			switch self {
			case .actorBuildsIt, .actorBuildsItInBuilder, .actorDeclaresLampItself, .actorOfOtherModulesPublicMockBuildsIt: "6"
			case .actorReceivesIt, .actorReceivesObjectThatHoldsIt, .actorOfExtensionBuildsIt: "5"
			}
		}
	}

	@Test(arguments: WayToVault.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesNilToTypeThatDeclaresLampNothingBuilds_whenActorHoldsType(way: WayToVault, reversed: Bool) async throws {
		let lampOfVault = "@Instantiated(onlyIfAvailable: true) lamp: Lamp?"
		let vault = Self.declaration("final class Vault", ["\(lampOfVault)"], reversed: reversed)
		let (guardhouse, beneath): (String, String) = switch way {
		case .actorBuildsIt: (Self.guardhouse(holding: "@Instantiated", "vault: Vault", lamp: "vault.lamp"), vault)
		case .actorBuildsItInBuilder: (Self.guardhouse(holding: "@Instantiated", "vaultBuilder: Instantiator<Vault>", lamp: "vaultBuilder.instantiate().lamp"), vault)
		case .actorReceivesIt: (Self.guardhouse(holding: "@Received", "vault: Vault", lamp: "vault.lamp"), vault)
		case .actorReceivesObjectThatHoldsIt: (Self.guardhouse(holding: "@Received", "chest: Chest", lamp: "chest.vault.lamp"), vault + Self.declaration("final class Chest", ["@Instantiated vault: Vault"], reversed: reversed))
		case .actorDeclaresLampItself: (Self.guardhouse(holding: "@Instantiated(onlyIfAvailable: true)", "lamp: Lamp?", lamp: "lamp"), "")
		case .actorOfExtensionBuildsIt: (Self.guardhouseOfExtension(receiving: "vault: Vault", lamp: "vault.lamp"), vault)
		case .actorOfOtherModulesPublicMockBuildsIt: (Self.guardhouse(holding: "@Instantiated", "vault: Vault", lamp: "vault.lamp"), vault)
		}
		let lamp = """
		public final class Lamp {
			public init() {}
		}

		"""
		let hall = Self.declaration("final class Hall", ["@Instantiated guardhouse: Guardhouse"], arguments: way == .actorOfOtherModulesPublicMockBuildsIt ? "(generateMock: .public)" : "", reversed: reversed)
		let porch = Self.declaration("final class Porch", ["@Received(onlyIfAvailable: true) lamp: Lamp?", "@Instantiated hall: Hall"], arguments: "(generateMock: true)", reversed: reversed)
		let modules = if way == .actorOfOtherModulesPublicMockBuildsIt {
			[
				ModuleFixture(name: "Yard", packageName: "YardPackage", swiftFileContentByFilePath: ["Yard.swift": "import SafeDI\n" + lamp + guardhouse + beneath + hall]),
				ModuleFixture(name: "App", packageName: "AppPackage", swiftFileContentByFilePath: ["App.swift": "import SafeDI\nimport Yard\n" + porch], dependencies: ["Yard"]),
			]
		} else {
			[ModuleFixture(name: "App", packageName: "AppPackage", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n" + lamp + guardhouse + beneath + hall + porch])]
		}
		try await expectPrint(
			of: modules,
			swiftLanguageMode: way.swiftLanguageMode,
			running: """
			let porch = Porch.mock(safeDIOverrides: .init(lamp: Lamp()))
			print(porch.lamp != nil, porch.hall.guardhouse.hasLamp)
			""",
			printed: "true false\n",
		)
	}

	/// The mocked type is forwarded a lamp, which `Desk` reads under another name. The entry stands for that lamp alone.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesNilToTypeThatDeclaresLampNothingBuilds_whenMockedTypeForwardsLampBesideActor(reversed: Bool) async throws {
		try await expectPrint(
			of: [ModuleFixture(name: "App", packageName: "AppPackage", swiftFileContentByFilePath: ["App.swift": """
			import SafeDI
			public final class Lamp {
				public init() {}
			}

			""" + Self.guardhouse(holding: "@Instantiated", "vault: Vault", lamp: "vault.lamp")
				+ Self.declaration("final class Vault", ["@Instantiated(onlyIfAvailable: true) lamp: Lamp?"], reversed: reversed)
				+ Self.declaration("final class Desk", ["@Received(fulfilledByDependencyNamed: \"lamp\", ofType: Lamp.self, onlyIfAvailable: true) spare: Lamp?"], reversed: reversed)
				+ Self.declaration("final class Porch", ["@Forwarded lamp: Lamp?", "@Instantiated desk: Desk", "@Instantiated guardhouse: Guardhouse"], arguments: "(generateMock: true)", reversed: reversed)])],
			swiftLanguageMode: "6",
			running: """
			let mine = Lamp()
			for porch in [Porch.mock(lamp: Lamp()), Porch.mock(lamp: Lamp(), safeDIOverrides: .init(lamp_Lamp: mine))] {
				print(porch.desk.spare != nil, porch.desk.spare === mine, porch.guardhouse.hasLamp)
			}
			""",
			printed: "true false false\ntrue true false\n",
		)
	}

	/// No other type receives the lamp, so the entry stands for `Vault`’s alone, and reaches it inside the `actor` too.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatDeclaresLampNothingBuilds_whenActorHoldsItsOnlyReader(reversed: Bool) async throws {
		try await expectPrint(
			of: [ModuleFixture(name: "App", packageName: "AppPackage", swiftFileContentByFilePath: ["App.swift": """
			import SafeDI
			public final class Lamp: Sendable {
				public init() {}
			}

			""" + Self.guardhouse(holding: "@Instantiated", "vault: Vault", lamp: "vault.lamp")
				+ Self.declaration("final class Vault", ["@Instantiated(onlyIfAvailable: true) lamp: Lamp?"], reversed: reversed)
				+ Self.declaration("final class Porch", ["@Instantiated guardhouse: Guardhouse"], arguments: "(generateMock: true)", reversed: reversed)])],
			swiftLanguageMode: "5",
			running: """
			print(Porch.mock().guardhouse.hasLamp, Porch.mock(safeDIOverrides: .init(lamp: Lamp())).guardhouse.hasLamp)
			""",
			printed: "false true\n",
		)
	}

	/// What is an `actor`, or may be one, in a mock that makes a lazy lamp for `Room`.
	enum ActorBesideLazyLamp: CaseIterable {
		case readsLamp
		case holdsLamp
		case holdsSendableLamp
		case holdsReader
		case holdsReaderAsExtension
		case holdsNothingOfLamp
	}

	@Test(arguments: ActorBesideLazyLamp.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_givesReaderNil_whenAnotherTypeRequiresLampLazilyBesideActor(guardhouse: ActorBesideLazyLamp, reversed: Bool) async throws {
		let guardhouseDeclaration = switch guardhouse {
		case .readsLamp: Self.guardhouse(holding: "@Received(onlyIfAvailable: true)", "lamp: Lamp?", lamp: "lamp")
		case .holdsLamp: Self.guardhouse(holding: "@Received", "lamp: LazilyInstantiated<Lamp>?", lamp: "lamp")
		case .holdsSendableLamp: Self.guardhouse(holding: "@Received", "lamp: SendableLazilyInstantiated<Lamp>?", lamp: "lamp")
		case .holdsReader: Self.guardhouse(holding: "@Received", "nook: Nook", lamp: "nook.lamp")
		case .holdsReaderAsExtension: Self.guardhouseOfExtension(receiving: "nook: Nook", lamp: "nook.lamp")
		case .holdsNothingOfLamp: Self.guardhouse(holding: "@Instantiated", "key: Key", lamp: "nil as Lamp?")
		}
		let room = guardhouse == .holdsSendableLamp ? [] : ["@Instantiated room: Room"]
		try await expectPrint(
			of: [ModuleFixture(name: "App", packageName: "AppPackage", swiftFileContentByFilePath: ["App.swift": """
			import SafeDI
			@Instantiable
			public final class Lamp: Instantiable, Sendable {
				public init() {}
			}
			@Instantiable
			public final class Key: Instantiable {
				public init() {}
			}

			""" + guardhouseDeclaration
				+ Self.declaration("final class Nook", ["@Received(onlyIfAvailable: true) lamp: Lamp?"], reversed: reversed)
				+ Self.declaration("final class Room", ["@Received lamp: LazilyInstantiated<Lamp>?"], reversed: reversed)
				+ Self.declaration("final class Porch", room + ["@Instantiated nook: Nook", "@Instantiated guardhouse: Guardhouse"], arguments: "(generateMock: true)", reversed: reversed)])],
			swiftLanguageMode: "5",
			running: """
			print(Porch.mock(safeDIOverrides: .init(lamp: { Lamp() })).nook.lamp != nil)
			""",
			printed: "false\n",
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A type whose `members` are each spelled as its attribute, label and type.
	private static func declaration(_ name: String, _ members: [String], arguments: String = "", reversed: Bool) -> String {
		let members = (reversed ? members.reversed() : members).map { member in
			let parts = member.components(separatedBy: ": ")
			let typeName = parts[parts.count - 1]
			let words = parts.dropLast().joined(separator: ": ").components(separatedBy: " ")
			return (attribute: words.dropLast().joined(separator: " "), label: words[words.count - 1], type: typeName)
		}
		return """
		@Instantiable\(arguments)
		public \(name): Instantiable {
			public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "\t\tself.\($0.label) = \($0.label)\n" }.joined())\t}

		\(members.map { "\t\($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}

	/// An `actor` that keeps `member` and tells whether it was handed a lamp in it.
	private static func guardhouse(holding attribute: String, _ member: String, lamp: String) -> String {
		"""
		@Instantiable
		public actor Guardhouse: Instantiable {
			public init(\(member)) {
				hasLamp = \(lamp) != nil
				self.\(member.components(separatedBy: ": ")[0]) = \(member.components(separatedBy: ": ")[0])
			}

			\(attribute) let \(member)
			public nonisolated let hasLamp: Bool
		}

		"""
	}

	/// The same `actor`, which an extension makes instantiable.
	private static func guardhouseOfExtension(receiving member: String, lamp: String) -> String {
		"""
		public actor Guardhouse {
			init(\(member)) {
				hasLamp = \(lamp) != nil
				self.\(member.components(separatedBy: ": ")[0]) = \(member.components(separatedBy: ": ")[0])
			}

			let \(member)
			public nonisolated let hasLamp: Bool
		}
		@Instantiable
		extension Guardhouse: Instantiable {
			public static func instantiate(\(member)) -> Guardhouse {
				Guardhouse(\(member.components(separatedBy: ": ")[0]): \(member.components(separatedBy: ": ")[0]))
			}
		}

		"""
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectPrint(of modules: [ModuleFixture], swiftLanguageMode: String, running program: String, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: swiftLanguageMode == "6" ? .recordingIssues : .skipped, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(modules: modules.map { module in
				try DifferentialValueModule(
					name: module.name,
					packageName: module.packageName,
					dependencyModuleNames: module.dependencies,
					fixtureFiles: module.swiftFileContentByFilePath,
					generatedFiles: #require(output.modules[module.name], sourceLocation: sourceLocation).generatedFiles,
					swiftLanguageMode: swiftLanguageMode,
				)
			}),
			running: program,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == expected, sourceLocation: sourceLocation)
	}
}
