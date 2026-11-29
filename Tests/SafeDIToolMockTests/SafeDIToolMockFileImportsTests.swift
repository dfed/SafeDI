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

/// A laid-out mock root's file imports what its own text uses: the modules of the types its own level and the rows it
/// spells build, and of the types it calls homes on. The file that hosts a home imports what the home's text uses, so a
/// root whose file calls the home of a row with a fulfiller of another module imports nothing for it.
struct SafeDIToolMockFileImportsTests: ~Copyable {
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
	mutating func mock_importsModuleOfFulfillerOnlyInFileHostingHome_whenAnotherRootCallsTheHome() async throws {
		// `Feature`'s home builds `ServiceImpl`, of `Impl`, which no file of `App` imports. `AlphaScreen`, the first caller
		// in source order, hosts the home, so its file imports `Impl`; `BetaScreen`'s calls the home, which names only
		// `Feature`, so its file imports nothing for it, and compiles under `MemberImportVisibility`.
		let output = try await Self.withHomes {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(compilerSettings: VerificationCompilerSettings(upcomingFeatures: [existentialAnyFeature, "MemberImportVisibility"])),
				integration: .swiftPackagePlugin,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.modules["App"]?.generatedFiles == [
			"AlphaScreen+SafeDIMock.swift": generatedFileHeader + """
			#if canImport(Contracts)
			import Contracts
			#endif
			#if canImport(Impl)
			import Impl
			#endif

			#if DEBUG
			extension AlphaScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            shared: Shared.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                shared: shared
			            )
			        }

			        var shared: Shared.SafeDIMockConfiguration { __safeDI_storage.shared }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                shared: Shared.SafeDIMockConfiguration
			            ) {
			                self.shared = shared
			            }

			            let shared: Shared.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> AlphaScreen {
			        func __safeDI_shared(safeDIOverrides: Shared.SafeDIMockConfiguration) -> Shared {
			            let feature: Feature = Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.feature)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Shared(feature: feature) }
			        }
			        let shared: Shared = __safeDI_shared(safeDIOverrides: safeDIOverrides.shared)
			        return AlphaScreen(shared: shared)
			    }
			}
			#endif

			#if DEBUG
			extension Feature {
			    static func __safeDI_mockBuilder(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
			        let service: any Service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { ServiceImpl() }
			        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(service) } else { Feature(service: service) }
			    }
			}
			#endif
			""",
			"BetaScreen+SafeDIMock.swift": generatedFileHeader + """
			#if canImport(Contracts)
			import Contracts
			#endif

			#if DEBUG
			extension BetaScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            shared: Shared.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                shared: shared
			            )
			        }

			        var shared: Shared.SafeDIMockConfiguration { __safeDI_storage.shared }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                shared: Shared.SafeDIMockConfiguration
			            ) {
			                self.shared = shared
			            }

			            let shared: Shared.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> BetaScreen {
			        func __safeDI_shared(safeDIOverrides: Shared.SafeDIMockConfiguration) -> Shared {
			            let feature: Feature = Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.feature)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Shared(feature: feature) }
			        }
			        let shared: Shared = __safeDI_shared(safeDIOverrides: safeDIOverrides.shared)
			        return BetaScreen(shared: shared)
			    }
			}
			#endif
			""",
			"GammaScreen+SafeDIMock.swift": generatedFileHeader + """
			#if canImport(Contracts)
			import Contracts
			#endif

			#if DEBUG
			extension GammaScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            panel: (() -> Panel)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                panel: panel
			            )
			        }

			        var panel: (() -> Panel)? { __safeDI_storage.panel }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                panel: (() -> Panel)?
			            ) {
			                self.panel = panel
			            }

			            let panel: (() -> Panel)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> GammaScreen {
			        let panel = if let safeDIBuilder = safeDIOverrides.panel { safeDIBuilder() } else { Panel() }
			        return GammaScreen(panel: panel)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if canImport(Contracts)
			import Contracts
			#endif

			#if DEBUG
			extension Feature {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            service: (() -> any Service)? = nil,
			            _ safeDIBuilder: ((any Service) -> Feature)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                service: service,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var service: (() -> any Service)? { __safeDI_storage.service }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((any Service) -> Feature)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                service: (() -> any Service)?,
			                safeDIBuilder: ((any Service) -> Feature)?
			            ) {
			                self.service = service
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let service: (() -> any Service)?
			            let safeDIBuilder: ((any Service) -> Feature)?
			        }
			    }
			}

			extension Shared {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            feature: Feature.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Feature) -> Shared)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                feature: feature,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var feature: Feature.SafeDIMockConfiguration { __safeDI_storage.feature }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Feature) -> Shared)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                feature: Feature.SafeDIMockConfiguration,
			                safeDIBuilder: ((Feature) -> Shared)?
			            ) {
			                self.feature = feature
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let feature: Feature.SafeDIMockConfiguration
			            let safeDIBuilder: ((Feature) -> Shared)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_importsModuleWritingMockOnlyInFileHostingHome_whenAnotherRootCallsTheHome() async throws {
		// `Fakes` writes `ServiceImpl`'s mock, which `Feature`'s home calls: an import only the home's text needs, which only
		// the file hosting the home, `AlphaScreen`'s, takes.
		let output = try await Self.withHomes {
			try await executeSafeDIToolMultiModuleTest(
				modules: Self.modules(compilerSettings: VerificationCompilerSettings(), fakes: true),
				integration: .swiftPackagePlugin,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.modules["App"]?.generatedFiles == [
			"AlphaScreen+SafeDIMock.swift": generatedFileHeader + """
			#if canImport(Contracts)
			import Contracts
			#endif
			#if canImport(Fakes)
			import Fakes
			#endif
			#if canImport(Impl)
			import Impl
			#endif

			#if DEBUG
			extension AlphaScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            shared: Shared.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                shared: shared
			            )
			        }

			        var shared: Shared.SafeDIMockConfiguration { __safeDI_storage.shared }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                shared: Shared.SafeDIMockConfiguration
			            ) {
			                self.shared = shared
			            }

