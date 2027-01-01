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

/// A place a library's file lists that the app's code hands `nil`, or would, though the app declares a type for it.
struct SafeDIToolSeamPlaceWithoutFillTests: ~Copyable {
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
	mutating func generate_reportsPlaceThenFillsIt_whenLibrarysFileListsItsCaseAtAnotherSite() async throws {
		let library = try await executeSafeDIToolMultiModuleTest(modules: [Self.library], integration: .moduleInfo, filesToDelete: &filesToDelete)
		let module = try #require(library.modules["Lib"])
		let file = try #require(module.moduleInfoFile)
		let path = try #require(module.moduleInfoOutputPath)
		let expected = try await Self.generatedCode(readingLibraryAt: path, filesToDelete: &filesToDelete)

		let compiled = try await executeSafeDIToolMultiModuleTest(modules: [Self.library, Self.app], integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(compiled.modules["App"]?.generatedFiles.values.sorted() == expected?.values.sorted())

		try ModuleInfoFile(module: file.module, moduleName: "Lib", seamSignatures: file.seamSignatures.decoded.map(Self.listingPlacesAtAnotherSite), view: file.view)
			.moduleInfoData
			.write(to: URL(fileURLWithPath: path))

		// The run that reads the file throws, so `generate` runs again computing the library's signature itself. The harness
		// records what the first run threw.
		// A type's position isn't part of its module's file, so the error names the file alone.
		let error = "/Shop/Sources/Lib/Screen.swift: error: SafeDI cannot find what this module gives `Screen` for `detail`. Please file an issue with this graph."
		var files = [URL]()
		defer { filesToDelete += files }
		var code: [String: String]?
		try await withKnownIssue("the run that reads the changed file throws") {
			code = try await Self.generatedCode(readingLibraryAt: path, filesToDelete: &files)
		} matching: { issue in
			issue.comments.contains { $0.rawValue.hasSuffix(error) }
		}
		#expect(code == expected)
	}

	/// SafeDI can't follow the way to an only-if-available place through a module that the app doesn't list, as a Tuist project or a custom
	/// build may leave one out. The place would be empty though the app declares a type for it, so the error names the module to list.
	@Test(arguments: UnlistedModule.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatNamesModuleToList_whenAppLeavesOutModuleOnTheWayToOnlyIfAvailablePlace(unlisted: UnlistedModule) async {
		let (owner, moduleName) = unlisted.ownerOfPlace
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { _ in
			"""
			error: SafeDI cannot build `userService: (any UserService)?` of `\(owner)` of module `\(moduleName)` everywhere: on some way to `\(owner)` through a library type of another module, it would be `nil`, although `DefaultUserService` fulfills it. This module doesn’t list module `\(moduleName)`. First list every module beneath this one among its SafeDI dependencies, as a module that declares a root does under Tuist and in a custom build.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: unlisted.modules(isListed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatNamesEveryModuleToList_whenAppLeavesOutTwo() async {
		let modules = UnlistedModule.ofLibraryType.modules(isListed: false).flatMap { module in
			module.name == "Feature" ? [
				ModuleFixture(name: "Users", packageName: "Shop", swiftFileContent: [seamFixtureType(named: "User", isFinalClass: true, declarations: [])]),
				ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContent: module.swiftFileContent, dependencies: module.dependencies + ["Users"]),
			] : [module]
		}
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { _ in
			"""
			error: SafeDI cannot build `userService: (any UserService)?` of `Service` of module `Feature` everywhere: on some way to `Service` through a library type of another module, it would be `nil`, although `DefaultUserService` fulfills it. This module doesn’t list modules `Feature` and `Users`. First list every module beneath this one among its SafeDI dependencies, as a module that declares a root does under Tuist and in a custom build.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Top` can't name the `Tower` of `Yard`, so it may declare one of its own. What the copies in `Top`'s file say of the libraries beneath it
	/// can't be followed through two library types of one name, so the run computes the code of those libraries again, and finds the lost place.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatNamesEveryModuleToList_whenTwoLibrariesDeclareLibraryTypeOfOneName() async {
		var files = [URL]()
		defer { filesToDelete += files }
		// The check of every value stops where the app’s code hands the `Tower` of `Yard` what it made for the one of `Top`, so it warns and reports no
		// error. Swift then refuses the code.
		await withKnownIssue("the check of every value doesn’t see that the app’s code takes one of two library types of one name for the other") {
			await assertThrowsMultiModuleError(inModule: "App", diagnostics: { _ in
				"""
				error: SafeDI cannot build `banner: any Banner` of `Loft` of module `Yard` everywhere: on some way to `Loft` through a library type of another module, it would be `nil`, although `SaleBanner` fulfills it. This module doesn’t list modules `Feature` and `Yard`. First list every module beneath this one among its SafeDI dependencies, as a module that declares a root does under Tuist and in a custom build.
				"""
			}) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.librariesThatEachDeclareTower, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
		}
	}

	/// A module that the app leaves out costs it nothing where no type of the app would fill the place.
	@Test(arguments: UnlistedModule.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceNil_whenAppLeavesOutModuleOnTheWayToPlaceThatNothingFills(unlisted: UnlistedModule) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: unlisted.modules(isListed: false, isFilled: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == unlisted.code(handing: "nil"))
	}

	@Test(arguments: UnlistedModule.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenAppListsEveryModuleOnTheWayToOnlyIfAvailablePlace(unlisted: UnlistedModule) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: unlisted.modules(isListed: true), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == unlisted.code(handing: "DefaultUserService()"))
	}

	/// SafeDI follows the way to a place that nothing fills until it meets a type it can't see, so the work grows with the way.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsTheWayToAPlaceOnce_whenNothingFillsIt() async throws {
		var steps = [Int]()
		for typesOnTheWay in [10, 20, 40] {
			let work = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: UnlistedModule.ofOwner.modules(isListed: false, isFilled: false, typesOnTheWay: typesOnTheWay), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			steps.append(work.recorded.filter { $0.step == .comparingLibraryLevels }.reduce(0) { $0 + $1.elementCount })
		}
		// One of the steps for each level asks whether the level gives a value.
		#expect(steps == [35, 65, 125])
	}

	// MARK: Fixtures

	/// Which module on the way to `userService` the app may leave out of its list.
	enum UnlistedModule: CaseIterable {
		/// The one of the plain type that holds the place, which the library type `Service` builds.
		case ofOwner
		/// The one of the library type that holds the place, which the library type `Shell` builds.
		case ofLibraryType

		/// The type that holds the place, and its module, which the app may leave out.
		fileprivate var ownerOfPlace: (type: String, moduleName: String) {
			switch self {
			case .ofOwner: ("Profile", "Deep")
			case .ofLibraryType: ("Service", "Feature")
			}
		}

		/// The modules of the app, whose list names the module where `isListed`, and which has a type for the place where
		/// `isFilled`. With `typesOnTheWay`, the module of the place's owner holds that many more types, each built by the one before, between the library type and the owner.
		fileprivate func modules(isListed: Bool, isFilled: Bool = true, typesOnTheWay: Int = 0) -> [ModuleFixture] {
			let place = "@Instantiated(onlyIfAvailable: true) let userService: (any UserService)?"
			let contracts = ModuleFixture(name: "Contracts", packageName: "Shop", swiftFileContent: ["public protocol UserService: AnyObject {}"])
			let fills = isFilled ? ["import Contracts\n\n" + seamFixtureType(named: "DefaultUserService", isFinalClass: true, declarations: [], conformances: ", UserService")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [UserService.self])\n")] : []
			return switch self {
			case .ofOwner:
				[
					contracts,
					ModuleFixture(name: "Deep", packageName: "Shop", swiftFileContent: ["import Contracts\n\n" + seamFixtureType(named: "Profile", isFinalClass: true, declarations: [place])] + (0..<typesOnTheWay).map { index in
						seamFixtureType(named: "Link\(index)", isFinalClass: true, declarations: [index + 1 < typesOnTheWay ? "@Instantiated let link\(index + 1): Link\(index + 1)" : "@Instantiated let profile: Profile"])
					}, dependencies: ["Contracts"]),
					ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["import Deep\n\n" + seamFixtureType(named: "Service", isSeam: true, isFinalClass: true, declarations: [typesOnTheWay > 0 ? "@Instantiated let link0: Link0" : "@Instantiated let profile: Profile"])], dependencies: ["Deep"]),
					ModuleFixture(name: "App", packageName: "Other", swiftFileContent: fills + [
						"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let service: Service"]),
					], dependencies: ["Contracts", "Feature"] + (isListed ? ["Deep"] : [])),
				]
			case .ofLibraryType:
				[
					contracts,
					ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["import Contracts\n\n" + seamFixtureType(named: "Service", isSeam: true, isFinalClass: true, declarations: [place])], dependencies: ["Contracts"]),
					ModuleFixture(name: "Mid", packageName: "Shop", swiftFileContent: ["import Feature\n\n" + seamFixtureType(named: "Shell", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let service: Service"])], dependencies: ["Feature"]),
					ModuleFixture(name: "App", packageName: "Other", swiftFileContent: fills + [
						"import Mid\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let shell: Shell"]),
					], dependencies: ["Contracts", "Mid"] + (isListed ? ["Feature"] : [])),
				]
			}
		}

		/// The app's code, whose place gets `value`.
		fileprivate func code(handing value: String) -> String {
			// The function of a level that hands no value leaves out what the level would build.
			let (genericParameters, built) = value == "nil" ? ("<__safeDI_Built>", "__safeDI_Built") : ("", "(any UserService)")
			return switch self {
			case .ofOwner:
				"""
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				#if canImport(Contracts)
				import Contracts
				#endif
				#if canImport(Deep)
				import Deep
				#endif
				#if canImport(Feature)
				import Feature
				#endif

				extension Root {
				    public convenience init() {
				        func __safeDI_userServiceOptionalBuilder\(genericParameters)() -> __safeDI_Feature_Service.__safeDI_UserServiceOptionalCarrier<\(built)?> {
				            .init(profile: __safeDI_profile())
				        }
				        func __safeDI_profile\(genericParameters)() -> __safeDI_Feature_Service.__safeDI_UserServiceOptionalCarrier_Profile<\(built)?> {
				            .init(userService: { \(value) })
				        }
				        func __safeDI_service() -> Service {
				            _ = Service.__safeDI_Service_ED902D8106026B0B.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Service(__safeDI_userServiceOptionalBuilder: __safeDI_userServiceOptionalBuilder())
				        }
				        let service: Service = __safeDI_service()
				        self.init(service: service)
				    }
				}
				"""
			case .ofLibraryType:
				"""
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				#if canImport(Contracts)
				import Contracts
				#endif
				#if canImport(Feature)
				import Feature
				#endif
				#if canImport(Mid)
				import Mid
				#endif

				extension Root {
				    public convenience init() {
				        func __safeDI_userServiceOptionalBuilder\(genericParameters)() -> __safeDI_Mid_Shell.__safeDI_UserServiceOptionalCarrier<\(built)?> {
				            .init(service: __safeDI_service())
				        }
				        func __safeDI_service\(genericParameters)() -> __safeDI_Feature_Service.__safeDI_UserServiceOptionalCarrier<\(built)?> {
				            .init(userService: { \(value) })
				        }
				        func __safeDI_shell() -> Shell {
				            _ = Shell.__safeDI_Shell_76001D6CA4AAC0CD.self // If this line does not compile, compile the code SafeDI generates for module Mid into Mid: under Bazel, add Mid’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
				            return Shell(__safeDI_userServiceOptionalBuilder: __safeDI_userServiceOptionalBuilder())
				        }
				        let shell: Shell = __safeDI_shell()
				        self.init(shell: shell)
				    }
				}
				"""
			}
		}
	}

	private static let library = ModuleFixture(name: "Lib", packageName: "Shop", swiftFileContent: [
		"public protocol Detail: AnyObject {}",
		seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated(onlyIfAvailable: true) let detail: (any Detail)?"]),
	])

	/// The app's `Tower` opens a shop, whose own `Tower` opens lofts with a banner that `Top` makes. The app lists `Top` alone.
	private static var librariesThatEachDeclareTower: [ModuleFixture] {
		[
			ModuleFixture(name: "Kit", packageName: "shop", swiftFileContent: ["public protocol Banner: AnyObject {}"]),
			ModuleFixture(name: "Yard", packageName: "shop", swiftFileContent: ["""
			import Kit
			import SafeDI
			\(seamFixtureType(named: "Tower", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let loftBuilder: Instantiator<Loft>"]))
			\(seamFixtureType(named: "Loft", isFinalClass: true, declarations: ["@Instantiated public let banner: any Banner"]))
			"""], dependencies: ["Kit"]),
			ModuleFixture(name: "Feature", packageName: "shop", swiftFileContent: ["""
			import SafeDI
			import Yard
			\(seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let towerBuilder: Instantiator<Tower>"]))
			"""], dependencies: ["Yard"]),
			ModuleFixture(name: "Top", packageName: "shop", swiftFileContent: ["""
			import Feature
			import Kit
			import SafeDI
			\(seamFixtureType(named: "Tower", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let shop: Shop"]))
			@Instantiable(fulfillingAdditionalTypes: [(any Banner).self])
			public final class SaleBanner: Instantiable, Banner {
			    public init() {}
			}
			"""], dependencies: ["Feature", "Kit"]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: ["""
			import SafeDI
			import Top
			\(seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let tower: Tower"]))
			"""], dependencies: ["Top"]),
		]
	}

	/// `stored` with every case of a place naming a site that the signature holds no place at.
	private static func listingPlacesAtAnotherSite(_ stored: StoredSeamSignature) -> StoredSeamSignature {
		StoredSeamSignature(seamType: stored.seamType, signature: stored.signature.map { signature in
			var signature = signature
			for index in signature.scopeEnums.indices {
				for position in signature.scopeEnums[index].cases.indices {
					signature.scopeEnums[index].cases[position].kind = .place(sites: [SeamSignature.Hole.Site(seamType: stored.seamType, path: [])])
				}
			}
			return signature
		})
	}

	/// An app that builds `Screen` and declares a type for its place.
	private static let app = ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
		"import Lib\n\n" + seamFixtureType(named: "LiveDetail", isFinalClass: true, declarations: [], conformances: ", Detail")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Detail.self])\n"),
		"import Lib\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
	], dependencies: ["Lib"])

	/// The code of `app` with the library's file at `path`. A run that reads one file has no module to compile the code with,
	/// so the test compiles it beside the library in a run of both.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func generatedCode(readingLibraryAt path: String, filesToDelete: inout [URL]) async throws -> [String: String]? {
		try await executeSafeDIToolTest(
			swiftFileContent: app.swiftFileContent,
			dependentModuleInfoPaths: [path],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			skipCompileVerification: true,
		).dependencyTreeFiles
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
