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

/// A calling mock takes an optional builder for each hole type and family whose places its calls of other modules' public
/// mocks fill: passed, it replaces every such fill, and an override of the called type is handed it, so that neither is
/// ignored.
struct SafeDIToolCallingMockHoleBuilderTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – values

	/// Each combination of the builder and an override of the called type `F`, as the calling mock builds it and as the
	/// inline mock of the same types in one module builds it with `F`'s `api` overridden alike.
	enum Combination: String, CaseIterable, CustomTestStringConvertible {
		case neither
		case builderOnly
		case overrideOnly
		case both

		var testDescription: String {
			rawValue
		}

		/// The expression the calling mock's path evaluates.
		var featureExpression: String {
			switch self {
			case .neither:
				"App.Root.mock()"
			case .builderOnly:
				"App.Root.mock(apiBuilder: { App.Fake() })"
			case .overrideOnly:
				"App.Root.mock(safeDIOverrides: .init(f: { _ in Feat.F.mock(apiBuilder: { App.Other() }) }))"
			case .both:
				"App.Root.mock(apiBuilder: { App.Fake() }, safeDIOverrides: .init(f: { apiBuilder in Feat.F.mock(apiBuilder: apiBuilder) }))"
			}
		}

		/// The expression the inline path evaluates, which builds the values the calling mock should.
		var knownRightExpression: String {
			switch self {
			case .neither:
				"App.Root.mock()"
			case .builderOnly, .both:
				"App.Root.mock(safeDIOverrides: .init(f: .init(api: { App.Fake() })))"
			case .overrideOnly:
				"App.Root.mock(safeDIOverrides: .init(f: .init(api: { App.Other() })))"
			}
		}
	}

	@Test(arguments: ["@Instantiable(generateMock: true)", "@Instantiable(generateMock: .public)"], Combination.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWhatInlineBuilds_whenCallingMockIsPassedBuilderOrOverrideOfFilledHole(rootAttribute: String, combination: Combination) async throws {
		let modules = Self.modules(rootAttribute: rootAttribute)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation)
		#expect(compilation.failure == nil, "\(compilation.failure.map { "\($0)" } ?? "")")
		guard compilation.failure == nil else { return }
		let inline = Self.inlineModules
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inline, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let comparison = try #require(try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inline),
			probes: [DifferentialValueProbe(name: "App.Root", expression: combination.featureExpression, knownRightExpression: combination.knownRightExpression)],
			filesToDelete: &filesToDelete,
		))
		for difference in comparison.differences {
			Issue.record("The calling mock builds other values than inline for \(difference)\n\(comparison.report)")
		}
	}

	// MARK: Tests – generated code

	@Test
	mutating func mock_rebindsReceiveNamedApartUnderItsLabelInsideCallsBuilderFunction_whenCallFillsBuilderAndMockPromotesLabelInTwoForms() async throws {
		// `F` receives `user: User` and its sibling `G` receives `user: Draft`, so `Root.mock()` promotes both, named apart, and
		// the call of `F`’s public mock, which fills `api` and so is made in a builder function of its own, binds `user` again
		// there from `user_User`, as the leaf receives it.
		let modules = [
			ModuleFixture(name: "Base", packageName: "Base", swiftFileContentByFilePath: [
				"BaseTypes.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable
				public struct User: Instantiable {
				    public init() {}
				}
				""",
			]),
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": """
				import Base
				import SafeDI

				@Instantiable(generateMock: .public)
				public struct F: Instantiable {
				    init(user: User, api: any Api) {
				        self.user = user
				        self.api = api
				    }

				    @Received let user: User
				    @Instantiated let api: any Api
				}
				""",
			], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Base
				import Feat
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public struct Live: Api, Instantiable {
				    public init() {}
				}

				@Instantiable
				public struct Draft: Instantiable {
				    public init() {}
				}

				@Instantiable
				public struct G: Instantiable {
				    public init(user: Draft) {
				        self.user = user
				    }

				    @Received let user: Draft
				}

				@Instantiable(generateMock: true)
				public struct Root: Instantiable {
				    public init(f: F, g: G) {
				        self.f = f
				        self.g = g
				    }

				    @Instantiated let f: F
				    @Instantiated let g: G
				}
				""",
			], dependencies: ["Base", "Feat"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Base)
		import Base
		#endif
		#if canImport(Feat)
		import Feat
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            user_User: (() -> User)? = nil,
		            f: F.SafeDIOverrides = .init(),
		            user_Draft: (() -> Draft)? = nil,
		            g: ((Draft) -> G)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user_User: user_User,
		                f: f,
		                user_Draft: user_Draft,
		                g: g
		            )
		        }

		        var user_User: (() -> User)? { __safeDI_storage.user_User }
		        var f: F.SafeDIOverrides { __safeDI_storage.f }
		        var user_Draft: (() -> Draft)? { __safeDI_storage.user_Draft }
		        var g: ((Draft) -> G)? { __safeDI_storage.g }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user_User: (() -> User)?,
		                f: F.SafeDIOverrides,
		                user_Draft: (() -> Draft)?,
		                g: ((Draft) -> G)?
		            ) {
		                self.user_User = user_User
		                self.f = f
		                self.user_Draft = user_Draft
		                self.g = g
		            }

		            let user_User: (() -> User)?
		            let f: F.SafeDIOverrides
		            let user_Draft: (() -> Draft)?
		            let g: ((Draft) -> G)?
		        }
		    }

		    static func mock(
		        apiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let user_User = if let safeDIBuilder = safeDIOverrides.user_User { safeDIBuilder() } else { User() }
		        func __safeDI_f() -> F {
		            func __safeDI_apiBuilder_F() -> F.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		                .init(api: { _ in
		                    let api: any Api = Live()
		                    return api
		                })
		            }
		            _ = F.__safeDI_F_mock_5CBE8C3D67CB9542.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            let user: User? = user_User
		            return F.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder_F(), user: user, safeDIOverrides: safeDIOverrides.f)
		        }
		        let f: F = __safeDI_f()
		        let user_Draft = if let safeDIBuilder = safeDIOverrides.user_Draft { safeDIBuilder() } else { Draft() }
		        func __safeDI_g() -> G {
		            let user: Draft = user_Draft
		            return if let safeDIBuilder = safeDIOverrides.g { safeDIBuilder(user) } else { G(user: user) }
		        }
		        let g: G = __safeDI_g()
		        return Root(f: f, g: g)
		    }
		}
		#endif
		"""])
	}

	// MARK: Tests – work

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_findsEachRootEnumInWorkLinearInTheBuilders_whenCallOfPublicMockFillsManyHoleTypes() async throws {
		// `Root`'s mock calls `F`'s public mock, which takes a builder for each of n hole types, and fills them all. Each enum
		// and place case of the call's dispatchers asks for the root enum of its hole type's family: scanned for among the
		// builders, that took work growing with n squared; looked up, it grows with n.
		var workPerBuilder = [Double]()
		for holeTypeCount in [20, 40, 80] {
			let modules = Self.modulesOfCallFillingEveryHoleType(count: holeTypeCount)
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			continuation.finish()
			var work = 0
			for await counted in stream where counted.step == .findingRootEnumOfAFamily {
				work += counted.elementCount
			}
			workPerBuilder.append(Double(work) / Double(holeTypeCount))
		}
		#expect(workPerBuilder.allSatisfy { $0 > 0 })
		#expect(workPerBuilder.allSatisfy { $0 <= workPerBuilder[0] * 1.1 }, "work per builder at 20, 40 and 80 hole types: \(workPerBuilder)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_findsCallsDispatchersOnce_whenRecordsOfFilledCallNameWhatTheyFound() async throws {
		// Each time the records of a call of `F`'s public mock are made, they found its dispatchers once to claim their names
		// and again to name them; they now name what they found.
		let modules = Self.modulesOfCallFillingEveryHoleType(count: 3)
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) { [modules] in
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
				}
			}
		}
		continuation.finish()
		var findings = 0
		var recordsMade = 0
		for await counted in stream {
			if counted.step == .findingDispatchersOfAFilledCall {
				findings += counted.elementCount
			} else if counted.step == .makingRecordsOfAFilledCall {
				recordsMade += counted.elementCount
			}
		}
		#expect(recordsMade > 0)
		#expect(findings == recordsMade)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesRecordsOfFilledCallOncePerWorld_whenClaimRefusalAndPlaceEachReadThem() async throws {
		// The call's claim, the refusal of its fills and its place each read the records of `Root`'s call of `F`'s public
		// mock, which `Root`'s world makes once.
		let modules = Self.modulesOfCallFillingEveryHoleType(count: 3)
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) { [modules] in
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
				}
			}
		}
		continuation.finish()
		var recordsMade = 0
		for await counted in stream where counted.step == .makingRecordsOfAFilledCall {
			recordsMade += counted.elementCount
		}
		#expect(recordsMade == 1)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesRecordsOfFilledCallOncePerModule_whenTwentyRootsMakeCallOfOneKey() async throws {
		// Twenty mock roots each call `F`'s public mock and fill its three places with the same types: one key, whose call
		// part the module makes once, in the first root's world, and every other root's world reads.
		let modules = Self.modulesOfRootsCallingMockFillingEveryHoleType(rootCount: 20, holeTypeCount: 3)
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await Self.withMockSwitches(sharesMockWorlds: true) { [modules] in
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
		}
		continuation.finish()
		var recordsMade = 0
		for await counted in stream where counted.step == .makingRecordsOfAFilledCall {
			recordsMade += counted.elementCount
		}
		#expect(recordsMade == 1)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_spellsEachFillFunctionOncePerModule_whenTwentyRootsMakeCallOfOneKey() async throws {
		// Twenty mock roots each call `F`'s public mock and fill its three places with the same types: the first root's
		// lowering spells each fill's function, and every other root reads it from the module's call part.
		let modules = Self.modulesOfRootsCallingMockFillingEveryHoleType(rootCount: 20, holeTypeCount: 3)
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await Self.withMockSwitches(sharesMockWorlds: true) { [modules] in
			try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
		}
		continuation.finish()
		var functionsSpelled = 0
		for await counted in stream where counted.step == .spellingFillFunction {
			functionsSpelled += counted.elementCount
		}
		#expect(functionsSpelled == 3)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesEachRootsCallAsItsOwnWorldMakesIt_whenTwentyRootsDeclareFillsNamesInPermutedOrders() async throws {
		// The roots differ in everything outside the call's key: each declares, in its own order, values labeled as the
		// call's fills and builders are. The part one root's world makes, which every root's call reads, writes what each
		// world makes of its call alone, where the module shares no mock world. Each root binds the builders of its call's
		// fills apart from the labels it declares, and node records lay every root out, writing those bindings as the walk
		// does.
		let modules = Self.modulesOfRootsCallingMockFillingEveryHoleType(rootCount: 20, holeTypeCount: 3)
		var files = [Bool: [String: String]]()
		for sharesMockWorlds in [true, false] {
			let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
			let output = try await Self.withMockSwitches(sharesMockWorlds: sharesMockWorlds) { [modules] in
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: sharesMockWorlds ? .recordingIssues : .skipped, filesToDelete: &filesToDelete)
				}
			}
			continuation.finish()
			var laidOutRoots = Set<String>()
			for await report in stream where report.isMockRoot && report.root.hasPrefix("Root") {
				#expect(report.refusal == nil, "\(report.root): \(report.refusal ?? "")")
				#expect(report.differences.isEmpty, "\(report.root): \(report.differences)")
				if report.isLaidOutFromNodeRecords {
					laidOutRoots.insert(report.root)
				}
			}
			#expect(laidOutRoots == Set((0..<20).map { "Root\($0)" }))
			files[sharesMockWorlds] = output.modules["App"]?.generatedFiles
		}
		#expect(files[true] != nil)
		#expect(files[true] == files[false])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesEachRootsCallAsItsOwnWorldMakesIt_whenTwentyRootsPassOnePlaceUpAndFillAnother() async throws {
		// Each root passes `F`'s place of `Api0` up, which no type of `App` fulfills, and fills its place of `Api1`: the
		// call's key holds a place passed up before a fill, and the part one root's world makes writes what each world makes.
		let modules = Self.modulesOfRootsCallingMockFillingEveryHoleType(rootCount: 20, holeTypeCount: 2, holeTypesPassedUp: 1)
		var files = [Bool: [String: String]]()
		for sharesMockWorlds in [true, false] {
			let output = try await Self.withMockSwitches(sharesMockWorlds: sharesMockWorlds) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: sharesMockWorlds ? .recordingIssues : .skipped, filesToDelete: &filesToDelete)
			}
			files[sharesMockWorlds] = output.modules["App"]?.generatedFiles
		}
		#expect(files[true] != nil)
		#expect(files[true] == files[false])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `F`, in module `Feat`, with a public mock, instantiating one value of each of `count` protocols of module `Base`; a
	/// mock root of module `App` that instantiates `F`, beside a fulfilling type of each protocol.
	private static func modulesOfCallFillingEveryHoleType(count: Int) -> [ModuleFixture] {
		let holeTypes = 0..<count
		let protocols = holeTypes.map { "public protocol Api\($0): Sendable {}" }.joined(separator: "\n")
		let parameters = holeTypes.map { "api\($0): any Api\($0)" }.joined(separator: ", ")
		let assignments = holeTypes.map { "\n        self.api\($0) = api\($0)" }.joined()
		let properties = holeTypes.map { "\n    @Instantiated let api\($0): any Api\($0)" }.joined()
		let fulfillers = holeTypes.map { "\n\n@Instantiable(fulfillingAdditionalTypes: [(any Api\($0)).self])\npublic struct Live\($0): Api\($0), Instantiable {\n    public init() {}\n}" }.joined()
		return [
			ModuleFixture(name: "Base", packageName: "Base", swiftFileContentByFilePath: ["BaseTypes.swift": "import SafeDI\n\n\(protocols)"]),
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": "import Base\nimport SafeDI\n\n@Instantiable(generateMock: .public)\npublic struct F: Instantiable {\n    init(\(parameters)) {\(assignments)\n    }\n\(properties)\n}",
			], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": "import Base\nimport Feat\nimport SafeDI\(fulfillers)\n\n@Instantiable(generateMock: true)\npublic struct Root: Instantiable {\n    public init(f: F) {\n        self.f = f\n    }\n\n    @Instantiated let f: F\n}",
			], dependencies: ["Base", "Feat"]),
		]
	}

	/// Runs `body` with mock roots laid out from node records and filled calls recorded, the module sharing its mock worlds
	/// or not, pinned so that a sweep's switch cannot move it.
	private static func withMockSwitches<Result>(sharesMockWorlds: Bool, _ body: () async throws -> Result) async throws -> Result {
		try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await NodeRecordsObservation.$sharesMockWorlds.withValue(sharesMockWorlds) {
					try await NodeRecordsChecks.$pinnedSharesMockWorlds.withValue(sharesMockWorlds) {
						try await body()
					}
				}
			}
		}
	}

	/// `F`, in module `Feat`, with a public mock, instantiating one value of each of `holeTypeCount` protocols of module
	/// `Base`; and `rootCount` mock roots of module `App` that each instantiate `F`, beside a fulfilling type of each
	/// protocol but the first `holeTypesPassedUp`, whose places each call passes up. Each root also instantiates `Live`
	/// values labeled as `F`'s fills and their builders are, each root in an order of its own.
	private static func modulesOfRootsCallingMockFillingEveryHoleType(rootCount: Int, holeTypeCount: Int, holeTypesPassedUp: Int = 0) -> [ModuleFixture] {
		let holeTypes = 0..<holeTypeCount
		let filledHoleTypes = holeTypesPassedUp..<holeTypeCount
		let protocols = holeTypes.map { "public protocol Api\($0): Sendable {}" }.joined(separator: "\n")
		let parameters = holeTypes.map { "api\($0): any Api\($0)" }.joined(separator: ", ")
		let assignments = holeTypes.map { "\n        self.api\($0) = api\($0)" }.joined()
		let properties = holeTypes.map { "\n    @Instantiated let api\($0): any Api\($0)" }.joined()
		let fulfillers = filledHoleTypes.map { "\n\n@Instantiable(fulfillingAdditionalTypes: [(any Api\($0)).self])\npublic struct Live\($0): Api\($0), Instantiable {\n    public init() {}\n}" }.joined()
		// The labels a root declares beside `f`: those of `F`'s fills and of their builders.
		let labels = filledHoleTypes.flatMap { holeType in ["api\(holeType)", "api\(holeType)Builder"].map { label in (label: label, type: "Live\(holeType)") } }
		let roots = (0..<rootCount).map { index in
			// Each root's own order: the labels rotated by its index, reversed for every other root.
			let rotated = Array(labels[index % labels.count..<labels.count] + labels[0..<index % labels.count])
			let declared = [(label: "f", type: "F")] + (index.isMultiple(of: 2) ? rotated : rotated.reversed())
			let initializerParameters = declared.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
			let initializerAssignments = declared.map { "\n        self.\($0.label) = \($0.label)" }.joined()
			let rootProperties = declared.map { "\n    @Instantiated let \($0.label): \($0.type)" }.joined()
			return "\n\n@Instantiable(generateMock: true)\npublic struct Root\(index): Instantiable {\n    public init(\(initializerParameters)) {\(initializerAssignments)\n    }\n\(rootProperties)\n}"
		}.joined()
		return [
			ModuleFixture(name: "Base", packageName: "Base", swiftFileContentByFilePath: ["BaseTypes.swift": "import SafeDI\n\n\(protocols)"]),
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": "import Base\nimport SafeDI\n\n@Instantiable(generateMock: .public)\npublic struct F: Instantiable {\n    init(\(parameters)) {\(assignments)\n    }\n\(properties)\n}",
			], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": "import Base\nimport Feat\nimport SafeDI\(fulfillers)\(roots)",
			], dependencies: ["Base", "Feat"]),
		]
	}

	/// `Root`, in module `App`, instantiates `F`, whose public mock module `Feat` generates, and `F` instantiates `api`,
	/// which only `App`'s `Live` fulfills: `Root`'s mock calls `F`'s and fills `api` with `Live`.
	private static func modules(rootAttribute: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Base", packageName: "Base", swiftFileContentByFilePath: [
				"BaseTypes.swift": """
				import SafeDI

				public protocol Api {}
				""",
			]),
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": """
				import Base
				import SafeDI

				@Instantiable(generateMock: .public)
				public struct F: Instantiable {
				    init(api: any Api) {
				        self.api = api
				    }

				    @Instantiated let api: any Api
				}
				""",
			], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Base
				import Feat
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public struct Live: Api, Instantiable {
				    public init() {}
				}

				public struct Fake: Api {
				    public init() {}
				}

				public struct Other: Api {
				    public init() {}
				}

				\(rootAttribute)
				public struct Root: Instantiable {
				    public init(f: F) {
				        self.f = f
				    }

				    @Instantiated let f: F
				}
				""",
			], dependencies: ["Base", "Feat"]),
		]
	}

	/// The same types in one module, whose mock builds `F` inline.
	private static let inlineModules = [
		ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
			"AppTypes.swift": """
			import SafeDI

			public protocol Api {}

			@Instantiable
			public struct F: Instantiable {
			    init(api: any Api) {
			        self.api = api
			    }

			    @Instantiated let api: any Api
			}

			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public struct Live: Api, Instantiable {
			    public init() {}
			}

			public struct Fake: Api {
			    public init() {}
			}

			public struct Other: Api {
			    public init() {}
			}

			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(f: F) {
			        self.f = f
			    }

			    @Instantiated let f: F
			}
			""",
		]),
	]
}
