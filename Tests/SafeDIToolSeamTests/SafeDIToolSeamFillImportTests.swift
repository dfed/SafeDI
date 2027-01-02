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

/// The file that fills another module's seam holds a fill for each place and a dispatcher for each scope enum it is
/// handed. A fill names the type it builds, which may be of a module no file of the filling module imports, and a
/// dispatcher names the enums of the seams a hole passes up through, which may be of modules the filling module reads
/// only from beneath it.
struct SafeDIToolSeamFillImportTests: ~Copyable {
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

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_importsModuleOfTypeAFillBuilds_whenFileHoldsFillAndDispatchersAndNoFileReadImportsThatModule(integration: MultiModuleIntegration) async throws {
		// `App` lists `Impl` but none of its files imports it: the fill builds `TrackerImpl` for a property of type
		// `any Tracker`, so the generated file imports `Impl`.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(appDependencies: ["Core", "Impl", "InnerSeamModule", "OuterSeamModule"]),
			integration: integration,
			filesToDelete: &filesToDelete,
		)
		let generatedFiles = try #require(output.modules["App"]?.generatedFiles)
		let fileName = switch integration {
		case .moduleInfo: "App.swift"
		case .swiftPackagePlugin: "Root+SafeDI.swift"
		}
		#expect(generatedFiles == [fileName: generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Impl)
		import Impl
		#endif
		#if canImport(InnerSeamModule)
		import InnerSeamModule
		#endif
		#if canImport(OuterSeamModule)
		import OuterSeamModule
		#endif

