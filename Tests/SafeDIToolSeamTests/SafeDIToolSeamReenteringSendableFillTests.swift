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

/// A seam whose fill of another seam’s place builds a type of a third module that holds the called seam in a
/// `SendableInstantiator`, and whose tree, through that re-entry or beside it, instantiates a type no declaration the
/// seam’s module sees fulfills. The fill is built in the `@Sendable` function of that builder, so the seam takes a
/// `@Sendable` builder of the type; the level of the fill that makes the call is of the plain family, and its member
/// for that call returns the third module’s `@Sendable` family’s struct, so the local function `Screen`’s plain
/// initializer builds that level in, and that of each level that hands it its builder, takes a `@Sendable` builder, as
/// the root’s does.
struct SafeDIToolSeamReenteringSendableFillTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: ReenteringFillLayout.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesSendableBuilderOfWhatNothingFulfills_whenReenteringBuilderIsSendableInstantiator(layout: ReenteringFillLayout) async throws {
		// `Screen` fills `Page`’s place with a type whose tree builds `Book`, whose `SendableInstantiator` of `Page` re-enters
		// that fill, and instantiates `analytics: any Analytics`, which nothing `App` sees fulfills. `Screen` takes
		// `analyticsSendableBuilder`, and the generated code compiles and builds, for a builder handed to its plain
		// initializer, what the same types built inline build.
		let modules = Self.modules(of: layout, analyticsIsInstantiable: false)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .returningOutcomeOnly, filesToDelete: &filesToDelete)

		let expected = ["Core": Self.expectedCore(of: layout), "Mid": Self.expectedMid(of: layout), "App": Self.expectedApp(of: layout)]
		for module in ["Core", "Mid", "App"] {
			#expect(output.modules[module]?.generatedFiles == [module + ".swift": expected[module] ?? ""], "\(module)")
		}
		guard compileVerificationIsEnabled else { return }
		let compilation = try #require(output.compilation)
		if let failure = compilation.failure {
			failure.recordIssues(skippingVerificationBy: "pass `compileVerification: .skipped`", sourceLocation: #_sourceLocation)
		} else {
			let inlineModules = Self.inlineModules(of: layout)
			let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			let probe = DifferentialValueProbe(
				name: "(Screen, the re-entered Page)",
				expression: ReenteringFillFixtures.screenAndReenteredPage(of: layout, screen: "App.Screen(analyticsSendableBuilder: { App.LiveAnalytics() })"),
				knownRightExpression: ReenteringFillFixtures.screenAndReenteredPage(of: layout, screen: "App.Screen()"),
			)
			let comparison = try #require(try await DifferentialValueOracle.compare(
				feature: DifferentialValuePath(output: output, modules: modules),
				knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
				probes: [probe],
				filesToDelete: &filesToDelete,
			))
			for difference in comparison.differences {
				Issue.record("The seam builds other values than inline for \(difference)\n\(comparison.report)")
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The modules of `layout` with `Book`, and `DefaultService` where it holds `Page` itself, holding `Page` in a
	/// `SendableInstantiator`: `Page`, `Chapter` and `Book` seams that keep their public mocks, and `Screen` a seam of `App`,
	/// which generates its seams’ plain initializers.
	/// Where `analyticsIsInstantiable`, `LiveAnalytics` is an `Instantiable` that fulfills `Analytics`, else a plain class a
	/// probe hands `Screen`’s builder.
	private static func modules(of layout: ReenteringFillLayout, analyticsIsInstantiable: Bool) -> [ModuleFixture] {
		let attribute = ReenteringFillFixtures.seamAndPublicMock
		return [
			ModuleFixture(name: "Core", packageName: GraphFuzzerCallingMockGraph.packageName, swiftFileContentByFilePath: ["CoreTypes.swift": ReenteringFillFixtures.core(of: layout, attribute: attribute)]),
			ModuleFixture(name: "Mid", packageName: GraphFuzzerCallingMockGraph.packageName, swiftFileContentByFilePath: ["MidTypes.swift": ReenteringFillFixtures.mid(of: layout, attribute: attribute, builder: .sendableInstantiator)], dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: GraphFuzzerCallingMockGraph.packageName, swiftFileContentByFilePath: ["AppTypes.swift": ReenteringFillFixtures.app(of: layout, callerAttribute: "@Instantiable(generateDependencyTree: true)", access: "public ", analyticsIsInstantiable: analyticsIsInstantiable, builder: .sendableInstantiator)].merging(plainDependencyTreeInitializersConfiguration) { first, _ in first }, dependencies: ["Core", "Mid"]),
		]
	}

	/// The same types built inline, in one module named `App`, with `LiveAnalytics` an `Instantiable` that fulfills
	/// `Analytics` and `Screen` a root (`GraphFuzzerCallingMockGraph.inlineModules`).
	private static func inlineModules(of layout: ReenteringFillLayout) -> [ModuleFixture] {
		let files = modules(of: layout, analyticsIsInstantiable: true).map { module in
			GraphFuzzerCallingMockGraph.File(module: module.name, dependencies: module.dependencies, content: module.swiftFileContentByFilePath["\(module.name)Types.swift"] ?? "")
		}
		return GraphFuzzerCallingMockGraph(
			name: "a seam whose fill is re-entered through a SendableInstantiator",
			mockFiles: files,
			twinFiles: files,
			callerTypeName: "Screen",
			callerIsPublic: true,
			mockConfiguration: nil,
			flatParameterLabels: [],
			implementationIsVisible: true,
			expectedTwinInitializerLabels: [],
			expectedPassUpLabels: [],
			expectedTwinErrorSite: nil,
			valueProbes: nil,
		).inlineModules
	}

	/// The file the tool generates for `Core` in a cell of `layout`.
	private static func expectedCore(of layout: ReenteringFillLayout) -> String {
		switch layout {
		case .fillInstantiatesIt, .calledMocksOwnPlacesFillInstantiatesIt, .fillCallsCalledTypeItselfBesideUncalledHolder:
			generatedFileHeader + """
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Page {
			    public typealias __safeDI_ServiceBuilt = any Service

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
			        public let service: () -> __safeDI_Built

			        public init(service: @escaping () -> __safeDI_Built) {
			            self.service = service
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
			        let service: any Service = __safeDI_serviceBuilder.service()
			        self.init(service: service)
			    }
			}

			public typealias __safeDI_Core_Page = Page

			extension Page {
			    public enum __safeDI_Page_CC6D10F1397D8E8C {}
			}

			#if DEBUG
			extension Page {
			    nonisolated public enum SafeDIMockScope_Service {
			        nonisolated public struct service_Values {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let service: (service_Values) -> __safeDI_Built

			            public init(service: @escaping (service_Values) -> __safeDI_Built) {
			                self.service = service
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(service: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    public static func mock(
			        serviceBuilder: @escaping () -> any Service
			    ) -> Page {
			        Page.__safeDI_mock(serviceBuilder: .init(__safeDI_noScope: serviceBuilder))
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        serviceBuilder __safeDI_serviceBuilder: Page.SafeDIMockScope_Service.__safeDI_Builder<any Service>
			    ) -> Page {
			        let service: any Service = __safeDI_serviceBuilder.service(SafeDIMockScope_Service.service_Values())
			        return Page(service: service)
			    }
			}

			extension Page {
			    public enum __safeDI_Page_mock_4A57B09DFB8A9D2C {}
			}
			#endif
			"""
		case .siblingPlacesFillInstantiatesIt:
			generatedFileHeader + """
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Page {
			    public typealias __safeDI_LoggerBuilt = any Logger

			    public typealias __safeDI_ServiceBuilt = any Service

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_LoggerCarrier<__safeDI_Built> {
			        public let logger: (any Service) -> __safeDI_Built

			        public init(logger: @escaping (any Service) -> __safeDI_Built) {
			            self.logger = logger
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
			        public let service: () -> __safeDI_Built

			        public init(service: @escaping () -> __safeDI_Built) {
			            self.service = service
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_loggerBuilder: __safeDI_LoggerCarrier<__safeDI_LoggerBuilt>, __safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
			        let service: any Service = __safeDI_serviceBuilder.service()
			        let logger: any Logger = __safeDI_loggerBuilder.logger(service)
			        self.init(service: service, logger: logger)
			    }
			}

			public typealias __safeDI_Core_Page = Page

			extension Page {
			    public enum __safeDI_Page_BA8C90641C61521E {}
			}

			#if DEBUG
			extension Page {
			    nonisolated public enum SafeDIMockScope_Logger {
			        nonisolated public struct logger_Values {
			            public let service: any Service
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let logger: (logger_Values) -> __safeDI_Built

			            public init(logger: @escaping (logger_Values) -> __safeDI_Built) {
			                self.logger = logger
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(logger: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    nonisolated public enum SafeDIMockScope_Service {
			        nonisolated public struct service_Values {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let service: (service_Values) -> __safeDI_Built

			            public init(service: @escaping (service_Values) -> __safeDI_Built) {
			                self.service = service
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(service: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    public static func mock(
			        loggerBuilder: @escaping () -> any Logger,
			        serviceBuilder: @escaping () -> any Service
			    ) -> Page {
			        Page.__safeDI_mock(loggerBuilder: .init(__safeDI_noScope: loggerBuilder), serviceBuilder: .init(__safeDI_noScope: serviceBuilder))
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        loggerBuilder __safeDI_loggerBuilder: Page.SafeDIMockScope_Logger.__safeDI_Builder<any Logger>,
			        serviceBuilder __safeDI_serviceBuilder: Page.SafeDIMockScope_Service.__safeDI_Builder<any Service>
			    ) -> Page {
			        let service: any Service = __safeDI_serviceBuilder.service(SafeDIMockScope_Service.service_Values())
			        let logger: any Logger = __safeDI_loggerBuilder.logger(SafeDIMockScope_Logger.logger_Values(service: service))
			        return Page(service: service, logger: logger)
			    }
			}

			extension Page {
			    public enum __safeDI_Page_mock_D554EC7204DBF437 {}
			}
			#endif
			"""
		case .nestedCallsFillInstantiatesIt, .fillAroundNestedCallInstantiatesIt:
			generatedFileHeader + """
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Chapter {
			    public typealias __safeDI_StoreBuilt = any Store

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_StoreCarrier<__safeDI_Built> {
			        public let store: () -> __safeDI_Built

			        public init(store: @escaping () -> __safeDI_Built) {
			            self.store = store
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_storeBuilder: __safeDI_StoreCarrier<__safeDI_StoreBuilt>) {
			        let store: any Store = __safeDI_storeBuilder.store()
			        self.init(store: store)
			    }
			}

			public typealias __safeDI_Core_Chapter = Chapter

			extension Chapter {
			    public enum __safeDI_Chapter_C2B4DD008D11C74A {}
			}

			extension Page {
			    public typealias __safeDI_ServiceBuilt = any Service

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ServiceCarrier<__safeDI_Built> {
			        public let service: () -> __safeDI_Built

			        public init(service: @escaping () -> __safeDI_Built) {
			            self.service = service
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_serviceBuilder: __safeDI_ServiceCarrier<__safeDI_ServiceBuilt>) {
			        let service: any Service = __safeDI_serviceBuilder.service()
			        self.init(service: service)
			    }
			}

			public typealias __safeDI_Core_Page = Page

			extension Page {
			    public enum __safeDI_Page_CC6D10F1397D8E8C {}
			}

			#if DEBUG
			extension Chapter {
			    nonisolated public enum SafeDIMockScope_Store {
			        nonisolated public struct store_Values {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let store: (store_Values) -> __safeDI_Built

			            public init(store: @escaping (store_Values) -> __safeDI_Built) {
			                self.store = store
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(store: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    public static func mock(
			        storeBuilder: @escaping () -> any Store
			    ) -> Chapter {
			        Chapter.__safeDI_mock(storeBuilder: .init(__safeDI_noScope: storeBuilder))
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        storeBuilder __safeDI_storeBuilder: Chapter.SafeDIMockScope_Store.__safeDI_Builder<any Store>
			    ) -> Chapter {
			        let store: any Store = __safeDI_storeBuilder.store(SafeDIMockScope_Store.store_Values())
			        return Chapter(store: store)
			    }
			}

			extension Chapter {
			    public enum __safeDI_Chapter_mock_759F0D6BCCE8B912 {}
			}
			#endif

			#if DEBUG
			extension Page {
			    nonisolated public enum SafeDIMockScope_Service {
			        nonisolated public struct service_Values {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let service: (service_Values) -> __safeDI_Built

			            public init(service: @escaping (service_Values) -> __safeDI_Built) {
			                self.service = service
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(service: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    public static func mock(
			        serviceBuilder: @escaping () -> any Service
			    ) -> Page {
			        Page.__safeDI_mock(serviceBuilder: .init(__safeDI_noScope: serviceBuilder))
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        serviceBuilder __safeDI_serviceBuilder: Page.SafeDIMockScope_Service.__safeDI_Builder<any Service>
			    ) -> Page {
			        let service: any Service = __safeDI_serviceBuilder.service(SafeDIMockScope_Service.service_Values())
			        return Page(service: service)
			    }
			}

			extension Page {
			    public enum __safeDI_Page_mock_4A57B09DFB8A9D2C {}
			}
			#endif
			"""
		}
	}

	/// The file the tool generates for `Mid` in a cell of `layout`.
	private static func expectedMid(of layout: ReenteringFillLayout) -> String {
		switch layout {
		case .fillInstantiatesIt, .nestedCallsFillInstantiatesIt, .fillAroundNestedCallInstantiatesIt, .fillCallsCalledTypeItselfBesideUncalledHolder:
			generatedFileHeader + """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Book {
			    public typealias __safeDI_ServiceBuilt = any Service

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ServiceSendableCarrier<__safeDI_Built>: Sendable {
			        public let pageBuilder: @Sendable () -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Built>

			        public init(pageBuilder: @escaping @Sendable () -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Built>) {
			            self.pageBuilder = pageBuilder
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_serviceSendableBuilder: __safeDI_ServiceSendableCarrier<__safeDI_ServiceBuilt>) {
			        @inline(never) @Sendable nonisolated func __safeDI_pageBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<any Service>) -> Page {
			            _ = Page.__safeDI_Page_CC6D10F1397D8E8C.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Page(__safeDI_serviceBuilder: up)
			        }
			        let pageBuilder = SendableInstantiator<Page> {
			            __safeDI_pageBuilder(up: __safeDI_serviceSendableBuilder.pageBuilder())
			        }
			        self.init(pageBuilder: pageBuilder)
			    }
			}

			public typealias __safeDI_Mid_Book = Book

			extension Book {
			    public enum __safeDI_Book_55BCEAB8683D88DE {}
			}

			#if DEBUG
			extension Book {
			    nonisolated public enum SafeDISendableMockScope_Service {
			        nonisolated public struct pageBuilder_Values: Sendable {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let pageBuilder: @Sendable (pageBuilder_Values) -> Page.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built>

			            public init(pageBuilder: @escaping @Sendable (pageBuilder_Values) -> Page.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built>) {
			                self.pageBuilder = pageBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
			                self.init(pageBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init() {}
			    }

			    public static func mock(
			        serviceSendableBuilder: @escaping @Sendable () -> any Service,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Book {
			        Book.__safeDI_mock(serviceSendableBuilder: .init(__safeDI_noScope: serviceSendableBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        serviceSendableBuilder __safeDI_serviceSendableBuilder: Book.SafeDISendableMockScope_Service.__safeDI_Builder<any Service>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Book {
			        @Sendable nonisolated func __safeDI_pageBuilder(up: Page.SafeDIMockScope_Service.__safeDI_Builder<any Service>) -> Page {
			            _ = Page.__safeDI_Page_mock_4A57B09DFB8A9D2C.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Page.__safeDI_mock(serviceBuilder: up)
			        }
			        let pageBuilder = SendableInstantiator<Page> {
			            __safeDI_pageBuilder(up: __safeDI_serviceSendableBuilder.pageBuilder(SafeDISendableMockScope_Service.pageBuilder_Values()))
			        }
			        return Book(pageBuilder: pageBuilder)
			    }
			}

			extension Book {
			    public enum __safeDI_Book_mock_B9084D3C3DCDE1EE {}
			}
			#endif
			"""
		case .siblingPlacesFillInstantiatesIt:
			generatedFileHeader + """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Book {
			    public typealias __safeDI_LoggerBuilt = any Logger

			    public typealias __safeDI_ServiceBuilt = any Service

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_LoggerSendableCarrier<__safeDI_Built>: Sendable {
			        public let pageBuilder: @Sendable () -> __safeDI_Core_Page.__safeDI_LoggerCarrier<__safeDI_Built>

			        public init(pageBuilder: @escaping @Sendable () -> __safeDI_Core_Page.__safeDI_LoggerCarrier<__safeDI_Built>) {
			            self.pageBuilder = pageBuilder
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ServiceSendableCarrier<__safeDI_Built>: Sendable {
			        public let pageBuilder: @Sendable () -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Built>

			        public init(pageBuilder: @escaping @Sendable () -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Built>) {
			            self.pageBuilder = pageBuilder
			        }
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_loggerSendableBuilder: __safeDI_LoggerSendableCarrier<__safeDI_LoggerBuilt>, __safeDI_serviceSendableBuilder: __safeDI_ServiceSendableCarrier<__safeDI_ServiceBuilt>) {
			        @inline(never) @Sendable nonisolated func __safeDI_pageBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<any Service>, up_above: __safeDI_Core_Page.__safeDI_LoggerCarrier<any Logger>) -> Page {
			            _ = Page.__safeDI_Page_BA8C90641C61521E.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Page(__safeDI_loggerBuilder: up_above, __safeDI_serviceBuilder: up)
			        }
			        let pageBuilder = SendableInstantiator<Page> {
			            __safeDI_pageBuilder(up: __safeDI_serviceSendableBuilder.pageBuilder(), up_above: __safeDI_loggerSendableBuilder.pageBuilder())
			        }
			        self.init(pageBuilder: pageBuilder)
			    }
			}

			public typealias __safeDI_Mid_Book = Book

			extension Book {
			    public enum __safeDI_Book_5A6B93E70D2E207D {}
			}

			#if DEBUG
			extension Book {
			    nonisolated public enum SafeDISendableMockScope_Logger {
			        nonisolated public struct pageBuilder_Values: Sendable {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let pageBuilder: @Sendable (pageBuilder_Values) -> Page.SafeDIMockScope_Logger.__safeDI_Builder<__safeDI_Built>

			            public init(pageBuilder: @escaping @Sendable (pageBuilder_Values) -> Page.SafeDIMockScope_Logger.__safeDI_Builder<__safeDI_Built>) {
			                self.pageBuilder = pageBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
			                self.init(pageBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableMockScope_Service {
			        nonisolated public struct pageBuilder_Values: Sendable {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let pageBuilder: @Sendable (pageBuilder_Values) -> Page.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built>

			            public init(pageBuilder: @escaping @Sendable (pageBuilder_Values) -> Page.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built>) {
			                self.pageBuilder = pageBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
			                self.init(pageBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init() {}
			    }

			    public static func mock(
			        loggerSendableBuilder: @escaping @Sendable () -> any Logger,
			        serviceSendableBuilder: @escaping @Sendable () -> any Service,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Book {
			        Book.__safeDI_mock(loggerSendableBuilder: .init(__safeDI_noScope: loggerSendableBuilder), serviceSendableBuilder: .init(__safeDI_noScope: serviceSendableBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        loggerSendableBuilder __safeDI_loggerSendableBuilder: Book.SafeDISendableMockScope_Logger.__safeDI_Builder<any Logger>,
			        serviceSendableBuilder __safeDI_serviceSendableBuilder: Book.SafeDISendableMockScope_Service.__safeDI_Builder<any Service>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Book {
			        @Sendable nonisolated func __safeDI_pageBuilder(up: Page.SafeDIMockScope_Service.__safeDI_Builder<any Service>, up_above: Page.SafeDIMockScope_Logger.__safeDI_Builder<any Logger>) -> Page {
			            _ = Page.__safeDI_Page_mock_D554EC7204DBF437.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Page.__safeDI_mock(loggerBuilder: up_above, serviceBuilder: up)
			        }
			        let pageBuilder = SendableInstantiator<Page> {
			            __safeDI_pageBuilder(up: __safeDI_serviceSendableBuilder.pageBuilder(SafeDISendableMockScope_Service.pageBuilder_Values()), up_above: __safeDI_loggerSendableBuilder.pageBuilder(SafeDISendableMockScope_Logger.pageBuilder_Values()))
			        }
			        return Book(pageBuilder: pageBuilder)
			    }
			}

			extension Book {
			    public enum __safeDI_Book_mock_6C2F648D40CDEBB9 {}
			}
			#endif
			"""
		case .calledMocksOwnPlacesFillInstantiatesIt:
			generatedFileHeader + """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Book {
			    public typealias __safeDI_ServiceBuilt = any Service

			    public typealias __safeDI_StoreBuilt = any Store

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_ServiceSendableCarrier<__safeDI_Built>: Sendable {
			        public let pageBuilder: @Sendable () -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Built>

			        public init(pageBuilder: @escaping @Sendable () -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Built>) {
			            self.pageBuilder = pageBuilder
			        }
			    }

			    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			    nonisolated public final class __safeDI_StoreCarrier<__safeDI_Built> {
			        public let store: (SendableInstantiator<Page>) -> __safeDI_Built

			        public init(store: @escaping (SendableInstantiator<Page>) -> __safeDI_Built) {
			            self.store = store
			        }
			    }

			    // SafeDI counts `Store` as `public`: no module it reads declares it narrower. If `Store` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public convenience init(__safeDI_serviceSendableBuilder: __safeDI_ServiceSendableCarrier<__safeDI_ServiceBuilt>, __safeDI_storeBuilder: __safeDI_StoreCarrier<__safeDI_StoreBuilt>) {
			        @inline(never) @Sendable nonisolated func __safeDI_pageBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<any Service>) -> Page {
			            _ = Page.__safeDI_Page_CC6D10F1397D8E8C.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Page(__safeDI_serviceBuilder: up)
			        }
			        let pageBuilder = SendableInstantiator<Page> {
			            __safeDI_pageBuilder(up: __safeDI_serviceSendableBuilder.pageBuilder())
			        }
			        let store: any Store = __safeDI_storeBuilder.store(pageBuilder)
			        self.init(pageBuilder: pageBuilder, store: store)
			    }
			}

			public typealias __safeDI_Mid_Book = Book

			extension Book {
			    public enum __safeDI_Book_A6065A611EBF78F3 {}
			}

			#if DEBUG
			extension Book {
			    nonisolated public enum SafeDISendableMockScope_Service {
			        nonisolated public struct pageBuilder_Values: Sendable {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let pageBuilder: @Sendable (pageBuilder_Values) -> Page.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built>

			            public init(pageBuilder: @escaping @Sendable (pageBuilder_Values) -> Page.SafeDIMockScope_Service.__safeDI_Builder<__safeDI_Built>) {
			                self.pageBuilder = pageBuilder
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) {
			                self.init(pageBuilder: { _ in .init(__safeDI_noScope: __safeDI_builder) })
			            }
			        }
			    }

			    nonisolated public enum SafeDIMockScope_Store {
			        nonisolated public struct store_Values {
			            public let pageBuilder: SendableInstantiator<Page>
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			            public let store: (store_Values) -> __safeDI_Built

			            public init(store: @escaping (store_Values) -> __safeDI_Built) {
			                self.store = store
			            }

			            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
			                self.init(store: { _ in __safeDI_builder() })
			            }
			        }
			    }

			    /// Overrides for the mock dependency tree.
			    nonisolated public struct SafeDIOverrides {
			        public init() {}
			    }

			    public static func mock(
			        serviceSendableBuilder: @escaping @Sendable () -> any Service,
			        storeBuilder: @escaping () -> any Store,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Book {
			        Book.__safeDI_mock(serviceSendableBuilder: .init(__safeDI_noScope: serviceSendableBuilder), storeBuilder: .init(__safeDI_noScope: storeBuilder), safeDIOverrides: safeDIOverrides)
			    }

			    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
			    public static func __safeDI_mock(
			        serviceSendableBuilder __safeDI_serviceSendableBuilder: Book.SafeDISendableMockScope_Service.__safeDI_Builder<any Service>,
			        storeBuilder __safeDI_storeBuilder: Book.SafeDIMockScope_Store.__safeDI_Builder<any Store>,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Book {
			        @Sendable nonisolated func __safeDI_pageBuilder(up: Page.SafeDIMockScope_Service.__safeDI_Builder<any Service>) -> Page {
			            _ = Page.__safeDI_Page_mock_4A57B09DFB8A9D2C.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Page.__safeDI_mock(serviceBuilder: up)
			        }
			        let pageBuilder = SendableInstantiator<Page> {
			            __safeDI_pageBuilder(up: __safeDI_serviceSendableBuilder.pageBuilder(SafeDISendableMockScope_Service.pageBuilder_Values()))
			        }
			        let store: any Store = __safeDI_storeBuilder.store(SafeDIMockScope_Store.store_Values(pageBuilder: pageBuilder))
			        return Book(pageBuilder: pageBuilder, store: store)
			    }
			}

			extension Book {
			    public enum __safeDI_Book_mock_2B1CDD7A4DD23EFB {}
			}
			#endif
			"""
		}
	}

	/// The file the tool generates for `App` in a cell of `layout`.
	private static func expectedApp(of layout: ReenteringFillLayout) -> String {
		switch layout {
		case .fillInstantiatesIt:
			generatedFileHeader + """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Mid)
			import Mid
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Screen {
			    public typealias __safeDI_AnalyticsBuilt = any Analytics

			    nonisolated public enum SafeDIScope_Analytics {
			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct analytics_Values {
			                public let book: Book
			            }

			            nonisolated public struct book_serviceSendableBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let analytics: (analytics_Values) -> __safeDI_Built
			                public let book_serviceSendableBuilder: (book_serviceSendableBuilder_Values) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(analytics: @escaping (analytics_Values) -> __safeDI_Built, book_serviceSendableBuilder: @escaping (book_serviceSendableBuilder_Values) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.analytics = analytics
			                    self.book_serviceSendableBuilder = book_serviceSendableBuilder
			                }
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Analytics {
			        nonisolated public struct page_serviceBuilder_Values: Sendable {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let page_serviceBuilder: @Sendable (page_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(page_serviceBuilder: @escaping @Sendable (page_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.page_serviceBuilder = page_serviceBuilder
			            }
			        }
			    }

			    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
			    public convenience init(analyticsSendableBuilder: @escaping @Sendable () -> any Analytics) {
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDISendableScope_Analytics<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDISendableScope_Analytics.__safeDI_Builder<__safeDI_Built> {
			            .init(page_serviceBuilder: { _ in __safeDI_noScope_Page_SafeDICarrierScope_Service({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope(__safeDI_builder) }) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Page_SafeDICarrierScope_Service<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(service: { __safeDI_builder() })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(analytics: { _ in __safeDI_builder() }, book_serviceSendableBuilder: { _ in __safeDI_noScope_Book_SafeDISendableCarrierScope_Service({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope(__safeDI_builder) }) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Book_SafeDISendableCarrierScope_Service<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			            .init(pageBuilder: { __safeDI_noScope_Page_SafeDICarrierScope_Service(__safeDI_builder) })
			        }
			        self.init(__safeDI_analyticsSendableBuilder: __safeDI_noScope_Screen_SafeDISendableScope_Analytics(analyticsSendableBuilder))
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// From code you write, call the initializer above instead.
			    public convenience init(__safeDI_analyticsSendableBuilder: SafeDISendableScope_Analytics.__safeDI_Builder<__safeDI_AnalyticsBuilt>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Core_Page.__safeDI_ServiceBuilt> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> DefaultService {
			            let book: Book = __safeDI_book(up: up.book_serviceSendableBuilder(SafeDIScope_Analytics.DefaultService_Scope.book_serviceSendableBuilder_Values()))
			            let analytics: any Analytics = up.analytics(SafeDIScope_Analytics.DefaultService_Scope.analytics_Values(book: book))
			            return DefaultService(analytics: analytics, book: book)
			        }
			        @inline(never) func __safeDI_book(up: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> Book {
			            _ = Book.__safeDI_Book_55BCEAB8683D88DE.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Book", declaringModule: "Mid"))
			            return Book(__safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<__safeDI_Mid_Book.__safeDI_ServiceBuilt> {
			            .init(pageBuilder: { __safeDI_pageBuilder(up: up.pageBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_pageBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Core_Page.__safeDI_ServiceBuilt> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> DefaultService {
			            let book: Book = __safeDI_book_(up: up.book_serviceSendableBuilder(SafeDIScope_Analytics.DefaultService_Scope.book_serviceSendableBuilder_Values()))
			            let analytics: any Analytics = up.analytics(SafeDIScope_Analytics.DefaultService_Scope.analytics_Values(book: book))
			            return DefaultService(analytics: analytics, book: book)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_book_(up: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> Book {
			            _ = Book.__safeDI_Book_55BCEAB8683D88DE.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Book", declaringModule: "Mid"))
			            return Book(__safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up))
			        }
			        @inline(never) func __safeDI_page(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> Page {
			            _ = Page.__safeDI_Page_CC6D10F1397D8E8C.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Page(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let page: Page = __safeDI_page(up: __safeDI_analyticsSendableBuilder.page_serviceBuilder(SafeDISendableScope_Analytics.page_serviceBuilder_Values()))
			        self.init(page: page)
			    }
			}

			public typealias __safeDI_App_Screen = Screen

			extension Screen {
			    public enum __safeDI_Screen_4884E835EACBF68D {}
			}
			"""
		case .siblingPlacesFillInstantiatesIt:
			generatedFileHeader + """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Mid)
			import Mid
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Screen {
			    public typealias __safeDI_AnalyticsBuilt = any Analytics

			    nonisolated public enum SafeDIScope_Analytics {
			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct book_serviceSendableBuilder_Values {}

			            nonisolated public struct book_loggerSendableBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let book_serviceSendableBuilder: (book_serviceSendableBuilder_Values) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>
			                public let book_loggerSendableBuilder: (book_loggerSendableBuilder_Values) -> __safeDI_Mid_Book.__safeDI_LoggerSendableCarrier<SafeDIScope_Analytics.DefaultLogger_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(book_serviceSendableBuilder: @escaping (book_serviceSendableBuilder_Values) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>, book_loggerSendableBuilder: @escaping (book_loggerSendableBuilder_Values) -> __safeDI_Mid_Book.__safeDI_LoggerSendableCarrier<SafeDIScope_Analytics.DefaultLogger_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.book_serviceSendableBuilder = book_serviceSendableBuilder
			                    self.book_loggerSendableBuilder = book_loggerSendableBuilder
			                }
			            }
			        }

			        nonisolated public enum DefaultLogger_Scope {
			            nonisolated public struct analytics_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let analytics: (analytics_Values) -> __safeDI_Built

			                public init(analytics: @escaping (analytics_Values) -> __safeDI_Built) {
			                    self.analytics = analytics
			                }
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Analytics {
			        nonisolated public struct page_serviceBuilder_Values: Sendable {}

			        nonisolated public struct page_loggerBuilder_Values: Sendable {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let page_serviceBuilder: @Sendable (page_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>
			            public let page_loggerBuilder: @Sendable (page_loggerBuilder_Values) -> __safeDI_Core_Page.__safeDI_LoggerCarrier<SafeDIScope_Analytics.DefaultLogger_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(page_serviceBuilder: @escaping @Sendable (page_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>, page_loggerBuilder: @escaping @Sendable (page_loggerBuilder_Values) -> __safeDI_Core_Page.__safeDI_LoggerCarrier<SafeDIScope_Analytics.DefaultLogger_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.page_serviceBuilder = page_serviceBuilder
			                self.page_loggerBuilder = page_loggerBuilder
			            }
			        }
			    }

			    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
			    public convenience init(analyticsSendableBuilder: @escaping @Sendable () -> any Analytics) {
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDISendableScope_Analytics<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDISendableScope_Analytics.__safeDI_Builder<__safeDI_Built> {
			            .init(page_serviceBuilder: { _ in __safeDI_noScope_Page_SafeDICarrierScope_Service({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope(__safeDI_builder) }) }, page_loggerBuilder: { _ in __safeDI_noScope_Page_SafeDICarrierScope_Logger({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultLogger_Scope(__safeDI_builder) }) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Page_SafeDICarrierScope_Service<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(service: { __safeDI_builder() })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(book_serviceSendableBuilder: { _ in __safeDI_noScope_Book_SafeDISendableCarrierScope_Service({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope(__safeDI_builder) }) }, book_loggerSendableBuilder: { _ in __safeDI_noScope_Book_SafeDISendableCarrierScope_Logger({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultLogger_Scope(__safeDI_builder) }) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Book_SafeDISendableCarrierScope_Service<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			            .init(pageBuilder: { __safeDI_noScope_Page_SafeDICarrierScope_Service(__safeDI_builder) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Book_SafeDISendableCarrierScope_Logger<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Mid_Book.__safeDI_LoggerSendableCarrier<__safeDI_Built> {
			            .init(pageBuilder: { __safeDI_noScope_Page_SafeDICarrierScope_Logger(__safeDI_builder) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Page_SafeDICarrierScope_Logger<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Core_Page.__safeDI_LoggerCarrier<__safeDI_Built> {
			            .init(logger: { _ in __safeDI_builder() })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultLogger_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDIScope_Analytics.DefaultLogger_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(analytics: { _ in __safeDI_builder() })
			        }
			        self.init(__safeDI_analyticsSendableBuilder: __safeDI_noScope_Screen_SafeDISendableScope_Analytics(analyticsSendableBuilder))
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// From code you write, call the initializer above instead.
			    public convenience init(__safeDI_analyticsSendableBuilder: SafeDISendableScope_Analytics.__safeDI_Builder<__safeDI_AnalyticsBuilt>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Core_Page.__safeDI_ServiceBuilt> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> DefaultService {
			            let book: Book = __safeDI_book(up: up.book_serviceSendableBuilder(SafeDIScope_Analytics.DefaultService_Scope.book_serviceSendableBuilder_Values()), up_above: up.book_loggerSendableBuilder(SafeDIScope_Analytics.DefaultService_Scope.book_loggerSendableBuilder_Values()))
			            return DefaultService(book: book)
			        }
			        @inline(never) func __safeDI_book(up: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>, up_above: __safeDI_Mid_Book.__safeDI_LoggerSendableCarrier<SafeDIScope_Analytics.DefaultLogger_Scope.__safeDI_Builder<any Analytics>>) -> Book {
			            _ = Book.__safeDI_Book_5A6B93E70D2E207D.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Book", declaringModule: "Mid"))
			            return Book(__safeDI_loggerSendableBuilder: __safeDI_loggerSendableBuilder(up: up_above), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<__safeDI_Mid_Book.__safeDI_ServiceBuilt> {
			            .init(pageBuilder: { __safeDI_pageBuilder(up: up.pageBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_pageBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Core_Page.__safeDI_ServiceBuilt> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> DefaultService {
			            let book: Book = __safeDI_book_(up: up.book_loggerSendableBuilder(SafeDIScope_Analytics.DefaultService_Scope.book_loggerSendableBuilder_Values()), up_above: up.book_serviceSendableBuilder(SafeDIScope_Analytics.DefaultService_Scope.book_serviceSendableBuilder_Values()))
			            return DefaultService(book: book)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_book_(up: __safeDI_Mid_Book.__safeDI_LoggerSendableCarrier<SafeDIScope_Analytics.DefaultLogger_Scope.__safeDI_Builder<any Analytics>>, up_above: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> Book {
			            _ = Book.__safeDI_Book_5A6B93E70D2E207D.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Book", declaringModule: "Mid"))
			            return Book(__safeDI_loggerSendableBuilder: __safeDI_loggerSendableBuilder(up: up), __safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_loggerSendableBuilder(up: __safeDI_Mid_Book.__safeDI_LoggerSendableCarrier<SafeDIScope_Analytics.DefaultLogger_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Mid_Book.__safeDI_LoggerSendableCarrier<__safeDI_Mid_Book.__safeDI_LoggerBuilt> {
			            .init(pageBuilder: { __safeDI_pageBuilder_(up: up.pageBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_pageBuilder_(up: __safeDI_Core_Page.__safeDI_LoggerCarrier<SafeDIScope_Analytics.DefaultLogger_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Page.__safeDI_LoggerCarrier<__safeDI_Core_Page.__safeDI_LoggerBuilt> {
			            .init(logger: { values_service in __safeDI_logger(up: up.logger(values_service)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_logger(up: SafeDIScope_Analytics.DefaultLogger_Scope.__safeDI_Builder<any Analytics>) -> DefaultLogger {
			            let analytics: any Analytics = up.analytics(SafeDIScope_Analytics.DefaultLogger_Scope.analytics_Values())
			            return DefaultLogger(analytics: analytics)
			        }
			        @inline(never) func __safeDI_loggerBuilder(up: __safeDI_Core_Page.__safeDI_LoggerCarrier<SafeDIScope_Analytics.DefaultLogger_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Page.__safeDI_LoggerCarrier<__safeDI_Core_Page.__safeDI_LoggerBuilt> {
			            .init(logger: { values_service in __safeDI_logger_(up: up.logger(values_service)) })
			        }
			        @inline(never) func __safeDI_logger_(up: SafeDIScope_Analytics.DefaultLogger_Scope.__safeDI_Builder<any Analytics>) -> DefaultLogger {
			            let analytics: any Analytics = up.analytics(SafeDIScope_Analytics.DefaultLogger_Scope.analytics_Values())
			            return DefaultLogger(analytics: analytics)
			        }
			        @inline(never) func __safeDI_page(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>, up_above: __safeDI_Core_Page.__safeDI_LoggerCarrier<SafeDIScope_Analytics.DefaultLogger_Scope.__safeDI_Builder<any Analytics>>) -> Page {
			            _ = Page.__safeDI_Page_BA8C90641C61521E.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Page(__safeDI_loggerBuilder: __safeDI_loggerBuilder(up: up_above), __safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let page: Page = __safeDI_page(up: __safeDI_analyticsSendableBuilder.page_serviceBuilder(SafeDISendableScope_Analytics.page_serviceBuilder_Values()), up_above: __safeDI_analyticsSendableBuilder.page_loggerBuilder(SafeDISendableScope_Analytics.page_loggerBuilder_Values()))
			        self.init(page: page)
			    }
			}

			public typealias __safeDI_App_Screen = Screen

			extension Screen {
			    public enum __safeDI_Screen_B254EB14BD52180C {}
			}
			"""
		case .calledMocksOwnPlacesFillInstantiatesIt:
			generatedFileHeader + """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Mid)
			import Mid
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Screen {
			    public typealias __safeDI_AnalyticsBuilt = any Analytics

			    nonisolated public enum SafeDIScope_Analytics {
			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct book_serviceSendableBuilder_Values {}

			            nonisolated public struct book_storeBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let book_serviceSendableBuilder: (book_serviceSendableBuilder_Values) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>
			                public let book_storeBuilder: (book_storeBuilder_Values) -> __safeDI_Mid_Book.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(book_serviceSendableBuilder: @escaping (book_serviceSendableBuilder_Values) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>, book_storeBuilder: @escaping (book_storeBuilder_Values) -> __safeDI_Mid_Book.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.book_serviceSendableBuilder = book_serviceSendableBuilder
			                    self.book_storeBuilder = book_storeBuilder
			                }
			            }
			        }

			        nonisolated public enum DefaultStore_Scope {
			            nonisolated public struct analytics_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let analytics: (analytics_Values) -> __safeDI_Built

			                public init(analytics: @escaping (analytics_Values) -> __safeDI_Built) {
			                    self.analytics = analytics
			                }
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Analytics {
			        nonisolated public struct page_serviceBuilder_Values: Sendable {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let page_serviceBuilder: @Sendable (page_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(page_serviceBuilder: @escaping @Sendable (page_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.page_serviceBuilder = page_serviceBuilder
			            }
			        }
			    }

			    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
			    public convenience init(analyticsSendableBuilder: @escaping @Sendable () -> any Analytics) {
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDISendableScope_Analytics<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDISendableScope_Analytics.__safeDI_Builder<__safeDI_Built> {
			            .init(page_serviceBuilder: { _ in __safeDI_noScope_Page_SafeDICarrierScope_Service({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope(__safeDI_builder) }) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Page_SafeDICarrierScope_Service<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(service: { __safeDI_builder() })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(book_serviceSendableBuilder: { _ in __safeDI_noScope_Book_SafeDISendableCarrierScope_Service({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope(__safeDI_builder) }) }, book_storeBuilder: { _ in __safeDI_noScope_Book_SafeDICarrierScope_Store({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultStore_Scope(__safeDI_builder) }) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Book_SafeDISendableCarrierScope_Service<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			            .init(pageBuilder: { __safeDI_noScope_Page_SafeDICarrierScope_Service(__safeDI_builder) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Book_SafeDICarrierScope_Store<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Mid_Book.__safeDI_StoreCarrier<__safeDI_Built> {
			            .init(store: { _ in __safeDI_builder() })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultStore_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(analytics: { _ in __safeDI_builder() })
			        }
			        self.init(__safeDI_analyticsSendableBuilder: __safeDI_noScope_Screen_SafeDISendableScope_Analytics(analyticsSendableBuilder))
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// From code you write, call the initializer above instead.
			    public convenience init(__safeDI_analyticsSendableBuilder: SafeDISendableScope_Analytics.__safeDI_Builder<__safeDI_AnalyticsBuilt>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Core_Page.__safeDI_ServiceBuilt> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> DefaultService {
			            let book: Book = __safeDI_book(up: up.book_serviceSendableBuilder(SafeDIScope_Analytics.DefaultService_Scope.book_serviceSendableBuilder_Values()), up_above: up.book_storeBuilder(SafeDIScope_Analytics.DefaultService_Scope.book_storeBuilder_Values()))
			            return DefaultService(book: book)
			        }
			        @inline(never) func __safeDI_book(up: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>, up_above: __safeDI_Mid_Book.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>>) -> Book {
			            _ = Book.__safeDI_Book_A6065A611EBF78F3.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Book", declaringModule: "Mid"))
			            return Book(__safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up), __safeDI_storeBuilder: __safeDI_storeBuilder_(up: up_above))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<__safeDI_Mid_Book.__safeDI_ServiceBuilt> {
			            .init(pageBuilder: { __safeDI_pageBuilder(up: up.pageBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_pageBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Core_Page.__safeDI_ServiceBuilt> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> DefaultService {
			            let book: Book = __safeDI_book_(up: up.book_storeBuilder(SafeDIScope_Analytics.DefaultService_Scope.book_storeBuilder_Values()), up_above: up.book_serviceSendableBuilder(SafeDIScope_Analytics.DefaultService_Scope.book_serviceSendableBuilder_Values()))
			            return DefaultService(book: book)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_book_(up: __safeDI_Mid_Book.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>>, up_above: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> Book {
			            _ = Book.__safeDI_Book_A6065A611EBF78F3.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Book", declaringModule: "Mid"))
			            return Book(__safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up_above), __safeDI_storeBuilder: __safeDI_storeBuilder(up: up))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_storeBuilder(up: __safeDI_Mid_Book.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Mid_Book.__safeDI_StoreCarrier<any Store> {
			            .init(store: { values_pageBuilder in __safeDI_store(up: up.store(values_pageBuilder)) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_store(up: SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>) -> DefaultStore {
			            let analytics: any Analytics = up.analytics(SafeDIScope_Analytics.DefaultStore_Scope.analytics_Values())
			            return DefaultStore(analytics: analytics)
			        }
			        @inline(never) func __safeDI_storeBuilder_(up: __safeDI_Mid_Book.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Mid_Book.__safeDI_StoreCarrier<any Store> {
			            .init(store: { values_pageBuilder in __safeDI_store_(up: up.store(values_pageBuilder)) })
			        }
			        @inline(never) func __safeDI_store_(up: SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>) -> DefaultStore {
			            let analytics: any Analytics = up.analytics(SafeDIScope_Analytics.DefaultStore_Scope.analytics_Values())
			            return DefaultStore(analytics: analytics)
			        }
			        @inline(never) func __safeDI_page(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> Page {
			            _ = Page.__safeDI_Page_CC6D10F1397D8E8C.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Page(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let page: Page = __safeDI_page(up: __safeDI_analyticsSendableBuilder.page_serviceBuilder(SafeDISendableScope_Analytics.page_serviceBuilder_Values()))
			        self.init(page: page)
			    }
			}

			public typealias __safeDI_App_Screen = Screen

			extension Screen {
			    public enum __safeDI_Screen_17F000DD26CE3CAF {}
			}
			"""
		case .nestedCallsFillInstantiatesIt:
			generatedFileHeader + """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Mid)
			import Mid
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Screen {
			    public typealias __safeDI_AnalyticsBuilt = any Analytics

			    nonisolated public enum SafeDIScope_Analytics {
			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct chapter_storeBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let chapter_storeBuilder: (chapter_storeBuilder_Values) -> __safeDI_Core_Chapter.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(chapter_storeBuilder: @escaping (chapter_storeBuilder_Values) -> __safeDI_Core_Chapter.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.chapter_storeBuilder = chapter_storeBuilder
			                }
			            }
			        }

			        nonisolated public enum DefaultStore_Scope {
			            nonisolated public struct analytics_Values {
			                public let book: Book
			            }

			            nonisolated public struct book_serviceSendableBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let analytics: (analytics_Values) -> __safeDI_Built
			                public let book_serviceSendableBuilder: (book_serviceSendableBuilder_Values) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(analytics: @escaping (analytics_Values) -> __safeDI_Built, book_serviceSendableBuilder: @escaping (book_serviceSendableBuilder_Values) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.analytics = analytics
			                    self.book_serviceSendableBuilder = book_serviceSendableBuilder
			                }
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Analytics {
			        nonisolated public struct page_serviceBuilder_Values: Sendable {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let page_serviceBuilder: @Sendable (page_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(page_serviceBuilder: @escaping @Sendable (page_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.page_serviceBuilder = page_serviceBuilder
			            }
			        }
			    }

			    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
			    public convenience init(analyticsSendableBuilder: @escaping @Sendable () -> any Analytics) {
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDISendableScope_Analytics<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDISendableScope_Analytics.__safeDI_Builder<__safeDI_Built> {
			            .init(page_serviceBuilder: { _ in __safeDI_noScope_Page_SafeDICarrierScope_Service({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope(__safeDI_builder) }) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Page_SafeDICarrierScope_Service<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(service: { __safeDI_builder() })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(chapter_storeBuilder: { _ in __safeDI_noScope_Chapter_SafeDICarrierScope_Store({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultStore_Scope(__safeDI_builder) }) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Chapter_SafeDICarrierScope_Store<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Core_Chapter.__safeDI_StoreCarrier<__safeDI_Built> {
			            .init(store: { __safeDI_builder() })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultStore_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(analytics: { _ in __safeDI_builder() }, book_serviceSendableBuilder: { _ in __safeDI_noScope_Book_SafeDISendableCarrierScope_Service({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope(__safeDI_builder) }) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Book_SafeDISendableCarrierScope_Service<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			            .init(pageBuilder: { __safeDI_noScope_Page_SafeDICarrierScope_Service(__safeDI_builder) })
			        }
			        self.init(__safeDI_analyticsSendableBuilder: __safeDI_noScope_Screen_SafeDISendableScope_Analytics(analyticsSendableBuilder))
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// From code you write, call the initializer above instead.
			    public convenience init(__safeDI_analyticsSendableBuilder: SafeDISendableScope_Analytics.__safeDI_Builder<__safeDI_AnalyticsBuilt>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Core_Page.__safeDI_ServiceBuilt> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> DefaultService {
			            let chapter: Chapter = __safeDI_chapter(up: up.chapter_storeBuilder(SafeDIScope_Analytics.DefaultService_Scope.chapter_storeBuilder_Values()))
			            return DefaultService(chapter: chapter)
			        }
			        @inline(never) func __safeDI_chapter(up: __safeDI_Core_Chapter.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>>) -> Chapter {
			            _ = Chapter.__safeDI_Chapter_C2B4DD008D11C74A.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Chapter(__safeDI_storeBuilder: __safeDI_storeBuilder(up: up))
			        }
			        @inline(never) func __safeDI_storeBuilder(up: __safeDI_Core_Chapter.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Chapter.__safeDI_StoreCarrier<__safeDI_Core_Chapter.__safeDI_StoreBuilt> {
			            .init(store: { __safeDI_store(up: up.store()) })
			        }
			        @inline(never) func __safeDI_store(up: SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>) -> DefaultStore {
			            let book: Book = __safeDI_book(up: up.book_serviceSendableBuilder(SafeDIScope_Analytics.DefaultStore_Scope.book_serviceSendableBuilder_Values()))
			            let analytics: any Analytics = up.analytics(SafeDIScope_Analytics.DefaultStore_Scope.analytics_Values(book: book))
			            return DefaultStore(analytics: analytics, book: book)
			        }
			        @inline(never) func __safeDI_book(up: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> Book {
			            _ = Book.__safeDI_Book_55BCEAB8683D88DE.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Book", declaringModule: "Mid"))
			            return Book(__safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<__safeDI_Mid_Book.__safeDI_ServiceBuilt> {
			            .init(pageBuilder: { __safeDI_pageBuilder(up: up.pageBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_pageBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Core_Page.__safeDI_ServiceBuilt> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> DefaultService {
			            let chapter: Chapter = __safeDI_chapter_(up: up.chapter_storeBuilder(SafeDIScope_Analytics.DefaultService_Scope.chapter_storeBuilder_Values()))
			            return DefaultService(chapter: chapter)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_chapter_(up: __safeDI_Core_Chapter.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>>) -> Chapter {
			            _ = Chapter.__safeDI_Chapter_C2B4DD008D11C74A.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Chapter(__safeDI_storeBuilder: __safeDI_storeBuilder_(up: up))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_storeBuilder_(up: __safeDI_Core_Chapter.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Chapter.__safeDI_StoreCarrier<__safeDI_Core_Chapter.__safeDI_StoreBuilt> {
			            .init(store: { __safeDI_store_(up: up.store()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_store_(up: SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>) -> DefaultStore {
			            let book: Book = __safeDI_book_(up: up.book_serviceSendableBuilder(SafeDIScope_Analytics.DefaultStore_Scope.book_serviceSendableBuilder_Values()))
			            let analytics: any Analytics = up.analytics(SafeDIScope_Analytics.DefaultStore_Scope.analytics_Values(book: book))
			            return DefaultStore(analytics: analytics, book: book)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_book_(up: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> Book {
			            _ = Book.__safeDI_Book_55BCEAB8683D88DE.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Book", declaringModule: "Mid"))
			            return Book(__safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up))
			        }
			        @inline(never) func __safeDI_page(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> Page {
			            _ = Page.__safeDI_Page_CC6D10F1397D8E8C.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Page(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let page: Page = __safeDI_page(up: __safeDI_analyticsSendableBuilder.page_serviceBuilder(SafeDISendableScope_Analytics.page_serviceBuilder_Values()))
			        self.init(page: page)
			    }
			}

			public typealias __safeDI_App_Screen = Screen

			extension Screen {
			    public enum __safeDI_Screen_C1E8FC6866C9CD22 {}
			}
			"""
		case .fillAroundNestedCallInstantiatesIt:
			generatedFileHeader + """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Mid)
			import Mid
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Screen {
			    public typealias __safeDI_AnalyticsBuilt = any Analytics

			    nonisolated public enum SafeDIScope_Analytics {
			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct analytics_Values {
			                public let chapter: Chapter
			            }

			            nonisolated public struct chapter_storeBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let analytics: (analytics_Values) -> __safeDI_Built
			                public let chapter_storeBuilder: (chapter_storeBuilder_Values) -> __safeDI_Core_Chapter.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(analytics: @escaping (analytics_Values) -> __safeDI_Built, chapter_storeBuilder: @escaping (chapter_storeBuilder_Values) -> __safeDI_Core_Chapter.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.analytics = analytics
			                    self.chapter_storeBuilder = chapter_storeBuilder
			                }
			            }
			        }

			        nonisolated public enum DefaultStore_Scope {
			            nonisolated public struct book_serviceSendableBuilder_Values {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let book_serviceSendableBuilder: (book_serviceSendableBuilder_Values) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			                public init(book_serviceSendableBuilder: @escaping (book_serviceSendableBuilder_Values) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                    self.book_serviceSendableBuilder = book_serviceSendableBuilder
			                }
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Analytics {
			        nonisolated public struct page_serviceBuilder_Values: Sendable {}

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let page_serviceBuilder: @Sendable (page_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>

			            public init(page_serviceBuilder: @escaping @Sendable (page_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>) {
			                self.page_serviceBuilder = page_serviceBuilder
			            }
			        }
			    }

			    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
			    public convenience init(analyticsSendableBuilder: @escaping @Sendable () -> any Analytics) {
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDISendableScope_Analytics<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDISendableScope_Analytics.__safeDI_Builder<__safeDI_Built> {
			            .init(page_serviceBuilder: { _ in __safeDI_noScope_Page_SafeDICarrierScope_Service({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope(__safeDI_builder) }) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Page_SafeDICarrierScope_Service<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(service: { __safeDI_builder() })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(analytics: { _ in __safeDI_builder() }, chapter_storeBuilder: { _ in __safeDI_noScope_Chapter_SafeDICarrierScope_Store({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultStore_Scope(__safeDI_builder) }) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Chapter_SafeDICarrierScope_Store<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Core_Chapter.__safeDI_StoreCarrier<__safeDI_Built> {
			            .init(store: { __safeDI_builder() })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultStore_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(book_serviceSendableBuilder: { _ in __safeDI_noScope_Book_SafeDISendableCarrierScope_Service({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope(__safeDI_builder) }) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Book_SafeDISendableCarrierScope_Service<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<__safeDI_Built> {
			            .init(pageBuilder: { __safeDI_noScope_Page_SafeDICarrierScope_Service(__safeDI_builder) })
			        }
			        self.init(__safeDI_analyticsSendableBuilder: __safeDI_noScope_Screen_SafeDISendableScope_Analytics(analyticsSendableBuilder))
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// From code you write, call the initializer above instead.
			    public convenience init(__safeDI_analyticsSendableBuilder: SafeDISendableScope_Analytics.__safeDI_Builder<__safeDI_AnalyticsBuilt>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Core_Page.__safeDI_ServiceBuilt> {
			            .init(service: { __safeDI_service(up: up.service()) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> DefaultService {
			            let chapter: Chapter = __safeDI_chapter(up: up.chapter_storeBuilder(SafeDIScope_Analytics.DefaultService_Scope.chapter_storeBuilder_Values()))
			            let analytics: any Analytics = up.analytics(SafeDIScope_Analytics.DefaultService_Scope.analytics_Values(chapter: chapter))
			            return DefaultService(analytics: analytics, chapter: chapter)
			        }
			        @inline(never) func __safeDI_chapter(up: __safeDI_Core_Chapter.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>>) -> Chapter {
			            _ = Chapter.__safeDI_Chapter_C2B4DD008D11C74A.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Chapter(__safeDI_storeBuilder: __safeDI_storeBuilder(up: up))
			        }
			        @inline(never) func __safeDI_storeBuilder(up: __safeDI_Core_Chapter.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Chapter.__safeDI_StoreCarrier<__safeDI_Core_Chapter.__safeDI_StoreBuilt> {
			            .init(store: { __safeDI_store(up: up.store()) })
			        }
			        @inline(never) func __safeDI_store(up: SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>) -> DefaultStore {
			            let book: Book = __safeDI_book(up: up.book_serviceSendableBuilder(SafeDIScope_Analytics.DefaultStore_Scope.book_serviceSendableBuilder_Values()))
			            return DefaultStore(book: book)
			        }
			        @inline(never) func __safeDI_book(up: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> Book {
			            _ = Book.__safeDI_Book_55BCEAB8683D88DE.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Book", declaringModule: "Mid"))
			            return Book(__safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceSendableBuilder(up: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<__safeDI_Mid_Book.__safeDI_ServiceBuilt> {
			            .init(pageBuilder: { __safeDI_pageBuilder(up: up.pageBuilder()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_pageBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Core_Page.__safeDI_ServiceBuilt> {
			            .init(service: { __safeDI_service_(up: up.service()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> DefaultService {
			            let chapter: Chapter = __safeDI_chapter_(up: up.chapter_storeBuilder(SafeDIScope_Analytics.DefaultService_Scope.chapter_storeBuilder_Values()))
			            let analytics: any Analytics = up.analytics(SafeDIScope_Analytics.DefaultService_Scope.analytics_Values(chapter: chapter))
			            return DefaultService(analytics: analytics, chapter: chapter)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_chapter_(up: __safeDI_Core_Chapter.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>>) -> Chapter {
			            _ = Chapter.__safeDI_Chapter_C2B4DD008D11C74A.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Chapter(__safeDI_storeBuilder: __safeDI_storeBuilder_(up: up))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_storeBuilder_(up: __safeDI_Core_Chapter.__safeDI_StoreCarrier<SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>>) -> __safeDI_Core_Chapter.__safeDI_StoreCarrier<__safeDI_Core_Chapter.__safeDI_StoreBuilt> {
			            .init(store: { __safeDI_store_(up: up.store()) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_store_(up: SafeDIScope_Analytics.DefaultStore_Scope.__safeDI_Builder<any Analytics>) -> DefaultStore {
			            let book: Book = __safeDI_book_(up: up.book_serviceSendableBuilder(SafeDIScope_Analytics.DefaultStore_Scope.book_serviceSendableBuilder_Values()))
			            return DefaultStore(book: book)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_book_(up: __safeDI_Mid_Book.__safeDI_ServiceSendableCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> Book {
			            _ = Book.__safeDI_Book_55BCEAB8683D88DE.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Book", declaringModule: "Mid"))
			            return Book(__safeDI_serviceSendableBuilder: __safeDI_serviceSendableBuilder(up: up))
			        }
			        @inline(never) func __safeDI_page(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>) -> Page {
			            _ = Page.__safeDI_Page_CC6D10F1397D8E8C.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Page(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up))
			        }
			        let page: Page = __safeDI_page(up: __safeDI_analyticsSendableBuilder.page_serviceBuilder(SafeDISendableScope_Analytics.page_serviceBuilder_Values()))
			        self.init(page: page)
			    }
			}

			public typealias __safeDI_App_Screen = Screen

			extension Screen {
			    public enum __safeDI_Screen_A70584A49C94F6E8 {}
			}
			"""
		case .fillCallsCalledTypeItselfBesideUncalledHolder:
			generatedFileHeader + """
			#if canImport(Core)
			import Core
			#endif
			#if canImport(Mid)
			import Mid
			#endif
			#if canImport(SafeDI)
			import SafeDI
			#endif

			extension Screen {
			    public typealias __safeDI_AnalyticsBuilt = any Analytics

			    nonisolated public enum SafeDIScope_Analytics {
			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct analytics_Values {
			                public let pageBuilder: SendableInstantiator<Page>
			            }

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
			                public let analytics: (analytics_Values) -> __safeDI_Built

			                public init(analytics: @escaping (analytics_Values) -> __safeDI_Built) {
			                    self.analytics = analytics
			                }
			            }
			        }
			    }

			    nonisolated public enum SafeDISendableScope_Analytics {
			        nonisolated public struct page_serviceBuilder_Values: Sendable {}

			        nonisolated public struct page_serviceBuilder_Sendable_Values: Sendable {}

			        nonisolated public enum DefaultService_Scope {
			            nonisolated public struct pageBuilder_serviceBuilder_Values: Sendable {}

			            nonisolated public struct pageBuilder_serviceBuilder_Sendable_Values: Sendable {}

			            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			                public let pageBuilder_serviceBuilder: @Sendable (pageBuilder_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>
			                public let pageBuilder_serviceBuilder_Sendable: @Sendable (pageBuilder_serviceBuilder_Sendable_Values) -> SafeDISendableScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>

			                public init(pageBuilder_serviceBuilder: @escaping @Sendable (pageBuilder_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>, pageBuilder_serviceBuilder_Sendable: @escaping @Sendable (pageBuilder_serviceBuilder_Sendable_Values) -> SafeDISendableScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>) {
			                    self.pageBuilder_serviceBuilder = pageBuilder_serviceBuilder
			                    self.pageBuilder_serviceBuilder_Sendable = pageBuilder_serviceBuilder_Sendable
			                }
			            }
			        }

			        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
			        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
			            public let page_serviceBuilder: @Sendable (page_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>
			            public let page_serviceBuilder_Sendable: @Sendable (page_serviceBuilder_Sendable_Values) -> SafeDISendableScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>

			            public init(page_serviceBuilder: @escaping @Sendable (page_serviceBuilder_Values) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>>, page_serviceBuilder_Sendable: @escaping @Sendable (page_serviceBuilder_Sendable_Values) -> SafeDISendableScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built>) {
			                self.page_serviceBuilder = page_serviceBuilder
			                self.page_serviceBuilder_Sendable = page_serviceBuilder_Sendable
			            }
			        }
			    }

			    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns.
			    public convenience init(analyticsSendableBuilder: @escaping @Sendable () -> any Analytics) {
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDISendableScope_Analytics<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDISendableScope_Analytics.__safeDI_Builder<__safeDI_Built> {
			            .init(page_serviceBuilder: { _ in __safeDI_noScope_Page_SafeDICarrierScope_Service({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope(__safeDI_builder) }) }, page_serviceBuilder_Sendable: { _ in __safeDI_noScope_Screen_SafeDISendableScope_Analytics_DefaultService_Scope(__safeDI_builder) })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Page_SafeDICarrierScope_Service<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Built> {
			            .init(service: { __safeDI_builder() })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(analytics: { _ in __safeDI_builder() })
			        }
			        @Sendable nonisolated func __safeDI_noScope_Screen_SafeDISendableScope_Analytics_DefaultService_Scope<__safeDI_Built>(_ __safeDI_builder: @escaping @Sendable () -> __safeDI_Built) -> __safeDI_App_Screen.SafeDISendableScope_Analytics.DefaultService_Scope.__safeDI_Builder<__safeDI_Built> {
			            .init(pageBuilder_serviceBuilder: { _ in __safeDI_noScope_Page_SafeDICarrierScope_Service({ __safeDI_noScope_Screen_SafeDIScope_Analytics_DefaultService_Scope(__safeDI_builder) }) }, pageBuilder_serviceBuilder_Sendable: { _ in __safeDI_noScope_Screen_SafeDISendableScope_Analytics_DefaultService_Scope(__safeDI_builder) })
			        }
			        self.init(__safeDI_analyticsSendableBuilder: __safeDI_noScope_Screen_SafeDISendableScope_Analytics(analyticsSendableBuilder))
			    }

			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// From code you write, call the initializer above instead.
			    public convenience init(__safeDI_analyticsSendableBuilder: SafeDISendableScope_Analytics.__safeDI_Builder<__safeDI_AnalyticsBuilt>) {
			        @inline(never) func __safeDI_serviceBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>, up_above: SafeDISendableScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Core_Page.__safeDI_ServiceBuilt> {
			            .init(service: { __safeDI_service(up: up.service(), up_above: up_above) })
			        }
			        @inline(never) func __safeDI_service(up: SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>, up_above: SafeDISendableScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> DefaultService {
			            let up_above_pageBuilder_serviceBuilder = up_above.pageBuilder_serviceBuilder
			            let up_above_pageBuilder_serviceBuilder_Sendable = up_above.pageBuilder_serviceBuilder_Sendable
			            let pageBuilder = SendableInstantiator<Page> {
			                __safeDI_pageBuilder(up: up_above_pageBuilder_serviceBuilder(SafeDISendableScope_Analytics.DefaultService_Scope.pageBuilder_serviceBuilder_Values()), up_above: up_above_pageBuilder_serviceBuilder_Sendable(SafeDISendableScope_Analytics.DefaultService_Scope.pageBuilder_serviceBuilder_Sendable_Values()))
			            }
			            let analytics: any Analytics = up.analytics(SafeDIScope_Analytics.DefaultService_Scope.analytics_Values(pageBuilder: pageBuilder))
			            return DefaultService(analytics: analytics, pageBuilder: pageBuilder)
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_pageBuilder(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>, up_above: SafeDISendableScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> Page {
			            _ = Page.__safeDI_Page_CC6D10F1397D8E8C.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Page(__safeDI_serviceBuilder: __safeDI_serviceBuilder_(up: up, up_above: up_above))
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_serviceBuilder_(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>, up_above: SafeDISendableScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> __safeDI_Core_Page.__safeDI_ServiceCarrier<__safeDI_Core_Page.__safeDI_ServiceBuilt> {
			            .init(service: { __safeDI_service_(up: up.service(), up_above: up_above) })
			        }
			        @inline(never) @Sendable nonisolated func __safeDI_service_(up: SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>, up_above: SafeDISendableScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> DefaultService {
			            let up_above_pageBuilder_serviceBuilder = up_above.pageBuilder_serviceBuilder
			            let up_above_pageBuilder_serviceBuilder_Sendable = up_above.pageBuilder_serviceBuilder_Sendable
			            let pageBuilder = SendableInstantiator<Page> {
			                __safeDI_pageBuilder(up: up_above_pageBuilder_serviceBuilder(SafeDISendableScope_Analytics.DefaultService_Scope.pageBuilder_serviceBuilder_Values()), up_above: up_above_pageBuilder_serviceBuilder_Sendable(SafeDISendableScope_Analytics.DefaultService_Scope.pageBuilder_serviceBuilder_Sendable_Values()))
			            }
			            let analytics: any Analytics = up.analytics(SafeDIScope_Analytics.DefaultService_Scope.analytics_Values(pageBuilder: pageBuilder))
			            return DefaultService(analytics: analytics, pageBuilder: pageBuilder)
			        }
			        @inline(never) func __safeDI_page(up: __safeDI_Core_Page.__safeDI_ServiceCarrier<SafeDIScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>>, up_above: SafeDISendableScope_Analytics.DefaultService_Scope.__safeDI_Builder<any Analytics>) -> Page {
			            _ = Page.__safeDI_Page_CC6D10F1397D8E8C.self\(MultiModuleIntegration.moduleInfo.seamCallComment(type: "Page", declaringModule: "Core"))
			            return Page(__safeDI_serviceBuilder: __safeDI_serviceBuilder(up: up, up_above: up_above))
			        }
			        let page: Page = __safeDI_page(up: __safeDI_analyticsSendableBuilder.page_serviceBuilder(SafeDISendableScope_Analytics.page_serviceBuilder_Values()), up_above: __safeDI_analyticsSendableBuilder.page_serviceBuilder_Sendable(SafeDISendableScope_Analytics.page_serviceBuilder_Sendable_Values()))
			        self.init(page: page)
			    }
			}

			public typealias __safeDI_App_Screen = Screen

			extension Screen {
			    public enum __safeDI_Screen_6D8653B4D25DA0CA {}
			}
			"""
		}
	}
}
