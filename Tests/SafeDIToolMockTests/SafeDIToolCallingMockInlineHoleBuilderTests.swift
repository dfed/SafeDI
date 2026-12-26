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

/// A calling mock builds inline a public mock of another module whose tree the calling module can construct, rather
/// than calling it: the places of that tree that are holes of the public mock's module read the builder `mock()` takes
/// for their hole type and family, as they do where the mock calls that public mock, unless the place's own override is
/// set.
struct SafeDIToolCallingMockInlineHoleBuilderTests: ~Copyable {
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

	/// What a test passes the calling mock of `Root`, which calls `F`'s public mock and builds `G` inline, and what the
	/// inline mock of the same types in one module is passed to build the same values.
	enum Passed: String, CaseIterable, CustomTestStringConvertible {
		case nothing
		case builder
		case builderAndPlaceOverride

		var testDescription: String {
			rawValue
		}

		/// The expression the calling mock's path evaluates, where `G` labels its place `gLabel`.
		func featureExpression(gLabel: String = "api") -> String {
			switch self {
			case .nothing:
				"App.Root.mock()"
			case .builder:
				"App.Root.mock(apiBuilder: { App.Fake() })"
			case .builderAndPlaceOverride:
				"App.Root.mock(apiBuilder: { App.Fake() }, safeDIOverrides: .init(g: .init(\(gLabel): { App.Other() })))"
			}
		}

		/// The expression the inline path evaluates, which builds the values the calling mock should: `G`'s place is
		/// built as `F`'s is, by the builder, unless its own override is set. `G` labels its place `gLabel`.
		func knownRightExpression(gLabel: String = "api") -> String {
			switch self {
			case .nothing:
				"App.Root.mock()"
			case .builder:
				"App.Root.mock(safeDIOverrides: .init(f: .init(api: { App.Fake() }), g: .init(\(gLabel): { App.Fake() })))"
			case .builderAndPlaceOverride:
				"App.Root.mock(safeDIOverrides: .init(f: .init(api: { App.Fake() }), g: .init(\(gLabel): { App.Other() })))"
			}
		}
	}

	@Test(arguments: Self.inlineBuildingRootAttributes, Passed.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsInlineBuiltPublicMocksPlaceWithBuilder_whenBuilderIsPassed(rootAttribute: String, passed: Passed) async throws {
		try await expectInlineValues(rootAttribute: rootAttribute, passed: passed, gLabel: "api")
	}

	/// `G` labels its place apart from `F`'s, so no type of `Root`'s world is built in two forms, and `Root`'s calls fill a
	/// builder: the root builds no tree, and its node records bind `G`'s place to the builder, as they do where the labels match.
	@Test(arguments: Self.inlineBuildingRootAttributes, Passed.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsInlineBuiltPublicMocksPlaceWithBuilder_whenPlaceIsLabeledApartFromCalledMocksPlace(rootAttribute: String, passed: Passed) async throws {
		try await expectInlineValues(rootAttribute: rootAttribute, passed: passed, gLabel: "service")
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectInlineValues(rootAttribute: String, passed: Passed, gLabel: String) async throws {
		let modules = Self.modules(rootAttribute: rootAttribute, gLabel: gLabel)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation)
		#expect(compilation.failure == nil, "\(compilation.failure.map { "\($0)" } ?? "")")
		guard compilation.failure == nil else { return }
		let inlineModules = Self.inlineModules(gLabel: gLabel)
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let comparison = try #require(try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe(name: "App.Root", expression: passed.featureExpression(gLabel: gLabel), knownRightExpression: passed.knownRightExpression(gLabel: gLabel))],
			filesToDelete: &filesToDelete,
		))
		for difference in comparison.differences {
			Issue.record("The calling mock builds other values than inline for \(difference)\n\(comparison.report)")
		}
	}

	/// The form of the place `F` and `G` hold, which only `App`'s `Live` fulfills, and how a probe reads and replaces it.
	enum WrappedPlace: String, CaseIterable, CustomTestStringConvertible {
		case erasedInstantiator
		case sendableErasedInstantiator
		case lazilyInstantiated

		var testDescription: String {
			rawValue
		}

		var declaration: String {
			switch self {
			case .erasedInstantiator:
				#"@Instantiated(fulfilledByType: "Live") public let api: ErasedInstantiator<Int, any Api>"#
			case .sendableErasedInstantiator:
				#"@Instantiated(fulfilledByType: "Live") public let api: SendableErasedInstantiator<Int, any Api>"#
			case .lazilyInstantiated:
				#"@Instantiated(fulfilledByType: "Live", erasedToConcreteExistential: false) public let api: LazilyInstantiated<any Api>"#
			}
		}

		var parameter: String {
			switch self {
			case .erasedInstantiator:
				"api: ErasedInstantiator<Int, any Api>"
			case .sendableErasedInstantiator:
				"api: SendableErasedInstantiator<Int, any Api>"
			case .lazilyInstantiated:
				"api: LazilyInstantiated<any Api>"
			}
		}

		/// The label of the builder `mock()` takes for the hole type, `Live` building `any Api`.
		var builderLabel: String {
			switch self {
			case .erasedInstantiator, .lazilyInstantiated:
				"live_ApiBuilder"
			case .sendableErasedInstantiator:
				"live_ApiSendableBuilder"
			}
		}

		/// The value the place holds, read from `G` or `F`.
		func read(from owner: String) -> String {
			switch self {
			case .erasedInstantiator, .sendableErasedInstantiator:
				"\(owner).api.instantiate(7)"
			case .lazilyInstantiated:
				"\(owner).api.instance"
			}
		}

		/// A closure that builds `type`, as the builder and the place's override take it.
		func closure(building type: String) -> String {
			switch self {
			case .erasedInstantiator, .sendableErasedInstantiator:
				"{ App.\(type)(id: $0) }"
			case .lazilyInstantiated:
				"{ App.\(type)(id: 7) }"
			}
		}

		/// `Live`, which forwards the instantiators' value.
		var live: String {
			live(instantiatingPart: false)
		}

		/// `Live`, which forwards the instantiators' value, and instantiates `Part` where `instantiatingPart`.
		func live(instantiatingPart: Bool) -> String {
			switch (self, instantiatingPart) {
			case (.erasedInstantiator, false), (.sendableErasedInstantiator, false):
				"""
				@Instantiable
				public final class Live: Api, Instantiable, Sendable {
				    public init(id: Int) { self.id = id }
				    @Forwarded public let id: Int
				}
				"""
			case (.lazilyInstantiated, false):
				"""
				@Instantiable
				public final class Live: Api, Instantiable, Sendable {
				    public init() {}
				}
				"""
			case (.erasedInstantiator, true), (.sendableErasedInstantiator, true):
				"""
				@Instantiable
				public final class Live: Api, Instantiable, Sendable {
				    public init(id: Int, part: Part) {
				        self.id = id
				        self.part = part
				    }

				    @Forwarded public let id: Int
				    @Instantiated public let part: Part
				}

				\(SafeDIToolCallingMockInlineHoleBuilderTests.part)
				"""
			case (.lazilyInstantiated, true):
				"""
				@Instantiable
				public final class Live: Api, Instantiable, Sendable {
				    public init(part: Part) {
				        self.part = part
				    }

				    @Instantiated public let part: Part
				}

				\(SafeDIToolCallingMockInlineHoleBuilderTests.part)
				"""
			}
		}
	}

