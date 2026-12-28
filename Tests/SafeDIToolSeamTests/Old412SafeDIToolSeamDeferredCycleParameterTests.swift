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

/// A hole's site inside the builder function a lazy cycle closes on, in the tree of a seam that defers a pass-through
/// of a label that function takes as a cycle parameter: the level of the site's type, which every build of the type
/// builds in that function, carries the function's parameter, by value, as inline's site reads it, never the seam's memo
/// of the pass-through, which the parameter hides, nor the value of the chain the first build reports.
struct Old412SafeDIToolSeamDeferredCycleParameterTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Fixtures

	/// How the cycle in `Hub`'s tree closes on the function that builds `A`.
	private enum Cycle {
		/// `Hub` and `B` each instantiate `aBuilder: Instantiator<A>`.
		case instantiator
		/// `Hub` and `B` each instantiate `a: LazilyInstantiated<A>`.
		case lazilyInstantiated
		/// `Hub` and `B` each instantiate `aBuilder: SendableInstantiator<A>`, and `A` instantiates
		/// `bBuilder: SendableInstantiator<B>`, so the function that builds `A`, and the site inside it, are `@Sendable`.
		case sendableInstantiator

		var openerAndCloser: String {
			switch self {
			case .instantiator: "@Instantiated let aBuilder: Instantiator<A>"
			case .lazilyInstantiated: "@Instantiated let a: LazilyInstantiated<A>"
			case .sendableInstantiator: "@Instantiated let aBuilder: SendableInstantiator<A>"
			}
		}

		var bBuilder: String {
			switch self {
			case .instantiator, .lazilyInstantiated: "@Instantiated let bBuilder: Instantiator<B>"
			case .sendableInstantiator: "@Instantiated let bBuilder: SendableInstantiator<B>"
			}
		}

		/// A probe that builds `B` with a `Tag` of its own, and so the `A` that `B` builds again.
		var probe: DifferentialValueProbe {
			switch self {
			case .instantiator, .sendableInstantiator: DifferentialValueProbe("Root().hub.aBuilder.instantiate().bBuilder.instantiate(Tag())")
			case .lazilyInstantiated: DifferentialValueProbe("Root().hub.a.instance.bBuilder.instantiate(Tag())")
			}
		}
	}

	/// `Feature`, where the seam `Hub` builds `A` behind `cycle`'s opener; `A` builds `TagReader`, which receives `tag` as
	/// `readerReceive` declares it, `api: any Api`, a hole only `App` can fill, and `B`, which forwards `tag` and builds `A`
	/// again behind `cycle`'s closer. `App`, in another package unless `appPackageName` says otherwise, declares `LiveApi`,
	/// which fulfills `Api` with `liveApiDeclarations`, and `Root`, which instantiates `tag` as `rootTag` and `hub`. Every
	/// type is spelled at `access`; `Tag` and `Root` are classes with creation stamps.
	private static func modules(
		cycle: Cycle = .instantiator,
		readerReceive: String = "@Received let tag: Tag",
		liveApiDeclarations: [String] = [],
		rootTag: String = "Tag",
		hubArguments: String = "generateDependencyTree: true",
		access: String = "public",
		appPackageName: String = "Other",
	) -> [ModuleFixture] {
		let stamp = DifferentialValueCreationStamp.property(counterNamed: "Counter")
		let tagConformances = cycle == .sendableInstantiator ? ", Sendable" : ""
		let tag = """
		@Instantiable
		public final class Tag: Instantiable\(tagConformances) {
		    public init() {}

		    \(stamp)
		}
		"""
		let feature = [
			DifferentialValueCreationStamp.counterDeclaration(named: "Counter"),
			"public protocol Api {}",
			tag,
			seamFixtureType(named: "TagReader", declarations: [readerReceive]),
			seamFixtureType(named: "A", declarations: ["@Instantiated let reader: TagReader", "@Instantiated let api: any Api", cycle.bBuilder]),
			seamFixtureType(named: "B", declarations: ["@Forwarded let tag: Tag", cycle.openerAndCloser]),
			seamFixtureType(named: "Hub", declarations: [cycle.openerAndCloser])
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(\(hubArguments))\n"),
		]
		let liveApi = seamFixtureType(named: "LiveApi", declarations: liveApiDeclarations, conformances: ", Api")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n")
		let root = seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let tag: \(rootTag)", "@Instantiated let hub: Hub"])
			.replacingOccurrences(of: "public final class Root: Instantiable {\n", with: "public final class Root: Instantiable {\n    \(stamp)\n\n")
		func spelled(_ files: [String]) -> [String] {
			files.map { $0.replacingOccurrences(of: "public ", with: "\(access) ") }
		}
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: spelled(feature)),
			ModuleFixture(name: "App", packageName: appPackageName, swiftFileContent: spelled([liveApi, root]).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// `modules` with `Hub` built inline, as a type that is not a seam.
	private static func inlineModules(_ modules: [ModuleFixture]) -> [ModuleFixture] {
		modules.map { module in
			ModuleFixture(
				name: module.name,
				packageName: module.packageName,
				swiftFileContent: module.swiftFileContent.map { $0.replacingOccurrences(of: "generateDependencyTree: true", with: "generateDependencyTree: false") },
				dependencies: module.dependencies,
			)
		}
	}

	/// The comment on the line of `App`'s guard of the call of `Hub`.
	private static let callComment = MultiModuleIntegration.moduleInfo.seamCallComment(type: "Hub", declaringModule: "Feature")

	// MARK: The site's struct

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSeamsOwnRootFromNodeRecords_whenCallWrittenAsTextReadsLazilyInstantiatedCycleParameter() async throws {
		// The call of the carrier's `api`, written as text inside the function `Hub`'s lazy cycle closes on, reads `tag` as
		// that function takes it, `Tag`, while `Hub`'s own call of the function holds `Hub`'s memo, `LazilyInstantiated<Tag>`.
		// The function takes the type the text reads, and the call hands it the memo's instance, so `Hub`'s root is laid out
		// from node records rather than from its tree. (The pass that computes `Hub`'s signature builds the tree, which
		// a seam whose call closes a cycle reads, apart from its root's code.)
		let modules = Self.modules(cycle: .lazilyInstantiated, rootTag: "LazilyInstantiated<Tag>")
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		_ = try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { root, fallback in
			if root == "Hub" {
				continuation.yield(fallback)
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var fallbacks = [TreeFallback]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		_ = fallbacks // `TreeFallback.seamOwnRootTree` is gone.
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSeamsOwnRootFromNodeRecords_whenCallPassesMemoToOptionalCycleParameter() async throws {
		// `TagReader` receives `tag` only if available, so the function `Hub`'s lazy cycle closes on takes `tag` as `Tag?`,
		// as the path key types it, while `Hub`'s own call of the function holds `Hub`'s memo of a `Tag`. The call hands
		// the function the memo's instance, so `Hub`'s root is laid out from node records, and its values are inline's.
		let modules = Self.modules(cycle: .lazilyInstantiated, readerReceive: "@Received(onlyIfAvailable: true) let tag: Tag?", rootTag: "LazilyInstantiated<Tag>")
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		let output = try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { root, fallback in
			if root == "Hub" {
				continuation.yield(fallback)
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var fallbacks = [TreeFallback]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		_ = fallbacks // `TreeFallback.seamOwnRootTree` is gone.
		try await expectValuesEqualInlineBuild(output, modules: modules, probes: [DifferentialValueProbe("Root()"), Cycle.lazilyInstantiated.probe])
	}

	// MARK: A site passed up from inside the function

	/// `Core`, where the seam `Inner` builds `api: any Api`, a hole only `App` can fill, beside `innerDeclarations`;
	/// `Feature`, where the seam `Hub` builds `A` behind `aBuilder: Instantiator<A>`, and `A` builds `TagReader`, which
	/// receives `tag`, `Inner`, whose builder `Hub` passes up, and `B`, which forwards `tag` and builds `A` again, so the
	/// function that builds `A` takes `tag`; and `App`, which declares `LiveApi`, which fulfills `Api` with
	/// `liveApiDeclarations`, and `Root`, which instantiates `tag` and `hub`. `Tag` and `Root` are classes with creation
	/// stamps.
	private static func passedUpModules(innerDeclarations: [String] = [], liveApiDeclarations: [String] = []) -> [ModuleFixture] {
		let stamp = DifferentialValueCreationStamp.property(counterNamed: "Counter")
		let tag = """
		@Instantiable
		public final class Tag: Instantiable {
		    public init() {}

		    \(stamp)
		}
		"""
		let core = [
			DifferentialValueCreationStamp.counterDeclaration(named: "Counter"),
			"public protocol Api {}",
			tag,
			seamFixtureType(named: "Inner", isSeam: true, declarations: innerDeclarations + ["@Instantiated let api: any Api"]),
		]
		let feature = [
			seamFixtureType(named: "TagReader", declarations: ["@Received let tag: Tag"]),
			seamFixtureType(named: "A", declarations: ["@Instantiated let reader: TagReader", "@Instantiated let inner: Inner", "@Instantiated let bBuilder: Instantiator<B>"]),
			seamFixtureType(named: "B", declarations: ["@Forwarded let tag: Tag", "@Instantiated let aBuilder: Instantiator<A>"]),
			seamFixtureType(named: "Hub", isSeam: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
		]
		let liveApi = seamFixtureType(named: "LiveApi", declarations: liveApiDeclarations, conformances: ", Api")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n")
		let root = seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let tag: Tag", "@Instantiated let hub: Hub"])
			.replacingOccurrences(of: "public final class Root: Instantiable {\n", with: "public final class Root: Instantiable {\n    \(stamp)\n\n")
		return [
			ModuleFixture(name: "Core", packageName: "Base", swiftFileContent: core),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature.map { "import Core\n\n" + $0 }, dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [liveApi, root].map { "import Core\nimport Feature\n\n" + $0 }, dependencies: ["Core", "Feature"]),
		]
	}

	// MARK: Values

	/// Expects the values `output`, the run of `modules`, builds for `probes` to equal those the run of `modules` with `Hub`
	/// built inline builds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValuesEqualInlineBuild(
		_ output: MultiModuleTestOutput,
		modules: [ModuleFixture],
		probes: [DifferentialValueProbe],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		guard compileVerificationIsEnabled else { return }
		let inlineModules = Self.inlineModules(modules)
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules),
			knownRight: SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: inlineOutput, modules: inlineModules),
			probes: probes,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	private var filesToDelete: [URL]
}
