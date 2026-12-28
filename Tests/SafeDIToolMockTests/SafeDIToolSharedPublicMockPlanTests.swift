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

	@Test(arguments: ["Base", "Shared"])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlans_areComputedOncePerModuleBeneath_whenManyLibrariesEachUseAnotherTypeOfOneLibrary(baseName: String) async throws {
		var runsOfOtherModules = [Int]()
		for librariesAboveBase in [4, 8, 12] {
			let libraryNumbers = Array(1...librariesAboveBase)
			let base = ModuleFixture(
				name: baseName,
				packageName: "wide",
				swiftFileContentByFilePath: Dictionary(uniqueKeysWithValues: libraryNumbers.map { number in
					("Service\(number).swift", """
					import SafeDI

					@Instantiable(generateMock: .public)
					public final class Service\(number): Instantiable {
					    init(part\(number): Part\(number)) {
					        self.part\(number) = part\(number)
					    }

					    @Instantiated let part\(number): Part\(number)
					}

					@Instantiable
					final class Part\(number): Instantiable {
					    init() {}
					}
					""")
				}),
			)
			let libraries = libraryNumbers.map { number in
				ModuleFixture(name: "Library\(number)", packageName: "wide", swiftFileContentByFilePath: ["Entry\(number).swift": """
				import \(baseName)
				import SafeDI

				@Instantiable(generateMock: .public)
				public final class Entry\(number): Instantiable {
				    init(service\(number): Service\(number)) {
				        self.service\(number) = service\(number)
				    }

				    @Instantiated let service\(number): Service\(number)
				}
				"""], dependencies: [baseName])
			}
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
			try await runsOfOtherModules.append(runsOfOtherModulesGenerators(by: "App", of: [base] + libraries + [app]))
		}
		// One run for each library, and one for the library all of them use.
		#expect(runsOfOtherModules == [5, 9, 13])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlans_areComputedOncePerModuleBeneath_whenModuleWithAddedDirectoryChecksManyPublicMocksAgainstItsCallersView() async throws {
		// `Features` reads `Vendor`'s files from a directory its configuration adds, which its callers cannot see, so it
		// computes the plan of each of its public mocks over their view too.
		var runsOfOtherModules = [Int]()
		for publicMocks in [4, 8, 12] {
			var featureFiles = ["SafeDIConfiguration.swift": "import SafeDI\n\n#SafeDIConfiguration(additionalDirectoriesToInclude: [\"$FIXTURE_ROOT/checkouts/vendor/Sources/Vendor\"])\n"]
			for number in 1...publicMocks {
				featureFiles["Feature\(number).swift"] = """
				import Library0
				import SafeDI

				@Instantiable(generateMock: .public)
				public final class Feature\(number): Instantiable {
				    public init(entry0: Entry0) {
				        self.entry0 = entry0
				    }

				    @Instantiated let entry0: Entry0
				}
				"""
			}
			try await runsOfOtherModules.append(runsOfOtherModulesGenerators(by: "Features", of: [
				ModuleFixture(name: "Vendor", packageName: "vendor", swiftFileContent: [
					"""
					import SafeDI

					@Instantiable
					public final class Gizmo: Instantiable {
					    public init() {}
					}
					""",
				], isCheckoutPackage: true),
				Self.library(0, building: nil),
				ModuleFixture(name: "Features", packageName: "wide", swiftFileContentByFilePath: featureFiles, dependencies: ["Library0", "Vendor"]),
			]))
		}
		// The callers' view reads the plan the module's own mocks computed. A view that started with no plans computed it again
		// for each public mock.
		#expect(runsOfOtherModules == [1, 1, 1])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlans_resolveWhatEachModuleSeesOnce_whenLibrariesAreStacked() async throws {
		var resolutions = [Int]()
		for librariesBeneath in [4, 8, 12] {
			let workTotals = GenerationWorkTotals()
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: Self.stackedLibraries(Array(0...librariesBeneath)), integration: .swiftPackagePlugin, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			resolutions.append(workTotals.recorded.filter { $0.step == .resolvingWhatAPublicMocksModuleSees }.map(\.elementCount).reduce(0, +))
		}
		// Each library's own run asks once for each library beneath it, so the runs of a stack of n ask n * (n + 1) / 2 times.
		// Each library's generator once asked again for every library beneath it.
		#expect(resolutions == [10, 36, 78])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func publicMockPlans_foldPromotionFactsOfScopesWithHolesAlone_whenComputedForModuleBeneath() async throws {
		// `Library1`'s run computes the plan of `Library0`'s public mock. Each of the two types it builds has a scope with
		// holes and one without, and only the first is read. Folding both counted 24.
		let modules = Self.stackedLibraries([0, 1])
		let recordsRead = try await workOfOtherModulesGenerators(by: "Library1", of: modules, step: .foldingPromotionRecordFacts)
		#expect(recordsRead == 12)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesCodeOfPlansEachModuleStored_whenNearestPlacesOfMockAreNotFirstInItsTree(isLibraryHeldByBuilder: Bool) async throws {
		// `Screen`'s tree reaches the places of `Cell` first, and those of `Panel`, in another order, are nearer to the builders.
		// The names of the function that calls `Screen`'s mock follow one order of the twenty.
		let parts = Array(1...20)
		let nearestParts = parts.filter { $0.isMultiple(of: 2) }.reversed() + parts.filter { !$0.isMultiple(of: 2) }
		func type(_ name: String, holding parts: [Int]) -> String {
			"""
			@Instantiable
			public final class \(name): Instantiable, Sendable {
			    init(\(parts.map { "part\($0): any Part\($0)" }.joined(separator: ", "))) {
			\(parts.map { "        self.part\($0) = part\($0)" }.joined(separator: "\n"))
			    }

			\(parts.map { "    @Instantiated let part\($0): any Part\($0)" }.joined(separator: "\n"))
			}
			"""
		}
		let shared = ModuleFixture(name: "Shared", packageName: "Shop", swiftFileContent: ["""
		import SafeDI

		\(parts.map { "public protocol Part\($0): Sendable {}" }.joined(separator: "\n"))

		\(type("Cell", holding: parts))

		\(type("Panel", holding: Array(nearestParts)))

		@Instantiable
		public final class Row: Instantiable, Sendable {
		    init(cell: Cell) {
		        self.cell = cell
		    }

		    @Instantiated let cell: Cell
		}

		@Instantiable(generateDependencyTree: true, generateMock: .public)
		public final class Screen: Instantiable, Sendable {
		    init(row: Row, panel: Panel) {
		        self.row = row
		        self.panel = panel
		    }

		    @Instantiated let row: Row
		    @Instantiated let panel: Panel
		}
		"""])
		let screen = isLibraryHeldByBuilder ? (label: "screenBuilder", type: "SendableInstantiator<Screen>") : (label: "screen", type: "Screen")
		let library = ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: ["""
		import SafeDI
		import Shared

		@Instantiable(generateDependencyTree: true, generateMock: .public)
		public final class Window: Instantiable, Sendable {
		    init(\(screen.label): \(screen.type)) {
		        self.\(screen.label) = \(screen.label)
		    }

		    @Instantiated let \(screen.label): \(screen.type)
		}
		"""], dependencies: ["Shared"])
		try await expectSameCodeFromStoredAndComputedPlans(of: [shared, library])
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
		let appFiles = try await expectSameCodeFromStoredAndComputedPlans(of: sides + [app])
		// Each call passes the label its own library's `Widget` receives.
		#expect(appFiles?["App.swift"] == generatedFileHeader + """
		#if canImport(North)
		import North
		#endif
		#if canImport(NorthParts)
		import NorthParts
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(South)
		import South
		#endif
		#if canImport(SouthParts)
		import SouthParts
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            northEntryBuilder: NorthEntry.SafeDIOverrides = .init(),
		            southEntryBuilder: SouthEntry.SafeDIOverrides = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                northEntryBuilder: northEntryBuilder,
		                southEntryBuilder: southEntryBuilder
		            )
		        }

		        var northEntryBuilder: NorthEntry.SafeDIOverrides { __safeDI_storage.northEntryBuilder }
		        var southEntryBuilder: SouthEntry.SafeDIOverrides { __safeDI_storage.southEntryBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                northEntryBuilder: NorthEntry.SafeDIOverrides,
		                southEntryBuilder: SouthEntry.SafeDIOverrides
		            ) {
		                self.northEntryBuilder = northEntryBuilder
		                self.southEntryBuilder = southEntryBuilder
		            }

		            let northEntryBuilder: NorthEntry.SafeDIOverrides
		            let southEntryBuilder: SouthEntry.SafeDIOverrides
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_northEntryBuilder(northName: String, safeDIOverrides: NorthEntry.SafeDIOverrides) -> NorthEntry {
		            _ = NorthEntry.__safeDI_NorthEntry_mock_A3412990EA6C86CE.self // If this line does not compile, compile the code SafeDI generates for module North into North: under Bazel, add North’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return NorthEntry.__safeDI_mock(northName: northName, safeDIOverrides: safeDIOverrides)
		        }
		        let northEntryBuilder = Instantiator<NorthEntry> {
		            __safeDI_northEntryBuilder(northName: $0, safeDIOverrides: safeDIOverrides.northEntryBuilder)
		        }
		        func __safeDI_southEntryBuilder(southName: String, safeDIOverrides: SouthEntry.SafeDIOverrides) -> SouthEntry {
		            _ = SouthEntry.__safeDI_SouthEntry_mock_ECA50ED060B513A0.self // If this line does not compile, compile the code SafeDI generates for module South into South: under Bazel, add South’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return SouthEntry.__safeDI_mock(southName: southName, safeDIOverrides: safeDIOverrides)
		        }
		        let southEntryBuilder = Instantiator<SouthEntry> {
		            __safeDI_southEntryBuilder(southName: $0, safeDIOverrides: safeDIOverrides.southEntryBuilder)
		        }
		        return Screen(northEntryBuilder: northEntryBuilder, southEntryBuilder: southEntryBuilder)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsErrorOfPlan_whenModuleBeneathWithoutPluginDeclaresPublicMockThatCannotBeGenerated() async {
		// SafeDI's plugin does not run for `Library`, so nothing reports there that the mock of `Screen` binds `gizmo` twice.
		// `App`, which calls that mock, computes its plan and reports the error computing it threw.
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Library"]!["Screen.swift"]):10:5: error: SafeDI cannot generate the public mock of `Screen`: the mock builds `gizmo: Gizmo`, which `Screen` instantiates, with a builder `mock()` is passed, and `Settings` receives `gizmo: Widget` with the same label, so the mock holds two values labeled `gizmo` and cannot hand `gizmo` to the builder `mock()` is passed. Declare `gizmo: Gizmo` on `Screen` under another label to fix.
			\(fixtures["Library"]!["Settings.swift"]):9:5: note: `gizmo: Widget` is received here
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Library", packageName: "library", swiftFileContentByFilePath: [
						"Screen.swift": """
						import SafeDI

						@Instantiable(generateMock: .public)
						public final class Screen: Instantiable {
						    init(settingsBuilder: Instantiator<Settings>, gizmo: Gizmo) {
						        self.settingsBuilder = settingsBuilder
						        self.gizmo = gizmo
						    }

						    @Instantiated let gizmo: Gizmo
						    @Received let settingsBuilder: Instantiator<Settings>
						}

						public final class Gizmo: Instantiable {}

						public final class Widget: Instantiable {}
						""",
						"Settings.swift": """
						import SafeDI

						@Instantiable
						public final class Settings: Instantiable {
						    public init(gizmo: Widget) {
						        self.gizmo = gizmo
						    }

						    @Received let gizmo: Widget
						}
						""",
					], runsSafeDI: false),
					ModuleFixture(name: "App", packageName: "library", swiftFileContentByFilePath: ["Root.swift": """
					import Library
					import SafeDI

					@Instantiable(generateMock: true)
					public final class Root: Instantiable {
					    public init(screen: Screen) {
					        self.screen = screen
					    }

					    @Instantiated let screen: Screen
					}
					"""], dependencies: ["Library"]),
				],
				integration: .swiftPackagePlugin,
				filesToDelete: &filesToDelete,
			)
		}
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
		try await workOfOtherModulesGenerators(by: moduleName, of: modules, step: .makingRecordFactsStoreOfARun)
	}

	/// What `step` counted in the generators the run of `moduleName` made over other modules' declarations, under the SwiftPM
	/// plugin.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func workOfOtherModulesGenerators(by moduleName: String, of modules: [ModuleFixture], step: GenerationWork.Step) async throws -> Int {
		let count = GenerationWorkCount(of: [step])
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
	/// module info or computes them, and returns the generated files of the last of them, by name.
	@discardableResult
	private mutating func expectSameCodeFromStoredAndComputedPlans(of modules: [ModuleFixture], sourceLocation: SourceLocation = #_sourceLocation) async throws -> [String: String]? {
		let stored = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let computed = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, discardsStoredSeamSignatures: true, filesToDelete: &filesToDelete)
		for moduleName in stored.moduleNames {
			#expect(computed.modules[moduleName]?.generatedFiles == stored.modules[moduleName]?.generatedFiles, "\(moduleName) generates other code from stored plans", sourceLocation: sourceLocation)
		}
		return modules.last.flatMap { computed.modules[$0.name]?.generatedFiles }
	}
}
