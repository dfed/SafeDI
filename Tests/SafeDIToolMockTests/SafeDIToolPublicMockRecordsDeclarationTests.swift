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

/// A public mock laid out from node records declares what the walk declares: the construction function of every node it
/// builds with one, a node that repeats a configured ancestor included, and a configuration only for a node that builds a
/// child with an override of its own, which a hole, filled by the builder a caller passes, is not; and a `@Sendable`
/// function that reads every override of its tree from a local its parent's body binds before it.
struct SafeDIToolPublicMockRecordsDeclarationTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	/// `Holder`'s public mock builds `ShareService` with its initializer, and, beneath it, the `ShareApi` its `Ticker`
	/// instantiates with `ShareService`'s hand-written mock, whose parameter has a default: a node that repeats its
	/// configured ancestor's type, built by the `__safeDI_mock` construction function, which the module declares.
	@Test(.mocksFromNodeRecords)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresHandWrittenMockConstructionFunction_whenPublicMockBuildsTypeWithHandWrittenMockBeneathItsOwnInitializerBuild() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContentByFilePath: ["Types.swift": """

				public protocol ShareApi {}

				@Instantiable(fulfillingAdditionalTypes: [ShareApi.self])
				public final class ShareService: Instantiable, ShareApi {
				    public init(tickerBuilder: Instantiator<Ticker>) {
				        self.tickerBuilder = tickerBuilder
				    }

				    @Instantiated let tickerBuilder: Instantiator<Ticker>
				}

				@Instantiable
				public final class Ticker: Instantiable {
				    public init(shareApi: ShareApi) {
				        self.shareApi = shareApi
				    }

				    @Instantiated let shareApi: ShareApi
				}

				public struct ShareStub: ShareApi {}

				@Instantiable(fulfillingAdditionalTypes: [ShareApi.self], mockOnly: true)
				extension ShareService {
				    public static func mock(shareName: String = "share") -> ShareApi {
				        ShareStub()
				    }
				}

				@Instantiable(generateMock: .public)
				public final class Holder: Instantiable {
				    public init(shareService: ShareService) {
				        self.shareService = shareService
				    }

				    @Instantiated let shareService: ShareService
				}
				"""]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Holder {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            shareService: __safeDI_Feature_ShareService_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shareService: shareService
		            )
		        }

		        public var shareService: __safeDI_Feature_ShareService_MockConfiguration { __safeDI_storage.shareService }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shareService: __safeDI_Feature_ShareService_MockConfiguration
		            ) {
		                self.shareService = shareService
		            }

		            let shareService: __safeDI_Feature_ShareService_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Holder {
		        Holder.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Holder {
		        func __safeDI_tickerBuilder(safeDIOverrides: __safeDI_Feature_Ticker_MockConfiguration) -> Ticker {
		            let shareApi: ShareApi = __safeDI_shareApi()
		            return Ticker.__safeDI_init(shareApi: shareApi, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        func __safeDI_shareApi() -> ShareApi {
		            return ShareService.__safeDI_mock(shareName: nil, safeDIBuilder: nil)
		        }
		        func __safeDI_shareService(safeDIOverrides: __safeDI_Feature_ShareService_MockConfiguration) -> ShareService {
		            let tickerBuilder = Instantiator<Ticker> {
		                __safeDI_tickerBuilder(safeDIOverrides: safeDIOverrides.tickerBuilder)
		            }
		            return ShareService.__safeDI_init(tickerBuilder: tickerBuilder, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let shareService: ShareService = __safeDI_shareService(safeDIOverrides: safeDIOverrides.shareService)
		        return Holder(shareService: shareService)
		    }
		}

		extension Holder {
		    public enum __safeDI_Holder_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Ticker` is constructed within the public mock trees of module `Feature`.
		nonisolated public struct __safeDI_Feature_Ticker_MockConfiguration {
		    public init(
		        _ safeDIBuilder: ((ShareApi) -> Ticker)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    /// Overrides how `Ticker` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((ShareApi) -> Ticker)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            safeDIBuilder: ((ShareApi) -> Ticker)?
		        ) {
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let safeDIBuilder: ((ShareApi) -> Ticker)?
		    }
		}

		extension Ticker {
		    static func __safeDI_init(shareApi: ShareApi, safeDIBuilder: ((ShareApi) -> Ticker)?) -> Ticker {
		        if let safeDIBuilder { safeDIBuilder(shareApi) } else { Ticker(shareApi: shareApi) }
		    }
		}

		/// Configuration for how `ShareService` is constructed within the public mock trees of module `Feature`.
		nonisolated public struct __safeDI_Feature_ShareService_MockConfiguration {
		    public init(
		        tickerBuilder: __safeDI_Feature_Ticker_MockConfiguration = .init(),
		        _ safeDIBuilder: ((Instantiator<Ticker>) -> ShareService)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            tickerBuilder: tickerBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var tickerBuilder: __safeDI_Feature_Ticker_MockConfiguration { __safeDI_storage.tickerBuilder }
		    /// Overrides how `ShareService` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Instantiator<Ticker>) -> ShareService)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            tickerBuilder: __safeDI_Feature_Ticker_MockConfiguration,
		            safeDIBuilder: ((Instantiator<Ticker>) -> ShareService)?
		        ) {
		            self.tickerBuilder = tickerBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let tickerBuilder: __safeDI_Feature_Ticker_MockConfiguration
		        let safeDIBuilder: ((Instantiator<Ticker>) -> ShareService)?
		    }
		}

		extension ShareService {
		    static func __safeDI_init(tickerBuilder: Instantiator<Ticker>, safeDIBuilder: ((Instantiator<Ticker>) -> ShareService)?) -> ShareService {
		        if let safeDIBuilder { safeDIBuilder(tickerBuilder) } else { ShareService(tickerBuilder: tickerBuilder) }
		    }
		    static func __safeDI_mock(shareName: String?, safeDIBuilder: ((String) -> ShareService)?) -> ShareApi {
		        let shareName = shareName ?? ("share")
		        return if let safeDIBuilder { safeDIBuilder(shareName) } else { ShareService.mock(shareName: shareName) }
		    }
		}
		#endif

		""")
	}

	/// `Home`'s public mock builds `Part`, whose only child is a hole the builder `Home.mock` takes fills: `Part` is
	/// overridden by a closure, so neither `Home`'s nor `Local`'s configuration of `Shelf` names a configuration of `Part`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_overridesNodeByClosure_whenPublicMockNodesOnlyChildIsHole() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContentByFilePath: ["Types.swift": """

				public protocol CarrierApi {}

				@Instantiable
				public final class Shelf: Instantiable {
				    public init(part: Part, store: Store) {
				        self.part = part
				        self.store = store
				    }

				    @Instantiated let part: Part
				    @Instantiated let store: Store
				}

				@Instantiable(generateMock: true)
				public final class Local: Instantiable {
				    public init(shelf: Shelf) {
				        self.shelf = shelf
				    }

				    @Instantiated let shelf: Shelf
				}

				@Instantiable(generateMock: .public)
				public final class Home: Instantiable {
				    public init(shelf: Shelf) {
				        self.shelf = shelf
				    }

				    @Instantiated let shelf: Shelf
				}

				@Instantiable
				public final class Part: Instantiable {
				    public init(carrierApi: any CarrierApi) {
				        self.carrierApi = carrierApi
				    }

				    @Instantiated let carrierApi: any CarrierApi
				}

				@Instantiable
				public final class Store: Instantiable {
				    public init() {}
				}
				"""]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Home {
		    nonisolated public enum SafeDIMockScope_CarrierApi {
		        nonisolated public struct shelf_Values {}

		        nonisolated public enum Shelf_Scope {
		            nonisolated public struct part_Values {
		                public let store: Store
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let part: (part_Values) -> SafeDIMockScope_CarrierApi.Part_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(part: @escaping (part_Values) -> SafeDIMockScope_CarrierApi.Part_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.part = part
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(part: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		                }
		            }
		        }

		        nonisolated public enum Part_Scope {
		            nonisolated public struct carrierApi_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let carrierApi: (carrierApi_Values) -> __safeDI_Built

		                public init(carrierApi: @escaping (carrierApi_Values) -> __safeDI_Built) {
		                    self.carrierApi = carrierApi
		                }

		                public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                    self.init(carrierApi: { _ in __safeDI_builder() })
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let shelf: (shelf_Values) -> SafeDIMockScope_CarrierApi.Shelf_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(shelf: @escaping (shelf_Values) -> SafeDIMockScope_CarrierApi.Shelf_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.shelf = shelf
		            }

		            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
		                self.init(shelf: { _ in .init(__safeDI_noScope: __safeDI_builder) })
		            }
		        }
		    }

		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            shelf: __safeDI_Feature_Shelf_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf
		            )
		        }

		        public var shelf: __safeDI_Feature_Shelf_MockConfiguration { __safeDI_storage.shelf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: __safeDI_Feature_Shelf_MockConfiguration
		            ) {
		                self.shelf = shelf
		            }

		            let shelf: __safeDI_Feature_Shelf_MockConfiguration
		        }
		    }

		    public static func mock(
		        carrierApiBuilder: @escaping () -> any CarrierApi,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
		        Home.__safeDI_mock(carrierApiBuilder: .init(__safeDI_noScope: carrierApiBuilder), safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        carrierApiBuilder __safeDI_carrierApiBuilder: Home.SafeDIMockScope_CarrierApi.__safeDI_Builder<any CarrierApi>,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
		        let __safeDI_carrierApiBuilder_shelf = __safeDI_carrierApiBuilder.shelf(SafeDIMockScope_CarrierApi.shelf_Values())
		        func __safeDI_part(__safeDI_carrierApiBuilder_part: SafeDIMockScope_CarrierApi.Part_Scope.__safeDI_Builder<any CarrierApi>, safeDIOverrides: ((any CarrierApi) -> Part)?) -> Part {
		            let carrierApi: any CarrierApi = __safeDI_carrierApiBuilder_part.carrierApi(SafeDIMockScope_CarrierApi.Part_Scope.carrierApi_Values())
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(carrierApi) } else { Part(carrierApi: carrierApi) }
		        }
		        func __safeDI_shelf(safeDIOverrides: __safeDI_Feature_Shelf_MockConfiguration) -> Shelf {
		            let store = if let safeDIBuilder = safeDIOverrides.store { safeDIBuilder() } else { Store() }
		            let __safeDI_carrierApiBuilder_part = __safeDI_carrierApiBuilder_shelf.part(SafeDIMockScope_CarrierApi.Shelf_Scope.part_Values(store: store))
		            let part: Part = __safeDI_part(__safeDI_carrierApiBuilder_part: __safeDI_carrierApiBuilder_part, safeDIOverrides: safeDIOverrides.part)
		            return Shelf.__safeDI_init(part: part, store: store, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let shelf: Shelf = __safeDI_shelf(safeDIOverrides: safeDIOverrides.shelf)
		        return Home(shelf: shelf)
		    }
		}

		extension Home {
		    public enum __safeDI_Home_mock_F6D4E151250974DF {}
		}
		#endif

		#if DEBUG
		extension Local {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shelf: Shelf.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shelf: shelf
		            )
		        }

		        var shelf: Shelf.SafeDIMockConfiguration { __safeDI_storage.shelf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shelf: Shelf.SafeDIMockConfiguration
		            ) {
		                self.shelf = shelf
		            }

		            let shelf: Shelf.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        carrierApi: any CarrierApi,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Local {
		        func __safeDI_shelf(safeDIOverrides: Shelf.SafeDIMockConfiguration) -> Shelf {
		            let part = if let safeDIBuilder = safeDIOverrides.part { safeDIBuilder(carrierApi) } else { Part(carrierApi: carrierApi) }
		            let store = if let safeDIBuilder = safeDIOverrides.store { safeDIBuilder() } else { Store() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(part, store) } else { Shelf(part: part, store: store) }
		        }
		        let shelf: Shelf = __safeDI_shelf(safeDIOverrides: safeDIOverrides.shelf)
		        return Local(shelf: shelf)
		    }
		}
		#endif

		#if DEBUG
		extension Shelf {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            part: ((any CarrierApi) -> Part)? = nil,
		            store: (() -> Store)? = nil,
		            _ safeDIBuilder: ((Part, Store) -> Shelf)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                part: part,
		                store: store,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var part: ((any CarrierApi) -> Part)? { __safeDI_storage.part }
		        var store: (() -> Store)? { __safeDI_storage.store }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Part, Store) -> Shelf)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                part: ((any CarrierApi) -> Part)?,
		                store: (() -> Store)?,
		                safeDIBuilder: ((Part, Store) -> Shelf)?
		            ) {
		                self.part = part
		                self.store = store
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let part: ((any CarrierApi) -> Part)?
		            let store: (() -> Store)?
		            let safeDIBuilder: ((Part, Store) -> Shelf)?
		        }
		    }
		}

		/// Configuration for how `Shelf` is constructed within the public mock trees of module `Feature`.
		nonisolated public struct __safeDI_Feature_Shelf_MockConfiguration {
		    public init(
		        part: ((any CarrierApi) -> Part)? = nil,
		        store: (() -> Store)? = nil,
		        _ safeDIBuilder: ((Part, Store) -> Shelf)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            part: part,
		            store: store,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var part: ((any CarrierApi) -> Part)? { __safeDI_storage.part }
		    public var store: (() -> Store)? { __safeDI_storage.store }
		    /// Overrides how `Shelf` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((Part, Store) -> Shelf)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            part: ((any CarrierApi) -> Part)?,
		            store: (() -> Store)?,
		            safeDIBuilder: ((Part, Store) -> Shelf)?
		        ) {
		            self.part = part
		            self.store = store
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let part: ((any CarrierApi) -> Part)?
		        let store: (() -> Store)?
		        let safeDIBuilder: ((Part, Store) -> Shelf)?
		    }
		}

		extension Shelf {
		    static func __safeDI_init(part: Part, store: Store, safeDIBuilder: ((Part, Store) -> Shelf)?) -> Shelf {
		        if let safeDIBuilder { safeDIBuilder(part, store) } else { Shelf(part: part, store: store) }
		    }
		}
		#endif

		""")
	}

	/// `Node`'s public mock builds `Leaf` in the `@Sendable` function of a `SendableInstantiator`, and `Reader` beneath it:
	/// the mock's body reads `Reader`'s override, as `Leaf`'s builder, into a local before the function, which reads it there,
	/// since a public mock's `SafeDIOverrides` is not `Sendable`.
	@Test(.mocksFromNodeRecords)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsDescendantsOverrideFromLocal_whenPublicMockBuildsNodeWithChildInSendableFunction() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContentByFilePath: ["Types.swift": """
				@Instantiable(generateMock: .public)
				public final class Node: Instantiable, @unchecked Sendable {
				    public init(leafBuilder: SendableInstantiator<Leaf>) {
				        self.leafBuilder = leafBuilder
				    }

				    @Instantiated let leafBuilder: SendableInstantiator<Leaf>
				}

				@Instantiable
				public final class Leaf: Instantiable, @unchecked Sendable {
				    public init(reader: Reader) {
				        self.reader = reader
				    }

				    @Instantiated let reader: Reader
				}

				@Instantiable
				public final class Reader: Instantiable, @unchecked Sendable {
				    public init() {}
				}
				"""]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Node {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            leafBuilder: __safeDI_Feature_Leaf_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leafBuilder: leafBuilder
		            )
		        }

		        public var leafBuilder: __safeDI_Feature_Leaf_MockConfiguration { __safeDI_storage.leafBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leafBuilder: __safeDI_Feature_Leaf_MockConfiguration
		            ) {
		                self.leafBuilder = leafBuilder
		            }

		            let leafBuilder: __safeDI_Feature_Leaf_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Node {
		        Node.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Node {
		        let __safeDI_leafBuilder__leafBuilder_reader_safeDIBuilder = safeDIOverrides.leafBuilder.reader
		        let __safeDI_leafBuilder__safeDIBuilder = safeDIOverrides.leafBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_leafBuilder() -> Leaf {
		            let reader = if let safeDIBuilder = __safeDI_leafBuilder__leafBuilder_reader_safeDIBuilder { safeDIBuilder() } else { Reader() }
		            return Leaf.__safeDI_init(reader: reader, safeDIBuilder: __safeDI_leafBuilder__safeDIBuilder)
		        }
		        let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leafBuilder)
		        return Node(leafBuilder: leafBuilder)
		    }
		}

		extension Node {
		    public enum __safeDI_Node_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Leaf` is constructed within the public mock trees of module `Feature`.
		nonisolated public struct __safeDI_Feature_Leaf_MockConfiguration: Sendable {
		    public init(
		        reader: (@Sendable () -> Reader)? = nil,
		        _ safeDIBuilder: (@Sendable (Reader) -> Leaf)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            reader: reader,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var reader: (@Sendable () -> Reader)? { __safeDI_storage.reader }
		    /// Overrides how `Leaf` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Reader) -> Leaf)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            reader: (@Sendable () -> Reader)?,
		            safeDIBuilder: (@Sendable (Reader) -> Leaf)?
		        ) {
		            self.reader = reader
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let reader: (@Sendable () -> Reader)?
		        let safeDIBuilder: (@Sendable (Reader) -> Leaf)?
		    }
		}

		extension Leaf {
		    static func __safeDI_init(reader: Reader, safeDIBuilder: (@Sendable (Reader) -> Leaf)?) -> Leaf {
		        if let safeDIBuilder { safeDIBuilder(reader) } else { Leaf(reader: reader) }
		    }
		}
		#endif

		""")
	}

	/// `Node`'s public mock builds `Link`, which receives a `SendableInstantiator` of `Node`, so the instantiator's
	/// `@Sendable` function builds `Node` again, with `Token` and `Link` again: each is written again inside the function,
	/// reading its override from a local the mock's body binds before the function, named along the path from the
	/// instantiator, since a public mock's `SafeDIOverrides` is not `Sendable`.
	@Test(.mocksFromNodeRecords)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsOverrideOfNodeBuiltAgainFromLocal_whenPublicMocksSendableInstantiatorBuildsRootAgain() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContentByFilePath: ["Types.swift": """
				@Instantiable(generateMock: .public)
				public final class Node: Instantiable, @unchecked Sendable {
				    public init(token: Token, link: Link) {
				        self.token = token
				        self.link = link
				    }

				    @Instantiated let token: Token
				    @Instantiated let link: Link
				}

				@Instantiable
				public final class Token: Instantiable, @unchecked Sendable {
				    public init() {}
				}

				@Instantiable
				public final class Link: Instantiable, @unchecked Sendable {
				    public init(nodeBuilder: SendableInstantiator<Node>) {
				        self.nodeBuilder = nodeBuilder
				    }

				    @Received let nodeBuilder: SendableInstantiator<Node>
				}
				"""]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Node {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            token: (() -> Token)? = nil,
		            nodeBuilder: __safeDI_Feature_Node_MockConfiguration = .init(),
		            link: ((SendableInstantiator<Node>) -> Link)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                nodeBuilder: nodeBuilder,
		                link: link
		            )
		        }

		        public var token: (() -> Token)? { __safeDI_storage.token }
		        public var nodeBuilder: __safeDI_Feature_Node_MockConfiguration { __safeDI_storage.nodeBuilder }
		        public var link: ((SendableInstantiator<Node>) -> Link)? { __safeDI_storage.link }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                nodeBuilder: __safeDI_Feature_Node_MockConfiguration,
		                link: ((SendableInstantiator<Node>) -> Link)?
		            ) {
		                self.token = token
		                self.nodeBuilder = nodeBuilder
		                self.link = link
		            }

		            let token: (() -> Token)?
		            let nodeBuilder: __safeDI_Feature_Node_MockConfiguration
		            let link: ((SendableInstantiator<Node>) -> Link)?
		        }
		    }

		    public static func mock(
		        nodeBuilder: SendableInstantiator<Node>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Node {
		        Node.__safeDI_mock(nodeBuilder: nodeBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        nodeBuilder: SendableInstantiator<Node>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Node {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        let __safeDI_nodeBuilder__nodeBuilder_token_safeDIBuilder = safeDIOverrides.nodeBuilder.token
		        let __safeDI_nodeBuilder__nodeBuilder_link_safeDIBuilder = safeDIOverrides.nodeBuilder.link
		        let __safeDI_nodeBuilder__safeDIBuilder = safeDIOverrides.nodeBuilder.safeDIBuilder
		        @Sendable nonisolated func __safeDI_nodeBuilder() -> Node {
		            let nodeBuilder = if let nodeBuilder { nodeBuilder } else { SendableInstantiator<Node>(__safeDI_nodeBuilder) }
		            let token = if let safeDIBuilder = __safeDI_nodeBuilder__nodeBuilder_token_safeDIBuilder { safeDIBuilder() } else { Token() }
		            let link = if let safeDIBuilder = __safeDI_nodeBuilder__nodeBuilder_link_safeDIBuilder { safeDIBuilder(nodeBuilder) } else { Link(nodeBuilder: nodeBuilder) }
		            return Node.__safeDI_init(token: token, link: link, safeDIBuilder: __safeDI_nodeBuilder__safeDIBuilder)
		        }
		        let nodeBuilder = if let nodeBuilder { nodeBuilder } else { SendableInstantiator<Node>(__safeDI_nodeBuilder) }
		        let link = if let safeDIBuilder = safeDIOverrides.link { safeDIBuilder(nodeBuilder) } else { Link(nodeBuilder: nodeBuilder) }
		        return Node(token: token, link: link)
		    }
		}

		extension Node {
		    public enum __safeDI_Node_mock_A2E36B1A0DB8263E {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Node` is constructed within the public mock trees of module `Feature`.
		nonisolated public struct __safeDI_Feature_Node_MockConfiguration: Sendable {
		    public init(
		        token: (@Sendable () -> Token)? = nil,
		        link: (@Sendable (SendableInstantiator<Node>) -> Link)? = nil,
		        _ safeDIBuilder: (@Sendable (Token, Link) -> Node)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            token: token,
		            link: link,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var token: (@Sendable () -> Token)? { __safeDI_storage.token }
		    public var link: (@Sendable (SendableInstantiator<Node>) -> Link)? { __safeDI_storage.link }
		    /// Overrides how `Node` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Token, Link) -> Node)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            token: (@Sendable () -> Token)?,
		            link: (@Sendable (SendableInstantiator<Node>) -> Link)?,
		            safeDIBuilder: (@Sendable (Token, Link) -> Node)?
		        ) {
		            self.token = token
		            self.link = link
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let token: (@Sendable () -> Token)?
		        let link: (@Sendable (SendableInstantiator<Node>) -> Link)?
		        let safeDIBuilder: (@Sendable (Token, Link) -> Node)?
		    }
		}

		extension Node {
		    static func __safeDI_init(token: Token, link: Link, safeDIBuilder: (@Sendable (Token, Link) -> Node)?) -> Node {
		        if let safeDIBuilder { safeDIBuilder(token, link) } else { Node(token: token, link: link) }
		    }
		}
		#endif

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
