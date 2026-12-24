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

/// How many functions the mock code of 2.4.7 writes for library types (`generateDependencyTree: true`) and for another
/// module's types, next to published SafeDI 2.4.6, and which modules it leaves on the mock code before it.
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

	/// `Deck.mock` and `Feed.mock` each build another module’s `Board`, `Gauge` and `Needle` inside a thread-safe builder. 2.4.6
	/// writes 13 functions, those of the three types in each mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesAsManyFunctionsAsReleased_whenTwoMocksBuildOtherModulesPlainType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		#expect(try await functionCount(of: .plainType, inModule: "Mid", order: order) == 13)
	}

	/// `Tour.mock` and `Visit.mock` each build `Hall` with a thread-safe builder, and beneath it another module’s library type
	/// `Gallery` with its tree. 2.4.6 writes 18 functions, those of the tree in each mock.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesAsManyFunctionsAsReleased_whenTwoMocksBuildOtherModulesLibraryType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		#expect(try await functionCount(of: .libraryType, inModule: "Mid", order: order) == 18)
	}

	/// The library type `Catalog` stands at a plain place of `Fair.mock` and beneath a thread-safe builder, and has a mock of its
	/// own. 2.4.6 writes 28 functions, one or more per place of a type.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesFewerFunctionsThanReleased_whenLibraryTypeStandsAtPlainAndThreadSafePlaces(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		#expect(try await functionCount(of: .ownLibraryType, inModule: "Feature", order: order) == 17)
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

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func generatedText(of application: MockLibraryTypesApplication, inModule moduleName: String, order: MockLibraryTypesApplication.PropertyOrder, sourceLocation: SourceLocation = #_sourceLocation) async throws -> String {
		let output = try await executeSafeDIToolMultiModuleTest(modules: application.moduleFixtures(order: order), integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		return try #require(output.modules[moduleName]?.generatedFiles["\(moduleName).swift"], sourceLocation: sourceLocation)
	}

	/// The functions the module's mocks declare, which stand after the library types' own trees.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func functionCount(of application: MockLibraryTypesApplication, inModule moduleName: String, order: MockLibraryTypesApplication.PropertyOrder) async throws -> Int {
		try await generatedText(of: application, inModule: moduleName, order: order).components(separatedBy: "\n").drop { $0 != "#if DEBUG" }.count { $0.contains("func __safeDI_") }
	}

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
}