	/// `Live`, which fulfills the place, receives `G`'s `leaf`, so `Root`'s public mock builds `G` inline rather than call its
	/// public mock.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsInlineBuiltPublicMocksPlaceWithBuilder_whenPublicMocksFulfillerReceivesValueBesideThePlace() async throws {
		let modules = [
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

				@Instantiable
				public struct Leaf: Instantiable {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public struct F: Instantiable {
				    init(api: any Api) {
				        self.api = api
				    }

				    @Instantiated public let api: any Api
				}

				@Instantiable(generateMock: .public)
				public struct G: Instantiable {
				    public init(leaf: Leaf, f: F, api: any Api) {
				        self.leaf = leaf
				        self.f = f
				        self.api = api
				    }

				    @Instantiated public let leaf: Leaf
				    @Instantiated public let f: F
				    @Instantiated public let api: any Api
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
				    public init(leaf: Leaf?) {
				        self.leaf = leaf
				    }

				    @Received(onlyIfAvailable: true) let leaf: Leaf?
				}

				public struct Fake: Api {
				    public init() {}
				}

				public struct Other: Api {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public struct Root: Instantiable {
				    public init(g: G) {
				        self.g = g
				    }

				    @Instantiated public let g: G
				}
				""",
			], dependencies: ["Base", "Feat"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		try await expectValues(of: output, modules: modules, pairs: [
			("(App.Root.mock().g.api as! App.Live).leaf != nil", "true"),
			("App.Root.mock(apiBuilder: { App.Fake() }).g.api is App.Fake", "true"),
			("App.Root.mock(apiBuilder: { App.Fake() }).g.f.api is App.Fake", "true"),
			("App.Root.mock(apiBuilder: { App.Fake() }, safeDIOverrides: .init(g: .init(api: { _ in App.Other() }))).g.api is App.Other", "true"),
		])
	}

	@Test(arguments: Self.inlineBuildingRootAttributes, WrappedPlace.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsInlineBuiltPublicMocksWrappedPlaceWithBuilder_whenBuilderIsPassed(rootAttribute: String, place: WrappedPlace) async throws {
		let modules = Self.wrappedPlaceModules(rootAttribute: rootAttribute, place: place)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "\(place.builderLabel): \(place.closure(building: "Fake"))"
		try await expectValues(of: output, modules: modules, pairs: [
			("\(place.read(from: "App.Root.mock().g")) is App.Live", "true"),
			("\(place.read(from: "App.Root.mock(\(builder)).g")) is App.Fake", "true"),
			("\(place.read(from: "App.Root.mock(\(builder)).f")) is App.Fake", "true"),
			("\(place.read(from: "App.Root.mock(\(builder), safeDIOverrides: .init(g: .init(api: \(place.closure(building: "Other"))))).g")) is App.Other", "true"),
		])
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsInlineBuiltPublicMocksWrappedPlaceWithBuilder_whenBuiltTypeForwardsTwoValues(rootAttribute: String) async throws {
		let modules = Self.twoForwardsModules(rootAttribute: rootAttribute)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = #"live_ApiBuilder: { App.Fake(id: $0.id, name: $0.name) }"#
		try await expectValues(of: output, modules: modules, pairs: [
			(#"App.Root.mock().g.api.instantiate((id: 7, name: "seven")) is App.Live"#, "true"),
			(#"(App.Root.mock().g.api.instantiate((id: 7, name: "seven")) as! App.Live).name"#, #""seven""#),
			(#"(App.Root.mock(\#(builder)).g.api.instantiate((id: 7, name: "seven")) as! App.Fake).name"#, #""seven""#),
			(#"(App.Root.mock(\#(builder)).f.api.instantiate((id: 7, name: "seven")) as! App.Fake).id"#, "7"),
		])
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_triesInlineBuiltPublicMocksWrappedPlaceBuilderBeforeBuildingFulfillersChild_whenBuilderIsPassedInErasedInstantiatorForm(rootAttribute: String) async throws {
		let place = WrappedPlace.erasedInstantiator
		// `Live` instantiates `Part`: `G`'s place, in this wrapper's form, returns what `mock()`'s builder answers before it
		// builds `Part`, a `@Sendable` function's included.
		let modules = Self.wrappedPlaceModules(rootAttribute: rootAttribute, place: place, fulfillerInstantiatesPart: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "\(place.builderLabel): \(place.closure(building: "Fake"))"
		try await expectValues(of: output, modules: modules, pairs: [
			("\(place.read(from: "App.Root.mock().g")) is App.Live", "true"),
			("\(place.read(from: "App.Root.mock(\(builder)).g")) is App.Fake", "true"),
		])
		#expect(output.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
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
		            f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)? = nil,
		            g: G.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                f: f,
		                g: g
		            )
		        }

		        var f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)? { __safeDI_storage.f }
		        var g: G.SafeDIMockConfiguration { __safeDI_storage.g }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?,
		                g: G.SafeDIMockConfiguration
		            ) {
		                self.f = f
		                self.g = g
		            }

		            let f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?
		            let g: G.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        live_ApiBuilder: ErasedInstantiator<Int, any Api>.Builder? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_live_ApiBuilder() -> F.SafeDIMockScope_Live_Api.__safeDI_Builder<any Api> {
		            .init(api: { _ in { __safeDI_api(id: $0) } })
		        }
		        func __safeDI_api(id: Int) -> Live {
		            let part = Part()
		            return Live(id: id, part: part)
		        }
		        func __safeDI_f(safeDIBuilder: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?) -> F {
		            _ = F.__safeDI_F_mock_6E7DEF09698D5E9F.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder(live_ApiBuilder ?? { __safeDI_api(id: $0) }) } else { F.__safeDI_mock(live_ApiBuilder: live_ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_live_ApiBuilder()) }
		        }
		        let f: F = __safeDI_f(safeDIBuilder: safeDIOverrides.f)
		        func __safeDI_api_(id: Int, safeDIOverrides: Live.SafeDIMockConfiguration) -> Live {
		            let part = if let safeDIBuilder = safeDIOverrides.part { safeDIBuilder() } else { Part() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, part) } else { Live(id: id, part: part) }
		        }
		        func __safeDI_g(safeDIOverrides: G.SafeDIMockConfiguration) -> G {
		            let api: ErasedInstantiator<Int, any Api> = if let live_ApiBuilder, safeDIOverrides.api.safeDIBuilder == nil { ErasedInstantiator<Int, any Api>(live_ApiBuilder) } else { ErasedInstantiator<Int, any Api> {
		                __safeDI_api_(id: $0, safeDIOverrides: safeDIOverrides.api)
		            } }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(api) } else { G(api: api) }
		        }
		        let g: G = __safeDI_g(safeDIOverrides: safeDIOverrides.g)
		        return Root(f: f, g: g)
		    }
		}
		#endif

		#if DEBUG
		extension Live {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            part: (() -> Part)? = nil,
		            _ safeDIBuilder: ((Int, Part) -> Live)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                part: part,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var part: (() -> Part)? { __safeDI_storage.part }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int, Part) -> Live)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                part: (() -> Part)?,
		                safeDIBuilder: ((Int, Part) -> Live)?
		            ) {
		                self.part = part
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let part: (() -> Part)?
		            let safeDIBuilder: ((Int, Part) -> Live)?
		        }
		    }
		}

		extension G {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            api: Live.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> G)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                api: api,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var api: Live.SafeDIMockConfiguration { __safeDI_storage.api }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> G)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                api: Live.SafeDIMockConfiguration,
		                safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> G)?
		            ) {
		                self.api = api
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let api: Live.SafeDIMockConfiguration
		            let safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> G)?
		        }
		    }
		}
		#endif

		""")
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_triesInlineBuiltPublicMocksWrappedPlaceBuilderBeforeBuildingFulfillersChild_whenBuilderIsPassedInSendableErasedInstantiatorForm(rootAttribute: String) async throws {
		let place = WrappedPlace.sendableErasedInstantiator
		// `Live` instantiates `Part`: `G`'s place, in this wrapper's form, returns what `mock()`'s builder answers before it
		// builds `Part`, a `@Sendable` function's included.
		let modules = Self.wrappedPlaceModules(rootAttribute: rootAttribute, place: place, fulfillerInstantiatesPart: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "\(place.builderLabel): \(place.closure(building: "Fake"))"
		try await expectValues(of: output, modules: modules, pairs: [
			("\(place.read(from: "App.Root.mock().g")) is App.Live", "true"),
			("\(place.read(from: "App.Root.mock(\(builder)).g")) is App.Fake", "true"),
		])
		#expect(output.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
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
		            f: ((@escaping SendableErasedInstantiator<Int, any Api>.Builder) -> F)? = nil,
		            g: G.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                f: f,
		                g: g
		            )
		        }

		        var f: ((@escaping SendableErasedInstantiator<Int, any Api>.Builder) -> F)? { __safeDI_storage.f }
		        var g: G.SafeDIMockConfiguration { __safeDI_storage.g }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                f: ((@escaping SendableErasedInstantiator<Int, any Api>.Builder) -> F)?,
		                g: G.SafeDIMockConfiguration
		            ) {
		                self.f = f
		                self.g = g
		            }

		            let f: ((@escaping SendableErasedInstantiator<Int, any Api>.Builder) -> F)?
		            let g: G.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        live_ApiSendableBuilder: SendableErasedInstantiator<Int, any Api>.Builder? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        @Sendable nonisolated func __safeDI_live_ApiSendableBuilder() -> F.SafeDISendableMockScope_Live_Api.__safeDI_Builder<any Api> {
		            .init(api: { _ in { __safeDI_api(id: $0) } })
		        }
		        @Sendable nonisolated func __safeDI_api(id: Int) -> Live {
		            let part = Part()
		            return Live(id: id, part: part)
		        }
		        func __safeDI_f(safeDIBuilder: ((@escaping SendableErasedInstantiator<Int, any Api>.Builder) -> F)?) -> F {
		            _ = F.__safeDI_F_mock_33820C19102D4C70.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder(live_ApiSendableBuilder ?? { __safeDI_api(id: $0) }) } else { F.__safeDI_mock(live_ApiSendableBuilder: live_ApiSendableBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_live_ApiSendableBuilder()) }
		        }
		        let f: F = __safeDI_f(safeDIBuilder: safeDIOverrides.f)
		        @Sendable nonisolated func __safeDI_api_(id: Int, safeDIOverrides: Live.SafeDIMockConfiguration) -> Live {
		            let part = if let safeDIBuilder = safeDIOverrides.part { safeDIBuilder() } else { Part() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, part) } else { Live(id: id, part: part) }
		        }
		        func __safeDI_g(safeDIOverrides: G.SafeDIMockConfiguration) -> G {
		            let __safeDI_api__overrides = safeDIOverrides.api
		            let api: SendableErasedInstantiator<Int, any Api> = if let live_ApiSendableBuilder, __safeDI_api__overrides.safeDIBuilder == nil { SendableErasedInstantiator<Int, any Api>(live_ApiSendableBuilder) } else { SendableErasedInstantiator<Int, any Api> {
		                __safeDI_api_(id: $0, safeDIOverrides: __safeDI_api__overrides)
		            } }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(api) } else { G(api: api) }
		        }
		        let g: G = __safeDI_g(safeDIOverrides: safeDIOverrides.g)
		        return Root(f: f, g: g)
		    }
		}
		#endif

		#if DEBUG
		extension Live {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            part: (@Sendable () -> Part)? = nil,
		            _ safeDIBuilder: (@Sendable (Int, Part) -> Live)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                part: part,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var part: (@Sendable () -> Part)? { __safeDI_storage.part }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Int, Part) -> Live)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                part: (@Sendable () -> Part)?,
		                safeDIBuilder: (@Sendable (Int, Part) -> Live)?
		            ) {
		                self.part = part
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let part: (@Sendable () -> Part)?
		            let safeDIBuilder: (@Sendable (Int, Part) -> Live)?
		        }
		    }
		}

		extension G {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            api: Live.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((SendableErasedInstantiator<Int, any Api>) -> G)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                api: api,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var api: Live.SafeDIMockConfiguration { __safeDI_storage.api }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((SendableErasedInstantiator<Int, any Api>) -> G)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                api: Live.SafeDIMockConfiguration,
		                safeDIBuilder: ((SendableErasedInstantiator<Int, any Api>) -> G)?
		            ) {
		                self.api = api
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let api: Live.SafeDIMockConfiguration
		            let safeDIBuilder: ((SendableErasedInstantiator<Int, any Api>) -> G)?
		        }
		    }
		}
		#endif

		""")
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_triesInlineBuiltPublicMocksWrappedPlaceBuilderBeforeBuildingFulfillersChild_whenBuilderIsPassedInLazilyInstantiatedForm(rootAttribute: String) async throws {
		let place = WrappedPlace.lazilyInstantiated
		// `Live` instantiates `Part`: `G`'s place, in this wrapper's form, returns what `mock()`'s builder answers before it
		// builds `Part`, a `@Sendable` function's included.
		let modules = Self.wrappedPlaceModules(rootAttribute: rootAttribute, place: place, fulfillerInstantiatesPart: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "\(place.builderLabel): \(place.closure(building: "Fake"))"
		try await expectValues(of: output, modules: modules, pairs: [
			("\(place.read(from: "App.Root.mock().g")) is App.Live", "true"),
			("\(place.read(from: "App.Root.mock(\(builder)).g")) is App.Fake", "true"),
		])
		#expect(output.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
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
		            f: ((@escaping () -> any Api) -> F)? = nil,
		            g: G.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                f: f,
		                g: g
		            )
		        }

		        var f: ((@escaping () -> any Api) -> F)? { __safeDI_storage.f }
		        var g: G.SafeDIMockConfiguration { __safeDI_storage.g }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                f: ((@escaping () -> any Api) -> F)?,
		                g: G.SafeDIMockConfiguration
		            ) {
		                self.f = f
		                self.g = g
		            }

		            let f: ((@escaping () -> any Api) -> F)?
		            let g: G.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        live_ApiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_live_ApiBuilder() -> F.SafeDIMockScope_Live_Api.__safeDI_Builder<any Api> {
		            .init(api: { _ in __safeDI_api() })
		        }
		        func __safeDI_api() -> Live {
		            let part = Part()
		            return Live(part: part)
		        }
		        func __safeDI_f(safeDIBuilder: ((@escaping () -> any Api) -> F)?) -> F {
		            _ = F.__safeDI_F_mock_87DF90B73E306D50.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder({ if let live_ApiBuilder { live_ApiBuilder() } else { __safeDI_api() } }) } else { F.__safeDI_mock(live_ApiBuilder: live_ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_live_ApiBuilder()) }
		        }
		        let f: F = __safeDI_f(safeDIBuilder: safeDIOverrides.f)
		        func __safeDI_api_(safeDIOverrides: Live.SafeDIMockConfiguration) -> Live {
		            let part = if let safeDIBuilder = safeDIOverrides.part { safeDIBuilder() } else { Part() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(part) } else { Live(part: part) }
		        }
		        func __safeDI_g(safeDIOverrides: G.SafeDIMockConfiguration) -> G {
		            let api: LazilyInstantiated<any Api> = if let live_ApiBuilder, safeDIOverrides.api.safeDIBuilder == nil { LazilyInstantiated<any Api> { live_ApiBuilder() } } else { LazilyInstantiated<any Api> {
		                __safeDI_api_(safeDIOverrides: safeDIOverrides.api)
		            } }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(api) } else { G(api: api) }
		        }
		        let g: G = __safeDI_g(safeDIOverrides: safeDIOverrides.g)
		        return Root(f: f, g: g)
		    }
		}
		#endif

		#if DEBUG
		extension Live {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            part: (() -> Part)? = nil,
		            _ safeDIBuilder: ((Part) -> Live)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                part: part,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var part: (() -> Part)? { __safeDI_storage.part }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Part) -> Live)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                part: (() -> Part)?,
		                safeDIBuilder: ((Part) -> Live)?
		            ) {
		                self.part = part
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let part: (() -> Part)?
		            let safeDIBuilder: ((Part) -> Live)?
		        }
		    }
		}

		extension G {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            api: Live.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((LazilyInstantiated<any Api>) -> G)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                api: api,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var api: Live.SafeDIMockConfiguration { __safeDI_storage.api }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<any Api>) -> G)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                api: Live.SafeDIMockConfiguration,
		                safeDIBuilder: ((LazilyInstantiated<any Api>) -> G)?
		            ) {
		                self.api = api
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let api: Live.SafeDIMockConfiguration
		            let safeDIBuilder: ((LazilyInstantiated<any Api>) -> G)?
		        }
		    }
		}
		#endif

		""")
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_triesInlineBuiltPublicMocksPlaceBuilderBeforeBuildingFulfillersChild_whenBuiltTypeForwardsTwoValues(rootAttribute: String) async throws {
		// `Live` instantiates `Part`: `G`'s place calls the builder with the tuple of both forwarded values before it builds
		// `Part`.
		let modules = Self.twoForwardsModules(rootAttribute: rootAttribute, fulfillerInstantiatesPart: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = #"live_ApiBuilder: { App.Fake(id: $0.id, name: $0.name) }"#
		try await expectValues(of: output, modules: modules, pairs: [
			(#"App.Root.mock().g.api.instantiate((id: 7, name: "seven")) is App.Live"#, "true"),
			(#"(App.Root.mock(\#(builder)).g.api.instantiate((id: 7, name: "seven")) as! App.Fake).name"#, #""seven""#),
		])
		#expect(output.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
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
		            f: ((@escaping ErasedInstantiator<(id: Int, name: String), any Api>.Builder) -> F)? = nil,
		            g: G.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                f: f,
		                g: g
		            )
		        }

		        var f: ((@escaping ErasedInstantiator<(id: Int, name: String), any Api>.Builder) -> F)? { __safeDI_storage.f }
		        var g: G.SafeDIMockConfiguration { __safeDI_storage.g }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                f: ((@escaping ErasedInstantiator<(id: Int, name: String), any Api>.Builder) -> F)?,
		                g: G.SafeDIMockConfiguration
		            ) {
		                self.f = f
		                self.g = g
		            }

		            let f: ((@escaping ErasedInstantiator<(id: Int, name: String), any Api>.Builder) -> F)?
		            let g: G.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        live_ApiBuilder: ErasedInstantiator<(id: Int, name: String), any Api>.Builder? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_live_ApiBuilder() -> F.SafeDIMockScope_Live_Api.__safeDI_Builder<any Api> {
		            .init(api: { _ in { __safeDI_api(name: $0.name, id: $0.id) } })
		        }
		        func __safeDI_api(name: String, id: Int) -> Live {
		            let part = Part()
		            return Live(name: name, id: id, part: part)
		        }
		        func __safeDI_f(safeDIBuilder: ((@escaping ErasedInstantiator<(id: Int, name: String), any Api>.Builder) -> F)?) -> F {
		            _ = F.__safeDI_F_mock_E3444CDAD97C6BF1.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder(live_ApiBuilder ?? { __safeDI_api(name: $0.name, id: $0.id) }) } else { F.__safeDI_mock(live_ApiBuilder: live_ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_live_ApiBuilder()) }
		        }
		        let f: F = __safeDI_f(safeDIBuilder: safeDIOverrides.f)
		        func __safeDI_api_(name: String, id: Int, safeDIOverrides: Live.SafeDIMockConfiguration) -> Live {
		            let part = if let safeDIBuilder = safeDIOverrides.part { safeDIBuilder() } else { Part() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(name, id, part) } else { Live(name: name, id: id, part: part) }
		        }
		        func __safeDI_g(safeDIOverrides: G.SafeDIMockConfiguration) -> G {
		            let api: ErasedInstantiator<(id: Int, name: String), any Api> = if let live_ApiBuilder, safeDIOverrides.api.safeDIBuilder == nil { ErasedInstantiator<(id: Int, name: String), any Api>(live_ApiBuilder) } else { ErasedInstantiator<(id: Int, name: String), any Api> {
		                __safeDI_api_(name: $0.name, id: $0.id, safeDIOverrides: safeDIOverrides.api)
		            } }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(api) } else { G(api: api) }
		        }
		        let g: G = __safeDI_g(safeDIOverrides: safeDIOverrides.g)
		        return Root(f: f, g: g)
		    }
		}
		#endif

		#if DEBUG
		extension Live {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            part: (() -> Part)? = nil,
		            _ safeDIBuilder: ((String, Int, Part) -> Live)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                part: part,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var part: (() -> Part)? { __safeDI_storage.part }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String, Int, Part) -> Live)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                part: (() -> Part)?,
		                safeDIBuilder: ((String, Int, Part) -> Live)?
		            ) {
		                self.part = part
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let part: (() -> Part)?
		            let safeDIBuilder: ((String, Int, Part) -> Live)?
		        }
		    }
		}

		extension G {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            api: Live.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((ErasedInstantiator<(id: Int, name: String), any Api>) -> G)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                api: api,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var api: Live.SafeDIMockConfiguration { __safeDI_storage.api }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((ErasedInstantiator<(id: Int, name: String), any Api>) -> G)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                api: Live.SafeDIMockConfiguration,
		                safeDIBuilder: ((ErasedInstantiator<(id: Int, name: String), any Api>) -> G)?
		            ) {
		                self.api = api
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let api: Live.SafeDIMockConfiguration
		            let safeDIBuilder: ((ErasedInstantiator<(id: Int, name: String), any Api>) -> G)?
		        }
		    }
		}
		#endif

		""")
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsInlineBuiltPublicMocksPlaceWithBuilder_whenTypeAboveThePublicMockIsBuiltInsideAndOutsideAnotherPublicMock(rootAttribute: String) async throws {
		let modules = Self.reachedApartAboveModules(rootAttribute: rootAttribute)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "live_ApiBuilder: { App.Fake(id: $0) }"
		try await expectValues(of: output, modules: modules, pairs: [
			("App.Root.mock().x.g.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock().h.x.g.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock(\(builder)).x.g.api.instantiate(7) is App.Fake", "true"),
			("App.Root.mock(\(builder)).h.x.g.api.instantiate(7) is App.Fake", "true"),
			("App.Root.mock(\(builder)).f.api.instantiate(7) is App.Fake", "true"),
		])
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsInlineBuiltPublicMocksPlaceWithBuilderBeneathThePublicMockOnly_whenPlaceIsBuiltInsideAndOutsideThePublicMock(rootAttribute: String) async throws {
		// `X`'s place of `api` reads `mock()`'s builder beneath `H`, whose module cannot see `Live`, and is fulfilled by `Live`
		// beside it, as 2.4.5's walk builds it: the world reads the builder from above, so `X` is two bodies.
		let modules = Self.placeReachedApartAboveModules(rootAttribute: rootAttribute)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "live_ApiBuilder: { App.Fake(id: $0) }"
		try await expectValues(of: output, modules: modules, pairs: [
			("App.Root.mock().x.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock().h.x.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock(\(builder)).x.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock(\(builder)).h.x.api.instantiate(7) is App.Fake", "true"),
			("App.Root.mock(\(builder)).f.api.instantiate(7) is App.Fake", "true"),
		])
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_triesInlineBuiltPublicMocksPlaceBuilderBeforeBuildingFulfillersChild_whenPlaceIsBuiltInsideAndOutsideThePublicMock(rootAttribute: String) async throws {
		// `Live`, which fulfills `X`'s place beneath `H` and beside it, instantiates `Part`: the place's function beneath `H`
		// returns what `mock()`'s builder answers before it builds `Part`, as 2.4.5 decides at the place's wrapper, so a
		// passed builder builds no `Part`.
		let modules = Self.placeReachedApartAboveModules(rootAttribute: rootAttribute, fulfillerInstantiatesPart: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "live_ApiBuilder: { App.Fake(id: $0) }"
		try await expectValues(of: output, modules: modules, pairs: [
			("App.Root.mock().h.x.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock(\(builder)).x.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock(\(builder)).h.x.api.instantiate(7) is App.Fake", "true"),
			// The `Part`s each instantiation creates: one where `Live` answers, none where the builder does.
			("{ let api = App.Root.mock().h.x.api; let before = App.Part.made; _ = api.instantiate(7); return App.Part.made - before }()", "1"),
			("{ let api = App.Root.mock(\(builder)).h.x.api; let before = App.Part.made; _ = api.instantiate(7); return App.Part.made - before }()", "0"),
		])
		#expect(output.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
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
		            f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)? = nil,
		            x: X.SafeDIMockConfiguration = .init(),
		            h: H.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                f: f,
		                x: x,
		                h: h
		            )
		        }

		        var f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)? { __safeDI_storage.f }
		        var x: X.SafeDIMockConfiguration { __safeDI_storage.x }
		        var h: H.SafeDIMockConfiguration { __safeDI_storage.h }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?,
		                x: X.SafeDIMockConfiguration,
		                h: H.SafeDIMockConfiguration
		            ) {
		                self.f = f
		                self.x = x
		                self.h = h
		            }

		            let f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?
		            let x: X.SafeDIMockConfiguration
		            let h: H.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        live_ApiBuilder: ErasedInstantiator<Int, any Api>.Builder? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_live_ApiBuilder() -> F.SafeDIMockScope_Live_Api.__safeDI_Builder<any Api> {
		            .init(api: { _ in { __safeDI_api(id: $0) } })
		        }
		        func __safeDI_api(id: Int) -> Live {
		            let part = Part()
		            return Live(id: id, part: part)
		        }
		        func __safeDI_f(safeDIBuilder: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?) -> F {
		            _ = F.__safeDI_F_mock_6E7DEF09698D5E9F.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder(live_ApiBuilder ?? { __safeDI_api(id: $0) }) } else { F.__safeDI_mock(live_ApiBuilder: live_ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_live_ApiBuilder()) }
		        }
		        let f: F = __safeDI_f(safeDIBuilder: safeDIOverrides.f)
		        func __safeDI_x(safeDIOverrides: X.SafeDIMockConfiguration, __safeDI_isBeneathPublicMock: Bool) -> X {
		            let api: ErasedInstantiator<Int, any Api> = if __safeDI_isBeneathPublicMock, let live_ApiBuilder, safeDIOverrides.api.safeDIBuilder == nil { ErasedInstantiator<Int, any Api>(live_ApiBuilder) } else { ErasedInstantiator<Int, any Api> {
		                __safeDI_api_(id: $0, safeDIOverrides: safeDIOverrides.api)
		            } }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(api) } else { X(api: api) }
		        }
		        func __safeDI_api_(id: Int, safeDIOverrides: Live.SafeDIMockConfiguration) -> Live {
		            let part = if let safeDIBuilder = safeDIOverrides.part { safeDIBuilder() } else { Part() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, part) } else { Live(id: id, part: part) }
		        }
		        let x: X = __safeDI_x(safeDIOverrides: safeDIOverrides.x, __safeDI_isBeneathPublicMock: false)
		        func __safeDI_h(safeDIOverrides: H.SafeDIMockConfiguration) -> H {
		            let x: X = __safeDI_x(safeDIOverrides: safeDIOverrides.x, __safeDI_isBeneathPublicMock: true)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(x) } else { H(x: x) }
		        }
		        let h: H = __safeDI_h(safeDIOverrides: safeDIOverrides.h)
		        return Root(f: f, x: x, h: h)
		    }
		}
		#endif

		#if DEBUG
		extension Live {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            part: (() -> Part)? = nil,
		            _ safeDIBuilder: ((Int, Part) -> Live)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                part: part,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var part: (() -> Part)? { __safeDI_storage.part }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int, Part) -> Live)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                part: (() -> Part)?,
		                safeDIBuilder: ((Int, Part) -> Live)?
		            ) {
		                self.part = part
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let part: (() -> Part)?
		            let safeDIBuilder: ((Int, Part) -> Live)?
		        }
		    }
		}

		extension X {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            api: Live.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                api: api,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var api: Live.SafeDIMockConfiguration { __safeDI_storage.api }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                api: Live.SafeDIMockConfiguration,
		                safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)?
		            ) {
		                self.api = api
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let api: Live.SafeDIMockConfiguration
		            let safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)?
		        }
		    }
		}

		extension H {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            x: X.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((X) -> H)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                x: x,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var x: X.SafeDIMockConfiguration { __safeDI_storage.x }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((X) -> H)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                x: X.SafeDIMockConfiguration,
		                safeDIBuilder: ((X) -> H)?
		            ) {
		                self.x = x
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let x: X.SafeDIMockConfiguration
		            let safeDIBuilder: ((X) -> H)?
		        }
		    }
		}
		#endif

		""")
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_triesInlineBuiltPublicMocksPlaceBuilderBeforeBuildingFulfillersChild_whenPlaceIsBuiltBeneathThePublicMockAlone(rootAttribute: String) async throws {
		// `Root` builds no `X` beside `H`, so `X`'s place is reached beneath `H` alone and laid out once: its function returns
		// what `mock()`'s builder answers before it builds `Part`.
		let modules = Self.placeReachedApartAboveModules(rootAttribute: rootAttribute, fulfillerInstantiatesPart: true, rootBuildsXBesideH: false)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "live_ApiBuilder: { App.Fake(id: $0) }"
		try await expectValues(of: output, modules: modules, pairs: [
			("App.Root.mock().h.x.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock(\(builder)).h.x.api.instantiate(7) is App.Fake", "true"),
			("App.Root.mock(\(builder)).f.api.instantiate(7) is App.Fake", "true"),
		])
		#expect(output.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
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
		            f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)? = nil,
		            h: H.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                f: f,
		                h: h
		            )
		        }

		        var f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)? { __safeDI_storage.f }
		        var h: H.SafeDIMockConfiguration { __safeDI_storage.h }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?,
		                h: H.SafeDIMockConfiguration
		            ) {
		                self.f = f
		                self.h = h
		            }

		            let f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?
		            let h: H.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        live_ApiBuilder: ErasedInstantiator<Int, any Api>.Builder? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_live_ApiBuilder() -> F.SafeDIMockScope_Live_Api.__safeDI_Builder<any Api> {
		            .init(api: { _ in { __safeDI_api(id: $0) } })
		        }
		        func __safeDI_api(id: Int) -> Live {
		            let part = Part()
		            return Live(id: id, part: part)
		        }
		        func __safeDI_f(safeDIBuilder: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?) -> F {
		            _ = F.__safeDI_F_mock_6E7DEF09698D5E9F.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder(live_ApiBuilder ?? { __safeDI_api(id: $0) }) } else { F.__safeDI_mock(live_ApiBuilder: live_ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_live_ApiBuilder()) }
		        }
		        let f: F = __safeDI_f(safeDIBuilder: safeDIOverrides.f)
		        func __safeDI_x(safeDIOverrides: X.SafeDIMockConfiguration) -> X {
		            let api: ErasedInstantiator<Int, any Api> = if let live_ApiBuilder, safeDIOverrides.api.safeDIBuilder == nil { ErasedInstantiator<Int, any Api>(live_ApiBuilder) } else { ErasedInstantiator<Int, any Api> {
		                __safeDI_api_(id: $0, safeDIOverrides: safeDIOverrides.api)
		            } }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(api) } else { X(api: api) }
		        }
		        func __safeDI_api_(id: Int, safeDIOverrides: Live.SafeDIMockConfiguration) -> Live {
		            let part = if let safeDIBuilder = safeDIOverrides.part { safeDIBuilder() } else { Part() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, part) } else { Live(id: id, part: part) }
		        }
		        func __safeDI_h(safeDIOverrides: H.SafeDIMockConfiguration) -> H {
		            let x: X = __safeDI_x(safeDIOverrides: safeDIOverrides.x)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(x) } else { H(x: x) }
		        }
		        let h: H = __safeDI_h(safeDIOverrides: safeDIOverrides.h)
		        return Root(f: f, h: h)
		    }
		}
		#endif

		#if DEBUG
		extension Live {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            part: (() -> Part)? = nil,
		            _ safeDIBuilder: ((Int, Part) -> Live)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                part: part,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var part: (() -> Part)? { __safeDI_storage.part }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int, Part) -> Live)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                part: (() -> Part)?,
		                safeDIBuilder: ((Int, Part) -> Live)?
		            ) {
		                self.part = part
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let part: (() -> Part)?
		            let safeDIBuilder: ((Int, Part) -> Live)?
		        }
		    }
		}

		extension X {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            api: Live.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                api: api,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var api: Live.SafeDIMockConfiguration { __safeDI_storage.api }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                api: Live.SafeDIMockConfiguration,
		                safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)?
		            ) {
		                self.api = api
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let api: Live.SafeDIMockConfiguration
		            let safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)?
		        }
		    }
		}

		extension H {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            x: X.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((X) -> H)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                x: x,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var x: X.SafeDIMockConfiguration { __safeDI_storage.x }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((X) -> H)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                x: X.SafeDIMockConfiguration,
		                safeDIBuilder: ((X) -> H)?
		            ) {
		                self.x = x
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let x: X.SafeDIMockConfiguration
		            let safeDIBuilder: ((X) -> H)?
		        }
		    }
		}
		#endif

		""")
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsInlineBuiltPublicMocksPlaceWithBuilderOnEveryLap_whenPublicMockBuildsItselfAgainAndPlaceIsBuiltBesideIt(rootAttribute: String) async throws {
		// `H` builds itself again through a builder, a cycle that closes on `H`: its `X` reads `mock()`'s builder on every lap,
		// and `X` beside `H` reads `Live`, as 2.4.5's walk builds them. `H`'s function takes what it took without the read,
		// and `X` is two functions, one reading the builder.
		let modules = Self.placeReachedApartAboveModules(rootAttribute: rootAttribute, publicMockBuildsItselfAgain: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "live_ApiBuilder: { App.Fake(id: $0) }"
		try await expectValues(of: output, modules: modules, pairs: [
			("App.Root.mock().h.hBuilder.instantiate().x.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock(\(builder)).x.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock(\(builder)).h.x.api.instantiate(7) is App.Fake", "true"),
			("App.Root.mock(\(builder)).h.hBuilder.instantiate().x.api.instantiate(7) is App.Fake", "true"),
			("App.Root.mock(\(builder)).h.hBuilder.instantiate().hBuilder.instantiate().x.api.instantiate(7) is App.Fake", "true"),
		])
		#expect(output.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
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
		            f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)? = nil,
		            x: X.SafeDIMockConfiguration = .init(),
		            h: H.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                f: f,
		                x: x,
		                h: h
		            )
		        }

		        var f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)? { __safeDI_storage.f }
		        var x: X.SafeDIMockConfiguration { __safeDI_storage.x }
		        var h: H.SafeDIMockConfiguration { __safeDI_storage.h }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?,
		                x: X.SafeDIMockConfiguration,
		                h: H.SafeDIMockConfiguration
		            ) {
		                self.f = f
		                self.x = x
		                self.h = h
		            }

		            let f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?
		            let x: X.SafeDIMockConfiguration
		            let h: H.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        live_ApiBuilder: ErasedInstantiator<Int, any Api>.Builder? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_live_ApiBuilder() -> F.SafeDIMockScope_Live_Api.__safeDI_Builder<any Api> {
		            .init(api: { _ in { __safeDI_api(id: $0) } })
		        }
		        func __safeDI_api(id: Int) -> Live {
		            Live(id: id)
		        }
		        func __safeDI_f(safeDIBuilder: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?) -> F {
		            _ = F.__safeDI_F_mock_6E7DEF09698D5E9F.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder(live_ApiBuilder ?? { __safeDI_api(id: $0) }) } else { F.__safeDI_mock(live_ApiBuilder: live_ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_live_ApiBuilder()) }
		        }
		        let f: F = __safeDI_f(safeDIBuilder: safeDIOverrides.f)
		        func __safeDI_x(safeDIOverrides: X.SafeDIMockConfiguration, __safeDI_isBeneathPublicMock: Bool) -> X {
		            let api: ErasedInstantiator<Int, any Api> = if __safeDI_isBeneathPublicMock, let live_ApiBuilder, safeDIOverrides.api == nil { ErasedInstantiator<Int, any Api>(live_ApiBuilder) } else { ErasedInstantiator<Int, any Api> {
		                __safeDI_api_(id: $0, safeDIBuilder: safeDIOverrides.api)
		            } }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(api) } else { X(api: api) }
		        }
		        func __safeDI_api_(id: Int, safeDIBuilder: ((Int) -> any Api)?) -> any Api {
		            if let safeDIBuilder { safeDIBuilder(id) } else { Live(id: id) }
		        }
		        let x: X = __safeDI_x(safeDIOverrides: safeDIOverrides.x, __safeDI_isBeneathPublicMock: false)
		        func __safeDI_h(__safeDI_entered: __safeDI_Entered<H.SafeDIMockConfiguration>) -> H {
		            let x: X = __safeDI_x(safeDIOverrides: __safeDI_entered.configuration.x, __safeDI_isBeneathPublicMock: true)
		            let hBuilder = Instantiator<H> {
		                __safeDI_h(__safeDI_entered: __safeDI_entered.entering(0, H.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(x, hBuilder) } else { H(x: x, hBuilder: hBuilder) }
		        }
		        let h: H = __safeDI_h(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.h))
		        return Root(f: f, x: x, h: h)
		    }
		}
		#endif

		#if DEBUG
		extension X {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            api: ((Int) -> any Api)? = nil,
		            _ safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                api: api,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var api: ((Int) -> any Api)? { __safeDI_storage.api }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                api: ((Int) -> any Api)?,
		                safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)?
		            ) {
		                self.api = api
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let api: ((Int) -> any Api)?
		            let safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)?
		        }
		    }
		}

		extension H {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            x: X.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((X, Instantiator<H>) -> H)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                x: x,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var x: X.SafeDIMockConfiguration { __safeDI_storage.x }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((X, Instantiator<H>) -> H)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                x: X.SafeDIMockConfiguration,
		                safeDIBuilder: ((X, Instantiator<H>) -> H)?
		            ) {
		                self.x = x
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let x: X.SafeDIMockConfiguration
		            let safeDIBuilder: ((X, Instantiator<H>) -> H)?
		        }
		    }
		}

		nonisolated final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    var configuration: Configuration {
		        if let kept { return kept }
		        let made = make()
		        kept = made
		        return made
		    }
		    private var kept: Configuration?
		    let make: () -> Configuration
		}
		nonisolated struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		nonisolated final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		nonisolated struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif

		""")
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_triesInlineBuiltPublicMocksPlaceBuilderBeforeBuildingFulfillersChildOnEveryLap_whenPublicMockBuildsItselfAgain(rootAttribute: String) async throws {
		// `H` builds itself again, and `Live` instantiates `Part`: `X`'s place beneath `H` returns what `mock()`'s builder
		// answers before it builds `Part`, on every lap.
		let modules = Self.placeReachedApartAboveModules(rootAttribute: rootAttribute, publicMockBuildsItselfAgain: true, fulfillerInstantiatesPart: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "live_ApiBuilder: { App.Fake(id: $0) }"
		try await expectValues(of: output, modules: modules, pairs: [
			("App.Root.mock().h.hBuilder.instantiate().x.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock(\(builder)).h.hBuilder.instantiate().x.api.instantiate(7) is App.Fake", "true"),
		])
		#expect(output.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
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
		            f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)? = nil,
		            x: X.SafeDIMockConfiguration = .init(),
		            h: H.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                f: f,
		                x: x,
		                h: h
		            )
		        }

		        var f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)? { __safeDI_storage.f }
		        var x: X.SafeDIMockConfiguration { __safeDI_storage.x }
		        var h: H.SafeDIMockConfiguration { __safeDI_storage.h }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?,
		                x: X.SafeDIMockConfiguration,
		                h: H.SafeDIMockConfiguration
		            ) {
		                self.f = f
		                self.x = x
		                self.h = h
		            }

		            let f: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?
		            let x: X.SafeDIMockConfiguration
		            let h: H.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        live_ApiBuilder: ErasedInstantiator<Int, any Api>.Builder? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_live_ApiBuilder() -> F.SafeDIMockScope_Live_Api.__safeDI_Builder<any Api> {
		            .init(api: { _ in { __safeDI_api(id: $0) } })
		        }
		        func __safeDI_api(id: Int) -> Live {
		            let part = Part()
		            return Live(id: id, part: part)
		        }
		        func __safeDI_f(safeDIBuilder: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> F)?) -> F {
		            _ = F.__safeDI_F_mock_6E7DEF09698D5E9F.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder(live_ApiBuilder ?? { __safeDI_api(id: $0) }) } else { F.__safeDI_mock(live_ApiBuilder: live_ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_live_ApiBuilder()) }
		        }
		        let f: F = __safeDI_f(safeDIBuilder: safeDIOverrides.f)
		        func __safeDI_x(safeDIOverrides: X.SafeDIMockConfiguration, __safeDI_isBeneathPublicMock: Bool) -> X {
		            let api: ErasedInstantiator<Int, any Api> = if __safeDI_isBeneathPublicMock, let live_ApiBuilder, safeDIOverrides.api.safeDIBuilder == nil { ErasedInstantiator<Int, any Api>(live_ApiBuilder) } else { ErasedInstantiator<Int, any Api> {
		                __safeDI_api_(id: $0, safeDIOverrides: safeDIOverrides.api)
		            } }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(api) } else { X(api: api) }
		        }
		        func __safeDI_api_(id: Int, safeDIOverrides: Live.SafeDIMockConfiguration) -> Live {
		            let part = if let safeDIBuilder = safeDIOverrides.part { safeDIBuilder() } else { Part() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(id, part) } else { Live(id: id, part: part) }
		        }
		        let x: X = __safeDI_x(safeDIOverrides: safeDIOverrides.x, __safeDI_isBeneathPublicMock: false)
		        func __safeDI_h(__safeDI_entered: __safeDI_Entered<H.SafeDIMockConfiguration>) -> H {
		            let x: X = __safeDI_x(safeDIOverrides: __safeDI_entered.configuration.x, __safeDI_isBeneathPublicMock: true)
		            let hBuilder = Instantiator<H> {
		                __safeDI_h(__safeDI_entered: __safeDI_entered.entering(0, H.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(x, hBuilder) } else { H(x: x, hBuilder: hBuilder) }
		        }
		        let h: H = __safeDI_h(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.h))
		        return Root(f: f, x: x, h: h)
		    }
		}
		#endif

		#if DEBUG
		extension Live {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            part: (() -> Part)? = nil,
		            _ safeDIBuilder: ((Int, Part) -> Live)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                part: part,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var part: (() -> Part)? { __safeDI_storage.part }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int, Part) -> Live)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                part: (() -> Part)?,
		                safeDIBuilder: ((Int, Part) -> Live)?
		            ) {
		                self.part = part
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let part: (() -> Part)?
		            let safeDIBuilder: ((Int, Part) -> Live)?
		        }
		    }
		}

		extension X {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            api: Live.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                api: api,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var api: Live.SafeDIMockConfiguration { __safeDI_storage.api }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                api: Live.SafeDIMockConfiguration,
		                safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)?
		            ) {
		                self.api = api
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let api: Live.SafeDIMockConfiguration
		            let safeDIBuilder: ((ErasedInstantiator<Int, any Api>) -> X)?
		        }
		    }
		}

		extension H {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            x: X.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((X, Instantiator<H>) -> H)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                x: x,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var x: X.SafeDIMockConfiguration { __safeDI_storage.x }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((X, Instantiator<H>) -> H)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                x: X.SafeDIMockConfiguration,
		                safeDIBuilder: ((X, Instantiator<H>) -> H)?
		            ) {
		                self.x = x
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let x: X.SafeDIMockConfiguration
		            let safeDIBuilder: ((X, Instantiator<H>) -> H)?
		        }
		    }
		}

		nonisolated final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    var configuration: Configuration {
		        if let kept { return kept }
		        let made = make()
		        kept = made
		        return made
		    }
		    private var kept: Configuration?
		    let make: () -> Configuration
		}
		nonisolated struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		nonisolated final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		nonisolated struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif

		""")
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsEachRootsPlaceWithTheBuilderItsRouteReads_whenAnotherMockRootBuildsThePlaceBesideNoPublicMock(rootAttribute: String) async throws {
		// `Other` builds `X` and calls `F` as `Root` does, but no `H`: its world reads no builder from above, and both roots
		// are named alike from the module's worlds.
		let modules = Self.placeReachedApartAboveModules(rootAttribute: rootAttribute, besideRootWithoutPublicMock: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "live_ApiBuilder: { App.Fake(id: $0) }"
		try await expectValues(of: output, modules: modules, pairs: [
			("App.Root.mock(\(builder)).x.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock(\(builder)).h.x.api.instantiate(7) is App.Fake", "true"),
			("App.Other.mock().x.api.instantiate(7) is App.Live", "true"),
			("App.Other.mock(\(builder)).x.api.instantiate(7) is App.Live", "true"),
			("App.Other.mock(\(builder)).f.api.instantiate(7) is App.Fake", "true"),
		])
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsInlineBuiltPublicMocksPlaceWithBuilder_whenTypeAboveThePublicMockIsBuiltInsideAndOutsideSendableFunction(rootAttribute: String) async throws {
		let modules = Self.reachedApartInSendableFunctionModules(rootAttribute: rootAttribute)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "live_ApiSendableBuilder: { App.Fake(id: $0) }"
		try await expectValues(of: output, modules: modules, pairs: [
			("App.Root.mock().x.gBuilder.instantiate().api.instantiate(7) is App.Live", "true"),
			("App.Root.mock().xBuilder.instantiate().gBuilder.instantiate().api.instantiate(7) is App.Live", "true"),
			("App.Root.mock(\(builder)).x.gBuilder.instantiate().api.instantiate(7) is App.Fake", "true"),
			("App.Root.mock(\(builder)).xBuilder.instantiate().gBuilder.instantiate().api.instantiate(7) is App.Fake", "true"),
			("App.Root.mock(\(builder)).f.api.instantiate(7) is App.Fake", "true"),
		])
	}

	/// `G`'s place, a plain `ErasedInstantiator`, is built inside `X`'s `@Sendable` function on one route and outside on the
	/// other, so it reads the plain builder `mock()` takes outside the `@Sendable` function only, as 2.4.5 writes it: each
	/// route's body is a variant of its own family, which reads the builder of that family.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsPlainBuilderOutsideSendableFunctionOnly_whenInlinePlaceOfPlainFamilyIsBuiltInsideAndOutsideSendableFunction() async throws {
		let modules = Self.builtInsideAndOutsideSendableFunctionModules()
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "live_ApiBuilder: { App.Fake(id: $0) }"
		try await expectValues(of: output, modules: modules, pairs: [
			("App.Root.mock().x.g.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock().xBuilder.instantiate().g.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock(\(builder)).x.g.api.instantiate(7) is App.Fake", "true"),
			("App.Root.mock(\(builder)).xBuilder.instantiate().g.api.instantiate(7) is App.Live", "true"),
			("App.Root.mock(\(builder)).f.api.instantiate(7) is App.Fake", "true"),
		])
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsPlaceOfPublicMockBuiltInlineInsideFillWithBuilder_whenBuilderIsPassed(rootAttribute: String) async throws {
		let modules = Self.insideFillModules(rootAttribute: rootAttribute)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		try await expectValues(of: output, modules: modules, pairs: [
			("(App.Root.mock().f.api as! App.Live).g.store is App.LiveStore", "true"),
			("(App.Root.mock(storeBuilder: { App.FakeStore() }).f.api as! App.Live).g.store is App.FakeStore", "true"),
			("App.Root.mock(storeBuilder: { App.FakeStore() }).h.store is App.FakeStore", "true"),
		])
	}

	@Test(arguments: Self.inlineBuildingRootAttributes, WrappedPlace.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsWrappedPlaceOfPublicMockBuiltInlineInsideFillWithBuilder_whenBuilderIsPassed(rootAttribute: String, place: WrappedPlace) async throws {
		let modules = Self.wrappedPlaceInsideFillModules(rootAttribute: rootAttribute, place: place)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "\(place.builderLabel): \(place.closure(building: "Fake"))"
		try await expectValues(of: output, modules: modules, pairs: [
			("\(place.read(from: "(App.Root.mock().f.shell as! App.Shell).g")) is App.Live", "true"),
			("\(place.read(from: "(App.Root.mock(\(builder)).f.shell as! App.Shell).g")) is App.Fake", "true"),
			("\(place.read(from: "App.Root.mock(\(builder)).h")) is App.Fake", "true"),
		])
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsFulfillersChildBeforeReadingBuilder_whenConstantPlaceOfPublicMockBuiltInlineInsideFillHasOne(rootAttribute: String) async throws {
		// `G`'s place of `any Store` inside `F`'s fill is a constant whose fulfiller, `LiveStore`, instantiates `Part`: its
		// function builds `Part` before its construction reads `mock()`'s builder, as 2.4.5 builds a constant.
		let modules = Self.insideFillModules(rootAttribute: rootAttribute, fulfillerInstantiatesPart: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		try await expectValues(of: output, modules: modules, pairs: [
			("(App.Root.mock().f.api as! App.Live).g.store is App.LiveStore", "true"),
			("(App.Root.mock(storeBuilder: { App.FakeStore() }).f.api as! App.Live).g.store is App.FakeStore", "true"),
		])
		#expect(output.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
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
		            f: ((@escaping () -> any Api) -> F)? = nil,
		            h: ((@escaping () -> any Store) -> H)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                f: f,
		                h: h
		            )
		        }

		        var f: ((@escaping () -> any Api) -> F)? { __safeDI_storage.f }
		        var h: ((@escaping () -> any Store) -> H)? { __safeDI_storage.h }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                f: ((@escaping () -> any Api) -> F)?,
		                h: ((@escaping () -> any Store) -> H)?
		            ) {
		                self.f = f
		                self.h = h
		            }

		            let f: ((@escaping () -> any Api) -> F)?
		            let h: ((@escaping () -> any Store) -> H)?
		        }
		    }

		    static func mock(
		        apiBuilder: (() -> any Api)? = nil,
		        storeBuilder: (() -> any Store)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_apiBuilder() -> F.SafeDIMockScope_Api.__safeDI_Builder<any Api> {
		            .init(api: { _ in __safeDI_api() })
		        }
		        func __safeDI_api() -> Live {
		            let g: G = __safeDI_g()
		            return Live(g: g)
		        }
		        func __safeDI_g() -> G {
		            let store: any Store = if let storeBuilder { storeBuilder() } else { __safeDI_store() }
		            return G(store: store)
		        }
		        func __safeDI_store() -> LiveStore {
		            let part = Part()
		            return LiveStore(part: part)
		        }
		        func __safeDI_f(safeDIBuilder: ((@escaping () -> any Api) -> F)?) -> F {
		            _ = F.__safeDI_F_mock_F36D0F7C91F31D49.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder({ if let apiBuilder { apiBuilder() } else { __safeDI_api() } }) } else { F.__safeDI_mock(apiBuilder: apiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_apiBuilder()) }
		        }
		        let f: F = __safeDI_f(safeDIBuilder: safeDIOverrides.f)
		        func __safeDI_storeBuilder() -> H.SafeDIMockScope_Store.__safeDI_Builder<any Store> {
		            .init(store: { _ in __safeDI_store() })
		        }
		        func __safeDI_h(safeDIBuilder: ((@escaping () -> any Store) -> H)?) -> H {
		            _ = H.__safeDI_H_mock_5B9660B31BDEEBCA.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder({ if let storeBuilder { storeBuilder() } else { __safeDI_store() } }) } else { H.__safeDI_mock(storeBuilder: storeBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_storeBuilder()) }
		        }
		        let h: H = __safeDI_h(safeDIBuilder: safeDIOverrides.h)
		        return Root(f: f, h: h)
		    }
		}
		#endif
		""")
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_triesWrappedPlaceBuilderBeforeBuildingFulfillersChild_whenPublicMockIsBuiltInlineInsideFillInErasedInstantiatorForm(rootAttribute: String) async throws {
		let place = WrappedPlace.erasedInstantiator
		// `G`'s place inside `F`'s fill, which no override reaches, is held in this wrapper's form, and `Live` instantiates
		// `Part`: the place's function returns what `mock()`'s builder answers before it builds `Part`.
		// `SendableErasedInstantiator` is left out: with `Part` beneath `Live`, `Root`'s mock refuses this graph
		// ("mock built after records refused (publicMockCallFills)"), on 2.x's base before this change as well.
		let modules = Self.wrappedPlaceInsideFillModules(rootAttribute: rootAttribute, place: place, fulfillerInstantiatesPart: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "\(place.builderLabel): \(place.closure(building: "Fake"))"
		try await expectValues(of: output, modules: modules, pairs: [
			("\(place.read(from: "(App.Root.mock().f.shell as! App.Shell).g")) is App.Live", "true"),
			("\(place.read(from: "(App.Root.mock(\(builder)).f.shell as! App.Shell).g")) is App.Fake", "true"),
		])
		#expect(output.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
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
		            f: ((@escaping () -> any Container) -> F)? = nil,
		            h: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> H)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                f: f,
		                h: h
		            )
		        }

		        var f: ((@escaping () -> any Container) -> F)? { __safeDI_storage.f }
		        var h: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> H)? { __safeDI_storage.h }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                f: ((@escaping () -> any Container) -> F)?,
		                h: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> H)?
		            ) {
		                self.f = f
		                self.h = h
		            }

		            let f: ((@escaping () -> any Container) -> F)?
		            let h: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> H)?
		        }
		    }

		    static func mock(
		        containerBuilder: (() -> any Container)? = nil,
		        live_ApiBuilder: ErasedInstantiator<Int, any Api>.Builder? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_containerBuilder() -> F.SafeDIMockScope_Container.__safeDI_Builder<any Container> {
		            .init(shell: { _ in __safeDI_shell() })
		        }
		        func __safeDI_shell() -> Shell {
		            let g: G = __safeDI_g()
		            return Shell(g: g)
		        }
		        func __safeDI_g() -> G {
		            let clock = Clock()
		            let api: ErasedInstantiator<Int, any Api> = if let live_ApiBuilder { ErasedInstantiator<Int, any Api>(live_ApiBuilder) } else { ErasedInstantiator<Int, any Api> {
		                __safeDI_api(id: $0)
		            } }
		            return G(clock: clock, api: api)
		        }
		        func __safeDI_api(id: Int) -> Live {
		            let part = Part()
		            return Live(id: id, part: part)
		        }
		        func __safeDI_f(safeDIBuilder: ((@escaping () -> any Container) -> F)?) -> F {
		            _ = F.__safeDI_F_mock_4CE6F56DA5B7600F.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder({ if let containerBuilder { containerBuilder() } else { __safeDI_shell() } }) } else { F.__safeDI_mock(containerBuilder: containerBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_containerBuilder()) }
		        }
		        let f: F = __safeDI_f(safeDIBuilder: safeDIOverrides.f)
		        func __safeDI_live_ApiBuilder() -> H.SafeDIMockScope_Live_Api.__safeDI_Builder<any Api> {
		            .init(api: { _ in { __safeDI_api(id: $0) } })
		        }
		        func __safeDI_h(safeDIBuilder: ((@escaping ErasedInstantiator<Int, any Api>.Builder) -> H)?) -> H {
		            _ = H.__safeDI_H_mock_93C5717FF05D564B.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder(live_ApiBuilder ?? { __safeDI_api(id: $0) }) } else { H.__safeDI_mock(live_ApiBuilder: live_ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_live_ApiBuilder()) }
		        }
		        let h: H = __safeDI_h(safeDIBuilder: safeDIOverrides.h)
		        return Root(f: f, h: h)
		    }
		}
		#endif
		""")
	}

	@Test(arguments: Self.inlineBuildingRootAttributes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_triesWrappedPlaceBuilderBeforeBuildingFulfillersChild_whenPublicMockIsBuiltInlineInsideFillInLazilyInstantiatedForm(rootAttribute: String) async throws {
		let place = WrappedPlace.lazilyInstantiated
		// `G`'s place inside `F`'s fill, which no override reaches, is held in this wrapper's form, and `Live` instantiates
		// `Part`: the place's function returns what `mock()`'s builder answers before it builds `Part`.
		// `SendableErasedInstantiator` is left out: with `Part` beneath `Live`, `Root`'s mock refuses this graph
		// ("mock built after records refused (publicMockCallFills)"), on 2.x's base before this change as well.
		let modules = Self.wrappedPlaceInsideFillModules(rootAttribute: rootAttribute, place: place, fulfillerInstantiatesPart: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let builder = "\(place.builderLabel): \(place.closure(building: "Fake"))"
		try await expectValues(of: output, modules: modules, pairs: [
			("\(place.read(from: "(App.Root.mock().f.shell as! App.Shell).g")) is App.Live", "true"),
			("\(place.read(from: "(App.Root.mock(\(builder)).f.shell as! App.Shell).g")) is App.Fake", "true"),
		])
		#expect(output.modules["App"]?.generatedFiles.values.first == generatedFileHeader + """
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
		            f: ((@escaping () -> any Container) -> F)? = nil,
		            h: ((@escaping () -> any Api) -> H)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                f: f,
		                h: h
		            )
		        }

		        var f: ((@escaping () -> any Container) -> F)? { __safeDI_storage.f }
		        var h: ((@escaping () -> any Api) -> H)? { __safeDI_storage.h }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                f: ((@escaping () -> any Container) -> F)?,
		                h: ((@escaping () -> any Api) -> H)?
		            ) {
		                self.f = f
		                self.h = h
		            }

		            let f: ((@escaping () -> any Container) -> F)?
		            let h: ((@escaping () -> any Api) -> H)?
		        }
		    }

		    static func mock(
		        containerBuilder: (() -> any Container)? = nil,
		        live_ApiBuilder: (() -> any Api)? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_containerBuilder() -> F.SafeDIMockScope_Container.__safeDI_Builder<any Container> {
		            .init(shell: { _ in __safeDI_shell() })
		        }
		        func __safeDI_shell() -> Shell {
		            let g: G = __safeDI_g()
		            return Shell(g: g)
		        }
		        func __safeDI_g() -> G {
		            let clock = Clock()
		            let api: LazilyInstantiated<any Api> = if let live_ApiBuilder { LazilyInstantiated<any Api> { live_ApiBuilder() } } else { LazilyInstantiated<any Api>(__safeDI_api) }
		            return G(clock: clock, api: api)
		        }
		        func __safeDI_api() -> Live {
		            let part = Part()
		            return Live(part: part)
		        }
		        func __safeDI_f(safeDIBuilder: ((@escaping () -> any Container) -> F)?) -> F {
		            _ = F.__safeDI_F_mock_4CE6F56DA5B7600F.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder({ if let containerBuilder { containerBuilder() } else { __safeDI_shell() } }) } else { F.__safeDI_mock(containerBuilder: containerBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_containerBuilder()) }
		        }
		        let f: F = __safeDI_f(safeDIBuilder: safeDIOverrides.f)
		        func __safeDI_live_ApiBuilder() -> H.SafeDIMockScope_Live_Api.__safeDI_Builder<any Api> {
		            .init(api: { _ in __safeDI_api() })
		        }
		        func __safeDI_h(safeDIBuilder: ((@escaping () -> any Api) -> H)?) -> H {
		            _ = H.__safeDI_H_mock_713739DB875A76C4.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return if let safeDIBuilder { safeDIBuilder({ if let live_ApiBuilder { live_ApiBuilder() } else { __safeDI_api() } }) } else { H.__safeDI_mock(live_ApiBuilder: live_ApiBuilder.map { .init(__safeDI_noScope: $0) } ?? __safeDI_live_ApiBuilder()) }
		        }
		        let h: H = __safeDI_h(safeDIBuilder: safeDIOverrides.h)
		        return Root(f: f, h: h)
		    }
		}
		#endif
		""")
	}

	/// `G`'s place inside `F`'s fill, built inline, closes the cycle through `Live` again, which `Root`'s own `g` builds too:
	/// the records lay the root out, the fill entering the mock's one function of each node of the cycle with no override,
	/// and the mock builds the walk's values, `mock()`'s builder and `g`'s override included.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootBuildsTypeWhoseCycleThePublicMocksFillBuildsToo() async throws {
		let modules = Self.cycleBesideFillModules()
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation)
		#expect(compilation.failure == nil, "\(compilation.failure.map { "\($0)" } ?? "")")
		guard compilation.failure == nil else { return }
		try await RecordedMockValues.expect(
			.text("""
			probe App.Root.mock()
			<1> Root
			  f: <2> F
			    api: ErasedInstantiator<Int, Api> (not traversed)
			  g: <3> G
			    api: ErasedInstantiator<Int, Api> (not traversed)
			probe (App.Root.mock().g.api.instantiate(7) as! App.Live).gBuilder.instantiate()
			<1> G
			  api: ErasedInstantiator<Int, Api> (not traversed)
			probe ((App.Root.mock().g.api.instantiate(7) as! App.Live).gBuilder.instantiate().api.instantiate(8) as! App.Live).gBuilder.instantiate()
			<1> G
			  api: ErasedInstantiator<Int, Api> (not traversed)
			probe ((App.Root.mock().f.api.instantiate(7) as! App.Live).gBuilder.instantiate().api.instantiate(8) as! App.Live).gBuilder.instantiate().api.instantiate(9)
			<1> Live
			  id: Int 9
			  gBuilder: Instantiator<G>
			    instantiate(): <2> G
			      api: ErasedInstantiator<Int, Api> (not traversed)
			    instantiate() again: <3> G
			      api: ErasedInstantiator<Int, Api> (not traversed)
			probe App.Root.mock(live_ApiBuilder: { App.Fake(id: $0) }).g.api.instantiate(7)
			<1> Fake
			  id: Int 7
			probe App.Root.mock(live_ApiBuilder: { App.Fake(id: $0) }).f.api.instantiate(7)
			<1> Fake
			  id: Int 7
			probe ((App.Root.mock(safeDIOverrides: .init(g: .init(api: .init({ App.Live(id: $0 + 100, gBuilder: $1) })))).g.api.instantiate(7) as! App.Live).gBuilder.instantiate().api.instantiate(8) as! App.Live).gBuilder.instantiate().api.instantiate(9)
			<1> Live
			  id: Int 109
			  gBuilder: Instantiator<G>
			    instantiate(): <2> G
			      api: ErasedInstantiator<Int, Api> (not traversed)
			    instantiate() again: <3> G
			      api: ErasedInstantiator<Int, Api> (not traversed)
			probe ((App.Root.mock(safeDIOverrides: .init(g: .init(api: .init({ App.Live(id: $0 + 100, gBuilder: $1) })))).f.api.instantiate(7) as! App.Live).gBuilder.instantiate().api.instantiate(8))
			<1> Live
			  id: Int 8
			  gBuilder: Instantiator<G>
			    instantiate(): <2> G
			      api: ErasedInstantiator<Int, Api> (not traversed)
			    instantiate() again: <3> G
			      api: ErasedInstantiator<Int, Api> (not traversed)

			"""),
			of: DifferentialValuePath(output: output, modules: modules),
			probes: [
				DifferentialValueProbe("App.Root.mock()"),
				DifferentialValueProbe("(App.Root.mock().g.api.instantiate(7) as! App.Live).gBuilder.instantiate()"),
				DifferentialValueProbe("((App.Root.mock().g.api.instantiate(7) as! App.Live).gBuilder.instantiate().api.instantiate(8) as! App.Live).gBuilder.instantiate()"),
				DifferentialValueProbe("((App.Root.mock().f.api.instantiate(7) as! App.Live).gBuilder.instantiate().api.instantiate(8) as! App.Live).gBuilder.instantiate().api.instantiate(9)"),
				DifferentialValueProbe("App.Root.mock(live_ApiBuilder: { App.Fake(id: $0) }).g.api.instantiate(7)"),
				DifferentialValueProbe("App.Root.mock(live_ApiBuilder: { App.Fake(id: $0) }).f.api.instantiate(7)"),
				DifferentialValueProbe("((App.Root.mock(safeDIOverrides: .init(g: .init(api: .init({ App.Live(id: $0 + 100, gBuilder: $1) })))).g.api.instantiate(7) as! App.Live).gBuilder.instantiate().api.instantiate(8) as! App.Live).gBuilder.instantiate().api.instantiate(9)"),
				DifferentialValueProbe("((App.Root.mock(safeDIOverrides: .init(g: .init(api: .init({ App.Live(id: $0 + 100, gBuilder: $1) })))).f.api.instantiate(7) as! App.Live).gBuilder.instantiate().api.instantiate(8))"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	/// `G` of the cycle beside `F`'s fill also builds itself: a `G` that `Root`'s `g` builds through that builder reads
	/// `g`'s overrides, the nearest place of its type, as 2.4.5 does, and as the same `Root` without `F` does, whose
	/// mock has no fill. The walk is no independent answer here, since it builds this mock's cycle from the records too.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsValuesOfRootWithoutTheFill_whenTypeOfCycleThePublicMocksFillBuildsTooBuildsItself() async throws {
		let modules = Self.cycleBesideFillModules(gBuildsItself: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation)
		#expect(compilation.failure == nil, "\(compilation.failure.map { "\($0)" } ?? "")")
		guard compilation.failure == nil else { return }
		let modulesWithoutFill = Self.cycleBesideFillModules(gBuildsItself: true, rootCallsF: false)
		let outputWithoutFill = try await executeSafeDIToolMultiModuleTest(modules: modulesWithoutFill, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let overridden = "App.Root.mock(safeDIOverrides: .init(g: .init(api: .init({ App.Live(id: $0 + 100, gBuilder: $1) }))))"
		try await RecordedMockValues.expect(
			.text("""
			probe App.Root.mock().g
			<1> G
			  api: ErasedInstantiator<Int, Api> (not traversed)
			  gBuilder: Instantiator<G>
			    instantiate(): <2> G
			      api: ErasedInstantiator<Int, Api> (not traversed)
			      gBuilder: Instantiator<G>
			        instantiate(): <3> G
			          api: ErasedInstantiator<Int, Api> (not traversed)
			          gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			        instantiate() again: <4> G
			          api: ErasedInstantiator<Int, Api> (not traversed)
			          gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			    instantiate() again: <5> G
			      api: ErasedInstantiator<Int, Api> (not traversed)
			      gBuilder: Instantiator<G>
			        instantiate(): <6> G
			          api: ErasedInstantiator<Int, Api> (not traversed)
			          gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			probe App.Root.mock(safeDIOverrides: .init(g: .init(api: .init({ App.Live(id: $0 + 100, gBuilder: $1) })))).g.gBuilder.instantiate().api.instantiate(7)
			<1> Live
			  id: Int 107
			  gBuilder: Instantiator<G>
			    instantiate(): <2> G
			      api: ErasedInstantiator<Int, Api> (not traversed)
			      gBuilder: Instantiator<G>
			        instantiate(): <3> G
			          api: ErasedInstantiator<Int, Api> (not traversed)
			          gBuilder: Instantiator<G>
			            instantiate(): <4> G
			              api: ErasedInstantiator<Int, Api> (not traversed)
			              gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			            instantiate() again: <5> G
			              api: ErasedInstantiator<Int, Api> (not traversed)
			              gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			        instantiate() again: <6> G
			          api: ErasedInstantiator<Int, Api> (not traversed)
			          gBuilder: Instantiator<G>
			            instantiate(): <7> G
			              api: ErasedInstantiator<Int, Api> (not traversed)
			              gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			    instantiate() again: <8> G
			      api: ErasedInstantiator<Int, Api> (not traversed)
			      gBuilder: Instantiator<G>
			        instantiate(): <9> G
			          api: ErasedInstantiator<Int, Api> (not traversed)
			          gBuilder: Instantiator<G>
			            instantiate(): <10> G
			              api: ErasedInstantiator<Int, Api> (not traversed)
			              gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			probe App.Root.mock(safeDIOverrides: .init(g: .init(api: .init({ App.Live(id: $0 + 100, gBuilder: $1) })))).g.gBuilder.instantiate().gBuilder.instantiate().api.instantiate(8)
			<1> Live
			  id: Int 108
			  gBuilder: Instantiator<G>
			    instantiate(): <2> G
			      api: ErasedInstantiator<Int, Api> (not traversed)
			      gBuilder: Instantiator<G>
			        instantiate(): <3> G
			          api: ErasedInstantiator<Int, Api> (not traversed)
			          gBuilder: Instantiator<G>
			            instantiate(): <4> G
			              api: ErasedInstantiator<Int, Api> (not traversed)
			              gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			            instantiate() again: <5> G
			              api: ErasedInstantiator<Int, Api> (not traversed)
			              gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			        instantiate() again: <6> G
			          api: ErasedInstantiator<Int, Api> (not traversed)
			          gBuilder: Instantiator<G>
			            instantiate(): <7> G
			              api: ErasedInstantiator<Int, Api> (not traversed)
			              gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			    instantiate() again: <8> G
			      api: ErasedInstantiator<Int, Api> (not traversed)
			      gBuilder: Instantiator<G>
			        instantiate(): <9> G
			          api: ErasedInstantiator<Int, Api> (not traversed)
			          gBuilder: Instantiator<G>
			            instantiate(): <10> G
			              api: ErasedInstantiator<Int, Api> (not traversed)
			              gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			probe ((App.Root.mock(safeDIOverrides: .init(g: .init(api: .init({ App.Live(id: $0 + 100, gBuilder: $1) })))).g.api.instantiate(7) as! App.Live).gBuilder.instantiate().api.instantiate(8) as! App.Live).gBuilder.instantiate().gBuilder.instantiate().api.instantiate(9)
			<1> Live
			  id: Int 109
			  gBuilder: Instantiator<G>
			    instantiate(): <2> G
			      api: ErasedInstantiator<Int, Api> (not traversed)
			      gBuilder: Instantiator<G>
			        instantiate(): <3> G
			          api: ErasedInstantiator<Int, Api> (not traversed)
			          gBuilder: Instantiator<G>
			            instantiate(): <4> G
			              api: ErasedInstantiator<Int, Api> (not traversed)
			              gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			            instantiate() again: <5> G
			              api: ErasedInstantiator<Int, Api> (not traversed)
			              gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			        instantiate() again: <6> G
			          api: ErasedInstantiator<Int, Api> (not traversed)
			          gBuilder: Instantiator<G>
			            instantiate(): <7> G
			              api: ErasedInstantiator<Int, Api> (not traversed)
			              gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)
			    instantiate() again: <8> G
			      api: ErasedInstantiator<Int, Api> (not traversed)
			      gBuilder: Instantiator<G>
			        instantiate(): <9> G
			          api: ErasedInstantiator<Int, Api> (not traversed)
			          gBuilder: Instantiator<G>
			            instantiate(): <10> G
			              api: ErasedInstantiator<Int, Api> (not traversed)
			              gBuilder: Instantiator<G> (not called: G.gBuilder is being called twice on this path)

			"""),
			of: DifferentialValuePath(output: output, modules: modules),
			probes: [
				DifferentialValueProbe("App.Root.mock().g"),
				DifferentialValueProbe("\(overridden).g.gBuilder.instantiate().api.instantiate(7)"),
				DifferentialValueProbe("\(overridden).g.gBuilder.instantiate().gBuilder.instantiate().api.instantiate(8)"),
				DifferentialValueProbe("((\(overridden).g.api.instantiate(7) as! App.Live).gBuilder.instantiate().api.instantiate(8) as! App.Live).gBuilder.instantiate().gBuilder.instantiate().api.instantiate(9)"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsInlineBuiltPublicMocksPlaceWithBuilder_whenTypeBesideItIsBuiltBothInsideAndOutsideThePublicMock() async throws {
		// `Root` builds `Shared` itself and `G` builds it again inline, so `Shared` and its `leaf` are reached beneath `G` and
		// beneath no public mock, but `mock()` takes no builder of either's type, so neither route reads one, and `G`'s place
		// `service` still reads the builder.
		let modules = Self.sharedBesideInlineModules()
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		try await expectValues(of: output, modules: modules, pairs: [
			("App.Root.mock().g.service is App.Live", "true"),
			("App.Root.mock(apiBuilder: { App.Fake() }).g.service is App.Fake", "true"),
			("App.Root.mock(apiBuilder: { App.Fake() }).f.api is App.Fake", "true"),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsInlineBuiltPublicMocksPlaceWithBuilder_whenTypeBeneathReceivesThePlaceUnderAnotherLabel() async throws {
		// `Renamer`, beneath `G`, receives `G`'s place `api` as `renamed`: an alias of the hole type `mock()` takes a builder
		// of, which builds nothing, so it reads the place's value rather than the builder, and `G`'s place still reads it.
		let modules = Self.modules(rootAttribute: "@Instantiable(generateMock: true)", renamesPlace: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)
		try await expectValues(of: output, modules: modules, pairs: [
			("App.Root.mock().g.renamer.renamed is App.Live", "true"),
			("App.Root.mock(apiBuilder: { App.Fake() }).g.api is App.Fake", "true"),
			("App.Root.mock(apiBuilder: { App.Fake() }).g.renamer.renamed is App.Fake", "true"),
		])
	}

	// MARK: Tests – work

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func mock_resolvesWhatPublicMocksModuleSeesOncePerWalk_whenInlineBuiltPublicMockHoldsManyPlaces() async throws {
		// `G`, built inline by `Root`'s mock, holds one place beside `api` or twenty: the walk of the places built inline
		// asked at each scope beneath `G` whether `Feat` sees its type, and resolved what `Feat` sees again each time.
		var resolutions = [Int]()
		for leafCount in [1, 20] {
			let modules = Self.modules(rootAttribute: "@Instantiable(generateMock: true)", leafCountOfG: leafCount)
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			var resolved = 0
			for work in workTotals.recorded where work.step == .resolvingWhatAPublicMocksModuleSees {
				resolved += work.elementCount
			}
			resolutions.append(resolved)
		}
		#expect(resolutions == [1, 1])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The calling mock that builds `G` inline: an internal one. A `.public` mock calls `G`'s public mock instead, since it
	/// takes a required builder as a struct with no member for a place it would build inline
	/// (`DependencyTreeGenerator.publicMockCalls`), which the graph fuzzer's seed 763 checks.
	private static let inlineBuildingRootAttributes = ["@Instantiable(generateMock: true)"]

	/// Compares what each probe's first expression evaluates to in the generated mocks with its second.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValues(of output: MultiModuleTestOutput, modules: [ModuleFixture], pairs: [(String, String)]) async throws {
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation)
		#expect(compilation.failure == nil, "\(compilation.failure.map { "\($0)" } ?? "")")
		guard compilation.failure == nil else { return }
		let graph = DifferentialValueGraph(
			name: "",
			path: try DifferentialValuePath(output: output, modules: modules),
			probePairs: pairs.map { DifferentialValueProbePair(name: $0.0, featureExpression: $0.0, knownRightExpression: $0.1) },
		)
		let comparisons = try #require(try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete))
		for comparison in comparisons {
			let result = try comparison.result.get()
			for difference in result.differences {
				Issue.record("The mock builds another value than expected for \(difference)\n\(result.report)")
			}
		}
	}

	/// `Root`, in module `App`, instantiates `F` and `G` of module `Feat`, each holding `api` in `place`'s form, which only
	/// `App`'s `Live` fulfills. `F`'s initializer is internal, so `Root`'s mock calls `F`'s mock and fills `api`, taking
	/// the builder of its hole type; `G`'s is public, so the mock builds `G` inline.
	/// Where `fulfillerInstantiatesPart`, `Live` instantiates `Part`.
	private static func wrappedPlaceModules(rootAttribute: String, place: WrappedPlace, fulfillerInstantiatesPart: Bool = false) -> [ModuleFixture] {
		let types = [("F", ""), ("G", "public ")].map { name, access in
			"""
			@Instantiable(generateMock: .public)
			public final class \(name): Instantiable {
			    \(access)init(\(place.parameter)) {
			        self.api = api
			    }

			    \(place.declaration)
			}
			"""
		}
		return [
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": (["import SafeDI\n\npublic protocol Api {}"] + types).joined(separator: "\n\n"),
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Feat
				import SafeDI

				\(place.live(instantiatingPart: fulfillerInstantiatesPart))

				public final class Fake: Api, Sendable {
				    public init(id: Int) {}
				}

				public final class Other: Api, Sendable {
				    public init(id: Int) {}
				}

				\(rootAttribute)
				public final class Root: Instantiable {
				    public init(f: F, g: G) {
				        self.f = f
				        self.g = g
				    }

				    @Instantiated public let f: F
				    @Instantiated public let g: G
				}
				""",
			], dependencies: ["Feat"]),
		]
	}

	/// `Root`, in module `App`, instantiates `F` and `G` of module `Feat`, each holding an erased instantiator of `any Api`
	/// that forwards an `id` and a `name`, which only `App`'s `Live` fulfills. `F`'s initializer is internal, so `Root`'s
	/// mock calls `F`'s mock and fills `api`, taking the builder of its hole type, which takes both forwarded values as one
	/// tuple; `G`'s is public, so the mock builds `G` inline, and `G`'s place calls that builder with the tuple.
	/// Where `fulfillerInstantiatesPart`, `Live` instantiates `Part`.
	private static func twoForwardsModules(rootAttribute: String, fulfillerInstantiatesPart: Bool = false) -> [ModuleFixture] {
		let live = fulfillerInstantiatesPart
			? """
			@Instantiable
			public final class Live: Api, Instantiable, Sendable {
			    public init(name: String, id: Int, part: Part) {
			        self.name = name
			        self.id = id
			        self.part = part
			    }

			    @Forwarded public let name: String
			    @Forwarded public let id: Int
			    @Instantiated public let part: Part
			}

			\(part)
			"""
			: """
			@Instantiable
			public final class Live: Api, Instantiable, Sendable {
			    public init(name: String, id: Int) {
			        self.name = name
			        self.id = id
			    }

			    @Forwarded public let name: String
			    @Forwarded public let id: Int
			}
			"""
		let types = [("F", ""), ("G", "public ")].map { name, access in
			"""
			@Instantiable(generateMock: .public)
			public final class \(name): Instantiable {
			    \(access)init(api: ErasedInstantiator<(id: Int, name: String), any Api>) {
			        self.api = api
			    }

			    @Instantiated(fulfilledByType: "Live") public let api: ErasedInstantiator<(id: Int, name: String), any Api>
			}
			"""
		}
		return [
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": (["import SafeDI\n\npublic protocol Api {}"] + types).joined(separator: "\n\n"),
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Feat
				import SafeDI

				\(live)

				public final class Fake: Api, Sendable {
				    public init(id: Int, name: String) {
				        self.id = id
				        self.name = name
				    }

				    public let id: Int
				    public let name: String
				}

				\(rootAttribute)
				public final class Root: Instantiable {
				    public init(f: F, g: G) {
				        self.f = f
				        self.g = g
				    }

				    @Instantiated public let f: F
				    @Instantiated public let g: G
				}
				""",
			], dependencies: ["Feat"]),
		]
	}

	/// `Root`, in module `App`, instantiates `F` and `X` of module `Feat`, and `H`, whose public mock instantiates `X` too.
	/// `X` instantiates `G`, and `F` and `G` each hold an erased instantiator of `any Api` that only `App`'s `Live` fulfills.
	/// `F`'s initializer is internal, so `Root`'s mock calls `F`'s mock and fills `api`, taking the builder of its hole type;
	/// `G`'s and `H`'s are public, so the mock builds them inline. `X`'s place of `G` is reached outside any public mock and
	/// beneath `H`, but `G`'s place reads the builder beneath `G` on both routes.
	private static func reachedApartAboveModules(rootAttribute: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable(generateMock: .public)
				public final class F: Instantiable {
				    init(api: ErasedInstantiator<Int, any Api>) {
				        self.api = api
				    }

				    @Instantiated(fulfilledByType: "Live") public let api: ErasedInstantiator<Int, any Api>
				}

				@Instantiable(generateMock: .public)
				public final class G: Instantiable {
				    public init(api: ErasedInstantiator<Int, any Api>) {
				        self.api = api
				    }

				    @Instantiated(fulfilledByType: "Live") public let api: ErasedInstantiator<Int, any Api>
				}

				@Instantiable
				public final class X: Instantiable {
				    public init(g: G) {
				        self.g = g
				    }

				    @Instantiated public let g: G
				}

				@Instantiable(generateMock: .public)
				public final class H: Instantiable {
				    public init(x: X) {
				        self.x = x
				    }

				    @Instantiated public let x: X
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Feat
				import SafeDI

				@Instantiable
				public final class Live: Api, Instantiable {
				    public init(id: Int) {
				        self.id = id
				    }

				    @Forwarded public let id: Int
				}

				public final class Fake: Api {
				    public init(id: Int) {}
				}

				\(rootAttribute)
				public final class Root: Instantiable {
				    public init(f: F, x: X, h: H) {
				        self.f = f
				        self.x = x
				        self.h = h
				    }

				    @Instantiated public let f: F
				    @Instantiated public let x: X
				    @Instantiated public let h: H
				}
				""",
			], dependencies: ["Feat"]),
		]
	}

	/// `Other`, a mock root of `App` that instantiates `F` and `X` beside no public mock built inline.
	private static func otherRootBesideNoPublicMock(rootAttribute: String) -> String {
		"""


		\(rootAttribute)
		public final class Other: Instantiable {
		    public init(f: F, x: X) {
		        self.f = f
		        self.x = x
		    }

		    @Instantiated public let f: F
		    @Instantiated public let x: X
		}
		"""
	}

	/// `Root`, in module `App`, instantiates `F`, `X` and `H` of module `Feat`, and `H` instantiates `X` too. `F` and `X` each
	/// hold an `ErasedInstantiator` of `any Api` that only `App`'s `Live` fulfills. `F`'s initializer is internal, so `Root`'s
	/// mock calls `F`'s mock and fills `api`, taking the builder of its hole type; `H`'s is public, so the mock builds `H`
	/// inline, and `X`'s place of `api` is reached beneath that public mock and beside none, where `Root`'s own module
	/// fulfills it.
	/// Where `besideRootWithoutPublicMock`, `App`'s `Other`, a mock root too, instantiates `F` and `X` and no `H`; where
	/// `publicMockBuildsItselfAgain`, `H` also instantiates an `Instantiator` of itself, a cycle that closes on `H`.
	/// The child a fulfiller instantiates, which counts its creations, so a probe can tell how many a mock built.
	static let part = """
	@Instantiable
	public final class Part: Instantiable, Sendable {
	    public init() {
	        Part.made += 1
	    }

	    nonisolated(unsafe) public static var made = 0
	}
	"""

	/// Where `fulfillerInstantiatesPart`, `Live` instantiates `Part`, so the place's function builds a child; where not
	/// `rootBuildsXBesideH`, `Root` instantiates no `X` of its own, so the place is reached beneath `H` alone.
	private static func placeReachedApartAboveModules(rootAttribute: String, besideRootWithoutPublicMock: Bool = false, publicMockBuildsItselfAgain: Bool = false, fulfillerInstantiatesPart: Bool = false, rootBuildsXBesideH: Bool = true) -> [ModuleFixture] {
		let live = fulfillerInstantiatesPart
			? """
			@Instantiable
			public final class Live: Api, Instantiable {
			    public init(id: Int, part: Part) {
			        self.id = id
			        self.part = part
			    }

			    @Forwarded public let id: Int
			    @Instantiated public let part: Part
			}

			\(part)
			"""
			: """
			@Instantiable
			public final class Live: Api, Instantiable {
			    public init(id: Int) {
			        self.id = id
			    }

			    @Forwarded public let id: Int
			}
			"""
		let root = rootBuildsXBesideH
			? """
			public final class Root: Instantiable {
			    public init(f: F, x: X, h: H) {
			        self.f = f
			        self.x = x
			        self.h = h
			    }

			    @Instantiated public let f: F
			    @Instantiated public let x: X
			    @Instantiated public let h: H
			}
			"""
			: """
			public final class Root: Instantiable {
			    public init(f: F, h: H) {
			        self.f = f
			        self.h = h
			    }

			    @Instantiated public let f: F
			    @Instantiated public let h: H
			}
			"""
		return [
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable(generateMock: .public)
				public final class F: Instantiable {
				    init(api: ErasedInstantiator<Int, any Api>) {
				        self.api = api
				    }

				    @Instantiated(fulfilledByType: "Live") public let api: ErasedInstantiator<Int, any Api>
				}

				@Instantiable
				public final class X: Instantiable {
				    public init(api: ErasedInstantiator<Int, any Api>) {
				        self.api = api
				    }

				    @Instantiated(fulfilledByType: "Live") public let api: ErasedInstantiator<Int, any Api>
				}

				@Instantiable(generateMock: .public)
				public final class H: Instantiable {
				    public init(x: X\(publicMockBuildsItselfAgain ? ", hBuilder: Instantiator<H>" : "")) {
				        self.x = x\(publicMockBuildsItselfAgain ? "\n        self.hBuilder = hBuilder" : "")
				    }

				    @Instantiated public let x: X\(publicMockBuildsItselfAgain ? "\n    @Instantiated public let hBuilder: Instantiator<H>" : "")
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Feat
				import SafeDI

				\(live)

				public final class Fake: Api {
				    public init(id: Int) {}
				}

				\(rootAttribute)
				\(root)\(besideRootWithoutPublicMock ? otherRootBesideNoPublicMock(rootAttribute: rootAttribute) : "")
				""",
			], dependencies: ["Feat"]),
		]
	}

	/// `Root`, in module `App`, instantiates `F` and `X` of module `Feat`, and `X` again through a `SendableInstantiator`, so
	/// `X`'s place of `G`, a `SendableInstantiator` too, is reached outside any `@Sendable` function and inside one. `F` and
	/// `G` each hold a `SendableErasedInstantiator` of `any Api` that only `App`'s `Live` fulfills. `F`'s initializer is
	/// internal, so `Root`'s mock calls `F`'s mock and fills `api`, taking the `@Sendable` builder of its hole type; `G`'s is
	/// public, so the mock builds `G` inline, in `X`'s place's `@Sendable` function on both routes.
	private static func reachedApartInSendableFunctionModules(rootAttribute: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": """
				import SafeDI

				public protocol Api: Sendable {}

				@Instantiable(generateMock: .public)
				public final class F: Instantiable {
				    init(api: SendableErasedInstantiator<Int, any Api>) {
				        self.api = api
				    }

				    @Instantiated(fulfilledByType: "Live") public let api: SendableErasedInstantiator<Int, any Api>
				}

				@Instantiable(generateMock: .public)
				public final class G: Instantiable {
				    public init(api: SendableErasedInstantiator<Int, any Api>) {
				        self.api = api
				    }

				    @Instantiated(fulfilledByType: "Live") public let api: SendableErasedInstantiator<Int, any Api>
				}

				@Instantiable
				public final class X: Instantiable {
				    public init(gBuilder: SendableInstantiator<G>) {
				        self.gBuilder = gBuilder
				    }

				    @Instantiated public let gBuilder: SendableInstantiator<G>
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Feat
				import SafeDI

				@Instantiable
				public final class Live: Api, Instantiable {
				    public init(id: Int) {
				        self.id = id
				    }

				    @Forwarded public let id: Int
				}

				public final class Fake: Api {
				    public init(id: Int) {}
				}

				\(rootAttribute)
				public final class Root: Instantiable {
				    public init(f: F, x: X, xBuilder: SendableInstantiator<X>) {
				        self.f = f
				        self.x = x
				        self.xBuilder = xBuilder
				    }

				    @Instantiated public let f: F
				    @Instantiated public let x: X
				    @Instantiated public let xBuilder: SendableInstantiator<X>
				}
				""",
			], dependencies: ["Feat"]),
		]
	}

	/// `Root`, in module `App`, instantiates `F` and `X` of module `Feat`, and `X` again through a `SendableInstantiator`.
	/// `X` instantiates `G`, and `F` and `G` each hold an erased instantiator of `any Api` that only `App`'s `Live` fulfills.
	/// `F`'s initializer is internal, so `Root`'s mock calls `F`'s mock and fills `api`, taking the plain builder of its hole
	/// type; `G`'s is public, so the mock builds `G` inline, inside `xBuilder`'s `@Sendable` function and outside it.
	private static func builtInsideAndOutsideSendableFunctionModules() -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable(generateMock: .public)
				public final class F: Instantiable {
				    init(api: ErasedInstantiator<Int, any Api>) {
				        self.api = api
				    }

				    @Instantiated(fulfilledByType: "Live") public let api: ErasedInstantiator<Int, any Api>
				}

				@Instantiable(generateMock: .public)
				public final class G: Instantiable {
				    public init(api: ErasedInstantiator<Int, any Api>) {
				        self.api = api
				    }

				    @Instantiated(fulfilledByType: "Live") public let api: ErasedInstantiator<Int, any Api>
				}

				@Instantiable
				public final class X: Instantiable {
				    public init(g: G) {
				        self.g = g
				    }

				    @Instantiated public let g: G
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Feat
				import SafeDI

				@Instantiable
				public final class Live: Api, Instantiable {
				    public init(id: Int) {
				        self.id = id
				    }

				    @Forwarded public let id: Int
				}

				public final class Fake: Api {
				    public init(id: Int) {}
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(f: F, x: X, xBuilder: SendableInstantiator<X>) {
				        self.f = f
				        self.x = x
				        self.xBuilder = xBuilder
				    }

				    @Instantiated public let f: F
				    @Instantiated public let x: X
				    @Instantiated public let xBuilder: SendableInstantiator<X>
				}
				""",
			], dependencies: ["Feat"]),
		]
	}

	/// `Root`, in module `App`, calls `F`'s public mock, whose place of `any Api` `App`'s `Live` fills, and builds `G` inline.
	/// `Live` instantiates `G`, whose place of `any Api` `Live` fulfills again: the cycle `G` → `api` → `Live` → `gBuilder` →
	/// `G` is built inside the fill and beneath `Root`'s own `g`.
	/// With `gBuildsItself`, `G` also instantiates itself, a builder that closes on the nearest `G`; without
	/// `rootCallsF`, `Root` builds only `g`.
	private static func cycleBesideFillModules(gBuildsItself: Bool = false, rootCallsF: Bool = true) -> [ModuleFixture] {
		let types = [("F", "", false), ("G", "public ", gBuildsItself)].map { name, access, buildsItself in
			"""
			@Instantiable(generateMock: .public)
			public final class \(name): Instantiable {
			    \(access)init(api: ErasedInstantiator<Int, any Api>\(buildsItself ? ", gBuilder: Instantiator<G>" : "")) {
			        self.api = api\(buildsItself ? "\n        self.gBuilder = gBuilder" : "")
			    }

			    @Instantiated(fulfilledByType: "Live") public let api: ErasedInstantiator<Int, any Api>\(buildsItself ? "\n    @Instantiated public let gBuilder: Instantiator<G>" : "")
			}
			"""
		}
		return [
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": (["import SafeDI\n\npublic protocol Api {}"] + types).joined(separator: "\n\n"),
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Feat
				import SafeDI

				@Instantiable
				public final class Live: Api, Instantiable {
				    public init(id: Int, gBuilder: Instantiator<G>) {
				        self.id = id
				        self.gBuilder = gBuilder
				    }

				    @Forwarded public let id: Int
				    @Instantiated public let gBuilder: Instantiator<G>
				}

				public final class Fake: Api {
				    public init(id: Int) { self.id = id }
				    public let id: Int
				}

				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(\(rootCallsF ? "f: F, " : "")g: G) {\(rootCallsF ? "\n        self.f = f" : "")
				        self.g = g
				    }
				\(rootCallsF ? "\n    @Instantiated public let f: F" : "")
				    @Instantiated public let g: G
				}
				""",
			], dependencies: ["Feat"]),
		]
	}

	/// `Root`, in module `App`, calls the public mocks of `F` and `H` of module `Feat`. `F`'s place of `any Api` is filled
	/// with `App`'s `Live`, which instantiates `G`, whose public initializer lets the fill build it inline, and `G` and
	/// `H` each hold a place of `any Store`, which only `App`'s `LiveStore` fulfills: `H`'s call fills it, so `mock()` takes
	/// `storeBuilder`, which `G`'s place inside the fill reads too.
	/// Where `fulfillerInstantiatesPart`, `LiveStore` instantiates `Part`.
	private static func insideFillModules(rootAttribute: String, fulfillerInstantiatesPart: Bool = false) -> [ModuleFixture] {
		let liveStore = fulfillerInstantiatesPart
			? """
			@Instantiable(fulfillingAdditionalTypes: [Store.self])
			public final class LiveStore: Store, Instantiable {
			    public init(part: Part) {
			        self.part = part
			    }

			    @Instantiated public let part: Part
			}

			\(part)
			"""
			: """
			@Instantiable(fulfillingAdditionalTypes: [Store.self])
			public final class LiveStore: Store, Instantiable {
			    public init() {}
			}
			"""
		return [
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": """
				import SafeDI

				public protocol Api {}

				public protocol Store {}

				@Instantiable(generateMock: .public)
				public final class F: Instantiable {
				    init(api: any Api) {
				        self.api = api
				    }

				    @Instantiated public let api: any Api
				}

				@Instantiable(generateMock: .public)
				public final class G: Instantiable {
				    public init(store: any Store) {
				        self.store = store
				    }

				    @Instantiated public let store: any Store
				}

				@Instantiable(generateMock: .public)
				public final class H: Instantiable {
				    init(store: any Store) {
				        self.store = store
				    }

				    @Instantiated public let store: any Store
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Feat
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class Live: Api, Instantiable {
				    public init(g: G) {
				        self.g = g
				    }

				    @Instantiated public let g: G
				}

				\(liveStore)

				public final class FakeStore: Store {
				    public init() {}
				}

				\(rootAttribute)
				public final class Root: Instantiable {
				    public init(f: F, h: H) {
				        self.f = f
				        self.h = h
				    }

				    @Instantiated public let f: F
				    @Instantiated public let h: H
				}
				""",
			], dependencies: ["Feat"]),
		]
	}

	/// `Root`, in module `App`, calls the public mocks of `F` and `H` of module `Feat`. `F`'s place of `any Container` is
	/// filled with `App`'s `Shell`, which instantiates `G`, whose public initializer lets the fill build it inline. `G` and
	/// `H` each hold `api` in `place`'s form, which only `App`'s `Live` fulfills: `H`'s call fills it, so `mock()` takes the
	/// builder of its hole type, which `G`'s place inside the fill reads too. `G` also holds a `Clock` its own module builds,
	/// so the fill asks twice what `Feat` sees.
	/// Where `fulfillerInstantiatesPart`, `Live` instantiates `Part`.
	private static func wrappedPlaceInsideFillModules(rootAttribute: String, place: WrappedPlace, fulfillerInstantiatesPart: Bool = false) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feat", packageName: "Feat", swiftFileContentByFilePath: [
				"FeatTypes.swift": """
				import SafeDI

				public protocol Api {}

				public protocol Container {}

				@Instantiable
				public final class Clock: Instantiable {
				    public init() {}
				}

				@Instantiable(generateMock: .public)
				public final class F: Instantiable {
				    init(shell: any Container) {
				        self.shell = shell
				    }

				    @Instantiated public let shell: any Container
				}

				@Instantiable(generateMock: .public)
				public final class G: Instantiable {
				    public init(clock: Clock, \(place.parameter)) {
				        self.clock = clock
				        self.api = api
				    }

				    @Instantiated public let clock: Clock
				    \(place.declaration)
				}

				@Instantiable(generateMock: .public)
				public final class H: Instantiable {
				    init(\(place.parameter)) {
				        self.api = api
				    }

				    \(place.declaration)
				}
				""",
			]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Feat
				import SafeDI

				\(place.live(instantiatingPart: fulfillerInstantiatesPart))

				public final class Fake: Api, Sendable {
				    public init(id: Int) {}
				}

				@Instantiable(fulfillingAdditionalTypes: [Container.self])
				public final class Shell: Container, Instantiable {
				    public init(g: G) {
				        self.g = g
				    }

				    @Instantiated public let g: G
				}

				\(rootAttribute)
				public final class Root: Instantiable {
				    public init(f: F, h: H) {
				        self.f = f
				        self.h = h
				    }

				    @Instantiated public let f: F
				    @Instantiated public let h: H
				}
				""",
			], dependencies: ["Feat"]),
		]
	}

	/// `Root`, in module `App`, instantiates `F` and `G`, whose public mocks module `Feat` generates, and each instantiates
	/// `api`, which only `App`'s `Live` fulfills. `F`'s initializer is internal, so `Root`'s mock calls `F`'s mock and
	/// fills `api`, taking `apiBuilder` for it; `G`'s is public, so the mock builds `G` inline.
	/// `G` holds `leafCountOfG` places of `Feat`'s own types beside `api`, which `Feat` sees.
	/// `renamesPlace`: `G` also builds `Renamer`, which receives `G`'s place under another label.
	private static func modules(rootAttribute: String, leafCountOfG: Int = 0, gLabel: String = "api", appFulfillsApi: Bool = true, renamesPlace: Bool = false) -> [ModuleFixture] {
		let live = appFulfillsApi ? """
		@Instantiable(fulfillingAdditionalTypes: [Api.self])
		public struct Live: Api, Instantiable {
		    public init() {}
		}


		""" : ""
		let leaves = (0..<leafCountOfG).map { "\n\n@Instantiable\npublic struct Leaf\($0): Instantiable {\n    public init() {}\n}" }.joined()
		let leafProperties = (0..<leafCountOfG).map { "\n    @Instantiated public let leaf\($0): Leaf\($0)" }.joined()
		let leafParameters = (0..<leafCountOfG).map { ", leaf\($0): Leaf\($0)" }.joined()
		let leafAssignments = (0..<leafCountOfG).map { "\n        self.leaf\($0) = leaf\($0)" }.joined()
		let renamer = renamesPlace ? "\n\n@Instantiable\npublic struct Renamer: Instantiable {\n    public init(renamed: any Api) {\n        self.renamed = renamed\n    }\n\n    @Received(fulfilledByDependencyNamed: \"\(gLabel)\", ofType: (any Api).self) public let renamed: any Api\n}" : ""
		let renamerProperty = renamesPlace ? "\n    @Instantiated public let renamer: Renamer" : ""
		let renamerParameter = renamesPlace ? ", renamer: Renamer" : ""
		let renamerAssignment = renamesPlace ? "\n        self.renamer = renamer" : ""
		return [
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

				    @Instantiated public let api: any Api
				}

				@Instantiable(generateMock: .public)
				public struct G: Instantiable {
				    public init(\(gLabel): any Api\(leafParameters)\(renamerParameter)) {
				        self.\(gLabel) = \(gLabel)\(leafAssignments)\(renamerAssignment)
				    }

				    @Instantiated public let \(gLabel): any Api\(leafProperties)\(renamerProperty)
				}
				""" + leaves + renamer,
			], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import Base
				import Feat
				import SafeDI

				\(live)public struct Fake: Api {
				    public init() {}
				}

				public struct Other: Api {
				    public init() {}
				}

				\(rootAttribute)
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
	}

	/// `modules(rootAttribute:gLabel:)` with `G` labeling its place `service` and building `Shared`, which builds `Leaf`,
	/// and `Root` building `Shared` too.
	private static func sharedBesideInlineModules() -> [ModuleFixture] {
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

				    @Instantiated public let api: any Api
				}

				@Instantiable(generateMock: .public)
				public struct G: Instantiable {
				    public init(service: any Api, shared: Shared) {
				        self.service = service
				        self.shared = shared
				    }

				    @Instantiated public let service: any Api
				    @Instantiated public let shared: Shared
				}

				@Instantiable
				public struct Shared: Instantiable {
				    public init(leaf: Leaf) {
				        self.leaf = leaf
				    }

				    @Instantiated public let leaf: Leaf
				}

				@Instantiable
				public struct Leaf: Instantiable {
				    public init() {}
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

				@Instantiable(generateMock: true)
				public struct Root: Instantiable {
				    public init(f: F, g: G, shared: Shared) {
				        self.f = f
				        self.g = g
				        self.shared = shared
				    }

				    @Instantiated let f: F
				    @Instantiated let g: G
				    @Instantiated let shared: Shared
				}
				""",
			], dependencies: ["Base", "Feat"]),
		]
	}

	/// The same types in one module, whose mock builds `F` and `G` inline, `G` labeling its place `gLabel`.
	private static func inlineModules(gLabel: String = "api") -> [ModuleFixture] {
		[
			ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: [
				"AppTypes.swift": """
				import SafeDI

				public protocol Api {}

				@Instantiable
				public struct F: Instantiable {
				    init(api: any Api) {
				        self.api = api
				    }

				    @Instantiated public let api: any Api
				}

				@Instantiable
				public struct G: Instantiable {
				    public init(\(gLabel): any Api) {
				        self.\(gLabel) = \(gLabel)
				    }

				    @Instantiated public let \(gLabel): any Api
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
				    public init(f: F, g: G) {
				        self.f = f
				        self.g = g
				    }

				    @Instantiated let f: F
				    @Instantiated let g: G
				}
				""",
			]),
		]
	}
}
