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

/// Which mock worlds take rows where the mocks call their types' homes (`MockWorldsSharing.worldsLaidOut`): a world whose
/// root is one call of its own type's home takes none.
struct SafeDIToolMockWorldsLayoutTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests of a root left out with no home to call

	/// `Service` has its own mock and is built twice beneath `Root`'s: plainly by `Screen`, whose row calls a row each world
	/// spells, so it is no input of the module's pass of rows, and erased as `anyService` by `Feature`, which `Screen` receives
	/// under another name. The layout leaves `Service`'s world out of the rows for its one homed row, which no input of the
	/// pass lays out, so the pass spells no home: `Service`'s root is named from its world and laid out as a named root,
	/// rather than refused, and its mock is the one 2.4.5 writes.
	@Test
	mutating func mock_namesRootLeftOutOfRows_whenPassOfRowsSpellsNoHomeOfItsOwn() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: [
			"AnyService.swift": """
			public final class AnyService {
			    public init(_ value: Service) { self.value = value }
			    public let value: Service
			}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(feature: Feature) { self.feature = feature }
			    @Instantiated let feature: Feature
			}
			""",
			"Feature.swift": """
			@Instantiable
			public final class Feature: Instantiable {
			    public init(screen: Screen, anyService: AnyService) {
			        self.screen = screen
			        self.anyService = anyService
			    }
			    @Instantiated let screen: Screen
			    @Instantiated(fulfilledByType: "Service", erasedToConcreteExistential: true) let anyService: AnyService
			}
			""",
			"Screen.swift": """
			@Instantiable
			public final class Screen: Instantiable {
			    public init(service: Service, serviceAlias: AnyService) {
			        self.service = service
			        self.serviceAlias = serviceAlias
			    }
			    @Instantiated let service: Service
			    @Received(fulfilledByDependencyNamed: "anyService", ofType: AnyService.self) let serviceAlias: AnyService
			}
			""",
			"Service.swift": """
			@Instantiable(generateMock: true)
			public final class Service: Instantiable {
			    public init(engine: Engine) { self.engine = engine }
			    @Instantiated let engine: Engine
			}
			""",
			"Engine.swift": """
			@Instantiable
			public final class Engine: Instantiable {
			    public init() {}
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Service+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Service {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            engine: (() -> Engine)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                engine: engine
		            )
		        }

		        var engine: (() -> Engine)? { __safeDI_storage.engine }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                engine: (() -> Engine)?
		            ) {
		                self.engine = engine
		            }

		            let engine: (() -> Engine)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Service {
		        let engine = if let safeDIBuilder = safeDIOverrides.engine { safeDIBuilder() } else { Engine() }
		        return Service(engine: engine)
		    }
		}
		#endif

		#if DEBUG
		extension Service {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            engine: (() -> Engine)? = nil,
		            _ safeDIBuilder: ((Engine) -> Service)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                engine: engine,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var engine: (() -> Engine)? { __safeDI_storage.engine }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Engine) -> Service)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                engine: (() -> Engine)?,
		                safeDIBuilder: ((Engine) -> Service)?
		            ) {
		                self.engine = engine
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let engine: (() -> Engine)?
		            let safeDIBuilder: ((Engine) -> Service)?
		        }
		    }
		}
		#endif
		""")
	}

	// MARK: Tests of the loop over generated relations

	// MARK: Tests through the pipeline

	// MARK: Roots lowered with no names

	/// `Feature`'s world is left out of the rows, so its root is never named: its `mock()` is one call of its own type's
	/// home, lowered from its declaration and the home's row alone, the same text as when every world is laid out and its
	/// root is named, and the same as the oracle's lowering of the root named.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsOwnHomeWithNoNames_whenWorldIsLeftOutOfRows() async throws {
		let (output, differences) = try await layoutComparingRecords(of: Self.homedFeatureFixture)
		#expect(differences == [])
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mark: (() -> Mark)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?
		            ) {
		                self.mark = mark
		            }

		            let mark: (() -> Mark)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        return Feature.__safeDI_mockBuilder(safeDIOverrides: .init(mark: safeDIOverrides.mark))
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            mark: (() -> Mark)? = nil,
		            _ safeDIBuilder: ((Mark) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Mark) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?,
		                safeDIBuilder: ((Mark) -> Feature)?
		            ) {
		                self.mark = mark
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let mark: (() -> Mark)?
		            let safeDIBuilder: ((Mark) -> Feature)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    static func __safeDI_mockBuilder(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(mark) } else { Feature(mark: mark) }
		    }
		}
		#endif
		""")
	}

	/// `Feature`'s world is left out of the rows, as in a module of its own, while `Feed`, a module `App` depends on, declares
	/// `Gadget`'s public mock and `Feature` builds `Gadget` inline: the candidate reads the types its declaration builds in the
	/// rows graph for another module's public mock types, and its `mock()` is still one call of its own type's home.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_callsOwnHomeWithNoNames_whenWorldLeftOutOfRowsBuildsTypeWithAnotherModulesPublicMockInline() async throws {
		let modules = Self.homedFeatureBuildingFeedGadgetModules
		let output = try await layout(ofModules: modules)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension AlphaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AlphaRoot {
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let feature: Feature = Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.feature)
		            let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature, mark) } else { Screen(feature: feature, mark: mark) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return AlphaRoot(screen: screen)
		    }
		}
		#endif

		#if DEBUG
		extension BetaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> BetaRoot {
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let feature: Feature = Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.feature)
		            let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature, mark) } else { Screen(feature: feature, mark: mark) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return BetaRoot(screen: screen)
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mark: (() -> Mark)? = nil,
		            gadget: (() -> Gadget)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark,
		                gadget: gadget
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        var gadget: (() -> Gadget)? { __safeDI_storage.gadget }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?,
		                gadget: (() -> Gadget)?
		            ) {
		                self.mark = mark
		                self.gadget = gadget
		            }

		            let mark: (() -> Mark)?
		            let gadget: (() -> Gadget)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        return Feature.__safeDI_mockBuilder(safeDIOverrides: .init(mark: safeDIOverrides.mark, gadget: safeDIOverrides.gadget))
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            mark: (() -> Mark)? = nil,
		            gadget: (() -> Gadget)? = nil,
		            _ safeDIBuilder: ((Mark, Gadget) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark,
		                gadget: gadget,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        var gadget: (() -> Gadget)? { __safeDI_storage.gadget }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Mark, Gadget) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?,
		                gadget: (() -> Gadget)?,
		                safeDIBuilder: ((Mark, Gadget) -> Feature)?
		            ) {
		                self.mark = mark
		                self.gadget = gadget
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let mark: (() -> Mark)?
		            let gadget: (() -> Gadget)?
		            let safeDIBuilder: ((Mark, Gadget) -> Feature)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    static func __safeDI_mockBuilder(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        let gadget = if let safeDIBuilder = safeDIOverrides.gadget { safeDIBuilder() } else { Gadget() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(mark, gadget) } else { Feature(mark: mark, gadget: gadget) }
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            feature: Feature.SafeDIMockConfiguration = .init(),
		            mark: (() -> Mark)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                feature: feature,
		                mark: mark
		            )
		        }

		        var feature: Feature.SafeDIMockConfiguration { __safeDI_storage.feature }
		        var mark: (() -> Mark)? { __safeDI_storage.mark }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                feature: Feature.SafeDIMockConfiguration,
		                mark: (() -> Mark)?
		            ) {
		                self.feature = feature
		                self.mark = mark
		            }

		            let feature: Feature.SafeDIMockConfiguration
		            let mark: (() -> Mark)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_feature(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		            let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		            let gadget = if let safeDIBuilder = safeDIOverrides.gadget { safeDIBuilder() } else { Gadget() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(mark, gadget) } else { Feature(mark: mark, gadget: gadget) }
		        }
		        let feature: Feature = __safeDI_feature(safeDIOverrides: safeDIOverrides.feature)
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        return Screen(feature: feature, mark: mark)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            feature: Feature.SafeDIMockConfiguration = .init(),
		            mark: (() -> Mark)? = nil,
		            _ safeDIBuilder: ((Feature, Mark) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                feature: feature,
		                mark: mark,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var feature: Feature.SafeDIMockConfiguration { __safeDI_storage.feature }
		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Feature, Mark) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                feature: Feature.SafeDIMockConfiguration,
		                mark: (() -> Mark)?,
		                safeDIBuilder: ((Feature, Mark) -> Screen)?
		            ) {
		                self.feature = feature
		                self.mark = mark
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let feature: Feature.SafeDIMockConfiguration
		            let mark: (() -> Mark)?
		            let safeDIBuilder: ((Feature, Mark) -> Screen)?
		        }
		    }
		}
		#endif
		"""])
	}

	/// `Feature`'s type takes the `Sendable` form of configuration, so its world is laid out and its root named, as before.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesRootLaidOut_whenRootsTypeTakesSendableConfigurationForm() async throws {
		let (output, differences) = try await layoutComparingRecords(of: Self.rootsFixture(rootCount: 2, featureType: "SendableInstantiator<Feature>"))
		#expect(differences == [])
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: (() -> Leaf)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?
		            ) {
		                self.leaf = leaf
		            }

		            let leaf: (() -> Leaf)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        return Feature(leaf: leaf)
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            leaf: (@Sendable () -> Leaf)? = nil,
		            _ safeDIBuilder: (@Sendable (Leaf) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var leaf: (@Sendable () -> Leaf)? { __safeDI_storage.leaf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (Leaf) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                leaf: (@Sendable () -> Leaf)?,
		                safeDIBuilder: (@Sendable (Leaf) -> Feature)?
		            ) {
		                self.leaf = leaf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let leaf: (@Sendable () -> Leaf)?
		            let safeDIBuilder: (@Sendable (Leaf) -> Feature)?
		        }
		    }
		}
		#endif
		""")
	}

	/// `Feature`'s world reads a field of a configuration of the `Sendable` form beneath an actor, so it is laid out and its
	/// root named, as before.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesRootLaidOut_whenWorldReadsSendableFieldBeneathActor() async throws {
		let (output, differences) = try await layoutComparingRecords(of: Self.actorFeatureFixture)
		#expect(differences == [])
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            engine: Engine.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                engine: engine
		            )
		        }

		        var engine: Engine.SafeDIMockConfiguration { __safeDI_storage.engine }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                engine: Engine.SafeDIMockConfiguration
		            ) {
		                self.engine = engine
		            }

		            let engine: Engine.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        func __safeDI_engine(safeDIOverrides: Engine.SafeDIMockConfiguration) -> Engine {
		            let holder: Holder = Holder.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.holder)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holder) } else { Engine(holder: holder) }
		        }
		        let engine: Engine = __safeDI_engine(safeDIOverrides: safeDIOverrides.engine)
		        return Feature(engine: engine)
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            engine: Engine.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Engine) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                engine: engine,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var engine: Engine.SafeDIMockConfiguration { __safeDI_storage.engine }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Engine) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                engine: Engine.SafeDIMockConfiguration,
		                safeDIBuilder: ((Engine) -> Feature)?
		            ) {
		                self.engine = engine
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let engine: Engine.SafeDIMockConfiguration
		            let safeDIBuilder: ((Engine) -> Feature)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Engine {
		    static func __safeDI_mockBuilder(safeDIOverrides: Engine.SafeDIMockConfiguration) -> Engine {
		        let holder: Holder = Holder.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.holder)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holder) } else { Engine(holder: holder) }
		    }
		}

		extension Feature {
		    static func __safeDI_mockBuilder(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        let engine: Engine = Engine.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.engine)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(engine) } else { Feature(engine: engine) }
		    }
		}

		extension Holder {
		    static func __safeDI_mockBuilder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		        @Sendable nonisolated func __safeDI_gizmoBuilder(safeDIOverrides: Gizmo.SafeDIMockConfiguration) -> Gizmo {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.count()) } else { Gizmo(count: safeDIOverrides.count()) }
		        }
		        let __safeDI_gizmoBuilder__overrides = safeDIOverrides.gizmoBuilder
		        let gizmoBuilder = SendableInstantiator<Gizmo> {
		            __safeDI_gizmoBuilder(safeDIOverrides: __safeDI_gizmoBuilder__overrides)
		        }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gizmoBuilder) } else { Holder(gizmoBuilder: gizmoBuilder) }
		    }
		}
		#endif
		""")
	}

	/// `Panel`'s promotion binds the `Token` it receives, so its world is laid out in the first round and its root named.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesRootInFirstRound_whenRootsPromotionBindsValue() async throws {
		let (output, differences) = try await layoutComparingRecords(of: Self.laterWorldFixture(featureType: "Feature"))
		#expect(differences == [])
		#expect(output.mockFiles["Panel+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Panel {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init(),
		            token: (() -> Token)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder,
		                token: token
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }
		        var token: (() -> Token)? { __safeDI_storage.token }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration,
		                token: (() -> Token)?
		            ) {
		                self.holder = holder
		                self.token = token
		            }

		            let holder: Holder.SafeDIMockConfiguration
		            let token: (() -> Token)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Panel {
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let feature: Feature = Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.feature)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Holder(feature: feature) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        return Panel(token: token, holder: holder)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            holder: Holder.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Token, Holder) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holder: holder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token, Holder) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holder: Holder.SafeDIMockConfiguration,
		                safeDIBuilder: ((Token, Holder) -> Panel)?
		            ) {
		                self.holder = holder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let holder: Holder.SafeDIMockConfiguration
		            let safeDIBuilder: ((Token, Holder) -> Panel)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Holder {
		    static func __safeDI_mockBuilder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		        let feature: Feature = Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.feature)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(feature) } else { Holder(feature: feature) }
		    }
		}

		extension Panel {
		    static func __safeDI_mockBuilder(token: Token, safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		        let holder: Holder = Holder.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.holder)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, holder) } else { Panel(token: token, holder: holder) }
		    }
		}
		#endif
		""")
	}

	/// `Feature`'s home captures the `Mark` its tree receives only if available, so its root, which receives it too, is laid
	/// out in the first round and named.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesRootInFirstRound_whenHomeCaptures() async throws {
		let fixture = Self.homedFeatureFixture(screenProperty: "feature: Feature", feature: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(mark: Mark?) {
		        self.mark = mark
		    }

		    @Received(onlyIfAvailable: true) let mark: Mark?
		}
		""", extra: [])
		let (output, differences) = try await layoutComparingRecords(of: fixture)
		#expect(differences == [])
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mark: Mark? = nil
		        ) {
		            self.mark = mark
		        }

		        let mark: Mark?
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        let mark: Mark? = safeDIOverrides.mark
		        return Feature(mark: mark)
		    }
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Feature` builds an actor `Engine` whose `Holder` builds a `Gizmo` in a `SendableInstantiator`.
	private static let actorFeatureFixture = homedFeatureFixture(screenProperty: "feature: Feature", feature: """
	@Instantiable(generateMock: true)
	public struct Feature: Instantiable {
	    public init(engine: Engine) {
	        self.engine = engine
	    }

	    @Instantiated let engine: Engine
	}
	""", extra: [
		"""
		@Instantiable
		public actor Engine: Instantiable {
		    public init(holder: Holder) {
		        self.holder = holder
		    }

		    @Instantiated let holder: Holder
		}
		""",
		"""
		@Instantiable
		public struct Holder: Instantiable {
		    public init(gizmoBuilder: SendableInstantiator<Gizmo>) {
		        self.gizmoBuilder = gizmoBuilder
		    }

		    @Instantiated let gizmoBuilder: SendableInstantiator<Gizmo>
		}
		""",
		"""
		@Instantiable
		public struct Gizmo: Instantiable {
		    public init(count: Int = 1) {
		        self.count = count
		    }

		    let count: Int
		}
		""",
	])

	/// `Root` builds a `Screen` that builds `Mark` and `Feature` as `screenProperty`, whose declaration is `feature`, beside
	/// `extra`.
	private static func homedFeatureFixture(screenProperty: String, feature: String, extra: [String]) -> [String] {
		let screenLabel = screenProperty.prefix { $0 != ":" }
		return [
			"""
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			""",
			"""
			@Instantiable
			public struct Screen: Instantiable {
			    public init(\(screenProperty), mark: Mark) {
			        self.\(screenLabel) = \(screenLabel)
			        self.mark = mark
			    }

			    @Instantiated let \(screenProperty)
			    @Instantiated let mark: Mark
			}
			""",
			feature,
			"""
			@Instantiable
			public struct Mark: Instantiable {
			    public init() {}
			}
			""",
		] + extra
	}

	/// The module's mocks and its layout report, with homes written, mock roots laid out from records and sharing on.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func layout(of fixture: [String], laysOutEveryWorld: Bool = false, skipsCompileVerification: Bool = false) async throws -> TestOutput {
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesMade, skipCompileVerification: skipsCompileVerification)
		return output
	}

	/// Each module's generated files and the layout reports of the modules that lay worlds out, as
	/// `layout(of:laysOutEveryWorld:skipsCompileVerification:)` makes them, with `.safedi` files between the modules.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func layout(ofModules modules: [ModuleFixture], laysOutEveryWorld: Bool = false) async throws -> MultiModuleTestOutput {
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
		return output
	}

	/// The module's mocks and its layout report, as `layout(of:laysOutEveryWorld:skipsCompileVerification:)` makes them,
	/// with every difference the node records' oracle reports, which lowers each clean root from its world built whole too.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func layoutComparingRecords(of fixture: [String]) async throws -> (output: TestOutput, differences: [String]) {
		let output = try await layout(of: fixture)
		var differences = [String]()
		return (output, differences)
	}

	/// The work the module's mock generation counts in `step` in one generation of `fixture`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(of step: GenerationWork.Step, in fixture: [String]) async throws -> Int {
		try await work(of: [step], in: fixture)[0]
	}

	/// The work the module's mock generation counts in each of `steps` in one generation of `fixture`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(of steps: [GenerationWork.Step], in fixture: [String]) async throws -> [Int] {
		let workTotals = GenerationWorkTotals()
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await layout(of: fixture, skipsCompileVerification: true)
		}
		var counts = [Int](repeating: 0, count: steps.count)
		for counted in workTotals.recorded {
			if let index = steps.firstIndex(of: counted.step) {
				counts[index] += counted.elementCount
			}
		}
		return counts
	}

	private static let homedFeatureFixture = [
		"""
		@Instantiable(generateMock: true)
		public struct AlphaRoot: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public struct BetaRoot: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(feature: Feature, mark: Mark) {
		        self.feature = feature
		        self.mark = mark
		    }

		    @Instantiated let feature: Feature
		    @Instantiated let mark: Mark
		}
		""",
		"""
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(mark: Mark) {
		        self.mark = mark
		    }

		    @Instantiated let mark: Mark
		}
		""",
		"""
		@Instantiable
		public struct Mark: Instantiable {
		    public init() {}
		}
		""",
	]

	/// `homedFeatureFixture`'s module, `App`, where `Feature` also builds `Gadget`, whose public mock `Feed` declares.
	private static let homedFeatureBuildingFeedGadgetModules = [
		ModuleFixture(name: "Feed", packageName: "Feed", swiftFileContentByFilePath: ["Gadget.swift": """
		import SafeDI

		@Instantiable(generateMock: .public)
		public struct Gadget: Instantiable {
		    public init() {}
		}
		"""]),
		ModuleFixture(name: "App", packageName: "App", swiftFileContentByFilePath: ["AppTypes.swift": """
		import Feed
		import SafeDI

		@Instantiable(generateMock: true)
		public struct AlphaRoot: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}

		@Instantiable(generateMock: true)
		public struct BetaRoot: Instantiable {
		    public init(screen: Screen) {
		        self.screen = screen
		    }

		    @Instantiated let screen: Screen
		}

		@Instantiable(generateMock: true)
		public struct Screen: Instantiable {
		    public init(feature: Feature, mark: Mark) {
		        self.feature = feature
		        self.mark = mark
		    }

		    @Instantiated let feature: Feature
		    @Instantiated let mark: Mark
		}

		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(mark: Mark, gadget: Gadget) {
		        self.mark = mark
		        self.gadget = gadget
		    }

		    @Instantiated let mark: Mark
		    @Instantiated let gadget: Gadget
		}

		@Instantiable
		public struct Mark: Instantiable {
		    public init() {}
		}
		"""], dependencies: ["Feed"], activeCompilationConditions: ["DEBUG"]),
	]

	/// `rootCount` roots, each building a `Screen` that builds a `Feature` as `featureType`: homed where it is built by value.
	private static func rootsFixture(rootCount: Int, featureType: String = "Feature") -> [String] {
		var fixture = (0..<rootCount).map { index in
			"""
			@Instantiable(generateMock: true)
			public struct Root\(index): Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}
			"""
		}
		fixture += [
			"""
			@Instantiable
			public struct Screen: Instantiable {
			    public init(feature: \(featureType)) {
			        self.feature = feature
			    }

			    @Instantiated let feature: \(featureType)
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct Feature: Instantiable, Sendable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public struct Leaf: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		return fixture
	}

	/// A root building a `Screen` that builds a homed `Feature`, and a `Panel` whose promotion binds the `Token` it receives
	/// from the root, laid out in the first round, which builds a `Holder` that builds a `Feature` again as `featureType`.
	private static func laterWorldFixture(featureType: String) -> [String] {
		[
			"""
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
			    public init(token: Token, screen: Screen) {
			        self.token = token
			        self.screen = screen
			    }

			    @Instantiated let token: Token
			    @Instantiated let screen: Screen
			}
			""",
			"""
			@Instantiable
			public struct Screen: Instantiable {
			    public init(feature: Feature, panel: Panel) {
			        self.feature = feature
			        self.panel = panel
			    }

			    @Instantiated let feature: Feature
			    @Instantiated let panel: Panel
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct Feature: Instantiable, Sendable {
			    public init(mark: Mark) {
			        self.mark = mark
			    }

			    @Instantiated let mark: Mark
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct Panel: Instantiable {
			    public init(token: Token, holder: Holder) {
			        self.token = token
			        self.holder = holder
			    }

			    @Received let token: Token
			    @Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public struct Holder: Instantiable {
			    public init(feature: \(featureType)) {
			        self.feature = feature
			    }

			    @Instantiated let feature: \(featureType)
			}
			""",
			"""
			@Instantiable
			public struct Mark: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public struct Token: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
	}

}
