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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Where the mock code of 2.4.7 writes the functions of library types (`generateDependencyTree: true`) and of another
/// module's types, and which modules it leaves on the mock code before it.
struct SafeDIToolMockLibraryTypesPlacementTests: ~Copyable {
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

	/// `Deck.mock` and `Feed.mock` each build another module's `Board`, `Gauge` and `Needle` inside a thread-safe builder.
	/// 2.4.6 writes the three functions in each mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesThreadSafeFunctionsOncePerModule_whenTwoMocksBuildOtherModulesPlainType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		#expect(try await threadSafeFunctions(of: .plainType, inModule: "Mid", order: order) == ThreadSafeFunctions(typesAtModuleLevel: ["Board", "Gauge", "Needle"], typesInMocks: []))
	}

	/// `Tour.mock` and `Visit.mock` each build `Hall` with a thread-safe builder, and beneath it another module's library
	/// type `Gallery` with its tree. 2.4.6 writes the functions in each mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesThreadSafeFunctionsOncePerModule_whenTwoMocksBuildOtherModulesLibraryType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		#expect(try await threadSafeFunctions(of: .libraryType, inModule: "Mid", order: order) == ThreadSafeFunctions(typesAtModuleLevel: ["Frame", "Gallery", "Hall", "Picture", "Theme"], typesInMocks: []))
	}

	/// The library type `Catalog` stands beneath a thread-safe builder of `Fair.mock` and builds a thread-safe builder of its
	/// own, in each of the module's mocks that hold it and in its own mock. All share one function per type.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_sharesLibraryTypesThreadSafeFunctionsWithItsOwnMock_whenLibraryTypeStandsBeneathOtherMocks(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		#expect(try await threadSafeFunctions(of: .ownLibraryType, inModule: "Feature", order: order) == ThreadSafeFunctions(typesAtModuleLevel: ["Catalog", "Page", "Shelf", "Stand"], typesInMocks: []))
	}

	/// `Fair.mock` builds the tree of `Stand` at a plain place and beneath a thread-safe builder, and every type of it reads
	/// its values in the same form at both. One function per type serves both places and every mock of the module.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesOneFunctionPerType_whenTypesStandAtPlainAndThreadSafePlacesReadingValuesInOneForm(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		let mockCode = try await mockCode(of: .ownLibraryType, inModule: "Feature", order: order)
		let functionCounts = ["Catalog", "Page", "Shelf", "Stand"].map { type in
			mockCode.count { $0.contains("func __safeDI_") && $0.hasSuffix(") -> \(type) {") }
		}
		#expect(functionCounts == [1, 1, 1, 1])
	}

	/// A library type's place that takes a builder nobody provides makes the mock take it as a parameter. The module's mocks
	/// keep the text the mock code before 2.4.7's wrote, until that code also hands over builders. The change that does so
	/// deletes this test.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsItsText_whenMockOfModuleTakesBuilderOfPlaceNobodyFills(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		#expect(try await generatedText(of: .placeNobodyFills, inModule: "Mid", order: order) == Self.placeNobodyFillsText)
	}

	/// A mock that calls another module's public mock keeps its module's mocks on the text the mock code before 2.4.7's
	/// wrote, until that code also calls public mocks. The change that does so deletes this test.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsItsText_whenMockOfModuleCallsPublicMock(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		#expect(try await generatedText(of: .publicMockCall, inModule: "Mid", order: order) == Self.publicMockCallText)
	}

	/// A library type's own mock takes a builder of a type its module cannot see, and calls it for each instance, while a mock
	/// that builds the library type inline takes one value. Both mocks and the module's others keep the text the mock code
	/// before 2.4.7's wrote, until that code also hands over builders. The change that does so deletes this test.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsItsText_whenLibraryTypesOwnMockTakesBuilderOfTypeItsModuleCannotSee(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		#expect(try await generatedText(of: .libraryRootTakesBuilder, inModule: "Feature", order: order) == Self.libraryRootTakesBuilderText)
	}

	// MARK: Private

	private struct ThreadSafeFunctions: Equatable {
		/// The type each `nonisolated` function at module level builds, sorted.
		let typesAtModuleLevel: [String]
		/// The type each `@Sendable nonisolated` function inside a type's extension builds, sorted.
		let typesInMocks: [String]
	}

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func generatedText(of application: MockLibraryTypesApplication, inModule moduleName: String, order: MockLibraryTypesApplication.PropertyOrder, sourceLocation: SourceLocation = #_sourceLocation) async throws -> String {
		let output = try await executeSafeDIToolMultiModuleTest(modules: application.moduleFixtures(order: order), integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		return try #require(output.modules[moduleName]?.generatedFiles["\(moduleName).swift"], sourceLocation: sourceLocation)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func threadSafeFunctions(of application: MockLibraryTypesApplication, inModule moduleName: String, order: MockLibraryTypesApplication.PropertyOrder) async throws -> ThreadSafeFunctions {
		var typesAtModuleLevel = [String]()
		var typesInMocks = [String]()
		for line in try await mockCode(of: application, inModule: moduleName, order: order) {
			guard line.hasSuffix(" {"), let builtType = line.dropLast(2).components(separatedBy: ") -> ").last else { continue }
			if line.hasPrefix("nonisolated func ") {
				typesAtModuleLevel.append(builtType)
			} else if line.hasPrefix(" "), line.contains("@Sendable nonisolated func ") {
				typesInMocks.append(builtType)
			}
		}
		return ThreadSafeFunctions(typesAtModuleLevel: typesAtModuleLevel.sorted(), typesInMocks: typesInMocks.sorted())
	}

	/// The lines of the module's mocks, which stand after the library types' own trees.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func mockCode(of application: MockLibraryTypesApplication, inModule moduleName: String, order: MockLibraryTypesApplication.PropertyOrder) async throws -> ArraySlice<String> {
		try await generatedText(of: application, inModule: moduleName, order: order).components(separatedBy: "\n").drop { $0 != "#if DEBUG" }
	}

	private static let placeNobodyFillsText = #"""
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Fair {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            panelBuilder: Panel.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                panelBuilder: panelBuilder
	            )
	        }

	        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                panelBuilder: Panel.SafeDIMockConfiguration
	            ) {
	                self.panelBuilder = panelBuilder
	            }

	            let panelBuilder: Panel.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Fair {
	        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
	        @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
	            let knob = if let safeDIBuilder = __safeDI_panelBuilder__overrides.knob { safeDIBuilder() } else { Knob() }
	            return if let safeDIBuilder = __safeDI_panelBuilder__overrides.safeDIBuilder { safeDIBuilder(knob) } else { Panel(knob: knob) }
	        }
	        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
	        return Fair(panelBuilder: panelBuilder)
	    }
	}
	#endif

	#if DEBUG
	extension Tour {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            deck: Deck.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                deck: deck
	            )
	        }

	        var deck: Deck.SafeDIMockConfiguration { __safeDI_storage.deck }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                deck: Deck.SafeDIMockConfiguration
	            ) {
	                self.deck = deck
	            }

	            let deck: Deck.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        lampBuilder: ErasedInstantiator<Void, any Lamp>,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Tour {
	        @Sendable nonisolated func __safeDI_panelBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
	            let knob = if let safeDIBuilder = safeDIOverrides.knob { safeDIBuilder() } else { Knob() }
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(knob) } else { Panel(knob: knob) }
	        }
	        func __safeDI_deck(safeDIOverrides: Deck.SafeDIMockConfiguration) -> Deck {
	            let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
	            let panelBuilder = SendableInstantiator<Panel> {
	                __safeDI_panelBuilder(safeDIOverrides: __safeDI_panelBuilder__overrides)
	            }
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(lampBuilder, panelBuilder) } else { Deck(lampBuilder: lampBuilder, panelBuilder: panelBuilder) }
	        }
	        let deck: Deck = __safeDI_deck(safeDIOverrides: safeDIOverrides.deck)
	        return Tour(deck: deck)
	    }
	}
	#endif

	#if DEBUG
	extension Panel {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            knob: (@Sendable () -> Knob)? = nil,
	            _ safeDIBuilder: (@Sendable (Knob) -> Panel)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                knob: knob,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var knob: (@Sendable () -> Knob)? { __safeDI_storage.knob }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (Knob) -> Panel)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                knob: (@Sendable () -> Knob)?,
	                safeDIBuilder: (@Sendable (Knob) -> Panel)?
	            ) {
	                self.knob = knob
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let knob: (@Sendable () -> Knob)?
	            let safeDIBuilder: (@Sendable (Knob) -> Panel)?
	        }
	    }
	}

	extension Deck {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: ((ErasedInstantiator<Void, any Lamp>, SendableInstantiator<Panel>) -> Deck)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                panelBuilder: panelBuilder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((ErasedInstantiator<Void, any Lamp>, SendableInstantiator<Panel>) -> Deck)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                panelBuilder: Panel.SafeDIMockConfiguration,
	                safeDIBuilder: ((ErasedInstantiator<Void, any Lamp>, SendableInstantiator<Panel>) -> Deck)?
	            ) {
	                self.panelBuilder = panelBuilder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let panelBuilder: Panel.SafeDIMockConfiguration
	            let safeDIBuilder: ((ErasedInstantiator<Void, any Lamp>, SendableInstantiator<Panel>) -> Deck)?
	        }
	    }
	}
	#endif
	"""# + "\n"

	private static let libraryRootTakesBuilderText = #"""
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif

	extension Deck {
	    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	    nonisolated public final class __safeDI_Beacon_LightCarrier<__safeDI_Built> {
	        public let light: () -> __safeDI_Built

	        public init(light: @escaping () -> __safeDI_Built) {
	            self.light = light
	        }
	    }

	    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
	    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
	    public convenience init(__safeDI_beacon_LightBuilder: __safeDI_Beacon_LightCarrier<any Light>) {
	        let light: any Light = __safeDI_beacon_LightBuilder.light()
	        self.init(light: light)
	    }
	}

	extension Deck {
	    public enum __safeDI_Deck_959E5641076C8EC1 {}
	}

	#if DEBUG
	extension Bridge {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            deck: ((any Light) -> Deck)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                deck: deck
	            )
	        }

	        var deck: ((any Light) -> Deck)? { __safeDI_storage.deck }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                deck: ((any Light) -> Deck)?
	            ) {
	                self.deck = deck
	            }

	            let deck: ((any Light) -> Deck)?
	        }
	    }

	    static func mock(
	        light: any Light,
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Bridge {
	        let deck = if let safeDIBuilder = safeDIOverrides.deck { safeDIBuilder(light) } else { Deck(light: light) }
	        return Bridge(deck: deck)
	    }
	}
	#endif

	#if DEBUG
	extension Deck {
	    static func mock(
	        beacon_LightBuilder: @escaping () -> any Light
	    ) -> Deck {
	        let light: any Light = beacon_LightBuilder()
	        return Deck(light: light)
	    }
	}
	#endif

	#if DEBUG
	extension Fair {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            panelBuilder: Panel.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                panelBuilder: panelBuilder
	            )
	        }

	        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                panelBuilder: Panel.SafeDIMockConfiguration
	            ) {
	                self.panelBuilder = panelBuilder
	            }

	            let panelBuilder: Panel.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Fair {
	        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
	        @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
	            let knob = if let safeDIBuilder = __safeDI_panelBuilder__overrides.knob { safeDIBuilder() } else { Knob() }
	            return if let safeDIBuilder = __safeDI_panelBuilder__overrides.safeDIBuilder { safeDIBuilder(knob) } else { Panel(knob: knob) }
	        }
	        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
	        return Fair(panelBuilder: panelBuilder)
	    }
	}
	#endif

	#if DEBUG
	extension Panel {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            knob: (@Sendable () -> Knob)? = nil,
	            _ safeDIBuilder: (@Sendable (Knob) -> Panel)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                knob: knob,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var knob: (@Sendable () -> Knob)? { __safeDI_storage.knob }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (Knob) -> Panel)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                knob: (@Sendable () -> Knob)?,
	                safeDIBuilder: (@Sendable (Knob) -> Panel)?
	            ) {
	                self.knob = knob
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let knob: (@Sendable () -> Knob)?
	            let safeDIBuilder: (@Sendable (Knob) -> Panel)?
	        }
	    }
	}
	#endif
	"""# + "\n"

	private static let publicMockCallText = #"""
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Fair {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            panelBuilder: Panel.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                panelBuilder: panelBuilder
	            )
	        }

	        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                panelBuilder: Panel.SafeDIMockConfiguration
	            ) {
	                self.panelBuilder = panelBuilder
	            }

	            let panelBuilder: Panel.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Fair {
	        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
	        @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
	            let knob = if let safeDIBuilder = __safeDI_panelBuilder__overrides.knob { safeDIBuilder() } else { Knob() }
	            return if let safeDIBuilder = __safeDI_panelBuilder__overrides.safeDIBuilder { safeDIBuilder(knob) } else { Panel(knob: knob) }
	        }
	        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
	        return Fair(panelBuilder: panelBuilder)
	    }
	}
	#endif

	#if DEBUG
	extension Tour {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            deck: Deck.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                deck: deck
	            )
	        }

	        var deck: Deck.SafeDIMockConfiguration { __safeDI_storage.deck }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                deck: Deck.SafeDIMockConfiguration
	            ) {
	                self.deck = deck
	            }

	            let deck: Deck.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Tour {
	        @Sendable nonisolated func __safeDI_panelBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
	            let knob = if let safeDIBuilder = safeDIOverrides.knob { safeDIBuilder() } else { Knob() }
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(knob) } else { Panel(knob: knob) }
	        }
	        func __safeDI_deck(safeDIOverrides: Deck.SafeDIMockConfiguration) -> Deck {
	            let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
	            let panelBuilder = SendableInstantiator<Panel> {
	                __safeDI_panelBuilder(safeDIOverrides: __safeDI_panelBuilder__overrides)
	            }
	            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panelBuilder) } else { Deck(panelBuilder: panelBuilder) }
	        }
	        let deck: Deck = __safeDI_deck(safeDIOverrides: safeDIOverrides.deck)
	        return Tour(deck: deck)
	    }
	}
	#endif

	#if DEBUG
	extension Panel {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            knob: (@Sendable () -> Knob)? = nil,
	            _ safeDIBuilder: (@Sendable (Knob) -> Panel)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                knob: knob,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var knob: (@Sendable () -> Knob)? { __safeDI_storage.knob }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (Knob) -> Panel)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                knob: (@Sendable () -> Knob)?,
	                safeDIBuilder: (@Sendable (Knob) -> Panel)?
	            ) {
	                self.knob = knob
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let knob: (@Sendable () -> Knob)?
	            let safeDIBuilder: (@Sendable (Knob) -> Panel)?
	        }
	    }
	}

	extension Deck {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            panelBuilder: Panel.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: ((SendableInstantiator<Panel>) -> Deck)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                panelBuilder: panelBuilder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var panelBuilder: Panel.SafeDIMockConfiguration { __safeDI_storage.panelBuilder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((SendableInstantiator<Panel>) -> Deck)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                panelBuilder: Panel.SafeDIMockConfiguration,
	                safeDIBuilder: ((SendableInstantiator<Panel>) -> Deck)?
	            ) {
	                self.panelBuilder = panelBuilder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let panelBuilder: Panel.SafeDIMockConfiguration
	            let safeDIBuilder: ((SendableInstantiator<Panel>) -> Deck)?
	        }
	    }
	}
	#endif
	"""# + "\n"
}