		extension Root {
		    public init() {
		        func __safeDI_trackerBuilder() -> __safeDI_OuterSeamModule_OuterSeam.__safeDI_TrackerCarrier<any Tracker> {
		            .init(innerSeam: __safeDI_innerSeam())
		        }
		        func __safeDI_innerSeam() -> __safeDI_InnerSeamModule_InnerSeam.__safeDI_TrackerCarrier<any Tracker> {
		            .init(tracker: { TrackerImpl() })
		        }
		        func __safeDI_outerSeam() -> OuterSeam {
		            _ = OuterSeam.__safeDI_OuterSeam_68061C5C99C8526F.self\(integration.seamCallComment(type: "OuterSeam", declaringModule: "OuterSeamModule"))
		            return OuterSeam(__safeDI_trackerBuilder: __safeDI_trackerBuilder())
		        }
		        let outerSeam: OuterSeam = __safeDI_outerSeam()
		        self.init(outerSeam: outerSeam)
		    }
		}
		"""], "Unexpected output \(generatedFiles)")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_importsModuleOfTypeAFillBuilds_whenSeamsOwnFileFillsInnerSeamAndNoFileReadImportsThatModule(integration: MultiModuleIntegration) async throws {
		// `OuterSeam`'s module lists `Impl`, so `OuterSeam` fills `InnerSeam`'s place itself: its own file holds the fill and
		// the dispatcher, and imports `Impl`, which none of its files does.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Core", packageName: "Base", swiftFileContent: ["public protocol Tracker {}\n"]),
				ModuleFixture(name: "InnerSeamModule", packageName: "Base", swiftFileContent: ["import Core\n\n" + seamFixtureType(named: "InnerSeam", isSeam: true, declarations: ["@Instantiated let tracker: any Tracker"])], dependencies: ["Core"]),
				Self.impl,
				ModuleFixture(name: "OuterSeamModule", packageName: "Base", swiftFileContent: ["import Core\nimport InnerSeamModule\n\n" + seamFixtureType(named: "OuterSeam", isSeam: true, declarations: ["@Instantiated let innerSeam: InnerSeam"])], dependencies: ["Core", "Impl", "InnerSeamModule"]),
			],
			integration: integration,
			filesToDelete: &filesToDelete,
		)
		let generatedFiles = try #require(output.modules["OuterSeamModule"]?.generatedFiles)
		let fileName = switch integration {
		case .moduleInfo: "OuterSeamModule.swift"
		case .swiftPackagePlugin: "OuterSeam+SafeDI.swift"
		}
		#expect(generatedFiles == [fileName: generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Impl)
		import Impl
		#endif
		#if canImport(InnerSeamModule)
		import InnerSeamModule
		#endif

		extension OuterSeam {
		    /// Code you write and code SafeDI generates can both call this initializer.
		    public init() {
		        @inline(never) func __safeDI_trackerBuilder() -> __safeDI_InnerSeamModule_InnerSeam.__safeDI_TrackerCarrier<any Tracker> {
		            .init(tracker: { TrackerImpl() })
		        }
		        @inline(never) func __safeDI_innerSeam() -> InnerSeam {
		            _ = InnerSeam.__safeDI_InnerSeam_AF256D4C74AC7A09.self\(integration.seamCallComment(type: "InnerSeam", declaringModule: "InnerSeamModule"))
		            return InnerSeam(__safeDI_trackerBuilder: __safeDI_trackerBuilder())
		        }
		        let innerSeam: InnerSeam = __safeDI_innerSeam()
		        self.init(innerSeam: innerSeam)
		    }
		}

		extension OuterSeam {
		    public enum __safeDI_OuterSeam_CBF29CE484222325 {}
		}
		"""], "Unexpected output \(generatedFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsAndImportsEveryModuleTheDispatchersAndFillName_whenRootListsOnlyTheOuterSeamsModule() async throws {
		// Under Bazel `App` lists only what it imports. The hole is passed up through `OuterSeam`, so `App`'s dispatchers
		// name `InnerSeam`'s enum and its fill builds `TrackerImpl`: both modules are read from beneath and imported, and
		// `Sub`, which `App` lists but no file of it imports, is not.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(appDependencies: ["Core", "OuterSeamModule", "Sub"]),
			integration: .moduleInfo,
			modulesBeneath: { $0 },
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.moduleInfoFile?.dependencyModuleNames == ["Core", "Impl", "InnerSeamModule", "OuterSeamModule", "Sub"])
		let generatedFiles = try #require(output.modules["App"]?.generatedFiles)
		#expect(generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Impl)
		import Impl
		#endif
		#if canImport(InnerSeamModule)
		import InnerSeamModule
		#endif
		#if canImport(OuterSeamModule)
		import OuterSeamModule
		#endif

		extension Root {
		    public init() {
		        func __safeDI_trackerBuilder() -> __safeDI_OuterSeamModule_OuterSeam.__safeDI_TrackerCarrier<any Tracker> {
		            .init(innerSeam: __safeDI_innerSeam())
		        }
		        func __safeDI_innerSeam() -> __safeDI_InnerSeamModule_InnerSeam.__safeDI_TrackerCarrier<any Tracker> {
		            .init(tracker: { TrackerImpl() })
		        }
		        func __safeDI_outerSeam() -> OuterSeam {
		            _ = OuterSeam.__safeDI_OuterSeam_68061C5C99C8526F.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "OuterSeam", declaringModule: "OuterSeamModule"))
		            return OuterSeam(__safeDI_trackerBuilder: __safeDI_trackerBuilder())
		        }
		        let outerSeam: OuterSeam = __safeDI_outerSeam()
		        self.init(outerSeam: outerSeam)
		    }
		}
		"""], "Unexpected output \(generatedFiles)")
	}

	@Test(arguments: [
		(MultiModuleIntegration.moduleInfo, ["Core", "InnerSeamModule", "OuterSeamModule"]),
		(.swiftPackagePlugin, ["Core", "InnerSeamModule", "OuterSeamModule"]),
		(.swiftPackagePlugin, ["Core", "OuterSeamModule"]),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_importsModuleOfLibraryTypeADispatcherNames_whenNoFileReadImportsThatModule(integration: MultiModuleIntegration, appDependencies: [String]) async throws {
		// `OuterSeam` holds `InnerSeam` as `any Plotter`, by its name, so not even `OuterSeamModule` imports the module of it.
		// `App`'s dispatcher names `InnerSeam`'s level, so the generated file imports `InnerSeamModule`.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modulesOfSeamHeldByName(appDependencies: appDependencies, appImports: ["Core", "OuterSeamModule"]),
			integration: integration,
			filesToDelete: &filesToDelete,
		)
		let generatedFiles = try #require(output.modules["App"]?.generatedFiles)
		#expect(generatedFiles == [Self.fileName(integration: integration): generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(InnerSeamModule)
		import InnerSeamModule
		#endif
		#if canImport(OuterSeamModule)
		import OuterSeamModule
		#endif

		extension Root {
		    public init() {
		        func __safeDI_trackerBuilder() -> __safeDI_OuterSeamModule_OuterSeam.__safeDI_TrackerCarrier<any Tracker> {
		            .init(plotter: __safeDI_plotter())
		        }
		        func __safeDI_plotter() -> __safeDI_InnerSeamModule_InnerSeam.__safeDI_TrackerCarrier<any Tracker> {
		            .init(tracker: { AppTracker() })
		        }
		        func __safeDI_outerSeam() -> OuterSeam {
		            _ = OuterSeam.__safeDI_OuterSeam_552E611EDDDAD8A3.self\(integration.seamCallComment(type: "OuterSeam", declaringModule: "OuterSeamModule"))
		            return OuterSeam(__safeDI_trackerBuilder: __safeDI_trackerBuilder())
		        }
		        let outerSeam: OuterSeam = __safeDI_outerSeam()
		        self.init(outerSeam: outerSeam)
		    }
		}
		"""], "Unexpected output \(generatedFiles)")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_importsModuleOfLibraryTypeADispatcherNames_whenFileReadImportsOnlyThatTypeByItself(integration: MultiModuleIntegration) async throws {
		// An import of `InnerSeam` by itself doesn’t bring in the type alias that the dispatcher names it through.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modulesOfSeamHeldByName(appDependencies: ["Core", "InnerSeamModule", "OuterSeamModule"], appImports: ["Core", "struct InnerSeamModule.InnerSeam", "OuterSeamModule"]),
			integration: integration,
			filesToDelete: &filesToDelete,
		)
		let generatedFiles = try #require(output.modules["App"]?.generatedFiles)
		#expect(generatedFiles == [Self.fileName(integration: integration): generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(InnerSeamModule)
		import InnerSeamModule
		#endif
		#if canImport(InnerSeamModule)
		import struct InnerSeamModule.InnerSeam
		#endif
		#if canImport(OuterSeamModule)
		import OuterSeamModule
		#endif

		extension Root {
		    public init() {
		        func __safeDI_trackerBuilder() -> __safeDI_OuterSeamModule_OuterSeam.__safeDI_TrackerCarrier<any Tracker> {
		            .init(plotter: __safeDI_plotter())
		        }
		        func __safeDI_plotter() -> __safeDI_InnerSeamModule_InnerSeam.__safeDI_TrackerCarrier<any Tracker> {
		            .init(tracker: { AppTracker() })
		        }
		        func __safeDI_outerSeam() -> OuterSeam {
		            _ = OuterSeam.__safeDI_OuterSeam_552E611EDDDAD8A3.self\(integration.seamCallComment(type: "OuterSeam", declaringModule: "OuterSeamModule"))
		            return OuterSeam(__safeDI_trackerBuilder: __safeDI_trackerBuilder())
		        }
		        let outerSeam: OuterSeam = __safeDI_outerSeam()
		        self.init(outerSeam: outerSeam)
		    }
		}
		"""], "Unexpected output \(generatedFiles)")
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_importsModuleOfLibraryTypeADispatcherNames_whenTypeInExtensionHasNoAliasAndNoFileReadImportsThatModule(integration: MultiModuleIntegration) async throws {
		// `InnerSeam` stands in an extension of `Core`’s `Plans`, where SafeDI declares no type alias for it, so the dispatcher names it as
		// `Plans.InnerSeam`, which only an import of the extension’s module makes visible.
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modulesOfSeamHeldByName(appDependencies: ["Core", "InnerSeamModule", "OuterSeamModule"], appImports: ["Core", "OuterSeamModule"], innerSeamIsInExtension: true),
			integration: integration,
			filesToDelete: &filesToDelete,
		)
		let generatedFiles = try #require(output.modules["App"]?.generatedFiles)
		#expect(generatedFiles == [Self.fileName(integration: integration): generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(InnerSeamModule)
		import InnerSeamModule
		#endif
		#if canImport(OuterSeamModule)
		import OuterSeamModule
		#endif

		extension Root {
		    public init() {
		        func __safeDI_trackerBuilder() -> __safeDI_OuterSeamModule_OuterSeam.__safeDI_TrackerCarrier<any Tracker> {
		            .init(plotter: __safeDI_plotter())
		        }
		        func __safeDI_plotter() -> Plans.InnerSeam.__safeDI_TrackerCarrier<any Tracker> {
		            .init(tracker: { AppTracker() })
		        }
		        func __safeDI_outerSeam() -> OuterSeam {
		            _ = OuterSeam.__safeDI_OuterSeam_DFA82A741730A187.self\(integration.seamCallComment(type: "OuterSeam", declaringModule: "OuterSeamModule"))
		            return OuterSeam(__safeDI_trackerBuilder: __safeDI_trackerBuilder())
		        }
		        let outerSeam: OuterSeam = __safeDI_outerSeam()
		        self.init(outerSeam: outerSeam)
		    }
		}
		"""], "Unexpected output \(generatedFiles)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `InnerSeam` holds a hole of `any Tracker`, which `OuterSeam` passes up to `App`'s root. `Impl` declares
	/// `TrackerImpl`, and `Sub` imports `Impl`; no file of `App` imports `Impl` or `InnerSeamModule`.
	private static func modules(appDependencies: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Core", packageName: "Base", swiftFileContent: ["public protocol Tracker {}\n"]),
			ModuleFixture(name: "InnerSeamModule", packageName: "Base", swiftFileContent: ["import Core\n\n" + seamFixtureType(named: "InnerSeam", isSeam: true, declarations: ["@Instantiated let tracker: any Tracker"])], dependencies: ["Core"]),
			ModuleFixture(name: "OuterSeamModule", packageName: "Base", swiftFileContent: ["import InnerSeamModule\n\n" + seamFixtureType(named: "OuterSeam", isSeam: true, declarations: ["@Instantiated let innerSeam: InnerSeam"])], dependencies: ["InnerSeamModule"]),
			impl,
			ModuleFixture(name: "Sub", packageName: "Base", swiftFileContent: ["import Impl\n\n" + seamFixtureType(named: "SubThing", declarations: [])], dependencies: ["Impl"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: ["import Core\nimport OuterSeamModule\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let outerSeam: OuterSeam"])], dependencies: appDependencies),
		]
	}

	/// `OuterSeam` holds `InnerSeam` by its name as `any Plotter`, and no file of `OuterSeamModule` imports `InnerSeamModule`.
	/// `InnerSeam` stands in an extension of `Core`’s `Plans` where `innerSeamIsInExtension`.
	/// `App`, whose file spells `appImports`, fills the hole of `any Tracker` that `InnerSeam` holds.
	private static func modulesOfSeamHeldByName(appDependencies: [String], appImports: [String], innerSeamIsInExtension: Bool = false) -> [ModuleFixture] {
		let innerSeam = seamFixtureType(named: "InnerSeam", isSeam: true, declarations: ["@Instantiated let tracker: any Tracker"], conformances: ", Plotter")
		return [
			ModuleFixture(name: "Core", packageName: "Base", swiftFileContent: ["public enum Plans {}\npublic protocol Plotter {}\npublic protocol Tracker {}\n"]),
			ModuleFixture(name: "InnerSeamModule", packageName: "Base", swiftFileContent: ["import Core\n\n" + (innerSeamIsInExtension ? "extension Plans {\n" + innerSeam + "}\n" : innerSeam)], dependencies: ["Core"]),
			ModuleFixture(name: "OuterSeamModule", packageName: "Base", swiftFileContent: ["import Core\n\n" + seamFixtureType(named: "OuterSeam", isSeam: true, declarations: ["@Instantiated(fulfilledByType: \"\(innerSeamIsInExtension ? "Plans." : "")InnerSeam\") let plotter: any Plotter"])], dependencies: ["Core", "InnerSeamModule"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
				appImports.map { "import \($0)\n" }.joined() + "\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let outerSeam: OuterSeam"]) + """


				@Instantiable(fulfillingAdditionalTypes: [Tracker.self])
				public struct AppTracker: Instantiable, Tracker {
				    public init() {}
				}
				""",
			], dependencies: appDependencies),
		]
	}

	/// The name of the file generated for `App`’s only root.
	private static func fileName(integration: MultiModuleIntegration) -> String {
		switch integration {
		case .moduleInfo: "App.swift"
		case .swiftPackagePlugin: "Root+SafeDI.swift"
		}
	}

	/// `TrackerImpl`, which fulfills `Tracker`.
	private static let impl = ModuleFixture(name: "Impl", packageName: "Base", swiftFileContent: ["""
	import Core

	@Instantiable(fulfillingAdditionalTypes: [Tracker.self])
	public struct TrackerImpl: Instantiable, Tracker {
	    public init() {}
	}
	"""], dependencies: ["Core"])
}