			            let shared: Shared.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> AlphaScreen {
			        func __safeDI_shared(safeDIOverrides: Shared.SafeDIMockConfiguration) -> Shared {
			            let feature: Feature = Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.feature)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Shared(feature: feature) }
			        }
			        let shared: Shared = __safeDI_shared(safeDIOverrides: safeDIOverrides.shared)
			        return AlphaScreen(shared: shared)
			    }
			}
			#endif

			#if DEBUG
			extension Feature {
			    static func __safeDI_mockBuilder(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
			        let service: any Service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { ServiceImpl.fake() }
			        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(service) } else { Feature(service: service) }
			    }
			}
			#endif
			""",
			"BetaScreen+SafeDIMock.swift": generatedFileHeader + """
			#if canImport(Contracts)
			import Contracts
			#endif
			#if canImport(Impl)
			import Impl
			#endif

			#if DEBUG
			extension BetaScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            shared: Shared.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                shared: shared
			            )
			        }

			        var shared: Shared.SafeDIMockConfiguration { __safeDI_storage.shared }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                shared: Shared.SafeDIMockConfiguration
			            ) {
			                self.shared = shared
			            }

			            let shared: Shared.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> BetaScreen {
			        func __safeDI_shared(safeDIOverrides: Shared.SafeDIMockConfiguration) -> Shared {
			            let feature: Feature = Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.feature)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Shared(feature: feature) }
			        }
			        let shared: Shared = __safeDI_shared(safeDIOverrides: safeDIOverrides.shared)
			        return BetaScreen(shared: shared)
			    }
			}
			#endif
			""",
			"GammaScreen+SafeDIMock.swift": generatedFileHeader + """
			#if canImport(Contracts)
			import Contracts
			#endif
			#if canImport(Impl)
			import Impl
			#endif

			#if DEBUG
			extension GammaScreen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            panel: (() -> Panel)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                panel: panel
			            )
			        }

			        var panel: (() -> Panel)? { __safeDI_storage.panel }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                panel: (() -> Panel)?
			            ) {
			                self.panel = panel
			            }

			            let panel: (() -> Panel)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> GammaScreen {
			        let panel = if let safeDIBuilder = safeDIOverrides.panel { safeDIBuilder() } else { Panel() }
			        return GammaScreen(panel: panel)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": generatedFileHeader + """
			#if canImport(Contracts)
			import Contracts
			#endif
			#if canImport(Impl)
			import Impl
			#endif

			#if DEBUG
			extension Feature {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            service: (() -> any Service)? = nil,
			            _ safeDIBuilder: ((any Service) -> Feature)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                service: service,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var service: (() -> any Service)? { __safeDI_storage.service }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((any Service) -> Feature)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                service: (() -> any Service)?,
			                safeDIBuilder: ((any Service) -> Feature)?
			            ) {
			                self.service = service
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let service: (() -> any Service)?
			            let safeDIBuilder: ((any Service) -> Feature)?
			        }
			    }
			}

			extension Shared {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            feature: Feature.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Feature) -> Shared)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                feature: feature,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var feature: Feature.SafeDIMockConfiguration { __safeDI_storage.feature }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Feature) -> Shared)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                feature: Feature.SafeDIMockConfiguration,
			                safeDIBuilder: ((Feature) -> Shared)?
			            ) {
			                self.feature = feature
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let feature: Feature.SafeDIMockConfiguration
			            let safeDIBuilder: ((Feature) -> Shared)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func withHomes<Result>(_ body: () async throws -> Result) async throws -> Result {
		try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await MockBuilderHomesObservation.$writesHomes.withValue(true) {
					try await body()
				}
			}
		}
	}

	/// `Contracts` declares `Service`, `Impl` its fulfiller `ServiceImpl`, `Fakes`, where `fakes`, a hand-written mock of
	/// it, and `App`, whose files import only `Contracts`, two mocked screens that each build `shared: Shared`, which builds
	/// `feature: Feature`, a row of both worlds with a home, which builds `ServiceImpl` for `any Service`, and a third,
	/// `GammaScreen`, whose world reaches no row, so its file imports nothing for one.
	private static func modules(compilerSettings: VerificationCompilerSettings, fakes: Bool = false) -> [ModuleFixture] {
		var modules = [
			ModuleFixture(name: "Contracts", packageName: "App", swiftFileContent: ["public protocol Service {}\n"], compilerSettings: compilerSettings),
			ModuleFixture(name: "Impl", packageName: "App", swiftFileContent: ["""
			import Contracts

			@Instantiable
			public struct ServiceImpl: Instantiable, Service {
			    public init() {}
			}
			"""], dependencies: ["Contracts"], compilerSettings: compilerSettings),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
				"""
				import Contracts

				@Instantiable(generateMock: true)
				public struct AlphaScreen: Instantiable {
				    public init(shared: Shared) {
				        self.shared = shared
				    }

				    @Instantiated let shared: Shared
				}
				""",
				"""
				import Contracts

				@Instantiable(generateMock: true)
				public struct BetaScreen: Instantiable {
				    public init(shared: Shared) {
				        self.shared = shared
				    }

				    @Instantiated let shared: Shared
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public struct GammaScreen: Instantiable {
				    public init(panel: Panel) {
				        self.panel = panel
				    }

				    @Instantiated let panel: Panel
				}
				""",
				"""
				@Instantiable
				public struct Panel: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public struct Shared: Instantiable {
				    public init(feature: Feature) {
				        self.feature = feature
				    }

				    @Instantiated let feature: Feature
				}
				""",
				"""
				import Contracts

				@Instantiable
				public struct Feature: Instantiable {
				    public init(service: any Service) {
				        self.service = service
				    }

				    @Instantiated(fulfilledByType: "ServiceImpl") let service: any Service
				}
				""",
			], dependencies: fakes ? ["Contracts", "Impl", "Fakes"] : ["Contracts", "Impl"], compilerSettings: compilerSettings),
		]
		if fakes {
			modules.insert(ModuleFixture(name: "Fakes", packageName: "App", swiftFileContent: ["""
			import Impl

			@Instantiable(mockOnly: true, customMockName: "fake")
			extension ServiceImpl: Instantiable {
			    public static func fake() -> ServiceImpl {
			        ServiceImpl()
			    }
			}
			"""], dependencies: ["Impl"], compilerSettings: compilerSettings), at: 2)
		}
		return modules
	}
}
