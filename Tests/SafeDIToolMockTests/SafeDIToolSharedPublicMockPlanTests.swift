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
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A module that computes the plans of the public mocks of the modules beneath it, reading none from module info,
/// computes each once and hands it to every generator it makes for another module
/// (`DependencyTreeGenerator.computePublicMockPlans(of:into:modulesReadByRunOfModule:)`).
struct SafeDIToolSharedPublicMockPlanTests: ~Copyable {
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

	@Test(arguments: [true, false])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlans_areComputedOncePerModuleBeneath_whenLibrariesAreStacked(namesAscendTowardTop: Bool) async throws {
		// A run asks the modules beneath it for plans in name order, so a library is asked for before those it builds on, or
		// after them.
		var runsOfOtherModules = [Int]()
		for librariesBeneath in [4, 8, 12] {
			let libraryNumbers = namesAscendTowardTop ? Array(10...10 + librariesBeneath) : (10...10 + librariesBeneath).reversed()
			try await runsOfOtherModules.append(runsOfOtherModulesGenerators(by: "Library\(libraryNumbers[librariesBeneath])", of: Self.stackedLibraries(libraryNumbers)))
		}
		// A generator that started with no plans computed those of every library beneath it again: 15, 255 and 4,095 runs.
		#expect(runsOfOtherModules == [4, 8, 12])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlans_areComputedOncePerModuleBeneath_whenManyLibrariesUseOneLibrary() async throws {
		var runsOfOtherModules = [Int]()
		for librariesAboveBase in [4, 8, 12] {
			let libraryNumbers = 1...librariesAboveBase
			let app = ModuleFixture(
				name: "App",
				packageName: "wide",
				swiftFileContentByFilePath: ["Screen.swift": """
				\(libraryNumbers.map { "import Library\($0)" }.joined(separator: "\n"))
				import SafeDI

				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(\(libraryNumbers.map { "entry\($0): Entry\($0)" }.joined(separator: ", "))) {
				\(libraryNumbers.map { "        self.entry\($0) = entry\($0)" }.joined(separator: "\n"))
				    }

				\(libraryNumbers.map { "    @Instantiated let entry\($0): Entry\($0)" }.joined(separator: "\n"))
				}
				"""],
				dependencies: libraryNumbers.map { "Library\($0)" },
			)
			let modules = [Self.library(0, building: nil)] + libraryNumbers.map { Self.library($0, building: 0) } + [app]
			try await runsOfOtherModules.append(runsOfOtherModulesGenerators(by: "App", of: modules))
		}
		// One run for each library, and one for the library all of them use.
		#expect(runsOfOtherModules == [5, 9, 13])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesCodeOfPlansEachModuleStored_whenPlansOfStackedLibrariesWithInternalTypesAreHandedOn() async throws {
		// A stored plan is the one its own module's run computed, of what that module sees: its internal initializers and
		// the internal type each library builds, neither of which a library above can name.
		try await expectSameCodeFromStoredAndComputedPlans(of: Self.stackedLibraries([0, 1, 2, 3, 4]))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsEachLibrarysOwnPublicMock_whenTwoLibrariesBuildTypesOfOneNameDeclaredInDifferentModules() async throws {
		// `App` sees neither `Widget`: `North` and `South` each build their own, whose mocks take different parameters.
		let sides = ["North", "South"].flatMap { side in
			let label = side.lowercased()
			return [
				ModuleFixture(name: "\(side)Parts", packageName: "sides", swiftFileContentByFilePath: ["Widget.swift": """
				import SafeDI

				@Instantiable(generateMock: .public)
				public final class Widget: Instantiable {
				    init(\(label)Name: String) {
				        self.\(label)Name = \(label)Name
				    }

				    @Received let \(label)Name: String
				}
				"""]),
				ModuleFixture(name: side, packageName: "sides", swiftFileContentByFilePath: ["\(side)Entry.swift": """
				import \(side)Parts
				import SafeDI

				@Instantiable(generateMock: .public)
				public final class \(side)Entry: Instantiable {
				    init(\(label)Name: String, widget: Widget) {
				        self.\(label)Name = \(label)Name
				        self.widget = widget
				    }

				    @Forwarded let \(label)Name: String
				    @Instantiated let widget: Widget
				}
				"""], dependencies: ["\(side)Parts"]),
			]
		}
		let app = ModuleFixture(name: "App", packageName: "sides", swiftFileContentByFilePath: ["Screen.swift": """
		import North
		import SafeDI
		import South

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(northEntryBuilder: Instantiator<NorthEntry>, southEntryBuilder: Instantiator<SouthEntry>) {
		        self.northEntryBuilder = northEntryBuilder
		        self.southEntryBuilder = southEntryBuilder
		    }

		    @Instantiated let northEntryBuilder: Instantiator<NorthEntry>
		    @Instantiated let southEntryBuilder: Instantiator<SouthEntry>
		}
		"""], dependencies: ["North", "South"])
		try await expectSameCodeFromStoredAndComputedPlans(of: sides + [app])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The module `Library<number>`, whose entry `Entry<number>` has a public mock, an internal initializer and a value of
	/// an internal type, so a library above calls the mock rather than building the entry. The entry builds the entry of
	/// the library numbered `numberBeneath`, if any.
	private static func library(_ number: Int, building numberBeneath: Int?) -> ModuleFixture {
		let beneath = numberBeneath.map { (parameter: ", entry\($0): Entry\($0)", assignment: "\n        self.entry\($0) = entry\($0)", property: "\n    @Instantiated let entry\($0): Entry\($0)") }
		return ModuleFixture(
			name: "Library\(number)",
			packageName: "libraries",
			swiftFileContentByFilePath: [
				"Entry\(number).swift": """
				\(numberBeneath.map { "import Library\($0)\n" } ?? "")import SafeDI

				@Instantiable(generateMock: .public)
				public final class Entry\(number): Instantiable {
				    init(part\(number): Part\(number)\(beneath?.parameter ?? "")) {
				        self.part\(number) = part\(number)\(beneath?.assignment ?? "")
				    }

				    @Instantiated let part\(number): Part\(number)\(beneath?.property ?? "")
				}
				""",
				"Part\(number).swift": """
				import SafeDI

				@Instantiable
				final class Part\(number): Instantiable {
				    init() {}
				}
				""",
			],
			dependencies: numberBeneath.map { ["Library\($0)"] } ?? [],
		)
	}

	/// The libraries numbered `numbers`, each building the entry of the one before it.
	private static func stackedLibraries(_ numbers: [Int]) -> [ModuleFixture] {
		numbers.indices.map { index in library(numbers[index], building: index == 0 ? nil : numbers[index - 1]) }
	}

	/// How many generators the run of `moduleName` made over other modules' declarations and ran for plans, under the SwiftPM
	/// plugin, whose target graph carries no plans.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func runsOfOtherModulesGenerators(by moduleName: String, of modules: [ModuleFixture]) async throws -> Int {
		let count = GenerationWorkCount(of: [.makingRecordFactsStoreOfARun])
		try await GenerationWork.$observer.withValue(TaskLocalFunction { work in
			if GenerationLayerObservation.runOfOtherModulesGenerator?.moduleName == moduleName {
				count.observer.function(work)
			}
		}) {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		}
		return count.elementCount
	}

	/// Expects each of `modules` to generate one code whether it reads the plans the modules beneath it stored in their
	/// module info or computes them.
	private mutating func expectSameCodeFromStoredAndComputedPlans(of modules: [ModuleFixture], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let stored = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let computed = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, discardsStoredSeamSignatures: true, filesToDelete: &filesToDelete)
		for moduleName in stored.moduleNames {
			#expect(computed.modules[moduleName]?.generatedFiles == stored.modules[moduleName]?.generatedFiles, "\(moduleName) generates other code from stored plans", sourceLocation: sourceLocation)
		}
	}
}
