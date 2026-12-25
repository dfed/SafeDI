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
	mutating func generate_reportsPlaceThenFillsIt_whenLibrarysFileSaysItsOwnTreeFillsIt() async throws {
		let library = try await executeSafeDIToolMultiModuleTest(modules: [Self.library], integration: .moduleInfo, filesToDelete: &filesToDelete)
		let module = try #require(library.modules["Lib"])
		let file = try #require(module.moduleInfoFile)
		let path = try #require(module.moduleInfoOutputPath)
		let expected = try await Self.generatedCode(readingLibraryAt: path, filesToDelete: &filesToDelete)

		let compiled = try await executeSafeDIToolMultiModuleTest(modules: [Self.library, Self.app], integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(compiled.modules["App"]?.generatedFiles.values.sorted() == expected?.values.sorted())

		try ModuleInfoFile(module: file.module, moduleName: "Lib", seamSignatures: file.seamSignatures.decoded.map(Self.listingPlacesAsFilled), view: file.view)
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

	/// The tool can't follow the way to an only-if-available place through a module that the app doesn't list, as a Bazel or
	/// Tuist project may leave one out: the app builds with an empty place.
	@Test(arguments: UnlistedModule.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceNil_whenAppDoesNotListModuleOnTheWayToOnlyIfAvailablePlace(unlisted: UnlistedModule) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: unlisted.modules(isListed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == unlisted.code(handing: "nil"))
	}

	@Test(arguments: UnlistedModule.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenAppListsEveryModuleOnTheWayToOnlyIfAvailablePlace(unlisted: UnlistedModule) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: unlisted.modules(isListed: true), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == unlisted.code(handing: "DefaultUserService()"))
	}

	// MARK: Fixtures

	/// Which module on the way to `userService` the app may leave out of its list.
	enum UnlistedModule: CaseIterable {
		/// The one of the plain type that holds the place, which the library type `Service` builds.
		case ofOwner
		/// The one of the library type that holds the place, which the library type `Shell` builds.
		case ofLibraryType

		/// The modules of the app, whose list names the module where `isListed`.
		fileprivate func modules(isListed: Bool) -> [ModuleFixture] {
			let place = "@Instantiated(onlyIfAvailable: true) let userService: (any UserService)?"
			let contracts = ModuleFixture(name: "Contracts", packageName: "Shop", swiftFileContent: ["public protocol UserService: AnyObject {}"])
			let fill = "import Contracts\n\n" + seamFixtureType(named: "DefaultUserService", isFinalClass: true, declarations: [], conformances: ", UserService")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [UserService.self])\n")
			return switch self {
			case .ofOwner:
				[
					contracts,
					ModuleFixture(name: "Deep", packageName: "Shop", swiftFileContent: ["import Contracts\n\n" + seamFixtureType(named: "Profile", isFinalClass: true, declarations: [place])], dependencies: ["Contracts"]),
					ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["import Deep\n\n" + seamFixtureType(named: "Service", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let profile: Profile"])], dependencies: ["Deep"]),
					ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
						fill,
						"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let service: Service"]),
					], dependencies: ["Contracts", "Feature"] + (isListed ? ["Deep"] : [])),
				]
			case .ofLibraryType:
				[
					contracts,
					ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["import Contracts\n\n" + seamFixtureType(named: "Service", isSeam: true, isFinalClass: true, declarations: [place])], dependencies: ["Contracts"]),
					ModuleFixture(name: "Mid", packageName: "Shop", swiftFileContent: ["import Feature\n\n" + seamFixtureType(named: "Shell", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let service: Service"])], dependencies: ["Feature"]),
					ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
						fill,
						"import Mid\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let shell: Shell"]),
					], dependencies: ["Contracts", "Mid"] + (isListed ? ["Feature"] : [])),
				]
			}
		}

		/// The app's code, whose place gets `value`.
		fileprivate func code(handing value: String) -> String {
			switch self {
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
				        func __safeDI_userServiceOptionalBuilder() -> Service.__safeDI_UserServiceOptionalCarrier<(any UserService)?> {
				            .init(profile: __safeDI_profile())
				        }
				        func __safeDI_profile() -> Service.__safeDI_UserServiceOptionalCarrier_Profile<(any UserService)?> {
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
				        func __safeDI_userServiceOptionalBuilder() -> Shell.__safeDI_UserServiceOptionalCarrier<(any UserService)?> {
				            .init(service: __safeDI_service())
				        }
				        func __safeDI_service() -> Service.__safeDI_UserServiceOptionalCarrier<(any UserService)?> {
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

	/// `stored` with every place listed as one that the library's own tree fills, though its builder still takes it.
	private static func listingPlacesAsFilled(_ stored: StoredSeamSignature) -> StoredSeamSignature {
		StoredSeamSignature(seamType: stored.seamType, signature: stored.signature.map { signature in
			SeamSignature(
				seamType: signature.seamType,
				parameters: signature.parameters,
				tiers: signature.tiers,
				noTierParameters: signature.noTierParameters,
				levelsRecord: LevelsRecord(
					builders: signature.levelsRecord.builders,
					levels: signature.levelsRecord.levels.map { level in
						LevelsRecord.Level(
							key: level.key,
							moduleName: level.moduleName,
							typeName: level.typeName,
							rootTypeName: level.rootTypeName,
							builderLabel: level.builderLabel,
							takesValuesPositionally: level.takesValuesPositionally,
							labelsWithheld: level.labelsWithheld,
							members: level.members.map { member in
								LevelsRecord.Member(name: member.name, property: member.property, kind: .place(nil), values: member.values, memberValuesTypeName: member.memberValuesTypeName)
							},
						)
					},
					librariesCalled: signature.levelsRecord.librariesCalled,
					librariesBeneath: signature.levelsRecord.librariesBeneath,
				),
				typesDeclaredEscaping: signature.typesDeclaredEscaping,
			)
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
