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

/// Loops in the tree a library type builds in its own module, where the loop goes through another library or through
/// builders its types receive from one another. The app around each is right: what is wrong is in the library type’s own
/// initializer, which the module's facts don't write yet.
struct SafeDIToolSeamOwnTreeLoopTests: ~Copyable {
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

	@Test(arguments: LoopShape.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesCompilingCode_whenLibraryTypesOwnTreeHoldsALoop(shape: LoopShape) async throws {
		guard compileVerificationIsEnabled else { return }
		var files = [URL]()
		defer { filesToDelete += files }
		try await withKnownIssue("A library type’s own tree is not written from the module’s facts yet, and names a loop’s builders and wrappers where they are not in scope.") {
			_ = try await executeSafeDIToolMultiModuleTest(modules: shape.modules, integration: .moduleInfo, filesToDelete: &files)
		} matching: { issue in
			issue.comments.contains { comment in
				comment.rawValue.hasPrefix("Generated code failed to compile")
					&& ["in scope", "before it is declared", "before its declaration"].contains { comment.rawValue.contains($0) }
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsInlineValues_whenLibraryTypesFillCallsLibraryAgainWhosePlaceTheAppFills() async throws {
		// `Top`, a library type of `Middle`, builds `Stage`, a library type of `Loops`, and fills its `hole` with `Fill`,
		// which builds `Stage` again. The app declares the type of `gone`, which every `Stage` reads if it is available.
		let modules = [
			LoopShape.loops,
			LoopShape.module("Middle", [
				LoopShape.type("Top", isSeam: true, ["@Instantiated public let stageBuilder: Instantiator<Stage>"]),
				LoopShape.fill("Fill", of: "Hole", ["@Instantiated public let stageBuilder: Instantiator<Stage>"]),
			], importing: ["Loops"]),
			LoopShape.appDeclaringGone,
		]
		guard compileVerificationIsEnabled else { return }
		try await withKnownIssue("`Top`’s own tree hands `nil` to every `Stage` its fill builds.") {
			try await expectSeamBuildsInlineValues(modules, probe: DifferentialValueProbe("Root()"))
		} matching: { issue in
			issue.comments.contains { comment in
				comment.rawValue.hasPrefix("The feature path builds other values than the known-right path for probe `Root()`") && comment.rawValue.contains("> gone:")
					// The builder that would hand the value is bound, and nothing reads it.
					|| comment.rawValue.hasPrefix("Generated code compiled with a warning.") && comment.rawValue.contains("'__safeDI_goneOptionalBuilder_stageBuilder_passedUp' was never used")
			}
		}
	}

	// MARK: Fixtures

	enum LoopShape: CaseIterable {
		/// A type a builder and a lazy wrapper of the library type both build, whose tree another library's place closes.
		case lazyLoopMate
		/// A loop two builders deep, which the other library's place closes.
		case placeClosesLoopOfBuilders
		/// A fill that builds the library type it fills in a `Sendable` builder, beside a plain builder of the same type.
		case plainAndSendableBuilders
		/// Two types of a loop that receive each other's `Sendable` builders.
		case buildersReceivedInLoop
		/// A loop entered at a value and at a builder, with a place the app fills.
		case loopEnteredTwice

		var modules: [ModuleFixture] {
			switch self {
			case .lazyLoopMate:
				[
					Self.module("Feature", [
						Self.placeProtocol("Service"),
						Self.placeProtocol("Helper"),
						Self.type("Screen", isSeam: true, [
							"@Instantiated(fulfilledByType: \"Ledger\") public let serviceBuilder: SendableErasedInstantiator<(), any Service>",
							"@Received(onlyIfAvailable: true) public let service: SendableLazilyInstantiated<any Service>?",
							"@Instantiated(fulfilledByType: \"DefaultHelper\") public let helperBuilder: ErasedInstantiator<(), any Helper>",
						]),
					]),
					Self.module("App", [
						Self.fill("DefaultHelper", of: "Helper", ["@Instantiated public let helperBuilder: Instantiator<DefaultHelper>"]),
						Self.type("Cache", isSeam: true, ["@Instantiated(fulfilledByType: \"Ledger\") public let service: SendableLazilyInstantiated<any Service>"]),
						Self.fill("Ledger", of: "Service", ["@Instantiated public let screenBuilder: Instantiator<Screen>"]),
					], importing: ["Feature"]),
				]
			case .placeClosesLoopOfBuilders:
				[
					Self.module("Feature", [
						Self.placeProtocol("Service"),
						Self.placeProtocol("Helper"),
						Self.type("Screen", isSeam: true, ["@Instantiated public let service: any Service", "@Instantiated public let helper: any Helper"]),
					]),
					Self.module("App", [
						Self.fill("DefaultService", of: "Service", []),
						Self.type("Feed", isSeam: true, ["@Instantiated public let storeBuilder: Instantiator<Store>"]),
						Self.type("Client", ["@Instantiated public let otherScreenBuilder: Instantiator<Screen>"]),
						Self.type("Store", ["@Instantiated public let clientBuilder: Instantiator<Client>"]),
					], importing: ["Feature"]),
				]
			case .plainAndSendableBuilders:
				[
					Self.module("Feature", [
						Self.placeProtocol("Service"),
						Self.placeProtocol("Helper"),
						Self.type("Screen", isSeam: true, [
							"@Instantiated(onlyIfAvailable: true) public let service: (any Service)?",
							"@Instantiated(fulfilledByType: \"Vault\") public let helperBuilder: ErasedInstantiator<(), any Helper>",
						]),
					]),
					Self.module("App", [
						Self.type("Feed", isSeam: true, ["@Instantiated public let vaultBuilder: Instantiator<Vault>", "@Instantiated public let otherScreenBuilder: Instantiator<Screen>"]),
						Self.fill("Vault", of: "Helper", ["@Instantiated public let screenBuilder: SendableInstantiator<Screen>"]),
					], importing: ["Feature"]),
				]
			case .buildersReceivedInLoop:
				[
					Self.module("App", [
						Self.type("Feed", isSeam: true, ["@Instantiated public let router: Router"]),
						Self.type("Router", ["@Instantiated public let client: Client", "@Instantiated public let routerBuilder: Instantiator<Router>"]),
						Self.type("Client", ["@Instantiated public let cache: Cache", "@Instantiated public let model: Model"]),
						Self.type("Model", ["@Instantiated public let storeBuilder: SendableInstantiator<Store>", "@Instantiated public let imagesBuilder: SendableInstantiator<Images>"]),
						Self.type("Store", ["@Received public let cache: Cache", "@Received public let imagesBuilder: SendableInstantiator<Images>", "@Instantiated public let model: Model"]),
						Self.type("Cache", ["@Instantiated public let routerBuilder: Instantiator<Router>"]),
						Self.type("Images", ["@Received public let storeBuilder: SendableInstantiator<Store>"]),
					]),
				]
			case .loopEnteredTwice:
				[
					Self.loops,
					Self.module("Middle", [
						Self.type("Top", isSeam: true, ["@Instantiated public let stage: Stage", "@Instantiated public let fillBuilder: Instantiator<Fill>"]),
						Self.fill("Fill", of: "Hole", ["@Instantiated public let stageBuilder: Instantiator<Stage>"]),
					], importing: ["Loops"]),
					Self.appDeclaringGone,
				]
			}
		}

		static let loops = module("Loops", [
			Self.placeProtocol("Hole"),
			Self.placeProtocol("Gone"),
			Self.type("Stage", isSeam: true, ["@Instantiated(onlyIfAvailable: true) public let gone: (any Gone)?", "@Instantiated(fulfilledByType: \"Fill\") public let hole: any Hole"]),
		])

		static let appDeclaringGone = module("App", [
			Self.fill("DefaultGone", of: "Gone", []),
			root(["@Instantiated public let top: Top"]),
		], importing: ["Loops", "Middle"])

		fileprivate static func placeProtocol(_ name: String) -> String {
			"public protocol \(name): AnyObject, Sendable {}"
		}

		fileprivate static func type(_ name: String, isSeam: Bool = false, _ declarations: [String] = []) -> String {
			seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: declarations, conformances: ", @unchecked Sendable")
		}

		fileprivate static func root(_ declarations: [String]) -> String {
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: declarations, conformances: ", @unchecked Sendable")
		}

		fileprivate static func fill(_ name: String, of fulfilled: String, _ declarations: [String]) -> String {
			LibraryAppType(name, .fulfilling(fulfilled), declarations).source(reversed: false, isInOneModule: false, isSendable: true)
		}

		fileprivate static func module(_ name: String, _ types: [String], importing dependencies: [String] = []) -> ModuleFixture {
			let imports = dependencies.map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { imports.isEmpty ? $0 : "\(imports)\n\($0)" }, dependencies: dependencies)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `modules` to generate and compile in every module, and their seam build to construct the values that `probe`
	/// describes as the same modules do with no type a seam, which their root builds inline.
	private mutating func expectSeamBuildsInlineValues(_ modules: [ModuleFixture], probe: DifferentialValueProbe, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		guard compileVerificationIsEnabled else { return }
		let inlineModules = modules.map { ModuleFixture(name: $0.name, packageName: $0.packageName, swiftFileContent: inlineFixture($0.swiftFileContent), dependencies: $0.dependencies) }
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [probe],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
